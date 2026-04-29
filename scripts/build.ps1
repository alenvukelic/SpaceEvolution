$ErrorActionPreference = "Stop"

param(
    [switch]$PortableOnly
)

$repoRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "godot_config.ps1")
. (Join-Path $PSScriptRoot "app_config.ps1")

$distDir = Join-Path $repoRoot "dist"
$portableDir = Join-Path $distDir "windows-portable"
$installerDir = Join-Path $distDir "installer"
$portableExe = Join-Path $portableDir $AppConfig.ExeName
$portableLauncher = Join-Path $portableDir $AppConfig.LauncherName
$requirementsFile = Join-Path $portableDir "REQUIREMENTS.txt"
$localConsoleGodot = Join-Path $repoRoot (".tools\godot\" + $GodotConfig.ConsoleAliasName)
$godotConsole = $env:GODOT_CONSOLE_BIN

function Sync-ExportPresetMetadata {
    $exportPresetsPath = Join-Path $repoRoot "export_presets.cfg"
    $content = Get-Content -Path $exportPresetsPath -Raw
    $updated = $content
    $updated = [regex]::Replace($updated, 'application/file_version="[^"]*"', 'application/file_version="' + $AppConfig.Version + '"')
    $updated = [regex]::Replace($updated, 'application/product_version="[^"]*"', 'application/product_version="' + $AppConfig.Version + '"')
    $updated = [regex]::Replace($updated, 'application/product_name="[^"]*"', 'application/product_name="' + $AppConfig.Name + '"')
    $updated = [regex]::Replace($updated, 'application/company_name="[^"]*"', 'application/company_name="' + $AppConfig.Publisher + '"')

    if ($updated -ne $content) {
        Set-Content -Path $exportPresetsPath -Value $updated -Encoding UTF8
    }
}

function Resolve-GodotConsole {
    if (-not [string]::IsNullOrWhiteSpace($godotConsole) -and (Test-Path $godotConsole)) {
        return $godotConsole
    }

    if (Test-Path $localConsoleGodot) {
        return $localConsoleGodot
    }

    throw "Godot console binary not found. Run scripts\install.ps1 first or set GODOT_CONSOLE_BIN."
}

function Resolve-InnoCompiler {
    if (Get-Command iscc.exe -ErrorAction SilentlyContinue) {
        return (Get-Command iscc.exe).Source
    }

    $knownPath = Join-Path ${env:ProgramFiles(x86)} "Inno Setup 6\ISCC.exe"
    if (Test-Path $knownPath) {
        return $knownPath
    }

    return $null
}

function Assert-ExportTemplatesInstalled {
    $templateDir = Join-Path $env:APPDATA ("Godot\export_templates\" + $GodotConfig.TemplateVersion)
    $windowsTemplate = Join-Path $templateDir "windows_release_x86_64.exe"
    $nestedWindowsTemplate = Join-Path $templateDir "templates\windows_release_x86_64.exe"
    if (-not (Test-Path $windowsTemplate) -and -not (Test-Path $nestedWindowsTemplate)) {
        throw "Godot export templates are missing. Run scripts\install.ps1 first."
    }
}

New-Item -ItemType Directory -Force -Path $distDir | Out-Null
New-Item -ItemType Directory -Force -Path $portableDir | Out-Null
New-Item -ItemType Directory -Force -Path $installerDir | Out-Null

$godot = Resolve-GodotConsole
Assert-ExportTemplatesInstalled
Sync-ExportPresetMetadata

Write-Host "Exporting portable Windows build..."
& $godot --headless --path $repoRoot --export-release "Windows Desktop" $portableExe

if (-not (Test-Path $portableExe)) {
    throw "Portable export failed: $portableExe was not created."
}

Set-Content -Path $portableLauncher -Value @(
    '@echo off',
    'setlocal',
    ('start "" "%~dp0' + $AppConfig.ExeName + '" --rendering-method gl_compatibility')
) -Encoding ASCII

Set-Content -Path $requirementsFile -Value @(
    ($AppConfig.Name + ' Windows build requirements'),
    '',
    ('- Version: ' + $AppConfig.Version),
    '- Windows 10 or newer',
    '- OpenGL 3.3 compatible graphics driver',
    '- Vulkan is not required',
    '- If the game fails to start, update the graphics driver on the target machine',
    '',
    ('Use "' + $AppConfig.LauncherName + '" to start the game in compatibility mode.')
) -Encoding ASCII

Write-Host "Portable build created at $portableExe"

if ($PortableOnly) {
    Write-Host "PortableOnly was specified. Skipping installer build."
    exit 0
}

$iscc = Resolve-InnoCompiler
if ($null -eq $iscc) {
    Write-Warning "Inno Setup compiler was not found. Portable build is ready, but install.exe was not generated."
    exit 0
}

$installerScript = Join-Path $repoRoot "packaging\windows\installer.iss"

Write-Host "Building installer..."
& $iscc "/DSourceDir=$portableDir" "/DOutputDir=$installerDir" "/DMyAppName=$($AppConfig.Name)" "/DMyAppVersion=$($AppConfig.Version)" "/DMyAppPublisher=$($AppConfig.Publisher)" "/DMyAppId=$($AppConfig.AppId)" "/DMyAppExeName=$($AppConfig.ExeName)" "/DMyAppLauncher=$($AppConfig.LauncherName)" "/DOutputBaseFilename=$($AppConfig.InstallerBaseName)" $installerScript | Out-Host

$installerExe = Join-Path $installerDir ($AppConfig.InstallerBaseName + ".exe")
if (-not (Test-Path $installerExe)) {
    throw "Installer build failed: $installerExe was not created."
}

Write-Host "Installer created at $installerExe"
