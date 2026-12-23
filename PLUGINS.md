# Platform adapters

Settee's layout engine is independent of the two supported clients. Built-in platform adapters describe client discovery, launch and window identification, instead of embedding those details in the core. The first pair is `greenlight` (video) and `geforcenow` (interactive game).

## Contract v1

A PowerShell module in `src/platforms/` exports `Get-PlatformAdapter`, returning a hashtable with:

| Member | Description |
|---|---|
| Id | Stable lowercase identifier matching the reviewed registry |
| DisplayName | Name shown in documentation and feedback |
| Role | `video` or `game` for the currently supported mixed-client workflow |
| ProcessName, ExecutableName | Name without .exe for discovery and trusted file selection |
| CandidatePaths(root) | Returns possible installed executable paths |
| LaunchArguments(profile) | Returns individual validated arguments (not a shell command) |
| MatchesProcess(name) | True only for the client's own process |
| StripNativeBorder | Whether the display client supports native frame removal |
| IsHomeWindow(window) | Optional for video, required for game; matches app home/catalogue |
| TestGameWindow(window,full,zoomed,seenWindowedHome) | Required for game; conservative detection of a focused ready-to-place window |

Window records contain Handle, Title, Rect and Name. The core owns physical-pixel geometry, hotkey, move/resize and lifecycle; adapters must not move unrelated windows, capture controllers, install software, elevate privileges, or collect credentials.

## Add a platform

1. Create a module implementing the contract and declare it in the explicit registry in `src/Platforms.psm1`.
2. Extend the allowed profile role combinations in the PowerShell and JavaScript validators, and add selectors/settings in the configurator when appropriate.
3. Add unit and compatibility tests, including any needed launch-argument validation. Test the actual client on Windows at both 100% and 200% DPI, and report how you detect the game window.
4. Submit a pull request. Do not mark a client supported until it works in a real test.

In v0.1 only the two built-in adapters are selectable. The registry deliberately does **not** load arbitrary downloaded PowerShell or module paths from profiles. Runtime third-party plugin installation, two equivalent roles, dynamic UI fields, and more layouts are future extension points. This preserves a small attack surface while making reviewed community contributions possible.
