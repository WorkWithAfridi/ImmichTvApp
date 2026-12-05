---
name: mobile-remote
description: Use when changing phone remote mode, Wi-Fi or BLE pairing, QR invitations, command schemas, focus-aware text controls, or the hosted companion page.
---

# Mobile Remote Workflow

1. Read `docs/features/mobile-remote.md` and the scoped
   `lib/src/features/remote_pairing/AGENTS.md` before changing the transport.
2. Keep TV Server and BLE GATT as explicit TV choices. The QR invitation
   determines the phone transport; BLE hosting remains capability-gated.
3. Preserve the strict shared `RemoteCommand` schema and per-client sequence,
   size, and rate checks. Keep Dart and `phone_companion/commands.js` aligned.
4. Keep pairing/session values in memory and out of logs. The current transports
   lack app-layer encryption; do not claim confidentiality or expand credential
   transfer without a reviewed security design.
5. Text controls must follow TV `TextField` / `EditableText` focus in both the
   native dashboard and browser companion.
6. Run focused remote tests, `flutter analyze`, `flutter test`, and
   `npm test --prefix phone_companion` when shared behavior changes.
7. Update the physical matrix in `docs/quality/mobile-remote-qa.md` after
   device validation. Unit tests cannot establish BLE interoperability.
