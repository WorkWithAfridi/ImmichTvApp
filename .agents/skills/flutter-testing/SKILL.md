---
name: flutter-testing
description: Use when adding or changing Flutter unit, widget, or integration tests, especially app flows, state, focus, and platform-adaptive behavior.
---

# Flutter Test Workflow

1. Use fake repositories/services through constructor injection; never depend
   on a live Immich server in automated tests.
2. Mirror source folders under `test/src/`; use `test/integration/` for flows
   crossing app stages.
3. Set viewport and device pixel ratio explicitly in widget tests. Use phone,
   tablet, and TV sizes when adaptive layout changes.
4. Assert outcomes visible to a user (focus, route, status, controls), not only
   private implementation details.
5. Run the narrow test while iterating, then `flutter analyze` and `flutter test`
   for state/navigation/behavior changes.
6. Native permission prompts, cameras, BLE, and TV hardware need manual QA; do
   not treat a widget fake as proof of device support.
