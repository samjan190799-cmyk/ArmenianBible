import SwiftUI

// MARK: - Новогодняя записка: общие части экрана и картинки

/// Ночное небо со звёздами за свитком
struct WinterNoteNight: View {
    let isLit: Bool

    var body: some View {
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
        }
    }
}

/// Валик свитка. На верхнем лежат еловые ветви с гранатами
struct WinterNoteRoll: View {
    var hasSprig = false

    var body: some View {
        Canvas { context, _ in
            WinterNoteArt.drawRoll(in: context)
        }
        .frame(width: WinterNoteArt.roll.width, height: WinterNoteArt.roll.height)
        .overlay {
            if hasSprig {
                Canvas { context, size in
                    WinterArt.drawSprig(at: CGPoint(x: size.width / 2, y: size.height / 2), in: context)
                }
                .frame(width: 260, height: 70)
                .offset(y: -6)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Картинка, которая уходит другу
/// Раскрытый свиток в снежной ночи, каким его видно на экране записки: 360 на 640 точек, в файле 1080 на 1920.
/// Перо уже дописало, снежинки замерли
struct WinterNoteCard: View {
    let language: AppLanguage

    var body: some View {
        let page = WinterNote.page(language)
        let lines = page.colophonLines
        return ZStack {
            WinterNoteNight(isLit: true)
            Canvas { context, size in
                WinterArt.drawSnowfall(Array(WinterArt.pageFlakes.prefix(96)), at: 40, size: size, tint: 0xF1F5FB, rim: 0x8FA8C6,
                                       rimAlpha: 0, calmBelow: .infinity, in: context)
            }
            VStack(spacing: 0) {
                WinterNoteRoll(hasSprig: true)
                    .zIndex(1)
                ManuscriptPageView(
                    page: page,
                    sheen: CGPoint(x: 0.2, y: -0.1),
                    colophon: (opening: WinterNote.greeting(language), name: lines.name, date: lines.date)
                )
                WinterNoteRoll()
            }
            .background {
                Rectangle()
                    .fill(ManuscriptPalette.color(0x0B1122))
                    .padding(.horizontal, 24)
                    .shadow(color: Color.black.opacity(0.55), radius: 16, x: 0, y: 10)
            }
            .scaleEffect(0.79)
            .offset(y: -4)
            Text(verbatim: "Luys · Armenian Bible")
                .font(PaperFont.font(size: 13, weight: .semibold))
                .foregroundColor(ManuscriptPalette.color(0xF2E8CF))
                .offset(y: 297)
        }
        .frame(width: ManuscriptGeometry.size.width, height: ManuscriptGeometry.size.height)
        .clipped()
    }
}
