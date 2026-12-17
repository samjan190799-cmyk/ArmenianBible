import SwiftUI

// MARK: - Вид Главной: список или плитки
/// Человек выбирает в Настройках. Пока не выбрал, Главная остаётся списком, как была.
enum HomeLayoutStyle: String, CaseIterable, Identifiable {
    case list
    case tiles

    static let storageKey = "home_layout_style"

    var id: String { rawValue }

    static func resolved(_ raw: String) -> HomeLayoutStyle {
        HomeLayoutStyle(rawValue: raw) ?? .list
    }

    func localizedName(for language: AppLanguage) -> String {
        switch self {
        case .list: return "home_layout_list".localized(for: language)
        case .tiles: return "home_layout_tiles".localized(for: language)
        }
    }
}

// MARK: - Режим плитки
/// Карточки разделов читают его и рисуют себя квадратной плиткой вместо строки
private struct HomeTileModeKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var homeTileMode: Bool {
        get { self[HomeTileModeKey.self] }
        set { self[HomeTileModeKey.self] = newValue }
    }
}

extension HomeSection {
    /// Плитка на всю ширину: подписка длиннее остальных, ей квадрат тесен
    var isWideTile: Bool { self == .premium }
}

// MARK: - Кнопка-плитка
/// Нажимаемая плитка с той же поверхностью, что у карточек списка. Квадратная, если не широкая
struct HomeTileButton<Face: View>: View {
    var isWide = false
    /// Рамка поверх поверхности (у подписки золотая)
    var rim: Color? = nil
    let onOpen: () -> Void
    private let face: Face

    init(isWide: Bool = false, rim: Color? = nil, onOpen: @escaping () -> Void, @ViewBuilder face: () -> Face) {
        self.isWide = isWide
        self.rim = rim
        self.onOpen = onOpen
        self.face = face()
    }

    var body: some View {
        Button(action: onOpen) {
            face
                .padding(14)
                .frame(maxWidth: .infinity, maxHeight: isWide ? nil : CGFloat.infinity, alignment: .topLeading)
                .paperSheet(cornerRadius: 18)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(rim ?? Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
        .aspectRatio(isWide ? nil : 1, contentMode: .fit)
    }
}

// MARK: - Лицо плитки
/// Значок сверху, внизу надпись над названием, название и короткая строка.
/// Если места не хватает, сначала сокращается нижняя строка, потом пропадает.
struct HomeTileFace: View {
    let icon: AnyView
    var eyebrow: String? = nil
    var eyebrowColor: Color = Paper.cinnabar
    let title: String
    var subtitle: String? = nil
    /// Маленькая отметка в углу («PREMIUM», «ДАР»)
    var badge: String? = nil
    let primaryTextColor: Color
    let secondaryTextColor: Color
    var isWide = false

    var body: some View {
        if isWide {
            wideBody
        } else {
            ViewThatFits(in: .vertical) {
                column(subtitleLines: 2)
                column(subtitleLines: 1)
                column(subtitleLines: 0)
            }
        }
    }

    private func column(subtitleLines: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 6) {
                icon
                Spacer(minLength: 0)
                if let badge {
                    badgeView(badge)
                }
            }

            Spacer(minLength: 6)

            if let eyebrow, !eyebrow.isEmpty {
                Text(eyebrow)
                    .font(PaperFont.font(size: 9, weight: .semibold))
                    .tracking(0.8)
                    .foregroundColor(eyebrowColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.bottom, 3)
            }

            Text(title)
                .font(PaperFont.font(size: 15, weight: .semibold))
                .foregroundColor(primaryTextColor)
                .lineLimit(title.count > 24 ? 3 : 2)
                .minimumScaleFactor(0.85)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            if subtitleLines > 0, let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(PaperFont.font(size: 11))
                    .foregroundColor(secondaryTextColor)
                    .lineLimit(subtitleLines)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 3)
            }
        }
    }

    private func badgeView(_ text: String) -> some View {
        Text(text)
            .font(PaperFont.font(size: 8, weight: .semibold))
            .foregroundColor(Paper.gold)
            .lineLimit(1)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .overlay(Capsule().strokeBorder(Paper.gold.opacity(0.6), lineWidth: 0.8))
    }

    private var wideBody: some View {
        HStack(spacing: 14) {
            icon

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(PaperFont.font(size: 17, weight: .semibold))
                    .foregroundColor(primaryTextColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(secondaryTextColor)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Paper.inkTertiary)
        }
    }
}

// MARK: - Сетка плиток
/// Разделы в том же порядке, что и в списке, по две плитки в ряд (на iPad по три).
/// Широкая плитка занимает ряд целиком. Переставлять разделы можно только в виде «Список».
struct HomeTilesGrid<Card: View>: View {
    private let card: (HomeSection) -> Card

    init(@ViewBuilder card: @escaping (HomeSection) -> Card) {
        self.card = card
    }

    @AppStorage(HomeSectionOrder.storageKey) private var savedOrderRaw: String = ""
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var columns: Int { horizontalSizeClass == .regular ? 3 : 2 }

    private var orderedSections: [HomeSection] {
        HomeSectionOrder.merge(saved: HomeSectionOrder.decode(savedOrderRaw), defaults: HomeSection.defaultOrder)
            .compactMap { HomeSection(rawValue: $0) }
    }

    /// Ряды плиток: широкая плитка закрывает неполный ряд и встаёт отдельно
    private var rows: [[HomeSection]] {
        var result: [[HomeSection]] = []
        var current: [HomeSection] = []
        for section in orderedSections {
            if section.isWideTile {
                if !current.isEmpty {
                    result.append(current)
                    current = []
                }
                result.append([section])
            } else {
                current.append(section)
                if current.count == columns {
                    result.append(current)
                    current = []
                }
            }
        }
        if !current.isEmpty {
            result.append(current)
        }
        return result
    }

    var body: some View {
        let columnCount = columns
        VStack(spacing: 12) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 12) {
                    ForEach(row) { section in
                        card(section)
                            .frame(maxWidth: .infinity)
                    }
                    // В неполном ряду плитки остаются своей ширины
                    if let first = row.first, !first.isWideTile, row.count < columnCount {
                        ForEach(0..<(columnCount - row.count), id: \.self) { _ in
                            Color.clear
                                .frame(maxWidth: .infinity, maxHeight: 0)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .environment(\.homeTileMode, true)
    }
}
