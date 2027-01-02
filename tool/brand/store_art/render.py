"""Render the Play Store and GitHub art from store.html with headless Chrome or Edge.

    python tool/brand/store_art/render.py            # every frame
    python tool/brand/store_art/render.py home feature

Needs Pillow and Chrome or Edge (set CHROME to use another binary). Writes
24-bit PNGs under assets.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parents[2] / "assets"

TV = (1920, 1080)
FRAMES = {
    "feature": ("brand/play/feature-graphic-1024x500", (1024, 500)),
    "tv-banner": ("brand/play/tv-banner-1280x720", (1280, 720)),
    "social": ("brand/github/social-preview-1280x640", (1280, 640)),
    # README banner, also the web og:image.
    "readme": ("png/banner", (1600, 900)),
    **{
        name: (f"brand/play/showcase-{i:02d}-{name}", TV)
        for i, name in enumerate(
            ("home", "shelves", "search", "slideshow", "people",
             "places", "screensaver", "server"), start=1)
    },
}


def browser() -> str:
    candidates = [
        os.environ.get("CHROME"),
        r"C:\Program Files\Google\Chrome\Application\chrome.exe",
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
        shutil.which("google-chrome"),
        shutil.which("chromium"),
    ]
    for path in candidates:
        if path and os.path.exists(path):
            return path
    sys.exit("Chrome or Edge not found; set CHROME to its path.")


def render(name: str) -> str:
    stem, (w, h) = FRAMES[name]
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        raw = Path(tmp) / "raw.png"
        # Drawn at 2x and scaled down, so tilted edges and text stay smooth.
        subprocess.run(
            [browser(), "--headless=new", "--hide-scrollbars",
             "--allow-file-access-from-files", "--force-device-scale-factor=2",
             f"--user-data-dir={tmp}/profile", f"--window-size={w},{h}",
             "--virtual-time-budget=8000", f"--screenshot={raw}",
             f"{(HERE / 'store.html').as_uri()}?frame={name}"],
            check=True, capture_output=True, timeout=90)
        image = Image.open(raw).convert("RGB").resize((w, h), Image.LANCZOS)
    out = ASSETS / f"{stem}.png"
    image.save(out, optimize=True)
    return out.name


def main() -> None:
    names = sys.argv[1:] or list(FRAMES)
    with ThreadPoolExecutor(3) as pool:
        for written in pool.map(render, names):
            print("wrote", written)


if __name__ == "__main__":
    main()
