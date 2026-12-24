# Contributing to Settee

Thanks for helping build Settee! The project is public and licensed under [MIT](LICENSE). Bug reports, compatibility testing, documentation, feature suggestions and new adapters are all welcome.

The first goal is a reliable two-window setup for Greenlight and GeForce NOW on Windows. Do not expand scope at the cost of the simple default flow.

## Get involved

1. Browse [good first issues](https://github.com/mtaylor/settee/labels/good%20first%20issue), [help wanted](https://github.com/mtaylor/settee/labels/help%20wanted), or the [roadmap](ROADMAP.md). Open an issue to describe your idea before substantial changes.
2. For code or documentation changes, [fork Settee](https://github.com/mtaylor/settee/fork) and create a branch for your change.
3. Run the applicable tests in the [README](README.md), noting any manual Windows testing you performed.
4. Open a pull request against `main`. Explain the change and any limitations. Contributions are made under the project's MIT licence.

For new gaming clients, start with the [plugin contract](PLUGINS.md).

## Reproduce first

Report Windows version, GPU, display resolution, Windows scaling, duplicate vs extended displays, app versions, chosen layout, steps, and whether Ctrl+Alt+F10 works. Never post account credentials, console IDs, personal paths, full logs with tokens, or identifiable screenshots.

## Development

- Keep profile validation consistent in `src/Profile.psm1` and `docs/config.js`; add tests for changes.
- Keep positioning logic DPI-aware and do not move unrelated application windows. Avoid elevated execution and force-killing processes.
- Do not inject controller input or add background tracking by default.
- Use small pull requests; document real Windows manual testing separately from CI parsing.
- Test 1080p and 4K, 100% and 200% scaling, 50/50 and asymmetric ratios, swapped sides, automatic detection and hotkey fallback.
- Run the commands in README. CI verifies pure geometry, profile validation, PowerShell syntax, interop compilation and packaging. It does not authenticate to gaming services or run a real game.

## Roadmap

- Dedicated display selector for extended monitors and unusual DPI combinations.
- Additional remote-play and local gaming adapters using the [plugin contract](PLUGINS.md).
- Configurable keyboard/gamepad isolation where the underlying client supports it.
- Optional persistent layout restoration; tray mode only if needed.
- Authenticode signing and richer compatibility test matrix.

Do not claim a new game or client is supported until there is a reproducible test.
