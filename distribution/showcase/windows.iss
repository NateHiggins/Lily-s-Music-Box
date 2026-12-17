[Setup]
#ifdef V4
#ifdef Hub
#error Choose either V4 or Hub
#endif
AppId=PleaseStayOnTheLineV4
AppName=Please Stay on the Line
AppVersion=4.0 Preview 133
DefaultDirName={localappdata}\Programs\PleaseStayOnTheLineV4
DefaultGroupName=Please Stay on the Line
OutputBaseFilename=Please-Stay-on-the-Line-V4-Setup
#define Shortcut "Please Stay on the Line"
AllowNoIcons=yes
#else
#ifdef Hub
AppId=VantryArcadePreview
AppName=Vantry Arcade Preview
AppVersion=3.0
DefaultDirName={localappdata}\Programs\VantryArcadePreview
DefaultGroupName=Vantry Arcade Preview
OutputBaseFilename=Vantry-Arcade-Preview-Setup
#define Shortcut "Vantry Arcade Preview"
#else
AppId=OrisonRoofToHarukiya
AppName=Orison — Roof to Harukiya
AppVersion=1.0
DefaultDirName={localappdata}\Programs\OrisonShowcase
DefaultGroupName=Orison
OutputBaseFilename=Orison-Showcase-Setup
#define Shortcut "Roof to Harukiya"
#endif
#endif
AppPublisher=Lily Fern Higgins
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#Output}
Compression=lzma2/fast
SolidCompression=no
WizardStyle=modern
UninstallDisplayIcon={app}\Orison.exe
DisableProgramGroupPage=yes

[Files]
#ifdef V4
; Always install the complete game. Python is only used by the optional rehearsal host.
Source: "{#Payload}\Orison.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\Orison.pck"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\Hushbreakers.pck"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\orison_*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\*.txt"; Excludes: "employment-contact.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\*.json"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\*.py"; DestDir: "{app}"; Tasks: rehearsal; Flags: ignoreversion
Source: "{#Payload}\Open House rehearsal.cmd"; DestDir: "{app}"; Tasks: rehearsal; Flags: ignoreversion
#else
Source: "{#Payload}\*"; Excludes: "employment-contact.txt,Vantry.previous,Vantry.json,*.building"; DestDir: "{app}"; Flags: ignoreversion
#endif
Source: "{#Payload}\employment-contact.txt"; DestDir: "{app}"; Flags: ignoreversion; Check: ShouldInstallContact

#ifdef V4
[Tasks]
Name: "rehearsal"; Description: "Local club server for testing (requires Python 3.10 or later)"; Flags: unchecked
#endif

[Icons]
Name: "{group}\{#Shortcut}"; Filename: "{app}\Orison.exe"; WorkingDir: "{app}"

[Run]
Filename: "{app}\Orison.exe"; Description: "Play {#Shortcut}"; Flags: postinstall nowait skipifsilent unchecked

[Code]
function ShouldInstallContact(): Boolean;
var
  ContactPath: String;
  Existing: AnsiString;
begin
  ContactPath := ExpandConstant('{app}\employment-contact.txt');
  Result := not FileExists(ContactPath);
  if not Result and LoadStringFromFile(ContactPath, Existing) then
  begin
    if Copy(Existing, 1, 3) = #$EF#$BB#$BF then
      Delete(Existing, 1, 3);
    Result := (Trim(String(Existing)) = '') or
              (Trim(String(Existing)) = 'Contact details forthcoming') or
              (Trim(String(Existing)) = 'https://github.com/NateHiggins');
  end;
end;

