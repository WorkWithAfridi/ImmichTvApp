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

Browse a personal library from the couch with a remote-friendly interface. These screenshots come from the built-in demo profile on a 1080p Google TV emulator.

| | |
|:---:|:---:|
| ![Relive the good days - Home opening on a full-screen memory from ten years ago](assets/brand/play/showcase-01-home.png) | ![Every year has a story - Home shelves with this month through the years and recent days](assets/brand/play/showcase-02-shelves.png) |
| ![Say it. See it. Smart search results for "sunset"](assets/brand/play/showcase-03-search.png) | ![Press play. Sit back. Slideshow playing photos full screen](assets/brand/play/showcase-04-slideshow.png) |
| ![Everyone you love - People grid with named faces](assets/brand/play/showcase-05-people.png) | ![Go back to Lisbon - Places grid with Lisbon focused](assets/brand/play/showcase-06-places.png) |
| ![Never a blank screen - Screensaver photo with the clock, date and place](assets/brand/play/showcase-07-screensaver.png) | ![Your server. Your photos. Albums from your own Immich server](assets/brand/play/showcase-08-server.png) |

<table>
  <tr>
    <td width="300" align="center"><img src="assets/brand/screenshots/phone-remote.png" alt="Phone remote with the typing card and touch pad" width="260"></td>
    <td>
      <strong>Your phone as a remote.</strong> Scan the QR on the TV and the phone becomes a touch pad and keyboard: what you type appears in the TV field as you type, and password fields stay hidden on the phone.
    </td>
  </tr>
</table>

## Features

### Browse everything, your way

- **"For you" home** — opens full screen on a birthday, this day in past years or a month worth revisiting, one press from a slideshow, with trips, recent days and Rediscover below; hide any person, date or shelf from it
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

- Press **`i`** in the viewer for a read-only info panel: description, camera, when it was taken, location, filename, metadata, and OCR-detected text

### Profiles and privacy

- Save multiple profiles for quick re-entry on shared TVs
- Optional 4-digit PIN with a remote-friendly numeric keypad
- Secrets in platform secure storage; metadata in SharedPreferences
- Password, personal API-key or SSO (OAuth) sign-in; SSO saves a read-only "Immich TV" API key

### Phone-assisted setup and remote (preview)

- Scan a QR to load the companion page directly from the TV; no external site or deployment is needed
- Enter server details and credentials on the phone; sign-in and profile saving stay on the TV
- Scanning connects immediately, and more than one phone can control the TV at once
- On Android and iPhone, switch between the TV library and **Remote** mode from the same app; remote mode is available before TV sign-in
- A round touch pad: tap an arrow or **OK**, hold to repeat, or swipe like a touchpad; plus Back, Play/Pause and ±10 s
- **Live typing**: while a TV field is focused, what you type on the phone appears on the TV as you type; Done submits. Switching fields on the TV starts the phone text over, password fields are masked on the phone, and PIN fields open a number pad
- Choose **TV Server** for a Wi-Fi QR connection or **Bluetooth** on the TV, then scan that TV's QR to pair by BLE GATT
- The session is foreground-only and can be revoked from Settings; TV keyboard entry remains the fallback when the local network is unavailable
- The Wi-Fi companion and BLE remote transports are not encrypted in this preview; keep pairing QR codes private and use Wi-Fi only on a trusted LAN
- Bluetooth hosting requires BLE advertising support on the TV; unsupported devices show an availability message and can use TV Server instead
- How it works: [docs/features/mobile-remote.md](docs/features/mobile-remote.md); physical-device checks: [docs/quality/mobile-remote-qa.md](docs/quality/mobile-remote-qa.md)

### Built for reliability

- **Server capability handshake** at sign-in (`/server/version`, `/server/media-types`, `/config`) so features only appear when the server supports them
- **Bounded retries** for transient read and image failures
- **Offline banner** with manual retry while already-loaded media stays browsable
- **Opt-in performance HUD** with rebuild counters for large-library tuning

## Status

Actively developed and usable as a focused TV browsing client. The current release line is **3.2.0**.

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

Flutter · Dart 3.11+ · flutter_bloc · Dio · video_player · flutter_secure_storage · shared_preferences · mobile_scanner · flutter_ble_central / flutter_ble_peripheral

## Design

The UI follows the ZORA design system: black, white and equal-channel grays, with focus and state shown by shape and wording rather than color. Tokens and components are described in [docs/design/DESIGN_SYSTEM.md](docs/design/DESIGN_SYSTEM.md). App icons, Play Store art, the GitHub social preview and these screenshots are generated by `tool/brand/generate_brand.py`; see [assets/brand/README.md](assets/brand/README.md).

## Repository map

- `lib/main.dart` — startup and image cache tuning
- `lib/app.dart` — dependency wiring and theming
- `lib/src/app/` — app shell: bootstrap → onboarding/profile picker → home
- `lib/src/core/` — domain entities and repository interfaces, networking, capability detection, design system (`design_system/`) and TV focus (`tv/`)
- `lib/src/features/<feature>/` — `domain/`, `data/` and `presentation/` per feature, with ViewModels in `presentation/view_models/`
- `lib/src/platform/` — platform channels and storage adapters
- `phone_companion/` — the browser page the TV serves to phones
- `test/` — unit, widget and architecture tests (`test/architecture/` enforces the layer rules)
- `tool/brand/` — brand asset generator
- `docs/` — engineering context, architecture decisions, platform and quality notes
- `.agents/skills/` — repository-specific agent workflows

## Roadmap

Open work, in order:

1. **Hardware checks.** Search against a real Immich server, launcher icon and banner on a real Google TV, scroll smoothness and image memory, the system keyboard on real TVs, and phone pairing over Wi-Fi and Bluetooth with physical phones.
2. **Phone remote security.** Decide whether the Wi-Fi and Bluetooth transports need authenticated encryption before they leave preview.
3. **Viewer refactor.** Split the viewer's main screen state.
4. Browser-side HLS support and broader web and desktop validation.

## Disclaimer

Immich TV is an independent client project and is not an official Immich app. You must already run or have access to an Immich server to use it.

## License

MIT — see [LICENSE](LICENSE).
