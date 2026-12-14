# -*- coding: utf-8 -*-
"""Цитаты экрана блокировки: короткие законченные вдохновляющие стихи из Sources/bible.db.

Тексты не набираются руками. В списке ниже указано только место и какие куски стиха взять:
стих делится по знакам препинания на пронумерованные части, берётся диапазон частей этой же
строки базы. Допустимые правки: отрезать начальные слова (союз «ибо», «но», «а», «For», «Եւ»),
оставить первые слова части, убрать кавычки и скобки, поставить заглавную букву и точку в конце.

Запуск из корня репозитория:
    python Tools/QuoteLibrary/build_lock_quotes.py report   # показать, без записи
    python Tools/QuoteLibrary/build_lock_quotes.py write    # записать Swift-файл и список на проверку
"""
import io
import os
import re
import sqlite3
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DB = os.path.join(ROOT, 'Sources', 'bible.db')
SWIFT = os.path.join(ROOT, 'Sources', 'BibleVerseDatabase+LockQuotes.swift')
REVIEW = os.path.join(ROOT, 'Tools', 'QuoteLibrary', 'LOCK_QUOTES_REVIEW.md')

# Место | темы (f вера и мужество, l любовь и мир, w мудрость; псалмы определяются по книге)
#       | куски: Нор Арарат | эчмиадзинский | русский | английский
# Кусок: «2» или «1-3» (части стиха), «d1» отрезать одно слово в начале, «k5» оставить пять слов
QUOTES = """
Exodus 14:14        | f  | 0       | 0       | 0       | 0
Joshua 1:9          | f  | 1       | 1       | 1       | 1
1 Samuel 16:7       | w  | 5 d1    | 5 d1    | 6 d1    | 6 d1
1 Chronicles 16:11  | f  | 0       | 0       | 0       | 0
Psalms 16:8         | f  | 0       | 0       | 0       | 0
Psalms 18:1         | l  | 0-2     | 0-2     | 0-2     | 0-2
Psalms 23:1         | f  | 0-1     | 0-1     | 0-2     | 0-1
Psalms 23:4         | f  | 1-2     | 1-2     | 1-2     | 2-3
Psalms 27:1         | f  | 0       | 0       | 0-1     | 0
Psalms 28:7         | f  | 0       | 0       | 0-1     | 0
Psalms 29:11        | l  | 1       | 1       | 1       | 1
Psalms 32:7         | f  | 0       | 0       | 0       | 0
Psalms 34:4         | f  | 0-1 k8  | 0-1     | 0-1     | 0-1
Psalms 34:8         | -  | 0-1     | 0-1     | 0-1     | 0
Psalms 34:18        | l  | 0 k5    | 0       | 0 k5    | 0
Psalms 37:4         | -  | 0       | 0       | 0       | 0
Psalms 37:5         | f  | 0       | 0-1     | 0       | 0-1
Psalms 46:1         | f  | 0       | 0       | 0       | 0
Psalms 46:10        | f  | 0-1     | 0-1     | 0-2     | 0-1
Psalms 51:10        | -  | 0-1     | 0-1     | 0-1     | 0-1
Psalms 55:22        | f  | 0       | 0       | 0       | 0
Psalms 56:3         | f  | 0-1     | 0-1     | 0-1     | 0-1
Psalms 62:1         | l  | 1       | 0 d2    | 0       | 0
Psalms 63:3         | l  | 0-1 d1  | 0 d1    | 0-1 d1  | 0 d1
Psalms 91:4         | f  | 1       | 1       | 1 d1    | 1 d1
Psalms 100:5        | l  | 0-1 d1  | 0 d1    | 0-1 d1  | 0-1 d1
Psalms 103:2        | -  | 0-1     | 0-1     | 0-2 k4  | 0-1
Psalms 103:8        | l  | 0       | 0       | 0       | 0
Psalms 118:6        | f  | 0-1     | 0-1     | 0-1     | 0-1
Psalms 118:14       | f  | 0       | 0       | 0-1     | 0
Psalms 118:24       | -  | 0-1     | 0       | 0       | 0
Psalms 119:105      | w  | 0 k7    | 0       | 0-1 k6  | 1
Psalms 119:114      | f  | 0       | 0       | 0       | 0
Psalms 121:2        | f  | 0       | 0       | 0       | 0
Psalms 121:5        | f  | 0       | 0       | 0-1     | 0
Psalms 126:3        | -  | 0       | 0 k6    | 0       | 0
Psalms 136:1        | l  | 0-1     | 0-1     | 0-1     | 0-1
Psalms 145:9        | l  | 0       | 0       | 0       | 0
Psalms 145:18       | -  | 0-1     | 0       | 0       | 0
Psalms 147:3        | l  | 0 k6    | 0 k5    | 0 k4    | 0
Psalms 150:6        | -  | 0       | 0       | 0       | 0
Proverbs 3:5        | wf | 0 k5    | 0       | 0       | 0
Proverbs 3:6        | w  | 0       | 0       | 0       | 0
Proverbs 4:23       | w  | 0       | 0       | 0       | 0
Proverbs 10:12      | wl | 1 d1    | 1 d1    | 1 d1    | 1 d1
Proverbs 15:1       | w  | 0       | 0       | 0       | 0
Proverbs 16:3       | wf | 0       | 0       | 0       | 0
Proverbs 17:17      | wl | 0       | 0       | 0 k5    | 0
Proverbs 17:22      | w  | 0       | 0       | 0-1     | 0
Proverbs 18:10      | wf | 0       | 0       | 0-1     | 0
Proverbs 30:5       | wf | 1       | 1       | 1-2     | 1
Ecclesiastes 3:1    | w  | 0 k4    | 0       | 0       | 0
Song of Solomon 8:7 | wl | 0       | 0       | 0       | 0
Isaiah 12:2         | f  | 0 d1    | 0 d1    | 1-2     | 1
Isaiah 40:8         | f  | 3 d1    | 2 d1    | 2 d1    | 2 d1
Isaiah 40:29        | f  | 0       | 0       | 0       | 0
Isaiah 40:31        | f  | 0 d1    | 0 d1    | 0 d1    | 0 d1
Isaiah 41:10        | f  | 0-1     | 0-1     | 0-1     | 0-1
Isaiah 41:13        | f  | 5-6     | 4-5     | 4-5     | 2-3
Isaiah 43:1         | f  | 5-6     | 5-6     | 5-6     | 4-5
Isaiah 49:16        | l  | 0 d1    | 0 d1    | 0-1 d1  | 1
Isaiah 54:10        | l  | 2       | 2 d1    | 2 d1    | 2 d1
Isaiah 55:6         | -  | 0-1     | 0-1     | 0-1     | 0
Isaiah 60:1         | -  | 0-1     | 0-1     | 0-1     | 0-1
Jeremiah 31:3       | l  | 1       | 1 d1    | 1 k5    | 3
Jeremiah 33:3       | f  | 0-1     | 0       | 0-1     | 0-1
Lamentations 3:23   | f  | 1       | 1       | 1       | 1
Lamentations 3:25   | f  | 0       | 0       | 0       | 0
Nahum 1:7           | f  | 0-1     | 0-1     | 0-1     | 0-1
Habakkuk 3:19       | f  | 0       | 0       | 0-1     | 0
Matthew 5:8         | -  | 0       | 0-1     | 0       | 0
Matthew 5:14        | -  | 0       | 0       | 0-1     | 0
Matthew 7:7         | f  | 0-1     | 0       | 0-1     | 0-1
Matthew 28:20       | f  | 2 d1    | 3 d1    | 3       | 3-4
Mark 5:36           | f  | 2-3     | 2-3     | 3-4     | 2-3
Mark 9:23           | f  | 2       | 3       | 2       | 2
Mark 10:27          | f  | 3       | 3 d1    | 5 d1    | 3 d1
John 1:5            | -  | 0 d1    | 0 d1    | 0 d1    | 0 d1
John 6:35           | -  | 1       | 1       | 1       | 1
John 8:12           | -  | 1       | 1       | 1       | 2
John 10:11          | -  | 0       | 0       | 0       | 0
John 11:25          | f  | 1       | 1       | 1       | 1-2
John 14:1           | l  | 0       | 0       | 0       | 0
John 14:6           | -  | 1-2     | 1       | 1       | 1-3
John 14:18          | l  | 0-1     | 0-1     | 0-1     | 0-1
John 14:27          | l  | 1       | 1       | 1       | 1
John 15:5           | -  | 0-2     | 0-1     | 0-1     | 0-1
John 15:9           | l  | 2       | 2       | 2       | 2
John 16:33          | f  | 3-4 d1  | 3-4 d1  | 3-4 d1  | 3-4 d1
Acts 20:35          | wl | 3-4     | 5       | 5-6     | 4
Romans 8:31         | f  | 1-2     | 1-2     | 1-2     | 1-2
Romans 12:21        | wl | 0-1     | 0-1     | 0-1     | 0-1
1 Corinthians 13:4  | l  | 0-1     | 0-1     | 0-1     | 0-1
1 Corinthians 13:8  | l  | 0       | 0       | 0       | 0
1 Corinthians 13:13 | l  | 1-4     | 0-2 d2  | 0-3 d1  | 0-3 d1
1 Corinthians 16:13 | f  | 0-1     | 0-1     | 0-1     | 0-1
1 Corinthians 16:14 | l  | 0       | 0       | 0       | 0
2 Corinthians 5:7   | f  | 0 d1    | 0-1 d1  | 0-1 d1  | 0-1 d1
2 Corinthians 9:7   | l  | 1 d1    | 2 d1    | 2 d1    | 4 d1
2 Corinthians 12:9  | f  | 1       | 1       | 1       | 1
Galatians 6:2       | l  | 0 k3    | 0       | 0       | 0
Galatians 6:9       | -  | 0       | 0 d1    | 0-1     | 0 d1
Ephesians 4:32      | l  | 0       | 0 d1    | 0 d1    | 0 d1
Philippians 4:4     | -  | 0       | 0       | 0       | 0
Philippians 4:13    | f  | 0       | 0       | 0       | 0
Colossians 3:14     | l  | 0 d1    | 0 d1    | 0       | 0 d1
Colossians 3:15     | l  | 0 d1    | 0 d1    | 0 d1    | 0 d1
1 Thessalonians 5:16 | - | 0       | 0       | 0       | 0
1 Thessalonians 5:17 | - | 0       | 0       | 0       | 0
1 Thessalonians 5:18 | - | 0       | 0       | 0       | 0
1 Thessalonians 5:21 | w | 0-1     | 0-1     | 0-1     | 0-1
Hebrews 13:5        | f  | 4       | 3 d1    | 4       | 3-4
Hebrews 13:8        | f  | 0-1     | 0       | 0       | 0-2
James 4:8           | f  | 0-1     | 0-1     | 0-1     | 0-1
1 Peter 5:7         | fl | 1 d1    | 1 d1    | 1 d1    | 1 d1
1 John 4:16         | l  | 2       | 2       | 3       | 1
1 John 4:18         | l  | 0       | 0       | 0       | 0
Revelation 3:20     | -  | 0       | 0       | 0-1     | 0-2
Revelation 21:5     | -  | 1       | 1       | 1-2     | 1-2
"""

THEMES = {'f': 'вера и мужество', 'l': 'любовь и мир', 'w': 'мудрость'}
SEGMENT = re.compile(r'[^.,;:!?։`՝—]+[.,;:!?։`՝—»”"]*\s*')
WRAPPERS = '«»“”"()'
HANGING = ' .,;:`՝—-։'


def clean(text):
    """Пометки переводчиков и заголовки псалмов в базе: см. Tools/QuoteLibrary/README.md"""
    text = re.sub(r'\{[^{}]*:[^{}]*\}', '', text or '')    # примечания KJV
    text = re.sub(r'\{([^{}]*)\}', r'\1', text)            # слова, добавленные переводчиком
    text = re.sub(r'^\s*\[[^\]]*\]\s*', '', text)          # заголовок псалма
    text = re.sub(r',{2,}', ',', text)
    return re.sub(r'\s+', ' ', text).strip()


def segments(text):
    return [s.strip() for s in (SEGMENT.findall(text) or [text]) if s.strip()]


def cut(source, spec, armenian):
    """Кусок стиха по описанию. Слова берутся из строки базы без изменений."""
    tokens = spec.split()
    first, _, last = tokens[0].partition('-')
    parts = segments(source)
    first, last = int(first), int(last or first)
    if last >= len(parts):
        raise ValueError(f'нет части {last}: в стихе их {len(parts)}')
    piece = ' '.join(parts[first:last + 1])
    piece = ''.join(c for c in piece if c not in WRAPPERS)
    words = piece.split()
    for option in tokens[1:]:
        count = int(option[1:])
        words = words[count:] if option[0] == 'd' else words[:count]
    body = ' '.join(words).strip()

    # Проверка: взятое — непрерывный кусок строки базы
    plain = ' '.join(''.join(c for c in source if c not in WRAPPERS).split())
    if body not in plain:
        raise ValueError(f'кусок не совпал с базой: {body}')

    body = body.rstrip(HANGING)
    if not body.endswith(('!', '?')):
        body += '։' if armenian else '.'
    return body[0].upper() + body[1:]


def load():
    db = sqlite3.connect(f'file:{DB}?mode=ro', uri=True)
    query = ('SELECT b.name_hy, b.name_ru, b.name_en, v.chapter, v.verse, v.text_hy, '
             "COALESCE(v.text_hy_ararat, ''), v.text_ru, v.text_en FROM verses v "
             'JOIN books b ON b.id = v.book_id WHERE b.name_en = ? AND v.chapter = ? AND v.verse = ?')
    result, errors, seen = [], [], set()
    for line in QUOTES.strip().splitlines():
        ref, themes, ara, ech, ru, en = [x.strip() for x in line.split('|')]
        book, _, place = ref.rpartition(' ')
        chapter, verse = map(int, place.split(':'))
        row = db.execute(query, (book, chapter, verse)).fetchone()
        if row is None:
            errors.append(f'{ref}: стиха нет в базе')
            continue
        if ref in seen:
            errors.append(f'{ref}: место указано дважды')
        seen.add(ref)
        name_hy, name_ru, name_en, _, _, text_ech, text_ara, text_ru, text_en = row
        try:
            result.append({
                'themes': themes.replace('-', ''),
                'textHy': cut(clean(text_ech), ech, True),
                'textHyArarat': cut(clean(text_ara), ara, True),
                'textRu': cut(clean(text_ru), ru, False),
                'textEn': cut(clean(text_en), en, False),
                'refHy': f'{name_hy} {chapter}:{verse}',
                'refRu': f'{name_ru} {chapter}:{verse}',
                'refEn': f'{name_en} {chapter}:{verse}',
            })
        except ValueError as error:
            errors.append(f'{ref}: {error}')
    if errors:
        sys.exit('Ошибки в списке:\n' + '\n'.join(errors))
    return result


def for_widget(text):
    """То же, что ArmenianText.forWidget: армянский в виджете без знаков над буквами, «։» как точка"""
    if not any(0x0531 <= ord(c) <= 0x058F for c in text):
        return text
    out, pending = [], None
    for i, c in enumerate(text):
        o = ord(c)
        if o == 0x055E:
            pending = '?'
        elif o == 0x055C:
            pending = pending or '!'
        elif o in (0x055B, 0x055F):
            continue
        elif o == 0x055D:
            out.append(',')
        elif o in (0x0589, 0x2E):
            following = text[i + 1] if i + 1 < len(text) else None
            if (o == 0x0589 or following is None or following.isspace()) and pending:
                out.append(pending)
                pending = None
            else:
                out.append(c)
        else:
            if c in '?!':
                pending = None
            out.append(c)
    if pending:
        out.append(pending)
    return ''.join(out).replace('։', '.').replace('`', ',')


def swift_file(quotes):
    def esc(text):
        return text.replace('\\', '\\\\').replace('"', '\\"')

    entries = []
    for q in quotes:
        fields = ',\n'.join(f'            {k}: "{esc(q[k])}"' for k in
                            ('textHy', 'textHyArarat', 'textRu', 'textEn', 'refHy', 'refRu', 'refEn'))
        entries.append(f'        BibleVerse(\n{fields}\n        )')

    def refs(theme):
        names = [f'"{q["refEn"]}"' for q in quotes if theme in q['themes']]
        rows = [', '.join(names[i:i + 4]) for i in range(0, len(names), 4)]
        return ',\n'.join('        ' + row for row in rows)

    return f'''import Foundation

// Сгенерировано Tools/QuoteLibrary/build_lock_quotes.py из Sources/bible.db. Не править вручную: список мест — в скрипте.
extension BibleVerse {{
    /// Цитаты экрана блокировки: короткие законченные стихи, каждый помещается в виджет целиком
    /// (проверяет Tools/LockQuoteFitTest). Это же вся бесплатная подборка «Жемчужины» на экране блокировки.
    static let lockQuotes: [BibleVerse] = [
{(',' + chr(10)).join(entries)}
    ]

    // Темы и категории нужны только виджету. Часы берут одни стихи, без `LockScreenCategory`
#if !os(watchOS)
    private static let lockFaithRefs: Set<String> = [
{refs('f')}
    ]

    private static let lockLoveRefs: Set<String> = [
{refs('l')}
    ]

    private static let lockWisdomRefs: Set<String> = [
{refs('w')}
    ]

    /// Подборка прямоугольного виджета экрана блокировки по категории. Библейские категории берутся из `lockQuotes`,
    /// строки «в духе Нарекаци» — тексты приложения (`shortNarekatsi`).
    static func lockWidgetQuotes(for category: LockScreenCategory) -> [BibleVerse] {{
        switch category {{
        case .pearls: return lockQuotes
        case .psalms: return lockQuotes.filter {{ $0.refEn.hasPrefix("Psalms ") }}
        case .faith: return lockQuotes.filter {{ lockFaithRefs.contains($0.refEn) }}
        case .love: return lockQuotes.filter {{ lockLoveRefs.contains($0.refEn) }}
        case .wisdom: return lockQuotes.filter {{ lockWisdomRefs.contains($0.refEn) }}
        case .narekatsi: return shortNarekatsi
        }}
    }}
#endif
}}
'''


def review_file(quotes):
    out = ['# Цитаты экрана блокировки на проверку',
           '',
           'Собрано `Tools/QuoteLibrary/build_lock_quotes.py` из `Sources/bible.db`. Армянский показан так, как в виджете '
           '(без знаков над буквами, «։» как точка).',
           '',
           f'Всего: {len(quotes)}. Псалмы: {sum(q["refEn"].startswith("Psalms ") for q in quotes)}. '
           + ' '.join(f'{name.capitalize()}: {sum(t in q["themes"] for q in quotes)}.' for t, name in THEMES.items()),
           '']
    for number, q in enumerate(quotes, 1):
        themes = ', '.join(THEMES[t] for t in q['themes'])
        out += [f'**{number}. {q["refRu"]}**' + (f' ({themes})' if themes else ''),
                '',
                f'- Արարատ: {for_widget(q["textHyArarat"])}',
                f'- Էջմիածին: {for_widget(q["textHy"])}',
                f'- рус: {q["textRu"]}',
                f'- eng: {q["textEn"]}',
                '']
    return '\n'.join(out)


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else 'report'
    quotes = load()
    longest = {k: max(len(for_widget(q[k])) for q in quotes) for k in ('textHyArarat', 'textHy', 'textRu', 'textEn')}
    print(f'цитат: {len(quotes)}; самая длинная, знаков: {longest}')
    if mode == 'write':
        io.open(SWIFT, 'w', encoding='utf-8', newline='\n').write(swift_file(quotes))
        io.open(REVIEW, 'w', encoding='utf-8', newline='\n').write(review_file(quotes))
        print('записано:', os.path.relpath(SWIFT, ROOT), os.path.relpath(REVIEW, ROOT))
    else:
        sys.stdout.reconfigure(encoding='utf-8')
        print(review_file(quotes))


if __name__ == '__main__':
    main()
