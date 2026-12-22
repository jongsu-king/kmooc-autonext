#!/bin/bash
# 연결된 안드로이드 기기나 에뮬레이터에서 흉내 서버로 다섯 편 연속 재생을 시험한다. 실제 K-MOOC에는 접속하지 않는다.
#
# 사용: test/run_test.sh <결과를 둘 폴더> [배포용 APK]
#   배포용 APK를 적으면 네트워크를 끈 채 설치해서 열리는지도 본다(에뮬레이터용. 이미 그 앱이 설치돼 있으면 건너뛴다).
#   먼저 gradle assembleDebug 로 빌드해 둔다. 시험용 앱(…kmoocautonext.debug)은 따로 설치되어, 쓰던 앱을 건드리지 않는다.
set -uo pipefail
cd "$(dirname "$0")/.."

OUT="$1"
APK=app/build/outputs/apk/debug/app-debug.apk
PKG=io.github.jongsuking.kmoocautonext.debug
[ -f "$APK" ] || { echo "먼저 gradle assembleDebug 로 빌드하세요."; exit 1; }
mkdir -p "$OUT"

PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')"
python3 -u ../mac-app/test/mock_server.py "$PORT" ../windows-app/test/silent.m4a > "$OUT/server.log" 2>&1 &
SERVER=$!
trap 'kill "$SERVER" 2>/dev/null; adb reverse --remove "tcp:$PORT" >/dev/null 2>&1' EXIT

adb reverse "tcp:$PORT" "tcp:$PORT" || exit 1
adb install -r "$APK" || exit 1
# 새 기기에서 처음 전체 화면을 쓸 때 시스템이 띄우는 안내("Got it")가 뒤로 단추를 가로채지 않게 한다.
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell dumpsys webviewupdate | grep -i "Current WebView" || true
adb shell am start -W -n "$PKG/io.github.jongsuking.kmoocautonext.MainActivity" \
  --es test_host "127.0.0.1:$PORT" \
  --es start_url "'http://127.0.0.1:$PORT/course/view.php?id=1&auto=1'" || exit 1

python3 ../mac-app/test/check_server_log.py "$OUT/server.log" --wait "${WAIT:-120}"
RESULT=$?
sleep 7
check() { if [ "$1" -eq 0 ]; then echo "PASS  $2"; else echo "FAIL  $2"; RESULT=1; fi; }
app_log() { adb exec-out run-as "$PKG" cat files/app.log > "$OUT/app.log"; }
app_log
adb exec-out screencap -p > "$OUT/last.png"
grep -q "다음 영상 없음" "$OUT/app.log"; check $? "마지막 영상에서 멈춤"
grep -q "큰 화면 적용" "$OUT/app.log"; check $? "큰 화면을 이어 감"
grep -q "이어 보기 확인 창: 자동으로 확인" "$OUT/app.log"; check $? "이어 보기 확인 창을 10초 뒤 앱이 확인함"

# 뒤로 단추 한 번: 이어 가던 큰 화면만 꺼진다
adb shell input keyevent KEYCODE_BACK
sleep 2
app_log
grep -q "큰 화면 끔" "$OUT/app.log" && ! grep -q "창 닫힘" "$OUT/app.log"; check $? "뒤로 단추를 누르면 큰 화면부터 꺼짐"
adb exec-out screencap -p > "$OUT/small.png"

# 한 번 더: 영상 창이 사이트의 닫기 버튼을 거쳐 닫히고 강의실이 새로 고쳐진다
BEFORE="$(grep -c 'serve course' "$OUT/server.log")"
adb shell input keyevent KEYCODE_BACK
sleep 5
app_log
grep -q "ev=closebutton id=105" "$OUT/server.log"; check $? "뒤로 단추가 사이트의 닫기 버튼을 거침"
grep -q "창 닫힘" "$OUT/app.log"; check $? "영상 창이 닫힘"
[ "$(grep -c 'serve course' "$OUT/server.log")" -gt "$BEFORE" ]; check $? "강의실 화면이 새로 고쳐짐"
adb exec-out screencap -p > "$OUT/closed.png"

# 배포할 파일 그대로 열어 본다. 시험용 주소를 받지 않는 빌드라, 실제 사이트에 접속하지 않게 네트워크를 끈다.
RELEASE="${2:-}"
RELEASE_PKG=io.github.jongsuking.kmoocautonext
if [ -f "$RELEASE" ] && ! adb shell pm path "$RELEASE_PKG" | grep -q package:; then
  adb shell svc wifi disable; adb shell svc data disable
  sleep 2
  adb install "$RELEASE"; check $? "배포용 APK가 설치됨"
  adb logcat -c
  adb shell am start -W -n "$RELEASE_PKG/$RELEASE_PKG.MainActivity"
  sleep 8
  adb exec-out screencap -p > "$OUT/release.png"
  adb shell pidof "$RELEASE_PKG" > /dev/null && ! adb logcat -d | grep -q "FATAL EXCEPTION"
  check $? "배포용 APK가 열리고 그대로 켜져 있음"
  adb uninstall "$RELEASE_PKG" > /dev/null
  adb shell svc wifi enable; adb shell svc data enable
fi

if [ "$RESULT" -ne 0 ]; then
  echo "----- app.log -----"; cat "$OUT/app.log"
  echo "----- server.log -----"; cat "$OUT/server.log"
  echo "----- logcat -----"; adb logcat -d -t 300 | grep -iE "kmooc|chromium|AndroidRuntime" | tail -n 80
fi
adb shell am force-stop "$PKG"
exit "$RESULT"
