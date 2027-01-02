# Project Context

## Product

Immich TV is an independent, TV-first client for browsing a self-hosted Immich
library. The display app is read-only with respect to the library. Its main
experience is couch navigation, fullscreen photo/video playback, and slideshow
viewing. The same Flutter application can run on Android TV, Android phones,
iOS phones, web, and desktop targets, subject to plugin support.

Phone support has two uses: the phone can browse its own library UI, and its
**Remote** mode can control a nearby Immich TV app. The remote is available
before Immich sign-in because its session belongs to the TV, not an Immich
account.

## Runtime flow

`AppFlowViewModel` owns the top-level app stage:

```text
bootstrap -> saved-profile picker OR onboarding -> authenticated home
```

`AppShell` renders the current stage. Every screen uses one TV layout on a
1280 × 720 dp canvas that `TvCanvas` scales to the display. On compact native
Android/iOS viewports `MobileExperienceShell` adds a TV / Remote switch: in
landscape the phone shows the TV layout, in portrait it offers the remote. The
phone remote never replaces the TV onboarding or library routes.

The authenticated home has a navigation rail (Search, Home, Timeline,
Favorites, Albums, People, Places, Memories, Settings) and opens on Home ("For
you"): a full-screen story over its photo (a birthday, this day in an earlier
year, a past month, favorites or the latest day), then up to seven shelves such
as this month through the years, recent days, trips, Rediscover and people.
`HomeFeedBuilder` (`features/home/domain/`) chooses them, the same way all day;
`ForYouViewModel` combines what `LibraryViewModel` preloads with the month
counts and dated photos from `HomeFeedRepository`, and starts over after
midnight. What a user hides from Home is stored per profile on the TV
(`HomePreferences`). Hidden people fail closed: if their photos can't be looked
up, Home shows none. Search uses Immich smart search
(`POST search/smart`) when the server reports it, otherwise file-name search
(`search/metadata`); results update as the user types. Its mic button and the
remote's Search key use `VoiceInput` (Android's speech recognizer through
`PlatformVoiceInput`) when the device has one. Albums, people, places and memory years
open a shared collection screen; photos open the fullscreen viewer and
slideshow. `ScreensaverHost` wraps the home shell and opens the screensaver
after the idle time in `ScreensaverPreferences` (the app holds a wake lock, so
the TV's own screensaver never starts while it is open). Profile switching and
sign-out live in Settings. Repositories
mediate server access; ViewModels (Cubits) own immutable screen state and
asynchronous loading. Saved profile metadata and saved secrets use separate
storage paths. Design and focus rules: [design/DESIGN_SYSTEM.md](design/DESIGN_SYSTEM.md)
and [architecture/tv-focus.md](architecture/tv-focus.md).

## Architecture boundaries

- `lib/main.dart` configures app startup and image-cache limits.
- `lib/app.dart` constructs theme, repositories, storage, and dependency
  injection.
- `lib/src/app/app_shell.dart` maps `AppFlowState` to bootstrap, onboarding,
  profile picker, or home.
- `lib/src/core/` owns cross-feature entities and repository contracts
  (`domain/`), the ZORA design system (`design_system/`), TV focus
  infrastructure (`tv/`), errors, configuration, HTTP setup, retry behavior,
  logging, and services.
- `lib/src/features/<feature>/` owns feature `presentation/` (screens,
  widgets, ViewModels), `domain/` rules, and API-backed `data/`.
- `lib/src/platform/<capability>/` owns web/native storage, auth, and media
  adapters.
- `phone_companion/` is a static, no-build-step web page bundled and served by
  the TV for browser-based setup and control. It also has Node tests.

See [REPOSITORY_LAYOUT.md](REPOSITORY_LAYOUT.md) for file placement rules.

## Network and data ownership

- Immich API calls use Dio configured by `ImmichDioFactory`, with server URL
  normalization centralized in `ServerConfig` / `ServerUrlNormalizer`.
- The app detects server capabilities and hides or degrades unsupported API
  features.
- Auth and media access remain behind repository interfaces so demo mode and
  fakes can replace live networking.
- The TV remains responsible for Immich server validation, sign-in, session
  storage, and profile saving. The phone remote does not receive an Immich
  session token.
- The phone may send remote commands and text to the TV through either its local
  Wi-Fi server or BLE GATT. Both transports currently lack app-layer encryption;
  this is a known security limitation, recorded in
  [features/mobile-remote.md](features/mobile-remote.md).

## Platforms and product constraints

- Android TV / Google TV is the packaging and navigation anchor. Maintain TV
  launcher metadata, banner assets, keyboard/remote navigation, and visible focus.
- The remote-only switch is restricted to compact native Android/iOS viewports,
  including landscape phones. It is not a device-type flag and must not appear on
  TV, tablet, desktop, or web.
- BLE peripheral/advertising support varies by TV hardware. Bluetooth mode is
  optional; TV Server must remain available.
- Phone remote pairing is foreground-oriented. The current remote flow is not a
  background service.
- The repository targets Dart `^3.11.4`. Android's configured Flutter target SDK
  currently resolves to API 36. Recheck Android local-network permission needs
  before raising it to API 37 or newer.
- iOS needs camera, Bluetooth, and local-network purpose strings in
  `ios/Runner/Info.plist`; iOS builds require macOS/Xcode.

## Durable decisions

- Keep Immich library operations read-only.
- Reuse existing app-flow, repository, focus, and remote-command abstractions.
- Prefer capability checks and graceful fallbacks over platform assumptions.
- Keep sensitive profile data in secure storage and do not put secrets in URLs,
  logs, or analytics.
- Treat `docs/architecture/decisions/` as the record for decisions that change
  system boundaries or security posture. Update a decision when implementation
  intentionally diverges instead of leaving conflicting active guidance.
