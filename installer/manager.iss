#define MyApp "Yasbrutalist Manager"
[Setup]
AppId={{92BF9568-A32A-4577-8AAB-00C9287C5AF6}
AppName={#MyApp}
AppVersion={#ShellVersion}
AppPublisher=Dadangdut33
AppPublisherURL=https://github.com/Dadangdut33/yasbrutalist
AppUpdatesURL=https://github.com/Dadangdut33/yasbrutalist/releases
DefaultDirName={localappdata}\Programs\Yasbrutalist
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
DisableProgramGroupPage=yes
SetupIconFile=..\build\manager.ico
UninstallDisplayIcon={app}\{#MyApp}.exe
OutputDir=..\dist
OutputBaseFilename=yasbrutalist-v{#ShellVersion}-setup
Compression=lzma2/fast
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
MinVersion=10.0

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked

[Files]
Source: "..\build\windows\Yasbrutalist\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "..\manifest.json"; DestDir: "{app}"; DestName: "installed.flag"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\{#MyApp}"; Filename: "{app}\{#MyApp}.exe"
Name: "{userdesktop}\{#MyApp}"; Filename: "{app}\{#MyApp}.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyApp}.exe"; Description: "Open {#MyApp}"; Flags: nowait postinstall skipifsilent
