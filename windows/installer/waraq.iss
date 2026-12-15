; Windows installer for Waraq, built with Inno Setup 6.
;
; Build it with windows\installer\build.ps1 (the release workflow does the
; same): it builds the app, copies the C++ runtime, and compiles this
; script. The output lands in build\installer\. The version is read from
; the built waraq.exe, so it always matches pubspec.yaml.
;
; Installs per user only (no administrator prompt) into
; %LOCALAPPDATA%\Programs\Waraq: the in-app updater can only replace an
; install the person owns, so there is no all-users option. Uninstalling
; removes the program only: the library, downloads and settings live
; elsewhere (LocalAppData\Waraq and Documents\Waraq) and are left alone.
;
; Updates (app_self_update, the same setup as Tilawa): Waraq downloads the
; signed setup and runs it silently with /UPDATE, then quits. The setup
; waits for it to finish quitting (the single-instance mutex in
; windows\runner\main.cpp), installs, and reopens Waraq — unless
; /NORELAUNCH says not to.
;
; The Microsoft C++ runtime DLLs the app needs (msvcp140, vcruntime140,
; vcruntime140_1) must be copied into the Release folder before this
; runs, as Flutter's Windows deployment guide says — otherwise the app
; does not start on a PC without the Visual C++ Redistributable.

#define AppName "Waraq"
#define AppExe "waraq.exe"
#define ReleaseDir "..\..\build\windows\x64\runner\Release"
#define AppVersion GetVersionNumbersString(ReleaseDir + "\" + AppExe)
; Both must match windows\runner\main.cpp.
#define AppMutex "Kiritex.Waraq.SingleInstance"
#define AppUserModelId "Kiritex.Waraq"

[Setup]
; Fixed for the life of the app: Windows uses it to find the existing
; install on an upgrade. Never change it.
AppId={{C0392518-A8D1-4B47-9A4C-EDFDCDF7CCF3}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher=Kiritex
AppPublisherURL=https://github.com/kiritexs/waraq
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
MinVersion=10.0.17763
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
; A setup run by hand closes a running Waraq; an update waits for it to
; quit by itself (InitializeSetup) and reopens it ([Run]).
CloseApplications=force
RestartApplications=no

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
; AppUserModelID matches the one the app sets at start, so Windows names
; Waraq in its notifications and groups its taskbar button.
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"; AppUserModelID: "{#AppUserModelId}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; AppUserModelID: "{#AppUserModelId}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\{#AppExe}"; Flags: nowait; Check: ShouldRelaunch

[Code]
function HasSwitch(const Name: String): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if CompareText(ParamStr(I), Name) = 0 then
      Result := True;
end;

// /UPDATE: started by Waraq's updater, which quits Waraq; /NORELAUNCH:
// the update runs while Waraq quits for good, so don't reopen it.
function ShouldRelaunch: Boolean;
begin
  Result := HasSwitch('/UPDATE') and not HasSwitch('/NORELAUNCH');
end;

// An update waits (up to 60 seconds) for Waraq to finish quitting, so it
// closes its database itself. A setup run by hand leaves a running Waraq
// to CloseApplications.
function InitializeSetup: Boolean;
var
  Waited: Integer;
begin
  Result := True;
  if not HasSwitch('/UPDATE') then
    Exit;
  Waited := 0;
  while CheckForMutexes('{#AppMutex}') do
  begin
    if Waited >= 120 then
    begin
      Result := False;
      Exit;
    end;
    Sleep(500);
    Waited := Waited + 1;
  end;
end;
