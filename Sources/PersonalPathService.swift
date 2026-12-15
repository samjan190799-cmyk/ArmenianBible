import Foundation

// MARK: - Запрос к ИИ: написать дни «Личного пути»
/// ИИ присылает ссылки и свои слова, приложение проверяет ссылки по офлайн-Библии (PersonalPathLogic).
/// Запрос идёт через тот же сервер, что и остальной ИИ, задачей `.verse` (подбор стиха). Без новой задачи на сервере
/// подписку для дней 2–7 проверяет само приложение: так сервер Worker этой функцией не затрагивается.
@MainActor
enum PersonalPathService {
    /// Пишет `count` дней, начиная с номера `startDay`. Бросает ошибку с готовым для человека текстом
    static func writeDays(topic: PathTopic, startDay: Int, count: Int, avoiding: [PathPassage], language: AppLanguage) async throws -> [PathDay] {
        let asked = count + PersonalPathLogic.extraCandidates
        // Армянский текст занимает заметно больше токенов, чем русский и английский
        let perDay = language == .armenian ? 420 : 240
        let answer = try await AIProxy.generate(
            prompt: PersonalPathLogic.userPrompt(
                topic: topic,
                startDay: startDay,
                count: count,
                asked: asked,
                language: language,
                avoid: avoiding,
                memory: memoryNote()
            ),
            systemPrompt: PersonalPathLogic.systemPrompt(),
            jsonMode: true,
            maxTokens: min(4000, perDay * asked + 300),
            task: .verse
        )
        let candidates = PersonalPathLogic.parse(answer)
        let known = Set(avoiding)
        let days = await Task.detached(priority: .userInitiated) {
            PersonalPathLogic.validated(candidates, startDay: startDay, count: count, avoiding: known)
        }.value
        guard !days.isEmpty else {
            throw NSError(domain: "PersonalPath", code: 422, userInfo: [NSLocalizedDescriptionKey: AIProxy.messagePrefix + failureText(language)])
        }
        return days
    }

    /// Что человек просил запомнить о себе (память чата, только по подписке и после его согласия); иначе nil
    private static func memoryNote() -> String? {
        guard SubscriptionManager.premiumSnapshot, AIServerConsent.isMemoryGiven else { return nil }
        let memory = AIMemoryStore.shared
        guard memory.isEnabled else { return nil }
        let facts = memory.entries(of: .fact).map { $0.text }.filter { !$0.isEmpty }
        guard !facts.isEmpty else { return nil }
        return String(facts.joined(separator: "; ").prefix(400))
    }

    static func failureText(_ language: AppLanguage) -> String {
        language.pick(
            hy: "Չհաջողվեց կազմել ճանապարհը։ Ստուգեք կապը և փորձեք կրկին։",
            ru: "Не удалось составить путь. Проверьте интернет и попробуйте ещё раз.",
            en: "Couldn't write the path. Check your connection and try again."
        )
    }

    /// Текст ошибки для экрана: сообщения нашего сервера уже написаны для человека, остальное заменяем общим
    static func message(for error: Error, language: AppLanguage) -> String {
        let text = (error as NSError).localizedDescription
        if text.hasPrefix(AIProxy.messagePrefix) {
            return String(text.dropFirst(AIProxy.messagePrefix.count))
        }
        return failureText(language)
    }
}
