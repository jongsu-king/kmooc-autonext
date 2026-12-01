# K-MOOC 강의 열기 (Windows)
#
# 전용 크롬 창(따로 둔 프로필)을 띄우고, 그 창에만 "자동 다음 영상" 확장 프로그램을 넣는다.
# 크롬은 명령으로 넣은 확장 프로그램을 다시 켤 때 지우므로, 켤 때마다 다시 넣는다.
# 이 스크립트가 크롬과 연결된 통로(이름 없는 파이프)를 잡고 있고, 크롬을 끄면 같이 끝난다.
#
# Windows에 기본으로 들어 있는 Windows PowerShell 5.1에서 돌도록 썼다.
# 이 파일은 UTF-8(BOM 있음)으로 저장해야 한글이 깨지지 않는다.
param(
    [string]$Url = 'https://www.kmooc.kr/'
)

$ErrorActionPreference = 'Stop'

$base       = Join-Path $env:LOCALAPPDATA 'KMOOC-AutoNext'
$extension  = Join-Path $base 'extension'
$profileDir = Join-Path $base 'Chrome'
$logFile    = Join-Path $base 'launcher.log'

function Show-Message([string]$text) {
    Add-Type -AssemblyName System.Windows.Forms
    [void][System.Windows.Forms.MessageBox]::Show($text, 'K-MOOC 강의 열기')
}

function Write-Log([string]$text, [switch]$Append) {
    $line = '{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $text
    if ($Append) {
        Add-Content -LiteralPath $logFile -Value $line -Encoding UTF8
    } else {
        Set-Content -LiteralPath $logFile -Value $line -Encoding UTF8
    }
}

# 크롬 찾기
$chrome = $null
foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA)) {
    if ($root) {
        $candidate = Join-Path $root 'Google\Chrome\Application\chrome.exe'
        if (Test-Path -LiteralPath $candidate) {
            $chrome = $candidate
            break
        }
    }
}
if (-not $chrome) {
    Show-Message 'Google Chrome을 찾지 못했습니다. 먼저 Chrome을 설치해 주세요.'
    exit 1
}
if (-not (Test-Path -LiteralPath (Join-Path $extension 'manifest.json'))) {
    Show-Message "확장 프로그램 파일이 없습니다. install.cmd를 먼저 실행해 주세요.`n$extension"
    exit 1
}
New-Item -ItemType Directory -Force -Path $profileDir | Out-Null

# 크롬에 물려줄 파이프 두 개. 크롬이 읽는 쪽과 쓰는 쪽의 핸들 값을 실행 옵션으로 알려 준다.
$inheritable = [System.IO.HandleInheritability]::Inheritable
$toChrome   = [System.IO.Pipes.AnonymousPipeServerStream]::new([System.IO.Pipes.PipeDirection]::Out, $inheritable)
$fromChrome = [System.IO.Pipes.AnonymousPipeServerStream]::new([System.IO.Pipes.PipeDirection]::In, $inheritable)

# 순서: 크롬이 읽는 핸들, 크롬이 쓰는 핸들
$chromeReads  = $toChrome.GetClientHandleAsString()
$chromeWrites = $fromChrome.GetClientHandleAsString()
$pipeOption   = '--remote-debugging-io-pipes={0},{1}' -f $chromeReads, $chromeWrites

# KMOOC_EXTRA_ARGS(줄바꿈으로 구분)는 시험용이다.
$extra = @()
if ($env:KMOOC_EXTRA_ARGS) {
    $extra = @($env:KMOOC_EXTRA_ARGS -split "`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

$arguments = @(
    '--remote-debugging-pipe'
    $pipeOption
    '--enable-unsafe-extension-debugging'
    ('--user-data-dir="{0}"' -f $profileDir)
    '--no-first-run'
    '--no-default-browser-check'
    '--autoplay-policy=no-user-gesture-required'
    $extra
    ('"{0}"' -f $Url)
) -join ' '

$startInfo = New-Object System.Diagnostics.ProcessStartInfo
$startInfo.FileName = $chrome
$startInfo.Arguments = $arguments
$startInfo.UseShellExecute = $false   # 파이프 핸들을 크롬에 물려주려면 꺼야 한다
$process = [System.Diagnostics.Process]::Start($startInfo)

# 크롬 쪽 핸들의 사본을 닫아야 크롬이 꺼졌을 때 파이프가 끝난 것을 알 수 있다.
$toChrome.DisposeLocalCopyOfClientHandle()
$fromChrome.DisposeLocalCopyOfClientHandle()

# 확장 프로그램을 넣으라는 명령 하나를 보낸다. 메시지는 JSON이고 0 바이트로 끝난다.
$response = $null
try {
    $command = @{
        id     = 1
        method = 'Extensions.loadUnpacked'
        params = @{ path = $extension }
    } | ConvertTo-Json -Compress
    [byte[]]$bytes = [System.Text.Encoding]::UTF8.GetBytes($command) + @([byte]0)
    $toChrome.Write($bytes, 0, $bytes.Length)
    $toChrome.Flush()

    # 첫 응답을 기록하고, 그 뒤로는 크롬이 꺼질 때까지 읽어서 버린다.
    $buffer = New-Object byte[] 65536
    $pending = New-Object System.IO.MemoryStream
    while ($true) {
        $count = $fromChrome.Read($buffer, 0, $buffer.Length)
        if ($count -le 0) { break }
        if ($null -eq $response) {
            $pending.Write($buffer, 0, $count)
            $data = $pending.ToArray()
            $end = [Array]::IndexOf($data, [byte]0)
            if ($end -ge 0) {
                $response = [System.Text.Encoding]::UTF8.GetString($data, 0, $end)
                Write-Log $response
                if ($response -notmatch '"result"') {
                    Show-Message '자동 다음 영상을 크롬에 넣지 못했습니다. 강의는 볼 수 있지만 자동으로 넘어가지 않습니다.'
                }
            }
        }
    }
} catch {
    # 크롬이 닫히면서 파이프가 끊긴 경우다. 따로 할 일은 없다.
}

if ($null -eq $response) {
    # 전용 창이 이미 켜져 있으면 새로 뜬 크롬은 그 창에 주소만 넘기고 바로 끝난다.
    # 먼저 켠 창이 남긴 기록을 지우지 않도록 덧붙인다.
    Write-Log '응답 없음(전용 창이 이미 켜져 있었을 수 있음)' -Append
}

$process.WaitForExit()
$toChrome.Dispose()
$fromChrome.Dispose()
