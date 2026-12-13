[Setup]
AppId=OrisonRoofToHarukiya
AppName=Orison — Roof to Harukiya
AppVersion=1.0
AppPublisher=Lily Fern Higgins
DefaultDirName={localappdata}\Programs\OrisonShowcase
DefaultGroupName=Orison
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#Output}
OutputBaseFilename=Orison-Showcase-Setup
Compression=lzma2/fast
SolidCompression=no
WizardStyle=modern
UninstallDisplayIcon={app}\Orison.exe
DisableProgramGroupPage=yes

[Files]
Source: "{#Payload}\*"; Excludes: "employment-contact.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\employment-contact.txt"; DestDir: "{app}"; Flags: ignoreversion; Check: ShouldInstallContact

[Icons]
Name: "{group}\Roof to Harukiya"; Filename: "{app}\Orison.exe"; WorkingDir: "{app}"

[Run]
Filename: "{app}\Orison.exe"; Description: "Play Roof to Harukiya"; Flags: postinstall nowait skipifsilent unchecked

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

