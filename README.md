# SpaceEvolution

Godot 4.6.2 starter project for a 2D spaceflight simulation focused on the Release 1 systems described in `AGENTS.md`:

- modular spacecraft builder
- flight scene with throttle, rotation, RCS and engine toggles
- telemetry dashboard
- spacecraft and orbital camera modes
- simplified gravity, aerodynamics, thermal simulation and time warp

## Local Setup

1. Run `powershell -ExecutionPolicy Bypass -File .\scripts\install.ps1`
2. Open the folder in VS Code
3. Run the VS Code task `Run SpaceEvolution (OpenGL Compatibility)`

The install script installs Git, VS Code and Inno Setup through `winget`, downloads local Godot editor and console binaries into `.tools\godot`, installs Godot export templates, and installs the recommended VS Code extensions when the `code` CLI is available.

Godot versioning is centralized in `scripts/godot_config.ps1`. The install script also refreshes stable local aliases:

- `.tools\godot\Godot_current_win64.exe`
- `.tools\godot\Godot_current_win64_console.exe`

`run`, `build`, and VS Code all use those alias paths, so changing the version only requires updating one file and rerunning the install script.

Application versioning and installer identity are centralized in `scripts/app_config.ps1`.

- `build.ps1` syncs `export_presets.cfg` metadata from that file before export
- the Inno Setup installer receives the same `AppId`, `AppVersion`, and app names from that file
- if the installer is run on a machine where the app is already installed, it now reports whether the run is a same-version reinstall/repair, an upgrade, or a downgrade

## Renderer Fallback

This project is configured to use Godot 4's compatibility renderer by default, which uses OpenGL instead of Vulkan. The local run script also launches Godot with `--rendering-method gl_compatibility`, which avoids the common `Unable to initialize Vulkan video driver` failure on virtual machines and low-GPU development environments.

## Build Windows Output

Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1
```

That script will:

- export a portable Windows build to `dist\windows-portable\SpaceEvolution.exe`
- add a launcher command file that starts the game in OpenGL compatibility mode
- generate `dist\installer\install.exe` when Inno Setup is available

The produced installer is intended for another Windows computer and includes a requirements notice that the target machine needs an OpenGL 3.3 compatible graphics driver. Vulkan is not required.

## Current Scope

This repository is a runnable Release 1 foundation rather than a complete production game. The core systems are wired together with simplified physics and a vertical snap-stack builder so the project can be extended in Godot locally.
