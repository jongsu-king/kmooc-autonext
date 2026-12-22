# K-MOOC AutoNext

**English** · [한국어](README.ko.md)

[![License: MIT](https://img.shields.io/github/license/jongsu-king/kmooc-autonext)](LICENSE)
[![Latest release](https://img.shields.io/github/v/release/jongsu-king/kmooc-autonext)](https://github.com/jongsu-king/kmooc-autonext/releases/latest)
[![Build](https://github.com/jongsu-king/kmooc-autonext/actions/workflows/build.yml/badge.svg)](https://github.com/jongsu-king/kmooc-autonext/actions/workflows/build.yml)

When a lecture video on K-MOOC (`lms.kmooc.kr`, the Korean open online course site) ends, this tool moves on to the next video and starts playing it. It works on Windows, macOS, Linux, Android, and iPhone and iPad. There are several forms that do the same job; pick the one that fits your device.

- **Apps**: small apps that open only K-MOOC and do not touch your browser settings, for [Windows](#windows-app), [Mac](#mac-app), [Linux](#linux-app), [Android](#android-app), and [iPhone and iPad](#iphone-and-ipad-app).
- **Browser extension** (`chrome-extension/`): for watching K-MOOC in Chrome, Edge or Naver Whale. For macOS and Windows there are also launcher scripts that open a separate Chrome window for K-MOOC with a double click.
- **Userscript** (`userscript/`): for Firefox and Safari. It goes into a userscript manager such as Tampermonkey.

![Video window after a lecture ended, with a notice that counts down 3 seconds to the next video and a cancel button](docs/mock-countdown.png)

*The countdown after a video ends: "Moving to the next video in 3 seconds", with a Cancel button. This is the repository's own mock page for testing (`mac-app/test/mock_server.py`), not the real K-MOOC site.*

This is an unofficial tool with no connection to K-MOOC. Its screens and notices are in Korean; this page gives the English meaning next to the Korean label.

## Contents

- [Download](#download)
- [Why it exists](#why-it-exists)
- [What it does and does not do](#what-it-does-and-does-not-do)
- [Which one to use](#which-one-to-use)
- [Browser extension](#browser-extension)
- [Mac app](#mac-app)
- [Windows app](#windows-app)
- [Linux app](#linux-app)
- [Android app](#android-app)
- [iPhone and iPad app](#iphone-and-ipad-app)
- [How it works](#how-it-works)
- [Privacy and security](#privacy-and-security)
- [Tested environments](#tested-environments)
- [Limits](#limits)
- [Troubleshooting](#troubleshooting)
- [Reporting a problem](#reporting-a-problem)
- [Repository layout](#repository-layout)
- [Changes](#changes)
- [License](#license)

## Download

Get the files from the [release page](https://github.com/jongsu-king/kmooc-autonext/releases/latest). These are the files of v1.2.0.

| Device | File | Kind | Size |
|---|---|---|---|
| Windows 10, 11 | `KMOOC-AutoNext-Setup.exe` | Installer | 2.3 MiB |
| Windows 10, 11 | `KMOOC-AutoNext-Windows.zip` | Portable folder, no installation | 0.4 MiB |
| macOS 13.3 or later (Apple Silicon and Intel) | `KMOOC-AutoNext-macOS.dmg` | Disk image | 0.5 MiB |
| Android 8.0 or later | `KMOOC-AutoNext-Android.apk` | App package | 0.6 MiB |
| iPhone and iPad (iOS 16 or later) | `KMOOC-AutoNext-iOS-unsigned.ipa` | Unsigned app. **Cannot be installed as it is** | 0.3 MiB |
| Linux (Ubuntu, Debian and relatives) | `KMOOC-AutoNext-Linux-amd64.deb` | Package | 95 MiB |
| Linux (others) | `KMOOC-AutoNext-Linux-x86_64.AppImage` | Runs without installation | 118 MiB |
| Chrome, Edge, Whale | `KMOOC-AutoNext-Extension.zip` | Extension folder | 8 KiB |

For Linux on ARM there are `KMOOC-AutoNext-Linux-arm64.deb` and `KMOOC-AutoNext-Linux-arm64.AppImage`. `SHA256SUMS.txt` lists the SHA-256 of every file.

- **Windows**: run `KMOOC-AutoNext-Setup.exe` and click **다음** (Next) through the steps. A **K-MOOC 자동재생** icon appears in the Start menu and on the desktop. It does not ask for administrator rights. If "Windows protected your PC" appears, choose **More info → Run anyway**. The browser may also ask once more while downloading, because the file is not commonly downloaded. To use it without installing, unpack `KMOOC-AutoNext-Windows.zip` and run `KMOOCAutoNext.exe` in the `KMOOC-AutoNext` folder.
- **macOS**: open `KMOOC-AutoNext-macOS.dmg` and drag the `K-MOOC 자동재생` app onto the **Applications** shortcut next to it. If a warning appears on first launch, click **Open Anyway** in **System Settings → Privacy & Security**.
- **Android**: download `KMOOC-AutoNext-Android.apk` with the browser on your phone and open it. The first time, Android asks whether that browser may install unknown apps. The steps are in [Android app](#android-app).
- **iPhone and iPad**: Apple does not allow apps from outside the App Store to be installed directly. You have to sign the app with your own Apple account, and with a free account you have to sign it again every 7 days. If that is too much trouble, there is the [userscript](#method-4-userscript-firefox-safari) for Safari. The steps are in [iPhone and iPad app](#iphone-and-ipad-app).
- **Linux**: on Ubuntu and Debian relatives use the deb. The steps are in [Linux app](#linux-app).
- **Browsers**: see [Browser extension](#browser-extension).

The warnings appear because the programs are not registered with Microsoft, Apple or Google. The release files are built from the source in this repository by GitHub Actions, and if you prefer, you can build them yourself as described below.

## Why it exists

One week of a K-MOOC course is split into several short videos. When a video ends, a "다음 영상보기" (watch next video) button appears in the player, and depending on the course settings a person has to click it to go on. In a course made of one- or two-minute videos you have to stay at the computer and keep clicking.

This tool clicks that button for you. When a video has played to the end, it counts 5 seconds, moves to the next video and starts playing it.

## What it does and does not do

It does:

- count down 5 seconds and move to the next video **after a video has played to the end**;
- start playing the video it moved to;
- stay where it is if you press **취소** (Cancel) during the countdown. Playing the video again also cancels it;
- let you turn the function on and off, and remember that choice.

It does not:

- skip through videos. It does not change the playback position or speed;
- create or change progress records. The K-MOOC player records progress as usual;
- do activities other than videos, such as quizzes, assignments or discussions;
- send any information outside K-MOOC.

## Which one to use

| Your device | Recommended | Other ways |
|---|---|---|
| Windows | [Windows app](#windows-app) | Extension for Chrome, Edge or Whale; separate Chrome window |
| Mac | [Mac app](#mac-app) | Extension for Chrome, Edge or Whale; separate Chrome window; userscript for Safari |
| Linux | [Linux app](#linux-app) | Extension for Chrome or Edge; userscript for Firefox |
| Android | [Android app](#android-app) | |
| iPhone, iPad | [iPhone and iPad app](#iphone-and-ipad-app) (needs signing) | Userscript for Safari |

How the forms differ:

| | Login | "Continue watching?" dialog | Moving on while in full screen | Activity log |
|---|---|---|---|---|
| Browser extension, userscript | The login already saved in the browser | Left alone (you have to click it) | Full screen ends | None |
| Windows app | Separate, in the app | Answers "OK" after 10 s | Full screen ends | `%LOCALAPPDATA%\KMOOC-AutoNext\app\app.log` |
| Mac app | Separate, in the app | Answers "OK" after 10 s | Continues in a full-screen window | `~/Library/Logs/KMOOCAutoNext.log` |
| Linux app | Separate, in the app | Answers "OK" after 10 s | Continues in a full-screen window | `~/.config/kmooc-autonext/app.log` |
| Android app | Separate, in the app | Answers "OK" after 10 s | Continues, filling the app screen | **⋮ → 기록 보기** (Show log) in the app |
| iPhone and iPad app | Separate, in the app | Answers "OK" after 10 s | Continues, filling the app screen | Top right button → **기록 보기** (Show log) in the app |

The apps answer "OK" only on videos that were reached automatically.

If you normally watch K-MOOC in Chrome, the extension is the simple choice. To play several videos while you are away from the device, the apps are better: they do not stop at the "continue watching" dialog, and autoplay is never blocked.

---

## Browser extension

It consists of two files, `manifest.json` (Manifest V3) and `content.js`. It asks for no permissions and runs only on `https://lms.kmooc.kr/mod/vod/*`, the lecture video window.

| Browser | Method |
|---|---|
| Chrome, Edge, Naver Whale (Windows, macOS, Linux) | Method 1 |
| Chrome, but apart from your normal Chrome (macOS, Windows) | Methods 2 and 3 |
| Firefox, Safari (Mac, iPhone, iPad) | Method 4 |

### Method 1. Install in Chrome, Edge or Whale

1. Get `KMOOC-AutoNext-Extension.zip` from [Download](#download) and unpack it. You get the folder `KMOOC-AutoNext-Extension`. (If you downloaded the whole repository, its `chrome-extension` folder works the same way.)
2. Type `chrome://extensions` in the address bar to open the extension page. In Edge it is `edge://extensions`, in Whale `whale://extensions`.
3. Turn on **Developer mode**. In Chrome it is at the top right.
4. Click **Load unpacked** (the wording differs a little between browsers) and choose the unpacked folder (the one that contains `manifest.json`).
5. When "K-MOOC 자동 다음 영상" appears in the list, you are done.

The extension disappears if you delete or move the folder, so load it from a place where it can stay. Chrome also turns the extension off when Developer mode is switched off, so leave it on. It does not update by itself: for a new version, copy the new files over the old ones in the same folder and press the reload button on the extension page.

### Method 2. Separate Chrome window on macOS

This does not touch the settings of your normal Chrome at all. In a terminal, go to the repository folder and run:

```bash
zsh chrome-mac-launcher/install.sh
```

This creates `K-MOOC 강의 열기.app` in the repository folder. To create it somewhere else, add the folder, for example `zsh chrome-mac-launcher/install.sh ~/Desktop`. Double-click the app to open a Chrome window for K-MOOC with the extension loaded. You have to log in once in that window.

What the install script does:

1. It copies the two files of `chrome-extension/` and `chrome-mac-launcher/launch.zsh` to `~/Library/Application Support/K-MOOC AutoNext/`.
2. It uses `osacompile` to make a small app (`K-MOOC 강의 열기.app`) that runs `launch.zsh`.

What the launcher (`launch.zsh`) does:

- It starts Chrome with its own profile (`~/Library/Application Support/K-MOOC AutoNext/Chrome`). Login, history and extensions are separate from your normal Chrome.
- It starts Chrome with `--remote-debugging-pipe --enable-unsafe-extension-debugging` and sends one command through that pipe, "load the extension in this folder" (`Extensions.loadUnpacked`). Only the launcher can use the pipe, and it closes with Chrome.
- It allows autoplay in this window only (`--autoplay-policy=no-user-gesture-required`), so the next video plays with sound right away.
- It writes one line with the result of loading the extension to `~/Library/Application Support/K-MOOC AutoNext/launcher.log`.

Why it works this way: in Chrome 158 the `--load-extension` option no longer has any effect, and an extension loaded by command is removed when Chrome restarts. A permanent installation is only possible through the extension page (method 1). The separate window therefore loads the extension again every time it starts.

To remove it, delete `K-MOOC 강의 열기.app` and the folder `~/Library/Application Support/K-MOOC AutoNext`.

### Method 3. Separate Chrome window on Windows

> These scripts are tested automatically on a GitHub Windows machine at every push (installation, shortcut, loading the extension into Chrome, starting twice, ending together with Chrome). They have not been checked with a real K-MOOC lecture yet.

This does not touch the settings of your normal Chrome.

1. Download and unpack this repository.
2. Double-click `install.cmd` in the `chrome-windows-launcher` folder. Windows may warn before running it because it is a downloaded file.
3. Double-click the **K-MOOC AutoNext** shortcut on the desktop to open a Chrome window for K-MOOC with the extension loaded. You have to log in once in that window.

What the install script (`install.ps1`) does:

1. It copies the two files of `chrome-extension/` and `launch.ps1` to `%LOCALAPPDATA%\KMOOC-AutoNext`.
2. It creates a desktop shortcut that runs `powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File launch.ps1`. `-ExecutionPolicy Bypass` applies only to that one run and does not change the script policy of the system.

The launcher (`launch.ps1`) does the same as the macOS one.

- It starts Chrome with its own profile (`%LOCALAPPDATA%\KMOOC-AutoNext\Chrome`).
- It starts Chrome with `--remote-debugging-pipe --enable-unsafe-extension-debugging` and sends one command to load the extension. On Windows the pipe handles are passed with `--remote-debugging-io-pipes`.
- It allows autoplay in this window only (`--autoplay-policy=no-user-gesture-required`).
- It writes one line with the result to `%LOCALAPPDATA%\KMOOC-AutoNext\launcher.log`.
- A hidden PowerShell window stays until Chrome closes and holds the pipe. It uses Windows PowerShell 5.1, which is part of Windows, so there is nothing else to install.

To remove it, delete the desktop shortcut and the folder `%LOCALAPPDATA%\KMOOC-AutoNext`.

### Method 4. Userscript (Firefox, Safari)

Firefox keeps only extensions that Mozilla has signed, and this one is not signed. Safari accepts only extensions that come inside an app. In these two browsers the script therefore goes into a userscript manager. The script is `userscript/kmooc-autonext.user.js`, with the same contents as the extension's `content.js`.

**Firefox**

1. Install [Tampermonkey](https://addons.mozilla.org/firefox/addon/tampermonkey/) from the Firefox add-ons site.
2. Open the [script address](https://raw.githubusercontent.com/jongsu-king/kmooc-autonext/main/userscript/kmooc-autonext.user.js). Tampermonkey shows its installation page; click **Install**.
3. Firefox blocks autoplay with sound by default. In the lecture video window, click the icon at the left of the address bar and set autoplay to **Allow Audio and Video**. Without this you may have to click the video once after it has moved on.

**Safari (Mac, iPhone, iPad)**

1. Install [Userscripts](https://apps.apple.com/app/userscripts/id1463298887) from the App Store, turn it on in Safari's extension settings, and allow it on `lms.kmooc.kr`.
2. Open the [script address](https://raw.githubusercontent.com/jongsu-king/kmooc-autonext/main/userscript/kmooc-autonext.user.js) in Safari and install the script with the Userscripts button.
3. On a Mac, set `lms.kmooc.kr` to **Allow All Auto-Play** in **Safari → Settings → Websites → Auto-Play**.

The steps with a script manager and the behaviour on the real site have not been tried. Only an automated test was run, with the same script loaded temporarily into Firefox (see [Tested environments](#tested-environments)).

To try it briefly in Firefox without a manager, open `about:debugging#/runtime/this-firefox`, click **Load Temporary Add-on** and choose `chrome-extension/manifest.json`. It is gone when Firefox closes.

### Using it

1. Log in to K-MOOC and open a lecture video (it opens in a new window).
2. The notice **"자동 다음 영상: 켜짐"** (auto next: on) appears at the top of the video window for 6 seconds. If you see it, the installation worked.
3. When the video ends, **"5초 뒤 다음 영상으로 넘어갑니다"** (moving to the next video in 5 seconds) appears, and 5 seconds later the next video opens and plays.

![Video window with the notice "auto next: on" and the buttons Turn off and Copy diagnostics](docs/mock-start.png)

*The notice of step 2, while the first video (101) of the mock page is playing.*

![Video window after moving on: the number in the title has changed to 102 and the video is playing](docs/mock-next.png)

*After step 3: the countdown has finished and the second video (102) is playing.*

Buttons in the notices:

| Button | What it does |
|---|---|
| **끄기 / 켜기** (Off / On) | Turns the automatic move off or on. Stored in the browser and kept for next time. |
| **취소** (Cancel) | Stops this countdown only. |
| **진단 복사** (Copy diagnostics) | Copies information about the page structure to the clipboard, for reporting a problem. |

### Changing the settings

To change the waiting time, edit `COUNTDOWN_SEC = 5` near the top of `content.js`. Then press the reload button of the extension in `chrome://extensions` (with method 2 or 3, run the install script again).

---

## Mac app

`K-MOOC 자동재생` ("K-MOOC autoplay") is a small Mac app that opens only K-MOOC. It consists of one Swift file (`Sources/main.swift`, AppKit + WKWebView) and one script that is injected into the video window (`Resources/autonext.js`).

### Requirements

- macOS 13.3 or later
- Only for building: Xcode Command Line Tools. If they are missing, install them with `xcode-select --install`.

### Installation

**From the download**: open `KMOOC-AutoNext-macOS.dmg` from [Download](#download). The window shows the `K-MOOC 자동재생` app and a shortcut to the **Applications** folder. Drag the app onto the shortcut. Then eject the disk image in the Finder sidebar (⏏); the dmg file can be deleted.

**Building it yourself**:

```bash
cd mac-app
```

```bash
./build.sh
```

This creates `mac-app/build/K-MOOC 자동재생.app`. Move it to the Applications folder to install it. The build matches the Mac you are using (Apple Silicon or Intel); `ARCHS="arm64 x86_64" ./build.sh` makes an app that runs on both. The signature is an ad-hoc one. An app you built yourself is not a file from the internet, so it opens without a security warning.

To pack the built app into a dmg, run `./make-dmg.sh`. It creates `mac-app/build/KMOOC-AutoNext-macOS.dmg`, and `test/check_dmg.sh` opens that file and checks the app and its signature.

### Using it

1. The app opens the K-MOOC classroom (`lms.kmooc.kr`). Log in. The login is stored in the app and kept for next time.
2. Go to a course and open a video. It opens in a new window of the app.
3. When the video ends, a 5-second countdown runs and the next video opens and plays.

Next time, the app starts at the K-MOOC page you were last on.

The bar at the top of the window has the buttons **뒤로** (Back), **앞으로** (Forward), **새로 고침** (Reload) and **강의실 홈** (Classroom home), and the checkbox **"영상이 끝나면 자동으로 다음 영상 재생"** (play the next video automatically). Menus and shortcuts:

| Menu | Item | Shortcut |
|---|---|---|
| 자동 넘김 (Auto next) | Play the next video automatically (on/off) | ⇧⌘N |
| 자동 넘김 (Auto next) | Show the log file | |
| 보기 (View) | Reload | ⌘R |
| 보기 (View) | Back / Forward | ⌘[ / ⌘] |
| 보기 (View) | Classroom home | ⇧⌘H |
| 보기 (View) | Zoom in / Zoom out / Actual size | ⌘+ / ⌘- / ⌘0 |
| 보기 (View) | Full screen | ⌃⌘F |

### Functions the extension does not have

- **Answers the "continue watching" dialog**: if the video it moved to was partly watched before, K-MOOC asks whether to continue from there. So that playback does not stop while you are away, the app answers "OK" after 10 seconds. It does not do this for videos you open yourself.
- **Keeps the large view**: if you were watching in the player's full screen when it moves on, the app makes the window full screen and lets the player fill it. Esc ends it.
- **Allows autoplay**: videos in the app can play without a click, so the next video is not blocked by a browser policy.
- **Continues while covered**: page timers can slow down when the window is hidden behind others, so the app checks the progress every second.
- **Leaves a proper record on closing**: closing a video window or quitting the app goes through K-MOOC's own close button. The "pause" and "left the page" records are the same as when closing it in Safari.
- **Downloads**: course material you download is saved to the Downloads folder.

### Log file

The app writes one line per action to `~/Library/Logs/KMOOCAutoNext.log` (page opened, video ended, button pressed, playback started and so on). Addresses are reduced to the path and numbers; lecture titles and account information are not written. When the file exceeds 1 MB it is deleted and started again. If the app does not move on, this file shows where it stopped.

### Removing it

Move the app to the Trash. To delete the login and settings as well, also delete:

- `~/Library/WebKit/local.kmooc.autonext`
- `~/Library/Caches/local.kmooc.autonext`
- `~/Library/Preferences/local.kmooc.autonext.plist`
- `~/Library/Logs/KMOOCAutoNext.log`

---

## Windows app

The Windows version of `K-MOOC 자동재생`. It is a window that opens only K-MOOC and draws it with WebView2, the engine of Edge that is part of Windows. It consists of one C# file (`windows-app/Program.cs`, WinForms + WebView2) and uses the `content.js` of the Chrome extension unchanged.

### Requirements

- Windows 10 or 11
- WebView2 Runtime. Part of Windows 11 and of recent Windows 10. If it is missing, the installer asks and then downloads it from Microsoft and installs it. With the portable folder, the app tells you, and you can install the "Evergreen Bootstrapper" from Microsoft's WebView2 download page.
- .NET Framework 4.8. Part of Windows 10 (since the May 2019 update) and 11.

### Installation

**With the installer**: run `KMOOC-AutoNext-Setup.exe` from [Download](#download). Click **다음** (Next) on the first page and then **설치** (Install).

![First page of the Windows installer, in Korean](docs/windows-setup.png)

*First page of the installer, captured during the automated test on Windows.*

What the installer does:

- It puts the program files in `%LOCALAPPDATA%\Programs\KMOOC AutoNext`. It installs only for the current user and does not use administrator rights.
- It creates a **K-MOOC 자동재생** icon in the Start menu. The desktop icon can be turned off during installation.
- It adds the app to **Settings → Apps → Installed apps**, where you can uninstall it.
- If the WebView2 Runtime is missing, it asks and then downloads and installs Microsoft's installer (Evergreen Bootstrapper). If it is present, nothing is downloaded.
- A newer installer installs over the older version. Login and settings are kept. If the app is running, it asks you to close it first.

**Without installing**: download `KMOOC-AutoNext-Windows.zip`, unpack it and run `KMOOCAutoNext.exe`. The other files in the folder (`Microsoft.Web.WebView2.*.dll`, the `runtimes` folder) must stay with it. Use this on a PC where you cannot run an installer.

**Building it yourself**: install the [.NET SDK](https://dotnet.microsoft.com/download) and run `windows-app\build.cmd`. It creates `windows-app\build\KMOOCAutoNext.exe`. To build the installer as well, install [Inno Setup 6](https://jrsoftware.org/isdl.php) and run the following, which creates `windows-app\dist\KMOOC-AutoNext-Setup.exe`.

```powershell
powershell -ExecutionPolicy Bypass -File windows-app\installer\build.ps1
```

### Using it

1. The app opens the K-MOOC classroom (`lms.kmooc.kr`). Log in. The login is stored in the app and kept for next time.
2. Go to a course and open a video. It opens in a new window of the app.
3. When the video ends, a 5-second countdown runs and the next video opens and plays.

Next time, the app starts at the K-MOOC page you were last on.

The bar at the top of the window has the buttons **←** (Back), **→** (Forward), **새로 고침** (Reload), **강의실 홈** (Classroom home) and **기록 파일** (Log file), and the checkbox **"영상이 끝나면 자동으로 다음 영상 재생"** (play the next video automatically). The video window shows the same notices as the Chrome extension (Off / On, Cancel, Copy diagnostics). The checkbox and the Off / On button in the notice follow each other.

### Functions the extension does not have

- **Answers the "continue watching" dialog**: if the video it moved to was partly watched before, K-MOOC asks whether to continue from there. So that playback does not stop while you are away, the app answers "OK" after 10 seconds. It does not do this for videos you open yourself.
- **Allows autoplay**: videos in the app can play without a click.
- **Leaves a proper record on closing**: closing a video window or quitting the app goes through K-MOOC's own close button.

The Windows app does not have the Mac app's "keeps the large view". If it moves on while you watch in full screen, full screen ends.

### Log file

The app writes one line per action to `%LOCALAPPDATA%\KMOOC-AutoNext\app\app.log` (page opened, video ended, button pressed, playback started and so on). The **기록 파일** (Log file) button in the top bar opens it. Addresses are reduced to the path and numbers; lecture titles and account information are not written. When the file exceeds 1 MB it is deleted and started again.

### Removing it

- **If you used the installer**: find **K-MOOC 자동재생** in **Settings → Apps → Installed apps** and choose **Uninstall**. It asks whether to delete the login and settings as well. With **아니요** (No) they stay, and you are still logged in after reinstalling.
- **If you used the portable folder**: delete the unpacked folder.

Login and settings are in `%LOCALAPPDATA%\KMOOC-AutoNext\app`. Delete this folder to remove them by hand.

---

## Linux app

The Linux version of `K-MOOC 자동재생`. It draws its window with Electron (the same engine as Chrome) and uses the auto-next script of the Mac app (`mac-app/Resources/autonext.js`) unchanged.

### Installation

**Ubuntu, Debian, Linux Mint and relatives**: download `KMOOC-AutoNext-Linux-amd64.deb` and double-click it, or run this in the folder you saved it to:

```bash
sudo apt install ./KMOOC-AutoNext-Linux-amd64.deb
```

**K-MOOC 자동재생** (K-MOOC AutoNext on an English desktop) appears in the list of programs. In a terminal the command is `kmooc-autonext`.

**Other distributions**: download the AppImage, make it executable and open it.

```bash
chmod +x KMOOC-AutoNext-Linux-x86_64.AppImage && ./KMOOC-AutoNext-Linux-x86_64.AppImage
```

The AppImage needs FUSE 2 (`libfuse2`). On Ubuntu 23.10 and later, a security setting may keep Electron apps in AppImage form from opening; use the deb there. The deb contains the security setting it needs (an AppArmor profile).

**Building it yourself**: needs Node.js 22 or later. The deb and the AppImage are created in `linux-app/dist/`.

```bash
cd linux-app && npm ci && npm run dist
```

### Using it

It works like the [Mac app](#mac-app). Open the app, log in, and open a video in your course; it opens in a new window. Turn the function on and off in the menu **자동 넘김 → 영상이 끝나면 자동으로 다음 영상 재생** (Auto next → Play the next video when a video ends), or with Ctrl+Shift+N. The automatic answer to the "continue watching" dialog, keeping the large view (Esc ends it), running while the window is covered, and leaving records when closing are the same too.

### Removing it

Run `sudo apt remove kmooc-autonext`, or delete the AppImage file. Login, settings and log are in the folder `~/.config/kmooc-autonext`.

---

## Android app

For phones and tablets with Android 8.0 or later. It draws pages with Android's WebView and uses the auto-next script of the Mac app unchanged. The only permission it asks for is internet access.

### Installation

1. Open the [release page](https://github.com/jongsu-king/kmooc-autonext/releases/latest) in the browser on your phone and download `KMOOC-AutoNext-Android.apk`.
2. Open the downloaded file. If a notice about unknown apps appears, tap **Settings**, allow that browser to install apps, and go back.
3. Tap **Install**. Play Protect may say that it does not know this app. That is because it is not on Google Play.

New versions do not install by themselves. Download the new APK and open it; it installs over the old one and keeps your login and settings. The APKs in the releases are always signed with the same key. The SHA-256 fingerprint of its certificate is `8C:31:4C:83:86:A6:9A:3B:6D:C1:94:20:93:0C:1C:EF:87:E1:C1:47:9A:5D:8C:A5:B6:59:29:4E:47:20:8C:06`.

### Using it

1. Open the app and log in to K-MOOC. The login is kept in the app.
2. Go into your course, open a video and play it. To return to the course, press **←** or the phone's back button.
3. When the video ends, it counts down 5 seconds, opens the next video and plays it.

The **자동 넘김** (Auto next) switch in the top bar turns the function on and off. The **⋮** menu has 강의실 홈 (course home), 새로 고침 (reload), 앞으로 (forward) and 기록 보기 (show log). The screen does not turn off by itself while a video is playing. **If you turn the screen off or switch to another app, the video stops.** Come back and press play to go on.

If it moves on while you are in the player's full screen, the next video continues filling the app screen. The **작은 화면으로** (Smaller) button ends that.

### Building it yourself

Needs JDK 17 or later, the Android SDK and Gradle. It creates `android-app/app/build/outputs/apk/debug/app-debug.apk`.

```bash
cd android-app && gradle assembleDebug
```

---

## iPhone and iPad app

For iOS and iPadOS 16 or later. It is one Swift file (`ios-app/Sources/App.swift`, UIKit + WKWebView) and uses the auto-next script of the Mac app unchanged.

### Installation

The app is not on the App Store, so you have to sign it with your own Apple account. An app signed with a free account stops opening after 7 days and has to be signed again. The login in the app stays.

**With a Mac and Xcode**

1. Download the repository and open `ios-app/KMOOCAutoNext.xcodeproj` in Xcode.
2. In **Signing & Capabilities**, choose your account as **Team**. If Xcode says that the bundle ID is taken, add some letters to the end of `io.github.jongsuking.kmoocautonext`.
3. Connect the iPhone, choose it at the top, and press Run (▶). On the device you may have to turn on **Settings → Privacy & Security → Developer Mode** and trust your account in **Settings → General → VPN & Device Management**.

**With the IPA file**: open `KMOOC-AutoNext-iOS-unsigned.ipa` with [AltStore](https://altstore.io) or [Sideloadly](https://sideloadly.io). They sign it with your Apple account and install it. These are programs made by others, so decide for yourself before you enter your account.

The app has not been installed on a real iPhone or iPad. It was checked only in the simulator (see [Tested environments](#tested-environments)).

### Using it

1. Open the app and log in to K-MOOC. The login is kept in the app.
2. Go into your course, open a video and play it. **닫기** (Close) returns to the course.
3. When the video ends, it counts down 5 seconds, opens the next video and plays it.

The button at the top right opens a menu with 영상이 끝나면 다음 영상 재생 (play the next video when a video ends; on/off), 새로 고침 (reload) and 기록 보기 (show log). When you turn the device sideways, the top bar hides and the video window uses the whole screen. The screen does not turn off by itself while a video is playing. **If you turn the screen off or switch to another app, the video stops.**

If it moves on while you are in the player's full screen, the next video continues filling the app screen. The **작은 화면으로** (Smaller) button ends that.

---

## How it works

The K-MOOC classroom is an LMS based on Moodle, and its video player is video.js. The address of a video window is `https://lms.kmooc.kr/mod/vod/viewer.php?id=<number>`. The following was found in the publicly served player script and in a real video window.

**What the K-MOOC player does by itself**

- The script of the video window calls a function `progress(...)` with 24 arguments. Three of them concern the next video: `nextplaybutton` (whether to show the button), `nextplaydelay` (seconds until it moves on by itself) and `nextvodurl` (address of the next video).
- When the video ends (`ended`), the player adds the `#next-video-btn` button ("다음 영상보기") if `nextplaybutton` is not 0 and `nextvodurl` is set.
- If `nextplaydelay` is not 0, the player counts down and moves on by itself. If it is 0, it shows the button and waits. In the course that was checked it was 0.
- After a click on the button, the same window goes to the next video 0.5 seconds later.
- When you reopen a partly watched video, a `confirm()` dialog asks whether to continue from there.

**What this tool does**

```mermaid
flowchart TD
  A["Video has played to the end"] --> B{"Is auto next on?"}
  B -->|no| Z["Do nothing"]
  B -->|yes| C{"Does the next-video button<br/>appear within 2 s?"}
  C -->|yes, with a number| D["The player is counting down itself:<br/>leave it alone"]
  C -->|yes| E["5-second countdown"]
  C -->|no| F["Look for the next address<br/>① nextvodurl in the progress call<br/>② list in the video window (extension only)<br/>③ order of videos on the course page"]
  F -->|found| E
  F -->|not found| G["Show 'not found' and stop"]
  E --> H{"Cancelled, or video<br/>played again?"}
  H -->|yes| I["Stay on this video"]
  H -->|no| J["Press the button or go to the address"]
  J --> K["Start playback on the new page"]
```

1. It waits for the `ended` event of the video. For lectures that use YouTube videos it also watches the player's `vjs-ended` mark.
2. It waits up to 2 seconds for the "다음 영상보기" button to appear.
3. If the button is there, it presses it after a 5-second countdown. A number in the button means that the player is counting down itself, so it leaves the button alone.
4. If there is no button, it looks for the next video in this order and goes to its address:
   1. `nextvodurl` in the page's `progress(...)` call
   2. video links in the list of the video window (extension only)
   3. the order of videos on the course page (activities that are not videos are skipped)
5. On the new page it finds the mark "just moved here automatically" (valid for 60 seconds) and presses play. If the browser blocks this, it only shows a notice asking you to click the video once.
6. If it cannot find a next video (for example at the last video of a week), it says "다음 영상을 찾지 못했습니다" (next video not found) and stops.

**When autoplay is blocked**

Chrome does not let a page play video with sound if the user has never clicked on it. Once you press play on the first video, the pages reached from there within the same site may continue playing. Firefox and Safari have similar limits, so it is best to allow autoplay for the site in their settings (method 4). The separate Chrome window (methods 2 and 3) and the apps allow autoplay from the start, so they do not have this problem.

## Privacy and security

- The extension asks for no permissions. It runs only in the video window of `lms.kmooc.kr`.
- It makes only one kind of network request: when it cannot find the next video, it reads the course page of the same site (`/course/view.php`) once. It sends nothing to any other server.
- It stores only the on/off setting and the "just moved here automatically" mark, and only inside the browser.
- **진단 복사** (Copy diagnostics) puts the path and number of the address, the player state, the next-video settings, the addresses of list links (at most 15) and the browser type on the clipboard. It does not include lecture titles, names or cookies. Nothing leaves your computer until you paste it somewhere.
- The login of the apps is kept only in the storage of that app. The log file contains only paths and numbers of addresses, and it is not sent anywhere.
- The Android app has only the internet permission. The iPhone and iPad app asks for the camera, microphone and photos only when you take a picture or video to hand in with an assignment, or save a downloaded picture to Photos.
- Userscript managers (Tampermonkey, Userscripts) are programs made by others. When a manager looks for a new version, it contacts this repository's script address (`raw.githubusercontent.com`).
- The Windows installer does not use administrator rights and does not touch system folders or other users' settings. It connects to the internet in one case only: if the WebView2 Runtime is missing, it asks and then downloads its installer from Microsoft.
- The separate Chrome window (methods 2 and 3) starts Chrome with a debugging channel. The channel is a pipe that only the launcher and that Chrome use; no network port is opened.

## Tested environments

- **Browser extension**: 2026-12-01, macOS, Chrome 158, separate Chrome window (method 2). In a real K-MOOC course, it advanced through two videos in a row, and they played with sound. On the mock site, three in a row and "no next video" were checked. This was done with 0.1.1; 0.2.0 was checked again on the mock site.
- **Mac app**: 2026-12-01, macOS (Apple Silicon). In a real K-MOOC course, several videos in a row played and the progress was recorded. The mock-server test (`mac-app/test/`) checked five videos in a row, the automatic answer to the "continue watching" dialog, keeping the large view, turning the function off, and closing the window.
- Only one course was checked. Player settings may differ from course to course.
- **Separate Chrome window for Windows (method 3)**: 2026-12-01, Windows Server 2025 on GitHub Actions, Chrome 158. Checked: installation, creating the desktop shortcut, loading the extension into Chrome, starting the window a second time, and the script ending when Chrome closes. Not checked with a real K-MOOC lecture (the extension it loads is the same file that was checked on macOS).
- **Windows app**: 2026-12-01, same environment (WebView2 Runtime 157). Five videos in a row on the mock server: "다음 영상보기" button, automatic answer to the "continue watching" dialog, next address inside the page, search in the course list (skipping a quiz), and stopping at the last video. Not yet checked with a real K-MOOC lecture or on a Windows 10/11 PC in everyday use.
- **Windows installer**: 2026-12-02, Windows Server 2025 on GitHub Actions, built with Inno Setup 6.7.1. Installed silently (`/VERYSILENT`), with these checks: program files, Start menu and desktop icons, name and version in the list of installed apps, the path that downloads the WebView2 Runtime installer from Microsoft and runs it (forced with a test switch), five videos in a row with the installed app, installing over an existing version, uninstall refusing while the app is running, and files, icons and list entry gone after uninstalling while the login folder stays. Not checked: a person clicking through the installer to the end (only that its pages appear in Korean), a PC that really has no WebView2 Runtime, answering **예** (Yes) to deleting the login on uninstall, and a Windows 10/11 PC in everyday use.
- **Mac disk image**: 2026-12-02, macOS 27 (Apple Silicon) and macOS 26 on GitHub Actions. Checked that the image contains the app and the Applications shortcut, and that the app copied out of it has an intact signature and the same contents as the build. Dragging it in a Finder window was not tried.

New checks for v1.2.0 (all lecture videos were those of the mock server, not the real K-MOOC):

- **What every test covers**: five videos in a row ("다음 영상보기" button, next address inside the page, search in the course list with a quiz skipped); playing a finished video once more, which waits and moves on after it ends again; not restarting a video that was resumed close to its end; stopping at the last video. For the apps, also answering the "continue watching" dialog after 10 seconds.
- **Linux app**: 2026-12-22, Ubuntu 24.04 (x64 and ARM) on GitHub Actions with a virtual display. The app installed from the deb and the app taken out of the AppImage were tested separately, including keeping the large view and using the site's close button on exit. The AppImage was unpacked and run without the sandbox (`--no-sandbox`); the file itself was not run directly.
- **Android app**: 2026-12-22, emulators (Pixel 6) on GitHub Actions with Android 10 (WebView 74) and 16 (WebView 133). Also checked: keeping the large view, leaving it and closing the video window with the back button, and the course page reloading afterwards. The five-video test used the debug build; for the released APK, the signature was checked and that it installs and opens (with the network off).
- **iPhone and iPad app**: 2026-12-22, iPhone 17 Pro and iPad Air simulators (iOS 26.4), and an iPhone simulator on GitHub Actions. On the iPhone, opening a video, turning the function off, landscape and closing were also checked by hand, and the login page of the real K-MOOC was seen to open (without logging in). The IPA was only built, not installed on a device.
- **Browser extension 0.3.0**: 2026-12-22, headless Chrome 158 (Ubuntu) and 159 (macOS), Edge 158 (Ubuntu), Firefox 161 (Ubuntu). It was loaded by command into a temporary profile. The test tool answered the "continue watching" dialog in place of a person, and autoplay was allowed.
- **Mac app 1.2.0**: 2026-12-22, macOS 27 (Apple Silicon).
- **Windows app 1.2.0 and installer**: 2026-12-22, Windows Server 2025 on GitHub Actions. The app and installer tests described above were run again with the new version.
- The GitHub Actions tests above run again at every push (`.github/workflows/build.yml`).
- Not tested: logging in to the real K-MOOC and watching a real lecture in the new apps, real Android, iPhone and iPad devices, a Linux desktop in everyday use, Naver Whale, Safari, the steps with a userscript manager, the installation steps of method 1 for the extension, running on an Intel Mac (only built), and lectures that use YouTube videos.

### Opening the mock page yourself

The mock server is a small web server that imitates the behaviour of the K-MOOC video window. It does not contact the real site (the player, video.js, is loaded from cdnjs). The `docs/mock-*.png` pictures on this page were taken from its pages.

```bash
python3 mac-app/test/mock_server.py 8811 windows-app/test/silent.m4a
```

Open `http://127.0.0.1:8811/mod/vod/viewer.php?id=101&autoplay=1` for the first video. The extension runs only on `lms.kmooc.kr`, so for the pictures a copy was used with `http://127.0.0.1/mod/vod/*` added to `matches` in `manifest.json`. Below is part of the server's log from that run. Videos 101 and 102 move on through the button, 103 through the address inside the page, and 104 through the order on the course page. The current mock server does two more things: 101 is played once more after it ends, and 102 is resumed close to its end.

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

### Running the Mac app test

Continuous playback can be tested with the mock server, without connecting to the real site. Build first, then run:

```bash
cd mac-app && ./build.sh && test/run_test.sh /tmp/kmooc-test
```

The results are in `app.log` (app) and `server.log` (mock server) in the folder you give. The test uses `python3` and macOS's `afconvert`. Lines written during the test are also appended to the normal log file (`~/Library/Logs/KMOOCAutoNext.log`).

### Running the Linux, Android, iPhone and extension tests

They all use the same mock server and do not connect to the real K-MOOC. Results and logs are left in the folder you give.

Linux app (runs the source directly; without a display, wrap it in `xvfb-run`):

```bash
cd linux-app && npm ci && test/run_test.sh /tmp/kmooc-linux
```

Android app (start an emulator or connect a device first; the test app is installed next to the one you use):

```bash
cd android-app && gradle assembleDebug && test/run_test.sh /tmp/kmooc-android
```

iPhone app (start a simulator first):

```bash
cd ios-app && ./build.sh sim && test/run_test.sh /tmp/kmooc-ios
```

Extension (starts a headless Chrome with a temporary profile; for `firefox` instead of `chrome` you need `geckodriver`):

```bash
python3 chrome-extension/test/run_test.py chrome /tmp/kmooc-extension
```

### Running the Windows tests

Run these in PowerShell on Windows. None of them connects to the real K-MOOC.

```powershell
powershell -ExecutionPolicy Bypass -File chrome-windows-launcher\test\run_test.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File windows-app\test\run_test.ps1
```

```powershell
powershell -ExecutionPolicy Bypass -File windows-app\installer\test\run_test.ps1
```

The first tests the scripts for the separate Chrome window with a headless Chrome (it creates a shortcut on the desktop). The second tests the Windows app with the mock server. Build it first with `windows-app\build.cmd`; `python` is needed. The mock server is the one of the Mac app (`mac-app/test/mock_server.py`).

The third tests the installer. It **really installs and uninstalls the program**, so it stops without doing anything on a PC where the app is already installed. It opens the installer pages and saves pictures of them in the result folder (without clicking Install), then installs silently, checks the files, the Start menu and desktop icons and the list of installed apps, runs the second test again with the installed app, installs over it, tries to uninstall while the app is running (which must stop), and uninstalls. Build the installer first with `windows-app\installer\build.ps1`.

## Limits

- It works only for lectures whose video window address starts with `lms.kmooc.kr/mod/vod/`.
- Only one course was checked on the real K-MOOC site, and only on macOS. On Windows, Linux, Android, iPhone and iPad nothing was checked with a real lecture. Details are in [Tested environments](#tested-environments).
- Activities that are not videos (quizzes, assignments, discussions) are skipped, not done for you. You have to do them yourself.
- It may stop working if K-MOOC changes its player.
- The released apps and the installer have no signature registered with Apple or Microsoft, so a warning appears on first launch. The iPhone and iPad app has to be signed by you before it can be installed.
- On phones, the screen has to stay on with the app in front for it to go on.
- The apps and the extension do not update by themselves (a userscript manager does look for new versions).
- Screens and notices are in Korean only.

## Troubleshooting

**The notice "자동 다음 영상: 켜짐" does not appear.**
The extension is not installed or is turned off. Check in `chrome://extensions` that it is on and that Developer mode is on. With the separate Chrome window, check that `launcher.log` contains `"result"` (macOS: `~/Library/Application Support/K-MOOC AutoNext/`, Windows: `%LOCALAPPDATA%\KMOOC-AutoNext\`). Lectures whose video window address does not start with `lms.kmooc.kr/mod/vod/` are not supported.

**The video ended but nothing happens.**
Check that the function is not turned off in the notice. If "다음 영상을 찾지 못했습니다" (next video not found) appeared, this is the last video of the week, or the course settings differ from the one that was checked. Press **진단 복사** (Copy diagnostics) and paste the result into an issue.

![Video window with the notice that the next video was not found, asking to choose one from the list, and a Copy diagnostics button](docs/mock-end.png)

*The notice at the last video (mock page): "Next video not found. Please choose one from the list."*

**It moved on but playback does not start.**
If the notice says that the browser blocked autoplay, click the video once. After that it continues. If the "continue watching" dialog is open, you have to press OK (the apps do it for you after 10 seconds).

**Full screen ends.**
In Chrome, full screen ends when the page changes. This is a limit of the browser that an extension cannot avoid. The Mac and Linux apps continue in a full-screen window, and the Android, iPhone and iPad apps continue filling the app screen.

**Logging in with a Google account does not work in an app.**
Google sometimes blocks logins from web pages shown inside apps. In the Mac app a login once ended on an error page, and it may be blocked in the Android, iPhone and iPad apps too. Use another way to log in, or use the browser forms (extension, userscript).

**On Linux the AppImage does not open.**
Run it in a terminal to see the error. If it says that `libfuse.so.2` is missing, install the `libfuse2` package of your distribution. If the error mentions `sandbox`, use the deb.

**Android says "App not installed".**
If the same app signed with another key is already there, for example one you built yourself, a new one cannot be installed over it. Remove that app first and install again (this also removes the login kept in the app).

**The iPhone or iPad app stops opening after a few days.**
A signature from a free Apple account ends after 7 days. Sign it again the way you installed it.

**The Windows app says it cannot find the WebView2 Runtime.**
Run the installer (`KMOOC-AutoNext-Setup.exe`) again; it downloads and installs the runtime. To do it by hand, install the "Evergreen Bootstrapper" from Microsoft's WebView2 download page and start the app again.

**Installing or uninstalling on Windows stops because the app is running.**
Close all windows of the app and press **확인** (OK). Installing and uninstalling continue only when the app is closed.

**The Windows app does not move on to the next video.**
Press **기록 파일** (Log file) in the top bar. "뷰어 준비" (viewer ready) should be there from when the video window opened, and "영상 끝" (video ended) from when the video ended. Say in an issue how far it got.

**Progress does not seem to be recorded.**
This tool does not touch progress records. Check on K-MOOC's learning status page whether the video was played to the end.

## Reporting a problem

Open an [issue](https://github.com/jongsu-king/kmooc-autonext/issues) with the form you use (extension, userscript, or the Windows, Mac, Linux, Android or iPhone app), its version, your operating system, and where it stopped. For the extension and the Windows app, add the text from **진단 복사** (Copy diagnostics); for the apps, add the relevant lines of the log file. Read through the text once before you post it.

## Repository layout

```
chrome-extension/          browser extension (Chrome, Edge, Whale, Firefox)
  manifest.json            Manifest V3, one content script, no permissions
  content.js               auto-next script (the Windows app uses this file too)
  test/run_test.py         continuous playback test with a real headless browser and the mock server
userscript/                userscript
  kmooc-autonext.user.js   same contents as content.js, placed here so it can be installed by address
  sync.sh                  brings it in line after content.js changes (--check only compares)
chrome-mac-launcher/       separate Chrome window for macOS
  install.sh               copies the files and makes the launcher icon (.app)
  launch.zsh               starts Chrome with its own profile and loads the extension
chrome-windows-launcher/   separate Chrome window for Windows
  install.cmd              runs install.ps1 on double click
  install.ps1              copies the files and makes the desktop shortcut
  launch.ps1               starts Chrome with its own profile and loads the extension
  test/run_test.ps1        tests the scripts above on real Windows
mac-app/                   Mac app "K-MOOC 자동재생"
  Sources/main.swift       the app (AppKit + WKWebView)
  Resources/autonext.js    auto-next script injected into the video window (the Linux, Android and iPhone apps use this file too)
  Resources/Info.plist     app information
  Resources/AppIcon.icns   app icon
  build.sh                 build script → build/K-MOOC 자동재생.app
  make-dmg.sh              makes the disk image → build/KMOOC-AutoNext-macOS.dmg
  test/mock_server.py      test server that imitates the K-MOOC video window
  test/run_test.sh         continuous playback test with the mock server
  test/check_server_log.py checks in the mock server's log that five videos played in order
  test/check_dmg.sh        opens the disk image and checks the app and signature
windows-app/               Windows app "K-MOOC 자동재생"
  Program.cs               the app (WinForms + WebView2)
  KMOOCAutoNext.csproj     project file (.NET Framework 4.8)
  app.manifest, app.ico    app information and icon
  build.cmd                build script → build\KMOOCAutoNext.exe
  test/run_test.ps1        continuous playback test with the mock server
  test/silent.m4a          silent audio for the tests
  installer/KMOOCAutoNext.iss   installer script (Inno Setup)
  installer/build.ps1      builds the installer → dist\KMOOC-AutoNext-Setup.exe
  installer/test/run_test.ps1   tests install, installed app, reinstall and uninstall
linux-app/                 Linux app "K-MOOC 자동재생"
  main.js                  the app (Electron)
  preload.js, confirm.html the part between page and app, and the confirmation window
  package.json             build settings (deb, AppImage)
  test/run_test.sh         continuous playback test with the mock server
android-app/               Android app "K-MOOC 자동재생"
  app/src/main/java/…/MainActivity.java   the app (WebView)
  app/build.gradle         build settings
  test/run_test.sh         continuous playback test on an emulator or device with the mock server
ios-app/                   iPhone and iPad app "K-MOOC 자동재생"
  Sources/App.swift        the app (UIKit + WKWebView)
  KMOOCAutoNext.xcodeproj  Xcode project
  build.sh                 build script → build/KMOOC-AutoNext-iOS-unsigned.ipa
  test/run_test.sh         continuous playback test in the simulator with the mock server
docs/windows-setup.png     installer page shown in this README (taken during the automated test)
docs/mock-*.png            video window pictures shown in this README (taken from the mock server)
.github/workflows/build.yml  builds and tests on every platform at every push, releases on a tag
```

## Changes

- **2026-12-01**: Chrome extension 0.1.1, launcher for a separate Chrome window on macOS, Mac app 1.0.0.
- **2026-12-01**: launcher for a separate Chrome window on Windows.
- **2026-12-01 (v1.0.0)**: Windows app 1.0.0. Chrome extension 0.2.0 (adds the part that talks to the apps; behaviour as an extension is unchanged). Starting the separate Chrome window twice no longer loses the earlier lines of the log. The Mac app is built for Apple Silicon and Intel. Automated tests on real Windows and releases added.
- **2026-12-02 (v1.1.0)**: Windows installer (`KMOOC-AutoNext-Setup.exe`). The Mac app is distributed as a disk image (`KMOOC-AutoNext-macOS.dmg`) instead of a zip. The Windows app sets a mark by which the installer and uninstaller recognise that it is running. Install, uninstall and disk image checks added to the automated tests. The apps behave the same as 1.0.0.
- **2026-12-22 (v1.2.0)**: Linux app (deb, AppImage), Android app (APK), iPhone and iPad app (unsigned IPA). Browser extension 0.3.0: also runs in Firefox, and notices are no longer cut off on narrow screens. A userscript that can be installed directly in Firefox and Safari. The extension as a zip and a list of SHA-256 values in the release. Automated tests for Linux (x64, ARM), Android, iOS, and Chrome, Edge and Firefox. Two fixes in all forms: when a resumed video ended within about two seconds, it was played again from the start; after watching a finished video once more, the extension and the Windows app could not find the next video.

## License

[MIT](LICENSE)

This is an unofficial tool with no connection to K-MOOC. It may stop working if K-MOOC changes its player. Check and follow the rules of each course yourself.
