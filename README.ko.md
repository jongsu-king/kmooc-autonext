# K-MOOC 자동 다음 영상

[English](README.md) · **한국어**

[![라이선스: MIT](https://img.shields.io/github/license/jongsu-king/kmooc-autonext)](LICENSE)
[![최신 릴리스](https://img.shields.io/github/v/release/jongsu-king/kmooc-autonext)](https://github.com/jongsu-king/kmooc-autonext/releases/latest)
[![빌드](https://github.com/jongsu-king/kmooc-autonext/actions/workflows/build.yml/badge.svg)](https://github.com/jongsu-king/kmooc-autonext/actions/workflows/build.yml)

K-MOOC(`lms.kmooc.kr`) 강의 영상이 끝나면 다음 영상으로 자동으로 넘어가 재생해 주는 도구입니다. Windows, macOS, Linux, 안드로이드, iPhone·iPad에서 쓸 수 있습니다. 같은 일을 하는 여러 형태가 들어 있으니 쓰는 기기에 맞는 것 하나를 고르면 됩니다.

- **전용 앱**: K-MOOC만 여는 작은 앱입니다. 브라우저 설정을 건드리지 않습니다. [Windows](#windows-전용-앱), [Mac](#mac-전용-앱), [Linux](#linux-전용-앱), [안드로이드](#안드로이드-앱), [iPhone·iPad](#iphoneipad-앱)용이 있습니다.
- **브라우저 확장 프로그램** (`chrome-extension/`): 크롬, Edge, 네이버 웨일에서 K-MOOC를 볼 때 씁니다. macOS와 Windows에는 더블클릭으로 전용 크롬 창을 여는 실행 스크립트도 들어 있습니다.
- **사용자 스크립트** (`userscript/`): Firefox와 Safari에서 씁니다. Tampermonkey 같은 사용자 스크립트 관리자에 넣습니다.

![영상이 끝난 뒤 "3초 뒤 다음 영상으로 넘어갑니다"라는 알림과 취소 버튼이 뜬 영상 창](docs/mock-countdown.png)

*영상이 끝난 뒤의 카운트다운. 실제 K-MOOC가 아니라 저장소에 든 시험용 흉내 페이지(`mac-app/test/mock_server.py`)에서 찍은 화면입니다.*

K-MOOC와 관련이 없는 비공식 도구입니다.

## 목차

- [내려받기](#내려받기)
- [왜 필요한가](#왜-필요한가)
- [하는 일과 하지 않는 일](#하는-일과-하지-않는-일)
- [어느 것을 쓸까](#어느-것을-쓸까)
- [브라우저 확장 프로그램](#브라우저-확장-프로그램)
- [Mac 전용 앱](#mac-전용-앱)
- [Windows 전용 앱](#windows-전용-앱)
- [Linux 전용 앱](#linux-전용-앱)
- [안드로이드 앱](#안드로이드-앱)
- [iPhone·iPad 앱](#iphoneipad-앱)
- [동작 원리](#동작-원리)
- [개인정보와 보안](#개인정보와-보안)
- [확인한 환경](#확인한-환경)
- [한계](#한계)
- [문제 해결](#문제-해결)
- [문제 알리기](#문제-알리기)
- [폴더 구조](#폴더-구조)
- [변경 내역](#변경-내역)
- [라이선스](#라이선스)

## 내려받기

[릴리스 페이지](https://github.com/jongsu-king/kmooc-autonext/releases/latest)에서 받을 수 있습니다. 아래는 v1.2.0의 파일입니다.

| 기기 | 파일 | 종류 | 크기 |
|---|---|---|---|
| Windows 10, 11 | `KMOOC-AutoNext-Setup.exe` | 설치 프로그램 | 2.3 MiB |
| Windows 10, 11 | `KMOOC-AutoNext-Windows.zip` | 설치하지 않고 쓰는 묶음 | 0.4 MiB |
| macOS 13.3 이상 (Apple Silicon, Intel 겸용) | `KMOOC-AutoNext-macOS.dmg` | 설치용 디스크 이미지 | 0.5 MiB |
| 안드로이드 8.0 이상 | `KMOOC-AutoNext-Android.apk` | 앱 설치 파일 | 0.6 MiB |
| iPhone·iPad (iOS 16 이상) | `KMOOC-AutoNext-iOS-unsigned.ipa` | 서명하지 않은 앱. **그대로는 설치되지 않음** | 0.3 MiB |
| Linux (Ubuntu, Debian 계열) | `KMOOC-AutoNext-Linux-amd64.deb` | 설치 패키지 | 95 MiB |
| Linux (그 밖) | `KMOOC-AutoNext-Linux-x86_64.AppImage` | 설치하지 않고 쓰는 파일 | 118 MiB |
| 크롬, Edge, 웨일 | `KMOOC-AutoNext-Extension.zip` | 확장 프로그램 폴더 | 8 KiB |

ARM 기반 Linux용은 `KMOOC-AutoNext-Linux-arm64.deb`와 `KMOOC-AutoNext-Linux-arm64.AppImage`입니다. `SHA256SUMS.txt`에는 모든 파일의 SHA-256 값이 있습니다.

- **Windows**: `KMOOC-AutoNext-Setup.exe`를 실행하고 안내대로 **다음**을 누르면 설치됩니다. 시작 메뉴와 바탕 화면에 **K-MOOC 자동재생** 아이콘이 생깁니다. 관리자 권한은 묻지 않습니다. 실행할 때 "Windows의 PC 보호" 화면이 뜨면 **추가 정보 → 실행**을 누릅니다. 브라우저가 내려받을 때 "일반적으로 다운로드되지 않는 파일"이라며 한 번 더 물을 수도 있습니다. 설치하고 싶지 않다면 `KMOOC-AutoNext-Windows.zip`의 압축을 풀고 `KMOOC-AutoNext` 폴더 안의 `KMOOCAutoNext.exe`를 실행합니다.
- **macOS**: `KMOOC-AutoNext-macOS.dmg`를 열고, 나타난 창에서 `K-MOOC 자동재생` 앱을 옆의 **Applications**(응용 프로그램) 폴더 바로 가기로 끌어다 놓습니다. 처음 열 때 경고가 뜨면 **시스템 설정 → 개인정보 보호 및 보안**에서 **그래도 열기**를 누릅니다.
- **안드로이드**: 휴대전화의 브라우저로 `KMOOC-AutoNext-Android.apk`를 받아 엽니다. 처음이면 그 브라우저에 "출처를 알 수 없는 앱 설치"를 허용할지 묻습니다. 자세한 순서는 [안드로이드 앱](#안드로이드-앱)에 있습니다.
- **iPhone·iPad**: Apple은 App Store 밖의 앱을 바로 설치하지 못하게 합니다. 자기 Apple 계정으로 서명해서 넣어야 하고, 무료 계정이면 7일마다 다시 서명해야 합니다. 번거로우면 Safari의 [사용자 스크립트](#설치-방법-4-사용자-스크립트-firefox-safari)를 쓰는 길이 있습니다. 자세한 순서는 [iPhone·iPad 앱](#iphoneipad-앱)에 있습니다.
- **Linux**: Ubuntu와 Debian 계열에서는 deb를 씁니다. 자세한 순서는 [Linux 전용 앱](#linux-전용-앱)에 있습니다.
- **브라우저**: [브라우저 확장 프로그램](#브라우저-확장-프로그램)을 보세요.

경고는 모두 Microsoft나 Apple, Google에 등록하지 않은 프로그램이라 뜨는 것입니다. 릴리스의 파일은 이 저장소의 소스를 GitHub Actions에서 그대로 빌드한 것이고, 꺼려지면 아래 설명대로 직접 빌드해서 쓸 수 있습니다.

## 왜 필요한가

K-MOOC 강의는 한 주 분량이 짧은 영상 여러 편으로 나뉘어 있습니다. 영상 하나가 끝나면 플레이어 안에 "다음 영상보기" 버튼이 뜨는데, 강좌 설정에 따라 이 버튼을 사람이 직접 눌러야 다음 영상으로 넘어갑니다. 1~2분짜리 영상이 이어지는 강좌에서는 계속 자리에 붙어서 버튼을 눌러야 합니다.

이 도구는 그 버튼을 대신 눌러 줍니다. 영상이 끝까지 재생되면 5초를 세고, 다음 영상으로 넘어가 재생을 시작합니다.

## 하는 일과 하지 않는 일

하는 일:

- 영상이 **끝까지 재생된 뒤** 5초 카운트다운을 하고 다음 영상으로 넘어갑니다.
- 넘어간 영상의 재생을 시작합니다.
- 카운트다운 중 **취소**를 누르면 넘어가지 않습니다. 영상을 다시 재생해도 취소됩니다.
- 기능을 켜고 끌 수 있고, 그 설정은 다음에도 유지됩니다.

하지 않는 일:

- 영상을 건너뛰지 않습니다. 재생 위치나 배속을 바꾸지 않습니다.
- 진도 기록을 만들거나 고치지 않습니다. 진도는 K-MOOC 플레이어가 평소대로 기록합니다.
- 퀴즈, 과제, 토론 같은 영상이 아닌 학습 활동은 대신 하지 않습니다.
- 어떤 정보도 K-MOOC 밖으로 보내지 않습니다.

## 어느 것을 쓸까

| 쓰는 기기 | 권하는 것 | 다른 방법 |
|---|---|---|
| Windows | [Windows 전용 앱](#windows-전용-앱) | 크롬·Edge·웨일 확장 프로그램, 전용 크롬 창 |
| Mac | [Mac 전용 앱](#mac-전용-앱) | 크롬·Edge·웨일 확장 프로그램, 전용 크롬 창, Safari 사용자 스크립트 |
| Linux | [Linux 전용 앱](#linux-전용-앱) | 크롬·Edge 확장 프로그램, Firefox 사용자 스크립트 |
| 안드로이드 | [안드로이드 앱](#안드로이드-앱) | |
| iPhone·iPad | [iPhone·iPad 앱](#iphoneipad-앱)(서명 필요) | Safari 사용자 스크립트 |

형태마다 다른 점은 다음과 같습니다.

| | 로그인 | "이어 보기" 확인 창 | 전체 화면으로 보던 중 넘어갈 때 | 동작 기록 |
|---|---|---|---|---|
| 브라우저 확장 프로그램, 사용자 스크립트 | 브라우저에 저장된 로그인 그대로 | 건드리지 않음(직접 눌러야 함) | 전체 화면이 풀림 | 없음 |
| Windows 전용 앱 | 앱 안에서 따로 | 10초 뒤 대신 "확인" | 전체 화면이 풀림 | `%LOCALAPPDATA%\KMOOC-AutoNext\app\app.log` |
| Mac 전용 앱 | 앱 안에서 따로 | 10초 뒤 대신 "확인" | 창 전체 화면으로 이어 감 | `~/Library/Logs/KMOOCAutoNext.log` |
| Linux 전용 앱 | 앱 안에서 따로 | 10초 뒤 대신 "확인" | 창 전체 화면으로 이어 감 | `~/.config/kmooc-autonext/app.log` |
| 안드로이드 앱 | 앱 안에서 따로 | 10초 뒤 대신 "확인" | 앱 화면을 꽉 채워 이어 감 | 앱의 **⋮ → 기록 보기** |
| iPhone·iPad 앱 | 앱 안에서 따로 | 10초 뒤 대신 "확인" | 앱 화면을 꽉 채워 이어 감 | 앱의 오른쪽 위 단추 → **기록 보기** |

"확인"을 대신 누르는 것은 자동으로 넘어온 영상에서만입니다.

평소 크롬으로 K-MOOC를 본다면 확장 프로그램이 간단합니다. 자리를 비운 채 여러 편을 이어 보려면 전용 앱이 더 낫습니다. 전용 앱은 "이어 보기" 확인 창에서 멈추지 않고, 자동 재생이 막히는 일도 없습니다.

---

## 브라우저 확장 프로그램

파일은 두 개입니다. `manifest.json`(Manifest V3)과 `content.js`. 권한을 요구하지 않고 `https://lms.kmooc.kr/mod/vod/*`(강의 영상 창)에서만 동작합니다.

| 브라우저 | 방법 |
|---|---|
| 크롬, Edge, 네이버 웨일 (Windows, macOS, Linux) | 방법 1 |
| 평소 쓰는 크롬과 따로 쓰고 싶을 때 (macOS, Windows) | 방법 2, 3 |
| Firefox, Safari (Mac, iPhone, iPad) | 방법 4 |

### 설치 방법 1. 크롬, Edge, 웨일에 직접 설치

1. [내려받기](#내려받기)의 `KMOOC-AutoNext-Extension.zip`을 받아 압축을 풉니다. `KMOOC-AutoNext-Extension` 폴더가 나옵니다. (저장소를 통째로 받았다면 그 안의 `chrome-extension` 폴더를 써도 같습니다.)
2. 주소창에 `chrome://extensions` 를 입력해 확장 프로그램 화면을 엽니다. Edge는 `edge://extensions`, 웨일은 `whale://extensions`입니다.
3. **개발자 모드**를 켭니다. 크롬은 화면 오른쪽 위에 있습니다.
4. **압축해제된 확장 프로그램을 로드합니다**를 누르고(브라우저마다 글자가 조금 다릅니다), 압축을 푼 폴더(`manifest.json`이 들어 있는 폴더)를 고릅니다.
5. 목록에 "K-MOOC 자동 다음 영상"이 생기면 끝입니다.

내려받은 폴더를 지우거나 옮기면 확장 프로그램이 사라집니다. 지우지 않을 곳에 두고 불러오세요. 개발자 모드를 끄면 크롬이 이 확장 프로그램을 꺼 버리므로 켜 둔 채로 씁니다. 새 버전이 나와도 저절로 바뀌지 않습니다. 새 파일을 받아 같은 폴더에 덮어쓴 뒤 확장 프로그램 화면에서 새로 고침 버튼을 누릅니다.

### 설치 방법 2. macOS에서 전용 크롬 창으로 쓰기

평소 쓰는 크롬의 설정을 전혀 건드리지 않는 방법입니다. 터미널에서 저장소 폴더로 가서 실행합니다.

```bash
zsh chrome-mac-launcher/install.sh
```

저장소 폴더에 `K-MOOC 강의 열기.app`이 만들어집니다. 다른 곳에 만들려면 `zsh chrome-mac-launcher/install.sh ~/Desktop`처럼 폴더를 적습니다. 이 앱을 더블클릭하면 자동 넘김이 들어간 K-MOOC 전용 크롬 창이 열립니다. 처음 한 번은 그 창에서 로그인해야 합니다.

설치 스크립트가 하는 일:

1. `chrome-extension/`의 두 파일과 `chrome-mac-launcher/launch.zsh`를 `~/Library/Application Support/K-MOOC AutoNext/`에 복사합니다.
2. `osacompile`로 `launch.zsh`를 실행하는 작은 앱(`K-MOOC 강의 열기.app`)을 만듭니다.

실행 스크립트(`launch.zsh`)가 하는 일:

- 전용 프로필(`~/Library/Application Support/K-MOOC AutoNext/Chrome`)로 크롬을 띄웁니다. 평소 쓰는 크롬과 로그인 정보, 방문 기록, 확장 프로그램이 따로입니다.
- 크롬을 `--remote-debugging-pipe --enable-unsafe-extension-debugging` 옵션으로 띄우고, 그 통로로 "이 폴더의 확장 프로그램을 불러와라"는 명령 하나(`Extensions.loadUnpacked`)를 보냅니다. 이 통로는 실행 스크립트만 쓸 수 있고, 크롬을 끄면 같이 닫힙니다.
- 다음 영상이 소리와 함께 바로 재생되도록 이 창에서만 자동 재생을 허용합니다(`--autoplay-policy=no-user-gesture-required`).
- 확장 프로그램을 넣은 결과를 `~/Library/Application Support/K-MOOC AutoNext/launcher.log`에 한 줄 남깁니다.

왜 이렇게 돌아가는가: 크롬 158에서 확인해 보니 `--load-extension` 실행 옵션은 더 이상 듣지 않고, 명령으로 넣은 확장 프로그램은 크롬을 다시 켤 때 지워집니다. 영구 설치는 설정 화면(방법 1)으로만 됩니다. 그래서 전용 창은 켤 때마다 확장 프로그램을 다시 넣습니다.

지우려면 `K-MOOC 강의 열기.app`과 `~/Library/Application Support/K-MOOC AutoNext` 폴더를 지웁니다.

### 설치 방법 3. Windows에서 전용 크롬 창으로 쓰기

> 이 스크립트는 올릴 때마다 GitHub의 Windows 기계에서 자동으로 시험합니다(설치, 바로 가기, 크롬에 확장 프로그램 넣기, 두 번 실행, 크롬을 끄면 같이 끝나기). 실제 K-MOOC 강의에서는 아직 확인하지 못했습니다.

평소 쓰는 크롬의 설정을 건드리지 않는 방법입니다.

1. 이 저장소를 내려받아 압축을 풉니다.
2. `chrome-windows-launcher` 폴더의 `install.cmd`를 더블클릭합니다. 내려받은 파일이라 Windows가 실행 전에 경고를 띄울 수 있습니다.
3. 바탕 화면에 생긴 **K-MOOC AutoNext** 바로 가기를 더블클릭하면 자동 넘김이 들어간 K-MOOC 전용 크롬 창이 열립니다. 처음 한 번은 그 창에서 로그인해야 합니다.

설치 스크립트(`install.ps1`)가 하는 일:

1. `chrome-extension/`의 두 파일과 `launch.ps1`을 `%LOCALAPPDATA%\KMOOC-AutoNext`에 복사합니다.
2. 바탕 화면에 바로 가기를 만듭니다. 바로 가기는 `powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File launch.ps1`을 실행합니다. `-ExecutionPolicy Bypass`는 그 실행 한 번에만 적용되고 시스템의 스크립트 실행 설정은 바꾸지 않습니다.

실행 스크립트(`launch.ps1`)가 하는 일은 macOS용과 같습니다.

- 전용 프로필(`%LOCALAPPDATA%\KMOOC-AutoNext\Chrome`)로 크롬을 띄웁니다.
- 크롬을 `--remote-debugging-pipe --enable-unsafe-extension-debugging` 옵션으로 띄우고 확장 프로그램을 불러오라는 명령 하나를 보냅니다. Windows에서는 파이프의 핸들 값을 `--remote-debugging-io-pipes` 옵션으로 넘깁니다.
- 이 창에서만 자동 재생을 허용합니다(`--autoplay-policy=no-user-gesture-required`).
- 결과를 `%LOCALAPPDATA%\KMOOC-AutoNext\launcher.log`에 한 줄 남깁니다.
- 숨겨진 PowerShell 창이 크롬이 꺼질 때까지 남아 통로를 잡고 있습니다. Windows에 기본으로 들어 있는 Windows PowerShell 5.1을 쓰고, 따로 설치할 것은 없습니다.

지우려면 바탕 화면의 바로 가기와 `%LOCALAPPDATA%\KMOOC-AutoNext` 폴더를 지웁니다.

### 설치 방법 4. 사용자 스크립트 (Firefox, Safari)

Firefox는 Mozilla가 서명한 확장 프로그램만 계속 설치해 둘 수 있고, 이 확장 프로그램에는 그 서명이 없습니다. Safari는 앱에 든 확장 프로그램만 받습니다. 그래서 두 브라우저에서는 사용자 스크립트 관리자에 스크립트를 넣어 씁니다. 스크립트는 `userscript/kmooc-autonext.user.js`이고 확장 프로그램의 `content.js`와 내용이 같습니다.

**Firefox**

1. Firefox 부가 기능 사이트에서 [Tampermonkey](https://addons.mozilla.org/firefox/addon/tampermonkey/)를 설치합니다.
2. [스크립트 주소](https://raw.githubusercontent.com/jongsu-king/kmooc-autonext/main/userscript/kmooc-autonext.user.js)를 열면 Tampermonkey의 설치 화면이 뜹니다. **설치**를 누릅니다.
3. Firefox는 소리 나는 영상의 자동 재생을 기본으로 막습니다. 강의 영상 창에서 주소창 왼쪽의 아이콘을 눌러 자동 재생을 **오디오와 비디오 허용**으로 바꿉니다. 이 설정이 없으면 넘어간 뒤 영상을 한 번 눌러야 재생될 수 있습니다.

**Safari (Mac, iPhone, iPad)**

1. App Store에서 [Userscripts](https://apps.apple.com/app/userscripts/id1463298887)를 설치하고, Safari 설정의 확장 프로그램에서 켭니다. `lms.kmooc.kr`에서 쓰도록 허용합니다.
2. Safari로 [스크립트 주소](https://raw.githubusercontent.com/jongsu-king/kmooc-autonext/main/userscript/kmooc-autonext.user.js)를 열고 Userscripts 단추를 눌러 스크립트를 설치합니다.
3. Mac에서는 **Safari → 설정 → 웹 사이트 → 자동 재생**에서 `lms.kmooc.kr`을 **모든 미디어 자동 재생**으로 바꿉니다.

스크립트 관리자에 넣는 절차와 실제 사이트에서의 동작은 직접 시험하지 않았습니다. 같은 스크립트를 Firefox에 임시로 넣은 자동 시험만 했습니다([확인한 환경](#확인한-환경)).

Firefox에서 관리자 없이 잠깐 써 보려면 `about:debugging#/runtime/this-firefox`에서 **임시 부가 기능 로드**를 누르고 `chrome-extension/manifest.json`을 고릅니다. Firefox를 끄면 사라집니다.

### 사용법

1. K-MOOC에 로그인하고 강의 영상을 엽니다(영상은 새 창으로 열립니다).
2. 영상 창 위쪽에 **"자동 다음 영상: 켜짐"** 알림이 6초 동안 뜹니다. 이 알림이 보이면 설치가 된 것입니다.
3. 영상이 끝나면 **"5초 뒤 다음 영상으로 넘어갑니다"** 알림이 뜨고, 5초 뒤 다음 영상으로 넘어가 재생됩니다.

![영상 창 위쪽에 "자동 다음 영상: 켜짐" 알림과 끄기, 진단 복사 버튼이 떠 있는 화면](docs/mock-start.png)

*2번의 알림. 흉내 페이지의 첫 번째 영상(101)을 재생하는 중입니다.*

![다음 영상으로 넘어가 재생 중인 영상 창. 제목의 번호가 102로 바뀌었다](docs/mock-next.png)

*3번 다음의 화면. 카운트다운이 끝나고 두 번째 영상(102)으로 넘어가 재생하고 있습니다.*

알림에 있는 버튼:

| 버튼 | 하는 일 |
|---|---|
| **끄기 / 켜기** | 자동 넘김을 끄거나 켭니다. 브라우저에 저장되어 다음에도 유지됩니다. |
| **취소** | 이번 카운트다운만 멈춥니다. |
| **진단 복사** | 문제를 알릴 때 쓰는 페이지 구조 정보를 클립보드에 복사합니다. |

### 설정 바꾸기

기다리는 시간을 바꾸려면 `content.js` 위쪽의 `COUNTDOWN_SEC = 5`를 원하는 초로 고칩니다. 고친 뒤 `chrome://extensions`에서 확장 프로그램의 새로 고침 버튼을 누릅니다(방법 2나 3을 쓰면 설치 스크립트를 다시 실행합니다).

---

## Mac 전용 앱

`K-MOOC 자동재생`은 K-MOOC만 여는 작은 Mac 앱입니다. Swift 파일 하나(`Sources/main.swift`, AppKit + WKWebView)와 강의 영상 창에 넣는 스크립트 하나(`Resources/autonext.js`)로 되어 있습니다.

### 필요한 것

- macOS 13.3 이상
- 직접 빌드할 때만: Xcode Command Line Tools. 없으면 터미널에서 `xcode-select --install`로 설치합니다.

### 설치

**내려받아 설치**: [내려받기](#내려받기)의 `KMOOC-AutoNext-macOS.dmg`를 엽니다. 창에 `K-MOOC 자동재생` 앱과 **Applications**(응용 프로그램) 폴더 바로 가기가 보입니다. 앱을 그 바로 가기로 끌어다 놓으면 설치가 끝납니다. 그 뒤 Finder 옆 막대에서 디스크 이미지를 꺼내고(⏏), 내려받은 dmg 파일은 지워도 됩니다.

**직접 빌드**:

```bash
cd mac-app
```

```bash
./build.sh
```

`mac-app/build/K-MOOC 자동재생.app`이 만들어집니다. 이 앱을 응용 프로그램 폴더로 옮기면 설치가 끝납니다. 빌드는 지금 쓰는 Mac의 종류(Apple Silicon 또는 Intel)에 맞춰지고, `ARCHS="arm64 x86_64" ./build.sh`로 실행하면 두 종류 모두에서 도는 앱이 됩니다. 서명은 임시 서명(ad-hoc)입니다. 직접 빌드한 앱은 인터넷에서 받은 파일이 아니라서 보안 경고 없이 열립니다.

빌드한 앱을 dmg로 묶으려면 `./make-dmg.sh`를 실행합니다. `mac-app/build/KMOOC-AutoNext-macOS.dmg`가 만들어지고, `test/check_dmg.sh`가 그 파일을 열어서 앱과 서명을 확인합니다.

### 사용법

1. 앱을 열면 K-MOOC 강의실(`lms.kmooc.kr`)이 열립니다. 로그인합니다. 로그인은 앱 안에 저장되어 다음에도 유지됩니다.
2. 강좌에 들어가 영상을 엽니다. 영상은 앱의 새 창으로 열립니다.
3. 영상이 끝나면 5초 카운트다운 뒤 다음 영상으로 넘어가 재생됩니다.

다음에 앱을 열면 마지막으로 보던 K-MOOC 페이지에서 시작합니다.

창 위쪽 막대에는 **뒤로**, **앞으로**, **새로 고침**, **강의실 홈** 버튼과 **"영상이 끝나면 자동으로 다음 영상 재생"** 체크 상자가 있습니다. 메뉴와 단축키는 다음과 같습니다.

| 메뉴 | 항목 | 단축키 |
|---|---|---|
| 자동 넘김 | 영상이 끝나면 자동으로 다음 영상 재생(켬/끔) | ⇧⌘N |
| 자동 넘김 | 기록 파일 보기 | |
| 보기 | 새로 고침 | ⌘R |
| 보기 | 뒤로 / 앞으로 | ⌘[ / ⌘] |
| 보기 | 강의실 홈 | ⇧⌘H |
| 보기 | 확대 / 축소 / 실제 크기 | ⌘+ / ⌘- / ⌘0 |
| 보기 | 전체 화면 | ⌃⌘F |

### 확장 프로그램에는 없는 기능

- **"이어 보기" 확인 창 자동 확인**: 자동으로 넘어온 영상이 예전에 보다 만 영상이면 K-MOOC가 "이어서 보시겠습니까?"를 묻습니다. 자리에 없어도 멈추지 않도록 10초 뒤 "확인"을 대신 누릅니다. 직접 연 영상에서는 대신 누르지 않습니다.
- **큰 화면 이어 가기**: 플레이어 전체 화면으로 보던 중 다음 영상으로 넘어가면, 창을 전체 화면으로 바꾸고 플레이어가 창을 꽉 채우게 해서 이어 갑니다. Esc로 끕니다.
- **자동 재생 허용**: 앱 안에서는 누르지 않아도 영상이 재생되도록 설정되어 있어, 넘어간 영상이 브라우저 정책에 막히지 않습니다.
- **창을 가려도 진행**: 창이 다른 창에 가려지면 페이지의 타이머가 늦어질 수 있어서, 앱이 1초마다 진행을 챙깁니다.
- **닫을 때 기록 남기기**: 영상 창을 닫거나 앱을 끝낼 때 K-MOOC의 닫기 버튼을 거칩니다. 일시정지와 "페이지를 떠남" 기록이 Safari에서 닫을 때와 같이 남습니다.
- **내려받기**: 강의 자료를 내려받으면 다운로드 폴더에 저장합니다.

### 기록 파일

앱은 `~/Library/Logs/KMOOCAutoNext.log`에 동작을 한 줄씩 적습니다(열린 페이지, 영상 끝, 버튼 누름, 재생 시작 같은 것). 주소는 경로와 숫자 번호만 남기고, 강의 제목이나 계정 정보는 적지 않습니다. 파일이 1 MB를 넘으면 지우고 새로 씁니다. 자동으로 넘어가지 않을 때 이 파일을 보면 어디서 멈췄는지 알 수 있습니다.

### 지우기

앱을 휴지통에 넣습니다. 로그인 정보와 설정까지 지우려면 다음도 지웁니다.

- `~/Library/WebKit/local.kmooc.autonext`
- `~/Library/Caches/local.kmooc.autonext`
- `~/Library/Preferences/local.kmooc.autonext.plist`
- `~/Library/Logs/KMOOCAutoNext.log`

---

## Windows 전용 앱

`K-MOOC 자동재생`의 Windows판입니다. K-MOOC만 여는 창이고, 화면은 Windows에 들어 있는 WebView2(Edge와 같은 엔진)로 그립니다. C# 파일 하나(`windows-app/Program.cs`, WinForms + WebView2)로 되어 있고, 자동 넘김 스크립트는 크롬 확장 프로그램의 `content.js`를 그대로 넣어 씁니다.

### 필요한 것

- Windows 10 또는 11
- WebView2 런타임. Windows 11과 요즘의 Windows 10에는 들어 있습니다. 없으면 설치 프로그램이 물어본 뒤 Microsoft에서 받아 설치합니다. 설치하지 않고 쓰는 묶음으로 쓸 때는 앱이 알려 주고, Microsoft의 WebView2 내려받기 페이지에서 "Evergreen Bootstrapper"를 받아 설치하면 됩니다.
- .NET Framework 4.8. Windows 10(2019년 5월 업데이트 이후)과 11에 들어 있습니다.

### 설치

**설치 프로그램으로 설치**: [내려받기](#내려받기)의 `KMOOC-AutoNext-Setup.exe`를 실행합니다. 첫 화면에서 **다음**, 이어서 **설치**를 누르면 끝납니다.

![Windows 설치 프로그램의 첫 화면](docs/windows-setup.png)

*설치 프로그램의 첫 화면. Windows에서 자동 시험을 돌리는 중에 찍은 것입니다.*

설치 프로그램이 하는 일은 다음과 같습니다.

- 프로그램 파일을 `%LOCALAPPDATA%\Programs\KMOOC AutoNext`에 넣습니다. 지금 로그인한 사용자에게만 설치하고, 관리자 권한을 쓰지 않습니다.
- 시작 메뉴에 **K-MOOC 자동재생** 아이콘을 만듭니다. 바탕 화면 아이콘은 설치 화면에서 끌 수 있습니다.
- Windows의 **설정 → 앱 → 설치된 앱** 목록에 올립니다. 지울 때 여기서 제거합니다.
- WebView2 런타임이 없으면, 물어본 뒤 Microsoft가 배포하는 설치 파일(Evergreen Bootstrapper)을 받아 설치합니다. 이미 있으면 아무것도 내려받지 않습니다.
- 새 버전의 설치 프로그램을 실행하면 앞 버전 위에 덮어 설치합니다. 로그인 정보와 설정은 그대로 남습니다. 앱이 켜져 있으면 먼저 끄라고 알려 줍니다.

**설치하지 않고 쓰기**: `KMOOC-AutoNext-Windows.zip`을 받아 압축을 풀고 `KMOOCAutoNext.exe`를 실행합니다. 같은 폴더의 다른 파일(`Microsoft.Web.WebView2.*.dll`, `runtimes` 폴더)도 함께 있어야 합니다. 설치 프로그램을 실행할 수 없는 PC에서 씁니다.

**직접 빌드**: [.NET SDK](https://dotnet.microsoft.com/download)를 설치한 뒤 `windows-app\build.cmd`를 실행합니다. `windows-app\build\KMOOCAutoNext.exe`가 만들어집니다. 설치 프로그램까지 만들려면 [Inno Setup 6](https://jrsoftware.org/isdl.php)을 설치하고 다음을 실행합니다. `windows-app\dist\KMOOC-AutoNext-Setup.exe`가 만들어집니다.

```powershell
powershell -ExecutionPolicy Bypass -File windows-app\installer\build.ps1
```

### 사용법

1. 앱을 열면 K-MOOC 강의실(`lms.kmooc.kr`)이 열립니다. 로그인합니다. 로그인은 앱 안에 저장되어 다음에도 유지됩니다.
2. 강좌에 들어가 영상을 엽니다. 영상은 앱의 새 창으로 열립니다.
3. 영상이 끝나면 5초 카운트다운 뒤 다음 영상으로 넘어가 재생됩니다.

다음에 앱을 열면 마지막으로 보던 K-MOOC 페이지에서 시작합니다.

창 위쪽 막대에는 **←**(뒤로), **→**(앞으로), **새로 고침**, **강의실 홈**, **기록 파일** 버튼과 **"영상이 끝나면 자동으로 다음 영상 재생"** 체크 상자가 있습니다. 영상 창 안에는 크롬 확장 프로그램과 같은 알림(끄기 / 켜기, 취소, 진단 복사)이 뜹니다. 체크 상자와 알림의 끄기 / 켜기는 어느 쪽에서 바꿔도 서로 맞춰집니다.

### 확장 프로그램에는 없는 기능

- **"이어 보기" 확인 창 자동 확인**: 자동으로 넘어온 영상이 예전에 보다 만 영상이면 K-MOOC가 "이어서 보시겠습니까?"를 묻습니다. 자리에 없어도 멈추지 않도록 10초 뒤 "확인"을 대신 누릅니다. 직접 연 영상에서는 대신 누르지 않습니다.
- **자동 재생 허용**: 앱 안에서는 누르지 않아도 영상이 재생되도록 설정되어 있습니다.
- **닫을 때 기록 남기기**: 영상 창을 닫거나 앱을 끝낼 때 K-MOOC의 닫기 버튼을 거칩니다.

Mac 전용 앱의 "큰 화면 이어 가기"는 Windows 전용 앱에 없습니다. 전체 화면으로 보던 중 넘어가면 전체 화면이 풀립니다.

### 기록 파일

앱은 `%LOCALAPPDATA%\KMOOC-AutoNext\app\app.log`에 동작을 한 줄씩 적습니다(열린 페이지, 영상 끝, 버튼 누름, 재생 시작 같은 것). 위쪽 막대의 **기록 파일** 버튼으로 엽니다. 주소는 경로와 숫자 번호만 남기고, 강의 제목이나 계정 정보는 적지 않습니다. 파일이 1 MB를 넘으면 지우고 새로 씁니다.

### 지우기

- **설치 프로그램으로 설치했다면**: Windows의 **설정 → 앱 → 설치된 앱**에서 **K-MOOC 자동재생**을 찾아 **제거**를 누릅니다. 제거하면서 "로그인 정보와 설정도 지울까요?"를 묻습니다. **아니요**를 누르면 남겨 두어, 다시 설치했을 때 로그인이 유지됩니다.
- **설치하지 않고 썼다면**: 압축을 푼 폴더를 지웁니다.

로그인 정보와 설정은 `%LOCALAPPDATA%\KMOOC-AutoNext\app` 폴더에 있습니다. 직접 지우려면 이 폴더를 지웁니다.

---

## Linux 전용 앱

`K-MOOC 자동재생`의 Linux판입니다. 화면은 Electron(크롬과 같은 엔진)으로 그리고, 자동 넘김 스크립트는 Mac 전용 앱의 것(`mac-app/Resources/autonext.js`)을 그대로 씁니다.

### 설치

**Ubuntu, Debian, Linux Mint 등**: `KMOOC-AutoNext-Linux-amd64.deb`를 받아 더블클릭하거나, 받은 폴더에서 다음을 실행합니다.

```bash
sudo apt install ./KMOOC-AutoNext-Linux-amd64.deb
```

프로그램 목록에 **K-MOOC 자동재생**이 생깁니다. 터미널에서는 `kmooc-autonext`로 엽니다.

**그 밖의 배포판**: AppImage를 받아 실행 권한을 주고 엽니다.

```bash
chmod +x KMOOC-AutoNext-Linux-x86_64.AppImage && ./KMOOC-AutoNext-Linux-x86_64.AppImage
```

AppImage에는 FUSE 2(`libfuse2`)가 필요합니다. Ubuntu 23.10 이후 버전은 보안 설정 때문에 AppImage로 된 Electron 앱이 열리지 않을 수 있으니 deb를 쓰세요. deb에는 필요한 보안 설정(AppArmor 프로필)이 들어 있습니다.

**직접 빌드**: Node.js 22 이상이 필요합니다. `linux-app/dist/`에 deb와 AppImage가 만들어집니다.

```bash
cd linux-app && npm ci && npm run dist
```

### 사용법

[Mac 전용 앱](#mac-전용-앱)과 같습니다. 앱을 열어 로그인하고, 강좌에서 영상을 열면 새 창으로 뜹니다. 메뉴의 **자동 넘김 → 영상이 끝나면 자동으로 다음 영상 재생**(Ctrl+Shift+N)으로 켜고 끕니다. "이어 보기" 확인 창 자동 확인, 큰 화면 이어 가기(Esc로 끔), 창을 가려도 진행, 닫을 때 기록 남기기도 같습니다.

### 지우기

`sudo apt remove kmooc-autonext`를 실행하거나 AppImage 파일을 지웁니다. 로그인 정보, 설정, 기록 파일은 `~/.config/kmooc-autonext` 폴더에 있습니다.

---

## 안드로이드 앱

안드로이드 8.0 이상의 휴대전화와 태블릿에서 씁니다. 화면은 안드로이드의 WebView로 그리고, 자동 넘김 스크립트는 Mac 전용 앱의 것을 그대로 씁니다. 요구하는 권한은 인터넷뿐입니다.

### 설치

1. 휴대전화의 브라우저로 [릴리스 페이지](https://github.com/jongsu-king/kmooc-autonext/releases/latest)를 열어 `KMOOC-AutoNext-Android.apk`를 받습니다.
2. 받은 파일을 엽니다. "출처를 알 수 없는 앱" 안내가 뜨면 **설정**을 눌러 그 브라우저에 설치를 허용하고 돌아옵니다.
3. **설치**를 누릅니다. Play 프로텍트가 처음 보는 앱이라고 알릴 수 있습니다. Google Play에 올리지 않은 앱이라 뜨는 안내입니다.

새 버전은 저절로 설치되지 않습니다. 새 APK를 받아 열면 로그인과 설정을 남긴 채 덮어 설치됩니다. 릴리스의 APK는 늘 같은 키로 서명합니다. 인증서의 SHA-256 지문은 `8C:31:4C:83:86:A6:9A:3B:6D:C1:94:20:93:0C:1C:EF:87:E1:C1:47:9A:5D:8C:A5:B6:59:29:4E:47:20:8C:06`입니다.

### 사용법

1. 앱을 열어 K-MOOC에 로그인합니다. 로그인은 앱 안에 저장됩니다.
2. 강좌에 들어가 영상을 열고 재생합니다. 강의실로 돌아오려면 **←**나 휴대전화의 뒤로 가기를 누릅니다.
3. 영상이 끝나면 5초 카운트다운 뒤 다음 영상으로 넘어가 재생됩니다.

위쪽 막대의 **자동 넘김** 스위치로 켜고 끕니다. **⋮** 메뉴에는 강의실 홈, 새로 고침, 앞으로, 기록 보기가 있습니다. 재생하는 동안에는 화면이 저절로 꺼지지 않습니다. **화면을 끄거나 다른 앱으로 가면 영상이 멈춥니다.** 돌아와서 이어 재생하세요.

플레이어의 전체 화면으로 보던 중 넘어가면 앱 화면을 꽉 채워 이어 갑니다. **작은 화면으로** 버튼을 누르면 돌아옵니다.

### 직접 빌드

JDK 17 이상, Android SDK, Gradle이 필요합니다. `android-app/app/build/outputs/apk/debug/app-debug.apk`가 만들어집니다.

```bash
cd android-app && gradle assembleDebug
```

---

## iPhone·iPad 앱

iOS·iPadOS 16 이상에서 씁니다. Swift 파일 하나(`ios-app/Sources/App.swift`, UIKit + WKWebView)로 되어 있고, 자동 넘김 스크립트는 Mac 전용 앱의 것을 그대로 씁니다.

### 설치

App Store에 없는 앱이라 자기 Apple 계정으로 서명해서 넣어야 합니다. 무료 계정으로 서명한 앱은 7일이 지나면 열리지 않아 다시 서명해야 합니다. 앱 안의 로그인은 남습니다.

**Mac과 Xcode로 넣기**

1. 저장소를 받아 `ios-app/KMOOCAutoNext.xcodeproj`를 Xcode로 엽니다.
2. **Signing & Capabilities**에서 **Team**을 자기 계정으로 고릅니다. 번들 ID가 겹친다고 하면 `io.github.jongsuking.kmoocautonext` 뒤에 글자를 더해 바꿉니다.
3. iPhone을 연결하고 위쪽에서 그 기기를 고른 뒤 실행(▶)을 누릅니다. 기기에서 **설정 → 개인정보 보호 및 보안 → 개발자 모드**를 켜고, **설정 → 일반 → VPN 및 기기 관리**에서 자기 계정을 신뢰해야 할 수 있습니다.

**IPA 파일로 넣기**: `KMOOC-AutoNext-iOS-unsigned.ipa`를 [AltStore](https://altstore.io)나 [Sideloadly](https://sideloadly.io)로 엽니다. 이 프로그램들이 자기 Apple 계정으로 서명해서 넣어 줍니다. 다른 곳에서 만든 프로그램이니 계정을 넣기 전에 각자 판단하세요.

실제 iPhone·iPad에 넣어 보지는 못했습니다. 시뮬레이터에서만 확인했습니다([확인한 환경](#확인한-환경)).

### 사용법

1. 앱을 열어 K-MOOC에 로그인합니다. 로그인은 앱 안에 저장됩니다.
2. 강좌에 들어가 영상을 열고 재생합니다. **닫기**를 누르면 강의실로 돌아옵니다.
3. 영상이 끝나면 5초 카운트다운 뒤 다음 영상으로 넘어가 재생됩니다.

오른쪽 위 단추를 누르면 **영상이 끝나면 다음 영상 재생**(켬/끔), 새로 고침, 기록 보기가 나옵니다. 가로로 돌리면 위쪽 막대가 숨고 영상 창이 화면을 다 씁니다. 재생하는 동안에는 화면이 저절로 꺼지지 않습니다. **화면을 끄거나 다른 앱으로 가면 영상이 멈춥니다.**

플레이어의 전체 화면으로 보던 중 넘어가면 앱 화면을 꽉 채워 이어 갑니다. **작은 화면으로** 버튼을 누르면 돌아옵니다.

---

## 동작 원리

K-MOOC 강의실은 Moodle 기반 LMS이고 영상 플레이어는 video.js입니다. 영상 창의 주소는 `https://lms.kmooc.kr/mod/vod/viewer.php?id=<번호>`입니다. 아래 내용은 공개되어 있는 플레이어 스크립트와 실제 영상 창에서 확인한 것입니다.

**K-MOOC 플레이어가 원래 하는 일**

- 영상 창의 스크립트는 `progress(...)`라는 함수를 인자 24개와 함께 부릅니다. 그중 세 개가 다음 영상에 관한 값입니다: `nextplaybutton`(버튼을 띄울지), `nextplaydelay`(스스로 넘어가기까지의 초), `nextvodurl`(다음 영상 주소).
- 영상이 끝나면(`ended`) `nextplaybutton`이 0이 아니고 `nextvodurl`이 있을 때 플레이어 안에 `#next-video-btn`("다음 영상보기") 버튼을 붙입니다.
- `nextplaydelay`가 0이 아니면 플레이어가 스스로 카운트다운하고 넘어갑니다. 0이면 버튼만 뜨고 기다립니다. 확인한 강좌는 0이었습니다.
- 버튼을 누르면 0.5초 뒤 같은 창에서 다음 영상 주소로 갑니다.
- 덜 본 영상을 다시 열면 `confirm()` 창으로 이어 볼지 묻습니다.

**이 도구가 하는 일**

```mermaid
flowchart TD
  A["영상이 끝까지 재생됨"] --> B{"자동 넘김이 켜져 있나?"}
  B -->|아니요| Z["아무것도 하지 않음"]
  B -->|예| C{"2초 안에 다음 영상보기<br/>버튼이 뜨나?"}
  C -->|뜸, 숫자가 보임| D["플레이어가 스스로 세는 중<br/>건드리지 않음"]
  C -->|뜸| E["5초 카운트다운"]
  C -->|안 뜸| F["다음 주소 찾기<br/>① progress 호출의 nextvodurl<br/>② 영상 창의 목록 (확장 프로그램만)<br/>③ 강좌 페이지의 영상 순서"]
  F -->|찾음| E
  F -->|못 찾음| G["못 찾았다고 알리고 멈춤"]
  E --> H{"취소했거나 영상을<br/>다시 재생했나?"}
  H -->|예| I["이 영상에 머무름"]
  H -->|아니요| J["버튼을 누르거나 주소로 이동"]
  J --> K["새 페이지에서 재생 시작"]
```

1. 영상의 `ended` 이벤트를 기다립니다. 유튜브 영상을 쓰는 강의에 대비해 플레이어의 `vjs-ended` 표시도 함께 봅니다.
2. "다음 영상보기" 버튼이 나타나기를 최대 2초 기다립니다.
3. 버튼이 있으면 5초 카운트다운 뒤 그 버튼을 누릅니다. 버튼에 숫자가 보이면 플레이어가 스스로 세는 중이라는 뜻이므로 건드리지 않습니다.
4. 버튼이 없으면 다음 순서로 다음 영상을 찾아 그 주소로 갑니다.
   1. 페이지 안 `progress(...)` 호출의 `nextvodurl`
   2. 영상 창의 목록에 있는 영상 링크(확장 프로그램만)
   3. 강좌 페이지에 나열된 영상 순서(영상이 아닌 활동은 건너뜀)
5. 넘어간 페이지에서는 "방금 자동으로 넘어왔다"는 표시(60초 동안만 유효)를 보고 재생 버튼을 누릅니다. 브라우저가 막으면 "영상을 한 번 눌러 주세요"라고 안내만 합니다.
6. 다음 영상을 찾지 못하면(주차의 마지막 영상 등) "다음 영상을 찾지 못했습니다"라고 알리고 멈춥니다.

**자동 재생이 막히는 경우**

크롬은 사용자가 한 번도 누르지 않은 페이지에서 소리 있는 영상을 재생하지 못하게 합니다. 첫 영상에서 재생을 한 번 누르면 같은 사이트 안에서 넘어간 페이지들은 이어서 재생이 허용됩니다. Firefox와 Safari에도 비슷한 제한이 있어 사이트 설정에서 자동 재생을 허용해 두는 것이 좋습니다(방법 4). 전용 크롬 창(방법 2, 3)과 전용 앱은 처음부터 자동 재생을 허용해 두어서 이 문제가 없습니다.

## 개인정보와 보안

- 확장 프로그램은 권한을 요구하지 않습니다. `lms.kmooc.kr`의 영상 창에서만 실행됩니다.
- 네트워크 요청은 하나뿐입니다. 다음 영상을 찾지 못했을 때 같은 사이트의 강좌 페이지(`/course/view.php`)를 한 번 읽습니다. 다른 서버로는 아무것도 보내지 않습니다.
- 저장하는 것은 켬/끔 설정과 "방금 자동으로 넘어왔다"는 표시뿐이고, 브라우저 안에만 있습니다.
- **진단 복사**는 주소의 경로와 번호, 플레이어 상태, 다음 영상 설정 값, 목록 링크의 주소(최대 15개), 브라우저 종류를 클립보드에 넣습니다. 강의 제목, 이름, 쿠키는 넣지 않습니다. 붙여 넣기 전에는 어디로도 가지 않습니다.
- 전용 앱의 로그인 정보는 그 앱의 저장소에만 있습니다. 기록 파일에는 주소의 경로와 숫자 번호만 남고, 어디로도 보내지 않습니다.
- 안드로이드 앱의 권한은 인터넷뿐입니다. iPhone·iPad 앱은 과제에 사진이나 동영상을 찍어 올릴 때, 내려받은 그림을 사진 앱에 저장할 때만 카메라, 마이크, 사진 권한을 묻습니다.
- 사용자 스크립트 관리자(Tampermonkey, Userscripts)는 다른 곳에서 만든 프로그램입니다. 관리자가 새 버전을 확인할 때 이 저장소의 스크립트 주소(`raw.githubusercontent.com`)에 접속합니다.
- Windows 설치 프로그램은 관리자 권한을 쓰지 않고 시스템 폴더나 다른 사용자의 설정을 건드리지 않습니다. 인터넷에 접속하는 경우는 하나뿐입니다. WebView2 런타임이 없을 때, 물어본 뒤 Microsoft의 서버에서 그 설치 파일을 받습니다.
- 전용 크롬 창(방법 2, 3)은 크롬을 디버깅 통로와 함께 띄웁니다. 그 통로는 실행 스크립트와 그 크롬만 쓰는 파이프이고 네트워크 포트를 열지 않습니다.

## 확인한 환경

- **브라우저 확장 프로그램**: 2026-12-01, macOS, Chrome 158, 전용 크롬 창(방법 2). 실제 K-MOOC 강좌에서 영상 두 편이 연속으로 넘어가 소리와 함께 재생되는 것을 확인했습니다. 모의 사이트로는 세 편 연속과 "다음 영상 없음"까지 확인했습니다. 이 확인은 0.1.1로 했고, 0.2.0은 모의 사이트로 다시 확인했습니다.
- **Mac 전용 앱**: 2026-12-01, macOS(Apple Silicon). 실제 K-MOOC 강좌에서 영상 여러 편이 연속으로 넘어가 재생되고 진도가 반영되는 것을 확인했습니다. 흉내 서버 시험(`mac-app/test/`)으로는 다섯 편 연속, 이어 보기 자동 확인, 큰 화면 이어 가기, 끄기, 창 닫기를 확인했습니다.
- 확인한 강좌는 하나입니다. 강좌마다 플레이어 설정이 다를 수 있습니다.
- **Windows용 전용 크롬 창(방법 3)**: 2026-12-01, GitHub Actions의 Windows Server 2025, Chrome 158. 설치, 바탕 화면 바로 가기 만들기, 크롬에 확장 프로그램 넣기, 전용 창을 한 번 더 실행했을 때, 크롬을 끄면 스크립트가 끝나는 것을 확인했습니다. 실제 K-MOOC 강의에서는 확인하지 못했습니다(들어가는 확장 프로그램은 macOS에서 확인한 것과 같은 파일입니다).
- **Windows 전용 앱**: 2026-12-01, 같은 환경(WebView2 런타임 157). 흉내 서버로 영상 다섯 편이 연속으로 넘어가는 것을 확인했습니다: "다음 영상보기" 버튼, 이어 보기 확인 창 자동 확인, 페이지 안의 다음 영상 주소, 강좌 목록에서 찾기(퀴즈 건너뜀), 마지막 영상에서 멈춤. 실제 K-MOOC 강의와 사람이 쓰는 Windows 10/11 PC에서는 아직 확인하지 못했습니다.
- **Windows 설치 프로그램**: 2026-12-02, GitHub Actions의 Windows Server 2025, Inno Setup 6.7.1로 만든 것. 조용히 설치(`/VERYSILENT`)해서 다음을 확인했습니다: 프로그램 파일, 시작 메뉴·바탕 화면 아이콘, 설치된 앱 목록의 이름과 버전, WebView2 런타임 설치 파일을 Microsoft에서 받아 실행하는 길(시험용 스위치로 일부러 지나가게 함), 설치된 앱으로 영상 다섯 편 연속 재생, 덮어 설치, 앱이 켜져 있으면 제거가 멈추는 것, 제거한 뒤 파일·아이콘·목록이 사라지고 로그인 정보 폴더는 남는 것. 확인하지 못한 것: 설치 화면을 사람이 눌러 가며 끝까지 설치하는 것(화면이 한국어로 뜨는 것까지만 봄), WebView2 런타임이 정말로 없는 PC, 제거할 때 "로그인 정보도 지울까요?"에 **예**를 누른 경우, 사람이 쓰는 Windows 10/11 PC.
- **Mac 설치용 디스크 이미지**: 2026-12-02, macOS 27(Apple Silicon)과 GitHub Actions의 macOS 26. 이미지를 열어 앱과 응용 프로그램 폴더 바로 가기가 들어 있는지, 꺼내 복사한 앱의 서명이 멀쩡하고 내용이 빌드한 것과 같은지 확인했습니다. Finder 창에서 직접 끌어다 놓아 보지는 않았습니다.

v1.2.0에서 새로 확인한 것(강의 영상은 모두 흉내 서버의 것이고 실제 K-MOOC가 아닙니다):

- **공용 시험 내용**: 영상 다섯 편이 차례로 넘어가는 것("다음 영상보기" 버튼, 페이지 안의 다음 영상 주소, 강좌 목록에서 찾기와 퀴즈 건너뜀), 끝난 영상을 다시 재생하면 기다렸다가 다시 끝난 뒤 넘어가는 것, 거의 끝에서 이어 본 영상을 처음부터 다시 틀지 않는 것, 마지막 영상에서 멈추는 것. 전용 앱은 여기에 이어 보기 확인 창을 10초 뒤 대신 누르는 것도 확인했습니다.
- **Linux 전용 앱**: 2026-12-22, GitHub Actions의 Ubuntu 24.04(x64, ARM), 가상 화면. deb로 설치한 앱과 AppImage에서 꺼낸 앱을 각각 시험했습니다. 큰 화면 이어 가기, 끝낼 때 닫기 버튼 거치기도 확인했습니다. AppImage는 압축을 풀어 샌드박스를 끈 채(`--no-sandbox`) 시험했고, 파일을 그대로 실행해 보지는 않았습니다.
- **안드로이드 앱**: 2026-12-22, GitHub Actions의 에뮬레이터(Pixel 6), 안드로이드 10(WebView 74)과 16(WebView 133). 큰 화면 이어 가기, 뒤로 단추로 큰 화면 끄기와 영상 창 닫기, 닫은 뒤 강의실 새로 고침도 확인했습니다. 다섯 편 시험에는 디버그 빌드를 썼고, 배포하는 APK는 서명과, 네트워크를 끈 채 설치해서 열리는 것까지 확인했습니다.
- **iPhone·iPad 앱**: 2026-12-22, iPhone 17 Pro와 iPad Air 시뮬레이터(iOS 26.4), GitHub Actions의 iPhone 시뮬레이터. iPhone에서는 손으로 눌러 영상 열기, 끄기, 가로 화면, 닫기도 확인했고, 실제 K-MOOC의 로그인 화면이 열리는 것까지 보았습니다(로그인은 하지 않음). IPA는 빌드만 확인했고 기기에 넣어 보지 못했습니다.
- **브라우저 확장 프로그램 0.3.0**: 2026-12-22, 창 없는 Chrome 158(Ubuntu)과 159(macOS), Edge 158(Ubuntu), Firefox 161(Ubuntu). 임시 프로필에 명령으로 넣어 시험했습니다. 이어 보기 확인 창은 시험 도구가 사람 대신 눌렀고, 자동 재생은 허용해 두었습니다.
- **Mac 전용 앱 1.2.0**: 2026-12-22, macOS 27(Apple Silicon).
- **Windows 전용 앱 1.2.0과 설치 프로그램**: 2026-12-22, GitHub Actions의 Windows Server 2025. 위에 적은 앱 시험과 설치 시험을 새 버전으로 다시 돌렸습니다.
- 위의 GitHub Actions 시험은 저장소에 올릴 때마다 다시 돕니다(`.github/workflows/build.yml`).
- 직접 시험하지 않은 것: 새로 추가한 앱의 실제 K-MOOC 로그인과 강의, 실제 안드로이드·iPhone·iPad 기기, 사람이 쓰는 Linux 데스크톱, 네이버 웨일, Safari, 사용자 스크립트 관리자에 넣는 절차, 확장 프로그램 방법 1의 설치 절차, Intel Mac에서의 실행(빌드만 확인), 유튜브 영상을 쓰는 강의.

### 흉내 페이지 직접 열어 보기

흉내 서버는 K-MOOC 영상 창의 동작을 따라 하는 작은 웹 서버입니다. 실제 사이트와는 통신하지 않습니다(플레이어인 video.js는 cdnjs에서 받아 옵니다). 이 설명서의 `docs/mock-*.png` 그림은 이 서버의 페이지에서 찍었습니다.

```bash
python3 mac-app/test/mock_server.py 8811 windows-app/test/silent.m4a
```

`http://127.0.0.1:8811/mod/vod/viewer.php?id=101&autoplay=1`을 열면 첫 번째 영상이 나옵니다. 확장 프로그램은 `lms.kmooc.kr`에서만 돌기 때문에, 그림을 찍을 때는 `manifest.json`의 `matches`에 `http://127.0.0.1/mod/vod/*`를 더한 사본을 썼습니다. 그때 서버가 남긴 기록의 일부입니다. 101번과 102번은 버튼을 눌러 넘어가고, 103번은 페이지 안의 주소로, 104번은 강좌 페이지의 순서로 다음 영상을 찾습니다. 지금의 흉내 서버는 여기에 두 가지를 더 합니다. 101번은 끝난 뒤 한 번 다시 재생하고, 102번은 거의 끝에서 이어 봅니다.

```text
14:00:50 page  ev=ended id=101
14:00:55 page  ev=nextclick id=101
14:00:55 serve viewer id=102
14:00:55 page  ev=resume-yes id=102
14:00:56 page  ev=play id=102
14:01:14 page  ev=ended id=103
14:01:22 serve viewer id=104
14:01:28 page  ev=ended id=104
14:01:31 serve course
14:01:36 serve viewer id=105
```

### Mac 앱 시험 돌려 보기

실제 사이트에 접속하지 않고 흉내 서버로 연속 재생을 시험할 수 있습니다. 먼저 빌드한 뒤 실행합니다.

```bash
cd mac-app && ./build.sh && test/run_test.sh /tmp/kmooc-test
```

결과는 적어 준 폴더의 `app.log`(앱 기록)와 `server.log`(흉내 서버 기록)에 남습니다. `python3`와 macOS의 `afconvert`를 씁니다. 시험 중의 기록은 평소 기록 파일(`~/Library/Logs/KMOOCAutoNext.log`)에도 이어서 적힙니다.

### Linux, 안드로이드, iPhone, 확장 프로그램 시험 돌려 보기

모두 같은 흉내 서버를 쓰고 실제 K-MOOC에는 접속하지 않습니다. 결과와 기록은 적어 준 폴더에 남습니다.

Linux 앱(소스를 바로 실행합니다. 화면이 없는 곳에서는 `xvfb-run`으로 감쌉니다):

```bash
cd linux-app && npm ci && test/run_test.sh /tmp/kmooc-linux
```

안드로이드 앱(에뮬레이터를 켜거나 기기를 연결해 둡니다. 시험용 앱은 쓰던 앱과 따로 설치됩니다):

```bash
cd android-app && gradle assembleDebug && test/run_test.sh /tmp/kmooc-android
```

iPhone 앱(시뮬레이터를 켜 둡니다):

```bash
cd ios-app && ./build.sh sim && test/run_test.sh /tmp/kmooc-ios
```

확장 프로그램(창 없는 크롬을 임시 프로필로 띄웁니다. `chrome` 대신 `firefox`를 쓰려면 `geckodriver`가 필요합니다):

```bash
python3 chrome-extension/test/run_test.py chrome /tmp/kmooc-extension
```

### Windows 시험 돌려 보기

Windows에서 PowerShell로 실행합니다. 모두 실제 K-MOOC에는 접속하지 않습니다.

```powershell
powershell -ExecutionPolicy Bypass -File chrome-windows-launcher\test\run_test.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File windows-app\test\run_test.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File windows-app\installer\test\run_test.ps1
```

첫 번째는 전용 크롬 창 스크립트를 창 없는 크롬으로 시험합니다(바탕 화면에 바로 가기가 만들어집니다). 두 번째는 Windows 전용 앱을 흉내 서버로 시험합니다. 먼저 `windows-app\build.cmd`로 빌드해 두어야 하고 `python`이 필요합니다. 흉내 서버는 Mac 앱의 것(`mac-app/test/mock_server.py`)을 같이 씁니다.

세 번째는 설치 프로그램을 시험합니다. 프로그램을 **실제로 설치했다가 지우므로** 이미 설치해서 쓰고 있는 PC에서는 돌지 않고 멈춥니다. 설치 화면을 띄워 결과 폴더에 그림으로 찍어 두고(설치는 누르지 않음), 조용히 설치한 뒤 파일, 시작 메뉴·바탕 화면 아이콘, 설치된 앱 목록을 확인하고, 설치된 앱으로 두 번째 시험을 다시 돌리고, 덮어 설치, 앱이 켜진 채 제거(멈춰야 함), 제거까지 해 봅니다. 먼저 `windows-app\installer\build.ps1`로 설치 파일을 만들어 두어야 합니다.

## 한계

- 강의 영상 창의 주소가 `lms.kmooc.kr/mod/vod/`로 시작하는 강의에서만 동작합니다.
- 실제 K-MOOC에서 확인한 강좌는 하나이고, macOS에서만 확인했습니다. Windows, Linux, 안드로이드, iPhone·iPad에서는 실제 강의로 확인하지 못했습니다. 자세한 내용은 [확인한 환경](#확인한-환경)에 있습니다.
- 영상이 아닌 활동(퀴즈, 과제, 토론)은 대신 하지 않고 건너뜁니다. 직접 해야 합니다.
- K-MOOC가 플레이어를 바꾸면 동작하지 않을 수 있습니다.
- 배포하는 앱과 설치 프로그램에는 Apple이나 Microsoft에 등록된 서명이 없어서 처음 실행할 때 경고가 뜹니다. iPhone·iPad 앱은 직접 서명해야 설치됩니다.
- 휴대전화에서는 화면을 켜 둔 채 앱을 앞에 띄워 두어야 이어집니다.
- 앱과 확장 프로그램은 저절로 업데이트되지 않습니다(사용자 스크립트는 관리자가 새 버전을 확인합니다).
- 화면과 알림은 한국어로만 나옵니다.

## 문제 해결

**"자동 다음 영상: 켜짐" 알림이 안 뜹니다.**
확장 프로그램이 설치되지 않았거나 꺼져 있습니다. `chrome://extensions`에서 켜져 있는지, 개발자 모드가 켜져 있는지 봅니다. 전용 크롬 창이라면 `launcher.log`에 `"result"`가 적혀 있는지 봅니다(macOS는 `~/Library/Application Support/K-MOOC AutoNext/`, Windows는 `%LOCALAPPDATA%\KMOOC-AutoNext\`). 영상 창의 주소가 `lms.kmooc.kr/mod/vod/`로 시작하지 않는 강의는 지원하지 않습니다.

**영상이 끝났는데 넘어가지 않습니다.**
알림에서 자동 넘김이 꺼져 있지 않은지 봅니다. "다음 영상을 찾지 못했습니다"가 떴다면 그 주차의 마지막 영상이거나, 강좌 설정이 확인한 것과 다른 경우입니다. **진단 복사**를 눌러 복사된 내용을 이슈에 붙여 주세요.

![영상 창에 "다음 영상을 찾지 못했습니다. 목록에서 직접 골라 주세요."라는 알림과 진단 복사 버튼이 떠 있는 화면](docs/mock-end.png)

*마지막 영상에서 뜨는 알림(흉내 페이지).*

**넘어갔는데 재생이 시작되지 않습니다.**
"브라우저가 자동 재생을 막았습니다"가 떴다면 영상을 한 번 눌러 줍니다. 그 뒤로는 이어서 재생됩니다. "이어서 보시겠습니까?" 창이 떠 있다면 확인을 눌러야 합니다(전용 앱은 10초 뒤 대신 누릅니다).

**전체 화면이 풀립니다.**
크롬에서는 페이지가 바뀌면 전체 화면이 풀립니다. 브라우저의 제약이라 확장 프로그램으로는 막을 수 없습니다. Mac·Linux 전용 앱은 창 전체 화면으로, 안드로이드와 iPhone·iPad 앱은 앱 화면을 꽉 채워 이어 갑니다.

**전용 앱에서 구글 계정으로 로그인이 안 됩니다.**
구글은 앱 안에 든 웹 화면에서의 로그인을 막는 경우가 있습니다. Mac 전용 앱에서 실패 화면으로 넘어간 사례가 한 번 있었고, 안드로이드와 iPhone·iPad 앱에서도 막힐 수 있습니다. 다른 로그인 방법을 쓰거나 브라우저 쪽(확장 프로그램, 사용자 스크립트)을 쓰세요.

**Linux에서 AppImage가 열리지 않습니다.**
터미널에서 실행해 오류를 봅니다. `libfuse.so.2`가 없다고 하면 배포판의 `libfuse2` 패키지를 설치합니다. `sandbox`가 들어간 오류라면 deb를 쓰세요.

**안드로이드에서 "앱이 설치되지 않았습니다"가 뜹니다.**
직접 빌드한 앱처럼 다른 키로 서명한 같은 앱이 이미 있으면 덮어 설치되지 않습니다. 먼저 그 앱을 지우고 다시 설치합니다(앱 안의 로그인도 지워집니다).

**iPhone·iPad 앱이 며칠 뒤 열리지 않습니다.**
무료 Apple 계정의 서명은 7일이면 끝납니다. 처음 넣은 방법으로 다시 서명하면 됩니다.

**Windows 전용 앱이 "WebView2 런타임을 찾지 못했습니다"라고 합니다.**
설치 프로그램(`KMOOC-AutoNext-Setup.exe`)을 다시 실행하면 런타임을 받아 설치합니다. 직접 하려면 Microsoft의 WebView2 내려받기 페이지에서 "Evergreen Bootstrapper"를 받아 설치한 뒤 다시 실행합니다.

**Windows에서 설치나 제거가 앱이 실행 중이라며 멈춥니다.**
앱 창을 모두 닫고 **확인**을 누릅니다. 설치와 제거는 앱이 꺼져 있어야 진행됩니다.

**Windows 전용 앱에서 영상이 넘어가지 않습니다.**
위쪽 막대의 **기록 파일**을 눌러 봅니다. 영상 창을 열었을 때 "뷰어 준비"가 적히고, 영상이 끝났을 때 "영상 끝"이 적혀야 합니다. 어디까지 적혔는지를 이슈에 알려 주세요.

**진도가 반영되지 않는 것 같습니다.**
이 도구는 진도 기록을 건드리지 않습니다. 영상을 끝까지 재생했는지, K-MOOC의 학습활동현황에서 확인해 보세요.

## 문제 알리기

[이슈](https://github.com/jongsu-king/kmooc-autonext/issues)에 쓰는 형태(확장 프로그램, 사용자 스크립트, Windows·Mac·Linux·안드로이드·iPhone 앱)와 버전, 운영체제, 어디에서 멈췄는지를 적어 주세요. 확장 프로그램과 Windows 앱은 **진단 복사**의 내용을, 전용 앱은 기록 파일에서 관련된 줄을 붙이면 원인을 찾기 쉽습니다. 올리기 전에 내용을 한 번 읽어 보세요.

## 폴더 구조

```
chrome-extension/          브라우저 확장 프로그램(크롬, Edge, 웨일, Firefox)
  manifest.json            Manifest V3, content script 하나, 권한 없음
  content.js               자동 넘김 스크립트(Windows 전용 앱도 이 파일을 씀)
  test/run_test.py         창 없는 진짜 브라우저와 흉내 서버로 연속 재생 시험
userscript/                사용자 스크립트
  kmooc-autonext.user.js   content.js와 같은 내용. 주소로 바로 설치할 수 있게 둔 파일
  sync.sh                  content.js를 고친 뒤 맞추기(--check는 같은지만 확인)
chrome-mac-launcher/       macOS용 전용 크롬 창
  install.sh               파일을 복사하고 실행 아이콘(.app)을 만든다
  launch.zsh               전용 프로필로 크롬을 띄우고 확장 프로그램을 넣는다
chrome-windows-launcher/   Windows용 전용 크롬 창
  install.cmd              더블클릭하면 install.ps1을 실행한다
  install.ps1              파일을 복사하고 바탕 화면 바로 가기를 만든다
  launch.ps1               전용 프로필로 크롬을 띄우고 확장 프로그램을 넣는다
  test/run_test.ps1        실제 Windows에서 위 스크립트를 시험
mac-app/                   Mac 전용 앱 "K-MOOC 자동재생"
  Sources/main.swift       앱 본체(AppKit + WKWebView)
  Resources/autonext.js    영상 창에 넣는 자동 넘김 스크립트(Linux, 안드로이드, iPhone 앱도 이 파일을 씀)
  Resources/Info.plist     앱 정보
  Resources/AppIcon.icns   앱 아이콘
  build.sh                 빌드 스크립트 → build/K-MOOC 자동재생.app
  make-dmg.sh              설치용 디스크 이미지 만들기 → build/KMOOC-AutoNext-macOS.dmg
  test/mock_server.py      K-MOOC 영상 창을 흉내 내는 시험용 서버
  test/run_test.sh         흉내 서버로 연속 재생 시험
  test/check_server_log.py 흉내 서버 기록에서 다섯 편이 차례로 재생됐는지 확인
  test/check_dmg.sh        디스크 이미지를 열어 앱과 서명 확인
windows-app/               Windows 전용 앱 "K-MOOC 자동재생"
  Program.cs               앱 본체(WinForms + WebView2)
  KMOOCAutoNext.csproj     프로젝트 파일(.NET Framework 4.8)
  app.manifest, app.ico    앱 정보와 아이콘
  build.cmd                빌드 스크립트 → build\KMOOCAutoNext.exe
  test/run_test.ps1        흉내 서버로 연속 재생 시험
  test/silent.m4a          시험용 무음 음원
  installer/KMOOCAutoNext.iss   설치 프로그램 스크립트(Inno Setup)
  installer/build.ps1      설치 프로그램 만들기 → dist\KMOOC-AutoNext-Setup.exe
  installer/test/run_test.ps1   설치, 설치된 앱 실행, 덮어 설치, 제거 시험
linux-app/                 Linux 전용 앱 "K-MOOC 자동재생"
  main.js                  앱 본체(Electron)
  preload.js, confirm.html 페이지와 앱을 잇는 부분, 확인 창
  package.json             빌드 설정(deb, AppImage)
  test/run_test.sh         흉내 서버로 연속 재생 시험
android-app/               안드로이드 앱 "K-MOOC 자동재생"
  app/src/main/java/…/MainActivity.java   앱 본체(WebView)
  app/build.gradle         빌드 설정
  test/run_test.sh         에뮬레이터나 기기에서 흉내 서버로 연속 재생 시험
ios-app/                   iPhone·iPad 앱 "K-MOOC 자동재생"
  Sources/App.swift        앱 본체(UIKit + WKWebView)
  KMOOCAutoNext.xcodeproj  Xcode 프로젝트
  build.sh                 빌드 스크립트 → build/KMOOC-AutoNext-iOS-unsigned.ipa
  test/run_test.sh         시뮬레이터에서 흉내 서버로 연속 재생 시험
docs/windows-setup.png     설명서에 넣은 설치 화면(자동 시험 중에 찍은 것)
docs/mock-*.png            설명서에 넣은 영상 창 화면(흉내 서버에서 찍은 것)
.github/workflows/build.yml  올릴 때마다 모든 플랫폼에서 빌드하고 시험, 태그를 올리면 릴리스
```

## 변경 내역

- **2026-12-01**: 크롬 확장 프로그램 0.1.1, macOS용 전용 크롬 창 실행 스크립트, Mac 전용 앱 1.0.0 공개.
- **2026-12-01**: Windows용 전용 크롬 창 실행 스크립트 추가.
- **2026-12-01 (v1.0.0)**: Windows 전용 앱 1.0.0 추가. 크롬 확장 프로그램 0.2.0(전용 앱과 주고받는 부분 추가, 확장 프로그램으로서의 동작은 그대로). 전용 크롬 창을 두 번 실행해도 기록 파일의 앞 기록이 남게 함. Mac 앱을 Apple Silicon·Intel 겸용으로 빌드. 실제 Windows에서의 자동 시험과 릴리스 추가.
- **2026-12-02 (v1.1.0)**: Windows 설치 프로그램(`KMOOC-AutoNext-Setup.exe`) 추가. Mac 앱을 zip 대신 설치용 디스크 이미지(`KMOOC-AutoNext-macOS.dmg`)로 배포. Windows 앱에 설치·제거 프로그램이 실행 중인 앱을 알아보는 표시 추가. 자동 시험에 설치·제거와 디스크 이미지 확인 추가. 앱의 동작은 1.0.0과 같습니다.
- **2026-12-22 (v1.2.0)**: Linux 전용 앱(deb, AppImage), 안드로이드 앱(APK), iPhone·iPad 앱(서명하지 않은 IPA) 추가. 브라우저 확장 프로그램 0.3.0: Firefox에서도 돌게 하고, 좁은 화면에서 알림이 잘리지 않게 함. Firefox와 Safari에서 바로 설치할 수 있는 사용자 스크립트 추가. 확장 프로그램 묶음(zip)과 SHA-256 목록을 릴리스에 추가. Linux(x64, ARM), 안드로이드, iOS, 크롬·Edge·Firefox 자동 시험 추가. 모든 형태에서 두 가지를 고침: 이어 본 영상이 2초쯤 안에 끝나면 처음부터 다시 재생하던 것, 끝난 영상을 한 번 더 본 뒤에는 다음 영상을 찾지 못하던 것(확장 프로그램, Windows 앱).

## 라이선스

[MIT](LICENSE)

K-MOOC와 관련이 없는 비공식 도구입니다. K-MOOC가 플레이어를 바꾸면 동작하지 않을 수 있습니다. 각 강좌의 수강 규정은 직접 확인하고 지켜 주세요.
