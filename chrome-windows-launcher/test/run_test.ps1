# 전용 크롬 창 스크립트를 실제 Windows에서 시험한다. 창 없는 크롬을 쓰고 K-MOOC에는 접속하지 않는다.
#
# 사용: powershell -ExecutionPolicy Bypass -File chrome-windows-launcher\test\run_test.ps1
# 설치(install.ps1) → 실행(launch.ps1) → 한 번 더 실행 → 크롬 끄기 순서로 확인한다.

$ErrorActionPreference = 'Stop'

$here        = $PSScriptRoot
$launcherDir = Split-Path -Parent $here
$base        = Join-Path $env:LOCALAPPDATA 'KMOOC-AutoNext'
$log         = Join-Path $base 'launcher.log'
$script:failed = $false

function Check([bool]$ok, [string]$what) {
    if ($ok) { Write-Host "PASS  $what" } else { Write-Host "FAIL  $what"; $script:failed = $true }
}

function Read-Log {
    if (Test-Path -LiteralPath $log) { return (Get-Content -LiteralPath $log -Raw -Encoding UTF8) }
    return ''
}

function Start-Launcher {
    $file = '"{0}"' -f (Join-Path $base 'launch.ps1')
    return Start-Process -FilePath powershell.exe -PassThru -WindowStyle Hidden `
        -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $file, '-Url', 'about:blank')
}

# 1) 설치
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $launcherDir 'install.ps1')
Check ($LASTEXITCODE -eq 0) 'install.ps1 finished without error'
Check (Test-Path -LiteralPath (Join-Path $base 'extension\manifest.json')) 'extension files copied'
Check (Test-Path -LiteralPath (Join-Path $base 'launch.ps1')) 'launch.ps1 copied'
$shortcut = Join-Path ([Environment]::GetFolderPath('Desktop')) 'K-MOOC AutoNext.lnk'
Check (Test-Path -LiteralPath $shortcut) 'desktop shortcut created'

# 2) 실행: 크롬이 확장 프로그램을 받아들였는지 본다
if (Test-Path -LiteralPath $log) { Remove-Item -LiteralPath $log }
$env:KMOOC_EXTRA_ARGS = '--headless=new'
$first = Start-Launcher
$deadline = (Get-Date).AddSeconds(90)
while ((Get-Date) -lt $deadline -and -not (Test-Path -LiteralPath $log) -and -not $first.HasExited) {
    Start-Sleep -Milliseconds 500
}
Start-Sleep -Seconds 1
$text = Read-Log
Write-Host "launcher.log after first launch: $text"
Check ($text -match '"result"') 'Chrome accepted the extension (Extensions.loadUnpacked returned a result)'
Check (-not $first.HasExited) 'launcher stays alive while Chrome is open'

# 3) 전용 창이 켜진 채 한 번 더 실행: 스스로 끝나고, 앞의 기록을 지우지 않아야 한다
$second = Start-Launcher
Check ($second.WaitForExit(60000)) 'second launch ends by itself'
$text = Read-Log
Write-Host "launcher.log after second launch: $text"
Check ($text -match '"result"') 'log still has the first result after a second launch'
Check (-not $first.HasExited) 'first launcher is still alive after the second launch'

# 4) 크롬을 끄면 스크립트도 끝나야 한다
$chromes = Get-CimInstance Win32_Process -Filter "Name = 'chrome.exe'" |
    Where-Object { $_.CommandLine -like '*KMOOC-AutoNext\Chrome*' -and $_.CommandLine -notlike '*--type=*' }
Check (@($chromes).Count -ge 1) 'found the Chrome started by the launcher'
foreach ($chrome in @($chromes)) { Stop-Process -Id $chrome.ProcessId -Force -ErrorAction SilentlyContinue }
Check ($first.WaitForExit(60000)) 'launcher ends after Chrome is closed'
if (-not $second.HasExited) { Stop-Process -Id $second.Id -Force -ErrorAction SilentlyContinue }
if (-not $first.HasExited) { Stop-Process -Id $first.Id -Force -ErrorAction SilentlyContinue }

if ($script:failed) {
    Write-Host 'RESULT: FAILED'
    exit 1
}
Write-Host 'RESULT: ALL PASSED'
exit 0
