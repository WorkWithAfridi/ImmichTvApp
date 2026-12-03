# Mobile Remote Feature Handoff

Updated: 2026-12-03  
Branch: `feature/mobile-remote`  
Base: `master` at `70c4b05` (`docs: add Play Store release notes for 2.0.0`)

This document captures the current design and implementation so another agent
can resume the mobile remote work without reconstructing the product decisions.

## Product intent

Immich TV remains the same Flutter app and codebase. Compact Android and iOS
phone layouts show a **TV / Remote** switch. The remote is available before
Immich sign-in so a phone only needs to scan the TV pairing QR. Larger Android
layouts, Android TV, desktop, and web keep their existing shell.

The remote uses a large touch D-pad with a center **OK**, Back, text entry, and
playback controls. Text controls appear only while the TV reports that a text
field has focus. TV settings choose the remote transport before the QR is
shown:

- **TV Server**: phone and TV communicate over the TV's local Wi-Fi HTTP
  server.
- **Bluetooth**: the QR bootstraps discovery, then the phone connects directly
  to the TV over BLE GATT.

The QR determines which transport the phone uses. Bluetooth is optional on the
TV; unsupported BLE advertising must leave TV Server available.

## Decisions already made

- BLE GATT, not Bluetooth Classic.
- Android and iOS are the phone platforms.
- Keep QR bootstrap for BLE, then connect over BLE.
- Bluetooth is a user-selectable TV mode.
- Show phone text controls only while a TV text field is focused.
- Keep the phone-only toggle to native Android/iOS compact form factors, using
  the shortest viewport side rather than portrait orientation alone. This also
  permits phone landscape while excluding tablets and TVs.
- Keep Wi-Fi and BLE remote commands in the existing `RemoteCommand` contract
  and route them through the existing TV action controller.

## Implementation map

- `lib/src/app_shell.dart` wraps the current application stage in
  `MobileExperienceShell`; the phone remote is available from onboarding and
  profile selection as well as after sign-in.
- `lib/src/features/remote_pairing/mobile_experience_shell.dart` owns the
  phone-only TV / Remote switch.
- `phone_form_factor.dart` gates the shell to compact native Android/iOS.
- `phone_remote_screen.dart` scans a QR, parses its transport, and connects
  through the Wi-Fi client or BLE channel.
- `phone_remote_invitation.dart` validates both TV Server and BLE invitation
  formats.
- `phone_remote_client.dart` implements the native Wi-Fi remote pairing,
  command sequence, status polling, and disconnect behavior.
- `phone_remote_dashboard.dart` implements the D-pad, OK, Back, playback, and
  focus-aware text controls.
- `ble_remote_channel.dart` wraps BLE central/peripheral plugins and bounded
  message framing for ATT-sized writes/notifications.
- `pairing_service.dart`, `pairing_service_io.dart`, and
  `pairing_service_stub.dart` provide the TV mode choice, QR payload, BLE host,
  command routing, and text-focus status.
- `remote_command_controller.dart` observes Flutter focus and shares text
  entry state with the selected transport.
- `phone_pairing_dialog.dart` exposes TV Server/Bluetooth selection and
  Bluetooth capability/permission errors.
- `phone_companion/app.js`, `index.html`, and `styles.css` make the hosted
  companion text controls follow the same focus status and label its center
  action **OK**.
- `android/app/src/main/AndroidManifest.xml` declares BLE/camera as optional
  hardware features. Plugin manifests contribute runtime Bluetooth and camera
  permissions.
- `ios/Runner/Info.plist` describes camera, Bluetooth, and local-network use.
- `docs/PHONE_REMOTE_QA.md` has the physical-device checklist.

## R&D notes

- `flutter_ble_central` `^1.1.1` and `flutter_ble_peripheral` `^3.2.0` are used
  for phone central and TV peripheral support. `mobile_scanner` `^7.5.0` scans
  the TV pairing QR. The exact resolved versions live in `pubspec.lock`.
- BLE host support is queried at runtime. A TV can have a BLE radio but still
  lack peripheral/advertising support; the UI must treat this as optional and
  point the user to TV Server.
- GATT payloads are framed because platform ATT writes/notifications have
  small payload limits. The framing codec is tested for ordering, malformed
  frames, oversize messages, and recovery from an incomplete frame sequence.
- iOS local network use has an explicit `NSLocalNetworkUsageDescription`.
  Apple guidance: <https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy>.
- The current Android target SDK is 36. Android's current guidance says the
  new `ACCESS_LOCAL_NETWORK` runtime permission is required when targeting API
  37+, not 36 or lower. Recheck and implement that permission before raising
  the target SDK: <https://developer.android.com/privacy-and-security/local-network-permission>.

## Security and known limitations

- Neither the local Wi-Fi remote nor the BLE remote transport encrypts remote
  command traffic. The BLE QR bootstrap/session tokens are bearer secrets; keep
  the QR private and stop the pairing session when finished. The README calls
  this out. A security review and a decision on authenticated/encrypted BLE
  handshaking are still required before calling this production-secure.
- The HTTP remote and BLE channel are foreground-oriented. Background BLE
  operation is not implemented.
- BLE multi-central behavior depends on TV hardware and the peripheral plugin;
  the current device checklist validates at least one phone per session.
- Android builds were verified on Windows; iOS packaging was not built here
  because Xcode/macOS is required.
- No physical Android TV/phone/iPhone pairing has been completed yet. Runtime
  permission prompts, camera scanning, advertising, reconnect behavior, and
  text-focus transitions still need device validation.
- The debug universal APK is large (about 184 MiB); it is installable for
  testing. Build a split-per-ABI or signed release artifact if distribution is
  needed.

## Verification at handoff

- `flutter test`: 233 test cases passed.
- `npm test --prefix phone_companion`: 13 tests passed.
- `flutter analyze`: no warnings or errors. Remaining analyzer output consists
  of informational SDK notices, primarily deprecated Flutter APIs.
- `flutter build apk --debug`: succeeded. Output:
  `build/app/outputs/flutter-apk/app-debug.apk`.
- `git diff --check`: passed.
- The physical-device matrix is pending; follow
  [`PHONE_REMOTE_QA.md`](PHONE_REMOTE_QA.md).

## Suggested next steps

1. Install the debug APK on an Android phone and an Android TV. Follow the
   Wi-Fi and BLE sections in `PHONE_REMOTE_QA.md`.
2. Build/run the same branch on an iPhone and verify camera, Bluetooth, and
   local-network prompts plus QR parsing and BLE GATT interoperability with
   Android TV.
3. Fix hardware-specific issues, especially Android TV BLE peripheral
   advertising support and iOS central permissions/reconnect behavior.
4. Decide whether BLE should encrypt/authenticate messages beyond the QR
   bootstrap; document the threat model and update protocol/tests.
5. Re-run `flutter analyze`, `flutter test`, `npm test --prefix phone_companion`,
   and Android/iOS build checks after changes. Update the QA checklist and this
   handoff document with actual device results.
