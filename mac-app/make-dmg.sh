#!/bin/bash
# K-MOOC 자동재생 앱을 설치용 디스크 이미지(.dmg)로 묶는다.
# 디스크 이미지를 열면 앱과 "응용 프로그램" 폴더 바로 가기가 보이고, 앱을 그 폴더로 끌어다 놓으면 설치된다.
#
# 사용: ./make-dmg.sh [만들 파일]     (기본: build/KMOOC-AutoNext-macOS.dmg)
# 먼저 ./build.sh 로 앱을 빌드해 둔다.
set -euo pipefail

OUT="${1:-}"
case "$OUT" in
  ""|/*) ;;
  *) OUT="$PWD/$OUT" ;;
esac
cd "$(dirname "$0")"
[ -n "$OUT" ] || OUT="$PWD/build/KMOOC-AutoNext-macOS.dmg"

NAME="K-MOOC 자동재생"
APP="build/$NAME.app"
if [ ! -d "$APP" ]; then
  echo "앱이 없습니다. 먼저 ./build.sh 로 빌드하세요: $APP" >&2
  exit 1
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/$NAME.app"
ln -s /Applications "$STAGE/Applications"

mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
# hdiutil create는 최신 macOS에서 "곧 없어진다"는 경고를 내지만, 예전 macOS에서도 도는 방법이라 이것을 쓴다.
# GitHub의 macOS 기계에서는 가끔 "Resource busy"로 실패해서 몇 번 다시 해 본다.
for TRY in 1 2 3; do
  if hdiutil create -volname "$NAME" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$OUT" >/dev/null 2>"$STAGE.err"; then
    break
  fi
  if [ "$TRY" -eq 3 ]; then
    cat "$STAGE.err" >&2
    rm -f "$STAGE.err"
    echo "디스크 이미지를 만들지 못했습니다." >&2
    exit 1
  fi
  sleep 3
done
rm -f "$STAGE.err"

echo "만들었습니다: $OUT"
