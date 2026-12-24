import SwiftUI

// MARK: - Повод для листа: готовое благословение, которое можно изменить
// До сих пор в «Рукописи» писался только стих. Теперь можно написать своё: благословение, молитву, пожелание.
// Готовые поводы (крестины, день рождения, свадьба, Пасха, Рождество, благодарность) подставляют текст,
// который можно переписать как угодно; такие листы дарят близким.
enum ManuscriptOccasion: String, CaseIterable, Identifiable {
    case baptism, birthday, wedding, easter, christmas, gratitude

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .baptism: return "drop.fill"
        case .birthday: return "gift.fill"
        case .wedding: return "heart.fill"
        case .easter: return "sun.max.fill"
        case .christmas: return "star.fill"
        case .gratitude: return "hands.sparkles.fill"
        }
    }

    func title(for language: AppLanguage) -> String {
        switch self {
        case .baptism: return language.pick(hy: "Մկրտություն", ru: "Крестины", en: "Baptism")
        case .birthday: return language.pick(hy: "Ծնունդ", ru: "День рождения", en: "Birthday")
        case .wedding: return language.pick(hy: "Հարսանիք", ru: "Свадьба", en: "Wedding")
        case .easter: return language.pick(hy: "Զատիկ", ru: "Пасха", en: "Easter")
        case .christmas: return language.pick(hy: "Ծնունդ Քրիստոսի", ru: "Рождество", en: "Christmas")
        case .gratitude: return language.pick(hy: "Շնորհակալություն", ru: "Благодарность", en: "Gratitude")
        }
    }

    /// Готовый текст: короткий, чтобы на листе он выглядел как строфа рукописи
    func text(for language: AppLanguage) -> String {
        switch self {
        case .baptism:
            return language.pick(
                hy: "Այսօր դու վերստին ծնվեցիր վերևից: Թող Տերը պահպանի քեզ քո բոլոր ճանապարհներին:",
                ru: "Сегодня ты родился свыше. Да хранит тебя Господь на всех путях твоих.",
                en: "Today you are born from above. May the Lord keep you in all your ways."
            )
        case .birthday:
            return language.pick(
                hy: "Թող Տերը օրհնի քեզ և պահպանի քեզ: Թող Նրա լույսը լուսավորի քո ամեն օրը:",
                ru: "Да благословит тебя Господь и сохранит тебя. Да озарит свет Его каждый твой день.",
                en: "The Lord bless you and keep you. May His light shine on every day of your life."
            )
        case .wedding:
            return language.pick(
                hy: "Թող Տերը օրհնի ձեր միությունը սիրով, խաղաղությամբ և ուրախությամբ ձեր կյանքի բոլոր օրերին:",
                ru: "Да благословит Господь ваш союз любовью, миром и радостью на все дни жизни.",
                en: "May the Lord bless your union with love, peace and joy all the days of your life."
            )
        case .easter:
            return language.pick(
                hy: "Քրիստոս յարեաւ ի մեռելոց: Օրհնեալ է յարութիւնն Քրիստոսի:",
                ru: "Христос воскрес из мёртвых! Радость и свет воскресения да наполнят ваш дом.",
                en: "Christ is risen from the dead! May the joy and light of the Resurrection fill your home."
            )
        case .christmas:
            return language.pick(
                hy: "Քրիստոս ծնաւ եւ յայտնեցաւ: Օրհնեալ է յայտնութիւնն Քրիստոսի:",
                ru: "Христос родился и явился! Благословенно явление Христа.",
                en: "Christ is born and revealed! Blessed is the revelation of Christ."
            )
        case .gratitude:
            return language.pick(
                hy: "Շնորհակալ եմ Տիրոջը ամեն ինչի համար՝ օրվա լույսի, հարազատների և յուրաքանչյուր շնչի համար:",
                ru: "Благодарю Господа за всё, что Он дал: за свет дня, за близких и за каждый вздох.",
                en: "I thank the Lord for all He has given: the light of day, my loved ones and every breath."
            )
        }
    }
}

// MARK: - Окно «Свой текст»
struct ManuscriptComposeSheet: View {
    let language: AppLanguage
    /// Текст и подпись под ним: из них создаётся лист, который открывается в мастерской
    let onCreate: (_ text: String, _ caption: String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var occasion: ManuscriptOccasion? = nil

    /// Больше текст на странице не помещается красиво: вёрстка уменьшает кегль, но строфа должна оставаться строфой
    static let characterLimit = 300

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var caption: String {
        occasion?.title(for: language) ?? language.pick(hy: "Սրտանց", ru: "От всего сердца", en: "From the heart")
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(language.pick(
                        hy: "Գրեք օրհնություն, աղոթք կամ մաղթանք: Գրիչը կգրի այն մագաղաթի վրա:",
                        ru: "Напишите благословение, молитву или пожелание. Перо выпишет его на пергаменте.",
                        en: "Write a blessing, prayer or wish. The quill will write it on parchment."
                    ))
                    .font(PaperFont.font(size: 15.5))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(15.5, line: 1.4, language: language))
                    .fixedSize(horizontal: false, vertical: true)

                    LuysChipStrip {
                        ForEach(ManuscriptOccasion.allCases) { item in
                            LuysChip(title: item.title(for: language), symbol: item.icon, isSelected: occasion == item) {
                                occasion = item
                                text = item.text(for: language)
                            }
                        }
                    }
                    .padding(.horizontal, -20)

                    VStack(alignment: .trailing, spacing: 6) {
                        TextEditor(text: $text)
                            .font(PaperFont.font(size: 17))
                            .foregroundColor(Paper.ink)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 170)
                            .padding(10)
                            .paperField(cornerRadius: 18)
                        Text("\(text.count)/\(Self.characterLimit)")
                            .font(PaperFont.font(size: 13).monospacedDigit())
                            .foregroundColor(Paper.inkSecondary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                LuysBottomBar {
                    Button {
                        guard !trimmed.isEmpty else { return }
                        ManuscriptStats.track(occasion == nil ? "ms_compose_free" : "ms_compose_occasion")
                        onCreate(trimmed, caption)
                        dismiss()
                    } label: {
                        LuysButtonLabel(
                            title: language.pick(hy: "Գրել մագաղաթի վրա", ru: "Написать на пергаменте", en: "Write on parchment"),
                            symbol: "pencil.and.outline"
                        )
                    }
                    .buttonStyle(LuysButtonStyle())
                    .disabled(trimmed.isEmpty)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .background(PaperBackground())
            .navigationTitle(language.pick(hy: "Իմ տեքստը", ru: "Свой текст", en: "Your text"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                LuysCloseItem(language: language) { dismiss() }
            }
            .onChange(of: text) { value in
                if value.count > Self.characterLimit {
                    text = String(value.prefix(Self.characterLimit))
                }
            }
            .onAppear {
                ManuscriptStats.track("ms_compose")
            }
        }
    }
}
