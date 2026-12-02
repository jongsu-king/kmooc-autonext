# K-MOOC 자동재생 (Windows): 설치 프로그램 만들기
#
# 사용: powershell -ExecutionPolicy Bypass -File windows-app\installer\build.ps1 [-OutDir 결과폴더]
# 먼저 windows-app\build.cmd로 앱을 빌드해 둔다. Inno Setup 6(https://jrsoftware.org/isdl.php)이 있어야 한다.
# 결과: windows-app\dist\KMOOC-AutoNext-Setup.exe
#
# 이 파일은 UTF-8(BOM 있음)으로 저장해야 한글이 깨지지 않는다.
param(
    [string]$OutDir = ''
)

$ErrorActionPreference = 'Stop'

$here   = $PSScriptRoot
$appDir = Split-Path -Parent $here
$appExe = Join-Path $appDir 'build\KMOOCAutoNext.exe'
if (-not $OutDir) { $OutDir = Join-Path $appDir 'dist' }

if (-not (Test-Path -LiteralPath $appExe)) {
    Write-Host "Build the app first (windows-app\build.cmd). Not found: $appExe"
    exit 1
}

# Inno Setup의 명령줄 컴파일러(ISCC.exe) 찾기
$iscc = $null
foreach ($programs in @(${env:ProgramFiles(x86)}, $env:ProgramFiles, (Join-Path $env:LOCALAPPDATA 'Programs'))) {
    if (-not $programs) { continue }
    $found = Get-ChildItem -Path (Join-Path $programs 'Inno Setup *\ISCC.exe') -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1
    if ($found) { $iscc = $found; break }
}
if (-not $iscc) {
    Write-Host 'Inno Setup was not found. Install it from https://jrsoftware.org/isdl.php and run this again.'
    exit 1
}

# 설치 프로그램의 버전은 빌드한 앱의 버전을 그대로 쓴다.
$info    = (Get-Item -LiteralPath $appExe).VersionInfo
$version = '{0}.{1}.{2}' -f $info.FileMajorPart, $info.FileMinorPart, $info.FileBuildPart
$korean  = Test-Path -LiteralPath (Join-Path $iscc.DirectoryName 'Languages\Korean.isl')

Write-Host "Inno Setup: $($iscc.FullName) ($($iscc.VersionInfo.ProductVersion))"
Write-Host "Korean wizard text available: $korean"
Write-Host "App version: $version"

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutDir = (Resolve-Path -LiteralPath $OutDir).Path

& $iscc.FullName "/DAppVersion=$version" "/O$OutDir" (Join-Path $here 'KMOOCAutoNext.iss')
if ($LASTEXITCODE -ne 0) {
    Write-Host "Inno Setup failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

Write-Host ''
Write-Host "Built: $(Join-Path $OutDir 'KMOOC-AutoNext-Setup.exe')"
