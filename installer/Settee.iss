#define MyAppName "Settee"
#ifndef AppVersion
  #define AppVersion "0.3.0"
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

[Files]
Source: "..\build\native\Settee.WorkspaceHost.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\native\Settee.WindowMover.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\src\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\docs\*"; DestDir: "{app}\web"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"; Flags: unchecked

[Icons]
Name: "{group}\Settee"; Filename: "{app}\Settee.cmd"; WorkingDir: "{app}"
Name: "{group}\Play Settee"; Filename: "{app}\Play-Settee.cmd"; WorkingDir: "{app}"
Name: "{group}\Configure Settee"; Filename: "{app}\Configure-Settee.cmd"; WorkingDir: "{app}"
Name: "{autodesktop}\Settee"; Filename: "{app}\Settee.cmd"; WorkingDir: "{app}"; Tasks: desktopicon
