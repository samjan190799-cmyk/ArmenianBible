import SwiftUI

extension SettingsView {
    // MARK: - Настройки: система

    var systemSection: some View {
        let language = selectedLanguage
        return LuysGroup(language: language) {
            // 1. Тактильный отклик (Haptic Feedback)
            LuysToggleRow(
                symbol: "hand.tap",
                pigment: .lapis,
                title: "haptics_title".localized(for: language),
                caption: "haptics_desc".localized(for: language),
                isOn: Binding(
                    get: { isHapticsEnabled },
                    set: { newValue in
                        isHapticsEnabled = newValue
                        manager.setHapticsEnabled(newValue)
                        if newValue {
                            Haptics.impact(.light)
                        }
                    }
                )
            )
            LuysDivider(inset: 67)

            // 2. Порядок разделов на главном экране: вернуть по умолчанию
            HomeSectionOrderResetRow(language: language)
            LuysDivider(inset: 67)

            // 3. Блокировка Face ID / Touch ID
            LuysToggleRow(
                symbol: "faceid",
                pigment: .moss,
                title: "biometric_lock_title".localized(for: language),
                caption: "biometric_lock_desc".localized(for: language),
                isOn: Binding(
                    get: { isBiometricLockEnabled },
                    set: { newValue in
                        isBiometricLockEnabled = newValue
                        manager.setBiometricLockEnabled(newValue) { success in
                            if !success {
                                self.isBiometricLockEnabled = manager.isBiometricLockEnabled
                            }
                        }
                    }
                )
            )
            LuysDivider(inset: 67)

            // 4. Анонимная статистика: какие экраны открывают и где останавливаются
            LuysToggleRow(
                symbol: "chart.bar",
                pigment: .plum,
                title: language.pick(hy: "Անանուն վիճակագրություն", ru: "Анонимная статистика", en: "Anonymous statistics"),
                caption: language.pick(
                    hy: "Որ էկրաններն են բացվում: Առանց անվան, փոստի և գովազդային նույնացուցչի",
                    ru: "Какие экраны открывают и где останавливаются. Без имени, почты и рекламного идентификатора",
                    en: "Which screens are opened and where people stop. No name, email or advertising identifier"
                ),
                isOn: Binding(
                    get: { isFunnelEnabled },
                    set: { newValue in
                        isFunnelEnabled = newValue
                        UserDefaults.standard.set(newValue, forKey: Funnel.enabledKey)
                    }
                )
            )
        }
    }

    // MARK: Данные: iCloud, резервная копия, кэш

    var dataSection: some View {
        let language = selectedLanguage
        return LuysGroup(language: language) {
            // 1. Синхронизация через iCloud (по умолчанию выключена)
            LuysToggleRow(
                symbol: "icloud",
                pigment: .lapis,
                title: iCloudSyncTitle,
                caption: iCloudSyncDescription,
                isOn: Binding(
                    get: { cloudSync.isEnabled },
                    set: { newValue in
                        Haptics.impact(.light)
                        cloudSync.setEnabled(newValue)
                    }
                )
            )
            if cloudSync.isEnabled {
                HStack(spacing: 10) {
                    Text(iCloudStatusText)
                        .font(PaperFont.font(size: 13.5))
                        .foregroundColor(iCloudStatusColor)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    settingsAction(iCloudSyncNowTitle) {
                        Haptics.impact(.soft)
                        cloudSync.syncNow()
                    }
                }
                .padding(.leading, 67)
                .padding(.trailing, 16)
                .padding(.bottom, 6)
            }
            LuysDivider(inset: 67)

            // 2. Резервное копирование и экспорт
            Button {
                Haptics.impact(.soft)
                if let url = manager.generateBackupArchive() {
                    backupShareUrl = url
                    isShowingShareSheet = true
                }
            } label: {
                LuysRow(
                    title: "export_backup_title".localized(for: language),
                    caption: "export_backup_desc".localized(for: language),
                    titleSize: 16
                ) {
                    LuysIconNiche(symbol: "square.and.arrow.up", pigment: .plum)
                }
            }
            .buttonStyle(PaperRowButtonStyle())
            LuysDivider(inset: 67)

            // 3. Очистка кэша
            LuysRow(
                title: "\("cache_clear_title".localized(for: language)) · \(cacheSizeDisplay)",
                caption: "cache_clear_desc".localized(for: language),
                titleSize: 16
            ) {
                LuysIconNiche(symbol: "trash", pigment: .garnet)
            } trailing: {
                settingsAction("cache_clear_btn".localized(for: language), isDanger: true) {
                    Haptics.impact(.soft)
                    _ = manager.clearAppCache()
                    cacheSizeDisplay = manager.calculateCacheSize()
                    showToast("cache_cleared_toast".localized(for: language))
                }
            }
        }
    }

    // MARK: iCloud: подписи и статус
    private var iCloudSyncTitle: String {
        switch selectedLanguage {
        case .armenian: return "Համաժամեցում iCloud-ով"
        case .russian:  return "Синхронизация через iCloud"
        case .english:  return "iCloud Sync"
        }
    }

    private var iCloudSyncDescription: String {
        switch selectedLanguage {
        case .armenian: return "Ընտրյալները, նշումները, Մատենադարանի էջերը, ընթերցանության առաջընթացը և կարգավորումները՝ ձեր բոլոր սարքերում։ ԱԲ-ի բանալիները և գնումները չեն փոխանցվում։"
        case .russian:  return "Избранное, заметки, листы Матенадарана, прогресс чтения и настройки — на всех ваших устройствах. Ключи ИИ и покупки не передаются."
        case .english:  return "Favorites, notes, Matenadaran pages, reading progress and settings on all your devices. AI keys and purchases are not sent."
        }
    }

    private var iCloudSyncNowTitle: String {
        switch selectedLanguage {
        case .armenian: return "Համաժամեցնել"
        case .russian:  return "Синхронизировать"
        case .english:  return "Sync now"
        }
    }

    private var iCloudStatusColor: Color {
        switch cloudSync.status {
        case .unavailable, .tooLarge: return Paper.cinnabar
        case .syncing, .off: return Paper.inkSecondary
        case .idle: return Paper.moss
        }
    }

    private var iCloudStatusText: String {
        switch cloudSync.status {
        case .off:
            return ""
        case .syncing:
            switch selectedLanguage {
            case .armenian: return "Համաժամեցում…"
            case .russian:  return "Синхронизация…"
            case .english:  return "Syncing…"
            }
        case .unavailable:
            switch selectedLanguage {
            case .armenian: return "Մուտք գործեք iCloud iPhone-ի կարգավորումներում"
            case .russian:  return "Войдите в iCloud в настройках iPhone"
            case .english:  return "Sign in to iCloud in iPhone Settings"
            }
        case .tooLarge:
            switch selectedLanguage {
            case .armenian: return "Տվյալները չափազանց շատ են iCloud-ի համար"
            case .russian:  return "Слишком много данных для iCloud"
            case .english:  return "Too much data for iCloud"
            }
        case .idle(let date):
            guard let date else {
                switch selectedLanguage {
                case .armenian: return "Պատրաստ է համաժամեցման"
                case .russian:  return "Готово к синхронизации"
                case .english:  return "Ready to sync"
                }
            }
            let formatter = RelativeDateTimeFormatter()
            formatter.locale = Locale(identifier: selectedLanguage.localeCode)
            formatter.unitsStyle = .short
            let relative = formatter.localizedString(for: date, relativeTo: Date())
            switch selectedLanguage {
            case .armenian: return "Համաժամեցվել է՝ \(relative)"
            case .russian:  return "Синхронизировано: \(relative)"
            case .english:  return "Synced \(relative)"
            }
        }
    }

    // MARK: - Настройки: о приложении

    var aboutSection: some View {
        let language = selectedLanguage
        return VStack(spacing: 28) {
            VStack(spacing: 10) {
                Image(appIconManager.currentOption.assetPreviewName)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(SanctuaryPalette.border, lineWidth: 1)
                    )
                    .accessibilityHidden(true)
                LuysScreenTitle(
                    title: "Luys",
                    subtitle: "\("about_app_version".localized(for: language)) \(appVersion)",
                    language: language
                )
            }
            .padding(.top, 8)

            LuysGroup(language: language) {
                aboutRow(
                    title: language.pick(hy: "Գնահատել Luys-ը App Store-ում", ru: "Оценить Luys в App Store", en: "Rate Luys on the App Store"),
                    symbol: "star",
                    pigment: .amber
                ) {
                    Haptics.notify(.success)
                    ReviewManager.shared.openAppStoreReviewDirectly()
                }
                LuysDivider(inset: 67)
                // Открывает страницу в App Store: там сразу видно, есть ли версия новее. Проверка внутри приложения здесь
                // ничего не показывала: её окно вставало под листом настроек
                aboutRow(
                    title: language.pick(hy: "Ստուգել թարմացումները", ru: "Проверить обновления", en: "Check for updates"),
                    symbol: "arrow.triangle.2.circlepath",
                    pigment: .moss
                ) {
                    AppUpdateManager.shared.openAppStore()
                }
                LuysDivider(inset: 67)
                // Часть снимков взята по лицензии CC BY: авторов нужно называть внутри приложения
                aboutRow(title: "photo_credits_title".localized(for: language), symbol: "photo", pigment: .lapis) {
                    Haptics.impact(.light)
                    isShowingPhotoCredits = true
                }
                LuysDivider(inset: 67)
                LuysRow(title: "about_app_developer".localized(for: language), titleSize: 16) {
                    LuysIconNiche(symbol: "person", pigment: .clay)
                } trailing: {
                    Text("Samvel")
                        .font(PaperFont.font(size: 15))
                        .foregroundColor(Paper.inkSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func aboutRow(title: String, symbol: String, pigment: LuysPigment, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            LuysRow(title: title, titleSize: 16) {
                LuysIconNiche(symbol: symbol, pigment: pigment)
            }
        }
        .buttonStyle(PaperRowButtonStyle())
    }

    // MARK: - Переключатель режима теста: Авто / Free / Pro (только TestFlight и DEBUG)
    /// Показывается в самом начале экрана настроек. Вне TestFlight и DEBUG пустой
    @ViewBuilder
    var developerModeBlock: some View {
        if SubscriptionManager.devToolsAvailable {
            LuysGroup(title: "Режим теста (только TestFlight)", language: selectedLanguage) {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("Режим теста", selection: developerModeBinding) {
                        Text("Авто").tag(DeveloperPremiumMode.auto)
                        Text("Free").tag(DeveloperPremiumMode.free)
                        Text("Pro").tag(DeveloperPremiumMode.pro)
                    }
                    .pickerStyle(.segmented)
                    Text(developerModeCaption)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                LuysDivider(inset: 67)
                // У людей записка придёт сама после полуночи 1 января, а здесь её видно в любой день
                aboutRow(title: "Показать новогоднюю записку", symbol: "scroll", pigment: .garnet) {
                    Haptics.impact(.light)
                    WinterNoteWindow.shared.show()
                }
                LuysDivider(inset: 67)
                // Людям его открывает файл на сайте, а в тестовой сборке сам он не появляется
                aboutRow(title: "Показать экран обновления", symbol: "arrow.down", pigment: .lapis) {
                    Haptics.impact(.light)
                    AppUpdateManager.shared.showPreview(language: selectedLanguage)
                }
            }
        }
    }

    private var developerModeBinding: Binding<DeveloperPremiumMode> {
        Binding(
            get: { subscriptionManager.developerMode },
            set: { applyDeveloperMode($0) }
        )
    }

    private var developerModeCaption: String {
        switch subscriptionManager.developerMode {
        case .auto:
            return "Как у обычного человека: Premium только по настоящей подписке или покупке."
        case .free:
            return "Premium выключен, действуют лимиты Free. Покупка или восстановление вернут «Авто»."
        case .pro:
            return "Premium открыт без покупки. ИИ-викторина и безлимитный ИИ всё равно требуют настоящей подписки (песочница)."
        }
    }

    func applyDeveloperMode(_ mode: DeveloperPremiumMode) {
        guard SubscriptionManager.devToolsAvailable else {
            Haptics.notify(.error)
            return
        }
        subscriptionManager.setDeveloperMode(mode)
        Haptics.notify(.success)
    }
    
    /// Цитата для макета экрана блокировки. Как в самом виджете: только из тех, что помещаются целиком выбранным шрифтом
    private func lockPreviewVerse(language: AppLanguage) -> BibleVerse {
        let design = AppGroupConstants.sharedLockScreenFontDesign().fontDesign
        let pool = BibleVerse.quotes(
            for: .lockScreen, lang: language, isPremium: true,
            lockCategory: selectedLockCategory, homeCategory: selectedMediumCategory
        )
        let fitting = pool.filter { verse in
            LockQuoteCard.fitsAtSmallestSize(verse.widgetText(for: language), design: design, widget: LockWidgetPreviewScene.widgetSize)
        }
        return fitting.randomElement() ?? BibleVerse.lockQuotes[0]
    }

    // MARK: - Выбор стиха для текущего размера виджета в предпросмотре
    func pickVerseForCurrentSize(_ size: PreviewWidgetSize) {
        let lang = selectedWidgetLanguage.appLanguage ?? selectedLanguage
        // Категории экрана блокировки в предпросмотре показываем и без Premium, как раньше
        func pick(_ tier: QuoteTier) -> BibleVerse? {
            let isHomeTier = (tier == .medium || tier == .large)
            return BibleVerse.quotes(
                for: tier, lang: lang,
                isPremium: isHomeTier ? subscriptionManager.isPremium : true,
                lockCategory: selectedLockCategory,
                homeCategory: tier == .large ? selectedLargeCategory : selectedMediumCategory
            ).randomElement()
        }

        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            switch size {
            case .lockScreen:
                previewVerse = lockPreviewVerse(language: lang)
            case .small:
                previewVerse = pick(.small) ?? BibleVerse.shortPearls[0]
            case .medium:
                previewVerse = pick(.medium) ?? BibleVerse.database[1]
            case .large:
                previewVerse = pick(.large) ?? BibleVerse.database[0]
            }
        }
    }
}
