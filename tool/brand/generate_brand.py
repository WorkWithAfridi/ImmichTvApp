"""Generate every Immich TV brand asset from the ZORA mark.

Run from the repository root:

    python tool/brand/generate_brand.py            # everything
    python tool/brand/generate_brand.py --store    # only store and GitHub art

Needs Pillow, and Chrome or Edge for the store art (see store_art/render.py).
Reads the fonts in assets/fonts. Writes the platform icons in place and the
store and GitHub art to assets/brand.
"""
from __future__ import annotations

import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
from zora_mark import (  # noqa: E402
    BORDER,
    CANVAS,
    SURFACE,
    TEXT,
    TEXT_SECONDARY,
    mark,
)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BRAND = os.path.join(ROOT, "assets", "brand")
FONTS = os.path.join(ROOT, "assets", "fonts")

# Share of an icon tile the mark's box takes. The petals fill 84 % of the
# box, so 0.72 leaves the drawn mark at about 60 % of the tile.
ICON_MARK = 0.72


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


def store_and_github() -> None:
    save(square_icon(512), "assets", "brand", "play", "icon-512.png", rgb=True)
    save(mark(1024), "assets", "brand", "mark-1024.png")
    # Graphics built from photos and captures need a browser to lay out.
    subprocess.run(
        [sys.executable, path("tool", "brand", "store_art", "render.py")], check=True)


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
