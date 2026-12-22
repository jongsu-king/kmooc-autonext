# 흉내 서버로 Windows 앱의 연속 재생을 시험한다. 실제 K-MOOC에는 접속하지 않는다.
#
# 사용: powershell -ExecutionPolicy Bypass -File windows-app\test\run_test.ps1 [-Out 결과폴더] [-AppExe 시험할 exe]
# 먼저 build.cmd로 빌드해 둔다. python이 있어야 한다. -AppExe를 주면 빌드 폴더 대신 그 파일을 시험한다(설치된 앱 시험용).
# 흉내 서버는 Mac 앱의 것(mac-app\test\mock_server.py)을 같이 쓴다. 영상 다섯 편을 잇는다:
#   101 버튼 → 102 이어 보기 확인 창 + 버튼 → 103 페이지 안 주소 → 104 강좌 목록 → 105 마지막
param(
    [string]$Out = (Join-Path $env:TEMP 'kmooc-autonext-test'),
    [string]$AppExe = ''
)

$ErrorActionPreference = 'Stop'

$here   = $PSScriptRoot
$appDir = Split-Path -Parent $here
$root   = Split-Path -Parent $appDir
$exe    = Join-Path $appDir 'build\KMOOCAutoNext.exe'
if ($AppExe) { $exe = $AppExe }
$script:failed = $false

function Check([bool]$ok, [string]$what) {
    if ($ok) { Write-Host "PASS  $what" } else { Write-Host "FAIL  $what"; $script:failed = $true }
}

if (-not (Test-Path -LiteralPath $exe)) {
    Write-Host "Build first (windows-app\build.cmd). Not found: $exe"
    exit 1
}

New-Item -ItemType Directory -Force -Path $Out | Out-Null
$appLog    = Join-Path $Out 'app.log'
$serverLog = Join-Path $Out 'server.log'
$serverErr = Join-Path $Out 'server.err'
foreach ($old in @($appLog, $serverLog, $serverErr)) {
    if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old }
}

# 빈 포트 고르기
$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0)
$listener.Start()
$port = $listener.LocalEndpoint.Port
$listener.Stop()

$mock  = '"{0}"' -f (Join-Path $root 'mac-app\test\mock_server.py')
$media = '"{0}"' -f (Join-Path $here 'silent.m4a')
$server = Start-Process -FilePath python -PassThru -WindowStyle Hidden `
    -ArgumentList @('-u', $mock, "$port", $media) `
    -RedirectStandardOutput $serverLog -RedirectStandardError $serverErr
Start-Sleep -Seconds 2
if ($server.HasExited) {
    Write-Host 'Mock server did not start:'
    if (Test-Path -LiteralPath $serverErr) { Get-Content -LiteralPath $serverErr }
    exit 1
}

$env:KMOOC_AUTONEXT_TEST_HOST = "127.0.0.1:$port"
$env:KMOOC_AUTONEXT_START     = "http://127.0.0.1:$port/course/view.php?id=1&auto=1"
$env:KMOOC_AUTONEXT_LOG       = $appLog
$app = Start-Process -FilePath $exe -PassThru

$seconds = 180
if ($env:WAIT) { $seconds = [int]$env:WAIT }
$deadline = (Get-Date).AddSeconds($seconds)
$reachedEnd = $false
while ((Get-Date) -lt $deadline -and -not $app.HasExited) {
    Start-Sleep -Seconds 1
    if (Test-Path -LiteralPath $appLog) {
        $text = Get-Content -LiteralPath $appLog -Raw -Encoding UTF8
        if ($text -match '다음 영상 없음') { $reachedEnd = $true; break }
    }
}
Start-Sleep -Seconds 2
$appAlive = -not $app.HasExited
if ($appAlive) { Stop-Process -Id $app.Id -Force -ErrorAction SilentlyContinue }
if (-not $server.HasExited) { Stop-Process -Id $server.Id -Force -ErrorAction SilentlyContinue }
Start-Sleep -Seconds 1

$appText = ''
if (Test-Path -LiteralPath $appLog) { $appText = Get-Content -LiteralPath $appLog -Raw -Encoding UTF8 }
$serverText = ''
if (Test-Path -LiteralPath $serverLog) { $serverText = Get-Content -LiteralPath $serverLog -Raw }

Write-Host '----- app.log -----'
Write-Host $appText
Write-Host '----- server.log -----'
Write-Host $serverText
if ((Test-Path -LiteralPath $serverErr) -and (Get-Item -LiteralPath $serverErr).Length -gt 0) {
    Write-Host '----- server.err -----'
    Get-Content -LiteralPath $serverErr | Write-Host
}
Write-Host '----------------------'

Check $appAlive 'app was still running at the end (did not crash)'
Check $reachedEnd 'app reported "no next video" on the last video'
Check ($serverText -match 'ev=nextclick id=101') 'video 101: the next-video button was clicked'
Check ($serverText -match 'ev=resume-yes id=102') 'video 102: the resume dialog was confirmed automatically'
foreach ($id in 102, 103, 104, 105) {
    Check ($serverText -match "ev=play id=$id") "video ${id}: playback started without a click"
}
Check ($serverText -match 'serve viewer id=105') 'reached video 105 through the course list (quiz skipped)'
Check ($serverText -match '(?s)ev=replay id=101.*ev=ended id=101.*ev=nextclick id=101') 'video 101: after a replay it waited for the end again'
Check ($serverText -notmatch '(?s)ev=ended id=102.*ev=play id=102') 'video 102: the finished video was not started again'

if ($script:failed) {
    Write-Host 'RESULT: FAILED'
    exit 1
}
Write-Host 'RESULT: ALL PASSED'
exit 0
