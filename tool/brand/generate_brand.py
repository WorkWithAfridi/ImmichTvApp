"""Generate every Immich TV brand asset from the ZORA mark.

Run from the repository root:

    python tool/brand/generate_brand.py            # everything
    python tool/brand/generate_brand.py --store    # only store and GitHub art

Needs Pillow. Reads the fonts in assets/fonts and the raw 1920 x 1080 TV
captures in assets/brand/screenshots (demo profile only; see
assets/brand/README.md). Writes the platform icons in place and the store and
GitHub art to assets/brand.
"""
from __future__ import annotations

import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
from zora_mark import (  # noqa: E402
    BORDER,
    CANVAS,
    SURFACE,
    TEXT,
    TEXT_MUTED,
    TEXT_SECONDARY,
    mark,
)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BRAND = os.path.join(ROOT, "assets", "brand")
SHOTS = os.path.join(BRAND, "screenshots")
FONTS = os.path.join(ROOT, "assets", "fonts")

# Share of an icon tile the mark's box takes. The petals fill 84 % of the
# box, so 0.72 leaves the drawn mark at about 60 % of the tile.
ICON_MARK = 0.72
TAGLINE = "Your Immich library on the big screen"


def path(*parts: str) -> str:
    return os.path.join(ROOT, *parts)


def font(family: str, weight: int, size: float) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(
        os.path.join(FONTS, f"{family}-{weight}.ttf"), round(size)
    )


def save(img: Image.Image, *parts: str, rgb: bool = False) -> None:
    out = path(*parts)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    (img.convert("RGB") if rgb else img).save(out, optimize=True)
    print("wrote", os.path.relpath(out, ROOT).replace("\\", "/"))


# --- Icons -----------------------------------------------------------------


def square_icon(size: int, mark_share: float = ICON_MARK) -> Image.Image:
    """Full-bleed canvas square with the centred mark (store and iOS)."""
    img = Image.new("RGBA", (size, size), (*CANVAS, 255))
    m = mark(round(size * mark_share))
    img.alpha_composite(m, ((size - m.width) // 2, (size - m.height) // 2))
    return img


def rounded_icon(size: int, inset: float = 0.0, radius: float = 0.225) -> Image.Image:
    """Rounded tile on transparency (legacy launcher, desktop)."""
    ss = 4
    s = size * ss
    tile = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    pad = round(s * inset)
    box = (pad, pad, s - pad - 1, s - pad - 1)
    draw = ImageDraw.Draw(tile)
    draw.rounded_rectangle(
        box, radius=round((s - 2 * pad) * radius), fill=(*CANVAS, 255),
        outline=(*BORDER, 255), width=max(ss, round(s / 256)),
    )
    tile = tile.resize((size, size), Image.LANCZOS)
    inner = size - 2 * round(size * inset)
    m = mark(round(inner * ICON_MARK))
    tile.alpha_composite(m, ((size - m.width) // 2, (size - m.height) // 2))
    return tile


def android_icons() -> None:
    res = ("android", "app", "src", "main", "res")
    densities = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for name, scale in densities.items():
        save(rounded_icon(round(48 * scale), inset=1 / 12), *res,
             f"mipmap-{name}", "ic_launcher.png")
        # Adaptive foreground: 108 dp, mark kept inside the 66 dp safe zone.
        fg = Image.new("RGBA", (round(108 * scale),) * 2, (0, 0, 0, 0))
        m = mark(round(72 * scale))
        fg.alpha_composite(m, ((fg.width - m.width) // 2,) * 2)
        save(fg, *res, f"mipmap-{name}", "ic_launcher_foreground.png")
        save(tv_banner(round(320 * scale), round(180 * scale)), *res,
             f"drawable-{name}", "tv_banner.png", rgb=True)


def ios_icons() -> None:
    folder = ("ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    for size in (20, 29, 40, 50, 57, 58, 60, 72, 76, 80, 87, 100, 114, 120,
                 144, 152, 167, 180, 1024):
        # The App Store rejects icons with an alpha channel.
        save(square_icon(size), *folder, f"{size}.png", rgb=True)


def desktop_icons() -> None:
    folder = ("macos", "Runner", "Assets.xcassets", "AppIcon.appiconset")
    for size in (16, 32, 64, 128, 256, 512, 1024):
        # macOS tiles sit inside a 100/1024 margin.
        save(rounded_icon(size, inset=100 / 1024), *folder, f"app_icon_{size}.png")
    ico = rounded_icon(256, inset=1 / 32)
    out = path("windows", "runner", "resources", "app_icon.ico")
    ico.save(out, sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
    print("wrote windows/runner/resources/app_icon.ico")


def web_icons() -> None:
    save(square_icon(192), "web", "icons", "Icon-192.png", rgb=True)
    save(square_icon(512), "web", "icons", "Icon-512.png", rgb=True)
    # Maskable icons keep the mark inside the central 80 % circle.
    save(square_icon(192, 0.6), "web", "icons", "Icon-maskable-192.png", rgb=True)
    save(square_icon(512, 0.6), "web", "icons", "Icon-maskable-512.png", rgb=True)
    save(rounded_icon(32, radius=0.25), "web", "favicon.png")


# --- Wordmark and layouts --------------------------------------------------


def wordmark(draw: ImageDraw.ImageDraw, x: float, y: float, size: float) -> float:
    """Draw 'immich tv' with its left edge at x and cap top near y.

    Returns the right edge. 'tv' uses the secondary text gray: the old purple
    accent has no place in ZORA.
    """
    f = font("Manrope", 800, size)
    top = f.getbbox("immich")[1]
    draw.text((x, y - top), "immich", font=f, fill=TEXT)
    x2 = x + f.getlength("immich ")
    draw.text((x2, y - top), "tv", font=f, fill=TEXT_SECONDARY)
    return x2 + f.getlength("tv")


def lockup(img: Image.Image, x: float, cy: float, height: float) -> float:
    """Mark plus wordmark, vertically centred on cy. Returns the right edge."""
    m = mark(round(height))
    img.alpha_composite(m, (round(x), round(cy - height / 2)))
    size = height * 0.56
    f = font("Manrope", 800, size)
    l, t, r, b = f.getbbox("immich")
    draw = ImageDraw.Draw(img)
    return wordmark(draw, x + height * 1.12, cy - (b - t) / 2 - height * 0.03, size)


def tv_banner(w: int, h: int) -> Image.Image:
    img = Image.new("RGBA", (w, h), (*CANVAS, 255))
    height = h * 0.36
    # Centre the lockup: measure it first on a scratch canvas.
    scratch = Image.new("RGBA", (w * 2, h), (0, 0, 0, 0))
    right = lockup(scratch, 0, h / 2, height)
    lockup(img, (w - right) / 2, h / 2, height)
    return img


def framed(shot: Image.Image, width: int, radius: int) -> Image.Image:
    """Screenshot in a rounded frame with the ZORA subtle border."""
    h = round(shot.height * width / shot.width)
    shot = shot.convert("RGBA").resize((width, h), Image.LANCZOS)
    ss = 3
    mask = Image.new("L", (width * ss, h * ss), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, width * ss - 1, h * ss - 1), radius=radius * ss, fill=255)
    mask = mask.resize((width, h), Image.LANCZOS)
    out = Image.new("RGBA", (width, h), (0, 0, 0, 0))
    out.paste(shot, (0, 0), mask)
    border = Image.new("RGBA", (width * ss, h * ss), (0, 0, 0, 0))
    ImageDraw.Draw(border).rounded_rectangle(
        (0, 0, width * ss - 1, h * ss - 1), radius=radius * ss,
        outline=(*BORDER, 255), width=2 * ss)
    out.alpha_composite(border.resize((width, h), Image.LANCZOS))
    return out


def shot(name: str) -> Image.Image:
    return Image.open(os.path.join(SHOTS, f"{name}.png"))


def hero(w: int, h: int, screenshot: str = "home") -> Image.Image:
    """Lockup and tagline on the left, a real TV screen running off the right.

    The text column stops a clear gap short of the screen: the tagline wraps
    and the lockup shrinks rather than run into the frame.
    """
    img = Image.new("RGBA", (w, h), (*CANVAS, 255))
    frame = framed(shot(screenshot), round(w * 0.62), round(w * 0.012))
    frame_x = round(w * 0.45)
    img.alpha_composite(frame, (frame_x, round((h - frame.height) / 2)))

    x = w * 0.055
    limit = frame_x - w * 0.04
    lockup_h = h * 0.17
    scratch = Image.new("RGBA", (w * 2, h), (0, 0, 0, 0))
    lockup_w = lockup(scratch, 0, h / 2, lockup_h)
    if x + lockup_w > limit:
        lockup_h *= (limit - x) / lockup_w

    f = font("Inter", 500, h * 0.042)
    words = TAGLINE.split()
    lines = [TAGLINE]
    if f.getlength(TAGLINE) > limit - x:
        # Break where the two lines come out closest in length.
        cut = min(range(1, len(words)), key=lambda i: abs(
            f.getlength(" ".join(words[:i])) - f.getlength(" ".join(words[i:]))))
        lines = [" ".join(words[:cut]), " ".join(words[cut:])]
    line_h = h * 0.058
    small = font("Inter", 500, h * 0.031)
    # Centre the whole column (lockup, tagline, platform line) vertically.
    column = lockup_h + lockup_h * 0.32 + line_h * len(lines) + h * 0.02 + h * 0.04
    top = (h - column) / 2
    cy = top + lockup_h / 2
    lockup(img, x, cy, lockup_h)
    draw = ImageDraw.Draw(img)
    y = cy + lockup_h * 0.82
    for line in lines:
        draw.text((x, y), line, font=f, fill=TEXT_SECONDARY)
        y += line_h
    draw.text((x, y + h * 0.02), "Built for Android TV and Google TV",
              font=small, fill=TEXT_MUTED)
    return img


SHOWCASE = [
    ("home", "Opens on a memory", "Birthdays, this day in past years, and months worth revisiting, full screen."),
    ("shelves", "Something new every day", "Trips, recent days, this month through the years, and photos to rediscover."),
    ("slideshow", "Slideshow from anywhere", "Any album, person, place or search result, with shuffle and a slow pan and zoom."),
    ("viewer", "Made for the big screen", "Full-screen photos and video, all from the TV remote."),
    ("search", "Find any moment", "Smart search understands what is in a photo. Type, use a phone, or just say it."),
    ("screensaver", "Your photos when the TV rests", "A screensaver of memories or favorites, with the time and when each was taken."),
    ("customize", "Home, your way", "Choose your shelves, and hide any person or date. Your library never changes."),
    ("navigation", "Built for the remote", "Every screen works with a D-pad alone. Focus is always clear."),
]


def showcase(name: str, title: str, body: str) -> Image.Image:
    w, h = 1920, 1080
    img = Image.new("RGBA", (w, h), (*CANVAS, 255))
    draw = ImageDraw.Draw(img)
    draw.text((120, 56), title, font=font("Manrope", 800, 56), fill=TEXT)
    draw.text((120, 136), body, font=font("Inter", 400, 28), fill=TEXT_SECONDARY)
    m = mark(64)
    img.alpha_composite(m, (w - 120 - 64, 62))
    frame = framed(shot(name), 1440, 20)
    img.alpha_composite(frame, ((w - frame.width) // 2, h - frame.height - 50))
    return img


def store_and_github() -> None:
    save(square_icon(512), "assets", "brand", "play", "icon-512.png", rgb=True)
    save(hero(1024, 500), "assets", "brand", "play", "feature-graphic-1024x500.png", rgb=True)
    save(tv_banner(1280, 720), "assets", "brand", "play", "tv-banner-1280x720.png", rgb=True)
    for i, (name, title, body) in enumerate(SHOWCASE, start=1):
        save(showcase(name, title, body), "assets", "brand", "play",
             f"showcase-{i:02d}-{name}.png", rgb=True)
    save(hero(1280, 640), "assets", "brand", "github", "social-preview-1280x640.png", rgb=True)
    # README banner, also the web og:image.
    save(hero(1600, 900), "assets", "png", "banner.png", rgb=True)
    save(mark(1024), "assets", "brand", "mark-1024.png")


def main() -> None:
    if "--store" in sys.argv:
        store_and_github()
        return
    android_icons()
    ios_icons()
    desktop_icons()
    web_icons()
    store_and_github()


if __name__ == "__main__":
    main()
