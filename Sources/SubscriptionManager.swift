import Foundation
import StoreKit
import SwiftUI
import UIKit
import Combine
import WidgetKit

// MARK: - Модели подписок и тарифов
enum SubscriptionPlan: String, CaseIterable, Identifiable {
    case monthly = "com.samvel.armenianbible.subscription.monthly"
    case yearly = "com.samvel.armenianbible.subscription.yearly"
    /// Пожизненная покупка: разовая («непотребляемая»), без срока и продления. Товар заводится в App Store Connect;
    /// пока App Store его не отдал, Paywall карточку не показывает
    case lifetime = "com.samvel.armenianbible.lifetime"

    var id: String { rawValue }
    
    func localizedTitle(for language: AppLanguage) -> String {
        switch self {
        case .monthly:
            switch language {
            case .armenian: return "1 Ամիս"
            case .russian: return "1 Месяц"
            case .english: return "1 Month"
            }
        case .yearly:
            switch language {
            case .armenian: return "1 Տարի"
            case .russian: return "1 Год"
            case .english: return "1 Year"
            }
        case .lifetime:
            switch language {
            case .armenian: return "Ընդմիշտ"
            case .russian: return "Навсегда"
            case .english: return "Lifetime"
            }
        }
    }

    /// Показывается, только пока App Store не отдал настоящие цены. Здесь цены армянского магазина: там живёт
    /// большинство читателей, а в других странах после загрузки цена может стать только ниже, но не выше обещанной.
    /// В США год и «Навсегда» дешевле (там цена без налога), поэтому сверять числа надо со страницей apps.apple.com/am
    func fallbackPrice(for language: AppLanguage) -> String {
        switch self {
        case .monthly:
            return "$1.99"
        case .yearly:
            return "$11.99"
        case .lifetime:
            return "$39.99"
        }
    }
}

/// Режим проверки Premium для тестировщика (только TestFlight и DEBUG):
/// «Авто» — по настоящей подписке или покупке, «Free» — лимиты Free, «Pro» — Premium без покупки
enum DeveloperPremiumMode: String, CaseIterable, Identifiable {
    case auto, free, pro
    var id: String { rawValue }
}

// MARK: - Главный Менеджер Подписок (StoreKit 2 + Offline Fallback)
@MainActor
final class SubscriptionManager: ObservableObject {
    static let shared = SubscriptionManager()
    
    @Published private(set) var isPremium: Bool = false
    /// Выбранный тестировщиком режим (в App Store всегда «Авто»)
    @Published private(set) var developerMode: DeveloperPremiumMode = .auto
    @Published private(set) var products: [Product] = []
    @Published private(set) var isLoadingProducts: Bool = false
    /// Товары, на которые у этого человека действует бесплатный пробный период (App Store сам знает, пользовался ли он им)
    @Published private(set) var trialEligibleProductIds: Set<String> = []
    @Published private(set) var isPurchasing: Bool = false
    @Published var purchaseErrorMessage: String? = nil
    
    // Ограничитель бесплатных ИИ запросов (3 вопроса в день)
    private let kDailyAiDateKey = "daily_ai_last_date_key"
    private let kDailyAiCountKey = "daily_ai_usage_count_key"
    let maxFreeDailyAiQueries = 3
    
    private let kPremiumOverrideKey = "armenian_bible_is_premium_cached"
    private let kLegacyPremiumKey   = "arm_bible_premium_unlocked"   // ключ из v1.x
    private let kDebugUnlockedKey   = "k_debug_premium_unlocked"
    private let kForceFreeModeKey   = "k_dev_force_free_mode"
    private let appGroupSuite       = AppGroupConstants.activeSuiteName
    private var updateListenerTask: Task<Void, Never>? = nil
    
    /// Потокобезопасный снимок права Premium для кода вне MainActor (аудиоплеер, Команды).
    /// Актуализируется при каждом изменении статуса подписки.
    nonisolated static var premiumSnapshot: Bool {
        AppGroupConstants.sharedBool(forKey: "is_premium_active")
    }

    /// Панель тестировщика (принудительный Premium/Free, переключатель Авто/Free/Pro) есть в отладочной сборке, на симуляторе
    /// и в сборке TestFlight, собранной с флагом TESTER_PANEL (project.yml). У людей из App Store её нет даже с флагом:
    /// там чек покупок не «песочный», флаги стираются при запуске, а статус определяет только StoreKit.
    /// App Review тоже работает с «песочным» чеком и увидит панель, поэтому сборку для App Store делают БЕЗ флага.
    nonisolated static var devToolsAvailable: Bool {
        #if DEBUG || targetEnvironment(simulator) || TESTER_PANEL
        return Bundle.isTestFlightOrDebug
        #else
        return false
        #endif
    }

    /// Человек сам купил подписку или восстановил покупки: принудительный Free из панели тестировщика не должен её перекрывать
    /// (раньше он оставался включённым и после покупки, и приложение показывало Free при действующей подписке)
    private func clearDeveloperFreeMode() {
        guard Self.devToolsAvailable else { return }
        UserDefaults.standard.removeObject(forKey: kForceFreeModeKey)
        if developerMode == .free { developerMode = .auto }
    }

    /// Режим, сохранённый тестировщиком: принудительный Free, принудительный Pro или «Авто»
    private func storedDeveloperMode() -> DeveloperPremiumMode {
        guard Self.devToolsAvailable else { return .auto }
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: kForceFreeModeKey) { return .free }
        if defaults.bool(forKey: kDebugUnlockedKey) { return .pro }
        return .auto
    }

    /// Стирает следы панели разработчика, включённой в прежних версиях приложения.
    private func purgeDeveloperOverrides() {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: kDebugUnlockedKey) || defaults.bool(forKey: kForceFreeModeKey) else { return }
        defaults.removeObject(forKey: kDebugUnlockedKey)
        defaults.removeObject(forKey: kForceFreeModeKey)
        // Кэш права мог выставить сама панель — настоящий статус подтвердит StoreKit
        defaults.set(false, forKey: kPremiumOverrideKey)
    }

    private init() {
        if !Self.devToolsAvailable {
            purgeDeveloperOverrides()
        }

        // Загружаем закэшированный статус (с учётом принудительного Free-режима разработчика и старых ключей)
        let isForceFree = Self.devToolsAvailable && UserDefaults.standard.bool(forKey: kForceFreeModeKey)
        if isForceFree {
            self.isPremium = false
        } else {
            let cached    = UserDefaults.standard.bool(forKey: kPremiumOverrideKey)
            let legacyCached = UserDefaults.standard.bool(forKey: kLegacyPremiumKey)
            let debugCached = Self.devToolsAvailable && UserDefaults.standard.bool(forKey: kDebugUnlockedKey)
            self.isPremium = cached || legacyCached || debugCached
        }
        AppGroupConstants.syncToAll { defs in
            defs.set(self.isPremium, forKey: "is_premium_active")
        }
        self.developerMode = storedDeveloperMode()

        #if !targetEnvironment(simulator)
        // Запуск слушателя транзакций StoreKit 2
        updateListenerTask = listenForTransactions()
        
        // Загрузка продуктов и валидация прав
        Task {
            await requestProducts()
            await updatePurchasedStatus()
        }
        #endif
    }
    
    deinit {
        updateListenerTask?.cancel()
    }
    
    // MARK: - StoreKit 2 Transaction Listener
    
    private func listenForTransactions() -> Task<Void, Never> {
        return Task.detached { [weak self] in
            for await result in Transaction.updates {
                do {
                    let transaction = try Self.checkVerified(result)
                    await self?.updatePurchasedStatus()
                    await transaction.finish()
                } catch {
                    print("Transaction verification failed: \(error)")
                }
            }
        }
    }
    
    // MARK: - Загрузка продуктов из App Store
    
    func requestProducts() async {
        isLoadingProducts = true
        let productIds = SubscriptionPlan.allCases.map { $0.rawValue }
        
        do {
            let storeProducts = try await Product.products(for: Set(productIds))
            self.products = storeProducts.sorted { p1, p2 in
                p1.price < p2.price
            }
        } catch {
            print("Failed to fetch StoreKit products: \(error)")
        }
        
        isLoadingProducts = false
        await refreshTrialEligibility()
    }

    /// Какие товары предлагают пробный период именно этому человеку. Пока не проверено, пробного нет: лучше не пообещать,
    /// чем пообещать тому, кто им уже пользовался
    func refreshTrialEligibility() async {
        var ids = Set<String>()
        for product in products {
            guard let info = product.subscription,
                  let offer = info.introductoryOffer,
                  offer.paymentMode == .freeTrial else { continue }
            if await info.isEligibleForIntroOffer { ids.insert(product.id) }
        }
        trialEligibleProductIds = ids
    }

    /// Длина бесплатного пробного периода в днях, если он доступен этому человеку
    func trialDays(for product: Product) -> Int? {
        guard trialEligibleProductIds.contains(product.id),
              let offer = product.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        let perUnit: Int
        switch offer.period.unit {
        case .day: perUnit = 1
        case .week: perUnit = 7
        case .month: perUnit = 30
        case .year: perUnit = 365
        @unknown default: perUnit = 1
        }
        return max(1, perUnit * offer.period.value * max(1, offer.periodCount))
    }

    /// Дни пробного периода у годовой подписки (она выбрана на экране подписки по умолчанию), если он доступен этому человеку
    var yearlyTrialDays: Int? {
        products.first(where: { $0.id == SubscriptionPlan.yearly.rawValue }).flatMap { trialDays(for: $0) }
    }

    /// Во сколько процентов годовая подписка дешевле двенадцати месяцев по месячной цене; nil, если выгода меньше 5%
    /// или цены ещё не загрузились. Считается по настоящим ценам из App Store, а не зашитым в код
    var yearlySavingsPercent: Int? {
        guard let monthly = products.first(where: { $0.id == SubscriptionPlan.monthly.rawValue }),
              let yearly = products.first(where: { $0.id == SubscriptionPlan.yearly.rawValue }),
              monthly.price > 0 else { return nil }
        let full = NSDecimalNumber(decimal: monthly.price * 12).doubleValue
        let actual = NSDecimalNumber(decimal: yearly.price).doubleValue
        let percent = Int(((1 - actual / full) * 100).rounded())
        return percent >= 5 ? percent : nil
    }
    
    @Published private(set) var wasCancelled: Bool = false
    
    // MARK: - Покупка продукта
    
    func purchase(plan: SubscriptionPlan) async -> Bool {
        isPurchasing = true
        purchaseErrorMessage = nil
        wasCancelled = false
        
        // Ищем загруженный продукт
        var targetProduct = products.first(where: { $0.id == plan.rawValue })
        
        if targetProduct == nil {
            // Если в памяти нет продукта, запросим напрямую из StoreKit
            do {
                let fetched = try await Product.products(for: [plan.rawValue])
                if let first = fetched.first {
                    targetProduct = first
                    if !self.products.contains(where: { $0.id == first.id }) {
                        self.products.append(first)
                    }
                }
            } catch {
                purchaseErrorMessage = error.localizedDescription
                isPurchasing = false
                return false
            }
        }
        
        guard let product = targetProduct else {
            let lang = BibleManager.shared.appLanguage
            switch lang {
            case .armenian:
                purchaseErrorMessage = "Բաժանորդագրության տվյալները հասանելի չեն App Store-ում: Խնդրում ենք փորձել մի փոքր ուշ:"
            case .russian:
                purchaseErrorMessage = "Данные подписки временно недоступны в App Store. Пожалуйста, повторите попытку позже."
            case .english:
                purchaseErrorMessage = "Subscription product is currently unavailable in the App Store. Please try again later."
            }
            isPurchasing = false
            return false
        }
        
        return await executePurchase(product: product)
    }
    
    /// Сколько секунд окно покупки Apple было открыто и чем кончилось: «buy_cancel_0_2s», «buy_ok_5_15s» и т. п.
    /// Отмена быстрее двух секунд значит, что окно закрылось почти сразу, без человека; отмена за секунды — что человек
    /// увидел цену и закрыл окно сам. Итог и время в одном слове: статистика считает каждый параметр отдельно.
    /// Событие «feature_used» сервер уже принимает с любым коротким словом, его таблица «Функция» на странице статистики
    private static func trackPurchaseWait(_ outcome: String, seconds: TimeInterval) {
        let bucket: String
        switch seconds {
        case ..<2: bucket = "0_2s"
        case ..<5: bucket = "2_5s"
        case ..<15: bucket = "5_15s"
        default: bucket = "15s_plus"
        }
        Funnel.track("feature_used", ["feature": "buy_\(outcome)_\(bucket)"])
    }

    /// Открывает окно оплаты Apple поверх экрана, на котором сейчас человек. С iOS 17 Apple просит для приложений на iPhone
    /// указывать этот экран (purchase(confirmIn:)), вызов без него остаётся для iOS 16
    private func openPurchaseWindow(for product: Product) async throws -> Product.PurchaseResult {
        if #available(iOS 17.0, *), let scene = Self.sceneInUse {
            return try await product.purchase(confirmIn: scene)
        }
        return try await product.purchase()
    }

    private static var sceneInUse: UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.session.role == .windowApplication }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    }

    /// Есть ли у App Store действующая покупка именно этого товара
    private func ownsProduct(_ productID: String) async -> Bool {
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == productID,
               transaction.revocationDate == nil {
                return true
            }
        }
        return false
    }

    private func executePurchase(product: Product) async -> Bool {
        let ownedBefore = await ownsProduct(product.id)
        let started = Date()
        do {
            let result = try await openPurchaseWindow(for: product)
            let waited = Date().timeIntervalSince(started)

            switch result {
            case .success(let verification):
                let transaction = try Self.checkVerified(verification)
                Self.trackPurchaseWait("ok", seconds: waited)
                clearDeveloperFreeMode()
                await updatePurchasedStatus()
                await transaction.finish()
                await refreshTrialEligibility()
                isPurchasing = false
                return true
                
            case .userCancelled:
                // Разработчики жалуются Apple, что «отменено» иногда приходит и после оплаты, подтверждённой в банке.
                // Поэтому сначала спрашиваем у App Store, не появилась ли покупка
                let ownsNow = await ownsProduct(product.id)
                if ownsNow && !ownedBefore {
                    Self.trackPurchaseWait("ok", seconds: waited)
                    clearDeveloperFreeMode()
                    await updatePurchasedStatus()
                    await refreshTrialEligibility()
                    isPurchasing = false
                    return true
                }
                Self.trackPurchaseWait("cancel", seconds: waited)
                wasCancelled = true
                isPurchasing = false
                return false

            case .pending:
                Self.trackPurchaseWait("pending", seconds: waited)
                // Покупка ждёт одобрения (например, «Попросить купить» в семье): подписка откроется сама через Transaction.updates.
                // Без этого сообщения экран покупки показывал «не удалось связаться с App Store»
                purchaseErrorMessage = BibleManager.shared.appLanguage.pick(
                    hy: "Գնումը սպասում է հաստատման։ Հաստատվելուն պես Premium-ը կբացվի ինքնաբերաբար։",
                    ru: "Покупка ожидает одобрения. Как только её подтвердят, Premium откроется сам.",
                    en: "Your purchase is waiting for approval. Premium will unlock automatically once it is approved."
                )
                isPurchasing = false
                return false
                
            @unknown default:
                Self.trackPurchaseWait("other", seconds: waited)
                isPurchasing = false
                return false
            }
        } catch {
            Self.trackPurchaseWait("error", seconds: Date().timeIntervalSince(started))
            purchaseErrorMessage = error.localizedDescription
            isPurchasing = false
            return false
        }
    }
    
    // MARK: - Подтверждение подписки для сервера ИИ

    /// Подписанное Apple подтверждение действующей подписки (JWS из StoreKit 2): сервер ИИ проверяет его подпись и срок
    func currentEntitlementJWS() async -> String? {
        // Раньше уходила первая попавшаяся запись из currentEntitlements. В песочнице TestFlight (и при продлении в фоне)
        // StoreKit может отдать запись прошлого периода с уже истёкшим сроком, и сервер отвечал «expired», сколько ни покупай.
        // Теперь берём все записи подписки (действующие и последние по каждому тарифу) и отправляем ту, чей срок дальше всего
        var candidates: [VerificationResult<StoreKit.Transaction>] = []
        for await result in Transaction.currentEntitlements {
            candidates.append(result)
        }
        for plan in SubscriptionPlan.allCases {
            if let latest = await StoreKit.Transaction.latest(for: plan.rawValue) {
                candidates.append(latest)
            }
        }

        var best: (jws: String, expires: Date)?
        for result in candidates {
            guard case .verified(let transaction) = result,
                  SubscriptionPlan.allCases.contains(where: { $0.rawValue == transaction.productID }),
                  transaction.revocationDate == nil else { continue }
            // У пожизненной покупки срока нет: она действует, пока её не вернули (тогда выше сработает revocationDate)
            let isLifetime = transaction.productID == SubscriptionPlan.lifetime.rawValue
            guard let expires = isLifetime ? Date.distantFuture : transaction.expirationDate else { continue }
            if best == nil || expires > best!.expires {
                best = (result.jwsRepresentation, expires)
            }
        }
        // Если даже самая свежая запись просрочена, подписки по факту нет. Остаётся ранний покупатель платной версии
        // (у него Premium по покупке приложения), иначе вопрос уйдёт как бесплатный, а не с отказом «expired»
        guard let chosen = best, chosen.expires > Date() else { return await earlyAdopterJWS() }
        return chosen.jws
    }

    /// Ранний покупатель платной версии 1.x: Premium у него по покупке самого приложения, а не по подписке, поэтому сервер ИИ
    /// получает подписанное Apple подтверждение этой покупки. Только из App Store: в TestFlight originalAppVersion у всех «1.0»
    private func earlyAdopterJWS() async -> String? {
        #if targetEnvironment(simulator)
        return nil
        #else
        guard let result = try? await AppTransaction.shared,
              case .verified(let appTransaction) = result,
              appTransaction.environment == .production,
              isPaidEarlyAdopter(versionString: appTransaction.originalAppVersion) else { return nil }
        return result.jwsRepresentation
        #endif
    }

    // MARK: - Восстановление покупок (Restore Purchases)

    func restorePurchases() async -> Bool {
        isPurchasing = true
        purchaseErrorMessage = nil
        
        do {
            try await AppStore.sync()
            clearDeveloperFreeMode()
            await updatePurchasedStatus()
            isPurchasing = false
            return isPremium
        } catch {
            purchaseErrorMessage = error.localizedDescription
            isPurchasing = false
            return false
        }
    }
    
    // MARK: - Проверка прав (Entitlements + Grandfathering)
    
    func updatePurchasedStatus() async {
        var hasActivePremium = false
        
        // 1. Проверяем активные подписки и Lifetime покупки через StoreKit 2
        for await result in Transaction.currentEntitlements {
            do {
                let transaction = try Self.checkVerified(result)
                
                if SubscriptionPlan.allCases.contains(where: { $0.rawValue == transaction.productID }) || transaction.productID == "com.samvel.armenianbible.lifetime" {
                    if transaction.revocationDate == nil {
                        hasActivePremium = true
                    }
                }
            } catch {
                print("Failed to verify entitlement: \(error)")
            }
        }
        
        // 2. Grandfathering: пользователи купили платное приложение (v1.x) за $3 до модели подписок.
        // ВАЖНО: проверяем только для Production окружения App Store, не для Sandbox/TestFlight!
        // В TestFlight originalAppVersion возвращает "1.0" для ВСЕХ тестировщиков → ложные срабатывания.
        if !hasActivePremium {
            #if !targetEnvironment(simulator)
            do {
                let appTxResult = try await AppTransaction.shared
                let appTransaction = try Self.checkVerified(appTxResult)
                
                // Применяем grandfathering ТОЛЬКО в Production App Store
                if appTransaction.environment == .production {
                    let originalVersion = appTransaction.originalAppVersion
                    if isPaidEarlyAdopter(versionString: originalVersion) {
                        hasActivePremium = true
                    }
                }
            } catch {
                // Чек App Store не синхронизирован или ошибка верификации — пропускаем
            }
            #endif
        }
        
        // Если разработчик принудительно включил Free-режим для проверки лимитов
        if Self.devToolsAvailable && UserDefaults.standard.bool(forKey: kForceFreeModeKey) {
            self.isPremium = false
            UserDefaults.standard.set(false, forKey: kPremiumOverrideKey)
            AppGroupConstants.syncToAll { defs in
                defs.set(false, forKey: "is_premium_active")
            }
            return
        }
        
        // Проверяем, был ли активирован отладочный/пасхальный Premium
        if Self.devToolsAvailable && UserDefaults.standard.bool(forKey: kDebugUnlockedKey) {
            hasActivePremium = true
        }
        
        let changed = (self.isPremium != hasActivePremium)
        self.isPremium = hasActivePremium
        UserDefaults.standard.set(hasActivePremium, forKey: kPremiumOverrideKey)
        AppGroupConstants.syncToAll { defs in
            defs.set(hasActivePremium, forKey: "is_premium_active")
        }
        // Виджеты перезагружаем только когда право изменилось: проверка идёт при каждом выходе на передний план,
        // и без этого условия тратился бы суточный запас обновлений виджетов
        if changed {
            WidgetCenter.shared.reloadTimelines(ofKind: "BibleWidget")
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// Перепроверка прав при выходе приложения на передний план: подписка могла истечь, пока приложение жило в фоне,
    /// или быть куплена и отменена на другом устройстве. Раньше проверка шла только при запуске, покупке и восстановлении.
    func refreshEntitlements() {
        #if !targetEnvironment(simulator)
        Task { await updatePurchasedStatus() }
        #endif
    }
    
    /// Определение ранних покупателей, купивших платное приложение до перехода на подписки (< 2.0)
    private func isPaidEarlyAdopter(versionString: String) -> Bool {
        let version = versionString.trimmingCharacters(in: .whitespaces)
        guard !version.isEmpty else { return false }

        // В App Store originalAppVersion для iOS это номер сборки при первой загрузке («57»): платные версии до 2.0 это сборки до 100.
        // Раньше целое число разбиралось как «главная цифра версии» («57» < 2 неверно), и ранние покупатели не узнавались
        if let buildNum = Int(version) {
            return buildNum <= 100
        }

        // Версия с точкой («1.0», «1.9»): платные версии 1.x
        if let majorStr = version.split(separator: ".").first, let major = Int(majorStr) {
            return major < 2
        }

        return false
    }
    
    nonisolated private static func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let safe):
            return safe
        }
    }
    
    // MARK: - ОГРАНИЧИТЕЛИ (Gating Logic)
    
    /// Проверка доступа к категории экрана блокировки (Бесплатно: .pearls, Остальные: Premium)
    func canAccessLockCategory(_ category: LockScreenCategory) -> Bool {
        if isPremium { return true }
        return !category.isPremiumRequired
    }
    
    private let kDailyAiBonusKey = "daily_ai_bonus_reward_count_key"
    private let kPermanentBonusAiQuestionsKey = "permanent_bonus_ai_questions_accumulated_key"
    
    /// Накопленные ранее несгораемые бонусные вопросы (копилка за просмотр рекламы). Новые не начисляются, старые расходуются
    public var accumulatedBonusAiQuestions: Int {
        get {
            // Бесшовная миграция со старого ключа
            let legacy = UserDefaults.standard.integer(forKey: kDailyAiBonusKey)
            let stored = UserDefaults.standard.integer(forKey: kPermanentBonusAiQuestionsKey)
            if legacy > 0 && stored == 0 {
                UserDefaults.standard.set(legacy, forKey: kPermanentBonusAiQuestionsKey)
                UserDefaults.standard.set(0, forKey: kDailyAiBonusKey)
                return legacy
            }
            return stored
        }
        set {
            UserDefaults.standard.set(max(0, newValue), forKey: kPermanentBonusAiQuestionsKey)
            objectWillChange.send()
        }
    }
    
    /// Оставшиеся ежедневные бесплатные вопросы на сегодня (базовый суточный лимит)
    public var remainingDailyFreeQuestions: Int {
        if isPremium { return 999 }
        let (todayCount, _) = currentDailyAiUsage()
        return max(0, maxFreeDailyAiQueries - todayCount)
    }
    
    /// Проверка доступности ИИ-ассистента (есть ли вопросы в суточном лимите или в копилке)
    func canAskAI() -> Bool {
        if isPremium { return true }
        return remainingFreeAiQuestions > 0
    }
    
    /// Общее количество доступных вопросов к ИИ (ежедневные бесплатные + накопленные в копилке)
    var remainingFreeAiQuestions: Int {
        if isPremium { return 999 }
        return remainingDailyFreeQuestions + accumulatedBonusAiQuestions
    }
    
    /// Фиксация одного использованного вопроса к ИИ
    func recordAiQuestionUsed() {
        if isPremium { return }
        
        let (count, todayString) = currentDailyAiUsage()
        if count < maxFreeDailyAiQueries {
            // Сначала расходуется суточная бесплатная квота
            UserDefaults.standard.set(count + 1, forKey: kDailyAiCountKey)
            UserDefaults.standard.set(todayString, forKey: kDailyAiDateKey)
        } else if accumulatedBonusAiQuestions > 0 {
            // Когда суточный лимит исчерпан — списываем из накопленной копилки
            accumulatedBonusAiQuestions -= 1
        }
        objectWillChange.send()
    }
    
    private func currentDailyAiUsage() -> (count: Int, todayString: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let todayString = formatter.string(from: Date())
        
        let savedDate = UserDefaults.standard.string(forKey: kDailyAiDateKey) ?? ""
        if savedDate == todayString {
            let count = UserDefaults.standard.integer(forKey: kDailyAiCountKey)
            return (count, todayString)
        } else {
            // Новый день - сбрасывается ТОЛЬКО использованный суточный счетчик.
            // Накопленная копилка бонусов (accumulatedBonusAiQuestions) НЕ СБРАСЫВАЕТСЯ и сохраняется навсегда!
            UserDefaults.standard.set(todayString, forKey: kDailyAiDateKey)
            UserDefaults.standard.set(0, forKey: kDailyAiCountKey)
            return (0, todayString)
        }
    }
    
    /// Переключатель режима теста (только TestFlight и DEBUG): «Авто» возвращает настоящий статус по покупке,
    /// «Free» включает лимиты Free для проверки, «Pro» открывает Premium без покупки (сервер ИИ по-прежнему ждёт настоящую подписку)
    func setDeveloperMode(_ mode: DeveloperPremiumMode) {
        guard Self.devToolsAvailable else { return }
        let defaults = UserDefaults.standard
        switch mode {
        case .pro:
            defaults.set(false, forKey: kForceFreeModeKey)
            defaults.set(true, forKey: kDebugUnlockedKey)
            applyDeveloperPremium(true)
        case .free:
            defaults.set(true, forKey: kForceFreeModeKey)
            defaults.set(false, forKey: kDebugUnlockedKey)
            applyDeveloperPremium(false)
        case .auto:
            defaults.set(false, forKey: kForceFreeModeKey)
            defaults.set(false, forKey: kDebugUnlockedKey)
            // Кэш права мог выставить сам переключатель: настоящий статус подтвердит StoreKit
            defaults.set(false, forKey: kPremiumOverrideKey)
            #if targetEnvironment(simulator)
            applyDeveloperPremium(false)
            #else
            Task { await updatePurchasedStatus() }
            #endif
        }
        developerMode = mode
    }

    private func applyDeveloperPremium(_ value: Bool) {
        isPremium = value
        UserDefaults.standard.set(value, forKey: kPremiumOverrideKey)
        AppGroupConstants.syncToAll { defs in
            defs.set(value, forKey: "is_premium_active")
        }
        WidgetCenter.shared.reloadTimelines(ofKind: "BibleWidget")
        WidgetCenter.shared.reloadAllTimelines()
    }
}
