# Immich TV

<p align="center">
  <img src="assets/png/banner.png" alt="Immich TV banner" width="860">
</p>

**Your self-hosted Immich library, built for the living room.**

Immich TV is a TV-first, read-only client for browsing photos and videos on Android TV and Google TV from the couch. It connects to the Immich server you already run and turns it into a remote-friendly, fullscreen experience — while the same Flutter codebase also builds for web, desktop, and mobile.

## Why Immich TV?

- **Made for a remote, not a mouse.** Large focus states, predictable arrow-key navigation, an on-screen keyboard for setup, and pointer/keyboard support when you have them.
- **Read-only by design.** Browsing and playback only, so a shared household TV never becomes a library-management device.
- **Works with your server, old or new.** Capability detection keeps newer Immich APIs optional instead of required.
- **Survives imperfect networks.** Retries, cached media, and an offline banner keep the experience calm on flaky Wi-Fi.

## Product showcase

Browse a personal library from the couch with a remote-friendly interface. These screenshots come from the built-in demo profile on a Google TV emulator.

| Timeline | Search |
|:---:|:---:|
| ![Timeline with year chips and day-grouped photos](assets/brand/screenshots/timeline.png) | ![Search with the on-screen keyboard and results for "beach"](assets/brand/screenshots/search.png) |

| Viewer | Navigation |
|:---:|:---:|
| ![Full-screen photo viewer with remote controls](assets/brand/screenshots/viewer.png) | ![Expanded navigation rail](assets/brand/screenshots/navigation.png) |

| Places | Profiles |
|:---:|:---:|
| ![Places grid](assets/brand/screenshots/places.png) | ![Profile picker](assets/brand/screenshots/profiles.png) |

## Features

### Browse everything, your way

- **"For you" home** — opens on shelves of On this day, latest photos, favorites, albums, people and places
- **Search** by what is in a photo (Immich smart search) or by file name, typed on the TV keyboard, a Bluetooth keyboard, a paired phone, or spoken through the TV's speech recognizer
- **Timeline** with a horizontal year rail for instant jumps across large libraries
- **Albums** with cover photos and a date-grouped asset grid
- **People** with face thumbnails and per-person media
- **Favorites** with sortable, paginated grids
- **Memories** — "On this day" and birthday memories grouped into one folder per year, with photos grouped by date inside
- **Places** — browse photos by city using Immich's map data, with location details in each folder

### Playback that fits the big screen

- **Fullscreen photos and videos** with clean, screen-safe metadata and transport overlays
- **Slideshow** from any album, person, place, memory, favorites or search result, with 2–30 second intervals, shuffle, an optional pan-and-zoom effect, pause/resume, and **continuous playback** that keeps loading the next page as you approach the end of the library
- **Adaptive HLS video** on supported servers, with automatic fallback to transcoded and original sources
- **Wallpaper mode** with a clock overlay for a calm, ambient display
- **Screensaver** that shows memories, favorites or your whole library with a slow pan and zoom after the TV sits idle (5–30 minutes, or off); any key returns to where you were. It can also be the TV's own screen saver while the app is closed, for profiles without a PIN

### Details on demand

- Press **`i`** in the viewer for a read-only info panel: description, camera, capture date, location, filename, metadata, and OCR-detected text

### Profiles and privacy

- Save multiple profiles for quick re-entry on shared TVs
- Optional 4-digit PIN with a remote-friendly numeric keypad
- Secrets in platform secure storage; metadata in SharedPreferences
- Password or personal API-key sign-in

### Phone-assisted setup and remote (preview)

- Scan a QR to load the companion page directly from the TV; no external site or deployment is needed
- Enter server details and credentials on the phone; sign-in and profile saving stay on the TV
- Scanning connects immediately, and more than one phone can control the TV at once
- On Android and iPhone, switch between the TV library and **Remote** mode from the same app; remote mode is available before TV sign-in
- Use a touch D-pad with a large **OK** button, Back, text entry, and playback controls
- Choose **TV Server** for a Wi-Fi QR connection or **Bluetooth** on the TV, then scan that TV's QR to pair by BLE GATT
- Text controls appear while a text field is focused on the TV, in both the app remote and hosted companion page
- The session is foreground-only and can be revoked from Settings; TV keyboard entry remains the fallback when the local network is unavailable
- The Wi-Fi companion and BLE remote transports are not encrypted in this preview; keep pairing QR codes private and use Wi-Fi only on a trusted LAN
- Bluetooth hosting requires BLE advertising support on the TV; unsupported devices show an availability message and can use TV Server instead
- Physical-device setup and transport checks are in [docs/quality/mobile-remote-qa.md](docs/quality/mobile-remote-qa.md)

### Built for reliability

- **Server capability handshake** at sign-in (`/server/version`, `/server/media-types`, `/config`) so features only appear when the server supports them
- **Bounded retries** for transient read and image failures
- **Offline banner** with manual retry while already-loaded media stays browsable
- **Opt-in performance HUD** with rebuild counters for large-library tuning

## Status

Actively developed and usable as a focused TV browsing client. The current release line is **2.0.0**.

## Server Compatibility

Immich TV probes the server at sign-in and adapts to what it finds. If discovery fails it falls back to a conservative feature set that works on older servers. Memories and Places use their dedicated APIs when available; HLS is an opt-in setting because it is still an Alpha Immich API, and it is limited to native v3+ players with automatic fallback. Streaming sessions are released when playback stops.

## Quick start

Requirements: Flutter SDK and an accessible Immich server (or use demo mode).

```bash
flutter pub get
flutter run
```

Quality checks:

```bash
flutter analyze
flutter test
```

For a profiling build with the performance HUD:

```bash
flutter run --dart-define=immichtv.profile=true
```

## Demo mode

Enter this exact server URL in onboarding:

```text
https://demo.immichtv.local
```

Then sign in with:

```text
Email:    demo@immich.tv
Password: demo1234
```

Demo mode is only triggered by that exact URL and includes sample albums, people, memories, and places.

## Documentation

- [Engineering context index](docs/README.md)
- [Project architecture and behavior](docs/PROJECT_CONTEXT.md)
- [Repository layout](docs/REPOSITORY_LAYOUT.md)
- [Development and verification guide](docs/DEVELOPMENT.md)
- [Mobile remote architecture and status](docs/features/mobile-remote.md)
- [Release process](docs/operations/releasing.md)
- [Privacy policy](docs/PRIVACY_POLICY.md)

## Tech stack

Flutter · Dart 3.11 · flutter_bloc · Dio · video_player · flutter_secure_storage · shared_preferences

## Repository map

- `lib/main.dart` — startup and image cache tuning
- `lib/app.dart` — dependency wiring and theming
- `lib/src/app_shell.dart` — bootstrap → onboarding/profile picker → home
- `lib/src/core` — models, repositories, networking, capability detection, performance
- `lib/src/features` — feature UI, Cubits, and API implementations
- `lib/src/shared` — design tokens and reusable TV widgets
- `lib/src/platform` — platform-aware persistence and media adapters
- `test/` — unit, widget, and integration coverage
- `docs/` — agent context, architecture decisions, platform/quality notes, and retained release/legal artifacts
- `.agents/skills/` — discoverable, repo-specific agent workflows

## Roadmap

In build order. Each step ships on its own with tests and emulator QA.

1. **Screensaver.** After a chosen idle time, the app shows a slow,
   moving slideshow of memories, favorites or the whole library, with the
   time and where each photo was taken. Any key returns to where you were.
   It can also be the Android TV system screensaver while the app is closed,
   for profiles without a PIN. *(Done.)*
2. **Slideshow from anywhere.** Start a slideshow from any album, person,
   place, memory, favorites or search result, with an optional
   pan-and-zoom effect. *(Done.)*
3. **"For you" home.** A start screen with On this day, latest photos,
   favorites, albums, people and places shelves. *(Done.)*
4. **Voice search.** Speak into Search with the remote's microphone. *(Done.)*
5. **Maintenance.** Split the largest files (onboarding form, viewer parts),
   finish PIN entry by remote digits, and fix sign-in focus jumping into the
   keyboard. *(Done, except the viewer's main screen state, which still needs
   a larger refactor to split.)*
6. **Hardware checks.** Search against a real Immich server, launcher icon and
   banner on a real Google TV, scroll smoothness and image memory, and the
   system keyboard on real TVs.
7. Browser-side HLS support and broader web and desktop validation.

## Disclaimer

Immich TV is an independent client project and is not an official Immich app. You must already run or have access to an Immich server to use it.

## License

MIT — see [LICENSE](LICENSE).
