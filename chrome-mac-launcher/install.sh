#!/bin/zsh
# macOS용 설치: K-MOOC 전용 크롬 창을 여는 실행 아이콘을 만든다.
#   zsh chrome-mac-launcher/install.sh            → 이 저장소 폴더에 "K-MOOC 강의 열기.app"을 만든다
#   zsh chrome-mac-launcher/install.sh ~/Desktop  → 적어 준 폴더에 만든다
# 확장 프로그램과 실행 스크립트는 ~/Library/Application Support/K-MOOC AutoNext 에 복사한다.
# (문서 폴더처럼 macOS가 접근 허용을 묻는 곳을 크롬이 읽지 않게 하려는 것이다.)
set -e

HERE="${0:A:h}"
ROOT="${HERE:h}"
BASE="$HOME/Library/Application Support/K-MOOC AutoNext"
DEST="${1:-$ROOT}"
APP="$DEST/K-MOOC 강의 열기.app"

if [[ ! -x "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" ]]; then
  print -u2 "Google Chrome이 /Applications 에 없습니다. 먼저 Chrome을 설치해 주세요."
  exit 1
fi

/bin/mkdir -p "$BASE/extension" "$DEST"
/bin/cp "$ROOT/chrome-extension/manifest.json" "$ROOT/chrome-extension/content.js" "$BASE/extension/"
/bin/cp "$HERE/launch.zsh" "$BASE/launch.zsh"
/bin/chmod +x "$BASE/launch.zsh"

/usr/bin/osacompile -o "$APP" \
  -e 'do shell script "\"$HOME/Library/Application Support/K-MOOC AutoNext/launch.zsh\" >/dev/null 2>&1 &"'

print "만들었습니다: $APP"
print "더블클릭하면 K-MOOC 전용 크롬 창이 열립니다. 처음 한 번은 그 창에서 로그인해야 합니다."
