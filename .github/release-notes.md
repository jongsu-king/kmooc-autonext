K-MOOC 강의 영상이 끝나면 다음 영상으로 자동으로 넘어가 재생하는 프로그램입니다. 이번 버전부터 Windows, macOS, Linux, 안드로이드, iPhone·iPad에서 쓸 수 있습니다. 자세한 설명은 저장소의 [README](https://github.com/jongsu-king/kmooc-autonext/blob/main/README.ko.md)를 보세요.

## 내려받기

| 기기 | 파일 | 종류 |
|---|---|---|
| Windows 10, 11 | `KMOOC-AutoNext-Setup.exe` | 설치 프로그램 |
| Windows 10, 11 | `KMOOC-AutoNext-Windows.zip` | 설치하지 않고 쓰는 묶음 |
| macOS 13.3 이상 (Apple Silicon, Intel 겸용) | `KMOOC-AutoNext-macOS.dmg` | 설치용 디스크 이미지 |
| 안드로이드 8.0 이상 | `KMOOC-AutoNext-Android.apk` | 앱 설치 파일 |
| iPhone·iPad (iOS 16 이상) | `KMOOC-AutoNext-iOS-unsigned.ipa` | 서명하지 않은 앱. 그대로는 설치되지 않음 |
| Linux (Ubuntu, Debian 계열) | `KMOOC-AutoNext-Linux-amd64.deb` (ARM은 `-arm64.deb`) | 설치 패키지 |
| Linux (그 밖) | `KMOOC-AutoNext-Linux-x86_64.AppImage` (ARM은 `-arm64.AppImage`) | 설치하지 않고 쓰는 파일 |
| 크롬, Edge, 웨일 | `KMOOC-AutoNext-Extension.zip` | 확장 프로그램 폴더 |
| Firefox, Safari | [사용자 스크립트](https://raw.githubusercontent.com/jongsu-king/kmooc-autonext/main/userscript/kmooc-autonext.user.js) | Tampermonkey, Userscripts에 설치 |

앱을 처음 열면 K-MOOC에 로그인하고 강의 영상을 엽니다. 나머지는 저절로 넘어갑니다.

### Windows

`KMOOC-AutoNext-Setup.exe`를 실행하고 **다음**을 누릅니다. "Windows의 PC 보호" 화면이 뜨면 **추가 정보 → 실행**을 누릅니다. 서명하지 않은 프로그램이라 뜨는 화면입니다. 관리자 권한은 묻지 않습니다.

### macOS

`KMOOC-AutoNext-macOS.dmg`를 열고 `K-MOOC 자동재생` 앱을 옆의 **Applications**(응용 프로그램) 폴더 바로 가기로 끌어다 놓습니다. 처음 열 때 경고가 뜨면 **시스템 설정 → 개인정보 보호 및 보안**에서 **그래도 열기**를 누릅니다.

### 안드로이드

휴대전화의 브라우저로 `KMOOC-AutoNext-Android.apk`를 받아 엽니다. "출처를 알 수 없는 앱" 안내가 뜨면 그 브라우저에 설치를 허용합니다. 영상을 보는 동안에는 앱을 앞에 띄워 두어야 합니다. 화면을 끄면 멈춥니다.

### iPhone·iPad

App Store에 없는 앱이라 자기 Apple 계정으로 서명해서 넣어야 합니다(Xcode, AltStore, Sideloadly). 무료 계정이면 7일마다 다시 서명해야 합니다. 번거로우면 Safari에서 사용자 스크립트를 쓰세요.

### Linux

```bash
sudo apt install ./KMOOC-AutoNext-Linux-amd64.deb
```

### 크롬, Edge, 웨일

`KMOOC-AutoNext-Extension.zip`의 압축을 풀고, 확장 프로그램 화면(`chrome://extensions`)에서 **개발자 모드**를 켠 뒤 **압축해제된 확장 프로그램을 로드합니다**로 그 폴더를 고릅니다.

## 이번 버전에서 바뀐 것

- Linux 앱, 안드로이드 앱, iPhone·iPad 앱을 추가했습니다.
- 브라우저 확장 프로그램이 Firefox에서도 돌고, 좁은 화면에서 알림이 잘리지 않습니다. Firefox와 Safari에 바로 설치할 수 있는 사용자 스크립트를 추가했습니다.
- 이어 본 영상이 2초쯤 안에 끝나면 처음부터 다시 재생하던 문제를 고쳤습니다.
- 끝난 영상을 한 번 더 본 뒤에는 다음 영상을 찾지 못하던 문제를 고쳤습니다(확장 프로그램, Windows 앱).

## 참고

- 새로 추가한 앱은 실제 K-MOOC 강의와 실제 휴대전화에서는 아직 확인하지 못했습니다. K-MOOC 영상 창을 흉내 낸 시험용 서버로 에뮬레이터, 시뮬레이터, Linux에서 다섯 편 연속 재생을 확인했습니다. 되지 않는 점이 있으면 [이슈](https://github.com/jongsu-king/kmooc-autonext/issues)로 알려 주세요.
- 이 파일들은 저장소의 소스를 GitHub Actions에서 그대로 빌드한 것입니다. `SHA256SUMS.txt`에 파일마다 SHA-256 값이 있습니다.
- K-MOOC와 관련이 없는 비공식 도구입니다.
