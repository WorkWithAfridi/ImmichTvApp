# ImmichTV Development Checklist

This checklist is phase-based so we can move in deliberate slices while keeping Android TV as the product anchor and web, mobile, macOS, Linux, and Windows supported from the same Flutter codebase.

## Phase 0: Foundation and Product Alignment

- [x] Replace the Flutter starter app with an ImmichTV-branded shell.
- [x] Establish bootstrap, onboarding, and home-shell flow.
- [x] Add responsive layout behavior for TV-sized and smaller screens.
- [x] Add baseline widget coverage for first-launch flow.
- [x] Standardize on `flutter_bloc` for presentation state management.
- [x] Finalize folder conventions for `core`, `features`, `shared`, and `platform`.

## Phase 1: App Architecture and Session Flow

- [x] Introduce domain models for server config, authenticated session, user profile, album summary, and asset summary.
- [x] Implement repository interfaces for auth, server validation, and media browsing.
- [x] Add environment-safe configuration for API base URL handling and request headers.
- [x] Wire secure session persistence with platform-aware fallbacks.
- [x] Define global app flow BLoCs/Cubits for bootstrap, auth, and session restoration.
- [x] Add failure states and recovery paths for invalid server, auth failure, and expired session.

## Phase 2: Server Connection and Authentication

- [x] Normalize user-entered server URLs.
- [x] Validate server reachability and Immich compatibility before sign-in.
- [x] Implement real login against the Immich API.
- [x] Persist the authenticated session without storing the password.
- [x] Add sign-out and forced re-authentication flows.
- [x] Add platform-aware input UX:
  TV: remote-friendly focus targets and large keyboard prompts.
  Mobile/Web/Desktop: standard form interactions and keyboard shortcuts.

## Phase 3: Multi-Platform UX Foundation

- [x] Define adaptive breakpoints for TV, desktop, tablet, and phone layouts.
- [x] Build a shared design token layer for spacing, focus rings, typography, and color.
- [x] Add focus management patterns for TV remote navigation.
- [x] Add pointer, mouse, touch, and keyboard support where relevant.
- [ ] Confirm every critical flow works on Android TV, Android mobile, iOS, web, macOS, Windows, and Linux.
- [ ] Add platform capability notes for anything that must degrade gracefully.

## Phase 4: Library Browsing MVP

- [x] Fetch and display the main timeline feed.
- [x] Fetch and display albums.
- [x] Fetch and display favorites.
- [x] Fetch and display server-capable memories ("On this day" and birthdays).
- [x] Browse photos by city using the Places API when enabled on the server.
- [x] Add asset grid virtualization and pagination.
- [x] Add thumbnail loading and caching.
- [x] Build loading, empty, and error states for each tab.
- [x] Add high-level navigation between Timeline, Albums, Favorites, and Slideshow.

## Phase 5: Asset Viewer and Playback

- [x] Build fullscreen image viewer.
- [x] Build fullscreen video playback flow.
- [x] Prefer adaptive HLS playback on supported servers with automatic source fallback.
- [x] Add next/previous asset navigation with remote, keyboard, and pointer support.
- [x] Add slideshow playback controls, duration settings, and pause/resume.
- [x] Continue slideshow playback by loading the next page near the end of the loaded assets.
- [x] Add screen-safe overlays for metadata and transport controls.
- [x] Add an asset info overlay with EXIF, metadata, and OCR text.

## Phase 6: Performance and Reliability

- [ ] Measure initial load, scroll smoothness, and image memory behavior on TV hardware.
- [x] Optimize thumbnail cache strategy and prefetching.
- [x] Add retry behavior and offline-friendly handling for intermittent networks.
- [x] Detect server version and enabled Immich features, and gate unsupported APIs.
- [x] Add rebuild counters and an opt-in performance HUD for key surfaces.
- [ ] Analyze rebuild counts and tune prefetching on real TV hardware.
- [x] Add integration tests for boot, login, browse, and sign-out flows.

## Phase 7: Platform Packaging and Release Readiness

- [x] Configure Android TV launcher metadata and store-ready packaging (see `docs/ANDROID_TV_PACKAGING.md`).
- [ ] Review Android mobile ergonomics for optional handheld support.
- [ ] Validate web deployment behavior for hosted TV browsers and desktop browsers.
- [ ] Verify desktop builds on macOS, Windows, and Linux.
- [x] Add release versioning, screenshots, and distribution notes (see `docs/RELEASING.md`).
- [x] Prepare a short QA checklist per platform before public testing (see `docs/RELEASE_CHECKLIST.md`).

## Phone-assisted setup and remote (in progress)

- [x] TV-hosted companion page reached directly by scanning the QR; no external hosting
- [x] Direct connection on scan, with no TV-side approval or verification code
- [x] Multiple phones can connect and control the TV with independent sequence counters
- [x] Phone-assisted onboarding for password and API-key sign-in
- [x] Remote commands with per-client sequence checks, acknowledgement, rate and size limits
- [x] TV command controller with app-level focus, text and playback actions
- [x] Settings entry point, connected status, re-pair QR reuse, and on-TV revoke
- [x] Companion phone remote page and setup-to-remote continuation
- [x] Native Android/iOS phone mode switch between Immich TV and remote, available before sign-in
- [x] Touch remote dashboard with D-pad, center OK, Back, text controls, and playback controls
- [x] TV-selectable Wi-Fi server or BLE GATT remote transport, both bootstrapped by TV QR
- [x] TV text-field focus status shared by the native remote and hosted companion page
- [x] BLE framing, invitation validation, phone client, dashboard, and form-factor unit/widget coverage
- [ ] Run real Android TV + Android Chrome/iOS Safari network and remote device matrix
- [ ] Run Android phone + Android TV BLE GATT pairing and navigation on physical hardware
- [ ] Run iPhone + BLE-capable Android TV pairing, scan permission, and text-entry matrix
- [ ] Verify Bluetooth-off, permission-denied, unsupported-host, reconnect, and Wi-Fi fallback messaging on devices
- [ ] Complete independent security review of the plain local transport and Android local-network permission validation
- [ ] Update packaging/release docs and screenshots once the feature ships

## Immediate Next Slice

- [ ] Measure image memory behavior and scroll smoothness on real TV-class hardware.
- [x] Refine thumbnail cache sizing and smarter prefetch windows for large libraries.
- [x] Add retry and degraded-network handling for library browsing (offline banner + manual retry).
- [x] Extend retry/fallback handling to image playback failures.
- [x] Release HLS sessions explicitly and add a Settings toggle for the Alpha streaming feature.
- [ ] Add browser-side HLS support for platforms without native HLS playback.
- [x] Document Android TV launcher metadata and packaging checks.
- [ ] Run the TV device checklist in `docs/ANDROID_TV_PACKAGING.md` on real hardware.
