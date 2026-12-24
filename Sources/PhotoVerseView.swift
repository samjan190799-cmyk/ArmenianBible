import SwiftUI
import PhotosUI
import Photos

// MARK: - Экран «Стих по фото»
/// Человек выбирает снимок, телефон узнаёт, что на нём (PhotoVerseEngine.swift), приложение подбирает стих
/// и рисует открытку (PhotoVerseCard.swift). Фото никуда не отправляется. Бесплатно, без подписки.
struct PhotoVerseView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var manager = BibleManager.shared

    private enum Phase {
        case empty, loading, ready, failed
    }

    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var phase: Phase = .empty
    @State private var photo: UIImage? = nil
    @State private var themes: [PhotoTheme] = []
    @State private var verses: [BibleVerse] = []
    @State private var verseIndex = 0
    @State private var card: UIImage? = nil
    @State private var shareItems: [Any] = []
    @State private var isSharing = false
    @State private var toast: String? = nil

    private var language: AppLanguage { manager.appLanguage }

    private var currentVerse: BibleVerse? {
        verses.indices.contains(verseIndex) ? verses[verseIndex] : nil
    }

    private var currentText: String {
        guard let verse = currentVerse else { return "" }
        return VerseTextCleaner.clean(verse.text(for: language))
    }

    private var currentReference: String {
        currentVerse?.reference(for: language) ?? ""
    }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                LuysSheetBar(title: phase == .ready ? title : "", language: language) {
                    dismiss()
                }

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        switch phase {
                        case .empty, .failed:
                            introContent
                        case .loading:
                            loadingContent
                        case .ready:
                            readyContent
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if phase != .loading {
                        LuysBottomBar {
                            mainButton
                        }
                    }
                }
            }
        }
        .luysToast(toast, bottom: 96)
        .onChange(of: pickerItem) { item in
            guard let item else { return }
            load(item)
        }
        .onAppear {
            Funnel.track("feature_used", ["feature": "photo_verse_opened"])
        }
        .sheet(isPresented: $isSharing) {
            ActivityView(activityItems: shareItems)
        }
    }

    // MARK: Шапка
    private var title: String {
        language.pick(hy: "Տող լուսանկարից", ru: "Стих по фото", en: "Verse from a photo")
    }

    /// Сначала выбрать снимок, потом поделиться готовой открыткой
    @ViewBuilder
    private var mainButton: some View {
        if phase == .ready {
            Button {
                share()
            } label: {
                LuysButtonLabel(
                    title: language.pick(hy: "Կիսվել քարտով", ru: "Поделиться карточкой", en: "Share the card"),
                    symbol: "square.and.arrow.up"
                )
            }
            .buttonStyle(LuysButtonStyle())
        } else {
            PhotosPicker(selection: $pickerItem, matching: .images) {
                LuysButtonLabel(
                    title: language.pick(hy: "Ընտրել լուսանկար", ru: "Выбрать фото", en: "Choose a photo"),
                    symbol: "photo"
                )
            }
            .buttonStyle(LuysButtonStyle())
        }
    }

    // MARK: Выбор фото
    private var introContent: some View {
        VStack(spacing: 22) {
            LuysScreenHeader(
                art: .photoVerse,
                title: title,
                subtitle: language.pick(
                    hy: "Կընտրենք տող՝ ըստ նկարում եղածի՝ լեռներ, երկինք, ճանապարհ, մարդիկ",
                    ru: "Подберём стих под то, что на снимке: горы, небо, дорога, люди",
                    en: "We'll find a verse that fits what's in the picture: mountains, sky, a road, people"
                ),
                language: language,
                nicheWidth: 150
            )

            if phase == .failed {
                Text(language.pick(hy: "Չհաջողվեց բացել լուսանկարը", ru: "Не удалось открыть это фото", en: "Couldn't open this photo"))
                    .font(PaperFont.font(size: 15.5, weight: .medium))
                    .foregroundColor(Paper.cinnabar)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            privacyNote
        }
        .padding(.top, 28)
    }

    private var loadingContent: some View {
        VStack(spacing: 16) {
            ProgressView()
                .tint(Paper.gold)
            Text(language.pick(hy: "Դիտում եմ լուսանկարը…", ru: "Смотрю на фото…", en: "Looking at the photo…"))
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 140)
    }

    // MARK: Готовая открытка
    private var readyContent: some View {
        VStack(spacing: 20) {
            VStack(spacing: 12) {
                if let card {
                    Image(uiImage: card)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .shadow(color: Paper.shadow, radius: 14, y: 6)
                        .accessibilityLabel(Text(currentText + " " + currentReference))
                }

                if !themes.isEmpty {
                    Text(themesLine)
                        .font(PaperFont.font(size: 14.5))
                        .foregroundColor(Paper.inkSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 12) {
                if verses.count > 1 {
                    Button {
                        nextVerse()
                    } label: {
                        LuysButtonLabel(
                            title: language.pick(hy: "Այլ տող", ru: "Другой стих", en: "Another verse"),
                            symbol: "arrow.triangle.2.circlepath"
                        )
                    }
                    .buttonStyle(LuysButtonStyle(kind: .secondary))
                }

                Button {
                    save()
                } label: {
                    LuysButtonLabel(
                        title: language.pick(hy: "Պահպանել", ru: "Сохранить", en: "Save"),
                        symbol: "square.and.arrow.down"
                    )
                }
                .buttonStyle(LuysButtonStyle(kind: .secondary))
            }

            LuysGroup(language: language) {
                Button {
                    askGuide()
                } label: {
                    LuysRow(title: language.pick(
                        hy: "Հարցնել Օգնականին այս տողի մասին",
                        ru: "Спросить Проводника про этот стих",
                        en: "Ask the AI Guide about this verse"
                    )) {
                        LuysIconNiche(symbol: "sparkles", pigment: .plum)
                    }
                }
                .buttonStyle(PaperRowButtonStyle())

                LuysDivider(inset: 67)

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    LuysRow(title: language.pick(hy: "Ընտրել այլ լուսանկար", ru: "Выбрать другое фото", en: "Choose another photo")) {
                        LuysIconNiche(symbol: "photo", pigment: .lapis)
                    }
                }
                .buttonStyle(PaperRowButtonStyle())
            }

            privacyNote
        }
        .padding(.top, 4)
    }

    /// «На фото: горы, небо»
    private var themesLine: String {
        language.pick(hy: "Լուսանկարում՝ ", ru: "На фото: ", en: "In the photo: ")
            + themes.map { $0.title(language).lowercased() }.joined(separator: ", ")
    }

    private var privacyNote: some View {
        Text(language.pick(
            hy: "Ճանաչումը կատարվում է հեռախոսում։ Լուսանկարը ոչ մի տեղ չի ուղարկվում։",
            ru: "Распознавание идёт на телефоне. Фото никуда не отправляется.",
            en: "Recognition happens on your phone. The photo is never uploaded."
        ))
        .font(PaperFont.font(size: 13))
        .foregroundColor(Paper.inkSecondary)
        .lineSpacing(AIChatText.spacing(13, line: 1.4, language: language))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 10)
    }

    // MARK: Действия
    private func load(_ item: PhotosPickerItem) {
        // Выбор сбрасывается, чтобы тот же снимок можно было выбрать ещё раз
        pickerItem = nil
        phase = .loading
        Funnel.track("feature_used", ["feature": "photo_verse_picked"])
        Task { @MainActor in
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = await PhotoVerseImage.prepare(data) else {
                phase = .failed
                return
            }
            let found = await PhotoVerseEngine.analyze(image)
            let list = PhotoVerseEngine.verses(for: found, language: language)
            guard !list.isEmpty else {
                phase = .failed
                return
            }
            photo = image
            themes = found
            verses = list
            verseIndex = 0
            renderCard()
            phase = .ready
            Haptics.notify(.success)
            Funnel.track("feature_used", ["feature": "photo_verse_ready"])
        }
    }

    private func renderCard() {
        guard let photo, currentVerse != nil else { return }
        card = PhotoVerseCardRenderer.render(photo: photo, text: currentText, reference: currentReference)
    }

    private func nextVerse() {
        guard verses.count > 1 else { return }
        Haptics.impact(.light)
        verseIndex = (verseIndex + 1) % verses.count
        renderCard()
        Funnel.track("feature_used", ["feature": "photo_verse_next"])
    }

    private func share() {
        guard let card else { return }
        Haptics.impact(.light)
        var items: [Any] = [card]
        if let url = URL(string: "https://apps.apple.com/app/id\(ReviewManager.shared.appStoreID)") {
            items.append(url)
        }
        shareItems = items
        isSharing = true
        Funnel.track("feature_used", ["feature": "photo_verse_shared"])
        ReviewManager.shared.recordPositiveAction()
    }

    private func save() {
        guard let card else { return }
        Haptics.impact(.light)
        Funnel.track("feature_used", ["feature": "photo_verse_saved"])
        let savedText = language.pick(hy: "Պահվեց Լուսանկարներում", ru: "Сохранено в Фото", en: "Saved to Photos")
        let deniedText = language.pick(
            hy: "Թույլատրեք մուտքը Լուսանկարներ՝ Կարգավորումներում",
            ru: "Разрешите доступ к Фото в Настройках",
            en: "Allow Photos access in Settings"
        )
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { showToast(deniedText) }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAsset(from: card)
            }, completionHandler: { success, _ in
                DispatchQueue.main.async {
                    if success { Haptics.notify(.success) }
                    showToast(success ? savedText : deniedText)
                }
            })
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeOut(duration: 0.25)) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation(.easeOut(duration: 0.25)) { toast = nil }
        }
    }

    /// Вопрос ложится в поле ввода на вкладке Проводника; отправляет его сам человек
    private func askGuide() {
        guard currentVerse != nil else { return }
        Haptics.impact(.light)
        Funnel.track("feature_used", ["feature": "photo_verse_ask_ai"])
        AIQuestionPrefill.shared.text = PhotoVerseAsk.question(
            verse: currentText,
            reference: currentReference,
            themes: themes,
            language: language
        )
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            manager.activeTabSelection = 2
        }
    }
}

// MARK: - Окно на главном экране
/// Отдельным модификатором: цепочка модификаторов главного экрана и так длинная (как HomeNewFeatureSheets)
struct PhotoVerseSheet: ViewModifier {
    @Binding var isPresented: Bool
    let colorScheme: ColorScheme?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                PhotoVerseView()
                    .preferredColorScheme(colorScheme)
            }
    }
}

// MARK: - Карточка на главном экране
struct PhotoVerseBannerCardView: View {
    let language: AppLanguage
    let primaryTextColor: Color
    let secondaryAccentColor: Color
    let onOpen: () -> Void

    var body: some View {
        HomeSectionCard(
            art: .photoVerse,
            eyebrow: language.pick(hy: "ԼՈՒՍԱՆԿԱՐ", ru: "ФОТО", en: "PHOTO"),
            title: language.pick(hy: "Տող լուսանկարից", ru: "Стих по фото", en: "Verse from a photo"),
            subtitle: language.pick(
                hy: "Ընտրեք լուսանկար և ստացեք քարտ աստվածաշնչյան տողով",
                ru: "Выберите снимок, получите открытку со стихом",
                en: "Pick a photo, get a verse card"
            ),
            onOpen: onOpen
        )
    }
}
