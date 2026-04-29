$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot "godot_config.ps1")
. (Join-Path $PSScriptRoot "app_config.ps1")

$toolsDir = Join-Path $repoRoot ".tools"
$godotDir = Join-Path $toolsDir "godot"
$godotVersion = $GodotConfig.VersionTag
$godotTemplateVersion = $GodotConfig.TemplateVersion
$godotZipName = $GodotConfig.EditorZipName
$godotConsoleZipName = $GodotConfig.ConsoleZipName
$godotExeName = $GodotConfig.EditorExeName
$godotConsoleExeName = $GodotConfig.ConsoleExeName
$godotTemplatesName = $GodotConfig.TemplatesArchiveName
$godotAliasPath = Join-Path $godotDir $GodotConfig.EditorAliasName
$godotConsoleAliasPath = Join-Path $godotDir $GodotConfig.ConsoleAliasName
$godotUrl = "https://github.com/godotengine/godot/releases/download/$godotVersion/$godotZipName"
$godotConsoleUrl = "https://github.com/godotengine/godot/releases/download/$godotVersion/$godotConsoleZipName"
$godotTemplatesUrl = "https://github.com/godotengine/godot/releases/download/$godotVersion/$godotTemplatesName"
$godotTemplatesRoot = Join-Path $env:APPDATA "Godot\export_templates"
$godotTemplatesDir = Join-Path $godotTemplatesRoot $godotTemplateVersion

function Assert-Command {
    param([string]$Name)

    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "Required command '$Name' was not found."
    }
}

function Install-WingetPackage {
    param(
        [string]$Id,
        [string]$Label
    )

    Write-Host "Installing $Label..."
    winget install --id $Id -e --accept-package-agreements --accept-source-agreements --disable-interactivity --source winget
}

function Get-WingetText {
    param([string[]]$Arguments)

    $output = & winget @Arguments 2>&1
    return ($output | Out-String)
}

function Test-AnyPathExists {
    param([string[]]$Paths)

    foreach ($path in $Paths) {
        if (-not [string]::IsNullOrWhiteSpace($path) -and (Test-Path $path)) {
            return $true
        }
    }

    return $false
}

function Get-PackageInstallState {
    param([string]$Id)

    switch ($Id) {
        "Git.Git" {
            if (Get-Command git.exe -ErrorAction SilentlyContinue) {
                return $true
            }

            return Test-AnyPathExists -Paths @(
                (Join-Path $env:ProgramFiles "Git\cmd\git.exe"),
                (Join-Path ${env:ProgramFiles(x86)} "Git\cmd\git.exe")
            )
        }
        "Microsoft.VisualStudioCode" {
            if (Get-Command code -ErrorAction SilentlyContinue) {
                return $true
            }

            return Test-AnyPathExists -Paths @(
                (Join-Path $env:LocalAppData "Programs\Microsoft VS Code\Code.exe"),
                (Join-Path $env:ProgramFiles "Microsoft VS Code\Code.exe"),
                (Join-Path ${env:ProgramFiles(x86)} "Microsoft VS Code\Code.exe")
            )
        }
        "JRSoftware.InnoSetup" {
            if (Get-Command iscc.exe -ErrorAction SilentlyContinue) {
                return $true
            }

            return Test-AnyPathExists -Paths @(
                (Join-Path ${env:ProgramFiles(x86)} "Inno Setup 6\ISCC.exe"),
                (Join-Path $env:ProgramFiles "Inno Setup 6\ISCC.exe")
            )
        }
        default {
            return Test-WingetPackageInstalled -Id $Id
        }
    }
}

function Test-WingetPackageInstalled {
    param([string]$Id)

    $text = Get-WingetText -Arguments @(
        "list",
        "--id", $Id,
        "-e",
        "--accept-source-agreements",
        "--disable-interactivity"
    )

    if ($text -match "No installed package found matching input criteria") {
        return $false
    }

    return $text -match [regex]::Escape($Id)
}

function Test-WingetPackageUpgradeAvailable {
    param([string]$Id)

    $text = Get-WingetText -Arguments @(
        "upgrade",
        "--id", $Id,
        "-e",
        "--accept-source-agreements",
        "--disable-interactivity"
    )

    if ($text -match "No installed package found matching input criteria") {
        return $false
    }

    if ($text -match "No applicable upgrade found") {
        return $false
    }

    if ($text -match "No available upgrade found") {
        return $false
    }

    return $text -match [regex]::Escape($Id)
}

function Ensure-WingetPackage {
    param(
        [string]$Id,
        [string]$Label
    )

    if (-not (Get-PackageInstallState -Id $Id)) {
        Install-WingetPackage -Id $Id -Label $Label
        return
    }

    if (Test-WingetPackageUpgradeAvailable -Id $Id) {
        Write-Host "$Label is installed and has an update available. Upgrading..."
        winget upgrade --id $Id -e --accept-package-agreements --accept-source-agreements --disable-interactivity --source winget
        return
    }

    Write-Host "$Label is already installed and up to date. Skipping."
}

function Install-VsCodeExtension {
    param([string]$ExtensionId)

    if (Get-Command code -ErrorAction SilentlyContinue) {
        Write-Host "Installing VS Code extension $ExtensionId..."
        code --install-extension $ExtensionId --force | Out-Null
    }
}

function Ensure-ArchiveExpanded {
    param(
        [string]$DownloadUrl,
        [string]$ArchivePath,
        [string]$DestinationPath,
        [string]$ExpectedFile
    )

    $expectedPath = Join-Path $DestinationPath $ExpectedFile
    if (Test-Path $expectedPath) {
        Write-Host "$ExpectedFile already exists. Skipping download."
        return
    }

    Write-Host "Downloading $(Split-Path $ArchivePath -Leaf)..."
    Invoke-WebRequest -Uri $DownloadUrl -OutFile $ArchivePath
    Expand-Archive -Path $ArchivePath -DestinationPath $DestinationPath -Force
    Remove-Item $ArchivePath -Force
}

function Set-GodotAliases {
    param(
        [string]$EditorPath,
        [string]$ConsolePath
    )

    Copy-Item -Path $EditorPath -Destination $godotAliasPath -Force
    Copy-Item -Path $ConsolePath -Destination $godotConsoleAliasPath -Force
}

function Download-File {
    param(
        [string]$Url,
        [string]$DestinationPath,
        [string]$Label
    )

    if (Test-Path $DestinationPath) {
        Write-Host "$Label archive already exists. Reusing local file."
        return
    }

    Write-Host "Downloading $Label..."
    if (Get-Command Start-BitsTransfer -ErrorAction SilentlyContinue) {
        Start-BitsTransfer -Source $Url -Destination $DestinationPath
    }
    else {
        Invoke-WebRequest -Uri $Url -OutFile $DestinationPath
    }
}

function Test-GodotTemplatesInstalled {
    $candidatePaths = @(
        (Join-Path $godotTemplatesDir "windows_release_x86_64.exe"),
        (Join-Path $godotTemplatesDir "templates\windows_release_x86_64.exe")
    )

    return Test-AnyPathExists -Paths $candidatePaths
}

function Install-GodotExportTemplates {
    New-Item -ItemType Directory -Force -Path $godotTemplatesDir | Out-Null

    if (Test-GodotTemplatesInstalled) {
        Write-Host "Godot export templates $godotTemplateVersion are already installed. Skipping download."
        return
    }

    $tpzPath = Join-Path $godotDir $godotTemplatesName
    $zipPath = Join-Path $godotDir "Godot_export_templates.zip"

    Download-File -Url $godotTemplatesUrl -DestinationPath $tpzPath -Label "Godot export templates"
    Copy-Item $tpzPath $zipPath -Force
    Expand-Archive -Path $zipPath -DestinationPath $godotTemplatesDir -Force
    Remove-Item $tpzPath -Force
    Remove-Item $zipPath -Force

    $templatesFolder = Join-Path $godotTemplatesDir "templates"
    if (Test-Path $templatesFolder) {
        Get-ChildItem -Path $templatesFolder -File | ForEach-Object {
            Move-Item -Path $_.FullName -Destination (Join-Path $godotTemplatesDir $_.Name) -Force
        }
        Remove-Item $templatesFolder -Force -Recurse
    }

    if (-not (Test-GodotTemplatesInstalled)) {
        throw "Godot export templates were downloaded, but windows_release_x86_64.exe was not found after extraction."
    }
}

Assert-Command -Name "winget"

New-Item -ItemType Directory -Force -Path $toolsDir | Out-Null
New-Item -ItemType Directory -Force -Path $godotDir | Out-Null

Ensure-WingetPackage -Id "Git.Git" -Label "Git"
Ensure-WingetPackage -Id "Microsoft.VisualStudioCode" -Label "Visual Studio Code"
Ensure-WingetPackage -Id "JRSoftware.InnoSetup" -Label "Inno Setup"

$godotExePath = Join-Path $godotDir $godotExeName
$godotConsoleExePath = Join-Path $godotDir $godotConsoleExeName

Ensure-ArchiveExpanded -DownloadUrl $godotUrl -ArchivePath (Join-Path $godotDir $godotZipName) -DestinationPath $godotDir -ExpectedFile $godotExeName
Ensure-ArchiveExpanded -DownloadUrl $godotConsoleUrl -ArchivePath (Join-Path $godotDir $godotConsoleZipName) -DestinationPath $godotDir -ExpectedFile $godotConsoleExeName
Install-GodotExportTemplates
Set-GodotAliases -EditorPath $godotExePath -ConsolePath $godotConsoleExePath

[Environment]::SetEnvironmentVariable("GODOT_BIN", $godotAliasPath, "User")
[Environment]::SetEnvironmentVariable("GODOT_CONSOLE_BIN", $godotConsoleAliasPath, "User")
Write-Host "Set user environment variable GODOT_BIN=$godotAliasPath"
Write-Host "Set user environment variable GODOT_CONSOLE_BIN=$godotConsoleAliasPath"

Install-VsCodeExtension -ExtensionId "geequlim.godot-tools"
Install-VsCodeExtension -ExtensionId "ms-vscode.powershell"
Install-VsCodeExtension -ExtensionId "EditorConfig.EditorConfig"

Write-Host ""
Write-Host "Local setup complete."
Write-Host "App version: $($AppConfig.Version)"
Write-Host "Open this folder in VS Code and run the task 'Run SpaceEvolution (OpenGL Compatibility)'."
