#!/bin/bash
# iPhone/iPad 앱을 빌드한다.
#   ./build.sh       → build/KMOOC-AutoNext-iOS-unsigned.ipa (서명 없음. AltStore, Sideloadly 등이 설치할 때 서명한다)
#   ./build.sh sim   → 시뮬레이터용 디버그 앱(시험용)
set -euo pipefail
cd "$(dirname "$0")"

COMMON=(-project KMOOCAutoNext.xcodeproj -scheme KMOOCAutoNext -derivedDataPath build/dd
        CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= -quiet)

if [ "${1:-}" = "sim" ]; then
  xcodebuild "${COMMON[@]}" -configuration Debug -sdk iphonesimulator \
    -destination 'generic/platform=iOS Simulator' ARCHS="$(uname -m)" build
  echo "빌드 완료: build/dd/Build/Products/Debug-iphonesimulator/KMOOCAutoNext.app"
  exit 0
fi

xcodebuild "${COMMON[@]}" -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' build
rm -rf build/ipa
mkdir -p build/ipa/Payload
cp -R build/dd/Build/Products/Release-iphoneos/KMOOCAutoNext.app build/ipa/Payload/
rm -f build/KMOOC-AutoNext-iOS-unsigned.ipa
(cd build/ipa && zip -qry ../KMOOC-AutoNext-iOS-unsigned.ipa Payload)
rm -rf build/ipa
echo "빌드 완료: build/KMOOC-AutoNext-iOS-unsigned.ipa"
