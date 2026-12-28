# Repository Layout

Use the existing feature boundaries before adding new top-level structure.

```text
.
├── .agents/skills/<workflow>/SKILL.md   # Optional repeatable agent workflows
├── AGENTS.md                            # Always-relevant repo instructions
├── assets/                              # App imagery and other bundled media
├── docs/                                 # Engineering context and retained artifacts
├── lib/
│   ├── app.dart                          # Dependency wiring, theme, TV root
│   ├── main.dart                         # Startup and cache setup
│   └── src/
│       ├── app/                          # App shell: maps the app stage to a screen
│       ├── core/
│       │   ├── design_system/            # ZORA tokens, foundations, theme, components
│       │   ├── domain/                   # Shared entities and repository contracts
│       │   ├── tv/                       # Key map, focus regions, canvas, shelf
│       │   └── config/, network/, errors/, logging/, services/ ...
│       ├── features/<feature>/
│       │   ├── presentation/             # Screens, widgets, view_models/
│       │   ├── domain/                   # Feature rules and pure helpers
│       │   └── data/                     # API-backed repository implementations
│       └── platform/<capability>/        # Platform adapters
├── phone_companion/                      # TV-hosted static web companion
├── test/
│   ├── integration/                      # Cross-stage user flows
│   └── src/<mirrored-domain>/            # Focused unit and widget tests
├── android/, ios/, web/, linux/, macos/, windows/ # Platform projects
└── pubspec.yaml                          # Flutter package, dependencies, asset manifest
```

## File placement

- Put a new model or repository interface in `lib/src/core/` only if multiple
  features own/use it. Otherwise keep it within the owning feature.
- Put a feature's ViewModel (a Cubit named `*ViewModel`) and its immutable
  state in `features/<name>/presentation/view_models/`, screens and widgets in
  `presentation/` (`widgets/` for pieces), pure rules in `domain/`, and
  API-backed repositories in `data/`. Add a use case only when logic is shared
  by several ViewModels.
- Put design tokens and cross-feature components in
  `lib/src/core/design_system/` and TV focus infrastructure in
  `lib/src/core/tv/`. Keep feature-specific widgets with the feature.
- Put a platform implementation behind a conditional import or platform
  adapter in `lib/src/platform/`; do not add `Platform.is...` decisions to
  reusable UI unless existing architecture requires it.
- Mirror `lib/src` domains under `test/src`. Keep tests close to one behavior;
  use `test/integration` for the full stage path.
- `phone_companion/` assets are individually listed in `pubspec.yaml` and served
  by `IoPhonePairingService`. Keep the bundle list, companion page, command
  protocol, and Node tests in sync.
- Keep Android/iOS capability declarations and purpose strings in the platform
  projects. Runtime availability still needs to be checked in code.
- Store repo-specific agent workflows as
  `.agents/skills/<skill-name>/SKILL.md` with `name` and `description` YAML
  frontmatter. Keep persistent instructions in root or narrowly scoped
  `AGENTS.md` files; do not use a non-discoverable skill index as a substitute.
- Documentation folders group by purpose: `architecture/`, `features/`,
  `platforms/`, `quality/`, and `operations/`. Public privacy and release-note
  artifacts stay at their established `docs/` paths to preserve external links.

## Naming and file conventions

- Keep Dart files `snake_case.dart`; use existing feature terminology and avoid
  generic files such as `utils.dart`.
- Tests use `<source_or_behavior>_test.dart` and should state user-visible
  behavior in the test description.
- Use Markdown for concise durable context. Date-specific status belongs in a
  feature handoff only while it remains useful; update or remove stale status
  instead of appending progress logs.
- `*.part.dart` is used by a few large existing screens to split a Dart library.
  Do not introduce `part` files for new features by default; prefer normal
  imports and smaller widgets.

## Generated and local files

`.gitignore` excludes Flutter build output, package caches, coverage, logs,
platform build artifacts, and local Android signing secrets. Do not commit
`.dart_tool/`, `build/`, `.pub-cache/`, keystores, `android/key.properties`, or
local machine configuration. Generated plugin registrants are tracked when
dependencies change, because platform builds consume them.

The repo-level skill convention follows the documented Codex layout of
`AGENTS.md` plus `.agents/skills/` workflows:
[OpenAI Codex OSS workflow](https://developers.openai.com/blog/skills-agents-sdk).
