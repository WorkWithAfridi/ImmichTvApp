# Repository Instructions

## Product

Immich TV is a TV-first, read-only Flutter client for self-hosted Immich
libraries. Android TV / Google TV is the primary display target. Compact native
Android and iOS layouts also expose a QR-paired phone remote. Web and desktop
builds remain supported where platform plugins allow them.

For domain and data-flow context, see [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md).
For source placement, see [docs/REPOSITORY_LAYOUT.md](docs/REPOSITORY_LAYOUT.md).
Read deeper docs only when they match the task: architecture decisions,
feature notes, platform guidance, or release guidance are indexed in
[docs/README.md](docs/README.md).

## Source conventions

- Keep shared entities and repository contracts in `lib/src/core/domain/`, and
  errors, config, network setup and services elsewhere under `lib/src/core/`.
- Keep features in `lib/src/features/<feature>/` as `presentation/` (screens,
  widgets, `view_models/`), `domain/` and `data/`. ViewModels are Cubits with
  immutable state; keep business logic out of widgets. Layer rules are in the
  `clean-architecture` skill and enforced by `test/architecture/`.
- Keep the ZORA design system in `lib/src/core/design_system/` and TV focus
  infrastructure in `lib/src/core/tv/`.
- Keep platform-specific adapters under `lib/src/platform/<capability>/`.
- Mirror source domains under `test/`; use `test/integration/` for flows across
  app stages.
- Prefer constructor injection so widget tests can use fakes. Keep HTTP client
  creation behind `ImmichDioFactory` and preserve `ServerConfig` URL behavior.

## Product invariants

- Every feature must work with a D-pad remote alone, with visible focus;
  keep pointer support. Follow
  [docs/architecture/tv-focus.md](docs/architecture/tv-focus.md) (regions,
  initial focus, Back walks outward).
- Build UI with ZORA tokens and components (dark only, grayscale, one TV
  layout on a 1280 × 720 dp canvas); no raw colours or sizes in features. See
  [docs/design/DESIGN_SYSTEM.md](docs/design/DESIGN_SYSTEM.md) and the
  `zora-studio` skill.
- Keep library operations read-only. Authentication and media access stay
  behind repositories and Immich server APIs.
- Keep profile metadata in `SharedPreferences` and secrets in platform secure
  storage. Never log passwords, API keys, tokens, QR bootstrap values, or BLE
  session values.
- Phone pairing and remote control are optional. TV keyboard entry and the
  regular TV browsing flow must continue to work without phone permissions,
  network access, or BLE advertising.
- The Wi-Fi companion and BLE remote are currently unencrypted at the app
  layer. Do not describe either as secure transport or silently change the
  protocol; see [docs/features/mobile-remote.md](docs/features/mobile-remote.md).

## Verification

Use the focused test for a narrow change. Run these for user-visible Flutter
behavior or navigation/state changes:

```sh
flutter analyze
flutter test
npm test --prefix phone_companion
```

Run platform builds when changing platform setup or plugins. Physical Android
TV, Android phone, and iOS checks are documented in
`docs/quality/mobile-remote-qa.md` and cannot be replaced by widget tests.

## Agent skills

Repo-specific reusable workflows live under `.agents/skills/<name>/SKILL.md`.
Use a skill when its description matches the task; keep this file as concise,
always-relevant repository guidance. Do not create a second roadmap or duplicate
the same project facts across several docs.
