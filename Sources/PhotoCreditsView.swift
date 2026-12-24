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
        VStack(spacing: 0) {
            LuysSheetBar(title: t("photo_credits_title"), language: manager.appLanguage) {
                dismiss()
            }

            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 14) {
                    noteText(t("photo_credits_intro"))

                    VStack(spacing: 0) {
                        ForEach(PhotoCredits.attributed) { credit in
                            creditRow(credit)
                            if credit.id != PhotoCredits.attributed.last?.id {
                                LuysDivider(inset: 16)
                            }
                        }
                    }
                    .paperSheet(cornerRadius: 20)

                    noteText(t("photo_credits_others"))
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 28)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
        .background(PaperBackground())
        .preferredColorScheme(manager.appearanceMode.colorScheme)
    }

    private func noteText(_ text: String) -> some View {
        Text(text)
            .font(PaperFont.font(size: 13.5))
            .foregroundColor(Paper.inkSecondary)
            .lineSpacing(AIChatText.spacing(13.5, line: 1.4, language: manager.appLanguage))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 6)
    }

    private func creditRow(_ credit: PhotoCredit) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(credit.title)
                .font(PaperFont.font(size: 16, weight: .medium))
                .foregroundColor(Paper.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(credit.author) · \(credit.license)")
                .font(PaperFont.font(size: 13.5))
                .foregroundColor(Paper.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 22) {
                if let url = URL(string: credit.sourceLink) {
                    creditLink(t("photo_credits_source"), url)
                }
                if let url = URL(string: credit.licenseLink) {
                    creditLink(t("photo_credits_license"), url)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private func creditLink(_ title: String, _ url: URL) -> some View {
        Link(destination: url) {
            Text(title)
                .font(PaperFont.font(size: 14, weight: .semibold))
                .foregroundColor(Paper.gold)
                .frame(minHeight: 40)
                .contentShape(Rectangle())
        }
    }
}
