# TV focus and remote input

Every feature must work with a D-pad remote alone. Pointer and touch still
work, but no action may depend on them. The focus system lives in
`lib/src/core/tv/` and was adapted from the StillWave TV client.

## Pieces

| Piece | File | Role |
| --- | --- | --- |
| `TvKeyMap` | `tv_key_map.dart` | App-wide key mapping and the root traversal group |
| `TvTraversalPolicy`, `TvRegion` | `tv_traversal_policy.dart` | Directional movement between regions, focus memory |
| `TvFocusable` | `tv_focusable.dart` | One focusable control: select, long-select, reveal |
| `TvShelf` | `tv_shelf.dart` | Horizontal row that keeps the focused item in view |
| `TvCanvas` | `tv_canvas.dart` | Scales the 1280 dp wide TV canvas to the display |
| `TvFocusDebug` | `tv_focus_debug.dart` | Debug outline of the focused node (`--dart-define=IMMICH_TV_FOCUS_DEBUG=true`) |

`MaterialApp.builder` in `lib/app.dart` wraps every route in `TvKeyMap` and,
except on phones in portrait, in `TvCanvas`.

## Keys

| Key | Result |
| --- | --- |
| Arrows | Directional focus move (`DirectionalFocusIntent`) |
| Select, Enter, gamepad A | Activate; `TvFocusable` fires on key up, a long press fires `onLongPress` |
| Back, Escape, gamepad B | `TvBackIntent` → `Navigator.maybePop()`, so routes and `PopScope` decide |
| Menu, gamepad Y | `TvMenuIntent` for contextual actions |

## Regions

Wrap each group of controls (rail, header actions, grid, dialog actions) in
a `TvRegion`.

- A region remembers its last focused child. Re-entering it restores that
  child, so focus does not reset when data refreshes or a route returns.
- Mark a page's main grid or list `TvRegion(primary: true)`. Entering a page
  focuses the remembered child, then the first child of the primary region,
  then the first focusable.
- Movement stays inside the current region until it reaches an edge, then
  moves to the nearest region in that direction.
- Dialogs get their own focus scope from the route, so focus cannot leave
  them; `ZoraDialog` puts its actions in a separate region.

## Back

Back always walks outward and never skips a level:

- **Home:** content → its rail destination → Home ("For you") → exit the app.
  Search sits above Home on the rail, but Back still goes to Home. Each
  Home shelf is its own region: Left and Right move along it, Up and Down
  move to the shelf above or below at the same column. Home opens on Play in
  the `home-hero` region. Its controls scroll the page to the top instead of
  into view, and its stories change by themselves only while it has focus.
  Long select (or Menu) on a dated card offers to hide it from Home.
- **Pushed screens** (collection, viewer, PIN unlock): pop the route; the
  previous screen restores focus.
- **Onboarding:** credentials → sign-in method → server → profile picker
  (or exit on first run). Back is ignored while a request is
  running.

## Text entry

Every text source on TV types through one path, so a field's rules (length,
digits only, auto-submit when a PIN is complete) hold for all of them:

| Source | How it arrives |
|---|---|
| On-screen keys | `OnScreenKeyboard` inserts into the shared controller. |
| Hardware / Bluetooth keyboard, remote number keys | `OnScreenKeyboard` claims printable keys with an early key handler while it or its field has focus. Space types a space; Select and Enter stay with focus. |
| Paired phone, BLE remote | `FocusRemoteActionHandler` asks `TvTextInput.targetFor()` first, then falls back to the focused `TextField`, applying its formatters. |
| Platform keyboard (voice, Google TV phone keyboard) | "Use system keyboard" makes the field editable so the IME opens. |

- `OnScreenKeyboardType` picks the layout: `url` adds a digit row and
  `https://`, `http://`, `:2283`, `.com`, `/`; `email` adds `@` and domain
  keys; `numeric` is the PIN pad.
- Keyboard rows wrap at their ends (`wrapRows`, off when something sits
  beside the keyboard, as on Search); holding select on Delete repeats
  (`TvFocusable.onRepeat`). Shift cycles lower → one capital → caps lock.
- A read-only field sends Down / Select to its keyboard and lets every other
  arrow move focus. An editable field keeps Left / Right for the caret, and
  Up / Down leave it, as a single-line field does on Android TV. Flutter's
  text field would otherwise swallow the arrow and trap the remote.
- Onboarding opens on the server form; "Type on your phone" and the
  system-keyboard switch sit above the field. There is no input-method step.

## Rules for new UI

- Build controls from the ZORA components or `TvFocusable`; never use a bare
  `GestureDetector`/`InkWell` as the only way to act.
- Give each new list, grid or button group a `TvRegion`, and mark the main
  content `primary`.
- Give a screen one clear initial focus (`autofocus` on its first control or
  a primary region).
- Do not request focus during build. When the target appears after a load,
  request it after the frame (see `_focusContentSoon` in `home_screen.dart`).
- Re-enable a control before focusing it: a disabled `TvFocusable` cannot
  take focus.
- Test remote paths with `test/support/tv_harness.dart`: `pumpTv` (1920 ×
  1080 at DPR 2, a 960 dp window), `press`, and `focusedLabel`. Give focus
  nodes `debugLabel`s so tests can assert where focus is.
- New text entry uses `OnScreenKeyboard` with a read-only field and the
  matching `OnScreenKeyboardType`; never leave an editable field without an
  Up / Down exit.
