# Settee

**One screen. Two adventures.**

Settee is a local-first Windows launcher that arranges independent gaming sources on one display, so you can play together using separate devices and controllers. 

![Settee icon](docs/icon.svg)

## Get started

1. Install [Greenlight](https://github.com/unknownskl/greenlight) and/or [GeForce NOW](https://www.nvidia.com/geforce-now/download/) separately. 
2. Install [Settee](https://github.com/mtaylor/settee/releases) or extract the portable ZIP.
3. Open **Settee** or **Configure Settee** from Start (portable: run `Settee.cmd`). The main desktop shortcut opens the configuration menu. Your default Xbox + PC setup is already created; existing v0.1 users' configuration is migrated automatically.
4. In **Sources**, add or edit a device. Choose a plugin, give the source a name, configure its settings, and open the client to sign in if necessary.
5. In **Profiles**, create a named setup, choose a layout, assign sources, and save. Select **Play** to launch. The **Play Settee** Start shortcut opens the default profile.
6. Start your Xbox stream and/or game in the client. If GeForce NOW does not move automatically after the game loads, focus the game and press **Ctrl+Alt+F10** while the launcher is waiting.

The configurator is a temporary local-only web server (loopback, random session URL, same-origin writes); **Close** stops it, as does 30 minutes of inactivity. Playing a profile leaves the configurator running invisibly so you can edit and save again. It writes directly to local storage — no downloads, imports, or cloud account needed. Settee opens a native fullscreen workspace before starting clients. Press **Ctrl+Alt+F12** to open or hide its workspace menu. Use Open / reconnect or Close source to manage each pane; End session gracefully closes clients started by Settee and leaves previously open clients running. Client windows remain native top-level windows, not embedded child controls, so controllers and GPU rendering remain independent. Windows may still list the clients separately in Alt+Tab. The launcher runs hidden. The bundled, independently implemented native WindowMover runs invisibly to maintain the GeForce NOW window size; it exits when the game window disappears (after a short reacquisition period), a newer launch supersedes it, or you press **Ctrl+Alt+F11**. No external GFNWindowMover installation or .NET SDK is required (uses Windows .NET Framework). The GeForce NOW mover starts before waiting for Greenlight. If one client fails to open or position, Settee continues with the other sources and retains their assigned panes. Greenlight may display its own connection error if an Xbox is offline; Settee cannot independently verify whether the console is online.

## Sources and profiles

Sources store plugin-specific settings; profiles reference those source IDs. Edit a source once and reuse it across layouts. Save single, side-by-side, stacked or four-pane layouts. The two-pane layouts support 25–75% split ratios. Previews assume 4K; actual geometry uses physical pixels on the primary display.

Current preview: one Greenlight and one GeForce NOW instance can be launched simultaneously. Single-source and stacked placement are implemented but need live client testing. Leave unused panes empty; each currently supported adapter can occupy one pane, including in a four-pane layout. Multi-monitor selection and additional concurrent clients are roadmap items.

### Xbox

Use the source setup action to open Greenlight and sign in via its own UI. Enter a 16-character console ID from My Consoles, or leave it blank and start the stream manually. Greenlight accepts the documented `--connect=ID` option on a fresh launch only; if already open, select your console manually. Automatic console discovery and Microsoft-account selection are not implemented; no passwords or tokens are collected by Settee.

### Controllers and compatibility

Settee does not route controllers, change game/account entitlements, capture HDMI or implement in-game co-op. Keep the Xbox controller attached to the Xbox and your other controller on the PC. In Greenlight, disable keyboard-to-gamepad emulation, vibration, touch and mouse/keyboard input if needed; test held buttons in the actual game. Source apps are installed separately. Windows 10/11, PowerShell 5.1 and ordinary user privileges are expected.

## Data and troubleshooting

`%LOCALAPPDATA%\Settee\workspace.json` stores sources, profiles and default selection. The v0.1 profile and application settings remain untouched during migration. Client credentials stay with their clients. Do not share workspace files containing console IDs. The launcher records display and window geometry in `%LOCALAPPDATA%\Settee\launcher.log`; this helps diagnose failed positioning. Do not run Window Mover concurrently. The native helper logs selected process, actual and requested geometry, and Win32 errors. Use Ctrl+Alt+F10 to select a focused game window; Ctrl+Alt+F11 to stop the lock. If the helper has already exited, relaunch the profile. 

The Windows installer and scripts are unsigned. Review the source and checksums. For portable internet downloads, unblock the reviewed ZIP before extracting if required; do not change global execution policy.

## Development

- `src/platforms/`: reviewed adapter modules and source-field manifests.
- `src/Workspace.psm1`: validation, migration, launch capability checks, geometry and persistence.
- `src/Start-Settee.ps1`: DPI-aware launcher and video placement.
- `native/WindowMover.cs`: independently implemented background Win32 helper, compiled and bundled by CI.
- `src/Configure-Settee.ps1`: temporary local configuration bridge.
- `docs/`: public landing page and bundled local configurator.
- [Plugin contract](PLUGINS.md) · [Contributing](CONTRIBUTING.md)

On Windows:

```powershell
powershell -NoProfile -File .\tests\Profile.Tests.ps1
powershell -NoProfile -File .\tests\Workspace.Tests.ps1
powershell -NoProfile -File .\tests\NativeMover.Tests.ps1
node --test tests/config.test.js tests/workspace.test.js
powershell -NoProfile -File .\scripts\Build.ps1 -Version 0.3.0
```

GitHub Actions compiles and tests PowerShell, runs JS tests and builds an Inno Setup installer, portable ZIP and SHA-256 checksums. Version tags publish preview releases automatically. GitHub Pages is prepared but disabled until the repository is made public. No third-party binaries are redistributed.

MIT licensed, independent of Microsoft, Xbox, NVIDIA and Greenlight.
