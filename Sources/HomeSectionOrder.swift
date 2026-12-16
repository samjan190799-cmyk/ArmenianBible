import SwiftUI
import UIKit

// MARK: - Разделы главного экрана, которые пользователь может переставлять
/// Устойчивые идентификаторы. В хранилище попадает `rawValue`, а не номер места:
/// новый раздел встанет на своё место по умолчанию, а удалённый не сломает экран.
/// Шапка с датой и карточка стиха дня сюда не входят: они всегда наверху.
enum HomeSection: String, CaseIterable, Identifiable {
    case manuscript
    case narekatsi
    case consolation
    /// Все мультфильмы одной карточкой (раньше «Рождество Христово» и «Ноев ковчег» стояли отдельно: см. `HomeSectionOrder.merged`)
    case cartoons
    case prayer
    case prayerHours
    case tree
    case readingPlan
    case personalPath
    case quiz
    case puzzle
    case photoVerse
    case feasts
    case faithBasics
    case sanctuaryMap
    case recap
    case premium

    var id: String { rawValue }

    /// Порядок по умолчанию (как карточки шли на экране до перестановки)
    static var defaultOrder: [String] { allCases.map { $0.rawValue } }
}

// MARK: - Логика порядка (чистые функции на строках: удобно проверять отдельно)
enum HomeSectionOrder {
    /// Ключ в UserDefaults: идентификаторы через запятую
    static let storageKey = "luys_home_section_order_v1"

    static func decode(_ raw: String) -> [String] {
        raw.split(separator: ",").map { String($0) }
    }

    static func encode(_ ids: [String]) -> String {
        ids.joined(separator: ",")
    }

    /// Разделы, слитые в другой: их сохранённое место переходит к новому разделу
    static let merged: [String: String] = ["nativity": "cartoons", "noah": "cartoons"]

    /// Сохранённый порядок + набор по умолчанию.
    /// Неизвестные и повторяющиеся идентификаторы отбрасываются; недостающие (новые) разделы
    /// встают сразу после своего предыдущего соседа из порядка по умолчанию (или в начало).
    static func merge(saved: [String], defaults: [String]) -> [String] {
        var result: [String] = []
        for raw in saved {
            let id = merged[raw] ?? raw
            if defaults.contains(id) && !result.contains(id) {
                result.append(id)
            }
        }
        for (index, id) in defaults.enumerated() {
            if result.contains(id) { continue }
            var insertAt = 0
            var j = index - 1
            while j >= 0 {
                if let position = result.firstIndex(of: defaults[j]) {
                    insertAt = position + 1
                    break
                }
                j -= 1
            }
            result.insert(id, at: insertAt)
        }
        return result
    }

    /// Сдвиг на одну позицию выше (-1) или ниже (+1); на краю порядок не меняется
    static func shift(_ order: [String], id: String, by delta: Int) -> [String] {
        guard let from = order.firstIndex(of: id) else { return order }
        let to = from + delta
        guard to >= 0 && to < order.count else { return order }
        var result = order
        result.swapAt(from, to)
        return result
    }

    // MARK: Перетаскивание за ручку: где стоит каждая карточка и куда встаёт поднятая

    /// Верх каждой карточки в колонке (в порядке `order`): высоты и промежутки подряд
    static func tops(_ order: [String], heights: [String: CGFloat], spacing: CGFloat) -> [CGFloat] {
        var result: [CGFloat] = []
        var y: CGFloat = 0
        for id in order {
            result.append(y)
            y += (heights[id] ?? 0) + spacing
        }
        return result
    }

    /// Высота всей колонки карточек
    static func columnHeight(_ order: [String], heights: [String: CGFloat], spacing: CGFloat) -> CGFloat {
        guard !order.isEmpty else { return 0 }
        let cards = order.reduce(CGFloat(0)) { $0 + (heights[$1] ?? 0) }
        return cards + spacing * CGFloat(order.count - 1)
    }

    /// Порядок после того, как поднятая карточка `id` оказалась верхним краем на высоте `top`.
    /// Сосед уступает место, когда карточка зашла на него больше чем наполовину.
    /// Обратный ход срабатывает только после промежутка между карточками, поэтому порядок не дрожит на границе.
    static func settle(_ order: [String], id: String, top: CGFloat, heights: [String: CGFloat], spacing: CGFloat) -> [String] {
        guard var index = order.firstIndex(of: id), let height = heights[id] else { return order }
        var result = order
        let bottom = top + height
        var steps = 0
        while steps < result.count {
            steps += 1
            let positions = tops(result, heights: heights, spacing: spacing)
            if index + 1 < result.count {
                let below = result[index + 1]
                let belowCenter = positions[index + 1] + (heights[below] ?? 0) / 2
                if bottom > belowCenter {
                    result.swapAt(index, index + 1)
                    index += 1
                    continue
                }
            }
            if index > 0 {
                let above = result[index - 1]
                let aboveCenter = positions[index - 1] + (heights[above] ?? 0) / 2
                if top < aboveCenter {
                    result.swapAt(index, index - 1)
                    index -= 1
                    continue
                }
            }
            break
        }
        return result
    }
}

// MARK: - Строка в «Настройках»: вернуть порядок по умолчанию
struct HomeSectionOrderResetRow: View {
    let language: AppLanguage
    let primaryTextColor: Color
    let accent: Color

    @AppStorage(HomeSectionOrder.storageKey) private var savedOrderRaw: String = ""

    private var isCustomized: Bool {
        let current = HomeSectionOrder.merge(saved: HomeSectionOrder.decode(savedOrderRaw), defaults: HomeSection.defaultOrder)
        return current != HomeSection.defaultOrder
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(accent.opacity(0.15))
                    .frame(width: 34, height: 34)

                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(language.pick(hy: "Բաժինների դասավորությունը", ru: "Порядок разделов", en: "Order of sections"))
                    .font(PaperFont.font(size: 14, weight: .semibold))
                    .foregroundColor(primaryTextColor)

                Text(language.pick(
                    hy: "Գլխավոր էկրանին քարտի վերևի աջ անկյունի երեք կետերը բռնեք և տեղափոխեք",
                    ru: "На главном экране возьмитесь за три точки в углу карточки и перетащите её на нужное место",
                    en: "On the home screen, hold the three dots in a card's corner and drag it where you want it"
                ))
                    .font(PaperFont.font(size: 11.5))
                    .foregroundColor(Paper.inkSecondary)
                    .lineLimit(3)
            }

            Spacer()

            Button {
                Haptics.impact(.light)
                withAnimation(PaperMotion.animation(PaperMotion.swap)) {
                    savedOrderRaw = ""
                }
            } label: {
                Text(language.pick(hy: "Վերականգնել", ru: "Сбросить", en: "Reset"))
                    .font(PaperFont.font(size: 13, weight: .semibold))
                    .foregroundColor(isCustomized ? accent : Paper.inkSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill((isCustomized ? accent : Paper.inkSecondary).opacity(0.12)))
            }
            .buttonStyle(.plain)
            .disabled(!isCustomized)
            .accessibilityLabel(Text(language.pick(hy: "Վերականգնել բաժինների դասավորությունը", ru: "Сбросить порядок разделов", en: "Reset the order of sections")))
        }
    }
}
