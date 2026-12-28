# Immich TV phone companion

This directory contains the browser companion served by the TV during QR phone setup and browser-based remote control. It also contains the shared command definitions and Node tests for the companion contract. It has no build step, third-party scripts, analytics, storage, or service worker.

## How it works

The TV app bundles the six files listed in `pubspec.yaml` and serves them from its own LAN address. The QR contains a link like `http://192.168.0.172:36043/#<invitation>`: scanning it loads the page straight from the TV, and the page talks to the same origin, so there is no external site, deployment, or CORS configuration.

Scanning **connects immediately**. There is no approval screen or verification code on the TV. Each phone receives its own session token and command sequence, so several phones can control the TV at the same time. A phone can disconnect from the remote page, and the TV can revoke phones from Settings.

The native Android/iOS app also has a Remote mode. It scans the TV's pairing QR
and uses either the TV Server Wi-Fi transport or TV-selected Bluetooth BLE
transport. The native dashboard is implemented in Flutter; its command schema
and focus-aware text behavior should stay aligned with this companion page.

The page follows the ZORA design system (grays only; state in words and glyphs)
and shares the native remote's behavior, described in
`../docs/features/mobile-remote.md`: live typing via `editText`, a field reset
when the TV focus moves, masked password fields, and a touch pad with tap, hold
and swipe.

`plain.js` is the transport used by `app.js`. It sends versioned onboarding input and remote commands over plain HTTP on the local network. `crypto.js` is retained for the legacy externally hosted HTTPS companion mode; the current `app.js` does not use it.

Security note: the browser's local HTTP transport and native BLE transport do
not add application-layer encryption for credentials or commands in transit.
Keep pairing QR codes private and use Wi-Fi only on a network you trust. The TV
still validates the Immich server and performs sign-in and profile saving; the
phone never receives an Immich session.

## Local checks

```text
npm test --prefix phone_companion
flutter test test/src/features/remote_pairing
```

Real Android TV + Android Chrome/iOS Safari and native Android/iOS BLE validation
remain release gates. Follow `../docs/quality/mobile-remote-qa.md`.
