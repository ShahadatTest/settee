# Settee

**One screen. Two adventures.**

Settee is a local-first Windows launcher that arranges independent gaming sources on one display, so you can play together using separate devices and controllers. 

![Settee icon](docs/icon.svg)

## Get started

1. Install [Greenlight](https://github.com/unknownskl/greenlight) and/or [GeForce NOW](https://www.nvidia.com/geforce-now/download/) separately.
2. Install [Settee](https://github.com/mtaylor/settee/releases) or extract the portable ZIP. The interactive installer offers to launch Settee when setup completes (enabled by default).
3. Open **Settee** from Start, or run **Settee.exe** in the portable folder. Your default profile is displayed first in a window sized to 90% of the available display area.
4. Choose **Settings** to select one of six arcade themes and configure sources and **Profiles** to create or edit layouts.
5. Select **Play** to start the session. In compatibility mode the independent sources cover the selected display; Alt-Tab to Settee to manage the session. In embedded mode press **Esc** to reveal the title bar and gameplay menu; use **Main menu** for configuration and the fullscreen button to hide controls again. The source menu provides open/reconnect and close controls.
6. Choose **Profiles** or **Settings** during gameplay without ending the session; **Return to game** resumes it. **End session** or closing Settee requests graceful closure of the selected clients.

Settee is a single x64 Windows desktop application with a local WebView2 configuration interface. The private loopback configuration bridge is started and stopped by the desktop process; no external browser is needed. The default profile and source settings are persisted as before. The Microsoft Edge WebView2 Runtime must be installed (normally included with Windows 11; available from [Microsoft](https://developer.microsoft.com/microsoft-edge/webview2/)). No Electron or external GFNWindowMover is needed.

Compatibility is the default: clients are independent, borderless windows covering the selected display panes while Settee remains a normal configuration window behind them. Alt-Tab to Settee to return to the games or end the session. Embedded mode is available under Settings → Window management as an experimental alternative. End the current session and start it again to switch modes. Settee coordinates minimise, restore, resize and close in either mode; independent clients may still have their own taskbar entries. If SetParent fails, Settee requests conventional borderless placement as a compatibility fallback; that client may still have its own taskbar entry. GeForce NOW window detection no longer requires a fullscreen or foreground streaming window, and follows a replacement window when one appears. Escape is detected using non-intercepting polling only during fullscreen play and only when Settee or its sources own the foreground. The game may receive Escape too; if a very short tap is missed, briefly hold Escape. Settee does not install a system-wide keyboard hook. Actual third-party game rendering and controller behavior under cross-process embedding still require live testing; DPI mode changes may affect some clients.

## Sources and profiles

Sources store plugin-specific settings; profiles reference those source IDs. Edit a source once and reuse it across layouts. Save single, side-by-side, stacked or four-pane layouts. The two-pane layouts support 25–75% split ratios. Previews assume 4K; actual geometry follows the Settee window dimensions.

Current preview: one Greenlight and one GeForce NOW instance can be launched simultaneously. Single-source and stacked placement are implemented but need live client testing. Leave unused panes empty; each currently supported adapter can occupy one pane, including in a four-pane layout. Multi-monitor selection and additional concurrent clients are roadmap items.

### Xbox

Use the source setup action to open Greenlight and sign in via its own UI. Enter a 16-character console ID from My Consoles, or leave it blank and start the stream manually. Greenlight accepts the documented `--connect=ID` option on a fresh launch only; if already open, select your console manually. Automatic console discovery and Microsoft-account selection are not implemented; no passwords or tokens are collected by Settee.

### Controllers and compatibility

Settee does not route controllers, change game/account entitlements, capture HDMI or implement in-game co-op. Keep the Xbox controller attached to the Xbox and your other controller on the PC. In Greenlight, disable keyboard-to-gamepad emulation, vibration, touch and mouse/keyboard input if needed; test held buttons in the actual game. Source apps are installed separately. Windows 10/11 x64, PowerShell 5.1, .NET Framework 4.8, WebView2 Runtime and ordinary user privileges are expected.

## Data and troubleshooting

`%LOCALAPPDATA%\Settee\workspace.json` stores sources, profiles and default selection. The v0.1 profile and application settings remain untouched during migration. Client credentials stay with their clients. Do not share workspace files containing console IDs. The launcher records display and window geometry in `%LOCALAPPDATA%\Settee\launcher.log`; this helps diagnose failed positioning. Do not run Window Mover concurrently. The native helper logs selected process, actual and requested geometry, and Win32 errors. Use Ctrl+Alt+F10 to select a focused game window if automatic detection is disabled. For a connection failure, use the Sources menu to reopen the client. 

The Windows installer and scripts are unsigned. Review the source and checksums. For portable internet downloads, unblock the reviewed ZIP before extracting if required; do not change global execution policy.

## Development

- `src/platforms/`: reviewed adapter modules and source-field manifests.
- `src/Workspace.psm1`: validation, migration, launch capability checks, geometry and persistence.
- `src/Start-Settee.ps1`: DPI-aware launcher and video placement.
- `native/NativeDock.cs`: independent cross-process window embedding and positioning.
- `src/Configure-Settee.ps1`: temporary local configuration bridge.
- `docs/`: public landing page and bundled local configurator.
- [Plugin contract](PLUGINS.md) · [Contributing](CONTRIBUTING.md)

On Windows:

```powershell
powershell -NoProfile -File .\tests\Profile.Tests.ps1
powershell -NoProfile -File .\tests\Workspace.Tests.ps1
powershell -NoProfile -File .\tests\NativeMover.Tests.ps1
node --test tests/config.test.js tests/workspace.test.js
powershell -NoProfile -File .\scripts\Build.ps1 -Version 0.3.6
```

GitHub Actions compiles and tests PowerShell, runs JS tests and builds an Inno Setup installer, portable ZIP and SHA-256 checksums. Version tags publish preview releases automatically. GitHub Pages is prepared but disabled until the repository is made public. No third-party binaries are redistributed.

MIT licensed, independent of Microsoft, Xbox, NVIDIA and Greenlight.
