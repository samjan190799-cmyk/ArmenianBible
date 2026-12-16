import SwiftUI
import UIKit

// MARK: - Отметки «здесь уже бывал»
/// Открытие этих окон нигде не записывается, поэтому отмечаем его с Главной: открытое больше не предлагается как новое
struct HomeVisitMarks: ViewModifier {
    let candle: Bool
    let manuscript: Bool
    let quiz: Bool
    let calendar: Bool

    func body(content: Content) -> some View {
        content
            .onChange(of: candle) { if $0 { HabitLog.markVisited(.candle) } }
            .onChange(of: manuscript) { if $0 { HabitLog.markVisited(.manuscript) } }
            .onChange(of: quiz) { if $0 { HabitLog.markVisited(.quiz) } }
            .onChange(of: calendar) { if $0 { HabitLog.markVisited(.calendar) } }
    }
}

// MARK: - Шапка Главной: дата и подсказки по очереди
/// При открытии всегда сначала дата. Потом она улетает вверх, а снизу на её место встаёт кнопка-подсказка
/// (HomeHints.swift); после подсказок снова дата, и по кругу. Если включён VoiceOver, дата стоит на месте:
/// сменяющаяся кнопка только мешала бы, а все разделы есть на экране карточками.
struct HomeHeaderTicker: View {
    let dateTitle: String
    let language: AppLanguage
    let onOpen: (HomeHint) -> Void

    /// nil — показана дата
    @State private var shown: HomeHint? = nil
    /// Экран подписки после нажатия на предложение Premium. Висит на шапке, а не на кнопке: кнопка через 6 секунд сменится
    @State private var isShowingPaywall = false
    @Environment(\.scenePhase) private var scenePhase

    /// Сколько стоит дата сразу после открытия, затем сколько стоит каждая подсказка и дата в следующих кругах
    private static let firstDateSeconds: Double = 3
    private static let holdSeconds: Double = 6

    var body: some View {
        ZStack(alignment: .leading) {
            if let hint = shown {
                button(hint)
                    .id(hint.id)
                    .transition(slide)
            } else {
                Text(dateTitle.uppercased())
                    .font(PaperFont.font(size: 13, weight: .medium))
                    .tracking(1.4)
                    .foregroundColor(Paper.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .transition(slide)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        // Заново с даты: при каждом появлении экрана, возвращении в приложение и смене языка
        .task(id: "\(language.localeCode) \(scenePhase == .active)") {
            await rotate()
        }
        .sheet(isPresented: $isShowingPaywall) {
            PaywallView(source: "home_header")
                .preferredColorScheme(BibleManager.shared.appearanceMode.colorScheme)
        }
    }

    /// Старое уходит вверх за край экрана, новое поднимается снизу
    private var slide: AnyTransition {
        if PaperMotion.reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .offset(y: 40).combined(with: .opacity),
            removal: .offset(y: -90).combined(with: .opacity)
        )
    }

    private func button(_ hint: HomeHint) -> some View {
        Button {
            if hint.target == .premium {
                Haptics.impact(.light)
                isShowingPaywall = true
            } else {
                onOpen(hint)
            }
        } label: {
            HStack(spacing: 9) {
                Image(systemName: hint.symbol)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Paper.gold)

                VStack(alignment: .leading, spacing: 1) {
                    Text(capitals(hint.caption))
                        .font(PaperFont.font(size: 10, weight: .semibold))
                        .tracking(1.2)
                        .foregroundColor(Paper.gold)
                    Text(capitals(hint.title))
                        .font(PaperFont.font(size: 13, weight: .medium))
                        .tracking(1.0)
                        .foregroundColor(Paper.inkSecondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Paper.inkTertiary)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .background(Capsule().fill(SanctuaryPalette.surface))
            .overlay(Capsule().strokeBorder(hint.target == .premium ? Paper.gold.opacity(0.65) : SanctuaryPalette.border, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.94))
        .accessibilityLabel(Text("\(hint.caption). \(hint.title)"))
    }

    /// Заглавными, как дата. Армянскую «և» заранее раскрываем в «եվ»: иначе вместо «ԵՎ» получается «ԵՒ»
    private func capitals(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{0587}", with: "\u{0565}\u{057E}")
            .uppercased(with: Locale(identifier: language.localeCode))
    }

    @MainActor
    private func rotate() async {
        shown = nil
        guard scenePhase == .active, !UIAccessibility.isVoiceOverRunning else { return }
        var queue: [HomeHint] = []
        var pause = Self.firstDateSeconds
        while true {
            try? await Task.sleep(nanoseconds: UInt64(pause * 1_000_000_000))
            if Task.isCancelled { return }
            pause = Self.holdSeconds
            // Новый круг начинается после даты: список берётся заново, чтобы сделанное уже не предлагалось
            if shown == nil { queue = HomeHintEngine.hints(language: language) }
            // Подписку купили посреди круга: предлагать её больше нечего
            if SubscriptionManager.shared.isPremium { queue.removeAll { $0.target == .premium } }
            let next: HomeHint? = queue.isEmpty ? nil : queue.removeFirst()
            withAnimation(.spring(response: 0.6, dampingFraction: 0.86)) {
                shown = next
            }
        }
    }
}
