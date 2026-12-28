# Engineering Context

Start here when working in the repository. This directory keeps durable
engineering context, platform constraints, decisions, and release artifacts.

## Read by task

- **Project behavior and architecture:** [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md)
- **Where code, tests, docs, and assets belong:** [REPOSITORY_LAYOUT.md](REPOSITORY_LAYOUT.md)
- **ZORA design system, TV metrics and components:** [design/DESIGN_SYSTEM.md](design/DESIGN_SYSTEM.md)
- **TV focus, remote keys and Back behavior:** [architecture/tv-focus.md](architecture/tv-focus.md)
- **Local development and verification:** [DEVELOPMENT.md](DEVELOPMENT.md)
- **Phone remote transports and open decisions:** [features/mobile-remote.md](features/mobile-remote.md)
- **Android TV launcher/package constraints:** [platforms/android-tv.md](platforms/android-tv.md)
- **Physical remote QA:** [quality/mobile-remote-qa.md](quality/mobile-remote-qa.md)
- **Release process:** [operations/releasing.md](operations/releasing.md)
- **Transport decisions:** [architecture/decisions/](architecture/decisions/)
- **Design tokens source and screen spec template:** [design/tokens.json](design/tokens.json), [design/SCREEN_SPEC_TEMPLATE.md](design/SCREEN_SPEC_TEMPLATE.md)

## Retained product artifacts

These files are inputs or records used outside day-to-day implementation, so
they stay separate from engineering guidance:

- [Privacy policy](PRIVACY_POLICY.md) stays at its established public path.
- [Version history](RELEASE_NOTES.md) and [Play Store release text](PLAY_STORE_RELEASE_NOTES.md) remain at their existing paths for release references.

The retired development checklist and phone-pairing plan duplicated current
code, decisions, or each other. Current behavior and remaining validation are
captured in the project context, feature notes, and QA guide instead. Do not
reintroduce a date-bound checklist as a second source of truth.
