import SwiftUI

// MARK: - Общие детали экранов
// Ниша, заголовок, крестик, кнопки, чипы, поле поиска, пустой экран: на всех экранах одни и те же.
// Рисунки больших ниш общие с Главной (HomeNiche.swift): человек нажал на нишу и видит её же в начале раздела.

// MARK: Краски

/// Краска маленькой ниши. Те же тона, что у разделов на Главной
enum LuysPigment {
    case lapis, moss, garnet, plum, amber, clay

    /// Вверху и внизу ниши
    var colors: (top: UInt32, bottom: UInt32) {
        switch self {
        case .lapis: return (0x24488A, 0x15294F)
        case .moss: return (0x2C5646, 0x173027)
        case .garnet: return (0x7E2226, 0x3C1014)
        case .plum: return (0x5A3A5E, 0x301F35)
        case .amber: return (0xA3672A, 0x5A3414)
        case .clay: return (0x8A3A2E, 0x4A1A16)
        }
    }

    /// Краска части Библии: та же, что у арки над главой в чтении
    init(bookId: Int) {
        switch ReaderChapterStyle(bookId: bookId) {
        case .newTestament: self = .lapis
        case .wisdom: self = .garnet
        case .oldTestament: self = .moss
        }
    }
}

extension Paper {
    /// Главная кнопка золотая. У тех, кто сам выбрал в Настройках другой цвет, она этого цвета
    private static var hasGoldButtons: Bool {
        switch BibleManager.shared.accentTheme {
        case .cinnabar, .gold: return true
        case .indigo, .blue, .green, .purple: return false
        }
    }

    static var buttonFill: Color { hasGoldButtons ? goldFill : accentFill }
    static var onButton: Color { hasGoldButtons ? onGold : onAccent }
}

// MARK: - Маленькая ниша

/// Арка со значком, числом или буквой внутри
struct LuysNiche<Content: View>: View {
    let pigment: LuysPigment
    var width: CGFloat = 38
    @ViewBuilder var content: () -> Content

    var body: some View {
        Canvas { context, size in
            HomeNichePainter.drawSmall(pigment: pigment.colors, size: size, rim: max(1.2, width * 0.036), in: context)
        }
        .frame(width: width, height: (width * 1.18).rounded())
        .overlay {
            content()
                .foregroundColor(HomeNichePainter.gilt)
                // Верх ниши закруглён, поэтому середина места под значком ниже середины рамки
                .offset(y: width * 0.055)
        }
        .accessibilityHidden(true)
    }
}

struct LuysIconNiche: View {
    let symbol: String
    let pigment: LuysPigment
    var width: CGFloat = 38

    var body: some View {
        LuysNiche(pigment: pigment, width: width) {
            Image(appSymbol: symbol, size: width * 0.42)
                .font(.system(size: width * 0.42))
        }
    }
}

/// Арка с числом: глава книги, день плана, уровень игры
struct LuysNumberArch: View {
    enum Look {
        /// Ещё впереди: пустая арка с тонкой линией
        case empty
        /// Пройдено: цветная ниша с золотым ободком
        case done(LuysPigment)
        /// Человек сейчас здесь: золотая
        case current
        /// Пока закрыто
        case locked
    }

    let text: String
    let look: Look
    var width: CGFloat = 52

    var body: some View {
        switch look {
        case .done(let pigment):
            LuysNiche(pigment: pigment, width: width) {
                number(.semibold)
            }
        case .current:
            plain(fill: Paper.goldFill, line: Paper.goldFill)
                .overlay {
                    number(.semibold)
                        .foregroundColor(Paper.onGold)
                        .offset(y: width * 0.055)
                }
        case .empty:
            plain(fill: SanctuaryPalette.surface, line: SanctuaryPalette.border)
                .overlay {
                    number(.regular)
                        .foregroundColor(Paper.ink)
                        .offset(y: width * 0.055)
                }
        case .locked:
            plain(fill: Paper.fillSubtle, line: SanctuaryPalette.border)
                .overlay {
                    Image(systemName: "lock")
                        .font(.system(size: width * 0.3))
                        .foregroundColor(Paper.inkTertiary)
                        .offset(y: width * 0.055)
                }
        }
    }

    private func number(_ weight: UIFont.Weight) -> some View {
        Text(text)
            .font(PaperFont.font(size: width * 0.35, weight: weight))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, width * 0.12)
    }

    private func plain(fill: Color, line: Color) -> some View {
        HomeNicheShape(inset: 0.5)
            .fill(fill)
            .overlay(HomeNicheShape(inset: 0.5).stroke(line, lineWidth: 1))
            .frame(width: width, height: (width * 1.18).rounded())
    }
}

// MARK: - Заголовки

/// Начало раздела: его ниша с Главной, название и строка пояснения
struct LuysScreenHeader: View {
    let art: HomeNicheArt
    let title: String
    var subtitle: String? = nil
    let language: AppLanguage
    var nicheWidth: CGFloat = 104

    var body: some View {
        VStack(spacing: 14) {
            HomeNiche(art: art, width: nicheWidth)
            LuysScreenTitle(title: title, subtitle: subtitle, language: language)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Название экрана и пояснение под ним
struct LuysScreenTitle: View {
    let title: String
    var subtitle: String? = nil
    let language: AppLanguage

    var body: some View {
        VStack(spacing: 7) {
            Text(title)
                .font(PaperFont.font(size: 26, weight: .semibold))
                .foregroundColor(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(14, line: 1.42, language: language))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 340)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

/// Золотая надпись над группой
struct LuysSectionTitle: View {
    let text: String
    let language: AppLanguage
    /// Число справа: сколько собрано, сколько сделано
    var note: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(language.capitals(text))
                .font(PaperFont.font(size: 11.5, weight: .semibold))
                .tracking(1.1)
                .foregroundColor(Paper.gold)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(Text(text))
                .accessibilityAddTraits(.isHeader)
            if let note {
                Text(note)
                    .font(PaperFont.font(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundColor(Paper.inkSecondary)
                    .fixedSize()
            }
        }
    }
}

// MARK: - Шапка

private enum LuysPartText {
    static func close(_ language: AppLanguage) -> String {
        language.pick(hy: "Փակել", ru: "Закрыть", en: "Close")
    }

    static func back(_ language: AppLanguage) -> String {
        language.pick(hy: "Հետ", ru: "Назад", en: "Back")
    }

    static func clear(_ language: AppLanguage) -> String {
        language.pick(hy: "Մաքրել", ru: "Очистить", en: "Clear")
    }

    static func openPremium(_ language: AppLanguage) -> String {
        language.pick(hy: "Բացել Luys Premium", ru: "Открыть Luys Premium", en: "Open Luys Premium")
    }
}

/// Значок в панели навигации. С iOS 26 кружок вокруг него рисует система, до неё рисуем сами
struct LuysBarIcon: View {
    let symbol: String
    var color: Color = Paper.inkSecondary

    var body: some View {
        if #available(iOS 26.0, *) {
            icon
        } else {
            icon
                .frame(width: 34, height: 34)
                .background(Circle().fill(SanctuaryPalette.surface))
                .overlay(Circle().strokeBorder(SanctuaryPalette.border, lineWidth: 1))
        }
    }

    private var icon: some View {
        Image(appSymbol: symbol, size: 15)
            .font(.system(size: 15, weight: .medium))
            .foregroundColor(color)
    }
}

/// Крестик «закрыть» в панели навигации: один на все экраны, стоит слева
struct LuysCloseItem: ToolbarContent {
    let language: AppLanguage
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button(action: action) {
                LuysBarIcon(symbol: "xmark")
            }
            .accessibilityLabel(Text(LuysPartText.close(language)))
        }
    }
}

/// Значок в кружке: вид круглой кнопки и круглого меню
struct LuysRoundIcon: View {
    let symbol: String
    var color: Color = Paper.inkSecondary

    var body: some View {
        Image(appSymbol: symbol, size: 16)
            .font(.system(size: 16, weight: .regular))
            .foregroundColor(color)
            .frame(width: 44, height: 44)
            .background(Circle().fill(SanctuaryPalette.surface))
            .overlay(Circle().strokeBorder(SanctuaryPalette.border, lineWidth: 1))
            .winterCap()
            .contentShape(Circle())
    }
}

/// Круглая кнопка на экранах без панели навигации. Такая же в шапке чата
struct LuysRoundButton: View {
    let symbol: String
    let label: String
    var color: Color = Paper.inkSecondary
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.impact(.light)
            action()
        } label: {
            LuysRoundIcon(symbol: symbol, color: color)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.90))
        .accessibilityLabel(Text(label))
    }
}

/// Шапка листа без панели навигации: слева крестик, посередине название, справа место под одну кнопку
struct LuysSheetBar<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    /// Шаг назад внутри того же листа: вместо крестика стрелка
    var isBack = false
    let language: AppLanguage
    let onClose: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        ZStack {
            VStack(spacing: 1) {
                Text(title)
                    .font(PaperFont.font(size: 17, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(PaperFont.font(size: 12.5).monospacedDigit())
                        .foregroundColor(Paper.inkSecondary)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 54)
            HStack {
                LuysRoundButton(
                    symbol: isBack ? "chevron.left" : "xmark",
                    label: isBack ? LuysPartText.back(language) : LuysPartText.close(language),
                    action: onClose
                )
                Spacer()
                trailing()
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }
}

extension LuysSheetBar where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, isBack: Bool = false, language: AppLanguage, onClose: @escaping () -> Void) {
        self.init(title: title, subtitle: subtitle, isBack: isBack, language: language, onClose: onClose, trailing: { EmptyView() })
    }
}

// MARK: - Кнопки

/// Главная кнопка экрана (золотая) и запасная рядом с ней (с золотым ободком)
struct LuysButtonStyle: ButtonStyle {
    enum Kind {
        case primary, secondary
    }

    var kind: Kind = .primary
    /// Во всю ширину, иначе по надписи
    var isWide = true

    func makeBody(configuration: Configuration) -> some View {
        LuysButtonFace(kind: kind, isWide: isWide, isPressed: configuration.isPressed) {
            configuration.label
        }
    }
}

private struct LuysButtonFace<Label: View>: View {
    let kind: LuysButtonStyle.Kind
    let isWide: Bool
    let isPressed: Bool
    @ViewBuilder var label: () -> Label

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label()
            .font(PaperFont.font(size: isWide ? 16.5 : 15, weight: .semibold))
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .multilineTextAlignment(.center)
            .foregroundColor(textColor)
            .padding(.horizontal, 20)
            .padding(.vertical, 6)
            .frame(maxWidth: isWide ? .infinity : nil, minHeight: isWide ? 52 : 44)
            .background(Capsule().fill(fill))
            .overlay(Capsule().strokeBorder(rim, lineWidth: 1.1))
            .winterCap()
            .contentShape(Capsule())
            .scaleEffect(isPressed ? 0.97 : 1)
            .opacity(isPressed ? 0.92 : 1)
            .animation(PaperMotion.animation(PaperMotion.press), value: isPressed)
    }

    private var textColor: Color {
        guard isEnabled else { return Paper.inkTertiary }
        return kind == .primary ? Paper.onButton : Paper.gold
    }

    private var fill: Color {
        guard kind == .primary else { return Color.clear }
        return isEnabled ? Paper.buttonFill : Paper.fillMuted
    }

    private var rim: Color {
        guard kind == .secondary else { return Color.clear }
        return isEnabled ? Paper.gold.opacity(0.55) : Paper.hairline
    }
}

/// Надпись кнопки со значком. Пока идёт работа, вместо значка крутится ожидание
struct LuysButtonLabel: View {
    let title: String
    var symbol: String? = nil
    var isBusy = false

    var body: some View {
        HStack(spacing: 9) {
            if isBusy {
                ProgressView()
                    .controlSize(.small)
                    .tint(Paper.inkSecondary)
            } else if let symbol {
                Image(appSymbol: symbol, size: 15)
                    .font(.system(size: 15, weight: .semibold))
            }
            Text(title)
        }
    }
}

/// Главная кнопка внизу экрана: всегда на виду, а содержимое уходит под неё в тень. Ставится через safeAreaInset
struct LuysBottomBar<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 10) {
            content()
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 10)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [SanctuaryPalette.depth.opacity(0), SanctuaryPalette.depth.opacity(0.94), SanctuaryPalette.depth],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        )
    }
}

/// Значок под текстом карточки: сердечко, поделиться. Место под палец 44 pt
struct LuysCardIcon: View {
    let symbol: String
    var color: Color = Paper.inkSecondary

    var body: some View {
        Image(systemName: symbol)
            .symbolReplace()
            .font(.system(size: 17, weight: .regular))
            .foregroundColor(color)
            .frame(width: 44, height: 48)
            .contentShape(Rectangle())
    }
}

// MARK: - Чип

/// Фильтр, тема, размер раунда. Выбранный отличается ободком и подложкой, а не только цветом надписи
struct LuysChip: View {
    let title: String
    var symbol: String? = nil
    /// Золото или краска категории
    var tint: Color = Paper.gold
    /// Сколько записей за этим чипом
    var count: Int? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: 6) {
                if let symbol {
                    Image(appSymbol: symbol, size: 12.5)
                        .font(.system(size: 12.5))
                        .foregroundColor(isSelected ? tint : Paper.inkSecondary)
                }
                Text(title)
                    .font(PaperFont.font(size: 13.5, weight: .medium))
                    .foregroundColor(isSelected ? Paper.ink : Paper.inkSecondary)
                    .lineLimit(1)
                if let count {
                    Text("\(count)")
                        .font(PaperFont.font(size: 12, weight: .medium).monospacedDigit())
                        .foregroundColor(isSelected ? Paper.inkSecondary : Paper.inkTertiary)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(Capsule().fill(isSelected ? tint.opacity(0.2) : SanctuaryPalette.surface))
            .overlay(Capsule().strokeBorder(isSelected ? tint.opacity(0.9) : SanctuaryPalette.border, lineWidth: isSelected ? 1.3 : 1))
            .winterDust(cornerRadius: 18)
            // На виду 36 pt, а место под палец 44
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.95))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Лента чипов: уходит за край и листается, по бокам отступ экрана
struct LuysChipStrip<Chips: View>: View {
    var margin: CGFloat = 20
    @ViewBuilder var chips: () -> Chips

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chips()
            }
            .padding(.horizontal, margin)
        }
    }
}

// MARK: - Вкладки внутри экрана

/// Надписи с золотой чертой под выбранной. Стоят под системным переключателем и не спорят с ним
struct LuysTabs<Value: Hashable>: View {
    struct Item {
        let value: Value
        let title: String
    }

    let items: [Item]
    @Binding var selection: Value

    @Namespace private var underline

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { index in
                tab(items[index])
            }
        }
        .overlay(alignment: .bottom) {
            LuysDivider()
                .allowsHitTesting(false)
        }
    }

    private func tab(_ item: Item) -> some View {
        let isSelected = item.value == selection
        return Button {
            guard !isSelected else { return }
            Haptics.selection()
            withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                selection = item.value
            }
        } label: {
            Text(item.title)
                .font(PaperFont.font(size: 15, weight: isSelected ? .semibold : .medium))
                .foregroundColor(isSelected ? Paper.ink : Paper.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .overlay(alignment: .bottom) {
                    if isSelected {
                        Capsule()
                            .fill(Paper.goldFill)
                            .frame(height: 2.5)
                            .matchedGeometryEffect(id: "underline", in: underline)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Строка списка

/// Ниша, название, пояснение под ним и что-нибудь справа. Кнопкой или ссылкой её делает экран
struct LuysRow<Niche: View, Trailing: View>: View {
    let title: String
    var caption: String? = nil
    var titleSize: CGFloat = 16.5
    @ViewBuilder var niche: () -> Niche
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 13) {
            niche()
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PaperFont.font(size: titleSize, weight: .medium))
                    .foregroundColor(Paper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let caption, !caption.isEmpty {
                    Text(caption)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
    }
}

/// Стрелка в конце строки, которая что-то открывает
struct LuysChevron: View {
    var body: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Paper.inkTertiary)
            .accessibilityHidden(true)
    }
}

extension LuysRow where Trailing == LuysChevron {
    init(title: String, caption: String? = nil, titleSize: CGFloat = 16.5, @ViewBuilder niche: @escaping () -> Niche) {
        self.init(title: title, caption: caption, titleSize: titleSize, niche: niche, trailing: { LuysChevron() })
    }
}

/// Строка с выключателем
struct LuysToggleRow: View {
    let symbol: String
    let pigment: LuysPigment
    let title: String
    var caption: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 13) {
                LuysIconNiche(symbol: symbol, pigment: pigment, width: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(PaperFont.font(size: 16, weight: .medium))
                        .foregroundColor(Paper.ink)
                    if let caption, !caption.isEmpty {
                        Text(caption)
                            .font(PaperFont.font(size: 13))
                            .foregroundColor(Paper.inkSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Paper.goldFill)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

/// Отметка в конце строки выбора
struct LuysCheck: View {
    let isOn: Bool

    var body: some View {
        Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
            .font(.system(size: 21))
            .foregroundColor(isOn ? Paper.gold : Paper.inkTertiary)
            .accessibilityHidden(true)
    }
}

/// Один вариант из нескольких: у выбранного золотая отметка
struct LuysChoiceRow: View {
    let title: String
    var caption: String? = nil
    var symbol: String? = nil
    var pigment: LuysPigment = .lapis
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            LuysRow(title: title, caption: caption, titleSize: 16) {
                if let symbol {
                    LuysIconNiche(symbol: symbol, pigment: pigment)
                }
            } trailing: {
                LuysCheck(isOn: isSelected)
            }
        }
        .buttonStyle(PaperRowButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Группа

/// Золотая надпись, при нужде пояснение, и лист со строками под ними
struct LuysGroup<Content: View>: View {
    var title: String? = nil
    var text: String? = nil
    var note: String? = nil
    let language: AppLanguage
    /// Лист вокруг содержимого. Без него содержимое лежит прямо на странице: лента чипов, набор карточек
    var isSheet = true
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if title != nil || text != nil {
                VStack(alignment: .leading, spacing: 5) {
                    if let title {
                        LuysSectionTitle(text: title, language: language, note: note)
                    }
                    if let text {
                        Text(text)
                            .font(PaperFont.font(size: 13.5))
                            .foregroundColor(Paper.inkSecondary)
                            .lineSpacing(AIChatText.spacing(13.5, line: 1.4, language: language))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 6)
            }
            if isSheet {
                VStack(spacing: 0) {
                    content()
                }
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .paperSheet(cornerRadius: 20)
            } else {
                content()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Настройка с выбором под названием: скорость чтения, число вопросов
struct LuysSetting<Control: View>: View {
    let title: String
    var text: String? = nil
    @ViewBuilder var control: () -> Control

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(PaperFont.font(size: 16, weight: .medium))
                    .foregroundColor(Paper.ink)
                if let text, !text.isEmpty {
                    Text(text)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            control()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

// MARK: - Линии и полоски

struct LuysDivider: View {
    /// Отступ слева: линия начинается под текстом, а не под нишей
    var inset: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(Paper.hairline)
            .frame(height: 1)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

struct LuysProgressBar: View {
    let fraction: Double
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Paper.fillMuted)
                if fraction > 0 {
                    Capsule()
                        .fill(Paper.goldFill)
                        .frame(width: max(height, proxy.size.width * CGFloat(min(fraction, 1))))
                }
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

// MARK: - Поле поиска

/// Лупа и очистка вокруг TextField. Само поле даёт экран: у каждого свой фокус и своя клавиатура
struct LuysSearchField<Field: View>: View {
    @Binding var text: String
    let language: AppLanguage
    @ViewBuilder var field: () -> Field

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .regular))
                .foregroundColor(Paper.inkSecondary)
                .accessibilityHidden(true)
            field()
                .font(PaperFont.font(size: 16))
                .foregroundColor(Paper.ink)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundColor(Paper.inkTertiary)
                        .frame(width: 36, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(LuysPartText.clear(language)))
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, text.isEmpty ? 16 : 6)
        .frame(minHeight: 46)
        .background(Capsule().fill(SanctuaryPalette.surface))
        .overlay(Capsule().strokeBorder(SanctuaryPalette.border, lineWidth: 1))
        .winterCap()
    }
}

extension Text {
    /// Подсказка в пустом поле: системная серая на тёмном почти не видна
    static func fieldPrompt(_ text: String) -> Text {
        Text(text).foregroundColor(Paper.inkTertiary)
    }
}

extension View {
    /// Поле ввода в одну строку: та же капсула, что у поиска
    func luysField() -> some View {
        self
            .font(PaperFont.font(size: 16))
            .foregroundColor(Paper.ink)
            .padding(.horizontal, 18)
            .frame(minHeight: 50)
            .background(Capsule().fill(SanctuaryPalette.surface))
            .overlay(Capsule().strokeBorder(SanctuaryPalette.border, lineWidth: 1))
            .winterCap()
    }
}

// MARK: - Пустой экран

struct LuysEmptyState<Action: View>: View {
    let symbol: String
    var pigment: LuysPigment = .lapis
    let title: String
    var text: String? = nil
    let language: AppLanguage
    @ViewBuilder var action: () -> Action

    var body: some View {
        VStack(spacing: 0) {
            LuysIconNiche(symbol: symbol, pigment: pigment, width: 78)
            Text(title)
                .font(PaperFont.font(size: 19, weight: .semibold))
                .foregroundColor(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
            if let text, !text.isEmpty {
                Text(text)
                    .font(PaperFont.font(size: 14.5))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(14.5, line: 1.42, language: language))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            action()
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 320)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
    }
}

extension LuysEmptyState where Action == EmptyView {
    init(symbol: String, pigment: LuysPigment = .lapis, title: String, text: String? = nil, language: AppLanguage) {
        self.init(symbol: symbol, pigment: pigment, title: title, text: text, language: language, action: { EmptyView() })
    }
}

// MARK: - Закрыто без подписки

/// Спокойный лист вместо замков и предупреждений: чего не хватает и кнопка Luys Premium
struct LuysPremiumNote: View {
    let title: String
    var text: String? = nil
    let language: AppLanguage
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HomeNiche(art: .premium, width: 62)
            Text(title)
                .font(PaperFont.font(size: 17, weight: .semibold))
                .foregroundColor(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            if let text, !text.isEmpty {
                Text(text)
                    .font(PaperFont.font(size: 14))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(14, line: 1.42, language: language))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 5)
            }
            Button(LuysPartText.openPremium(language)) {
                Haptics.impact(.soft)
                action()
            }
            .buttonStyle(LuysButtonStyle(isWide: false))
            .padding(.top, 14)
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity)
        .paperSheet(cornerRadius: 20)
    }
}

// MARK: - Короткое сообщение внизу экрана

struct LuysToast: View {
    let text: String
    var symbol = "checkmark.circle.fill"
    /// Кнопка справа: «Вернуть»
    var actionTitle: String? = nil
    var action: () -> Void = {}

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: symbol)
                .font(.system(size: 16))
                .foregroundColor(Paper.gold)
            Text(text)
                .font(PaperFont.font(size: 14.5, weight: .medium))
                .foregroundColor(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let actionTitle {
                Button(action: action) {
                    Text(actionTitle)
                        .font(PaperFont.font(size: 14.5, weight: .semibold))
                        .foregroundColor(Paper.gold)
                        .fixedSize()
                        .padding(.leading, 8)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, actionTitle == nil ? 12 : 1)
        .background(Capsule().fill(Paper.sheetRaised))
        .overlay(Capsule().strokeBorder(Paper.gold.opacity(0.4), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.28), radius: 14, y: 6)
        .padding(.horizontal, 24)
        .accessibilityElement(children: actionTitle == nil ? .combine : .contain)
        .onAppear {
            UIAccessibility.post(notification: .announcement, argument: text)
        }
    }
}

extension View {
    /// Сообщение внизу экрана, пока текст не nil. С `actionTitle` в нём есть кнопка
    func luysToast(_ text: String?, bottom: CGFloat = 24, actionTitle: String? = nil, action: @escaping () -> Void = {}) -> some View {
        overlay(alignment: .bottom) {
            if let text {
                LuysToast(text: text, actionTitle: actionTitle, action: action)
                    .padding(.bottom, bottom)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(PaperMotion.animation(PaperMotion.appear), value: text)
    }
}

// MARK: - Заголовок без двоеточия

extension String {
    /// Строка языка для золотой надписи: в прежних экранах за ней стояло двоеточие или точка, здесь они лишние
    func heading(for language: AppLanguage) -> String {
        var text = localized(for: language).trimmingCharacters(in: .whitespaces)
        while let last = text.last, ":.՝։".contains(last) {
            text.removeLast()
        }
        return text
    }
}

// MARK: - Числа со словами

/// «1 глава, 3 главы, 50 глав»: по-русски слово после числа меняется, по-армянски нет
enum LuysCount {
    static func russian(_ count: Int, _ one: String, _ few: String, _ many: String) -> String {
        let tens = count % 100
        if tens >= 11 && tens <= 14 { return many }
        switch count % 10 {
        case 1: return one
        case 2, 3, 4: return few
        default: return many
        }
    }

    static func chapters(_ count: Int, _ language: AppLanguage) -> String {
        language.pick(
            hy: "\(count) գլուխ",
            ru: "\(count) \(russian(count, "глава", "главы", "глав"))",
            en: count == 1 ? "1 chapter" : "\(count) chapters"
        )
    }
}
