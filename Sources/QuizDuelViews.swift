import SwiftUI

// MARK: - Тексты дуэли на трёх языках
enum QuizDuelText {
    static func opponent(_ name: String?, _ language: AppLanguage) -> String {
        name ?? language.pick(hy: "Մրցակից", ru: "Соперник", en: "Opponent")
    }

    static func categoryLine(_ duel: QuizDuel, _ language: AppLanguage) -> String {
        let count = language.pick(hy: "\(duel.n) հարց", ru: "\(duel.n) вопросов", en: "\(duel.n) questions")
        return count + " · " + duel.category.title(for: language)
    }

    /// Итог для того, чей счёт `mine`, против `theirs`
    static func verdict(mine: Int, theirs: Int, _ language: AppLanguage) -> String {
        if mine > theirs {
            return language.pick(hy: "Դուք հաղթեցիք", ru: "Вы победили", en: "You won")
        }
        if mine < theirs {
            let gap = theirs - mine
            return language.pick(hy: "Մրցակիցը առաջ է \(gap) միավորով", ru: "Соперник впереди на \(gap)", en: "Your opponent leads by \(gap)")
        }
        return language.pick(hy: "Ոչ-ոքի", ru: "Ничья", en: "A draw")
    }

    /// Сообщение со ссылкой: вызов (счёт у одного) или ответ (счёт у обоих)
    static func shareMessage(for duel: QuizDuel, url: URL, _ language: AppLanguage) -> String {
        let n = duel.n
        let text: String
        if let q = duel.q, let r = duel.r {
            text = language.pick(
                hy: "Մենամարտը կայացավ: Ինձ՝ \(q)/\(n), քեզ՝ \(r)/\(n): Ռեվանշ՞",
                ru: "Дуэль сыграна! У меня \(q) из \(n), у тебя \(r). Реванш?",
                en: "Duel played! I scored \(q) of \(n), you \(r). Rematch?"
            )
        } else {
            let r = duel.r ?? 0
            text = language.pick(
                hy: "Խաղանք Աստվածաշնչի վիկտորինա: Իմ արդյունքը՝ \(r)/\(n): Կհաղթե՞ս:",
                ru: "Сыграем в библейскую викторину? Мой счёт: \(r) из \(n). Побьёшь?",
                en: "Shall we play a Bible quiz? My score: \(r) of \(n). Can you beat it?"
            )
        }
        return text + "\n" + url.absoluteString
    }
}

// MARK: - Счёт двоих
/// Два числа рядом. У того, кто впереди, число золотое
struct QuizDuelScores: View {
    let mine: Int
    let theirs: Int
    let total: Int
    let opponent: String
    let language: AppLanguage

    var body: some View {
        HStack(spacing: 0) {
            column(title: language.pick(hy: "Դուք", ru: "Вы", en: "You"), score: mine, isAhead: mine > theirs)
            Rectangle()
                .fill(Paper.hairline)
                .frame(width: 1, height: 58)
            column(title: opponent, score: theirs, isAhead: theirs > mine)
        }
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .paperSheet(cornerRadius: 20)
    }

    private func column(title: String, score: Int, isAhead: Bool) -> some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(score)")
                    .font(PaperFont.font(size: 38, weight: .semibold).monospacedDigit())
                    .foregroundColor(isAhead ? Paper.gold : Paper.ink)
                Text("/ \(total)")
                    .font(PaperFont.font(size: 16, weight: .medium).monospacedDigit())
                    .foregroundColor(Paper.inkSecondary)
            }
            Text(title)
                .font(PaperFont.font(size: 14.5))
                .foregroundColor(Paper.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, 10)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// «Закрыть» под главной кнопкой
struct QuizCloseLink: View {
    let language: AppLanguage
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Text(language.pick(hy: "Փակել", ru: "Закрыть", en: "Close"))
                .font(PaperFont.font(size: 15.5, weight: .medium))
                .foregroundColor(Paper.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Приглашение: друг бросил вызов
struct QuizDuelInviteView: View {
    let duel: QuizDuel
    let language: AppLanguage
    let onAccept: () -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                LuysIconNiche(symbol: "flag.2.crossed", pigment: .garnet, width: 92)

                LuysScreenTitle(
                    title: language.pick(hy: "Մենամարտի հրավեր", ru: "Вызов на дуэль", en: "A duel challenge"),
                    subtitle: language.pick(
                        hy: "\(QuizDuelText.opponent(duel.a, language))-ը Ձեզ հրավիրում է Աստվածաշնչի վիկտորինայի",
                        ru: "\(QuizDuelText.opponent(duel.a, language)) вызывает вас на библейскую викторину",
                        en: "\(QuizDuelText.opponent(duel.a, language)) challenges you to a Bible quiz"
                    ),
                    language: language
                )

                VStack(spacing: 5) {
                    Text("\(duel.r ?? 0) / \(duel.n)")
                        .font(PaperFont.font(size: 38, weight: .semibold).monospacedDigit())
                        .foregroundColor(Paper.gold)
                    Text(language.pick(hy: "Մրցակցի արդյունքը", ru: "Счёт соперника", en: "Opponent's score"))
                        .font(PaperFont.font(size: 15, weight: .medium))
                        .foregroundColor(Paper.ink)
                    Text(QuizDuelText.categoryLine(duel, language))
                        .font(PaperFont.font(size: 13.5))
                        .foregroundColor(Paper.inkSecondary)
                }
                .multilineTextAlignment(.center)
                .padding(20)
                .frame(maxWidth: .infinity)
                .paperSheet(cornerRadius: 20)
                .accessibilityElement(children: .combine)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            LuysBottomBar {
                Button(language.pick(hy: "Ընդունել հրավերը", ru: "Принять вызов", en: "Accept the challenge")) {
                    Haptics.impact(.soft)
                    onAccept()
                }
                .buttonStyle(LuysButtonStyle())
            }
        }
    }
}

// MARK: - Итог партии: вызов отправляется, ответ сравнивается
struct QuizDuelFinishView: View {
    /// Дуэль так, как она была задана к началу партии (счёта игрока в ней ещё нет)
    let duel: QuizDuel
    /// Играл тот, кто принял вызов (у автора вызова это false)
    let isResponder: Bool
    let myScore: Int
    let language: AppLanguage
    /// Готовая дуэль со счётом игрока: из неё делается ссылка для отправки
    let onShare: (QuizDuel) -> Void
    let onRematch: () -> Void
    let onClose: () -> Void

    @AppStorage("luys_manuscript_name") private var name = ""

    private func sharedDuel() -> QuizDuel {
        var result = duel
        if isResponder {
            result.b = PairLink.clean(name, limit: 40)
            result.q = myScore
        } else {
            result.a = PairLink.clean(name, limit: 40)
            result.r = myScore
        }
        return result
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                if isResponder, let theirs = duel.r {
                    LuysIconNiche(symbol: "flag.checkered", pigment: .garnet, width: 92)
                    LuysScreenTitle(
                        title: QuizDuelText.verdict(mine: myScore, theirs: theirs, language),
                        subtitle: QuizDuelText.categoryLine(duel, language),
                        language: language
                    )
                    QuizDuelScores(
                        mine: myScore,
                        theirs: theirs,
                        total: duel.n,
                        opponent: QuizDuelText.opponent(duel.a, language),
                        language: language
                    )
                } else {
                    QuizScoreNiche(score: myScore, total: duel.n)
                    Text(language.pick(
                        hy: "Ուղարկեք մարտահրավերը ընկերոջը. նա կխաղա նույն հարցերը:",
                        ru: "Отправьте вызов другу: он сыграет те же вопросы.",
                        en: "Send the challenge to a friend: they will play the same questions."
                    ))
                    .font(PaperFont.font(size: 16))
                    .foregroundColor(Paper.inkSecondary)
                    .lineSpacing(AIChatText.spacing(16, line: 1.42, language: language))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 320)
                }

                TextField(
                    "",
                    text: $name,
                    prompt: Text.fieldPrompt(language.pick(
                        hy: "Ձեր անունը (ստորագրության համար)",
                        ru: "Ваше имя (для подписи)",
                        en: "Your name (as a signature)"
                    ))
                )
                .submitLabel(.done)
                .luysField()

                VStack(spacing: 12) {
                    Button {
                        Haptics.impact(.soft)
                        onShare(sharedDuel())
                    } label: {
                        LuysButtonLabel(
                            title: isResponder
                                ? language.pick(hy: "Ուղարկել արդյունքը", ru: "Отправить результат", en: "Send the result")
                                : language.pick(hy: "Ուղարկել մարտահրավերը", ru: "Отправить вызов", en: "Send the challenge"),
                            symbol: "square.and.arrow.up"
                        )
                    }
                    .buttonStyle(LuysButtonStyle())

                    if isResponder {
                        Button(language.pick(hy: "Ռեվանշ", ru: "Реванш", en: "Rematch")) {
                            onRematch()
                        }
                        .buttonStyle(LuysButtonStyle(kind: .secondary))
                    }

                    QuizCloseLink(language: language, action: onClose)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }
}

// MARK: - Итог дуэли, когда друг прислал ответ
struct QuizDuelResultView: View {
    let duel: QuizDuel
    let language: AppLanguage
    let onRematch: () -> Void
    let onClose: () -> Void

    var body: some View {
        let mine = duel.r ?? 0
        let theirs = duel.q ?? 0
        ScrollView(showsIndicators: false) {
            VStack(spacing: 24) {
                LuysIconNiche(symbol: "trophy", pigment: .amber, width: 92)

                LuysScreenTitle(
                    title: QuizDuelText.verdict(mine: mine, theirs: theirs, language),
                    subtitle: language.pick(hy: "Մենամարտի արդյունքը", ru: "Итог дуэли", en: "Duel result")
                        + " · " + QuizDuelText.categoryLine(duel, language),
                    language: language
                )

                QuizDuelScores(
                    mine: mine,
                    theirs: theirs,
                    total: duel.n,
                    opponent: QuizDuelText.opponent(duel.b, language),
                    language: language
                )

                VStack(spacing: 12) {
                    Button(language.pick(hy: "Ռեվանշ", ru: "Реванш", en: "Rematch")) {
                        onRematch()
                    }
                    .buttonStyle(LuysButtonStyle())

                    QuizCloseLink(language: language, action: onClose)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }
}
