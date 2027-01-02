# ZORA design system

Immich TV uses the ZORA black-and-white design system, adapted for a
10-foot TV screen. The installed skill is
[`.agents/skills/zora-studio`](../../.agents/skills/zora-studio/SKILL.md);
use it for screen work and design QA.

## Decisions

- **Dark only.** The app ships one theme, `ZoraTheme.dark()`. TVs are viewed
  in dim rooms and photos read best on black; there is no light theme.
- **Grayscale UI.** Colour comes only from photos and video. Status uses a
  glyph and words (for example ✓ "Connected"), never colour alone.
- **One TV layout.** Every screen is designed for a 1280 × 720 dp canvas.
  `TvCanvas` scales that canvas to the display, so 720p, 1080p and 4K look the
  same. Android TVs report a 960 dp window, so the UI draws at 0.75 of
  canvas size; change `TvMetrics.canvasWidth` to zoom the whole app. Phones
  in landscape get the same TV layout; phones in portrait offer the phone
  remote instead (`MobileExperienceShell`).

## Where things live

| What | Path |
| --- | --- |
| Generated tokens (from `docs/design/tokens.json`) | `lib/src/core/design_system/tokens/studio_tokens.dart` |
| Colours (`ZoraColors`) | `lib/src/core/design_system/foundations/zora_colors.dart` |
| Type scale (`ZoraType`, Manrope + Inter, bundled) | `lib/src/core/design_system/foundations/zora_typography.dart` |
| Spacing, radii, motion, TV metrics | `lib/src/core/design_system/foundations/zora_layout.dart` |
| Theme | `lib/src/core/design_system/theme/zora_theme.dart` |
| Components | `lib/src/core/design_system/components/zora_*.dart` |

Do not add raw `Color(0x…)`, font sizes, or spacing values in feature code.
Use the tokens above; add a token when a value is genuinely new.

## TV metrics

- Canvas 1280 × 720 dp; safe area 64 dp horizontal, 36 dp vertical
  (`TvMetrics.safe`, 5 % of the canvas). Keep text and controls inside it.
- Type: hero 52 (only Home's headline over its photo), display 40, h1 30, h2 24, h3 20, title / body 16, secondary 14,
  control 15, label 12.
- Controls 48 dp high, icons 24 dp, list rows 56 dp, grid gap 12 dp.
- Every button, icon button and chip has the same corners (`Radii.control`,
  12 dp) and height. Circles are for people and profiles, never for actions.

## Focus and states

Focus is the main interactive state on TV.

- **Controls** (buttons, chips, rows) invert to a white fill on focus and
  scale to 1.04. `ZoraControlColors.resolve` gives the colours for
  focused, selected, disabled and quiet states.
- **Media and cards** (photo tiles, album and profile cards) keep their
  artwork and get a 2 dp white ring offset 3 dp, a soft halo, and scale 1.06
  (`ZoraFocusFrame`).
- **Over photos and video**, controls sit on `ZoraColors.mediaScrim` and
  invert on focus.
- Motion stays between 100 and 350 ms and is skipped when the platform asks
  for reduced motion (`ZoraMotion.of`).

## Components

| Component | Use |
| --- | --- |
| `ZoraButton`, `ZoraIconButton`, `ZoraChip` | Actions, icon actions, filters and pickers |
| `ZoraListRow`, `ZoraSwitchRow`, `ZoraInfoRow` | Settings-style rows |
| `ZoraNavRail` | Home navigation rail; expands over content on focus |
| `ZoraDialog` / `showZoraDialog` | Dialogs; actions sit in their own focus region |
| `ZoraStatusView`, `ZoraSectionHeader` | Loading, empty and error states; section titles |
| `ZoraFocusFrame`, `ZoraControlSurface` | Focus treatment for custom media or controls |
| `ZoraPinSlots`, `ZoraInlineError` | PIN entry and inline errors |

Focus behaviour (regions, traversal, Back) is described in
[architecture/tv-focus.md](../architecture/tv-focus.md).
