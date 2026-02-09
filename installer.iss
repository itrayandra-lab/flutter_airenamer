; RAYMAIZING Installer Script for Inno Setup
; Download Inno Setup from: https://jrsoftware.org/isdl.php

[Setup]
; Application Information
AppName=RAYMAIZING
AppVersion=4.0.0
AppPublisher=KOMDIGI
AppPublisherURL=https://raymaizing.com
AppSupportURL=https://raymaizing.com/support
AppUpdatesURL=https://raymaizing.com/updates

; Installation Directories
DefaultDirName={autopf}\RAYMAIZING
DefaultGroupName=RAYMAIZING
DisableProgramGroupPage=yes

; Output
OutputDir=installer_output
OutputBaseFilename=RAYMAIZING_Setup_v4.0.0
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\RAYMAIZING.exe

; Compression
Compression=lzma2
SolidCompression=yes

; Privileges
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog

; Visual
WizardStyle=modern
WizardImageFile=assets\banner.jpeg
WizardSmallImageFile=assets\icon.png

; Misc
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; Main Application Files
Source: "build\windows\x64\runner\Release\RAYMAIZING.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\windows\x64\runner\Release\flutter_windows.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\windows\x64\runner\Release\*.dll"; DestDir: "{app}"; Flags: ignoreversion

; Data Folder (Flutter Assets)
Source: "build\windows\x64\runner\Release\data\*"; DestDir: "{app}\data"; Flags: ignoreversion recursesubdirs createallsubdirs

; Visual C++ Redistributable (if needed)
; Source: "vcredist_x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall

[Icons]
; Start Menu
Name: "{group}\RAYMAIZING"; Filename: "{app}\RAYMAIZING.exe"
Name: "{group}\{cm:UninstallProgram,RAYMAIZING}"; Filename: "{uninstallexe}"

; Desktop Icon
Name: "{autodesktop}\RAYMAIZING"; Filename: "{app}\RAYMAIZING.exe"; Tasks: desktopicon

[Run]
; Install Visual C++ Redistributable if needed
; Filename: "{tmp}\vcredist_x64.exe"; Parameters: "/quiet /norestart"; StatusMsg: "Installing Visual C++ Redistributable..."; Flags: waituntilterminated

; Launch Application after install
Filename: "{app}\RAYMAIZING.exe"; Description: "{cm:LaunchProgram,RAYMAIZING}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: filesandordirs; Name: "{app}"

[Code]
function InitializeSetup(): Boolean;
begin
  Result := True;
end;
