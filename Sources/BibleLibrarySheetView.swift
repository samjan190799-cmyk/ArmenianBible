import SwiftUI

// MARK: - Выбор издания Библии

struct BibleLibrarySheetView: View {
    @ObservedObject var manager = BibleManager.shared
    @Binding var isPresented: Bool
    @State private var selection: AppLanguage = BibleManager.shared.appLanguage

    private struct Edition: Identifiable {
        let language: AppLanguage
        let title: String
        let subtitleKey: String
        let pigment: LuysPigment

        var id: String { language.rawValue }
    }

    private static let editions = [
        Edition(language: .armenian, title: "Աստվածաշունչ", subtitleKey: "edition_armenian_subtitle", pigment: .garnet),
        Edition(language: .russian, title: "Библия", subtitleKey: "edition_russian_subtitle", pigment: .lapis),
        Edition(language: .english, title: "Holy Bible", subtitleKey: "edition_english_subtitle", pigment: .moss)
    ]

    var body: some View {
        VStack(spacing: 0) {
            LuysScreenTitle(
                title: "library_title".localized(for: manager.appLanguage),
                subtitle: "library_subtitle".localized(for: manager.appLanguage),
                language: manager.appLanguage
            )
            .padding(.top, 30)

            HStack(alignment: .top, spacing: 16) {
                ForEach(Self.editions) { edition in
                    cover(edition)
                }
            }
            .padding(.top, 22)

            Text(selectedEdition.subtitleKey.localized(for: manager.appLanguage))
                .font(PaperFont.font(size: 14))
                .foregroundColor(Paper.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)

            Spacer(minLength: 16)

            Button("button_read_bible".localized(for: manager.appLanguage), action: applySelection)
                .buttonStyle(LuysButtonStyle())
        }
        .frame(maxWidth: 440)
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .background(PaperBackground())
    }

    private var selectedEdition: Edition {
        Self.editions.first { $0.language == selection } ?? Self.editions[0]
    }

    private func cover(_ edition: Edition) -> some View {
        let isSelected = edition.language == selection
        return Button {
            Haptics.selection()
            withAnimation(PaperMotion.animation(PaperMotion.appear)) {
                selection = edition.language
            }
        } label: {
            VStack(spacing: 11) {
                BibleCover(title: edition.title, pigment: edition.pigment)
                    .shadow(color: Color.black.opacity(isSelected ? 0.3 : 0.12), radius: isSelected ? 12 : 5, y: isSelected ? 7 : 3)
                    .padding(5)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(isSelected ? Paper.goldFill : Color.clear, lineWidth: 1.6)
                    )
                Text(edition.language.displayName)
                    .font(PaperFont.font(size: 13.5, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? Paper.ink : Paper.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .opacity(isSelected ? 1 : 0.72)
            .contentShape(Rectangle())
        }
        .buttonStyle(FluidSpringButtonStyle(scaleDown: 0.96))
        .accessibilityLabel(Text("\(edition.title), \(edition.language.displayName)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Применяем выбор и закрываем лист
    private func applySelection() {
        Haptics.impact(.soft)
        withAnimation {
            manager.setAppLanguage(selection)
        }
        isPresented = false
    }
}

// MARK: - Обложка

/// Кожаный переплёт с золотым тиснением: арка с хачкаром и название
private struct BibleCover: View {
    let title: String
    let pigment: LuysPigment

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack {
                leather(width: width)
                VStack(spacing: width * 0.1) {
                    LuysIconNiche(symbol: "cross.fill", pigment: pigment, width: width * 0.5)
                    Text(title)
                        .font(PaperFont.font(size: width * 0.12, weight: .semibold))
                        .foregroundColor(HomeNichePainter.gilt)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, width * 0.13)
                }
                .padding(.leading, width * 0.04)
            }
        }
        .aspectRatio(0.72, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func leather(width: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let gold = HomeNichePainter.gilt
        return shape
            .fill(LinearGradient(
                colors: [ManuscriptRenderer.c(pigment.colors.top), ManuscriptRenderer.c(pigment.colors.bottom)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ))
            // Корешок
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Color.black.opacity(0.2))
                    .frame(width: width * 0.07)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(gold.opacity(0.75), lineWidth: 1)
                    .padding(EdgeInsets(top: width * 0.06, leading: width * 0.12, bottom: width * 0.06, trailing: width * 0.06))
            }
            .clipShape(shape)
    }
}
