; Inno Setup Script for Raheem Electronics POS & Inventory
; 1. Run: flutter build windows --release
; 2. Open this file in Inno Setup Compiler and click Build -> Compile

#define MyAppName "Rahim Electronics"
#define MyAppVersion "0.3.0"
#define MyAppPublisher "Rahim Electronics"
#define MyAppExeName "raheem_electronics.exe"

[Setup]
; Keep AppId identical across all future releases so updates upgrade cleanly
AppId={{8F4C2E1A-9B7D-4C3E-A512-7D8E9F012345}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\RaheemElectronics
UsePreviousAppDir=yes
DefaultGroupName={#MyAppName}
UsePreviousGroup=no
AllowNoIcons=yes
CloseApplications=yes
OutputDir=output
OutputBaseFilename=Raheem_Electronics_Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest

[InstallDelete]
; Remove old "Raheem Electronics" shortcuts when upgrading to "Rahim Electronics"
Type: files; Name: "{autodesktop}\Raheem Electronics.lnk"
Type: files; Name: "{userdesktop}\Raheem Electronics.lnk"
Type: files; Name: "{commondesktop}\Raheem Electronics.lnk"
Type: filesandordirs; Name: "{autoprograms}\Raheem Electronics"
Type: filesandordirs; Name: "{userprograms}\Raheem Electronics"
Type: filesandordirs; Name: "{commonprograms}\Raheem Electronics"

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
