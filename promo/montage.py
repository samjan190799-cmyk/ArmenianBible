#!/usr/bin/env python3
"""Монтаж рекламного ролика Luys: 15 с, 1080×1920, 30 кадров в секунду, без звука.

Берёт запись экрана симулятора (xcrun simctl io recordVideo), метки времени UI-теста
(promo/PromoUITests/PromoVideoUITests.swift), снимок экрана блокировки с виджетом
и картинки из promo/captions.swift.
Миг нажатия и начало прокрутки ищутся по самой записи: метка теста говорит только,
когда XCUITest начал действие, а само касание бывает позже.
Нужны только стандартная библиотека Python и ffmpeg/ffprobe.

Сцены (переходы 1/3 с с центром на 3, 7 и 12 с):
  0–3 с   Главная со стихом дня                 подпись c1
  3–7 с   экран блокировки с виджетом, приближение  подпись c2
  7–12 с  карточка стиха в Проводнике, нажатие, ответ, медленная прокрутка
          (ожидание ответа вырезано)            подписи c3a, затем c3b
  12–15 с значок на тёмном фоне                 подпись c4
"""
import argparse
import json
import os
import subprocess
import sys

FPS = 30
OUT_W, OUT_H = 1080, 1920
TOTAL = 15 * FPS                       # 450 кадров
XF = 10                                # кадров на переход между сценами
LEN_A, LEN_B, LEN_C, LEN_D = 95, 130, 160, 95   # 95+130+160+95−3·10 = 450
C_XF = 8                               # склейка «нажатие → готовый ответ» внутри третьей сцены
LEN_C1 = 63                            # карточка до нажатия и само нажатие (2,1 с)
LEN_C2 = LEN_C + C_XF - LEN_C1         # ответ и прокрутка (3,5 с)

TOUCH_LEAD = 1.70                      # сколько карточки видно до касания
RING_LEAD = 0.70                       # кружок появляется за столько до касания
ANSWER_LEAD = 0.60                     # сколько готового ответа видно до начала прокрутки
HOME_SKIP = 0.30                       # Главная: от метки «home» (тест ставит её после смены надписи в шапке)

# Верх плашки подписи, пиксели кадра 1080×1920
CAPTION_TOP = {"c1": 400, "c2": 950, "c3a": 270, "c3b": 270, "c4": 990}

# Разница соседних кадров (0..255 на уменьшенной серой копии), выше которой экран «двинулся»
MOTION_THRESHOLD = 1.0
# Насколько раньше метки теста искать движение: запас на неточное начало записи (до экрана перед этим
# шагом экран уже секунды стоит)
SYNC_SLACK = 1.0

FFMPEG = os.environ.get("FFMPEG", "ffmpeg")
FFPROBE = os.environ.get("FFPROBE", "ffprobe")


def log(*parts):
    print(*parts, flush=True)


def run(cmd):
    log("+ " + " ".join(cmd if len(" ".join(cmd)) < 600 else cmd[:12] + ["…"]))
    subprocess.run(cmd, check=True)


def probe(path):
    out = subprocess.run(
        [FFPROBE, "-v", "error", "-select_streams", "v:0", "-show_entries",
         "stream=width,height,pix_fmt,r_frame_rate,avg_frame_rate,color_space,color_range,color_transfer,color_primaries,start_time,nb_frames"
         ":format=duration",
         "-of", "json", path],
        check=True, stdout=subprocess.PIPE).stdout
    data = json.loads(out)
    info = dict(data["streams"][0])
    info["duration"] = float(data.get("format", {}).get("duration") or 0)
    return info


def frame_count(path):
    out = subprocess.run(
        [FFPROBE, "-v", "error", "-count_frames", "-select_streams", "v:0",
         "-show_entries", "stream=nb_read_frames", "-of", "csv=p=0", path],
        check=True, stdout=subprocess.PIPE).stdout.decode().strip()
    return int(out.split(",")[0])


# MARK: - Метки теста и начало записи

def load_marks(marks_path, log_path):
    marks = []
    if marks_path and os.path.exists(marks_path):
        try:
            with open(marks_path, encoding="utf-8") as f:
                marks = json.load(f)
            log(f"Метки из {marks_path}: {len(marks)}")
        except (OSError, ValueError) as error:
            log(f"⚠️ {marks_path} не читается: {error}")
    if not marks and log_path and os.path.exists(log_path):
        with open(log_path, encoding="utf-8", errors="replace") as f:
            for line in f:
                at = line.find("PROMO_MARK {")
                if at < 0:
                    continue
                try:
                    marks.append(json.loads(line[at + len("PROMO_MARK "):].strip()))
                except ValueError:
                    pass
        log(f"Метки из журнала xcodebuild: {len(marks)}")
    result = {}
    for item in marks:
        result.setdefault(item["name"], item)
    return result


def recording_start(record_log):
    """Время (часы Mac), когда simctl начал запись: строка «Recording started» с отметкой времени."""
    launch = None
    with open(record_log, encoding="utf-8", errors="replace") as f:
        for line in f:
            stamp, _, text = line.strip().partition(" ")
            try:
                value = float(stamp)
            except ValueError:
                continue
            if "Recording started" in text:
                log(f"Запись началась: {value:.3f}")
                return value
            if text == "LAUNCH" and launch is None:
                launch = value
    if launch is None:
        sys.exit("❌ В журнале записи нет ни «Recording started», ни отметки запуска")
    log("⚠️ «Recording started» не найдено: считаю от запуска записи +0,8 с")
    return launch + 0.8


# MARK: - Движение на записи

def motion(video, start, duration, w=54, h=96):
    """Список (время, средняя разница с прошлым кадром) на уменьшенной серой копии."""
    start = max(0.0, start)
    data = subprocess.run(
        [FFMPEG, "-v", "error", "-ss", f"{start:.3f}", "-t", f"{duration:.3f}", "-i", video,
         "-vf", f"scale={w}:{h}:flags=area,format=gray", "-f", "rawvideo", "-"],
        check=True, stdout=subprocess.PIPE).stdout
    size = w * h
    result = []
    previous = None
    for index in range(len(data) // size):
        frame = data[index * size:(index + 1) * size]
        diff = 0.0 if previous is None else sum(abs(a - b) for a, b in zip(frame, previous)) / size
        result.append((start + index / FPS, diff))
        previous = frame
    return result


def first_motion(video, start, end, what):
    profile = motion(video, start, max(0.5, end - start))
    for t, diff in profile[1:]:
        if diff > MOTION_THRESHOLD:
            log(f"{what}: экран двинулся в {t:.3f} с (разница {diff:.2f})")
            return t - 1 / FPS, profile
    peak = max((d for _, d in profile), default=0)
    log(f"⚠️ {what}: движения в {start:.2f}–{end:.2f} с не нашлось (наибольшая разница {peak:.2f})")
    return None, profile


def stillness(video, start, end):
    profile = motion(video, start, max(0.2, end - start))
    return max((d for _, d in profile[1:]), default=0.0)


# MARK: - Монтаж

def even(value):
    value = int(round(value))
    return value - value % 2


def num(value):
    return f"{value:.6f}"


def build(args):
    work = args.work
    frames_dir = os.path.join(work, "frames")
    os.makedirs(frames_dir, exist_ok=True)
    caps = args.captions

    raw = probe(args.raw)
    log("Запись:", json.dumps(raw, ensure_ascii=False))
    matrix = {"bt709": "bt709", "smpte170m": "smpte170m", "bt470bg": "bt470bg", "bt2020nc": "bt2020"}.get(
        raw.get("color_space") or "", "bt709")
    rng = "pc" if raw.get("color_range") == "pc" else "tv"
    log(f"Цвет записи: матрица {matrix}, диапазон {rng}")

    # 1. Запись в ровные 30 кадров/с, сразу в кадр 9:16 по всей ширине (статус-бар виден, панель вкладок
    #    уходит вниз за край). Без этого перемотка по записи с переменной частотой теряет неподвижные куски
    cfr = os.path.join(work, "cfr30.mp4")
    run([FFMPEG, "-y", "-v", "error", "-stats", "-i", args.raw,
         "-vf", f"fps={FPS},crop=iw:trunc(iw*16/9/2)*2:0:0,scale={OUT_W}:{OUT_H}:flags=lanczos,setsar=1",
         "-c:v", "libx264", "-preset", "ultrafast", "-qp", "0", "-g", str(FPS), "-pix_fmt", "yuv420p", cfr])
    cfr_info = probe(cfr)
    cfr_duration = cfr_info["duration"]
    log(f"Ровная запись: {cfr_duration:.2f} с")

    marks = load_marks(args.marks, args.xcodebuild_log)
    for name in ("home", "guide", "tap_before", "answer", "scroll_before"):
        if name not in marks:
            sys.exit(f"❌ Нет метки «{name}» (есть: {', '.join(marks) or 'ничего'})")
    start = recording_start(args.record_log)

    def at(name):
        return marks[name]["t"] - start

    for name, item in marks.items():
        log(f"  метка {name:14s} {item['t'] - start:8.3f} с записи")

    # 2. Миг касания карточки и начало прокрутки ответа — по самой записи
    tap_before = at("tap_before")
    tap_after = at("tap_after") if "tap_after" in marks else tap_before + 1.0
    touch, _ = first_motion(cfr, tap_before - SYNC_SLACK, min(tap_after + 0.6, tap_before + 40), "Нажатие")
    if touch is None:
        touch = tap_before + 0.25
    scroll_before = at("scroll_before")
    scroll_after = at("scroll_after") if "scroll_after" in marks else scroll_before + 6
    scroll, _ = first_motion(cfr, scroll_before - SYNC_SLACK, min(scroll_after + 0.6, scroll_before + 40), "Прокрутка")
    if scroll is None:
        scroll = scroll_before + 0.2

    windows = {
        "A": (at("home") + HOME_SKIP, LEN_A),
        "C1": (touch - TOUCH_LEAD, LEN_C1),
        "C2": (scroll - ANSWER_LEAD, LEN_C2),
    }
    for name, (begin, length) in windows.items():
        end = begin + length / FPS
        if begin < 0 or end > cfr_duration - 0.05:
            sys.exit(f"❌ Кусок {name} {begin:.2f}–{end:.2f} с вне записи (0–{cfr_duration:.2f} с)")
        log(f"Кусок {name}: {begin:.3f}–{end:.3f} с записи")
    still_home = stillness(cfr, windows["A"][0], windows["A"][0] + LEN_A / FPS)
    still_card = stillness(cfr, touch - TOUCH_LEAD, touch - 0.05)
    still_answer = stillness(cfr, scroll - ANSWER_LEAD, scroll - 0.05)
    log(f"Неподвижность (наибольшая разница кадров): Главная {still_home:.2f}, карточка {still_card:.2f}, "
        f"ответ до прокрутки {still_answer:.2f}")

    # 3. Где кружок нажатия: точка теста в точках экрана → пиксели кадра (ширина экрана = 1080)
    tap = marks["tap_before"]
    scale = OUT_W / float(tap.get("w") or 440)
    tap_x, tap_y = tap["x"] * scale, tap["y"] * scale
    log(f"Кружок нажатия: {tap_x:.0f}, {tap_y:.0f}")

    # 4. Экран блокировки: кадр 9:16, приближение к виджету
    widget = probe(args.widget)
    iw, ih = int(widget["width"]), int(widget["height"])
    if ih * 9 > iw * 16:
        cw, ch = iw, even(iw * 16 / 9)
        cx0, cy0 = 0, min(max(0, even(args.widget_top * ih)), ih - ch)
    else:
        cw, ch = even(ih * 9 / 16), ih
        cx0, cy0 = (iw - cw) // 2, 0
    fx, fy = (float(v) for v in args.widget_focus.split(","))
    big_w, big_h = OUT_W * 2, OUT_H * 2
    cx, cy = fx * big_w, fy * big_h
    zoom = f"(1+{args.widget_zoom - 1:.4f}*(1-cos(PI*min(in/{LEN_B - 1},1)))/2)"
    left = f"{cx:.2f}*(1-1/{zoom})"
    top = f"{cy:.2f}*(1-1/{zoom})"
    right = f"{cx:.2f}+({big_w}-{cx:.2f})/{zoom}"
    bottom = f"{cy:.2f}+({big_h}-{cy:.2f})/{zoom}"
    perspective = (f"perspective=x0='{left}':y0='{top}':x1='{right}':y1='{top}':"
                   f"x2='{left}':y2='{bottom}':x3='{right}':y3='{bottom}':"
                   "interpolation=cubic:sense=source:eval=frame")
    log(f"Виджет: {iw}×{ih}, кадр {cw}×{ch} от {cx0},{cy0}, приближение ×{args.widget_zoom} к {fx},{fy}")

    # 5. Время подписей на общей шкале ролика
    c_start = (LEN_A + LEN_B - 2 * XF) / FPS              # третья сцена начинается (6,83 с)
    touch_out = c_start + TOUCH_LEAD                      # касание на шкале ролика
    answer_in = c_start + (LEN_C1 - C_XF) / FPS           # склейка к ответу
    c3b_in = answer_in + C_XF / FPS + 0.05
    end_in = (LEN_A + LEN_B + LEN_C - 3 * XF) / FPS       # концовка начинается (11,83 с)
    ring_in = TOUCH_LEAD - RING_LEAD                      # в кадрах куска C1
    press_in = TOUCH_LEAD - 0.04
    ring_out = TOUCH_LEAD + 0.10                          # кружок гаснет, пока экран сменяется
    timeline = {
        "c1": (None, 2.70),
        "c2": (3.20, 6.65),
        "c3a": (7.25, c3b_in + 0.30),
        "c3b": (c3b_in, end_in - 0.25),
        "c4": (end_in + 0.42, None),
    }

    to_rgb = f"scale=in_color_matrix={matrix}:in_range={rng},format=gbrp,setsar=1"
    cfr_tail = f"settb=1/{FPS},setpts=N,fps={FPS}"
    graph = [
        f"[0:v]{to_rgb},trim=end_frame={LEN_A},{cfr_tail}[A]",
        f"[3:v]crop={cw}:{ch}:{cx0}:{cy0},scale={big_w}:{big_h}:flags=lanczos,format=gbrp,setsar=1,{perspective},"
        f"scale={OUT_W}:{OUT_H}:flags=lanczos,setsar=1,trim=end_frame={LEN_B},{cfr_tail}[B]",
        f"[1:v]{to_rgb},trim=end_frame={LEN_C1},{cfr_tail}[c1v]",
        f"[10:v]format=rgba,fade=t=in:st={num(ring_in)}:d=0.15:alpha=1,fade=t=out:st={num(ring_out)}:d=0.20:alpha=1,"
        f"trim=end_frame={LEN_C1},{cfr_tail}[ring]",
        f"[11:v]format=rgba,fade=t=in:st={num(press_in)}:d=0.034:alpha=1,fade=t=out:st={num(ring_out)}:d=0.20:alpha=1,"
        f"trim=end_frame={LEN_C1},{cfr_tail}[press]",
        f"[c1v][ring]overlay=x={tap_x:.1f}-w/2:y={tap_y:.1f}-h/2:format=gbrp[c1r]",
        f"[c1r][press]overlay=x={tap_x:.1f}-w/2:y={tap_y:.1f}-h/2:format=gbrp[C1]",
        f"[2:v]{to_rgb},trim=end_frame={LEN_C2},{cfr_tail}[C2]",
        f"[C1][C2]xfade=transition=fade:duration={num(C_XF / FPS)}:offset={num((LEN_C1 - C_XF) / FPS)}[C]",
        f"[4:v]scale={OUT_W}:{OUT_H}:flags=lanczos,format=gbrp,setsar=1,trim=end_frame={LEN_D},{cfr_tail}[D]",
        f"[A][B]xfade=transition=fade:duration={num(XF / FPS)}:offset={num((LEN_A - XF) / FPS)}[AB]",
        f"[AB][C]xfade=transition=fade:duration={num(XF / FPS)}:offset={num((LEN_A + LEN_B - 2 * XF) / FPS)}[ABC]",
        f"[ABC][D]xfade=transition=fade:duration={num(XF / FPS)}:offset={num(end_in)}[V0]",
    ]
    last = "V0"
    for index, cid in enumerate(["c1", "c2", "c3a", "c3b", "c4"]):
        fade_in, fade_out = timeline[cid]
        chain = ["format=rgba"]
        if fade_in is not None:
            chain.append(f"fade=t=in:st={num(fade_in)}:d={'0.35' if cid == 'c4' else '0.30'}:alpha=1")
        if fade_out is not None:
            chain.append(f"fade=t=out:st={num(fade_out)}:d={'0.034' if cid == 'c3a' else '0.25'}:alpha=1")
        graph.append(f"[{5 + index}:v]{','.join(chain)},trim=end_frame={TOTAL},{cfr_tail}[k{index}]")
        graph.append(f"[{last}][k{index}]overlay=x=(W-w)/2:y={CAPTION_TOP[cid]}:format=gbrp[V{index + 1}]")
        last = f"V{index + 1}"
    graph.append(f"[{last}]scale=out_color_matrix=bt709:out_range=tv:flags=lanczos+accurate_rnd+full_chroma_int,"
                 "format=yuv420p[out]")

    def window(name):
        begin, length = windows[name]
        return ["-ss", f"{begin:.3f}", "-t", f"{length / FPS + 0.4:.3f}", "-i", cfr]

    def still(path, seconds):
        return ["-loop", "1", "-framerate", str(FPS), "-t", f"{seconds:.3f}", "-i", path]

    inputs = (window("A") + window("C1") + window("C2")
              + still(args.widget, LEN_B / FPS + 0.4)
              + still(os.path.join(caps, "endcard.png"), LEN_D / FPS + 0.4))
    for cid in ["c1", "c2", "c3a", "c3b", "c4"]:
        inputs += still(os.path.join(caps, f"{cid}.png"), TOTAL / FPS + 0.4)
    inputs += still(os.path.join(caps, "tap.png"), LEN_C1 / FPS + 0.4)
    inputs += still(os.path.join(caps, "tap_down.png"), LEN_C1 / FPS + 0.4)

    graph_text = ";\n".join(graph)
    with open(os.path.join(work, "filtergraph.txt"), "w", encoding="utf-8") as f:
        f.write(graph_text + "\n")
    run([FFMPEG, "-y", "-v", "error", "-stats"] + inputs + [
        "-filter_complex", graph_text.replace("\n", ""), "-map", "[out]", "-frames:v", str(TOTAL),
        "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-profile:v", "high", "-pix_fmt", "yuv420p",
        "-r", str(FPS), "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
        "-color_range", "tv", "-movflags", "+faststart", "-an", args.out])

    # 6. Проверка: ровно 15 с, кадры для просмотра и лист миниатюр
    frames = frame_count(args.out)
    info = probe(args.out)
    log(f"Готово: {args.out}, {info['width']}×{info['height']}, {frames} кадров, {info['duration']:.3f} с")
    if frames != TOTAL or (info["width"], info["height"]) != (OUT_W, OUT_H):
        sys.exit(f"❌ Ожидалось {TOTAL} кадров {OUT_W}×{OUT_H}")
    checks = [0.0, 1.5, 3.0, 3.6, 5.0, 6.9, 7.5, round(c_start + ring_in + 0.2, 2), round(touch_out, 2),
              round(answer_in + 0.13, 2), 9.6, 10.8, 11.5, 12.0, 13.0, 14.95]
    for t in checks:
        run([FFMPEG, "-y", "-v", "error", "-ss", f"{t:.3f}", "-i", args.out, "-frames:v", "1",
             os.path.join(frames_dir, f"t{t:05.2f}.png")])
    run([FFMPEG, "-y", "-v", "error", "-i", args.out, "-vf",
         "fps=2,scale=216:384:flags=lanczos,tile=10x3:padding=6:margin=6:color=0x202020",
         "-frames:v", "1", os.path.join(frames_dir, "contact.png")])

    summary = {
        "recording_start": start, "marks": {k: v["t"] - start for k, v in marks.items()},
        "touch": touch, "scroll": scroll, "windows": windows, "tap": [tap_x, tap_y],
        "touch_out": touch_out, "answer_in": answer_in, "captions": timeline, "frames": frames,
        "stillness": {"home": still_home, "card": still_card, "answer": still_answer},
        "widget": {"size": [iw, ih], "crop": [cw, ch, cx0, cy0], "focus": [fx, fy], "zoom": args.widget_zoom},
    }
    with open(os.path.join(work, "montage.json"), "w", encoding="utf-8") as f:
        json.dump(summary, f, ensure_ascii=False, indent=2)
    log(json.dumps(summary, ensure_ascii=False))


def main():
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--raw", required=True, help="запись simctl (mp4)")
    parser.add_argument("--marks", help="метки UI-теста (json)")
    parser.add_argument("--xcodebuild-log", help="журнал xcodebuild: метки PROMO_MARK, если json не записался")
    parser.add_argument("--record-log", required=True, help="журнал записи с отметками времени")
    parser.add_argument("--widget", required=True, help="картинка экрана с виджетом")
    parser.add_argument("--widget-focus", default="0.5,0.422", help="куда приближать: доли кадра 9:16")
    parser.add_argument("--widget-zoom", type=float, default=1.28)
    parser.add_argument("--widget-top", type=float, default=0.0, help="верх кадра 9:16 в высокой картинке, доля")
    parser.add_argument("--captions", required=True, help="папка с картинками promo/captions.swift")
    parser.add_argument("--work", required=True, help="папка для промежуточных файлов и кадров")
    parser.add_argument("--out", required=True, help="готовый mp4")
    build(parser.parse_args())


if __name__ == "__main__":
    main()
