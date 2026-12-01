#!/bin/bash
# K-MOOC 자동재생 앱을 빌드한다. 결과: build/K-MOOC 자동재생.app
# 그냥 실행하면 지금 쓰는 Mac의 종류에 맞춰 만든다.
# ARCHS="arm64 x86_64" ./build.sh 처럼 쓰면 Apple Silicon과 Intel Mac 모두에서 도는 앱을 만든다.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/K-MOOC 자동재생.app"
ARCHS="${ARCHS:-$(uname -m)}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

BINARIES=()
for ARCH in $ARCHS; do
  OUT="build/KMOOCAutoNext-$ARCH"
  swiftc -O -swift-version 5 -target "$ARCH-apple-macos13.3" \
    -o "$OUT" Sources/main.swift \
    -framework Cocoa -framework WebKit
  BINARIES+=("$OUT")
done
if [ "${#BINARIES[@]}" -eq 1 ]; then
  mv "${BINARIES[0]}" "$APP/Contents/MacOS/KMOOCAutoNext"
else
  lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/KMOOCAutoNext"
  rm -f "${BINARIES[@]}"
fi

cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/autonext.js "$APP/Contents/Resources/autonext.js"
if [ -f Resources/AppIcon.icns ]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

codesign --force --sign - "$APP" >/dev/null
echo "빌드 완료: $APP"
