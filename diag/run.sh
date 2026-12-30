#!/bin/bash
# Сборка и один прогон долгой прокрутки: bash diag/run.sh <метка> <YES|NO — новогоднее оформление>
# Ждёт в окружении UDID, BUNDLE и OUT. Для метки before провал теста ожидаем и прогон не роняет
set -uo pipefail
LABEL="$1"
WINTER="$2"
DIR="$OUT/$LABEL"
mkdir -p "$DIR"

echo "== $LABEL: сборка"
if ! xcodebuild build-for-testing \
    -project ArmenianBible.xcodeproj -scheme LuysHangUITests \
    -destination "platform=iOS Simulator,id=$UDID" -configuration Debug \
    -derivedDataPath DerivedData \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
    > "$DIR/build.log" 2>&1; then
  grep -E "error:" "$DIR/build.log" | head -40
  tail -60 "$DIR/build.log"
  exit 1
fi
APP=$(find DerivedData -type d -name "ArmenianBible.app" -path "*Debug-iphonesimulator*" | head -n 1)
[ -n "$APP" ] || { echo "ArmenianBible.app не найден"; exit 1; }
# Без CFBundleVersion расширения симулятор не ставит («Invalid placeholder attributes»)
rm -rf "$APP/PlugIns" "$APP/Watch"

# Чистая установка (бесплатные вопросы ИИ считаются заново) и прогрев первого запуска
xcrun simctl uninstall "$UDID" "$BUNDLE" 2>/dev/null
xcrun simctl install "$UDID" "$APP"
xcrun simctl launch "$UDID" "$BUNDLE" > /dev/null
sleep 8
xcrun simctl terminate "$UDID" "$BUNDLE" 2>/dev/null

# Сторож: если первая прокрутка не вернулась за 12 с, приложение занято, и его стек снимается
(
  for _ in $(seq 1 900); do grep -q '"drag1"' "$DIR/marks.json" 2>/dev/null && break; sleep 1; done
  sleep 12
  PID=$(pgrep -f 'ArmenianBible\.app/ArmenianBible' | head -n 1)
  [ -n "$PID" ] || exit 0
  ps -o pid,%cpu,rss,state -p "$PID" > "$DIR/ps.txt"
  if ! grep -q '"drag1_after"' "$DIR/marks.json" 2>/dev/null; then
    for n in 1 2; do
      sudo lldb --batch -p "$PID" -o "thread backtrace all" -o "detach" > "$DIR/lldb$n.txt" 2>&1
      sleep 2
    done
    sudo spindump "$PID" 3 10 -file "$DIR/spindump.txt" > /dev/null 2>&1
  fi
) &
WATCHER=$!

echo "== $LABEL: тест"
TEST_RUNNER_HANG_MARKS="$DIR/marks.json" TEST_RUNNER_HANG_SHOTS="$DIR" TEST_RUNNER_HANG_WINTER="$WINTER" \
xcodebuild test-without-building \
  -project ArmenianBible.xcodeproj -scheme LuysHangUITests \
  -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath DerivedData \
  -resultBundlePath "$DIR/result.xcresult" \
  -parallel-testing-enabled NO \
  -test-timeouts-enabled YES \
  -default-test-execution-time-allowance 420 \
  -maximum-test-execution-time-allowance 480 \
  > "$DIR/test.log" 2>&1
STATUS=$?
grep -E "HANG_(DRAG|OK|ALERT)|Test Case|error:|TEST .*(SUCCEEDED|FAILED)|idle notification" "$DIR/test.log" | head -40

# Даём сторожу дописать стек, если он его снимает
for _ in $(seq 1 180); do
  kill -0 "$WATCHER" 2>/dev/null || break
  grep -q '"drag1"' "$DIR/marks.json" 2>/dev/null || break
  sleep 0.5
done
kill "$WATCHER" 2>/dev/null
pkill -9 -f 'ArmenianBible\.app/ArmenianBible' 2>/dev/null

{
  echo "### $LABEL (новогоднее оформление: $WINTER)"
  echo '```'
  grep -oE "(HANG_DRAG .*|HANG_OK.*)" "$DIR/test.log" | head -8
  grep -c "App event loop idle notification not received" "$DIR/test.log" | sed 's/^/«приложение не простаивает»: /'
  cat "$DIR/ps.txt" 2>/dev/null
  if [ -s "$DIR/lldb1.txt" ]; then echo "стек снят: $(grep -c 'frame #' "$DIR/lldb1.txt") кадров"; fi
  if [ "$STATUS" -eq 0 ]; then echo "тест прошёл"; else echo "тест не прошёл"; fi
  echo '```'
} >> "$GITHUB_STEP_SUMMARY"

[ "$LABEL" = "before" ] && exit 0
exit "$STATUS"
