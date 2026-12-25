"""Makes the Android launcher icons from the game's own art: the globe in the logo and a car model.

    godot --path game -s res://tests/shot_icon.gd -- <folder> 0
    python3 tools/make_icons.py <folder>/icon_0 [preview.png]
"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from make_logo import INK, globe, gradient, spread

OUT = Path("game/icons")
# Phones may show only the middle two thirds, so everything is drawn on a larger canvas.
SEEN = 1024
SIZE = SEEN * 3 // 2
EDGE = (SIZE - SEEN) // 2
WHITE = (255, 255, 255, 255)
RED = (242, 46, 78, 255)


def curve(t):
    """The inside edge of the road, sweeping from the lower right up behind the car. t runs from 0 to 1."""
    a, b, c = (0.40 * SEEN, 1.36 * SEEN), (0.60 * SEEN, 0.74 * SEEN), (1.45 * SEEN, 0.66 * SEEN)
    return tuple(EDGE + (1 - t) ** 2 * p + 2 * t * (1 - t) * q + t * t * r for p, q, r in zip(a, b, c))


def background():
    sky = gradient((SIZE, SIZE), [(70, 30, 150), (120, 40, 175), (255, 95, 130), (255, 170, 90)])
    d = ImageDraw.Draw(sky)
    # Rays behind the globe.
    cx, cy = SIZE / 2, EDGE + SEEN * 0.415
    rays = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    for k in range(14):
        a = math.tau * k / 14
        ImageDraw.Draw(rays).polygon([(cx, cy)] + [(cx + math.cos(a + w) * SIZE, cy + math.sin(a + w) * SIZE) for w in (-0.11, 0.11)], fill=(255, 255, 255, 34))
    sky.alpha_composite(rays)
    ball = globe(SEEN * 0.395)
    halo = Image.new("L", (SIZE, SIZE), 0)
    spot = (int(cx - ball.width / 2), int(cy - ball.height / 2))
    halo.paste(ball.getchannel("A"), spot)
    sky.paste(INK, (0, 0), spread(halo, 16))
    sky.alpha_composite(ball, spot)
    # Road, then grass inside the bend, with a striped curb between them.
    top = EDGE + SEEN * 0.70
    d.rectangle((0, top, SIZE, SIZE), fill=(62, 58, 98, 255))
    d.rectangle((0, top - 12, SIZE, top + 8), fill=INK)
    edge = [curve(i / 160) for i in range(161)]
    d.polygon(edge + [(SIZE, SIZE)], fill=(60, 205, 105, 255))
    def band(first, last, half, color):
        sides = ([], [])
        for i in range(first, last + 1):
            (ax, ay), (bx, by) = edge[max(i - 1, 0)], edge[min(i + 1, 160)]
            long = math.hypot(bx - ax, by - ay)
            for side, way in zip(sides, (-1, 1)):
                side.append((edge[i][0] - (by - ay) / long * half * way, edge[i][1] + (bx - ax) / long * half * way))
        d.polygon(sides[0] + sides[1][::-1], fill=color)

    band(0, 160, 48, INK)
    for i in range(0, 160, 10):
        band(i, i + 10, 36, WHITE if i // 10 % 2 else RED)
    return sky


def speed_and_smoke():
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    mask = Image.new("L", (SIZE, SIZE), 0)
    d = ImageDraw.Draw(mask)
    for x, y, r in ((0.82, 0.775, 0.055), (0.88, 0.75, 0.042), (0.875, 0.81, 0.046), (0.925, 0.785, 0.028)):
        d.ellipse([EDGE + SEEN * v for v in (x - r, y - r, x + r, y + r)], fill=255)
    out.paste(INK, (0, 0), spread(mask, 13))
    out.paste(WHITE, (0, 0), mask)
    return out


def car(prefix):
    ink = Image.open(prefix + "_ink.png").convert("RGB")
    cut = Image.open(prefix + "_cut.png").convert("RGBA").getchannel("A")
    box = cut.getbbox()
    ink, cut = ink.crop(box), cut.crop(box)
    wide = int(SEEN * 0.72)
    size = (wide, round(ink.height * wide / ink.width))
    ink, cut = ink.resize(size, Image.LANCZOS), cut.resize(size, Image.LANCZOS)
    spot = (EDGE + (SEEN - wide) // 2 - 6, EDGE + int(SEEN * 0.90) - size[1])
    shape = Image.new("L", (SIZE, SIZE), 0)
    shape.paste(cut, spot)
    out = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    # A shadow on the road, a white sticker rim, a thick outline, then the car.
    shadow = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(shadow).ellipse((spot[0] + 10, spot[1] + size[1] - 130, spot[0] + size[0] - 30, spot[1] + size[1] + 26), fill=150)
    out.paste(INK, (0, 0), shadow)
    out.alpha_composite(speed_and_smoke())
    out.paste(INK, (0, 0), spread(shape, 17))
    face = Image.new("RGBA", (SIZE, SIZE), INK)
    face.paste(ink, spot)
    out.paste(face, (0, 0), shape)
    return out, shape, face


def main():
    back = background()
    front, shape, face = car(sys.argv[1])
    whole = back.copy()
    whole.alpha_composite(front)
    whole = whole.crop((EDGE, EDGE, EDGE + SEEN, EDGE + SEEN))
    if len(sys.argv) > 2:
        whole.save(sys.argv[2])
        return
    mask = Image.new("L", (SEEN, SEEN), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, SEEN - 1, SEEN - 1), 200, fill=255)
    whole.putalpha(mask)
    whole.resize((192, 192), Image.LANCZOS).save(OUT / "icon_192.png")
    # Two layers, so the car moves a little against the globe when the phone animates the icon.
    back.convert("RGB").resize((432, 432), Image.LANCZOS).save(OUT / "adaptive_background.png")
    front.resize((432, 432), Image.LANCZOS).save(OUT / "adaptive_foreground.png")
    # One color, for themed icons: the car's bright parts.
    bright = np.asarray(face.convert("RGB")).max(axis=2) > 140
    glyph = ImageChops.multiply(shape, Image.fromarray((bright * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.5)))
    mono = Image.new("RGBA", (SIZE, SIZE), WHITE)
    mono.putalpha(glyph)
    mono.resize((432, 432), Image.LANCZOS).save(OUT / "adaptive_monochrome.png")


main()
