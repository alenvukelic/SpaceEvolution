#ifndef SourceDir
  #define SourceDir "..\\..\\dist\\windows-portable"
#endif

#ifndef OutputDir
  #define OutputDir "..\\..\\dist\\installer"
#endif

#ifndef MyAppName
#define MyAppName "SpaceEvolution"
#endif

#ifndef MyAppVersion
#define MyAppVersion "0.1.0"
#endif

#ifndef MyAppPublisher
#define MyAppPublisher "SpaceEvolution"
#endif

#ifndef MyAppId
#define MyAppId "{{3B195A84-72FC-4265-B3DB-C20127DF4B90}"
#endif

#ifndef MyAppExeName
#define MyAppExeName "SpaceEvolution.exe"
#endif

#ifndef MyAppLauncher
#define MyAppLauncher "Launch SpaceEvolution (OpenGL).cmd"
#endif

#ifndef OutputBaseFilename
#define OutputBaseFilename "install"
#endif

[Setup]
AppId={#MyAppId}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={localappdata}\Programs\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBaseFilename}
Compression=lzma
SolidCompression=yes
WizardStyle=modern
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
UninstallDisplayIcon={app}\{#MyAppExeName}
VersionInfoVersion={#MyAppVersion}
VersionInfoProductVersion={#MyAppVersion}
VersionInfoProductName={#MyAppName}
VersionInfoCompany={#MyAppPublisher}

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional icons:"

[Files]
Source: "{#SourceDir}\{#MyAppExeName}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\{#MyAppLauncher}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\REQUIREMENTS.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\{#MyAppLauncher}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppLauncher}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppLauncher}"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent

[Code]
var
  InstalledVersion: String;

function GetUninstallKey(): String;
begin
  Result := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' + '{#MyAppId}' + '_is1';
end;

function GetInstalledVersion(): String;
begin
  Result := '';
  RegQueryStringValue(HKCU, GetUninstallKey(), 'DisplayVersion', Result);
end;

function CompareVersionPart(const Left, Right: String): Integer;
var
  L, R: Integer;
begin
  L := StrToIntDef(Left, 0);
  R := StrToIntDef(Right, 0);

  if L < R then
    Result := -1
  else if L > R then
    Result := 1
  else
    Result := 0;
end;

function CompareVersion(const Left, Right: String): Integer;
var
  LParts, RParts: TArrayOfString;
  I, MaxCount, Cmp: Integer;
  LPart, RPart: String;
begin
  LParts := SplitString(Left, '.');
  RParts := SplitString(Right, '.');
  MaxCount := GetArrayLength(LParts);
  if GetArrayLength(RParts) > MaxCount then
    MaxCount := GetArrayLength(RParts);

  for I := 0 to MaxCount - 1 do
  begin
    if I < GetArrayLength(LParts) then
      LPart := LParts[I]
    else
      LPart := '0';

    if I < GetArrayLength(RParts) then
      RPart := RParts[I]
    else
      RPart := '0';

    Cmp := CompareVersionPart(LPart, RPart);
    if Cmp <> 0 then
    begin
      Result := Cmp;
      Exit;
    end;
  end;

  Result := 0;
end;

function InitializeSetup(): Boolean;
var
  VersionCompare: Integer;
begin
  MsgBox('{#MyAppName} requires a Windows system with an OpenGL 3.3 compatible graphics driver. Vulkan is not required because this build uses Godot compatibility rendering.', mbInformation, MB_OK);

  InstalledVersion := GetInstalledVersion();
  if InstalledVersion <> '' then
  begin
    VersionCompare := CompareVersion(InstalledVersion, '{#MyAppVersion}');
    if VersionCompare = 0 then
      MsgBox('Detected installed version ' + InstalledVersion + '. This run will behave as a reinstall or repair of the same version.', mbInformation, MB_OK)
    else if VersionCompare < 0 then
      MsgBox('Detected installed version ' + InstalledVersion + '. This run will upgrade the installation to version {#MyAppVersion}.', mbInformation, MB_OK)
    else
      MsgBox('Detected installed version ' + InstalledVersion + '. This run will replace it with older version {#MyAppVersion}.', mbInformation, MB_OK);
  end;

  Result := True;
end;
