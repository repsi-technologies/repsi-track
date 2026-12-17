; Inno Setup script for the REPSI TRACK Windows installer.
; Built in CI: ISCC /DAppVersion=0.1.0 /DSourceDir=... /DOutputDir=... /DOutputName=...
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
AppId={{8E1C7A52-4E7B-4C59-9C1E-5A2F1D3B7A10}
AppName=REPSI TRACK
AppVersion={#AppVersion}
AppPublisher=REPSI Technologies
AppPublisherURL=https://track.repsi.app
DefaultDirName={autopf}\REPSI TRACK
DefaultGroupName=REPSI TRACK
UninstallDisplayIcon={app}\repsi_track.exe
OutputDir={#OutputDir}
OutputBaseFilename={#OutputName}
SetupIconFile={#SourceDir}\..\..\..\..\..\windows\runner\resources\app_icon.ico
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequiredOverridesAllowed=dialog
WizardStyle=modern

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\REPSI TRACK"; Filename: "{app}\repsi_track.exe"
Name: "{autodesktop}\REPSI TRACK"; Filename: "{app}\repsi_track.exe"; Tasks: desktopicon

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked

[Run]
Filename: "{app}\repsi_track.exe"; Description: "Launch REPSI TRACK"; Flags: nowait postinstall skipifsilent
