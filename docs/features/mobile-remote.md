# Phone Pairing and Remote

## Current behavior

The app provides two phone-to-TV experiences from one Flutter codebase:

1. The hosted companion page helps with phone-assisted onboarding and remote
   control in a mobile browser.
2. Native Android/iOS phones can switch to Remote mode in the app, scan the
   pairing QR, and control the TV without first signing into Immich.

On the TV, Settings opens **Phone remote**. For remote mode, the TV selects
**TV Server** (local Wi-Fi) or **Bluetooth** (BLE GATT) before showing its QR.
The phone scans that QR and follows the selected transport. The phone UI is
restricted to compact native Android/iOS viewports, including landscape
phones; tablet, TV, desktop, and web layouts do not show the TV/Remote switch.

Both phone UIs use the ZORA design system: grays only, with connection and
field state shown in words and glyphs rather than colour.

The phone remote has a round touch pad: tap an arrow or the center **OK**,
hold an arrow to repeat (after 420 ms, then every 160 ms), or swipe anywhere on
the pad like a touchpad, one step per swipe length. Back, Play/Pause and
−10 s/+10 s sit below it. While the TV has a text field focused, a **Typing on
TV** card appears above the pad. What you type is mirrored into the TV field
live: after a 120 ms pause the phone sends only the difference
(backspaces plus inserted text) as one `editText` command. Done submits and
Clear empties the TV field. When the TV moves focus to another field, the phone
field starts over, so text never lands in the wrong field. Password and PIN
fields are masked on the phone and labelled **Hidden**; numeric fields open a
number keyboard.

Commands go out one at a time, in order. Controls never lock while waiting for
the TV; surplus arrow moves beyond four queued are dropped so a held arrow
doesn't build up lag.

## Transport flows

### TV Server / Wi-Fi

- `IoPhonePairingService` opens a short-lived HTTP listener on the TV's LAN
  interface and serves the bundled `phone_companion/` assets for the browser
  flow. The same server exposes pairing, status, command, and disconnect API
  routes.
- The native phone app parses the QR fragment and calls the server directly;
  it does not need to load the hosted companion page.
- The browser companion can additionally submit onboarding values through
  `/api/input`. The TV still validates the Immich server and performs sign-in.
- The native phone client uses `/api/pair`, `/api/status`, `/api/command`, and
  `/api/disconnect`.
- The TV Server transport is plain HTTP on the local network. It has session
  tokens, per-client sequence checks, strict schemas, and rate/size limits, but
  no app-layer encryption.

### Bluetooth / BLE GATT

- The TV peripheral advertises a project-specific service. Its QR is an
  `immichtv://pair/` invitation containing the session bootstrap values and
  service UUID; the phone uses it to filter BLE discovery.
- The phone is the GATT central; the TV is the GATT peripheral. BLE availability
  and permissions are checked at runtime. TVs without advertising support use
  TV Server instead.
- `BleRemoteChannel` frames messages to fit ATT write/notification limits and
  reassembles them before the pairing service handles protocol payloads.
- Pairing validates the QR bootstrap value and active session. Remote commands
  are mapped back to the shared `RemoteCommand` model, checked per client, and
  dispatched through the TV's `RemoteCommandController`.
- BLE command and session messages are not protected by app-layer encryption.
  A QR bootstrap token is a bearer secret. Keep the pairing QR private and end
  the session when finished.

## Shared command and focus path

```text
Phone dashboard or companion page
  -> Wi-Fi HTTP command or BLE GATT message
  -> IoPhonePairingService validates session/schema/sequence/rate
  -> RemoteCommandController
  -> TV focus, text, navigation, or playback action
```

`RemoteCommand` defines the strict command schema shared by Dart and the
browser's `commands.js`. Keep both implementations and their tests in sync.
`editText` carries `deleteCount` (0–256 backspaces at the caret) and `text`
(0–256 characters inserted after them); at least one must be non-empty.

`RemoteCommandController` listens to `FocusManager` and publishes a
`TextEntryStatus`. Status payloads (Wi-Fi `/api/pair` and `/api/status`, and BLE
status notifications) carry `textEntryActive`, `textField` (an id that changes
whenever the TV focuses a different field), `textObscured` and `textNumeric`.
They never carry the field's text. A phone talking to an older TV without
`textField` treats the field as unchanged.

Each client may send up to 120 commands per 10 seconds, enough for live typing
and held arrows.

Disconnect, session expiry, service stop, and app lifecycle cleanup must clear
client/session state. Pairing tokens and session values remain in memory and
must never be logged or persisted.

## Code map

- App toggle and phone-only gating: `mobile_experience_shell.dart`,
  `phone_form_factor.dart`, `app_shell.dart`.
- Native phone remote, by layer:
  - domain: `phone_remote_invitation.dart` (QR parsing for both transports) and
    `phone_remote.dart` (the `PhoneRemote` port, `PhoneCommand`,
    `textEditBetween`, snapshots and problems);
  - data: `phone_remote_session.dart` (implements `PhoneRemote`: command
    queue, BLE candidate pairing, Wi-Fi status), `phone_remote_client.dart`
    (TV Server HTTP client);
  - presentation: `view_models/phone_remote_view_model.dart` (connect, typing
    diff, messages), `phone_remote_screen.dart` (scanner and connect states),
    `phone_remote_dashboard.dart` (pad and keyboard card).
  `app.dart` provides the `PhoneRemoteFactory`.
- GATT framing and platform plugin wrappers: `ble_remote_channel.dart`.
- TV service, QR generation, routes, BLE pairing, and command dispatch:
  `pairing_service.dart`, `pairing_service_io.dart`,
  `pairing_service_stub.dart`, `remote_command_controller.dart`.
- TV transport selection and errors: `phone_pairing_dialog.dart`.
- Browser companion assets and tests: `phone_companion/`.
- Physical-device procedure: [mobile-remote-qa.md](../quality/mobile-remote-qa.md).
- Original credential transport ADR: [ADR 0001](../architecture/decisions/0001-phone-credential-transport.md).

## Dependencies and platform notes

- `mobile_scanner` scans QR codes.
- `flutter_ble_central` supplies the phone central; `flutter_ble_peripheral`
  supplies the TV peripheral. Their availability is platform/hardware-specific.
- Android plugin manifests contribute camera and runtime BLE permissions;
  Android manifest features remain optional.
- iOS camera, Bluetooth, and local-network purpose strings are in
  `ios/Runner/Info.plist`.
- Android currently targets API 36. Recheck local-network permission handling
  before targeting API 37+.
- iOS packaging requires macOS/Xcode. Unit tests do not prove native plugin
  interoperability, QR scanning, or permission prompt behavior.

Platform references:

- [Android local-network permission](https://developer.android.com/privacy-and-security/local-network-permission)
- [Apple local-network privacy](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)

## R&D decisions

- The user selected BLE GATT over Bluetooth Classic, Android+iOS phones,
  QR-bootstrap-then-BLE, TV-selectable Bluetooth mode, and focus-triggered text
  controls.
- Browser Web Bluetooth was not used. Native BLE central/peripheral support is
  needed across both phone platforms and Android TV hosting.
- A cloud relay is out of scope: same-network Wi-Fi and direct BLE cover the
  intended nearby-TV use without operating a relay service.
- The earlier HTTPS companion proposal in ADR 0001 is historical and no longer
  describes the shipped local companion flow. The current Wi-Fi and BLE flows
  have no app-layer encryption; do not characterize them as secure credential
  or command transports.

## Remaining work

- Validate Wi-Fi and BLE pairing on physical Android TV/phone and iPhone.
- Check permissions, Bluetooth-off, BLE host unsupported, disconnect, reconnect,
  Wi-Fi-isolation fallback, focus status, and text entry.
- Review and decide whether the BLE handshake needs authenticated encryption
  before release; the current bearer-token flow is a known security limitation.
- Update device findings here and in the QA matrix. Avoid keeping a separate
  date-stamped handoff or roadmap with duplicated status.
