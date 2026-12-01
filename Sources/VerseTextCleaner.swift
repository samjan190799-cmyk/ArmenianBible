import Foundation

/// Убирает из текста стиха служебные пометки, оставшиеся в базе от источников перевода.
///
/// Что встречается в `bible.db` и что с этим делается:
/// - `{nl}` (знак абзаца), `{*}` и `{0}`…`{5}` (якоря сносок, самих сносок в базе нет): убираются
/// - `{was}` (английский, слово, добавленное переводчиком): слово остаётся, скобки убираются
/// - `{lamp: or, candle}`, `{… Heb. …}`, `{feed or, rule}` (примечания переводчиков): убираются целиком
/// - `«{Written to the Romans…}»` (подписи под посланиями, не часть стиха): убираются целиком
///
/// Квадратные скобки не трогаются: это заголовки Псалмов и спорные места Писания, они часть текста.
/// Текст без фигурных скобок возвращается как есть, без копирования.
enum VerseTextCleaner {
    private static let punctuation: Set<Character> = [",", ".", ";", ":", "!", "?", "։"]

    static func clean(_ raw: String) -> String {
        guard raw.contains("{") || raw.contains("}") else { return raw }

        let chars = Array(raw)
        var out: [Character] = []
        // Длина `out` сразу после последней выброшенной пометки: если дальше встретится лишняя «}»,
        // всё, что стоит после той пометки, принадлежало ей (так сломан Евр 10:34)
        var lastDrop: Int? = nil
        var i = 0

        // Пометка выброшена. Пробел перед ней лишний, если после неё пробел, знак препинания или конец текста
        func dropped(upTo next: Int) {
            if out.last == " " {
                if next >= chars.count || chars[next].isWhitespace || punctuation.contains(chars[next]) {
                    out.removeLast()
                }
            }
            lastDrop = out.count
        }

        while i < chars.count {
            let ch = chars[i]

            // Подпись под посланием в «…», внутри которой есть «{»
            if ch == "«", let end = chars[i...].firstIndex(of: "»"), chars[i...end].contains("{") {
                i = end + 1
                dropped(upTo: i)
                continue
            }

            if ch == "{" {
                // Одиночная «{» без пары: просто пропускаем её
                guard let end = matchingBrace(chars, from: i) else {
                    i += 1
                    continue
                }
                let inner = String(chars[(i + 1)..<end])
                i = end + 1
                if isAnchor(inner) || isNote(inner) || inner.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    dropped(upTo: i)
                } else {
                    out.append(contentsOf: inner)
                }
                continue
            }

            if ch == "}" {
                if let mark = lastDrop, mark <= out.count {
                    out.removeSubrange(mark...)
                }
                i += 1
                continue
            }

            out.append(ch)
            i += 1
        }

        var text = String(out)
        while text.contains("  ") {
            text = text.replacingOccurrences(of: "  ", with: " ")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Закрывающая скобка, парная открывающей в позиции `start`, с учётом вложенных скобок
    private static func matchingBrace(_ chars: [Character], from start: Int) -> Int? {
        var depth = 0
        var k = start
        while k < chars.count {
            if chars[k] == "{" {
                depth += 1
            } else if chars[k] == "}" {
                depth -= 1
                if depth == 0 { return k }
            }
            k += 1
        }
        return nil
    }

    /// Знак абзаца или якорь сноски: `nl`, `*`, цифры
    private static func isAnchor(_ inner: String) -> Bool {
        inner == "nl" || inner == "*" || (!inner.isEmpty && inner.allSatisfy { $0.isNumber })
    }

    /// Примечание переводчика (а не слова, добавленные в текст): двоеточие, «Heb.», «...», варианты через «or,», ссылки на списки
    private static func isNote(_ inner: String) -> Bool {
        if inner.contains(":") || inner.contains("{") { return true }
        for marker in ["...", "Heb.", "; or,", " or, ", " copies"] where inner.contains(marker) {
            return true
        }
        return false
    }
}
