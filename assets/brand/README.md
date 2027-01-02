# Brand assets

Immich TV follows the ZORA design system: black, white and equal-channel
grays only, Manrope for headings and Inter for body text. Store art is the one
exception: it takes its color from the photos, and the app UI in it stays as captured. The mark is eight
gray petals around an open centre, light to dark clockwise from the top.

Every file here and every platform icon is generated. Do not edit the PNGs by
hand; change the script and run it again from the repository root:

```sh
python tool/brand/generate_brand.py   # needs Pillow and Chrome or Edge; --store skips the platform icons
```

| Output | Use |
| --- | --- |
| `play/icon-512.png` | Play Console app icon |
| `play/feature-graphic-1024x500.png` | Play Console feature graphic |
| `play/tv-banner-1280x720.png` | Play Console Android TV banner |
| `play/showcase-*.png` | Eight captioned 1920 × 1080 showcase images (the Play Console maximum for TV) |
| `github/social-preview-1280x640.png` | GitHub repository social preview (Settings → General) |
| `mark-1024.png` | Transparent mark for other uses |
| `../png/banner.png` | README cover and web `og:image`; kept as is, not generated |
| `screenshots/*.png` | Raw 1920 × 1080 TV captures; Play Console Android TV screenshots |

The script also writes the Android launcher, adaptive and TV banner resources,
the iOS and macOS app icons, the Windows `.ico`, and the web icons.

The mark geometry lives in `tool/brand/zora_mark.py` and must match
`ImmichFlowerPainter` in
`lib/src/core/design_system/components/immich_logo.dart`.

## Store art

`tool/brand/store_art/store.html` holds the layouts and headlines, and
`render.py` draws them with headless Chrome. To redraw a few while editing:

```sh
python tool/brand/store_art/render.py home feature
```

Google Play rules to keep: headlines under 20 % of the image, no "best", "new",
"free" or "#1", no calls to install, no TV or hand mockups, and no near-black
or white background on the feature graphic. Show only what the app does.

`photos/<id>.jpg` are from [Lorem Picsum](https://picsum.photos) (Unsplash
photographers), the same pictures the demo profile uses.

## Refreshing screenshots

Capture from the Google TV 1080p emulator with the built-in demo profile, so
no personal library or account appears:

```sh
export ANDROID_SERIAL=emulator-5554
adb shell screencap -p /sdcard/s.png && adb pull /sdcard/s.png assets/brand/screenshots/timeline.png
```

Keep the file names the script and README expect: `home`, `search`, `viewer`,
`slideshow`, `screensaver`, `navigation`, `places`, `profiles`, `settings`,
`timeline`, `memories`, `shelves`, `people`, `albums` and
`slideshow-2`, `slideshow-3` (two more slideshow photos). Use Settings → Screensaver → Preview screensaver for
the screensaver shot. Don't capture the profile picker or the phone pairing
dialog with other accounts or a live QR on screen.

`phone-remote.png` is the companion page at 390 × 844 CSS px (2× scale) in
headless Chrome, talking to a local stand-in for the TV Server API so no real
session appears.
