#!/bin/bash
# iOS 시뮬레이터에서 흉내 서버로 다섯 편 연속 재생을 시험한다. 실제 K-MOOC에는 접속하지 않는다.
#
# 사용: test/run_test.sh <결과를 둘 폴더> [시뮬레이터 UDID]
#   UDID를 적지 않으면 켜져 있는 시뮬레이터를 쓴다. 먼저 build.sh sim 으로 빌드해 둔다.
set -uo pipefail
cd "$(dirname "$0")/.."

OUT="$1"
DEVICE="${2:-booted}"
APP="build/dd/Build/Products/Debug-iphonesimulator/KMOOCAutoNext.app"
BUNDLE=io.github.jongsuking.kmoocautonext
[ -d "$APP" ] || { echo "먼저 ./build.sh sim 으로 빌드하세요."; exit 1; }
mkdir -p "$OUT"

PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')"
python3 -u ../mac-app/test/mock_server.py "$PORT" ../windows-app/test/silent.m4a > "$OUT/server.log" 2>&1 &
SERVER=$!
trap 'kill "$SERVER" 2>/dev/null' EXIT

xcrun simctl install "$DEVICE" "$APP" || exit 1
SIMCTL_CHILD_KMOOC_AUTONEXT_TEST_HOST="127.0.0.1:$PORT" \
SIMCTL_CHILD_KMOOC_AUTONEXT_START="http://127.0.0.1:$PORT/course/view.php?id=1&auto=1" \
  xcrun simctl launch --terminate-running-process "$DEVICE" "$BUNDLE" || exit 1

python3 ../mac-app/test/check_server_log.py "$OUT/server.log" --wait "${WAIT:-90}"
RESULT=$?
sleep 7   # 마지막 영상 뒤의 "다음 영상 없음"까지 기록에 남게 한다
xcrun simctl io "$DEVICE" screenshot "$OUT/last.png" >/dev/null 2>&1
DATA="$(xcrun simctl get_app_container "$DEVICE" "$BUNDLE" data)"
cp "$DATA/Library/Caches/KMOOCAutoNext.log" "$OUT/app.log" 2>/dev/null
xcrun simctl terminate "$DEVICE" "$BUNDLE" >/dev/null 2>&1
check() { if [ "$1" -eq 0 ]; then echo "PASS  $2"; else echo "FAIL  $2"; RESULT=1; fi; }
SINCE="$(grep -n '앱 시작' "$OUT/app.log" | tail -n 1 | cut -d: -f1)"   # 이번 실행의 기록만 본다
tail -n "+${SINCE:-1}" "$OUT/app.log" > "$OUT/app.log.now" && mv "$OUT/app.log.now" "$OUT/app.log"
grep -q "다음 영상 없음" "$OUT/app.log"; check $? "마지막 영상에서 멈춤"
grep -q "큰 화면 적용" "$OUT/app.log"; check $? "큰 화면을 이어 감"
grep -q "이어 보기 확인 창: 자동으로 확인" "$OUT/app.log"; check $? "이어 보기 확인 창을 10초 뒤 앱이 확인함"
if [ "$RESULT" -ne 0 ]; then echo "----- app.log -----"; cat "$OUT/app.log"; fi
exit "$RESULT"
