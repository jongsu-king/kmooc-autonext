#!/bin/bash
# 흉내 서버로 연속 재생을 시험한다. 무음 음원을 쓰므로 소리는 나지 않고,
# 앱 창도 앞으로 가져오지 않는다. 실제 K-MOOC 사이트에는 접속하지 않는다.
#
# 사용: test/run_test.sh <결과를 둘 폴더> [포트]
#   WAIT=20 ACTIONS="toggleOff@2,closeViewer@10" test/run_test.sh <폴더>   처럼 쓰면
#   정해진 시각(초)에 끄기·영상 창 닫기·종료(quit)를 대신 해 본다.
set -uo pipefail
cd "$(dirname "$0")/.."

OUT="$1"
PORT="${2:-$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')}"
mkdir -p "$OUT"
rm -f "$OUT"/shot-*.png

python3 - "$OUT/silent.wav" <<'EOF'
import sys, wave
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(44100)
    w.writeframes(b"\x00\x00" * 44100 * 4)   # 4초 무음
EOF
afconvert -f m4af -d aac "$OUT/silent.wav" "$OUT/clip.m4a" || exit 1

python3 test/mock_server.py "$PORT" "$OUT/clip.m4a" > "$OUT/server.log" 2>&1 &
SERVER=$!
sleep 1
if ! kill -0 "$SERVER" 2>/dev/null; then
  echo "흉내 서버가 뜨지 않았습니다. $OUT/server.log 를 보세요."
  exit 1
fi

LOG="$HOME/Library/Logs/KMOOCAutoNext.log"
BEFORE=0
[ -f "$LOG" ] && BEFORE=$(wc -l < "$LOG")

KMOOC_AUTONEXT_TEST_HOST="127.0.0.1:$PORT" KMOOC_AUTONEXT_QUIET=1 KMOOC_AUTONEXT_SHOTS="$OUT" \
KMOOC_AUTONEXT_TEST_ACTIONS="${ACTIONS:-}" \
KMOOC_AUTONEXT_START="http://127.0.0.1:$PORT/course/view.php?id=1&auto=1" \
  "build/K-MOOC 자동재생.app/Contents/MacOS/KMOOCAutoNext" > "$OUT/app.out" 2>&1 &
APP=$!

for _ in $(seq 1 "${WAIT:-150}"); do
  sleep 1
  if [ -f "$LOG" ] && tail -n +"$((BEFORE + 1))" "$LOG" | grep -q "다음 영상 없음"; then break; fi
  kill -0 "$APP" 2>/dev/null || break
done
sleep 2

kill "$APP" 2>/dev/null
kill "$SERVER" 2>/dev/null
[ -f "$LOG" ] && tail -n +"$((BEFORE + 1))" "$LOG" > "$OUT/app.log"
echo "끝. 결과: $OUT"
