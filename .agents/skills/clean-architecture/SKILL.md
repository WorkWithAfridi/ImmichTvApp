---
name: clean-architecture
description: Use when adding a screen, ViewModel, repository, preference, platform channel or use case, when moving code between layers, or when reviewing a change for Clean Architecture and MVVM boundaries.
---

# Clean Architecture + MVVM

Layers, inner to outer. Each may import only layers to its left:

| Layer | Lives in | May use |
| --- | --- | --- |
| Domain | `core/domain/`, `features/*/domain/` | Dart, `equatable`, `dart:ui` values, `foundation` listenables |
| Data | `features/*/data/`, `platform/*/` | Domain, `core/network`, plugins (Dio, storage, channels) |
| Presentation | `features/*/presentation/`, `core/design_system/`, `core/tv/` | Domain, ViewModels, widgets |
| Composition | `lib/app.dart`, `lib/main.dart`, `system_screensaver_loader.dart` | Everything: builds data objects and provides them |

`test/architecture/layering_test.dart` enforces these rules; run it with any
move across layers.

## Adding behaviour

1. **Contract first.** Put an abstract repository or port in `core/domain/`
   when several features use it, or in `features/<f>/domain/` when one owns
   it. Add a null object (`InMemory…`, `Unsupported…`, `Unavailable…`) next to
   it for tests and unsupported platforms.
2. **Implementation in data.** API-backed code goes in `features/<f>/data/`
   (Dio only via `ImmichDioFactory`). Plugin, channel and storage code goes in
   `platform/<capability>/`. Secrets follow the `profile-storage` skill.
3. **Provide it once.** Register it as a `RepositoryProvider` in `lib/app.dart`
   with a constructor parameter for overriding, and add a fake in
   `test/support/tv_harness.dart` `libraryProviders`.
4. **ViewModel owns the behaviour.** A Cubit named `*ViewModel` in
   `presentation/view_models/` with an immutable Equatable state. It gets
   repositories through its constructor and catches failures, turning them
   into state or a returned message (`AppException.message`, otherwise a plain
   fallback). Never default a constructor parameter to a `platform/` class.
5. **Widgets render and forward.** A widget may `context.read` a repository
   only to construct a ViewModel. It calls ViewModel methods, renders state,
   and owns UI-only concerns: focus, controllers, navigation, snackbars and
   dialogs. Navigation results (a session popped from a route) come back to
   the screen, which hands them to the next ViewModel.
6. **Use cases only when shared.** Add one in `domain/` (for example
   `ScreensaverFeed`, `SlideshowPageLoader`) when two or more ViewModels or
   entry points need the same logic.

## Accepted exceptions

Import exceptions are listed with reasons in the test's `_allowed` map: web
player plumbing in the viewer, and web image bytes in
`AuthenticatedAssetImage`. Fix the code before adding an entry. The test
fails on a stale entry. Widgets may also call
`AssetImageRepository.prefetchImages` directly: it warms a rendering cache
and holds no screen state.

## Review checklist

- `rg "context.read<\w+(Repository|Preferences|Input|Screensaver)>" lib` shows
  only ViewModel construction or prefetch.
- No `presentation/` file imports `data/` or `platform/`. Nothing under
  `domain/` imports Flutter UI, `flutter_bloc` or plugins.
- Each new ViewModel has unit tests through fakes, and screens keep their
  widget tests (see `flutter-testing`).
- `flutter analyze` and `flutter test` pass.
