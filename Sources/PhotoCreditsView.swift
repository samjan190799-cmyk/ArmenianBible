import SwiftUI

// MARK: - Авторы фотографий
// Лицензия CC BY требует называть автора, источник и лицензию и сообщать, что снимок изменён,
// там, где это видит человек, а не только в репозитории. Здесь перечислены только такие кадры;
// все остальные (с указанием ассетов) — в PHOTO_CREDITS.md.
// Добавили снимок с лицензией CC BY — добавьте строку в PhotoCredits.attributed.

struct PhotoCredit: Identifiable {
    /// Название снимка у автора
    let title: String
    let author: String
    let license: String
    let licenseLink: String
    let sourceLink: String

    var id: String { sourceLink }
}

enum PhotoCredits {
    private static let by20 = "https://creativecommons.org/licenses/by/2.0/"
    private static let by30 = "https://creativecommons.org/licenses/by/3.0/"
    private static let by40 = "https://creativecommons.org/licenses/by/4.0/"

    static let attributed: [PhotoCredit] = [
        PhotoCredit(title: "The Hachkar in Haghpat, Armenia", author: "Rita Willaert", license: "CC BY 2.0", licenseLink: by20,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:The_Hachkar_in_Haghpat,_Armenia.jpg"),
        PhotoCredit(title: "Khatchkar at Goshavank Monastery in Armenia", author: "Inna", license: "CC BY 2.0", licenseLink: by20,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Khatchkar_at_Goshavank_Monastery_in_Armenia.jpg"),
        PhotoCredit(title: "Geghard - khachkar Proshian church", author: "Rita Willaert", license: "CC BY 2.0", licenseLink: by20,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Geghard_-_khachkar_Proshian_church.jpg"),
        PhotoCredit(title: "Khachkar-raffi kojian-IMG 0513", author: "Raffi Kojian", license: "CC BY 3.0", licenseLink: by30,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Khachkar-raffi_kojian-IMG_0513.JPG"),
        PhotoCredit(title: "Tatev-Monastery-building-Armenia", author: "acediscovery", license: "CC BY 4.0", licenseLink: by40,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Tatev-Monastery-building-Armenia.jpg"),
        PhotoCredit(title: "Tatev Monastery, Tatev, Armenia", author: "© Vyacheslav Argenberg", license: "CC BY 4.0", licenseLink: by40,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Tatev_Monastery,_Tatev,_Armenia.jpg"),
        PhotoCredit(title: "Noravank", author: "Arian Zwegers", license: "CC BY 2.0", licenseLink: by20,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Noravank_(35283103663).jpg"),
        PhotoCredit(title: "Odzun Armenian Apostolic Church", author: "SyuzanHayki", license: "CC BY 4.0", licenseLink: by40,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Odzun_Armenian_Apostolic_Church.jpg"),
        PhotoCredit(title: "Sevanavank 2022 1", author: "Well-read MountainMan", license: "CC BY 4.0", licenseLink: by40,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Sevanavank_2022_1.jpg"),
        PhotoCredit(title: "Geghard Monastery, Gavit, Armenia", author: "© Vyacheslav Argenberg", license: "CC BY 4.0", licenseLink: by40,
                    sourceLink: "https://commons.wikimedia.org/wiki/File:Geghard_Monastery,_Gavit,_Armenia.jpg")
    ]
}

// MARK: - Экран «Авторы фото»
struct PhotoCreditsView: View {
    @ObservedObject private var manager = BibleManager.shared
    @Environment(\.dismiss) private var dismiss

    private func t(_ key: String) -> String {
        key.localized(for: manager.appLanguage)
    }

    var body: some View {
        ZStack {
            PaperBackground()

            VStack(spacing: 0) {
                headerView

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        noteText(t("photo_credits_intro"))

                        ForEach(PhotoCredits.attributed) { credit in
                            creditRow(credit)
                        }

                        noteText(t("photo_credits_others"))
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 24)
                }
            }
            .frame(maxWidth: 680)
        }
        .preferredColorScheme(manager.appearanceMode.colorScheme)
    }

    private var headerView: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Paper.inkSecondary)
                    .padding(9)
                    .background(Paper.sheet)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Paper.ink.opacity(0.08), lineWidth: 1))
            }
            .buttonStyle(ScaleButtonStyle())
            .accessibilityLabel(Text(t("close_button")))
            Text(t("photo_credits_title"))
                .font(PaperFont.font(size: 20, weight: .semibold))
                .foregroundColor(Paper.ink)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    private func noteText(_ text: String) -> some View {
        Text(text)
            .font(PaperFont.font(size: 12))
            .foregroundColor(Paper.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func creditRow(_ credit: PhotoCredit) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(credit.title)
                .font(PaperFont.font(size: 14, weight: .semibold))
                .foregroundColor(Paper.ink)
            Text("\(credit.author) · \(credit.license)")
                .font(PaperFont.font(size: 12))
                .foregroundColor(Paper.inkSecondary)
            HStack(spacing: 16) {
                if let url = URL(string: credit.sourceLink) {
                    Link(t("photo_credits_source"), destination: url)
                }
                if let url = URL(string: credit.licenseLink) {
                    Link(t("photo_credits_license"), destination: url)
                }
            }
            .font(PaperFont.font(size: 12, weight: .semibold))
            .tint(manager.accentTheme.color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .paperSheet(cornerRadius: 14)
    }
}
