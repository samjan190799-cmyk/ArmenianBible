import SwiftUI

// MARK: - Экран новогодней записки
/// Ночь, снег и свиток на двух валиках. До полуночи на 1 января он перевязан лентой с печатью, под ним идут часы.
/// В полночь (или сразу, если год уже наступил) печать уходит, валики расходятся, и перо пишет записку на листе
/// рукописи. Когда она дописана, вокруг неё становится светлее. Экран стоит в своём окне: WinterNoteWindow.swift
struct WinterNoteView: View {
    let language: AppLanguage
    /// Репетиция в тестовой сборке: ведёт себя так, будто год уже наступил
    private let isRehearsal: Bool
    /// Открыли до полуночи: под свитком идут часы
    private let isEarly: Bool
    private let onClose: () -> Void

    @ObservedObject private var front = WinterNoteWindow.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Золото на листе бликует от наклона телефона, как в «Рукописи»
    @StateObject private var motion = ManuscriptMotion()
    /// Когда сняли печать. Пока записка запечатана, nil
    @State private var openedAt: Date?
    /// Насколько разошлись валики: 0 — сомкнуты, 1 — лист виден целиком
    @State private var openness: CGFloat = 0
    /// Записка дописана: пером или по нажатию на лист
    @State private var isWritten = false
    @State private var isLit = false
    @State private var isNudged = false

    /// Сначала уходит печать, потом расходятся валики, потом начинает перо
    private static let unsealing: Double = 0.4
    private static let unrolling: Double = 1.4
    private static let ink = ManuscriptPalette.color(0xF2E8CF)

    init(language: AppLanguage, isRehearsal: Bool, onClose: @escaping () -> Void) {
        self.language = language
        self.isRehearsal = isRehearsal
        self.onClose = onClose
        isEarly = !isRehearsal && WinterNote.arrivedYear() == nil
    }

    var body: some View {
        let page = WinterNote.page(language)
        return ZStack {
            night
            VStack(spacing: 0) {
                topBar
                GeometryReader { geo in
                    let scale = Self.scale(in: geo.size)
                    ZStack {
                        // Запечатанный свиток стоит по центру вместе с подписью, а раскрываясь, занимает середину сам.
                        // Так всё помещается и на повёрнутом iPhone
                        scroll(page: page)
                            .scaleEffect(scale)
                            .offset(y: -(21 * scale + 84) * (1 - openness))
                        if openedAt == nil {
                            caption
                                .offset(y: 66 * scale + 13)
                                .transition(.opacity)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
                .padding(.bottom, 8)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            Funnel.track("feature_used", ["feature": "new_year_note"])
            motion.start()
        }
        .onDisappear { motion.stop() }
        .task(id: front.isActive) {
            guard front.isActive else { return }
            await waitForMidnight()
        }
        .task(id: openedAt) { await finishWriting(page: page) }
    }

    /// Свиток с ветвями над ним должен поместиться целиком и на маленьком iPhone, и на iPad
    private static func scale(in space: CGSize) -> CGFloat {
        let height = ManuscriptGeometry.size.height + WinterNoteArt.roll.height * 2 + 30
        let fit = min((space.width - 14) / WinterNoteArt.roll.width, space.height / height)
        return min(1.45, max(0.1, fit))
    }

    // MARK: Ночь

    private var night: some View {
        ZStack {
            LinearGradient(
                colors: [ManuscriptPalette.color(0x070C1E), ManuscriptPalette.color(0x1A2F60), ManuscriptPalette.color(0x0C142B)],
                startPoint: .top,
                endPoint: .bottom
            )
            Canvas { context, size in
                WinterNoteArt.drawStars(size: size, in: context)
            }
            // Свет разгорается, когда записка дописана
            EllipticalGradient(
                colors: [ManuscriptPalette.color(0xFFE9B8), ManuscriptPalette.color(0xEFA63E, 0.72), ManuscriptPalette.color(0x9A5A1C, 0)],
                center: .center,
                startRadiusFraction: 0.12,
                endRadiusFraction: 0.68
            )
            .opacity(isLit ? 1 : 0)
            .blendMode(.screen)
            if !reduceMotion {
                WinterNightSnow(isMoving: front.isActive)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var topBar: some View {
        HStack {
            Spacer()
            Button {
                WinterNote.markOpened()
                onClose()
            } label: {
                ManuscriptBarIcon(symbol: "xmark")
            }
            .accessibilityLabel(Text(language.pick(hy: "Փակել", ru: "Закрыть", en: "Close")))
        }
        .padding(.horizontal, 13)
        .padding(.top, 5)
    }

    // MARK: Свиток

    private func scroll(page: ManuscriptPage) -> some View {
        VStack(spacing: 0) {
            roll
                .overlay {
                    Canvas { context, size in
                        WinterArt.drawSprig(at: CGPoint(x: size.width / 2, y: size.height / 2), in: context)
                    }
                    .frame(width: 260, height: 70)
                    .offset(y: -6)
                }
                // Ветви висят поверх листа, а не под ним
                .zIndex(1)
            // Лист неподвижен, валики расходятся от его середины и открывают его в обе стороны
            leaf(page: page)
                .frame(height: ManuscriptGeometry.size.height * openness)
                .clipped()
                .accessibilityHidden(openedAt == nil)
            roll
        }
        // Тень бросает простой прямоугольник под свитком: от живого листа она пересчитывалась бы в каждом кадре
        .background {
            Rectangle()
                .fill(ManuscriptPalette.color(0x0B1122))
                .padding(.horizontal, 24)
                .shadow(color: Color.black.opacity(0.55), radius: 16, x: 0, y: 10)
        }
        .overlay {
            if openedAt == nil {
                Canvas { context, _ in
                    WinterNoteArt.drawSeal(in: context)
                }
                .frame(width: WinterNoteArt.seal.width, height: WinterNoteArt.seal.height)
                .rotationEffect(.degrees(isNudged ? 5 : 0))
                .transition(.scale(scale: 1.3).combined(with: .opacity))
                .accessibilityElement()
                .accessibilityLabel(Text("\(WinterNote.title(language)). \(WinterNote.opening(language))"))
            }
        }
        // Нажимать можно и на печать, и на концы ленты под ней. Раскрытый свиток ловит нажатия только на себе:
        // он почти касается кнопки «Закрыть»
        .contentShape(Rectangle().inset(by: openedAt == nil ? -60 : 0))
        .onTapGesture {
            if openedAt == nil {
                touchSeal()
            } else if !isWritten {
                // Кто не хочет ждать пера, сразу видит всю записку
                shine()
            }
        }
    }

    private var roll: some View {
        Canvas { context, _ in
            WinterNoteArt.drawRoll(in: context)
        }
        .frame(width: WinterNoteArt.roll.width, height: WinterNoteArt.roll.height)
        .accessibilityHidden(true)
    }

    private func leaf(page: ManuscriptPage) -> some View {
        let started = openedAt
        let lines = page.colophonLines
        return TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: started == nil || !front.isActive)) { timeline in
            let elapsed = started.map { timeline.date.timeIntervalSince($0) } ?? 0
            ManuscriptPageView(
                page: page,
                reveal: reveal(of: page, at: elapsed),
                sheen: motion.currentSheen() ?? CGPoint(x: 0.2, y: -0.1),
                colophon: (opening: WinterNote.greeting(language), name: lines.name, date: lines.date)
            )
        }
    }

    private func reveal(of page: ManuscriptPage, at elapsed: Double) -> ManuscriptReveal {
        guard !reduceMotion, !isWritten else { return .complete }
        let length = ManuscriptTextLayout.cached(for: page).length
        let writing = elapsed - Self.unsealing - Self.unrolling
        // Скорость всегда средняя: медленное перо из настроек «Рукописи» задержало бы человека при входе
        return ManuscriptReveal.at(time: max(0, writing), textLength: length, turned: true, speed: .medium)
    }

    // MARK: Пока записка запечатана

    private var caption: some View {
        VStack(spacing: 6) {
            Text(WinterNote.title(language))
                .font(PaperFont.font(size: 25, weight: .semibold))
                .foregroundColor(Self.ink)
            if isEarly {
                Text(WinterNote.opening(language))
                    .font(PaperFont.font(size: 15.5))
                    .foregroundColor(Self.ink.opacity(0.78))
                countdown
                    .padding(.top, 14)
            }
        }
        // Название стоит на одном месте и с часами под ним, и без них
        .frame(height: 144, alignment: .top)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        // Всё это уже сказано в подписи самого свитка
        .accessibilityHidden(true)
    }

    private var countdown: some View {
        // Отсчёт от целой секунды, чтобы цифры менялись вместе с часами телефона
        TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: 1)) { timeline in
            let left = WinterNote.timeLeft(at: timeline.date)
            VStack(spacing: 2) {
                if left.days > 0 {
                    Text(PaywallView.daysText(left.days, language: language))
                        .font(PaperFont.font(size: 17, weight: .medium))
                        .foregroundColor(ManuscriptPalette.color(0xEDD17F))
                }
                Text(left.clock)
                    .font(.system(size: 34, weight: .light, design: .serif).monospacedDigit())
                    .foregroundColor(Self.ink)
            }
        }
    }

    /// До полуночи печать не поддаётся. В тестовой сборке она снимается сразу, чтобы записку можно было увидеть заранее,
    /// а при следующем входе записка встанет первой сама
    private func touchSeal() {
        guard openedAt == nil else { return }
        if hasArrived {
            unseal()
            return
        }
        if SubscriptionManager.devToolsAvailable {
            WinterNote.isRehearsal = true
            unseal()
            return
        }
        Haptics.impact(.rigid)
        withAnimation(.easeOut(duration: 0.08)) { isNudged = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(.interpolatingSpring(stiffness: 420, damping: 8)) { isNudged = false }
        }
    }

    // MARK: Полночь

    private var hasArrived: Bool {
        isRehearsal || WinterNote.arrivedYear() != nil
    }

    private var isLocked: Bool {
        BibleManager.shared.isBiometricLockEnabled && !BibleManager.shared.isAppUnlocked
    }

    @MainActor
    private func waitForMidnight() async {
        // Год уже наступил, экран только поднялся: сначала видна печать
        var pause = hasArrived ? 1.0 : 0
        while !Task.isCancelled && openedAt == nil {
            if !hasArrived {
                await Self.sleep(min(60, WinterNote.midnight(after: Date()).timeIntervalSinceNow))
            } else if isLocked {
                // Поверх записки стоит замок: раскроется, когда её увидят
                await Self.sleep(0.1)
            } else if pause > 0 {
                await Self.sleep(pause)
                pause = 0
            } else {
                unseal()
                return
            }
        }
    }

    private static func sleep(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(max(0.05, seconds) * 1_000_000_000))
    }

    private func unseal() {
        guard openedAt == nil else { return }
        Haptics.impact(.medium)
        UIAccessibility.post(notification: .announcement, argument: WinterNote.text(language))
        guard !reduceMotion else {
            openedAt = Date()
            openness = 1
            return
        }
        withAnimation(.easeOut(duration: Self.unsealing)) { openedAt = Date() }
        withAnimation(.easeInOut(duration: Self.unrolling).delay(Self.unsealing)) { openness = 1 }
    }

    /// Ждём, пока перо допишет
    @MainActor
    private func finishWriting(page: ManuscriptPage) async {
        guard openedAt != nil else { return }
        if !reduceMotion {
            let length = ManuscriptTextLayout.cached(for: page).length
            let writing = ManuscriptReveal.totalDuration(textLength: length, turned: true, speed: .medium)
            await Self.sleep(Self.unsealing + Self.unrolling + writing)
        }
        guard !Task.isCancelled, !isWritten else { return }
        shine()
    }

    /// Вся записка на листе, ночь вокруг неё светлеет. Кто вышел из приложения раньше, увидит её при следующем входе
    private func shine() {
        isWritten = true
        if front.isActive { WinterNote.markOpened() }
        Haptics.impact(.soft)
        withAnimation(.easeInOut(duration: 2.4)) { isLit = true }
    }
}
