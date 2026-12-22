#!/bin/sh
# 사용자 스크립트(kmooc-autonext.user.js)를 확장 프로그램의 content.js와 같게 맞춘다.
#   sh userscript/sync.sh           복사한다
#   sh userscript/sync.sh --check   같은지만 확인한다(다르면 1로 끝난다)
cd "$(dirname "$0")" || exit 1
if [ "$1" = "--check" ]; then
  cmp ../chrome-extension/content.js kmooc-autonext.user.js && echo "같음"
else
  cp ../chrome-extension/content.js kmooc-autonext.user.js && echo "맞춤: userscript/kmooc-autonext.user.js"
fi
