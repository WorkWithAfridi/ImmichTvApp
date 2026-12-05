---
name: release-readiness
description: Use when preparing Android TV packaging, version bumps, signing, GitHub releases, Play Store submission, or release QA.
---

# Release Readiness

1. Read `docs/operations/releasing.md` and `docs/platforms/android-tv.md`.
2. Treat `pubspec.yaml` as the version source and check its value against the
   README and release notes.
3. Keep `applicationId`, Leanback launcher metadata, banner assets, and signing
   configuration intact unless the release explicitly migrates them.
4. Run Flutter analysis/tests and the release build. Run companion tests if its
   assets changed. Verify the generated APK checksum when using CI artifacts.
5. Complete physical TV and phone checks; do not substitute emulator/widget
   results for camera, permission, BLE, launcher, or playback hardware checks.
6. Update the release notes and privacy/store disclosures to match actual
   behavior. Never commit signing keys or credentials.
