---
name: app-flow
description: Use when changing bootstrap, onboarding, authentication, profile selection, sign-out, or transitions between top-level app stages.
---

# App Flow Changes

1. Trace the current transition in `AppFlowViewModel`, `AppFlowState`, and
   `lib/src/app/app_shell.dart` before changing UI.
2. Keep transitions explicit and state-driven. Avoid global mutable route state.
3. Preserve both saved-profile restoration and first-run onboarding paths.
4. Keep the compact phone Remote entry independent of Immich authentication;
   do not make phone pairing a prerequisite for the TV app.
5. Add or update tests for the transition and the complete route that users take.
6. Run `flutter analyze` and focused/full Flutter tests for behavior changes.
