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
/// Нажимаемая плитка с той же поверхностью, что у карточек списка. Квадратная, если не широкая.
/// Что на ней стоит, рисует HomeSectionCard
struct HomeTileButton<Face: View>: View {
    /// Название раздела: по нему выбирается, где на плитке лежит снег (WinterViews.swift)
    let name: String
    var isWide = false
    /// Рамка поверх поверхности (у подписки золотая)
    var rim: Color? = nil
    let onOpen: () -> Void
    private let face: Face
    /// Есть только внутри сетки плиток: пока плитку несут, нажатие не открывает раздел
    @Environment(\.homeTileTapGate) private var tapGate

    init(name: String, isWide: Bool = false, rim: Color? = nil, onOpen: @escaping () -> Void, @ViewBuilder face: () -> Face) {
        self.name = name
        self.isWide = isWide
        self.rim = rim
        self.onOpen = onOpen
        self.face = face()
    }

    var body: some View {
        Button(action: open) {
            face
                .frame(maxWidth: .infinity, maxHeight: isWide ? nil : CGFloat.infinity)
                // Три точки: за них плитку переносят (область нажатия делает сетка, HomeTilesReorder.swift)
                .overlay(alignment: .topTrailing) {
                    HomeSectionHandleDots()
                        .padding(.top, 17)
                        .padding(.trailing, 14)
                }
                .paperSheet(cornerRadius: HomeSectionCard.cornerRadius, hasSnow: false)
                .overlay(
                    RoundedRectangle(cornerRadius: HomeSectionCard.cornerRadius, style: .continuous)
                        .strokeBorder(rim ?? Color.clear, lineWidth: 1)
                )
                .winterDrift(name)
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
        .aspectRatio(isWide ? nil : 1, contentMode: .fit)
    }

    private func open() {
        if tapGate?.isBlocked == true { return }
        onOpen()
    }
}
