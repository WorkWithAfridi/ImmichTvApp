# Companion Page Instructions

This directory contains static assets that the TV serves locally and the Node
tests that exercise its browser transport. Read `README.md` and
`../docs/features/mobile-remote.md` before changing behavior.

- Keep the page self-contained: no build step, third-party scripts, analytics,
  remote fonts, or service worker.
- The served asset list is explicitly registered in `../pubspec.yaml`; keep
  that list and `IoPhonePairingService` asset map in sync.
- Keep `commands.js` schemas compatible with Dart `RemoteCommand` and its
  acknowledgement model. Update Node and Dart tests on contract changes.
- Browser text controls follow the TV status endpoint's `textEntryActive`
  field. Clear sensitive text when focus is lost or the connection ends.
- Current local Wi-Fi and BLE transports are not app-layer encrypted. Do not
  claim otherwise or introduce credential collection without a reviewed
  security design.
- Run `npm test --prefix phone_companion` after companion changes.
