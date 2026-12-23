# Settee

**One screen. Two adventures.**

Settee is a lightweight, local-first Windows launcher that places two independent gaming windows on one display. It started with a family playing together on an Xbox and a PC, using Greenlight as the Xbox video display and GeForce NOW for the PC game.

![Settee icon](docs/icon.svg)

> Early preview. The original prototype has been tried on a duplicated 4K display with 200% Windows scaling. The configurable version and installer need additional live testing.

## Quick start

1. Install [Greenlight](https://github.com/unknownskl/greenlight) and [GeForce NOW](https://www.nvidia.com/geforce-now/download/) separately. Sign in and verify they each work on their own.
2. Install Settee from [Releases](https://github.com/mtaylor/settee/releases) or extract the portable ZIP. If a release is not available yet, use the Actions build artifact or the source checkout.
3. Open **Configure Settee** from Start, or run `src/Configure-Settee.cmd` from source. Use the branded local web form, download the profile, then import the JSON when the launcher prompts. For default 50/50 layout you can skip configuration.
4. Open **Play Settee** from Start (or `src/Start-Settee.cmd`). Locate application executables only if automatic detection fails. The application paths are remembered.
5. Connect Greenlight to your Xbox if no auto-connect ID is configured, then start your game in GeForce NOW. The launcher positions both windows and exits.
6. If automatic game-window detection does not work, focus the GeForce NOW game and press **Ctrl+Alt+F10** while the launcher is waiting.

Windows 10/11, Windows PowerShell 5.1, a primary display, and ordinary non-elevated execution are required. No administrator rights, virtual controller driver, or background Window Mover process is needed. The third-party clients must be installed by the user. The installer and scripts are currently unsigned. Review source and checksums; if Windows PowerShell marks the portable script as an internet download, unblock only the reviewed file (or unblock the ZIP before extracting). Do not change global execution policy.

### Controller separation

Settee **does not route or emulate controllers**. The first supported scenario uses a controller connected to the Xbox and a separate controller connected to the PC. In Greenlight, turn off vibration, touch input, mouse and keyboard, and keyboard-to-gamepad emulation. Use the Xbox headset for audio if desired. Some games have reported held-button problems during Xbox remote play (see [Greenlight #1348](https://github.com/unknownskl/greenlight/issues/1348)); these settings are a workaround, not a guarantee. Test long holds in the actual game.

### Auto-connect Xbox

In Greenlight, look under **My Consoles** for the 16-character console ID. Enter it in the local configurator. Settee passes Greenlight's documented `--connect=ID` argument only on a fresh launch. If Greenlight is already running, connect manually. Do not share your personal profile or console ID.

## Configuration

Browser interface: open [docs/index.html](docs/index.html) locally; a future [GitHub Pages site](https://mtaylor.github.io/settee/) is staged but deliberately disabled while the repository is private. The same static assets are bundled in releases. No server, analytics, cookies, or account is required; the browser exports a local JSON file.

| Setting | Default | Description |
|---|---|---|
| Xbox side | Left | Swap the two players |
| Left pane width | 50% | 25–75%, physical-pixel layout |
| Borderless Xbox window | On | Remove Greenlight title bar and frame |
| Xbox console ID | Blank | Optional auto-connect; never uploaded |
| Automatic game detection | On | Detect the focused full-screen GFN game; use hotkey if ambiguous |
| Timeout | 20 min | 1–60 minutes |

Profiles live in `%LOCALAPPDATA%\Settee\profile.json`. Executable paths are stored separately in `applications.json`, never embedded in downloadable profiles. The original prototype's settings are migrated if available. To change executable paths, use **Change application paths**. Borderless changes apply to the currently running Greenlight instance; relaunch Greenlight to restore its original native border.

The launcher calculates pane sizes using physical pixels on the primary display; video aspect ratio and stream resolution remain controlled by the clients. The launcher does not split HDMI, capture or encode video, or make a single game support local co-op. If a game recreates its window or changes size after placement, rerun Settee and use the hotkey. Extended-display selection, arbitrary clients and automatic persistent placement are roadmap items.

## Project structure

- `src/`: PowerShell launcher, validated profile and geometry helpers, configuration import and Windows shortcuts.
- `src/platforms/`: reviewed platform adapters for Greenlight and GeForce NOW; see [plugin contract](PLUGINS.md).
- `docs/`: self-contained static web configurator and landing page.
- `installer/`: Inno Setup 6 per-user installer.
- `scripts/Build.ps1`: reproducible packaging command.
- `tests/`: PowerShell validation, parser and interop compilation checks; JS profile and geometry tests.
- `.github/workflows/`: build checks, tag-triggered prerelease packaging and opt-in site publication.

## Development

On Windows:

```powershell
powershell -NoProfile -File .\tests\Profile.Tests.ps1
node --test tests/config.test.js
powershell -NoProfile -File .\scripts\Build.ps1 -Version 0.1.0
```

Install [Inno Setup 6](https://jrsoftware.org/isinfo.php) to build locally; GitHub's Windows runner includes it. Builds produce an installer, portable ZIP and SHA-256 checksums in `dist/`. The GitHub Actions workflow builds on main/PRs; pushing a version tag such as `v0.1.0` publishes the validated artifacts as a prerelease. It does not publish on ordinary commits.

To enable GitHub Pages **when the repository is public and you are ready to publish**, choose Settings → Pages → GitHub Actions, then run **Publish Settee website**. Its job is guarded against private-repository deployment. The configurator also works directly from the installed copy.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for issue format, compatibility testing and supported extension points. The project is still private during initial testing; public contribution will be enabled when the owner decides to publish it.

License: [MIT](LICENSE). Settee is an independent community utility, not affiliated with Xbox, Microsoft, NVIDIA or Greenlight. Those applications and services retain their own licenses and terms. No third-party binaries are redistributed.
