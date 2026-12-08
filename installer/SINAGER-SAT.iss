; Script de Inno Setup para generar el instalador de SINAGER-SAT (Windows).
; Compilar con: ISCC.exe installer\SINAGER-SAT.iss

#define MyAppName "SINAGER-SAT"
#define MyAppVersion "1.2.0+21"
#define MyAppPublisher "VIDECI"
#define MyAppExeName "SINAGER-SAT.exe"

[Setup]
AppId={{A7C4E2B9-5D31-4F86-9B0A-3E7D1C2F4A58}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
; Instala sin pedir permisos de administrador (en %LOCALAPPDATA%\Programs).
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=SINAGER-SAT-Setup-v{#MyAppVersion}
SetupIconFile=..\windows\runner\resources\app_icon.ico
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayIcon={app}\{#MyAppExeName}
MinVersion=10.0

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "Crear un acceso directo en el escritorio"; GroupDescription: "Accesos directos:"; Flags: unchecked

[Files]
Source: "..\dist\SINAGER-SAT-Windows\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Ejecutar {#MyAppName}"; Flags: nowait postinstall skipifsilent
