#!/bin/zsh
# K-MOOC 강의 열기
# 전용 크롬 창(따로 둔 프로필)을 띄우고, 그 창에만 "자동 다음 영상" 확장 프로그램을 넣는다.
# 크롬 158은 명령으로 넣은 확장 프로그램을 다시 켤 때 지우므로, 켤 때마다 다시 넣는다.
# 이 스크립트가 크롬과 연결된 통로를 잡고 있고, 크롬을 끄면 같이 끝난다.
# --autoplay-policy: 이 전용 창에서는 다음 영상이 소리와 함께 바로 재생되도록 자동 재생을 허용한다.
# KMOOC_PROFILE / KMOOC_URL / KMOOC_EXTRA_ARGS(줄바꿈으로 구분)는 시험용이다.

CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
BASE="$HOME/Library/Application Support/K-MOOC AutoNext"
EXT="$BASE/extension"
PROFILE="${KMOOC_PROFILE:-$BASE/Chrome}"
URL="${KMOOC_URL:-https://www.kmooc.kr/}"
LOG="$BASE/launcher.log"

if [[ "$1" != "--run" ]]; then
  nohup "$0" --run >/dev/null 2>&1 &
  exit 0
fi

alert() { /usr/bin/osascript -e "display alert \"K-MOOC 강의 열기\" message \"$1\"" >/dev/null 2>&1 }

if [[ ! -x "$CHROME" ]]; then alert "Google Chrome을 찾지 못했습니다. 응용 프로그램 폴더에 Chrome이 있어야 합니다."; exit 1; fi
if [[ ! -f "$EXT/manifest.json" ]]; then alert "확장 프로그램 파일이 없습니다: $EXT"; exit 1; fi

/bin/mkdir -p "$PROFILE"
TMP=$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/kmooc.XXXXXX") || exit 1
/usr/bin/mkfifo "$TMP/in" "$TMP/out" || exit 1

extra=()
[[ -n "$KMOOC_EXTRA_ARGS" ]] && extra=("${(@f)KMOOC_EXTRA_ARGS}")

"$CHROME" --remote-debugging-pipe --enable-unsafe-extension-debugging \
  --user-data-dir="$PROFILE" --no-first-run --no-default-browser-check \
  --autoplay-policy=no-user-gesture-required \
  "${extra[@]}" "$URL" 3<"$TMP/in" 4>"$TMP/out" &
CPID=$!

exec 5>"$TMP/in"
exec 6<"$TMP/out"
printf '{"id":1,"method":"Extensions.loadUnpacked","params":{"path":"%s"}}\0' "$EXT" >&5

RESP=""
IFS= read -r -u 6 -t 30 -d '' RESP
STAMP="$(/bin/date '+%Y-%m-%d %H:%M:%S')"
if [[ -n "$RESP" ]]; then
  print -r -- "$STAMP $RESP" > "$LOG"
else
  # 전용 창이 이미 켜져 있으면 응답이 없다. 먼저 켠 창이 남긴 기록을 지우지 않도록 덧붙인다.
  print -r -- "$STAMP 응답 없음(전용 창이 이미 켜져 있었을 수 있음)" >> "$LOG"
fi
if [[ "$RESP" != *'"result"'* ]]; then
  # 이미 켜져 있는 전용 창으로 넘겨진 경우에는 응답이 없다. 그때는 알리지 않는다.
  if kill -0 $CPID 2>/dev/null; then alert "자동 다음 영상을 크롬에 넣지 못했습니다. 강의는 볼 수 있지만 자동으로 넘어가지 않습니다."; fi
fi
/bin/cat <&6 >/dev/null &

wait $CPID
exec 5>&-
/bin/rm -rf "$TMP"
