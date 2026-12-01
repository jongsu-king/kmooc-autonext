# K-MOOC 자동 다음 영상: Windows용 설치
#
# 확장 프로그램과 실행 스크립트를 %LOCALAPPDATA%\KMOOC-AutoNext 에 복사하고,
# 바탕 화면에 전용 크롬 창을 여는 바로 가기 "K-MOOC AutoNext"를 만든다.
# install.cmd 를 더블클릭하면 이 스크립트가 실행된다.
#
# 이 파일은 UTF-8(BOM 있음)으로 저장해야 한글이 깨지지 않는다.

$ErrorActionPreference = 'Stop'

$here         = $PSScriptRoot
$root         = Split-Path -Parent $here
$base         = Join-Path $env:LOCALAPPDATA 'KMOOC-AutoNext'
$extensionDir = Join-Path $base 'extension'
$launcher     = Join-Path $base 'launch.ps1'

New-Item -ItemType Directory -Force -Path $extensionDir | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'chrome-extension\manifest.json') -Destination $extensionDir -Force
Copy-Item -LiteralPath (Join-Path $root 'chrome-extension\content.js') -Destination $extensionDir -Force
Copy-Item -LiteralPath (Join-Path $here 'launch.ps1') -Destination $launcher -Force

# 바로 가기 아이콘으로 쓸 크롬 찾기
$chrome = $null
foreach ($programs in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA)) {
    if ($programs) {
        $candidate = Join-Path $programs 'Google\Chrome\Application\chrome.exe'
        if (Test-Path -LiteralPath $candidate) {
            $chrome = $candidate
            break
        }
    }
}

# 바로 가기 이름은 영문으로 둔다(시스템 언어가 한국어가 아니어도 만들어지도록).
$desktop      = [Environment]::GetFolderPath('Desktop')
$shortcutPath = Join-Path $desktop 'K-MOOC AutoNext.lnk'
$powershell   = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'

$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = $powershell
$shortcut.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}"' -f $launcher
$shortcut.WorkingDirectory = $base
$shortcut.WindowStyle = 7
$shortcut.Description = 'K-MOOC AutoNext'
if ($chrome) {
    $shortcut.IconLocation = "$chrome,0"
}
$shortcut.Save()

Write-Host ''
Write-Host '설치했습니다.'
Write-Host "  파일:      $base"
Write-Host "  바로 가기: $shortcutPath"
Write-Host ''
if ($chrome) {
    Write-Host '바탕 화면의 "K-MOOC AutoNext"를 더블클릭하면 K-MOOC 전용 크롬 창이 열립니다.'
    Write-Host '처음 한 번은 그 창에서 로그인해야 합니다.'
} else {
    Write-Host 'Google Chrome을 찾지 못했습니다. Chrome을 설치한 뒤 바로 가기를 실행해 주세요.'
}
