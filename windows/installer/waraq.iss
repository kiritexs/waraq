; Windows installer for Waraq, built with Inno Setup 6.
;
; Build the app first, then compile this script from the repo root:
;
;   flutter build windows --release
;   ISCC windows\installer\waraq.iss /DAppVersion=0.1.0
;
; The output lands in build\installer\. AppVersion defaults to 0.1.0 if
; it is not passed; keep it in step with `version:` in pubspec.yaml.
;
; Installs per user (no administrator prompt) into
; %LOCALAPPDATA%\Programs\Waraq; the user can still choose an all-users
; install from the first page. Uninstalling removes the program only: the
; library, downloads and settings live elsewhere (LocalAppData\Waraq and
; Documents\Waraq) and are left alone.
;
; The Microsoft C++ runtime DLLs the app needs (msvcp140, vcruntime140,
; vcruntime140_1) must be copied into the Release folder before this
; runs, as Flutter's Windows deployment guide says — otherwise the app
; does not start on a PC without the Visual C++ Redistributable.

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif

#define AppName "Waraq"
#define AppExe "waraq.exe"
#define ReleaseDir "..\..\build\windows\x64\runner\Release"

[Setup]
; Fixed for the life of the app: Windows uses it to find the existing
; install on an upgrade. Never change it.
AppId={{C0392518-A8D1-4B47-9A4C-EDFDCDF7CCF3}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=kiritexs
AppPublisherURL=https://github.com/kiritexs/novel
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\..\build\installer
OutputBaseFilename=Waraq-Setup-{#AppVersion}
; The app's own mark, not Inno's stock artwork. All of these come from
; tool/gen_windows_icons.py; several sizes so the wizard stays sharp at
; every display scale.
SetupIconFile=..\runner\resources\app_icon.ico
WizardSmallImageFile=wizard-small-55.png,wizard-small-69.png,wizard-small-83.png,wizard-small-110.png,wizard-small-138.png
WizardImageFile=wizard-large-164.png,wizard-large-246.png,wizard-large-328.png,wizard-large-410.png
UninstallDisplayIcon={app}\{#AppExe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "arabic"; MessagesFile: "compiler:Languages\Arabic.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
; kernel_blob.bin is a DEBUG build's Dart code (~100 MB). A debug build
; leaves it in build\flutter_assets and the release build copies that whole
; folder without clearing it; release runs from data\app.so and never reads
; it, so it is kept out rather than shipped.
Source: "{#ReleaseDir}\*"; DestDir: "{app}"; Excludes: "kernel_blob.bin"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
