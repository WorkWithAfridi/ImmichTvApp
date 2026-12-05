# Android TV / Google TV Platform Notes

Android TV / Google TV is the primary display target. Keep these packaging
contracts intact when changing plugins or platform configuration.

## Manifest and launcher

The source manifest is `android/app/src/main/AndroidManifest.xml`:

- `android.software.leanback` is optional, so the same application can install
  on phones and TV devices.
- Touchscreen, camera, Bluetooth, and other optional hardware features must not
  be marked required when the TV product can still work without them.
- `MainActivity` advertises both `LAUNCHER` and `LEANBACK_LAUNCHER`.
- `android:banner` points to `@drawable/tv_banner`; maintain all density assets
  listed in `android/app/src/main/res/drawable-*/tv_banner.png` at their
  documented 16:9 dimensions.
- `android:resizeableActivity="true"` supports large-screen/window layouts.
- `android:usesCleartextTraffic="true"` currently allows users to connect to
  self-hosted Immich servers over HTTP. It does not encrypt the app's local
  pairing/remote server.
- The application ID `com.workwithafridi.immichtv` is a store identity. Do not
  change it without a migration and listing plan.

BLE and camera permissions come from the Flutter plugins and are runtime
requested. Keep Bluetooth and camera hardware declarations optional; a phone
remote is not required to use the TV app. Runtime checks must explain when TV
BLE peripheral advertising is unsupported.

## Build and signing

```sh
flutter pub get
flutter build apk --release
flutter build appbundle --release
```

`version:` in `pubspec.yaml` is the version source. `android/key.properties` is
local-only and ignored; do not commit keystores or signing credentials. See
[`../operations/releasing.md`](../operations/releasing.md) for release
automation.

## Android local-network permission horizon

The current Android target resolves to API 36. Android's API 37 guidance adds
`ACCESS_LOCAL_NETWORK` for direct local TCP access. Before raising the target to
37 or above, verify the current platform guidance and implement/request the
permission for TV Server mode. Permission denial should leave BLE or TV-side
keyboard flows available where possible.

## Hardware validation

Install on at least one physical Android TV / Google TV before release and
verify:

1. The app appears on the home screen with the expected name and banner.
2. Cold start reaches onboarding or saved-profile selection.
3. Remote arrows, Select/Enter, and Back navigate all TV surfaces without
   losing visible focus or trapping focus in a scroll view.
4. The on-screen keyboard works for onboarding and PIN entry.
5. Photo, video, slideshow, and HLS fallback remain usable from the remote.
6. A constrained network shows recovery/offline feedback instead of a blank
   screen.
7. Phone pairing and BLE advertising are validated using
   [`../quality/mobile-remote-qa.md`](../quality/mobile-remote-qa.md).
