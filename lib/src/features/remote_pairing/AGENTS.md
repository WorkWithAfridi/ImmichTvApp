# Remote Pairing Feature Instructions

This feature spans native phone UI, TV-hosted Wi-Fi HTTP, BLE GATT, and the
static browser companion. Read `docs/features/mobile-remote.md` before changing
transport behavior.

- Keep `RemoteCommand` as the shared strict command contract. Pairing/session
  validation belongs in `PhonePairingService`, not widgets.
- Treat QR/session values as secrets. Do not log or persist them. Current
  Wi-Fi/BLE transports have no app-layer encryption.
- Keep Wi-Fi and BLE runtime capability/permission failures user-readable and
  preserve TV Server as the fallback when BLE hosting is unavailable.
- Keep text focus status accurate for `TextField` and `EditableText`; both the
  native app and browser companion depend on it.
- Pairing/remote is optional and foreground-only. Do not make normal TV
  browsing, keyboard onboarding, or profile selection depend on a phone.
- Update focused Dart and companion tests together when the command schema or
  text-focus contract changes. Physical BLE behavior still needs device QA.
