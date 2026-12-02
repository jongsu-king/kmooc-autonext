K-MOOC 강의 영상이 끝나면 다음 영상으로 자동으로 넘어가 재생하는 프로그램입니다. 자세한 설명은 저장소의 README를 보세요.

## 내려받기

| 파일 | 대상 | 종류 |
|---|---|---|
| `KMOOC-AutoNext-Setup.exe` | Windows 10, 11 | 설치 프로그램 |
| `KMOOC-AutoNext-macOS.dmg` | macOS 13.3 이상 (Apple Silicon, Intel 겸용) | 설치용 디스크 이미지 |
| `KMOOC-AutoNext-Windows.zip` | Windows 10, 11 | 설치하지 않고 쓰는 묶음 |

### Windows

1. `KMOOC-AutoNext-Setup.exe`를 실행합니다. "Windows의 PC 보호" 화면이 뜨면 **추가 정보 → 실행**을 누릅니다. 서명하지 않은 프로그램이라 뜨는 화면입니다.
2. 안내대로 **다음**을 누르면 설치됩니다. 관리자 권한은 묻지 않습니다. 시작 메뉴와 바탕 화면에 **K-MOOC 자동재생** 아이콘이 생깁니다.
3. 앱을 열어 K-MOOC에 로그인하고 강의 영상을 엽니다.

지울 때는 Windows의 **설정 → 앱 → 설치된 앱**에서 **K-MOOC 자동재생**을 제거합니다.

설치하고 싶지 않다면 `KMOOC-AutoNext-Windows.zip`의 압축을 풀고 `KMOOC-AutoNext` 폴더 안의 `KMOOCAutoNext.exe`를 실행합니다. 폴더 안의 다른 파일도 함께 있어야 합니다.

### macOS

1. `KMOOC-AutoNext-macOS.dmg`를 엽니다.
2. 나타난 창에서 `K-MOOC 자동재생` 앱을 옆의 **Applications**(응용 프로그램) 폴더 바로 가기로 끌어다 놓습니다.
3. 처음 열 때 "확인되지 않은 개발자" 경고가 뜨면, **시스템 설정 → 개인정보 보호 및 보안**에서 **그래도 열기**를 누릅니다. Apple에 등록하지 않은 프로그램이라 뜨는 경고입니다. 직접 빌드하면 이 경고가 뜨지 않습니다(README 참고).

## 이번 버전에서 바뀐 것

- Windows 설치 프로그램을 추가했습니다. WebView2 런타임이 없는 PC에서는 물어본 뒤 Microsoft에서 받아 설치합니다.
- Mac 앱을 zip 대신 설치용 디스크 이미지(dmg)로 배포합니다.
- 앱의 동작은 1.0.0과 같습니다.

## 참고

- 이 파일들은 저장소의 소스를 GitHub Actions에서 그대로 빌드한 것입니다.
- K-MOOC와 관련이 없는 비공식 도구입니다.
