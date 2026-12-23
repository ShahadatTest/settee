#define MyAppName "CouchSplit"
#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif

[Setup]
AppId={{861C0A2E-D2AA-4C04-8C01-CCE086948CC7}
AppName={#MyAppName}
AppVersion={#AppVersion}
AppPublisher=CouchSplit contributors
AppPublisherURL=https://github.com/mtaylor/couchsplit
AppSupportURL=https://github.com/mtaylor/couchsplit/issues
AppUpdatesURL=https://github.com/mtaylor/couchsplit/releases
DefaultDirName={localappdata}\Programs\CouchSplit
DefaultGroupName=CouchSplit
PrivilegesRequired=lowest
DisableProgramGroupPage=yes
OutputDir=..\dist
OutputBaseFilename=CouchSplit-{#AppVersion}-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
MinVersion=10.0
UninstallDisplayName=CouchSplit
SetupLogging=yes

[Files]
Source: "..\src\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\docs\*"; DestDir: "{app}\web"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"; Flags: unchecked

[Icons]
Name: "{group}\Play CouchSplit"; Filename: "{app}\Start-CouchSplit.cmd"; WorkingDir: "{app}"
Name: "{group}\Configure CouchSplit"; Filename: "{app}\Configure-CouchSplit.cmd"; WorkingDir: "{app}"
Name: "{group}\Change application paths"; Filename: "{app}\Reset-Application-Paths.cmd"; WorkingDir: "{app}"
Name: "{autodesktop}\CouchSplit"; Filename: "{app}\Start-CouchSplit.cmd"; WorkingDir: "{app}"; Tasks: desktopicon
