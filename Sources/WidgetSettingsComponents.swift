import SwiftUI

// MARK: - Вспомогательное представление: Сетка точек (Dot Grid)
struct StaticDotGridView: View {
    let dotColor: Color
    
    var body: some View {
        Canvas { context, size in
            var path = Path()
            let dotSize: CGFloat = 1.0
            let spacing: CGFloat = 22.0
            for x in stride(from: 0, to: size.width, by: spacing) {
                for y in stride(from: 0, to: size.height, by: spacing) {
                    path.addRect(CGRect(x: x, y: y, width: dotSize, height: dotSize))
                }
            }
            context.fill(path, with: .color(dotColor))
        }
        .drawingGroup()
        .allowsHitTesting(false)
    }
}

// MARK: - Эластичный стиль кнопки
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(PaperMotion.animation(PaperMotion.press), value: configuration.isPressed)
    }
}

// MARK: - Инициализация цвета по Hex
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Расширение локализации String
extension String {
    func localized(for language: AppLanguage) -> String {
        guard let path = Bundle.main.path(forResource: language.localeCode, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return NSLocalizedString(self, comment: "")
        }
        return bundle.localizedString(forKey: self, value: nil, table: nil)
    }
}

// MARK: - Карточка Викторины для Главного Экрана
struct BibleQuizCardView: View {
    let bestScore: Int
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let onStartQuiz: () -> Void

    var body: some View {
        HomeSectionCard(
            art: .quiz,
            eyebrow: language.capitals(language.pick(hy: "Ստուգեք ինքներդ ձեզ", ru: "Проверьте себя", en: "Test yourself")),
            title: "quiz_title".localized(for: language),
            subtitle: "quiz_card_subtitle".localized(for: language),
            badge: bestScore > 0 ? HomeCardBadge(text: "\(bestScore)", symbol: "star.fill") : nil,
            onOpen: onStartQuiz
        )
    }
}

// MARK: - Всплывающий Экран Инструкции Виджета
struct WidgetInstructionSheetView: View {
    let language: AppLanguage
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                PaperBackground()
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        LuysIconNiche(symbol: "apps.iphone", pigment: .lapis, width: 84)

                        LuysScreenTitle(
                            title: "widget_instruction_title".localized(for: language),
                            subtitle: subtitle,
                            language: language
                        )

                        VStack(spacing: 0) {
                            ForEach(1...4, id: \.self) { number in
                                HStack(spacing: 14) {
                                    LuysNumberArch(text: "\(number)", look: .empty, width: 36)
                                    Text("widget_step_\(number)".localized(for: language))
                                        .font(PaperFont.font(size: 16))
                                        .foregroundColor(Paper.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .accessibilityElement(children: .combine)
                                if number < 4 {
                                    LuysDivider(inset: 66)
                                }
                            }
                        }
                        .paperSheet(cornerRadius: 20)
                        
                        Button("alert_ok_button".localized(for: language)) {
                            dismiss()
                        }
                        .buttonStyle(LuysButtonStyle())
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 640)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) {
                    dismiss()
                }
            }
        }
    }
    
    /// Строка языка кончается двоеточием
    private var subtitle: String {
        let text = "widget_instruction_subtitle".localized(for: language)
        return text.hasSuffix(":") ? String(text.dropLast()) : text
    }
}

// MARK: - Вид виджетов: образец фона и название под ним
struct WidgetStyleCardButton: View {
    let style: WidgetVisualStyle
    let isSelected: Bool
    let selectedLanguage: AppLanguage
    let onSelect: () -> Void
    
    @Environment(\.colorScheme) private var colorScheme
    
    var body: some View {
        Button {
            Haptics.selection()
            onSelect()
        } label: {
            VStack(spacing: 10) {
                WidgetStyleBackground(style: style, colorScheme: colorScheme)
                    .frame(height: 96)
                    .overlay {
                        Image(systemName: "quote.opening")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(style.quoteIconColor(for: colorScheme))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                
                VStack(spacing: 3) {
                    Text(style.localizedName(for: selectedLanguage))
                        .font(PaperFont.font(size: 15, weight: .semibold))
                        .foregroundColor(Paper.ink)
                    Text(style.localizedSubtitle(for: selectedLanguage))
                        .font(PaperFont.font(size: 12.5))
                        .foregroundColor(Paper.inkSecondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .paperSheet(cornerRadius: 20, hasSnow: false)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Paper.gold, lineWidth: 1.5)
                    .opacity(isSelected ? 1 : 0)
            )
            .winterDrift(cornerRadius: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.97))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Вспомогательное представление: Карточка предпросмотра экрана блокировки
struct LockScreenPreviewCardView: View {
    let verse: BibleVerse
    let language: AppLanguage
    let style: WidgetVisualStyle
    let colorScheme: ColorScheme

    /// Показываем виджет так, как он выглядит на экране блокировки: обои, часы, крест и цитата
    var body: some View {
        LockWidgetPreviewScene(
            text: verse.widgetText(for: language),
            reference: verse.reference(for: language),
            design: AppGroupConstants.sharedLockScreenFontDesign().fontDesign
        )
        .frame(maxWidth: .infinity)
        .frame(height: 184)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(style.borderStroke(for: colorScheme), lineWidth: 1.3)
        )
    }
}

// MARK: - Карточка Плана Чтения и Стрика для Главного Экрана
struct ReadingPlanBannerCardView: View {
    let language: AppLanguage
    let accentColor: Color
    let secondaryAccentColor: Color
    let cardBackgroundColor: Color
    let cardBorderColor: LinearGradient
    let primaryTextColor: Color
    let onOpenPlans: () -> Void
    
    @ObservedObject private var planManager = ReadingPlanManager.shared

    /// Сколько дней подряд человек читает; пока серии нет, просто «Чтение на сегодня»
    private var eyebrow: String {
        let streak = planManager.currentStreak
        let text = streak > 0
            ? "\(streak) " + "streak_days_suffix".localized(for: language)
            : language.pick(hy: "Այսօրվա ընթերցումը", ru: "Чтение на сегодня", en: "Today's reading")
        return language.capitals(text)
    }

    /// День выбранного плана: «День 4: Нагорная проповедь»
    private var dayText: String? {
        guard let plan = planManager.activePlan, let day = planManager.nextIncompleteDay(for: plan.id) else { return nil }
        return "\("day_label".localized(for: language)) \(day.dayNumber): \(day.title(for: language))"
    }

    private var progress: HomeCardProgress? {
        guard let plan = planManager.activePlan else { return nil }
        return HomeCardProgress(
            title: plan.title(for: language),
            done: planManager.completedDaysCount(for: plan.id),
            total: plan.daysCount,
            fraction: planManager.progress(for: plan.id)
        )
    }

    var body: some View {
        HomeSectionCard(
            art: .readingPlan,
            eyebrow: eyebrow,
            title: "reading_plans_title".localized(for: language),
            subtitle: dayText ?? "reading_plan_card_hint".localized(for: language),
            status: dayText,
            progress: progress,
            onOpen: onOpenPlans
        )
    }
}
