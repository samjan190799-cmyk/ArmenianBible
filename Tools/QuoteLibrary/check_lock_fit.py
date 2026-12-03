# -*- coding: utf-8 -*-
"""Предварительная проверка на компьютере без Xcode: помещаются ли цитаты экрана блокировки в виджет.

Армянские буквы меряются шрифтом приложения (Noto Serif Armenian). Шрифтов Apple (New York, SF) на Windows нет,
поэтому латиница и кириллица меряются заведомо более широкими шрифтами. Окончательную проверку настоящими шрифтами
делает Tools/LockQuoteFitTest в симуляторе iOS (CI).

Нужен Pillow. Запуск из корня репозитория:
    python Tools/QuoteLibrary/check_lock_fit.py            # новые цитаты, колонка креста с отступом 19 pt
    python Tools/QuoteLibrary/check_lock_fit.py 9.5        # то же с прежней чертой шириной 9,5 pt (для сравнения)
"""
import math
import os
import re
import sys

from PIL import ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_lock_quotes as build  # noqa: E402

FONTS = 'C:/Windows/Fonts/'
ARMENIAN = os.path.join(build.ROOT, 'Sources', 'Fonts', 'NotoSerifArmenian-SemiBold.ttf')
STAND_INS = {'serif': 'georgiab.ttf', 'standard': 'arialbd.ttf', 'rounded': 'arialbd.ttf', 'monospaced': 'consolab.ttf'}
# Прямоугольный виджет экрана блокировки на разных iPhone (таблица Apple HIG)
SIZES = [(153, 68), (157, 72), (160, 72), (170, 76), (172, 76)]
TEXTS = ('textHyArarat', 'textHy', 'textRu', 'textEn')
VERTICAL_PADDING = 2
# Те же ограничения, что в LockQuoteCard: не выше трёх строк мелким шрифтом и запас на расхождение замера с рисунком
MAX_TEXT_HEIGHT = 56
WIDTH_RESERVE = 3

_fonts = {}


def font(path, size):
    key = (path, size)
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(path, size * 100)
    return _fonts[key]


def is_armenian(char):
    return 0x0531 <= ord(char) <= 0x058F


def width(word, size, design):
    total = 0.0
    for run in re.findall('[\u0531-\u058f]+|[^\u0531-\u058f]+', word):
        if is_armenian(run[0]):
            total += font(ARMENIAN, size).getlength(run) / 100
        elif design == 'monospaced':
            total += len(run) * 0.62 * size          # шаг SF Mono
        else:
            total += font(FONTS + STAND_INS[design], size).getlength(run) / 100
    return total


def lines(text, size, design, available):
    """Перенос по словам. Число строк или None, если одно слово шире строки."""
    count, current = 0, None
    for word in text.split():
        w = width(word, size, design)
        if w > available:
            return None
        joined = None if current is None else current + width(' ', size, design) + w
        if joined is not None and joined <= available:
            current = joined
        else:
            current, count = w, count + 1
    return count


def fits(text, size, design, widget, decoration):
    available = widget[0] - decoration - WIDTH_RESERVE
    height = min(widget[1] - 2 * VERTICAL_PADDING, MAX_TEXT_HEIGHT)
    count = lines(text, size, design, available)
    line = 1.36 if any(map(is_armenian, text)) else 1.2
    return count is not None and math.ceil(count * size * line) + 1 <= height


def largest(text, design, widget, decoration):
    for size in (24, 22, 21, 20, 18, 16, 15, 14, 13, 12):
        if fits(text, size, design, widget, decoration):
            return size
    return None


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    decoration = float(sys.argv[1]) if len(sys.argv) > 1 else 19.0
    quotes = build.load()
    required, filtered, histogram = {}, {}, {}
    passing = {(design, widget): 0 for design in STAND_INS for widget in SIZES}
    for q in quotes:
        texts = {key: build.for_widget(q[key]) for key in TEXTS}
        for design in STAND_INS:
            for widget in SIZES:
                bad = [key for key in TEXTS if not fits(texts[key], 12, design, widget, decoration)]
                if not bad:
                    passing[(design, widget)] += 1
                    continue
                # Обязательное: обычные шрифты на телефонах от 160×72. Остальное виджет просто отсеивает
                target = required if design != 'monospaced' and widget[0] >= 160 else filtered
                for key in bad:
                    target.setdefault((q['refEn'], key, texts[key]), []).append(f'{design} {widget[0]}x{widget[1]}')
        size = min((largest(t, 'serif', SIZES[0], decoration) or 0) for t in texts.values())
        histogram[size] = histogram.get(size, 0) + 1
    print(f'цитат {len(quotes)}, текстов {len(quotes) * len(TEXTS)}, оформление {decoration} pt')
    print('кегль самого длинного из четырёх текстов на самом маленьком виджете (serif):',
          ', '.join(f'{k or "не влезло"} pt: {v}' for k, v in sorted(histogram.items())))
    print('цитат, помещающихся на всех четырёх текстах:')
    for design in STAND_INS:
        print(f'  {design:11s}', '  '.join(f'{w}x{h}: {passing[(design, (w, h))]}' for w, h in SIZES))
    print(f'отсеиваются виджетом только на маленьких экранах или с моноширинным шрифтом: {len(filtered)} текстов')
    for (ref, key, text), where in filtered.items():
        print(f'  {ref} {key} [{len(text)}] :: {", ".join(where)}')
    if required:
        print(f'НЕ ПОМЕЩАЮТСЯ там, где обязаны: {len(required)} текстов')
        for (ref, key, text), where in required.items():
            print(f'  {ref} {key} [{len(text)}] {text} :: {", ".join(where)}')
        sys.exit(1)
    print('обязательная проверка пройдена: обычные шрифты, виджеты 160x72 и больше — всё помещается')


if __name__ == '__main__':
    main()
