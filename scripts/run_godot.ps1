$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$localGodot = Join-Path $repoRoot ".tools\godot\Godot_current_win64.exe"
$godotBinary = $env:GODOT_BIN

if ([string]::IsNullOrWhiteSpace($godotBinary) -or -not (Test-Path $godotBinary)) {
    $godotBinary = $localGodot
}

if (-not (Test-Path $godotBinary)) {
    throw "Godot binary not found. Run scripts\install.ps1 first or set GODOT_BIN."
}

Write-Host "Launching Godot from $godotBinary"
& $godotBinary --path $repoRoot --rendering-method gl_compatibility
