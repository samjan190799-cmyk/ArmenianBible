import SwiftUI
import UIKit

// MARK: - Модель конфигурации версии приложения
struct AppVersionConfig: Codable, Sendable {
    let minVersion: String
    let latestVersion: String
    let forceUpdate: Bool
    let updateUrl: String?
    let titleHy: String?
    let titleRu: String?
    let titleEn: String?
    let messageHy: String?
    let messageRu: String?
    let messageEn: String?
    
    enum CodingKeys: String, CodingKey {
        case minVersion = "min_version"
        case latestVersion = "latest_version"
        case forceUpdate = "force_update"
        case updateUrl = "update_url"
        case titleHy = "title_hy"
        case titleRu = "title_ru"
        case titleEn = "title_en"
        case messageHy = "message_hy"
        case messageRu = "message_ru"
        case messageEn = "message_en"
    }
}

/// Версия, которая сейчас лежит в App Store, и с какой iOS она ставится
struct AppStoreRelease: Sendable {
    let version: String
    let minimumSystem: String
}

// MARK: - Менеджер Принудительного Обновления (Force Update Manager)
/// Обязательное обновление включается без новой сборки: файлом версий на сайте (`min_version`). Каждый, кто войдёт
/// с версией старше, увидит экран, с которого можно только обновиться (AppUpdateWindow.swift). Экран появляется, только если
/// App Store уже отдаёт нужную версию и на этот iPhone она встанет: иначе человек остался бы перед закрытым приложением.
@MainActor
final class AppUpdateManager: ObservableObject {
    static let shared = AppUpdateManager()
    
    /// Ссылка на приложение в App Store
    let appStoreURL: URL = URL(string: "https://apps.apple.com/app/id6790569890")!
    
    /// URL удаленного конфигуратора версий на GitHub Pages
    private let remoteConfigURL = URL(string: "https://samjan190799-cmyk.github.io/armenianbible-version.json")!
    
    /// Без обновления дальше нельзя: экран обновления стоит поверх всего приложения
    @Published private(set) var isForceUpdateRequired: Bool = false
    
    /// Какие версии называет экран обновления: установленная и та, что лежит в App Store
    @Published private(set) var installedVersion: String = ""
    @Published private(set) var availableVersion: String = ""

    /// В App Store вышла версия новее, но обновление не обязательно: показывается закрываемое окно с «Позже»
    @Published var isSoftUpdateSuggested: Bool = false

    /// Окно «вышла новая версия» не чаще раза в три дня на каждую версию
    private func shouldSuggest(version: String) -> Bool {
        let key = "soft_update_dismissed_\(version)"
        guard let last = UserDefaults.standard.object(forKey: key) as? Date else { return true }
        return Date().timeIntervalSince(last) > 3 * 86_400
    }

    /// Человек нажал «Позже» или «Обновить»: до следующих трёх дней не напоминаем
    func dismissSoftUpdate() {
        UserDefaults.standard.set(Date(), forKey: "soft_update_dismissed_\(availableVersion)")
        isSoftUpdateSuggested = false
    }
    
    /// Определяет, запущено ли приложение в среде TestFlight, на симуляторе или в отладочной сборке.
    /// В TestFlight и при разработке принудительное обновление никогда не блокирует пользователя.
    var isTestFlightOrDebug: Bool {
        Bundle.isTestFlightOrDebug
    }
    
    /// Текущая установленная версия
    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "4.2.1"
    }
    
    /// Заголовок окна обновления в зависимости от языка
    @Published var updateTitle: String = ""
    
    /// Текст сообщения обновления
    @Published var updateMessage: String = ""
    
    private var isChecking: Bool = false
    
    private init() {}
    
    // MARK: - Проверка обновлений
    func checkForUpdates(language: AppLanguage = .armenian) {
        // В TestFlight, на симуляторе или при локальной отладке экран сам никогда не показывается. Открытый кнопкой
        // тестовой сборки закрывается, когда в приложение вернулись
        if isTestFlightOrDebug {
            isForceUpdateRequired = false
            return
        }
        
        guard !isChecking else { return }
        isChecking = true
        
        Task { [weak self] in
            guard let self = self else { return }
            defer { self.isChecking = false }
            
            // Файл на сайте говорит, до какой версии обязаны обновиться все, App Store — что в нём лежит на самом деле
            async let remoteConfig = self.fetchRemoteConfig()
            async let storeRelease = self.fetchStoreRelease()
            let config = await remoteConfig
            let store = await storeRelease
            
            if let config {
                if let needed = self.requiredVersion(in: config) {
                    // App Store не ответил: ни закрывать приложение наугад, ни открывать закрытое нельзя
                    guard let store else { return }
                    if self.isInstallable(store), !AppUpdateManager.isVersion(store.version, olderThan: needed) {
                        self.installedVersion = self.currentVersion
                        self.availableVersion = store.version
                        self.configureLocalizedTexts(config: config, language: language)
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                            self.isForceUpdateRequired = true
                        }
                        return
                    }
                }
                // Обновляться не обязательно, обязательность сняли, или обновиться пока не на что
                self.isForceUpdateRequired = false
            }
            
            // Блокировать приложение, потому что в магазине «просто есть версия новее», нельзя: после каждого выпуска
            // все остальные оказывались запертыми без кнопки «позже», включая подписчиков, а при повышении минимальной iOS
            // старые устройства запирались бы навсегда. Блокирует только файл на сайте (выше), здесь — обычное предложение
            // обновиться, которое можно закрыть.
            if !self.isForceUpdateRequired, let store, self.isInstallable(store),
               AppUpdateManager.isVersion(self.currentVersion, olderThan: store.version) {
                self.availableVersion = store.version
                if self.shouldSuggest(version: store.version) {
                    self.isSoftUpdateSuggested = true
                }
            }
        }
    }
    
    /// До какой версии обязан обновиться этот человек. nil, если ни до какой
    private func requiredVersion(in config: AppVersionConfig) -> String? {
        if config.forceUpdate, AppUpdateManager.isVersion(currentVersion, olderThan: config.latestVersion) {
            return config.latestVersion
        }
        return AppUpdateManager.isVersion(currentVersion, olderThan: config.minVersion) ? config.minVersion : nil
    }
    
    /// Версия из App Store встанет на это устройство
    private func isInstallable(_ release: AppStoreRelease) -> Bool {
        !AppUpdateManager.isVersion(UIDevice.current.systemVersion, olderThan: release.minimumSystem)
    }
    
    // MARK: - Показ в тестовой сборке
    /// Тот же экран, что увидят люди, когда обновление сделают обязательным. «Текущая» версия на нём та, что сейчас у людей
    /// из App Store, а «новая» та, что установлена здесь. Открывает его только кнопка в Настройках, поэтому его можно закрыть
    func showPreview(language: AppLanguage) {
        guard SubscriptionManager.devToolsAvailable, !isChecking else { return }
        isChecking = true
        Task { [weak self] in
            guard let self = self else { return }
            defer { self.isChecking = false }
            async let remoteConfig = self.fetchRemoteConfig()
            async let storeRelease = self.fetchStoreRelease()
            let config = await remoteConfig
            let store = await storeRelease
            if let config {
                self.configureLocalizedTexts(config: config, language: language)
            }
            self.installedVersion = store?.version ?? self.currentVersion
            self.availableVersion = self.currentVersion
            self.isForceUpdateRequired = true
        }
    }
    
    func closePreview() {
        guard SubscriptionManager.devToolsAvailable else { return }
        isForceUpdateRequired = false
    }
    
    // MARK: - Загрузка удаленного конфига
    private func fetchRemoteConfig() async -> AppVersionConfig? {
        do {
            var request = URLRequest(url: remoteConfigURL)
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            request.timeoutInterval = 6.0
            
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                return nil
            }
            return try JSONDecoder().decode(AppVersionConfig.self, from: data)
        } catch {
            return nil
        }
    }
    
    // MARK: - Запрос версии в iTunes Lookup API
    private func fetchStoreRelease() async -> AppStoreRelease? {
        guard let url = URL(string: "https://itunes.apple.com/lookup?bundleId=com.samvel.armenianbible") else {
            return nil
        }
        
        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            request.timeoutInterval = 6.0
            
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                return nil
            }
            
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let results = json["results"] as? [[String: Any]],
               let first = results.first,
               let version = first["version"] as? String {
                return AppStoreRelease(version: version, minimumSystem: first["minimumOsVersion"] as? String ?? "0")
            }
        } catch {
            return nil
        }
        return nil
    }
    
    // MARK: - Локализация текстов
    private func configureLocalizedTexts(config: AppVersionConfig, language: AppLanguage) {
        switch language {
        case .armenian:
            self.updateTitle = config.titleHy ?? "Պարտադիր թարմացում"
            self.updateMessage = config.messageHy ?? "Հավելվածի նոր տարբերակը հասանելի է App Store-ում: Խնդրում ենք թարմացնել՝ շարունակելու համար:"
        case .russian:
            self.updateTitle = config.titleRu ?? "Требуется обновление"
            self.updateMessage = config.messageRu ?? "Доступна новая версия приложения Luys в App Store. Пожалуйста, обновите приложение, чтобы продолжить использование."
        case .english:
            self.updateTitle = config.titleEn ?? "Update Required"
            self.updateMessage = config.messageEn ?? "A new version of Luys is available on the App Store. Please update to continue using the app."
        }
    }
    
    // MARK: - Переход в App Store для обновления
    func openAppStore() {
        Haptics.notify(.success)
        
        if UIApplication.shared.canOpenURL(appStoreURL) {
            UIApplication.shared.open(appStoreURL, options: [:], completionHandler: nil)
        }
    }
    
    // MARK: - Семантическое сравнение версий
    /// Возвращает true если v1 строго меньше v2 (например, "2.3" < "2.4")
    static func isVersion(_ v1: String, olderThan v2: String) -> Bool {
        let parts1 = v1.split(separator: ".").compactMap { Int($0) }
        let parts2 = v2.split(separator: ".").compactMap { Int($0) }
        
        let maxCount = max(parts1.count, parts2.count)
        for i in 0..<maxCount {
            let p1 = i < parts1.count ? parts1[i] : 0
            let p2 = i < parts2.count ? parts2[i] : 0
            if p1 < p2 { return true }
            if p1 > p2 { return false }
        }
        return false
    }
}

// MARK: - Полноэкранный Экран Блокировки Обновления (Force Update Overlay)
/// Блокирует использование приложения до обновления до актуальной версии
struct ForceUpdateOverlayView: View {
    @ObservedObject private var updateManager = AppUpdateManager.shared
    @ObservedObject private var manager = BibleManager.shared
    
    var body: some View {
        let language = manager.appLanguage
        ZStack {
            Paper.scrim
                .ignoresSafeArea()
            
            VStack(spacing: 18) {
                LuysIconNiche(symbol: "arrow.down", pigment: .lapis, width: 84)
                    .padding(.top, 4)
                
                LuysScreenTitle(
                    title: updateManager.updateTitle.isEmpty ? defaultTitle : updateManager.updateTitle,
                    subtitle: updateManager.updateMessage.isEmpty ? defaultMessage : updateManager.updateMessage,
                    language: language
                )
                
                // Сравнение версий
                HStack(spacing: 18) {
                    version(currentVersionLabel, updateManager.installedVersion, color: Paper.ink)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Paper.gold)
                        .accessibilityHidden(true)
                    version(newVersionLabel, updateManager.availableVersion, color: Paper.gold)
                }
                
                // Главная обязательная кнопка «Обновить в App Store»
                VStack(spacing: 10) {
                    Button(updateButtonText) {
                        updateManager.openAppStore()
                    }
                    .buttonStyle(LuysButtonStyle())
                    if SubscriptionManager.devToolsAvailable {
                        Button("Закрыть (только в тестовой сборке)") {
                            updateManager.closePreview()
                        }
                        .buttonStyle(LuysButtonStyle(kind: .secondary))
                    }
                }
                .padding(.top, 4)
            }
            .padding(24)
            .frame(maxWidth: 420)
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Paper.page))
            .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(SanctuaryPalette.border, lineWidth: 1))
            .winterDrift(cornerRadius: 28)
            .shadow(color: Paper.shadow, radius: 30, y: 15)
            .padding(.horizontal, 24)
        }
    }
    
    private func version(_ label: String, _ number: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(PaperFont.font(size: 13))
                .foregroundColor(Paper.inkSecondary)
            Text(number)
                .font(PaperFont.font(size: 17, weight: .semibold))
                .foregroundColor(color)
        }
        .accessibilityElement(children: .combine)
    }
    
    // MARK: - Локализованные надписи
    private var defaultTitle: String {
        switch manager.appLanguage {
        case .armenian: return "Պարտադիր թարմացում"
        case .russian:  return "Требуется обновление"
        case .english:  return "Update Required"
        }
    }
    
    private var defaultMessage: String {
        switch manager.appLanguage {
        case .armenian: return "Շարունակելու համար անհրաժեշտ է թարմացնել Luys հավելվածը App Store-ում:"
        case .russian:  return "Для продолжения использования необходимо обновить приложение Luys в App Store."
        case .english:  return "Please update Luys to the latest version on the App Store to continue."
        }
    }
    
    private var currentVersionLabel: String {
        switch manager.appLanguage {
        case .armenian: return "Ընթացիկ"
        case .russian:  return "Текущая"
        case .english:  return "Current"
        }
    }
    
    private var newVersionLabel: String {
        switch manager.appLanguage {
        case .armenian: return "Նոր տարբերակ"
        case .russian:  return "Новая"
        case .english:  return "New"
        }
    }
    
    private var updateButtonText: String {
        switch manager.appLanguage {
        case .armenian: return "Թարմացնել App Store-ում"
        case .russian:  return "Обновить в App Store"
        case .english:  return "Update on App Store"
        }
    }
}
