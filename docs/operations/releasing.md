# Release Process

This is the engineering release guide for the GitHub/Android distribution.
Automation lives in `.github/workflows/build-release-apk.yml` and is the source
of truth for exact CI behavior.

## Version and release behavior

- `version:` in `pubspec.yaml` is `<major>.<minor>.<patch>+<build>` and is the
  version source for Android/iOS build metadata.
- Bump the build number for every release build. Update `README.md`'s current
  version and add user-facing context to
  [`../RELEASE_NOTES.md`](../RELEASE_NOTES.md).
- Pushes to `master` build and publish GitHub release assets. A changed version
  creates a versioned tag/release; other master pushes publish commit-specific
  prereleases. A pushed `v*` tag is validated against `pubspec.yaml`.
- Release automation builds the APK, checksum, metadata, and generated release
  notes. The checked-in Play Store text is
  [`../PLAY_STORE_RELEASE_NOTES.md`](../PLAY_STORE_RELEASE_NOTES.md) for the current 3.1.0 listing.

## Before release

### Code and configuration

- [ ] `flutter analyze` has no warnings or errors; track info-level SDK notices
  separately.
- [ ] `flutter test` passes.
- [ ] `npm test --prefix phone_companion` passes if companion assets changed.
- [ ] `flutter build apk --release` succeeds.
- [ ] Version/build number are updated, and release notes reflect user-visible
  changes.
- [ ] No debug profiling flag is enabled in the shipped build.
- [ ] Android signing configuration is available for store uploads and matches
  the expected signing key.

### Device and screenshots

- [ ] Follow [Android TV platform notes](../platforms/android-tv.md) on physical
  hardware.
- [ ] Complete [mobile remote device QA](../quality/mobile-remote-qa.md) for
  each phone/TV transport intended for release.
- [ ] Verify TV navigation, on-screen keyboard, playback, HLS fallback,
  slideshow, sign-out, and recovery on constrained networks.
- [ ] Capture TV screenshots at 1920x1080 for onboarding, profile picker,
  timeline, browsing views, viewer, slideshow, settings, and offline state.
  Listing captures use the demo profile only and live in
  `assets/brand/screenshots`; see [brand assets](../../assets/brand/README.md).
- [ ] Capture a phone screenshot where the release listing requires one.
- [ ] Confirm privacy policy and Play Store disclosure match actual permissions
  and data flows.

## Store and GitHub submission

1. Download the GitHub release bundle and verify the APK checksum:

   ```sh
   sha256sum -c ImmichTV.v3.1.0-26.apk.sha256
   ```

2. Upload the APK or App Bundle to the Play Console and confirm Android TV /
   Google TV compatibility.
3. Update listing screenshots, TV banner, description, data safety, and the
   privacy-policy URL. The icon, feature graphic, TV banner and showcase
   images are in `assets/brand/play`.
4. Paste the current Play Store text from
   [`../PLAY_STORE_RELEASE_NOTES.md`](../PLAY_STORE_RELEASE_NOTES.md). Use the full
   [`../RELEASE_NOTES.md`](../RELEASE_NOTES.md) history as reference.
5. Use staged rollout where available and monitor crash reports/reviews before
   wider release.

## After release

- [ ] Confirm the GitHub release/tag, APK checksum, and metadata.
- [ ] Confirm the Play listing shows the intended version, banner, and
  screenshots.
- [ ] Record follow-up work for a later version; never reuse a build number.

## Signing and local build

`android/key.properties` and keystore files are intentionally untracked.
Without them a release build is unsigned and will not install. Locally, keep
the upload key in `android/signing/` and point `key.properties` at it. The
release workflow writes both from the repository secrets
`ANDROID_KEYSTORE_BASE64`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD` and
`ANDROID_KEY_ALIAS`, and it fails rather than publish an unsigned or
debug-signed APK.
See [Android TV platform notes](../platforms/android-tv.md) for the packaging
contract.
