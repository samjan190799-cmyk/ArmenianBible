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
        ZStack(alignment: .bottom) {
            PaperBackground()

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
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
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
            }

            if let toast {
                toastView(toast)
            }
        }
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

    private var header: some View {
        HStack {
            Button {
                Haptics.impact(.light)
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(Paper.ink.opacity(0.6))
            }
            .buttonStyle(ScaleButtonStyle())

            Spacer()

            Text(title)
                .font(PaperFont.font(size: 18, weight: .semibold))
                .foregroundColor(Paper.ink)

            Spacer()

            Color.clear.frame(width: 24, height: 24)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    // MARK: Выбор фото
    private var introContent: some View {
        VStack(spacing: 16) {
            VStack(spacing: 12) {
                Image(systemName: phase == .failed ? "exclamationmark.triangle" : "photo.on.rectangle")
                    .font(.system(size: 34))
                    .foregroundColor(Paper.gold)

                Text(phase == .failed
                     ? language.pick(hy: "Չհաջողվեց բացել լուսանկարը", ru: "Не удалось открыть это фото", en: "Couldn't open this photo")
                     : language.pick(hy: "Ընտրեք լուսանկար", ru: "Выберите фото", en: "Choose a photo"))
                    .font(PaperFont.font(size: 17, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .multilineTextAlignment(.center)

                Text(language.pick(
                    hy: "Կընտրենք տող՝ ըստ նկարում եղածի՝ լեռներ, երկինք, ճանապարհ, մարդիկ",
                    ru: "Подберём стих под то, что на снимке: горы, небо, дорога, люди",
                    en: "We'll find a verse that fits what's in the picture: mountains, sky, a road, people"
                ))
                .font(PaperFont.font(size: 13))
                .foregroundColor(Paper.inkSecondary)
                .multilineTextAlignment(.center)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
            .paperSheet(cornerRadius: 22)
            .padding(.top, 12)

            PhotosPicker(selection: $pickerItem, matching: .images) {
                actionLabel(
                    language.pick(hy: "Ընտրել լուսանկար", ru: "Выбрать фото", en: "Choose a photo"),
                    symbol: "photo",
                    prominent: true
                )
            }
            .buttonStyle(ScaleButtonStyle())

            privacyNote
        }
    }

    private var loadingContent: some View {
        VStack(spacing: 14) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(Paper.gold)
            Text(language.pick(hy: "Դիտում եմ լուսանկարը…", ru: "Смотрю на фото…", en: "Looking at the photo…"))
                .font(PaperFont.font(size: 15))
                .foregroundColor(Paper.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }

    // MARK: Готовая открытка
    private var readyContent: some View {
        VStack(spacing: 16) {
            if let card {
                Image(uiImage: card)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: Paper.shadow, radius: 14, y: 6)
                    .accessibilityLabel(Text(currentText + " " + currentReference))
            }

            themeChips

            Button {
                share()
            } label: {
                actionLabel(
                    language.pick(hy: "Կիսվել քարտով", ru: "Поделиться карточкой", en: "Share the card"),
                    symbol: "square.and.arrow.up.fill",
                    prominent: true
                )
            }
            .buttonStyle(ScaleButtonStyle())

            HStack(spacing: 12) {
                if verses.count > 1 {
                    Button {
                        nextVerse()
                    } label: {
                        actionLabel(
                            language.pick(hy: "Այլ տող", ru: "Другой стих", en: "Another verse"),
                            symbol: "arrow.triangle.2.circlepath"
                        )
                    }
                    .buttonStyle(ScaleButtonStyle())
                }

                Button {
                    save()
                } label: {
                    actionLabel(
                        language.pick(hy: "Պահպանել", ru: "Сохранить", en: "Save"),
                        symbol: "square.and.arrow.down"
                    )
                }
                .buttonStyle(ScaleButtonStyle())
            }

            Button {
                askGuide()
            } label: {
                actionLabel(
                    language.pick(
                        hy: "Հարցնել Օգնականին այս տողի մասին",
                        ru: "Спросить Проводника про этот стих",
                        en: "Ask the AI Guide about this verse"
                    ),
                    symbol: "sparkles"
                )
            }
            .buttonStyle(ScaleButtonStyle())

            PhotosPicker(selection: $pickerItem, matching: .images) {
                Text(language.pick(hy: "Ընտրել այլ լուսանկար", ru: "Выбрать другое фото", en: "Choose another photo"))
                    .font(PaperFont.font(size: 14, weight: .medium))
                    .foregroundColor(Paper.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }

            privacyNote
        }
    }

    private var themeChips: some View {
        VStack(spacing: 8) {
            Text(language.pick(hy: "Լուսանկարում", ru: "На фото", en: "In the photo"))
                .font(PaperFont.font(size: 12, weight: .semibold))
                .foregroundColor(Paper.inkSecondary)
                .tracking(0.6)

            HStack(spacing: 8) {
                ForEach(themes) { theme in
                    Text(theme.title(language))
                        .font(PaperFont.font(size: 14, weight: .medium))
                        .foregroundColor(Paper.ink)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .paperField(cornerRadius: 14)
                }
            }
        }
    }

    private var privacyNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.system(size: 11))
            Text(language.pick(
                hy: "Ճանաչումը կատարվում է հեռախոսում։ Լուսանկարը ոչ մի տեղ չի ուղարկվում։",
                ru: "Распознавание идёт на телефоне. Фото никуда не отправляется.",
                en: "Recognition happens on your phone. The photo is never uploaded."
            ))
            .font(PaperFont.font(size: 12))
            .multilineTextAlignment(.leading)
        }
        .foregroundColor(Paper.inkSecondary)
        .padding(.top, 4)
    }

    /// Кнопка: главная (залитая) или обычная (в рамке)
    @ViewBuilder
    private func actionLabel(_ text: String, symbol: String, prominent: Bool = false) -> some View {
        let content = HStack(spacing: 8) {
            Image(systemName: symbol)
            Text(text)
                .font(PaperFont.font(size: 15, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundColor(prominent ? Paper.onAccent : Paper.ink)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 15)

        if prominent {
            content
                .background(Paper.accentFill)
                .cornerRadius(16)
        } else {
            content
                .paperField(cornerRadius: 16)
        }
    }

    private func toastView(_ text: String) -> some View {
        Text(text)
            .font(PaperFont.font(size: 14, weight: .medium))
            .foregroundColor(Paper.onAccent)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Capsule().fill(Paper.accentFill))
            .padding(.bottom, 24)
            .transition(.move(edge: .bottom).combined(with: .opacity))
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
        HomeFeatureCard(
            symbol: "photo.on.rectangle",
            label: language.pick(hy: "ԼՈՒՍԱՆԿԱՐ", ru: "ФОТО", en: "PHOTO"),
            labelColor: Paper.gold,
            title: language.pick(hy: "Տող լուսանկարից", ru: "Стих по фото", en: "Verse from a photo"),
            subtitle: language.pick(
                hy: "Ընտրեք լուսանկար և ստացեք քարտ աստվածաշնչյան տողով",
                ru: "Выберите снимок, получите открытку со стихом",
                en: "Pick a photo, get a verse card"
            ),
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryAccentColor,
            onOpen: onOpen
        )
    }
}
