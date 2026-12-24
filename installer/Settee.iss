#define MyAppName "Settee"
#ifndef AppVersion
  #define AppVersion "0.3.8"
#endif

[Setup]
AppId={{861C0A2E-D2AA-4C04-8C01-CCE086948CC7}
AppName={#MyAppName}
AppVersion={#AppVersion}
AppPublisher=Settee contributors
AppPublisherURL=https://github.com/mtaylor/settee
AppSupportURL=https://github.com/mtaylor/settee/issues
AppUpdatesURL=https://github.com/mtaylor/settee/releases
DefaultDirName={localappdata}\Programs\Settee
DefaultGroupName=Settee
PrivilegesRequired=lowest
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=Settee-{#AppVersion}-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
MinVersion=10.0
UninstallDisplayName=Settee
SetupLogging=yes
SetupIconFile=..\native\Settee.ico
UninstallDisplayIcon={app}\Settee.exe
CloseApplications=yes
RestartApplications=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "..\build\native\desktop\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\scripts\Stop-SetteeForUpgrade.ps1"; Flags: dontcopy
Source: "..\build\native\Settee.WorkspaceHost.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\native\Settee.WindowMover.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\src\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\docs\*"; DestDir: "{app}\web"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"; Flags: unchecked

[InstallDelete]
Type: files; Name: "{group}\Play Settee.lnk"
Type: files; Name: "{group}\Configure Settee.lnk"

[Icons]
Name: "{group}\Settee"; Filename: "{app}\Settee.exe"; WorkingDir: "{app}"
Name: "{autodesktop}\Settee"; Filename: "{app}\Settee.exe"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\Settee.exe"; Description: "Launch Settee"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent

[Code]
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Result := '';
  ExtractTemporaryFile('Stop-SetteeForUpgrade.ps1');
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), '-NoProfile -ExecutionPolicy RemoteSigned -File "' + ExpandConstant('{tmp}\Stop-SetteeForUpgrade.ps1') + '" -InstallDir "' + ExpandConstant('{app}') + '"', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
    Result := 'Unable to check running Settee processes. Close Settee and try again.'
  else if ResultCode <> 0 then
    Result := 'Settee is still running. End its gaming session and close Settee, then retry.';
end;
