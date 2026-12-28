"""ZORA mark for Immich TV: the app's flower geometry in equal-channel grays.

Eight translucent circular petals around an open centre, light to dark
clockwise from the top. Shared by every generated brand asset so the launcher
icon, TV banner, store art and the in-app logo (ImmichLogo) match.
"""
import math
from PIL import Image, ImageDraw

CANVAS = (8, 8, 8)          # ZoraColors.canvas #080808
SURFACE = (18, 18, 18)      # ZoraColors.surface
TEXT = (245, 245, 245)      # ZoraColors.text
TEXT_SECONDARY = (184, 184, 184)
TEXT_MUTED = (163, 163, 163)
BORDER = (41, 41, 41)       # ZoraColors.borderSubtle

# Clockwise from the top, light to dark. Keep in sync with
# ImmichFlowerPainter in lib/src/core/design_system/components/immich_logo.dart.
PETAL_GRAYS = [245, 230, 210, 190, 170, 150, 130, 110]
PETAL_ALPHA = 0.92
ORBIT = 0.25    # petal centre distance, fraction of mark size
RADIUS = 0.17   # petal radius, fraction of mark size
# Petals reach ORBIT + RADIUS = 0.42 of the size from the centre, so the mark
# fills 84 % of its box, and the centre (ORBIT - RADIUS = 0.08) stays open.


def mark(size: int, background=None, supersample: int = 4) -> Image.Image:
    """The mark as RGBA, `size` px square. Transparent unless background."""
    s = size * supersample
    bg = (*background, 255) if background else (0, 0, 0, 0)
    out = Image.new("RGBA", (s, s), bg)
    c = s / 2
    r = s * RADIUS
    petals = []
    for i, g in enumerate(PETAL_GRAYS):
        a = i * 2 * math.pi / len(PETAL_GRAYS) - math.pi / 2
        x, y = c + math.cos(a) * s * ORBIT, c + math.sin(a) * s * ORBIT
        layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
        ImageDraw.Draw(layer).ellipse(
            (x - r, y - r, x + r, y + r), fill=(g, g, g, round(255 * PETAL_ALPHA))
        )
        petals.append(layer)
        out = Image.alpha_composite(out, layer)
    # Close the pinwheel: the first petal also overlaps the last, so every
    # petal sits over its clockwise predecessor.
    overlap = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    overlap.paste(petals[0], (0, 0), petals[-1].getchannel("A").point(lambda v: 255 if v else 0))
    out = Image.alpha_composite(out, overlap)
    return out.resize((size, size), Image.LANCZOS)
