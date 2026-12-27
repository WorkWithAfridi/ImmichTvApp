---
name: tv-navigation
description: Use when changing TV focus, keyboard or remote navigation, dialogs, sidebars, grids, scrolling, or actionable controls.
---

# TV Navigation Changes

1. Read `docs/architecture/tv-focus.md`. Build controls from the ZORA
   components in `lib/src/core/design_system/components/` or `TvFocusable`
   from `lib/src/core/tv/`.
2. Wrap each list, grid or button group in a `TvRegion`; mark the page's main
   content `primary: true` and give the screen one clear initial focus.
3. Preserve arrows, Select/Enter, Back and pointer activation. Back must walk
   outward one level (route pop or `PopScope`), never exit early.
4. Use ZORA focus states (controls invert, media get the ring) and tokens
   instead of one-off colours, radii or spacing.
5. Keep focused items visible when scrolling, and check that focus can leave
   every scrollable surface.
6. Test with `test/support/tv_harness.dart` (`pumpTv`, `press`,
   `focusedLabel`) and give focus nodes `debugLabel`s. Check new screens on the
   Google TV emulator; widget tests do not catch overscan or focus drift.
