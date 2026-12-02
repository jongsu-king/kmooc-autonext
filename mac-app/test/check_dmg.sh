#!/bin/bash
# 설치용 디스크 이미지(.dmg)를 실제로 열어서 확인한다:
# 안에 앱과 "응용 프로그램" 폴더 바로 가기가 있는지, 앱을 꺼내 복사했을 때(= 설치) 서명이 멀쩡한지.
#
# 사용: test/check_dmg.sh [디스크 이미지]     (기본: build/KMOOC-AutoNext-macOS.dmg)
set -uo pipefail

DMG="${1:-}"
case "$DMG" in
  ""|/*) ;;
  *) DMG="$PWD/$DMG" ;;
esac
cd "$(dirname "$0")/.."
[ -n "$DMG" ] || DMG="$PWD/build/KMOOC-AutoNext-macOS.dmg"

NAME="K-MOOC 자동재생"
FAILED=0
check() {   # check <설명> <명령...>
  local what="$1"
  shift
  if "$@" >/dev/null 2>&1; then echo "PASS  $what"; else echo "FAIL  $what"; FAILED=1; fi
}

if [ ! -f "$DMG" ]; then
  echo "디스크 이미지가 없습니다. 먼저 ./make-dmg.sh 로 만드세요: $DMG" >&2
  exit 1
fi

WORK="$(mktemp -d)"
MOUNT="$WORK/mount"
mkdir "$MOUNT"
cleanup() {
  hdiutil detach "$MOUNT" >/dev/null 2>&1 || hdiutil detach -force "$MOUNT" >/dev/null 2>&1
  rm -rf "$WORK"
}
trap cleanup EXIT

check "디스크 이미지가 손상되지 않았다" hdiutil verify "$DMG"
if ! hdiutil attach "$DMG" -nobrowse -readonly -noautoopen -mountpoint "$MOUNT" >/dev/null 2>"$WORK/attach.err"; then
  cat "$WORK/attach.err" >&2
  echo "FAIL  디스크 이미지를 열지 못했다"
  exit 1
fi
echo "PASS  디스크 이미지가 열린다"

check "앱이 들어 있다" test -d "$MOUNT/$NAME.app"
check "응용 프로그램 폴더 바로 가기가 들어 있다" test "$(readlink "$MOUNT/Applications")" = "/Applications"
check "이미지 안의 앱 서명이 멀쩡하다" codesign --verify --deep --strict "$MOUNT/$NAME.app"

# 설치 = 앱을 응용 프로그램 폴더로 복사. 여기서는 임시 폴더로 복사해 본다.
INSTALLED="$WORK/Applications/$NAME.app"
mkdir -p "$WORK/Applications"
check "앱을 꺼내 복사할 수 있다" ditto "$MOUNT/$NAME.app" "$INSTALLED"
check "복사한 앱의 서명이 멀쩡하다" codesign --verify --deep --strict "$INSTALLED"
check "복사한 앱에 실행 파일이 있다" test -x "$INSTALLED/Contents/MacOS/KMOOCAutoNext"
if [ -d "build/$NAME.app" ]; then
  check "빌드한 앱과 내용이 같다" diff -r "build/$NAME.app" "$INSTALLED"
fi

echo "  버전: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$INSTALLED/Contents/Info.plist" 2>/dev/null)"
echo "  지원하는 Mac: $(lipo -archs "$INSTALLED/Contents/MacOS/KMOOCAutoNext" 2>/dev/null)"
echo "  이미지 크기: $(stat -f %z "$DMG") bytes"

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAILED"
  exit 1
fi
echo "RESULT: ALL PASSED"
