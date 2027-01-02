# Release Notes

## 3.2.0+28

- **A new Home** — "For you" opens on one story over a full-screen photo: a birthday today, this day in past years, a month from the archive, or your favorites. Play has focus and starts the slideshow at once, "Play my day" plays all of today's memories, and the stories change slowly once around while you watch.
- **New shelves** — this month through the years, recent days, trips away from home, and Rediscover, which brings back older photos and picks others the next day. Albums, favorites and places take turns.
- **Hide from Home** — hold OK on a dated card, or open Options on the story, to keep a day, month, year or person off Home. Customize Home, also in Settings, turns shelves off and undoes it. This changes only this TV, never your library.
- **Fixed** — "On this day" shows only today's memories instead of everything near the date, birthdays carry the person's name, people follow Immich's own order without "0 photos", and the Timeline year filter no longer changes Home.
- **One button shape** — every button, chip and icon button has the same corners and height, and the focus ring no longer darkens the photo or button inside it.

## 3.1.1+27

- **Edge to edge** — screens use the whole TV. The 5 % overscan margin is halved, photo grids, Home, Search and Settings scroll to the bottom edge, and the Home shelves and Timeline years run off the right edge instead of stopping short.
- **Focus ring no longer clipped** — a focused album, person or photo at the edge of a grid now shows its whole ring.
- **Signed downloads** — the APK attached to GitHub releases is signed again, so it installs and updates over earlier signed builds.

## 3.1.0+26

- **Sign in with SSO** — servers that sign in through OAuth (Authentik, Keycloak, Authelia and others) now offer a third choice, labelled with the server's own button text. It opens your sign-in page on the TV and uses the redirect Immich's mobile app already registers, `app.immich:///oauth-callback`, so a server where the Immich phone app signs in with OAuth needs no changes. The TV then creates a read-only API key named "Immich TV" (you can revoke it under Account settings → API keys) and signs that temporary session out. Android and iOS only; providers that block embedded browsers, such as Google, still need an API key.
- **Works with the remote** — the sign-in page takes focus as soon as it opens: arrows and OK move between its fields, the TV keyboard's Next and Go keys move on and submit, and Back closes the page.
- **API key hint** — the sign-in screens now say that an API key also works for accounts that sign in with SSO.

## 3.0.0+25

Highlights for this release:

- **A new look** — Immich TV is redesigned in the ZORA style: black, white and grays, so your photos carry the color, with a clear focus ring on every screen and a new app icon. Text and controls are sized for the couch, so a 65-inch 4K TV no longer looks zoomed in.
- **Server addresses that just work** — type `photos.example.com`, `192.168.1.20`, `nas.local` or paste a page URL from your browser: the TV tries HTTPS first for internet hosts, HTTP and port 2283 for local ones, and keeps the address the server redirects to. This fixes sign-in on servers that redirect HTTP to HTTPS, and on reverse proxies that serve Immich under a path such as `/immich`. A sign-in page in front of Immich (Cloudflare Access, Authelia) or an untrusted certificate now gets its own explanation.
- **API keys** — spaces or line breaks inside a pasted key are removed, and a key missing permissions says what to grant.
- **"For you" home** — the app now opens on Home: shelves of On this day, your latest photos, favorites, albums (with their cover photos), people and places. Each shelf ends in "See all", and Back from any section returns to Home.
- **Voice search** — a mic button next to the search field opens the TV's speech recognizer; say "dog in snow" and the results appear. Remotes with a Search key open Search and start listening from anywhere. It is hidden on devices without a recognizer, and the app itself never records audio.
- **Screensaver** — after 10 idle minutes (or 5, 15, 30, or off in Settings) the TV shows your memories, favorites or whole library with a slow pan and zoom, the time, and when and where each photo was taken. Any key, including OK, only wakes the screen and returns to where you were.
- **TV screen saver** — Settings → Screensaver → "Show when the app is closed" offers a profile's photos as the Android TV system screen saver ("Immich TV photos"). It works only for profiles without a PIN and shows just a clock otherwise.
- **Slideshow from anywhere** — albums, people, places, memories, Favorites and search results have a Slideshow button. The setup adds Shuffle and a slow pan-and-zoom, and remembers your last choice.
- **Search** — a new Search destination at the top of the rail. Describe a photo ("beach at sunset") and Immich smart search finds it, or search by file name; results update as you type, and recent searches and suggestions are one press away.
- **Straight to sign-in** — onboarding opens on the server form; the separate "select input method" step is gone. "Type on your phone" and "Use system keyboard" sit above the field.
- **Faster typing on the TV keyboard** — server addresses get a digit row and `https://`, `http://`, `:2283`, `.com` and `/` keys; email gets `@` and domain keys. Rows wrap at their ends, holding select on Delete keeps deleting, and Shift reaches caps lock without a double press.
- **Any keyboard works** — a Bluetooth or USB keyboard and the remote's number keys type into the field, including PINs.
- **Phone and BLE typing respect the field** — text lands at the caret (never at the start), PIN fields take digits only and submit when complete, and the phone offers typing while the TV keyboard is focused.
- **A better phone remote** — the phone app and the TV's browser companion are redesigned in ZORA. Typing on the phone appears on the TV as you type, with no Send button; Done submits. Passwords stay hidden on the phone, and switching fields on the TV starts the phone text over. The round pad takes taps, holds to repeat, and swipes like a touchpad, and taps no longer get dropped while the TV responds.
- **Readable dates** — the info panel and slideshow show "June 1, 2025 at 06:00" instead of raw timestamps.
- **No focus traps** — Up and Down always leave a text field, in both keyboard modes; passwords can be shown with the remote.

## 2.0.0+24

Highlights for this release:

- **Phone setup from the TV** — a third input-method card lets you enter the Immich server URL and sign-in details on a phone instead of typing them with the TV remote.
- **TV-hosted companion** — the TV serves the phone page itself, so scanning the QR connects directly with no external site or deployment.
- **Direct connection** — scanning connects immediately; there is no approval code or confirmation step on the TV.
- **Multiple phones** — several phones can connect to the same TV and control it at once, each with its own command sequence.
- **Phone remote** — a touch D-pad, Select/Back, text entry, and playback controls drive the TV from Settings or after setup.
- **Focus and layout fixes** — the phone action is reachable by D-pad in Settings, the pairing dialog scales with the viewport, and sidebar navigation is cleaner.
- **Local transport** — details and commands travel over the trusted local network without transport encryption; TV keyboard entry remains the fallback.
- **Release gates** — security review of the plain local transport and real-device validation are still required.

## 1.7.0+23

Highlights for this release:

- **Video mute control** — a focusable mute/unmute button sits beside play/pause and applies to native and web playback.
- **Remote-first slideshow setup** — rebuilt as a D-pad-driven dialog with a single horizontally scrolling interval row, explicit focus states, and a full-width Cancel button.
- **More intervals** — 2, 3, 5, 8, 12, 20, 30, 45, and 60 seconds, with the last choice remembered.
- **Leaner web build** — the embedded marketing landing page and its `/app` gate were removed; the app now loads directly at `/`.
- **Docs and QA** — release checklist and web metadata updated to match the streamlined app.

## 1.6.0+22

Highlights for this release:

- **Continuous slideshow** — playback now loads the next paginated page near the end instead of looping over the initially loaded photos.
- **Places tab** — browse photos by city using Immich's map data, with a location rail and date-grouped grid.
- **Asset info overlay** — press `i` in the viewer for EXIF data, metadata, and OCR-detected text.
- **Brand refresh** — animated drawn flower splash, purple accent theme, ambient background, and a quieter near-black palette.
- **Drawer organization** — Library and Account sections, with a compact profile header on narrow screens.
- **Display care** — the wallpaper clock drifts slowly to reduce OLED burn-in.
- **Expanded tests** — coverage for slideshow paging, Places, asset info, and the new splash/theme components.

## 1.5.0+21

Highlights for this release:

- **Memories tab** — "On this day" and birthday memories grouped into one folder per year, with photos grouped by date inside each year.
- **Server capability detection** — Immich TV checks the server version and enabled features at sign-in and only calls newer APIs when supported.
- **Resilient browsing** — bounded retries for read requests and image loads, an offline banner with manual retry, and cached content that stays browsable during network drops.
- **Adaptive video** — optional HLS playback on Immich v3+ servers with automatic fallback and explicit session cleanup.
- **Integration coverage** — end-to-end onboarding, browse, profile switch, and sign-out tests.
- **Android TV packaging** — documented launcher metadata, banner assets, build commands, and a device checklist.
- **Performance tooling** — rebuild counters and an opt-in HUD (`--dart-define=immichtv.profile=true`) plus density-aware thumbnail prefetching.

## 1.4.x

- Saved profiles with optional PIN protection and an on-screen keyboard.
- Timeline, albums, people, favorites, fullscreen viewer, and slideshow.
- Demo mode for previewing the app without a private Immich server.
