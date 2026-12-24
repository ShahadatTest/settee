# Settee roadmap

Settee is an early-stage, community-driven Windows gaming utility. This roadmap describes areas to explore, not release commitments or confirmed new platform support.

## Available today

- Xbox Remote Play through Greenlight and GeForce NOW through the Windows client, one instance of each.
- Reusable gaming sources, layout profiles, arcade themes and session management.
- Compatibility mode (independent borderless windows), with experimental embedding.

## Next: make the existing experience reliable

- [#2 — Document tested Xbox and GeForce NOW setups](https://github.com/mtaylor/settee/issues/2) — good first issue
- [#7 — Improve display and DPI handling](https://github.com/mtaylor/settee/issues/7)
- Improve onboarding and troubleshooting based on reproducible community feedback.

## Expand platform support

- [#3 — Minimal platform adapter walkthrough](https://github.com/mtaylor/settee/issues/3) — good first issue
- [#4 — Investigate Moonlight / Sunshine](https://github.com/mtaylor/settee/issues/4)
- [#5 — Investigate PlayStation Remote Play via chiaki-ng](https://github.com/mtaylor/settee/issues/5)
- Later candidates: native Windows games, multiple Xbox streams, additional remote-play clients and Steam Remote Play. Feasibility and client constraints need verification.

## Improve input and presentation

- [#6 — Investigate independent controller input per pane](https://github.com/mtaylor/settee/issues/6)
- Explore better embedded-mode input responsiveness, multi-monitor layouts and ultrawide aspect ratios.
- Explore automatic console discovery through supported provider interfaces.

## Help us shape it

[Suggest a feature or report a bug](https://github.com/mtaylor/settee/issues/new) · [Good first issues](https://github.com/mtaylor/settee/labels/good%20first%20issue) · [Help wanted](https://github.com/mtaylor/settee/labels/help%20wanted) · [Contribution guide](CONTRIBUTING.md) · [Platform adapter contract](PLUGINS.md)

Tested platform support matters more than the number of integrations. Keep changes small, preserve the default two-source flow, and clearly distinguish investigation from supported functionality.
