#!/bin/bash
# K-MOOC 자동재생 앱을 빌드한다. 결과: build/K-MOOC 자동재생.app
set -euo pipefail
cd "$(dirname "$0")"

APP="build/K-MOOC 자동재생.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos13.3" \
  -o "$APP/Contents/MacOS/KMOOCAutoNext" Sources/main.swift \
  -framework Cocoa -framework WebKit

cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/autonext.js "$APP/Contents/Resources/autonext.js"
if [ -f Resources/AppIcon.icns ]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi

codesign --force --sign - "$APP" >/dev/null
echo "빌드 완료: $APP"
