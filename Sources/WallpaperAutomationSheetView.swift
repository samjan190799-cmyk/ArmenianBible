import SwiftUI
import UIKit

// MARK: - Режимы автоматизации обоев
enum WallpaperAutomationMode: Int, CaseIterable, Identifiable {
    case photoShuffle = 0
    case shortcuts = 1
    
    var id: Int { rawValue }
    
    func title(for lang: AppLanguage) -> String {
        switch self {
        case .photoShuffle:
            switch lang {
            case .armenian: return "Հպումով (Photo Shuffle)"
            case .russian: return "По касанию (Photo Shuffle)"
            case .english: return "On Tap (Photo Shuffle)"
            }
        case .shortcuts:
            switch lang {
            case .armenian: return "Հրամաններով (Shortcuts)"
            case .russian: return "По времени (Команды)"
            case .english: return "Time (Shortcuts)"
            }
        }
    }
}

extension WallpaperAutomationMode {
    /// «По касанию», «По времени»: пояснение в скобках во вкладку не помещается
    func shortTitle(for lang: AppLanguage) -> String {
        title(for: lang).components(separatedBy: " (").first ?? title(for: lang)
    }
}

// MARK: - Модальный экран настройки автоматической смены обоев
struct WallpaperAutomationSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var manager = BibleManager.shared
    @ObservedObject private var subscriptionManager = SubscriptionManager.shared
    
    @State private var selectedMode: WallpaperAutomationMode = .photoShuffle
    @State private var selectedBatchCount: Int = 30
    @State private var isGeneratingBatch: Bool = false
    @State private var batchProgressCurrent: Int = 0
    @State private var batchProgressTotal: Int = 30
    @State private var showBatchSuccess: Bool = false
    @State private var batchErrorMessage: String? = nil
    
    @State private var isExportingSample = false
    @State private var showSampleSuccessToast = false
    @State private var isShowingPaywall = false
    
    private var language: AppLanguage {
        manager.appLanguage
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        VStack(spacing: 14) {
                            LuysIconNiche(
                                symbol: selectedMode == .photoShuffle ? "photo.on.rectangle" : "clock.arrow.circlepath",
                                pigment: selectedMode == .photoShuffle ? .lapis : .plum,
                                width: 92
                            )
                            LuysScreenTitle(
                                title: selectedMode == .photoShuffle ? photoShuffleTitle : titleText,
                                subtitle: selectedMode == .photoShuffle ? photoShuffleSubtitle : subtitleText,
                                language: language
                            )
                        }

                        LuysTabs<WallpaperAutomationMode>(
                            items: WallpaperAutomationMode.allCases.map { mode in
                                LuysTabs<WallpaperAutomationMode>.Item(value: mode, title: mode.shortTitle(for: language))
                            },
                            selection: $selectedMode
                        )
                        .disabled(isGeneratingBatch)

                        if selectedMode == .photoShuffle {
                            // Системный Photo Shuffle: по касанию или каждый час
                            photoShuffleSection
                        } else {
                            // Автоматизация через «Команды»: по расписанию
                            shortcutsSection
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 20)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    LuysBottomBar {
                        mainButton
                    }
                }
            }
            .luysToast(showSampleSuccessToast ? sampleSavedText : nil, bottom: 96)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) {
                    triggerHaptic(.light)
                    dismiss()
                }
            }
            .sheet(isPresented: $isShowingPaywall) {
                PaywallView(source: "wallpaper_auto")
            }
        }
    }

    // MARK: - Главная кнопка
    @ViewBuilder
    private var mainButton: some View {
        if selectedMode == .photoShuffle {
            Button {
                generateAlbumPack()
            } label: {
                LuysButtonLabel(
                    title: isGeneratingBatch
                        ? "\(generatingProgressText): \(batchProgressCurrent) / \(batchProgressTotal)"
                        : generateBatchButtonText,
                    isBusy: isGeneratingBatch
                )
                .monospacedDigit()
            }
            .buttonStyle(LuysButtonStyle())
            .disabled(isGeneratingBatch)
        } else {
            Button {
                triggerHaptic(.soft)
                openShortcutsApp()
            } label: {
                LuysButtonLabel(title: openShortcutsButtonText, symbol: "arrow.up.forward.app")
            }
            .buttonStyle(LuysButtonStyle())
        }
    }

    // MARK: - Секция Photo Shuffle (По касанию / Каждый час)
    private var photoShuffleSection: some View {
        VStack(spacing: 24) {
            LuysGroup(
                title: batchCountLabel,
                text: batchDescriptionText,
                language: language,
                isSheet: false
            ) {
                HStack(spacing: 8) {
                    ForEach([20, 30, 50], id: \.self) { count in
                        LuysChip(title: "\(count) \(wallpapersSuffix)", isSelected: selectedBatchCount == count) {
                            selectedBatchCount = count
                        }
                    }
                }
                .disabled(isGeneratingBatch)
            }

            if isGeneratingBatch {
                LuysProgressBar(fraction: Double(batchProgressCurrent) / Double(max(1, batchProgressTotal)), height: 5)
            }

            if let err = batchErrorMessage {
                Text(err)
                    .font(PaperFont.font(size: 14.5))
                    .foregroundColor(Paper.cinnabar)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Альбом готов: как включить его на экране блокировки
            if showBatchSuccess {
                HStack(spacing: 13) {
                    LuysIconNiche(symbol: "checkmark", pigment: .moss)
                    Text(batchSuccessMessage)
                        .font(PaperFont.font(size: 16.5, weight: .medium))
                        .foregroundColor(Paper.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 6)

                steps(
                    title: howToEnableShuffleHeader,
                    [(nil, shuffleStep1), (nil, shuffleStep2), (nil, shuffleStep3), (nil, shuffleStep4)]
                )

                Button(openPhotosAppText) {
                    triggerHaptic(.light)
                    openPhotosApp()
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary))
            }
        }
    }

    // MARK: - Секция Shortcuts (По времени суток)
    private var shortcutsSection: some View {
        VStack(spacing: 18) {
            steps(
                title: nil,
                [(step1Title, step1Desc), (step2Title, step2Desc), (step3Title, step3Desc)]
            )

            Button {
                triggerHaptic(.light)
                generateAndSaveSample()
            } label: {
                LuysButtonLabel(title: testSampleButtonText, isBusy: isExportingSample)
            }
            .buttonStyle(LuysButtonStyle(kind: .secondary))
            .disabled(isExportingSample)
        }
    }

    // MARK: - Шаги по порядку
    private func steps(title: String?, _ items: [(title: String?, text: String)]) -> some View {
        LuysGroup(title: title, language: language) {
            ForEach(items.indices, id: \.self) { index in
                stepRow(number: index + 1, title: items[index].title, text: items[index].text)
                if index < items.count - 1 {
                    LuysDivider(inset: 65)
                }
            }
        }
    }

    private func stepRow(number: Int, title: String?, text: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            LuysNiche(pigment: .lapis, width: 36) {
                Text("\(number)")
                    .font(PaperFont.font(size: 15, weight: .semibold))
            }
            VStack(alignment: .leading, spacing: 3) {
                if let title {
                    Text(title)
                        .font(PaperFont.font(size: 16.5, weight: .medium))
                        .foregroundColor(Paper.ink)
                }
                Text(text)
                    .font(PaperFont.font(size: title == nil ? 16 : 14.5))
                    .foregroundColor(title == nil ? Paper.ink : Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(title == nil ? 16 : 14.5, line: 1.4, language: language))
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Действия
    private func generateAlbumPack() {
        guard !isGeneratingBatch else { return }
        isGeneratingBatch = true
        showBatchSuccess = false
        batchErrorMessage = nil
        batchProgressCurrent = 0
        batchProgressTotal = selectedBatchCount
        
        triggerHaptic(.soft)
        
        Task { @MainActor in
            do {
                _ = try await BibleWallpaperGenerator.shared.exportBatchToPhotoAlbum(
                    count: selectedBatchCount,
                    language: language
                ) { current, total in
                    batchProgressCurrent = current
                    batchProgressTotal = total
                    if current % 5 == 0 || current == total {
                        triggerHaptic(.light)
                    }
                }
                
                isGeneratingBatch = false
                showBatchSuccess = true
                
                Haptics.notify(.success)
            } catch {
                isGeneratingBatch = false
                batchErrorMessage = error.localizedDescription
                Haptics.notify(.error)
            }
        }
    }
    
    private func openShortcutsApp() {
        if let url = URL(string: "shortcuts://"), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else if let appStoreURL = URL(string: "https://apps.apple.com/app/shortcuts/id915254992") {
            UIApplication.shared.open(appStoreURL)
        }
    }
    
    private func openPhotosApp() {
        if let url = URL(string: "photos-redirect://"), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        }
    }
    
    private func generateAndSaveSample() {
        isExportingSample = true
        
        Task { @MainActor in
            let image = BibleWallpaperGenerator.shared.generateWallpaperImage(verse: manager.currentVerse)
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
            
            isExportingSample = false
            Haptics.notify(.success)
            
            showSampleSuccessToast = true
            
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            showSampleSuccessToast = false
        }
    }
    
    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        Haptics.impact(style)
    }
    
    // MARK: - Локализация текстов (Photo Shuffle)
    private var photoShuffleTitle: String {
        switch language {
        case .armenian: return "Պաստառների Ալբոմ (Photo Shuffle)"
        case .russian: return "Альбом для Экрана Блокировки"
        case .english: return "Lock Screen Album (Photo Shuffle)"
        }
    }
    
    private var photoShuffleSubtitle: String {
        switch language {
        case .armenian: return "Ստեղծեք տողերի ալբոմ Լուսանկարներում և միացրեք փոփոխությունը հպումով կամ ամեն ժամ"
        case .russian: return "Создайте альбом с цитатами в Фото и настройте авто-смену по касанию экрана или каждый час"
        case .english: return "Create verse album in Photos and enable shuffle on tap or hourly on Lock Screen"
        }
    }
    
    private var batchCountLabel: String {
        switch language {
        case .armenian: return "Պաստառների քանակը"
        case .russian: return "Размер коллекции обоев"
        case .english: return "Wallpaper Pack Size"
        }
    }
    
    private var wallpapersSuffix: String {
        switch language {
        case .armenian: return "հատ"
        case .russian: return "обоев"
        case .english: return "wallpapers"
        }
    }
    
    private var batchDescriptionText: String {
        switch language {
        case .armenian: return "Հավելվածը կստեղծի տարբեր գեղարվեստական ֆոներով (Արարատ, Տաթև, Խաչքար, Մագաղաթ և այլն) տողերի ալբոմ «Armenian Bible» անունով ձեր Լուսանկարներում։"
        case .russian: return "Приложение создаст альбом «Armenian Bible» в Фото с разными стихами и уникальными фонами (Арарат, Татев, Хачкар, Пергамент, Вифлеем и др.)."
        case .english: return "The app will generate an \"Armenian Bible\" album in your Photos with unique verses and backgrounds (Ararat, Tatev, Khachkar, Parchment, etc.)."
        }
    }
    
    private var generateBatchButtonText: String {
        switch language {
        case .armenian: return "Ստեղծել Ալբոմը Լուսանկարներում"
        case .russian: return "Сгенерировать альбом в Фото"
        case .english: return "Generate Album in Photos"
        }
    }
    
    private var generatingProgressText: String {
        switch language {
        case .armenian: return "Պահպանում ալբոմում"
        case .russian: return "Создание обоев"
        case .english: return "Generating wallpapers"
        }
    }
    
    private var batchSuccessMessage: String {
        switch language {
        case .armenian: return "«Armenian Bible» ալբոմը հաջողությամբ պահպանվեց!"
        case .russian: return "Альбом «Armenian Bible» успешно сохранен в Фото!"
        case .english: return "\"Armenian Bible\" album successfully saved to Photos!"
        }
    }
    
    private var howToEnableShuffleHeader: String {
        switch language {
        case .armenian: return "Ինչպես միացնել հպումով փոփոխությունը"
        case .russian: return "Как включить смену по касанию на iPhone"
        case .english: return "How to enable On Tap shuffle on iPhone"
        }
    }
    
    private var shuffleStep1: String {
        switch language {
        case .armenian: return "Պահեք մատը Կողպեքրանի վրա և սեղմեք «+» (Նոր պաստառներ):"
        case .russian: return "Зажмите экран блокировки и нажмите «+» (Новые обои)."
        case .english: return "Touch and hold Lock Screen, then tap \"+\" (Add New)."
        }
    }
    
    private var shuffleStep2: String {
        switch language {
        case .armenian: return "Վերևում ընտրեք «Ֆոտոների խառնում» (Photo Shuffle):"
        case .russian: return "Вверху выберите «Перемешивание фото» (Photo Shuffle)."
        case .english: return "Tap \"Photo Shuffle\" at the top of the wallpaper gallery."
        }
    }
    
    private var shuffleStep3: String {
        switch language {
        case .armenian: return "«Հաճախականություն» բաժնում ընտրեք «Հպումով» (On Tap) կամ «Ամեն ժամ»:"
        case .russian: return "В «Частота перемешивания» выберите «При касании» (On Tap) или «Каждый час»."
        case .english: return "Set Shuffle Frequency to \"On Tap\" or \"Hourly\"."
        }
    }
    
    private var shuffleStep4: String {
        switch language {
        case .armenian: return "Ընտրեք «Ալբոմ» → «Armenian Bible» և սեղմեք «Կատարված է»:"
        case .russian: return "Нажмите «Альбом» → выберите «Armenian Bible» и нажмите «Готово»!"
        case .english: return "Select Album → choose \"Armenian Bible\" and tap Done!"
        }
    }
    
    private var openPhotosAppText: String {
        switch language {
        case .armenian: return "Բացել «Լուսանկարներ» հավելվածը"
        case .russian: return "Открыть приложение «Фото»"
        case .english: return "Open Photos App"
        }
    }
    
    // MARK: - Локализация текстов (Shortcuts)
    private var titleText: String {
        switch language {
        case .armenian: return "Ամենօրյա Ավտո-Պաստառներ"
        case .russian: return "Ежедневная авто-смена обоев"
        case .english: return "Daily Auto-Wallpaper"
        }
    }
    
    private var subtitleText: String {
        switch language {
        case .armenian: return "Ձեր Կողպման էկրանը ամեն առավոտ կթարմացվի նոր ոգեշնչող աստվածաշնչյան տողով"
        case .russian: return "Экран блокировки будет автоматически обновляться новым стихом каждое утро через Команды iOS"
        case .english: return "Your Lock Screen will automatically update with a new Bible verse every morning via iOS Shortcuts"
        }
    }
    
    private var step1Title: String {
        switch language {
        case .armenian: return "Ստեղծեք Ավտոմատացում"
        case .russian: return "Создайте автоматизацию"
        case .english: return "Create Automation"
        }
    }
    
    private var step1Desc: String {
        switch language {
        case .armenian: return "Բացեք «Հրամաններ» հավելվածը → Ավտոմատացում → Ընտրեք «Օրվա ժամ» (օրինակ՝ 08:00)"
        case .russian: return "В приложении «Команды» перейдите в «Автоматизация» → «Время суток» (например, 08:00)"
        case .english: return "In Shortcuts app open \"Automation\" tab → \"Time of Day\" (e.g. 08:00 AM)"
        }
    }
    
    private var step2Title: String {
        switch language {
        case .armenian: return "Ընտրեք Armenian Bible"
        case .russian: return "Выберите действие"
        case .english: return "Choose Armenian Bible action"
        }
    }
    
    private var step2Desc: String {
        switch language {
        case .armenian: return "Ավելացրեք գործողություն՝ «Ստանալ պաստառը տողով» Armenian Bible-ից"
        case .russian: return "Добавьте действие: «Получить обои со стихом» из приложения Armenian Bible"
        case .english: return "Add action: \"Get Bible Verse Wallpaper\" from Armenian Bible"
        }
    }
    
    private var step3Title: String {
        switch language {
        case .armenian: return "Տեղադրել Կողպման էկրանին"
        case .russian: return "Установить обои"
        case .english: return "Set Wallpaper"
        }
    }
    
    private var step3Desc: String {
        switch language {
        case .armenian: return "Ավելացրեք համակարգային գործողություն՝ «Տեղադրել Պաստառ» և անջատեք «Հարցնել գործարկումից առաջ»"
        case .russian: return "Добавьте системное действие «Установить обои» и отключите «Спрашивать до запуска»"
        case .english: return "Add system action \"Set Wallpaper\" and toggle off \"Ask Before Running\""
        }
    }
    
    private var openShortcutsButtonText: String {
        switch language {
        case .armenian: return "Բացել «Հրամաններ» հավելվածը"
        case .russian: return "Открыть приложение «Команды»"
        case .english: return "Open Shortcuts App"
        }
    }
    
    private var testSampleButtonText: String {
        switch language {
        case .armenian: return "Փորձարկել և պահպանել նմուշը Լուսանկարներում"
        case .russian: return "Проверить и сохранить образец в Фото"
        case .english: return "Generate & Save Sample to Photos"
        }
    }
    
    private var sampleSavedText: String {
        switch language {
        case .armenian: return "Օրինակը հաջողությամբ պահպանվեց Լուսանկարներում"
        case .russian: return "Образец обоев сохранен в Фотопленку!"
        case .english: return "Sample wallpaper saved to Photos!"
        }
    }
}
