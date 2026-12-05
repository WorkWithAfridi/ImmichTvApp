---
name: tv-navigation
description: Use when changing TV focus, keyboard or remote navigation, dialogs, sidebars, grids, scrolling, or actionable controls.
---

# TV Navigation Changes

1. Reuse `TvFocusable`, `FocusableSurface`, and the related widgets under
   `lib/src/shared/presentation/widgets/`.
2. Preserve arrows, Enter/Select, Back, and pointer activation where applicable.
3. Make focused state obvious at TV viewing distance and use shared design
   tokens instead of one-off colors, radii, or spacing.
4. Keep focused items visible when scrolling; test that navigation can leave
   each scrollable surface.
5. For widget tests, use a deterministic TV viewport (typically 1280x720) and
   device pixel ratio 1.0. Add remote-style navigation assertions.
