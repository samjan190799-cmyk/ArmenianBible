import SwiftUI

// MARK: - Экран Книги Скорбных Песнопений Григора Нарекаци (Գրիգոր Նարեկացի)
// Две вкладки: подлинный текст 95 глав и аудиозапись с плеером, который помнит место
struct NarekatsiView: View {
    @ObservedObject var manager = BibleManager.shared
    @StateObject private var audioPlayer = NarekAudioPlayer.shared
    @ObservedObject private var subscriptionManager = SubscriptionManager.shared

    @State private var subTab: Int = 0 // 0: текст, 1: запись
    @State private var searchText: String = ""
    @State private var isShowingPaywall: Bool = false
    @State private var readerChapter: NarekOriginalChapter? = nil
    @State private var showsNotice = false

    private var language: AppLanguage { manager.appLanguage }

    /// Главы оригинала: по номеру, подписи («Բան Ա») или любому слову текста
    private var filteredChapters: [NarekOriginalChapter] {
        let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = NarekOriginal.shared.chapters
        if trimmed.isEmpty { return all }
        if let number = Int(trimmed) { return all.filter { $0.id == number } }
        return all.filter { $0.ban.lowercased().contains(trimmed) || $0.text.lowercased().contains(trimmed) }
    }

    private var currentOrLastPrayer: NarekPrayer {
        let id = audioPlayer.currentlyPlayingId ?? audioPlayer.savedPrayerId
        return NarekatsiDatabase.shared.prayers.first(where: { $0.id == id }) ?? NarekatsiDatabase.shared.prayers[0]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                LuysScreenHeader(
                    art: .narek,
                    title: "narekatsi_title".localized(for: language),
                    subtitle: "narekatsi_subtitle".localized(for: language),
                    language: language,
                    nicheWidth: 92
                )
                .padding(.top, 8)

                LuysTabs<Int>(
                    items: [
                        .init(value: 0, title: "narek_tab_text".localized(for: language)),
                        .init(value: 1, title: "narek_tab_audio".localized(for: language))
                    ],
                    selection: $subTab
                )

                if subTab == 0 {
                    textTab
                } else {
                    audioTab
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 32)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(PaperBackground())
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(source: "narek_audio")
        }
        .onAppear {
            // Отладочный запуск для съёмки в CI: -openTab narek -narek_reader_chapter N открывает чтение главы N
            let chapterArg = UserDefaults.standard.integer(forKey: "narek_reader_chapter")
            if chapterArg > 0, let chapter = NarekOriginal.shared.chapter(id: chapterArg) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { readerChapter = chapter }
            }
        }
        .sheet(item: $readerChapter) { chapter in
            NarekChapterReaderView(startId: chapter.id) { id in
                // «Слушать»: закрываем чтение и включаем армянскую запись этой главы
                readerChapter = nil
                guard let prayer = NarekatsiDatabase.shared.prayers.first(where: { $0.id == id }) else { return }
                subTab = 1
                audioPlayer.playPrayer(prayer, language: .armenian)
            }
        }
        .onReceive(audioPlayer.$paywallRequested) { requested in
            if requested {
                audioPlayer.paywallRequested = false
                isShowingPaywall = true
            }
        }
    }

    // MARK: - Текст: 95 глав на древнеармянском

    @ViewBuilder
    private var textTab: some View {
        let chapters = filteredChapters
        LuysSearchField(text: $searchText, language: language) {
            TextField(
                "", text: $searchText,
                prompt: Text.fieldPrompt(language.pick(hy: "Որոնել գլուխներում", ru: "Поиск по главам", en: "Search chapters"))
            )
            .submitLabel(.search)
            .keyboardDismissToolbar()
        }

        originalNotice

        if chapters.isEmpty {
            LuysEmptyState(
                symbol: "magnifyingglass",
                pigment: .moss,
                title: "search_no_results".localized(for: language),
                language: language
            )
            .padding(.top, 20)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(chapters) { chapter in
                    NarekOriginalRow(chapter: chapter) {
                        Haptics.impact(.light)
                        readerChapter = chapter
                    }
                    if chapter.id != chapters.last?.id {
                        LuysDivider(inset: 67)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .paperSheet(cornerRadius: 20)
        }
    }

    /// Откуда текст и почему нет перевода: длинное пояснение открывается по нажатию
    private var originalNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                Haptics.selection()
                withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                    showsNotice.toggle()
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 14))
                    Text(language.pick(hy: "Այս տեքստի մասին", ru: "Об этом тексте", en: "About this text"))
                        .font(PaperFont.font(size: 14, weight: .medium))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(showsNotice ? 180 : 0))
                }
                .foregroundColor(Paper.gold)
                .frame(minHeight: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showsNotice {
                Text(language.pick(
                    hy: "Սա «Մատյան ողբերգության» բնագիրն է գրաբարով (hy.wikisource.org): Աշխարհաբար թարգմանությունը բացվում է գլխի ընթերցման մեջ՝ վերևի աջ պատկերակով: Ռուսերեն և անգլերեն թարգմանությունները հեղինակային իրավունքով պաշտպանված են և ընդգրկված չեն: Ամբողջ գիրքը լսեք ձայնագրության ներդիրում:",
                    ru: "Это оригинал «Книги скорбных песнопений» на древнеармянском (грабар), источник — hy.wikisource.org. Русских и английских переводов здесь нет: они защищены авторским правом. Современный армянский перевод открывается по ссылке в чтении главы (значок вверху справа). Всю книгу можно послушать во вкладке с аудиозаписью.",
                    en: "This is the original text of the Book of Lamentations in Classical Armenian (Grabar), from hy.wikisource.org. A modern Armenian translation opens from a link in the chapter view (the icon at the top right). Russian and English translations are not included: they are under copyright. Listen to the whole book in the audio tab."
                ))
                .font(PaperFont.font(size: 14))
                .foregroundColor(Paper.inkSecondary)
                .lineSpacing(AIChatText.spacing(14, line: 1.42, language: language))
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 6)
    }

    // MARK: - Запись: плеер и список глав

    @ViewBuilder
    private var audioTab: some View {
        let prayers = NarekatsiDatabase.shared.prayers
        NarekPlayerCard(
            prayer: currentOrLastPrayer,
            audioPlayer: audioPlayer,
            showsBackgroundOffer: !subscriptionManager.isPremium,
            language: language,
            onShowPaywall: { isShowingPaywall = true }
        )

        VStack(spacing: 10) {
            LuysSectionTitle(
                text: language.pick(hy: "Բոլոր 95 գլուխները", ru: "Все 95 глав", en: "All 95 chapters"),
                language: language
            )
            .padding(.horizontal, 6)

            LazyVStack(spacing: 0) {
                ForEach(prayers) { prayer in
                    playlistRow(prayer)
                    if prayer.id != prayers.last?.id {
                        LuysDivider(inset: 67)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .paperSheet(cornerRadius: 20)
        }
    }

    private func playlistRow(_ prayer: NarekPrayer) -> some View {
        let isCurrent = prayer.id == (audioPlayer.currentlyPlayingId ?? audioPlayer.savedPrayerId)
        let isPlaying = audioPlayer.isPlaying && audioPlayer.currentlyPlayingId == prayer.id
        return Button {
            Haptics.impact(.light)
            audioPlayer.playPrayer(prayer, language: audioPlayer.voiceLanguage)
        } label: {
            LuysRow(
                title: prayer.chapterLabel(for: audioPlayer.voiceLanguage),
                caption: prayer.timestampLabel(for: audioPlayer.voiceLanguage)
            ) {
                LuysNiche(pigment: .moss, width: 38) {
                    if isPlaying {
                        AudioWaveformIndicator(isPlaying: true, color: HomeNichePainter.gilt)
                    } else {
                        Text("\(prayer.id)")
                            .font(PaperFont.font(size: 14.5, weight: .semibold))
                    }
                }
            } trailing: {
                Image(systemName: isPlaying ? "pause.circle.fill" : (isCurrent ? "play.circle.fill" : "play.circle"))
                    .symbolReplace()
                    .animation(PaperMotion.animation(PaperMotion.press), value: isPlaying)
                    .font(.system(size: 25))
                    .foregroundColor(isCurrent ? Paper.gold : Paper.inkTertiary)
            }
            .background(isCurrent ? Paper.goldFill.opacity(0.12) : Color.clear)
        }
        .buttonStyle(PaperRowButtonStyle())
    }
}

// MARK: - Плеер

private struct NarekPlayerCard: View {
    let prayer: NarekPrayer
    @ObservedObject var audioPlayer: NarekAudioPlayer
    /// Без Premium под плеером напоминаем, что в фоне и с выключенным экраном звук играет по подписке
    let showsBackgroundOffer: Bool
    let language: AppLanguage
    let onShowPaywall: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            titleRow
            timeline
            controls
            options
            if audioPlayer.savedTimeSeconds > 0 && !audioPlayer.isPlaying {
                savedPlace
            }
            if showsBackgroundOffer {
                backgroundOffer
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .paperSheet(cornerRadius: 22)
    }

    private func formatTime(_ seconds: Double) -> String {
        guard !seconds.isNaN && seconds >= 0 else { return "00:00" }
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    // MARK: Глава и голос

    private var titleRow: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text(prayer.chapterLabel(for: audioPlayer.voiceLanguage))
                    .font(PaperFont.font(size: 22, weight: .semibold))
                    .foregroundColor(Paper.ink)
                if audioPlayer.isStreaming {
                    ProgressView()
                        .controlSize(.small)
                        .tint(Paper.gold)
                        .accessibilityLabel(Text("narek_loading_audio".localized(for: audioPlayer.voiceLanguage)))
                } else if audioPlayer.isPlaying {
                    AudioWaveformIndicator(isPlaying: true, color: Paper.gold)
                        .accessibilityHidden(true)
                }
            }
            voiceMenu
        }
    }

    /// Чтец: Сос Саргсян по-армянски или Олег Моленко по-русски
    private var voiceMenu: some View {
        Menu {
            voiceItem("Սոս Սարգսյան (Հայերեն)", voice: .armenian)
            voiceItem("Олег Моленко (Русский)", voice: .russian)
        } label: {
            NarekPlayerChip(
                symbol: "person.wave.2",
                title: audioPlayer.voiceLanguage == .armenian ? "Սոս Սարգսյան" : "Олег Моленко",
                opensMenu: true
            )
        }
    }

    private func voiceItem(_ title: String, voice: AppLanguage) -> some View {
        Button {
            audioPlayer.voiceLanguage = voice
            audioPlayer.play(prayer: prayer, language: voice)
        } label: {
            if audioPlayer.voiceLanguage == voice {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    // MARK: Время

    private var timeline: some View {
        VStack(spacing: 3) {
            Slider(
                value: Binding(
                    get: { audioPlayer.currentTime },
                    set: { audioPlayer.seek(to: $0) }
                ),
                in: 0...max(audioPlayer.duration, 1.0)
            )
            .tint(Paper.goldFill)

            HStack {
                Text(formatTime(audioPlayer.currentTime))
                Spacer()
                Text(audioPlayer.duration > 0 ? formatTime(audioPlayer.duration) : "--:--")
            }
            .font(PaperFont.font(size: 12.5).monospacedDigit())
            .foregroundColor(Paper.inkSecondary)
        }
    }

    // MARK: Кнопки

    private var controls: some View {
        HStack(spacing: 0) {
            controlButton("backward.end.fill", size: 18, label: language.pick(hy: "Նախորդ գլուխը", ru: "Предыдущая глава", en: "Previous chapter")) {
                audioPlayer.playPreviousPrayer()
            }
            controlButton("gobackward.15", size: 22, label: language.pick(hy: "15 վայրկյան հետ", ru: "Назад на 15 секунд", en: "Back 15 seconds")) {
                audioPlayer.skipBackward(seconds: 15)
            }
            Button {
                audioPlayer.togglePlay(prayer: prayer)
            } label: {
                Image(systemName: audioPlayer.isPlaying ? "pause.fill" : "play.fill")
                    .symbolReplace()
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundColor(Paper.onButton)
                    .offset(x: audioPlayer.isPlaying ? 0 : 2)
                    .animation(PaperMotion.animation(PaperMotion.press), value: audioPlayer.isPlaying)
                    .frame(width: 66, height: 66)
                    .background(Circle().fill(Paper.buttonFill))
                    .winterCap()
                    .contentShape(Circle())
            }
            .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.90))
            .accessibilityLabel(Text(audioPlayer.isPlaying
                ? language.pick(hy: "Դադար", ru: "Пауза", en: "Pause")
                : language.pick(hy: "Լսել", ru: "Слушать", en: "Play")))
            .padding(.horizontal, 8)
            controlButton("goforward.15", size: 22, label: language.pick(hy: "15 վայրկյան առաջ", ru: "Вперёд на 15 секунд", en: "Forward 15 seconds")) {
                audioPlayer.skipForward(seconds: 15)
            }
            controlButton("forward.end.fill", size: 18, label: language.pick(hy: "Հաջորդ գլուխը", ru: "Следующая глава", en: "Next chapter")) {
                audioPlayer.playNextPrayer()
            }
        }
    }

    private func controlButton(_ symbol: String, size: CGFloat, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .foregroundColor(Paper.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.88))
        .accessibilityLabel(Text(label))
    }

    // MARK: Скорость, таймер сна, следующая глава сама

    private var options: some View {
        HStack(spacing: 8) {
            Menu {
                ForEach([0.8, 1.0, 1.25], id: \.self) { rate in
                    Button {
                        Haptics.impact(.light)
                        audioPlayer.setPlaybackRate(rate)
                    } label: {
                        if audioPlayer.playbackRate == rate {
                            Label(rateText(rate), systemImage: "checkmark")
                        } else {
                            Text(rateText(rate))
                        }
                    }
                }
            } label: {
                NarekPlayerChip(symbol: "speedometer", title: rateText(audioPlayer.playbackRate), isActive: audioPlayer.playbackRate != 1.0)
            }
            .accessibilityLabel(Text("narek_playback_rate_title".localized(for: language)))

            Menu {
                ForEach(NarekSleepTimerOption.allCases) { option in
                    Button {
                        Haptics.impact(.light)
                        audioPlayer.setSleepTimer(option)
                    } label: {
                        if audioPlayer.sleepTimerOption == option {
                            Label(option.title(for: audioPlayer.voiceLanguage), systemImage: "checkmark")
                        } else {
                            Text(option.title(for: audioPlayer.voiceLanguage))
                        }
                    }
                }
            } label: {
                NarekPlayerChip(symbol: "moon.zzz", title: sleepText, isActive: audioPlayer.sleepTimerOption != .off)
            }

            Button {
                Haptics.impact(.light)
                audioPlayer.setAutoPlayNextChapter(!audioPlayer.autoPlayNextChapter)
            } label: {
                NarekPlayerChip(symbol: "infinity", title: nil, isActive: audioPlayer.autoPlayNextChapter)
            }
            .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.95))
            .accessibilityLabel(Text("narek_autoplay_next_title".localized(for: language)))
            .accessibilityAddTraits(audioPlayer.autoPlayNextChapter ? .isSelected : [])
        }
    }

    private func rateText(_ rate: Double) -> String {
        String(format: "%gx", rate)
    }

    private var sleepText: String {
        let seconds = audioPlayer.sleepTimerRemainingSeconds
        if seconds > 0 {
            return String(format: "%02d:%02d", seconds / 60, seconds % 60)
        }
        if audioPlayer.sleepTimerOption == .endOfChapter {
            return NarekSleepTimerOption.endOfChapter.title(for: audioPlayer.voiceLanguage)
        }
        return "narek_sleep_timer_title".localized(for: audioPlayer.voiceLanguage)
    }

    // MARK: Подписи внизу

    private var savedPlace: some View {
        Text(String(
            format: "narek_saved_position_format".localized(for: audioPlayer.voiceLanguage),
            formatTime(audioPlayer.savedTimeSeconds), audioPlayer.savedPrayerId
        ))
        .font(PaperFont.font(size: 12.5))
        .foregroundColor(Paper.inkSecondary)
        .multilineTextAlignment(.center)
    }

    /// Фон и выключенный экран по подписке: говорим заранее, а не только когда звук остановился
    private var backgroundOffer: some View {
        VStack(spacing: 14) {
            LuysDivider()
            Button {
                Haptics.impact(.light)
                onShowPaywall()
            } label: {
                AIChatLink(
                    title: language.pick(
                        hy: "Ֆոնում և անջատված էկրանով լսելը՝ Luys Premium-ով",
                        ru: "В фоне и с выключенным экраном: с Luys Premium",
                        en: "Background and screen-off listening: Luys Premium"
                    ),
                    size: 13.5,
                    color: Paper.gold
                )
                .frame(maxWidth: .infinity, minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// Вид чипа для меню и переключателя плеера
private struct NarekPlayerChip: View {
    let symbol: String
    let title: String?
    var isActive = false
    var opensMenu = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 12.5, weight: .medium))
            if let title {
                Text(title)
                    .font(PaperFont.font(size: 13, weight: .medium).monospacedDigit())
                    .lineLimit(1)
            }
            if opensMenu {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
            }
        }
        .foregroundColor(isActive ? Paper.ink : Paper.inkSecondary)
        .padding(.horizontal, 13)
        .frame(height: 36)
        .background(Capsule().fill(isActive ? Paper.gold.opacity(0.2) : Paper.fillSubtle))
        .overlay(Capsule().strokeBorder(isActive ? Paper.gold.opacity(0.9) : SanctuaryPalette.border, lineWidth: isActive ? 1.3 : 1))
        .winterDust(cornerRadius: 18)
        .contentShape(Capsule())
    }
}
