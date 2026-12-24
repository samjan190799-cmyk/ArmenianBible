import SwiftUI

// MARK: - Карточка раздела на Главной
// Одна на все разделы. В списке ниша стоит слева, тексты справа. На плитке ниша сверху, под ней название
// и одна строка: живое состояние раздела, а если его нет, та же золотая надпись, что в списке над названием.

/// Маленькая отметка: «PREMIUM», «ДАР», сколько листов собрано
struct HomeCardBadge {
    let text: String
    var symbol: String? = nil
    var color: Color = Paper.gold
}

/// Полоска плана чтения под описанием (только в списке)
struct HomeCardProgress {
    let title: String
    let done: Int
    let total: Int
    let fraction: Double
}

/// Кнопка «+» у правого края вместо стрелки (только в списке)
struct HomeCardPlus {
    let accessibilityLabel: String
    let action: () -> Void
}

struct HomeSectionCard: View {
    let art: HomeNicheArt
    /// Золотая надпись над названием, уже заглавными
    var eyebrow: String? = nil
    let title: String
    var subtitle: String? = nil
    /// Живая строка плитки: «2/5 заданий», «день 3 из 7»
    var status: String? = nil
    var badge: HomeCardBadge? = nil
    /// На плитке отметка закрывает угол, поэтому там остаются только важные
    var showsBadgeOnTile = true
    /// Раздел сейчас звучит: рядом с названием бегут полоски этого цвета
    var wave: Color? = nil
    /// Золотая строка под описанием
    var note: String? = nil
    var progress: HomeCardProgress? = nil
    var plus: HomeCardPlus? = nil
    /// Значок у правого края вместо стрелки
    var trailingSymbol: String? = nil
    var rim: Color? = nil
    /// Плитка на всю ширину (HomeSection.isWideTile)
    var isWide = false
    let onOpen: () -> Void

    static let cornerRadius: CGFloat = 20

    @Environment(\.homeTileMode) private var tileMode

    var body: some View {
        if tileMode {
            HomeTileButton(name: title, isWide: isWide, rim: rim, onOpen: onOpen) {
                if isWide {
                    wideFace
                } else {
                    squareFace
                }
            }
        } else if let plus {
            // Две кнопки на одном листе: сама карточка и «+»
            HStack(spacing: 10) {
                Button(action: onOpen) {
                    row.contentShape(Rectangle())
                }
                .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.97))
                plusButton(plus)
            }
            .modifier(HomeListSheet(name: title, rim: rim))
            // Поля листа вокруг кнопок тоже открывают раздел
            .contentShape(Rectangle())
            .onTapGesture(perform: onOpen)
            .padding(.horizontal, 20)
        } else {
            Button(action: onOpen) {
                HStack(spacing: 10) {
                    row
                    trailing
                }
                .modifier(HomeListSheet(name: title, rim: rim))
            }
            .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
            .padding(.horizontal, 20)
        }
    }

    // MARK: Список

    private var row: some View {
        HStack(spacing: 15) {
            HomeNiche(art: art, width: 67)

            VStack(alignment: .leading, spacing: 3) {
                if hasTopLine {
                    HStack(spacing: 6) {
                        if let eyebrow, !eyebrow.isEmpty {
                            eyebrowText(eyebrow)
                        }
                        if let badge {
                            HomeCardBadgeView(badge: badge)
                        }
                    }
                    // Длинная надпись не доходит до трёх точек в углу карточки
                    .padding(.trailing, 6)
                }

                HStack(spacing: 8) {
                    Text(title)
                        .font(PaperFont.font(size: 16.5, weight: .semibold))
                        .foregroundColor(Paper.ink)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                    if let wave {
                        AudioWaveformIndicator(isPlaying: true, color: wave)
                    }
                }

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(PaperFont.font(size: 12.5))
                        .foregroundColor(Paper.inkSecondary)
                        .lineLimit(2)
                }

                if let note {
                    Text(note)
                        .font(PaperFont.font(size: 11, weight: .semibold))
                        .foregroundColor(Paper.gold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                if let progress {
                    progressBar(progress)
                        .padding(.top, 4)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var hasTopLine: Bool {
        badge != nil || !(eyebrow ?? "").isEmpty
    }

    private func eyebrowText(_ text: String) -> some View {
        Text(text)
            .font(PaperFont.font(size: 10, weight: .semibold))
            .tracking(0.9)
            .foregroundColor(Paper.gold)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var trailing: some View {
        Image(systemName: trailingSymbol ?? "chevron.right")
            .font(.system(size: trailingSymbol == nil ? 13 : 16, weight: .semibold))
            .foregroundColor(trailingSymbol == nil ? Paper.inkTertiary : Paper.gold)
    }

    private func plusButton(_ plus: HomeCardPlus) -> some View {
        Button(action: plus.action) {
            Image(systemName: "plus")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Paper.gold)
                .frame(width: 36, height: 36)
                .background(Circle().strokeBorder(Paper.gold.opacity(0.6), lineWidth: 1))
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.9))
        .accessibilityLabel(Text(plus.accessibilityLabel))
    }

    private func progressBar(_ progress: HomeCardProgress) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text(progress.title)
                    .font(PaperFont.font(size: 11))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text("\(progress.done)/\(progress.total)")
                    .font(PaperFont.font(size: 11, weight: .medium))
                    .fixedSize()
            }
            .foregroundColor(Paper.inkSecondary)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Paper.hairline)
                    Capsule()
                        .fill(Paper.goldFill)
                        .frame(width: max(3, geo.size.width * CGFloat(progress.fraction)))
                }
            }
            .frame(height: 3)
        }
    }

    // MARK: Плитка

    /// Сколько на квадратной плитке занимает всё, кроме ниши: поля, две строки названия и подпись
    private static let tileTextHeight: CGFloat = 82

    private var squareFace: some View {
        GeometryReader { proxy in
            let nicheHeight = max(40, proxy.size.height - Self.tileTextHeight)
            VStack(spacing: 0) {
                HomeNiche(art: art, width: nicheHeight * HomeNichePainter.field.width / HomeNichePainter.field.height)
                    .padding(.top, 14)

                Text(title)
                    .font(PaperFont.font(size: 14.5, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                    .padding(.top, 9)

                tileCaption
                    .padding(.top, 2)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .overlay(alignment: .topLeading) {
            if showsBadgeOnTile, let badge {
                HomeCardBadgeView(badge: badge)
                    .padding(.top, 11)
                    .padding(.leading, 10)
            }
        }
    }

    @ViewBuilder
    private var tileCaption: some View {
        if let status, !status.isEmpty {
            Text(status)
                .font(PaperFont.font(size: 11))
                .foregroundColor(Paper.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else if let eyebrow, !eyebrow.isEmpty {
            eyebrowText(eyebrow)
        }
    }

    private var wideFace: some View {
        HStack(spacing: 16) {
            HomeNiche(art: art, width: 70)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(PaperFont.font(size: 18, weight: .semibold))
                    .foregroundColor(Paper.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(PaperFont.font(size: 13))
                        .foregroundColor(Paper.inkSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                if let note {
                    Text(note)
                        .font(PaperFont.font(size: 12, weight: .semibold))
                        .foregroundColor(Paper.gold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            trailing
        }
        .padding(.leading, 16)
        .padding(.trailing, 18)
        .frame(minHeight: 104)
    }
}

// MARK: - Лист карточки списка
private struct HomeListSheet: ViewModifier {
    let name: String
    let rim: Color?

    func body(content: Content) -> some View {
        content
            .padding(.leading, 15)
            .padding(.trailing, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 98)
            .paperSheet(cornerRadius: HomeSectionCard.cornerRadius, hasSnow: false)
            .overlay(
                RoundedRectangle(cornerRadius: HomeSectionCard.cornerRadius, style: .continuous)
                    .strokeBorder(rim ?? Color.clear, lineWidth: 1)
            )
            .winterDrift(name)
    }
}

// MARK: - Отметка
private struct HomeCardBadgeView: View {
    let badge: HomeCardBadge

    var body: some View {
        HStack(spacing: 2) {
            if let symbol = badge.symbol {
                Image(systemName: symbol)
                    .font(.system(size: 8))
            }
            Text(badge.text)
                .font(PaperFont.font(size: 8, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundColor(badge.color)
        .padding(.horizontal, 5)
        .padding(.vertical, 2)
        // Своя подложка: на плитке отметка может задеть свод ниши
        .background(Capsule().fill(SanctuaryPalette.surfaceLit))
        .overlay(Capsule().strokeBorder(badge.color.opacity(0.6), lineWidth: 0.8))
        .fixedSize()
    }
}
