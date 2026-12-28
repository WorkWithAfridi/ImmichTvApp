# Development Guide

## Toolchain

The Dart constraint is `^3.11.4` in `pubspec.yaml`. Use Flutter stable and check
`flutter doctor -v` when a platform build fails. Android builds use the Android
Gradle project under `android/`. iOS builds and signing require macOS/Xcode.

## Local setup

```sh
flutter pub get
flutter run
```

An accessible Immich server is needed for a live library. Use the repository's
exact demo URL documented in the root README to exercise sample content.

## Verification commands

```sh
flutter analyze
flutter test
flutter test test/widget_test.dart
npm test --prefix phone_companion
flutter build apk --debug
```

The full Flutter test suite is the normal check for app behavior. A focused test
path is useful while iterating. Run the companion tests when changing
`phone_companion/`. Run platform builds after changing plugins, manifests,
registrants, or native configuration.

`.github/workflows/ci.yml` runs the same checks on every pull request and push
to `master`: `lib` formatting, `flutter analyze` (infos don't fail it),
`flutter test`, a debug APK build and the companion tests. It publishes
nothing; releases come from `build-release-apk.yml`.

## Test patterns

- Widget tests should set a deterministic viewport and device-pixel ratio.
- For TV flows use `test/support/tv_harness.dart` (`pumpTv`: 1920 × 1080 at
  DPR 2, a 960 dp window like an Android TV) and assert focus with `focusedLabel`. Add
  phone portrait/landscape sizes when `MobileExperienceShell` behavior
  changes.
- Inject fake repositories/services; tests must not use a live Immich server.
- Cover arrows, Enter/Select, Back, pointer, and focus visibility when changing
  TV navigation.
- Add narrow unit tests for URL normalization, protocol parsing, platform
  selection, and other pure logic.
- Test Flutter and JavaScript companion command contracts against the shared
  strict remote-command schema when changing remote payloads.
- Physical camera, Bluetooth, Wi-Fi isolation, TV launchers, and native
  permission prompts require the platform checklist; widget tests do not prove
  those behaviors.

## Platform notes

- `pubspec.yaml` is the dependency and companion-asset manifest. After plugin
  changes, inspect generated registrants and build each supported native
  target available on the host.
- BLE advertising is not guaranteed on Android TV. Test runtime capability and
  ensure TV Server remains a fallback.
- Keep iOS purpose strings in `ios/Runner/Info.plist` synchronized with actual
  camera/Bluetooth/local-network access.
- Android target SDK is currently API 36. Revisit `ACCESS_LOCAL_NETWORK` before
  targeting API 37+; see [Android TV platform notes](platforms/android-tv.md).
