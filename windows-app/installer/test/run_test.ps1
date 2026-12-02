# 설치 프로그램을 실제로 돌려 본다: 설치 → 설치된 앱으로 연속 재생 시험 → 덮어 설치 → 제거.
#
# 사용: powershell -ExecutionPolicy Bypass -File windows-app\installer\test\run_test.ps1 [-SetupFile 설치파일] [-Out 결과폴더]
# 먼저 windows-app\build.cmd와 windows-app\installer\build.ps1로 설치 파일을 만들어 둔다. python이 있어야 한다.
#
# 주의: 이 PC에 프로그램을 실제로 설치했다가 지운다. 이미 설치해서 쓰고 있는 PC에서는 돌지 않고 멈춘다.
# 실제 K-MOOC에는 접속하지 않는다. WebView2 런타임 설치 파일은 Microsoft에서 한 번 내려받는다.
#
# 이 파일은 UTF-8(BOM 있음)으로 저장해야 한글이 깨지지 않는다.
param(
    [string]$SetupFile = '',
    [string]$Out = (Join-Path $env:TEMP 'kmooc-autonext-installer-test')
)

$ErrorActionPreference = 'Stop'

$here   = $PSScriptRoot
$appDir = Split-Path -Parent (Split-Path -Parent $here)
if (-not $SetupFile) { $SetupFile = Join-Path $appDir 'dist\KMOOC-AutoNext-Setup.exe' }

$appName     = 'K-MOOC 자동재생'
$installDir  = Join-Path $env:LOCALAPPDATA 'Programs\KMOOC AutoNext'
$installed   = Join-Path $installDir 'KMOOCAutoNext.exe'
$uninstaller = Join-Path $installDir 'unins000.exe'
$startLink   = Join-Path ([Environment]::GetFolderPath('Programs')) "$appName.lnk"
$desktopLink = Join-Path ([Environment]::GetFolderPath('Desktop')) "$appName.lnk"
$registryKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\{19715463-64F5-4052-B3CF-BD0018B48E90}_is1'
$dataDir     = Join-Path $env:LOCALAPPDATA 'KMOOC-AutoNext\app'
$script:failed = $false

function Check([bool]$ok, [string]$what) {
    if ($ok) { Write-Host "PASS  $what" } else { Write-Host "FAIL  $what"; $script:failed = $true }
}

# 설치 프로그램을 조용히 돌리고 종료 코드를 돌려준다.
function Invoke-Setup([string]$logPath, [bool]$forceWebView2) {
    if ($forceWebView2) { $env:KMOOC_SETUP_FORCE_WEBVIEW2 = '1' }
    try {
        $process = Start-Process -FilePath $SetupFile -PassThru -ArgumentList @(
            '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', ('/LOG="{0}"' -f $logPath))
        $null = $process.Handle   # 이렇게 해 두어야 끝난 뒤 종료 코드를 읽을 수 있다
        if (-not $process.WaitForExit(600000)) {
            Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
            return -1
        }
        return $process.ExitCode
    } finally {
        Remove-Item Env:\KMOOC_SETUP_FORCE_WEBVIEW2 -ErrorAction SilentlyContinue
    }
}

# 바로 가기가 가리키는 파일. 한글 이름은 WScript.Shell이 못 읽는 경우가 있어서 영문 이름으로 복사해 읽는다.
function Get-LinkTarget([string]$linkPath) {
    if (-not (Test-Path -LiteralPath $linkPath)) { return '' }
    $copy = Join-Path $Out 'link-copy.lnk'
    Copy-Item -LiteralPath $linkPath -Destination $copy -Force
    $shell = New-Object -ComObject WScript.Shell
    return [string]$shell.CreateShortcut($copy).TargetPath
}

function Read-Text([string]$path) {
    if (Test-Path -LiteralPath $path) { return [string](Get-Content -LiteralPath $path -Raw -Encoding UTF8) }
    return ''
}

if (-not (Test-Path -LiteralPath $SetupFile)) {
    Write-Host "Build the installer first (windows-app\installer\build.ps1). Not found: $SetupFile"
    exit 1
}
if ((Test-Path -LiteralPath $installed) -or (Test-Path -LiteralPath $registryKey)) {
    Write-Host 'The app is already installed on this PC. This test installs and then removes it, so it will not run here.'
    exit 1
}

$SetupFile = (Resolve-Path -LiteralPath $SetupFile).Path
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$Out = (Resolve-Path -LiteralPath $Out).Path
$setupLog     = Join-Path $Out 'setup.log'
$setupAgain   = Join-Path $Out 'setup-again.log'
$uninstallLog = Join-Path $Out 'uninstall.log'
foreach ($old in @($setupLog, $setupAgain, $uninstallLog)) {
    if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old }
}

$setupInfo = (Get-Item -LiteralPath $SetupFile)
Write-Host ("Installer: {0} ({1:N0} bytes, version {2})" -f $setupInfo.Name, $setupInfo.Length, $setupInfo.VersionInfo.FileVersion)

# ---- 1. 설치 (WebView2 런타임을 내려받아 설치하는 길도 같이 지나가 본다) ----
Write-Host ''
Write-Host '== install =='
$code = Invoke-Setup $setupLog $true
$setupText = Read-Text $setupLog
Check ($code -eq 0) "installer finished with exit code 0 (got $code)"
Check (Test-Path -LiteralPath $installed) 'installed: KMOOCAutoNext.exe'
Check (Test-Path -LiteralPath (Join-Path $installDir 'Microsoft.Web.WebView2.Core.dll')) 'installed: WebView2 library'
Check (Test-Path -LiteralPath (Join-Path $installDir 'runtimes\win-x64\native\WebView2Loader.dll')) 'installed: WebView2 loader (x64)'
Check (Test-Path -LiteralPath $uninstaller) 'installed: uninstaller'
Check ((Get-LinkTarget $startLink) -eq $installed) 'Start menu shortcut points to the installed app'
Check ((Get-LinkTarget $desktopLink) -eq $installed) 'desktop shortcut points to the installed app'

$version = ''
if (Test-Path -LiteralPath $installed) {
    $info = (Get-Item -LiteralPath $installed).VersionInfo
    $version = '{0}.{1}.{2}' -f $info.FileMajorPart, $info.FileMinorPart, $info.FileBuildPart
}
$entry = Get-ItemProperty -LiteralPath $registryKey -ErrorAction SilentlyContinue
Check ($entry -and $entry.DisplayName -eq $appName) 'listed in Windows "installed apps" under its name'
Check ($entry -and $version -and $entry.DisplayVersion -eq $version) "listed version matches the app ($version)"
Check ($setupText -match 'WebView2: bootstrapper downloaded') 'WebView2 runtime installer was downloaded from Microsoft'
Check ($setupText -match 'WebView2: runtime is installed') 'WebView2 runtime is present after the install'
$setupText -split "`r?`n" | Where-Object { $_ -match 'WebView2:' } | ForEach-Object { Write-Host "  $_" }

# ---- 2. 설치된 앱으로 연속 재생 시험 ----
Write-Host ''
Write-Host '== installed app =='
if (Test-Path -LiteralPath $installed) {
    & (Join-Path $appDir 'test\run_test.ps1') -Out (Join-Path $Out 'installed-app') -AppExe $installed
    Check ($LASTEXITCODE -eq 0) 'the installed app passed the playback test'
} else {
    Check $false 'the installed app passed the playback test'
}

# ---- 3. 덮어 설치 (새 버전을 깔 때와 같은 길) ----
Write-Host ''
Write-Host '== install again over the existing copy =='
$code = Invoke-Setup $setupAgain $false
Check ($code -eq 0) "installer finished with exit code 0 (got $code)"
Check ((Read-Text $setupAgain) -match 'WebView2: runtime found') 'WebView2 runtime was found, nothing downloaded'
Check (Test-Path -LiteralPath $installed) 'the app is still installed'

# ---- 4. 제거 ----
Write-Host ''
Write-Host '== uninstall =='
# 조용히 제거할 때 로그인 정보와 설정이 남는지 보려고 표시 파일을 둔다.
$createdData = -not (Test-Path -LiteralPath $dataDir)
$marker = Join-Path $dataDir 'installer-test-marker.txt'
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
Set-Content -LiteralPath $marker -Value 'test' -Encoding ASCII

if (Test-Path -LiteralPath $uninstaller) {
    $process = Start-Process -FilePath $uninstaller -PassThru -ArgumentList @(
        '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', ('/LOG="{0}"' -f $uninstallLog))
    $null = $process.Handle
    [void]$process.WaitForExit(120000)
    # 제거 프로그램은 임시 폴더로 옮겨 가서 일하므로, 폴더가 없어질 때까지 조금 더 기다린다.
    $deadline = (Get-Date).AddSeconds(120)
    while ((Get-Date) -lt $deadline -and (Test-Path -LiteralPath $installDir)) { Start-Sleep -Seconds 1 }
}
Check (-not (Test-Path -LiteralPath $installDir)) 'install folder is gone'
Check (-not (Test-Path -LiteralPath $startLink)) 'Start menu shortcut is gone'
Check (-not (Test-Path -LiteralPath $desktopLink)) 'desktop shortcut is gone'
Check (-not (Test-Path -LiteralPath $registryKey)) 'no longer listed in Windows "installed apps"'
Check (Test-Path -LiteralPath $marker) 'login data and settings were kept (silent uninstall)'

if (Test-Path -LiteralPath $marker) { Remove-Item -LiteralPath $marker }
if ($createdData -and (Test-Path -LiteralPath $dataDir)) { Remove-Item -LiteralPath $dataDir -Recurse -Force }

Write-Host ''
if ($script:failed) {
    Write-Host 'RESULT: FAILED'
    exit 1
}
Write-Host 'RESULT: ALL PASSED'
exit 0
