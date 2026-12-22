#!/bin/bash
# 흉내 서버로 다섯 편 연속 재생을 시험한다. 실제 K-MOOC에는 접속하지 않는다.
#
# 사용: test/run_test.sh <결과를 둘 폴더> [시험할 실행 파일]
#   실행 파일을 적지 않으면 소스를 바로 실행한다(npm install 뒤). 화면이 없는 곳에서는 xvfb-run 으로 감싼다.
set -uo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$1"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
if [ -n "${2:-}" ]; then CMD=("$2"); else CMD=("$HERE/node_modules/.bin/electron" "$HERE"); fi
# 시험용 추가 옵션(예: --no-sandbox)
if [ -n "${APP_ARGS:-}" ]; then read -r -a EXTRA <<< "$APP_ARGS"; CMD+=("${EXTRA[@]}"); fi

rm -f "$OUT/app.log"
PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')"
python3 -u "$HERE/../mac-app/test/mock_server.py" "$PORT" "$HERE/../windows-app/test/silent.m4a" > "$OUT/server.log" 2>&1 &
SERVER=$!
KMOOC_AUTONEXT_TEST_HOST="127.0.0.1:$PORT" KMOOC_AUTONEXT_LOG="$OUT/app.log" \
KMOOC_AUTONEXT_START="http://127.0.0.1:$PORT/course/view.php?id=1&auto=1" \
  "${CMD[@]}" > "$OUT/app.out" 2>&1 &
APP=$!
trap 'kill "$APP" "$SERVER" 2>/dev/null' EXIT

python3 "$HERE/../mac-app/test/check_server_log.py" "$OUT/server.log" --wait "${WAIT:-90}"
RESULT=$?
sleep 4
check() { if [ "$1" -eq 0 ]; then echo "PASS  $2"; else echo "FAIL  $2"; RESULT=1; fi; }
grep -q "다음 영상 없음" "$OUT/app.log"; check $? "마지막 영상에서 멈춤"
grep -q "큰 화면 적용" "$OUT/app.log"; check $? "큰 화면을 이어 감"
grep -q "이어 보기 확인 창: 자동으로 확인" "$OUT/app.log"; check $? "이어 보기 확인 창을 10초 뒤 앱이 확인함"
kill -0 "$APP" 2>/dev/null; check $? "앱이 끝까지 켜져 있음"

# 앱을 끝내면 영상 창이 사이트의 닫기 버튼을 거쳐 닫히는지
kill -TERM "$APP" 2>/dev/null
for _ in 1 2 3 4 5 6 7 8; do kill -0 "$APP" 2>/dev/null || break; sleep 1; done
! kill -0 "$APP" 2>/dev/null; check $? "앱이 스스로 끝남"
grep -q "ev=closebutton id=105" "$OUT/server.log"; check $? "끝낼 때 사이트의 닫기 버튼을 거침"
if [ "$RESULT" -ne 0 ]; then echo "----- app.log -----"; cat "$OUT/app.log"; echo "----- app.out -----"; tail -n 40 "$OUT/app.out"; fi
exit "$RESULT"
