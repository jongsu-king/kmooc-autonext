; K-MOOC 자동재생 (Windows): 설치 프로그램
;
; Inno Setup 6으로 만든다. windows-app\installer\build.ps1 이 이 파일을 컴파일한다.
; 관리자 권한 없이, 지금 로그인한 사용자에게만 설치한다(%LOCALAPPDATA%\Programs\KMOOC AutoNext).
; 이 파일은 UTF-8(BOM 있음)으로 저장해야 한글이 깨지지 않는다.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

#define AppName "K-MOOC 자동재생"
#define AppExe "KMOOCAutoNext.exe"
#define AppUrl "https://github.com/jongsu-king/kmooc-autonext"

[Setup]
; AppId는 바꾸지 않는다. 바꾸면 새 버전이 앞 버전 위에 덮어 설치되지 않는다.
AppId={{19715463-64F5-4052-B3CF-BD0018B48E90}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=jongsu-king
AppPublisherURL={#AppUrl}
AppSupportURL={#AppUrl}/issues
AppUpdatesURL={#AppUrl}/releases
VersionInfoVersion={#AppVersion}
VersionInfoDescription={#AppName} 설치 프로그램
PrivilegesRequired=lowest
DefaultDirName={autopf}\KMOOC AutoNext
DisableDirPage=yes
DisableProgramGroupPage=yes
; 앱이 켜져 있으면 끄라고 알려 준다. Program.cs가 같은 이름의 표시를 만들어 둔다.
AppMutex=KMOOCAutoNext.Running
MinVersion=10.0
SetupIconFile=..\app.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
WizardStyle=modern
ShowLanguageDialog=no
Compression=lzma2
SolidCompression=yes
OutputDir=..\dist
OutputBaseFilename=KMOOC-AutoNext-Setup

[Languages]
; 설치 화면은 한국어로 띄운다. 쓰는 Inno Setup에 한국어 파일이 없으면 영어로 만든다.
#if FileExists(AddBackslash(CompilerPath) + "Languages\Korean.isl")
Name: "korean"; MessagesFile: "compiler:Languages\Korean.isl"
#else
Name: "english"; MessagesFile: "compiler:Default.isl"
#endif

[CustomMessages]
WebView2Ask=이 프로그램은 화면을 그리는 데 Microsoft Edge WebView2 런타임을 씁니다. 이 PC에는 아직 없습니다.%n%nMicrosoft에서 내려받아 지금 설치할까요? 인터넷에 연결되어 있어야 합니다.
WebView2Installing=Microsoft Edge WebView2 런타임을 내려받아 설치하는 중입니다...
WebView2Failed=WebView2 런타임을 설치하지 못했습니다.%n%n프로그램은 설치되었지만, Microsoft의 WebView2 내려받기 페이지에서 "Evergreen Bootstrapper"를 받아 설치해야 실행됩니다.
RemoveData=K-MOOC 로그인 정보와 설정도 지울까요?%n%n"아니요"를 누르면 남겨 둡니다. 다시 설치했을 때 로그인이 유지됩니다.

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
; build.cmd가 만든 폴더(windows-app\build)를 그대로 넣는다.
Source: "..\build\*"; DestDir: "{app}"; Excludes: "*.pdb,*.xml"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent

[Code]
const
  WebView2Clients = 'Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';
  WebView2Url = 'https://go.microsoft.com/fwlink/p/?LinkId=2124703';
  WebView2File = 'MicrosoftEdgeWebview2Setup.exe';

// 레지스트리에 버전 값이 있으면 WebView2 런타임이 깔려 있는 것이다(Microsoft가 안내하는 확인 방법).
function HasWebView2Version(const RootKey: Integer; const SubKey: String): Boolean;
var
  Version: String;
begin
  Result := RegQueryStringValue(RootKey, SubKey, 'pv', Version)
    and (Version <> '') and (Version <> '0.0.0.0');
end;

function WebView2Installed: Boolean;
begin
  Result := HasWebView2Version(HKLM32, 'SOFTWARE\' + WebView2Clients);
  if not Result then
    Result := HasWebView2Version(HKCU, 'Software\' + WebView2Clients);
  if (not Result) and IsWin64 then
    Result := HasWebView2Version(HKLM64, 'SOFTWARE\' + WebView2Clients);
end;

function OnWebView2Progress(const Url, FileName: String; const Progress, ProgressMax: Int64): Boolean;
begin
  Result := True;
end;

// Microsoft가 배포하는 작은 설치 파일(Evergreen Bootstrapper)을 받아 실행한다.
// 관리자 권한이 없으면 지금 사용자에게만 설치된다.
procedure InstallWebView2;
var
  ResultCode: Integer;
  Bootstrapper: String;
begin
  WizardForm.StatusLabel.Caption := CustomMessage('WebView2Installing');
  WizardForm.FilenameLabel.Caption := '';
  try
    DownloadTemporaryFile(WebView2Url, WebView2File, '', @OnWebView2Progress);
    Log('WebView2: bootstrapper downloaded');
    Bootstrapper := ExpandConstant('{tmp}\') + WebView2File;
    if Exec(Bootstrapper, '/silent /install', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
      Log(Format('WebView2: bootstrapper exit code %d', [ResultCode]))
    else
      Log('WebView2: could not run the bootstrapper: ' + SysErrorMessage(ResultCode));
  except
    Log('WebView2: ' + GetExceptionMessage);
  end;

  if WebView2Installed then
    Log('WebView2: runtime is installed')
  else
  begin
    Log('WebView2: runtime is still missing');
    SuppressibleMsgBox(CustomMessage('WebView2Failed'), mbError, MB_OK, IDOK);
  end;
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Forced: Boolean;
begin
  if CurStep <> ssPostInstall then
    Exit;

  // KMOOC_SETUP_FORCE_WEBVIEW2=1 은 시험용이다. 런타임이 이미 있어도 내려받아 설치하는 길을 지나가 본다.
  Forced := GetEnv('KMOOC_SETUP_FORCE_WEBVIEW2') = '1';
  if Forced then
  begin
    Log('WebView2: forced by KMOOC_SETUP_FORCE_WEBVIEW2');
    InstallWebView2;
  end
  else if WebView2Installed then
    Log('WebView2: runtime found')
  else if SuppressibleMsgBox(CustomMessage('WebView2Ask'), mbConfirmation, MB_YESNO, IDYES) = IDYES then
    InstallWebView2
  else
    Log('WebView2: skipped by the user');
end;

// 제거할 때: 로그인 정보와 설정(%LOCALAPPDATA%\KMOOC-AutoNext\app)은 물어보고 지운다.
// 조용히 제거할 때(/VERYSILENT /SUPPRESSMSGBOXES)는 남겨 둔다.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  DataDir: String;
begin
  if CurUninstallStep <> usPostUninstall then
    Exit;

  DataDir := ExpandConstant('{localappdata}\KMOOC-AutoNext\app');
  if DirExists(DataDir) then
  begin
    if SuppressibleMsgBox(CustomMessage('RemoveData'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) = IDYES then
      DelTree(DataDir, True, True, True);
  end;
  // 전용 크롬 창(크롬 확장 프로그램의 설치 방법 3)도 같은 윗폴더를 쓰므로, 비어 있을 때만 지운다.
  RemoveDir(ExpandConstant('{localappdata}\KMOOC-AutoNext'));
end;
