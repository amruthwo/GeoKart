"""Draws the GeoKart logo from the Bangers font.  python3 tools/make_logo.py game/logo.png"""
import math
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

K = 2                      # draw at double size, then shrink for smooth edges
W, H = 1500 * K, 520 * K
INK = (24, 13, 52, 255)
FONT = ImageFont.truetype("game/fonts/Bangers-Regular.ttf", 330 * K)
LAND = [  # simplified outlines of the Americas and west Africa, on a globe from -1 to 1
    [(-0.95, -0.42), (-0.62, -0.72), (-0.2, -0.82), (0.16, -0.7), (0.02, -0.52), (0.2, -0.42), (-0.02, -0.26), (-0.1, -0.06), (-0.2, -0.16), (-0.36, -0.1), (-0.24, 0.1), (-0.1, 0.16), (-0.3, 0.14), (-0.5, -0.08), (-0.66, -0.3)],
    [(-0.12, 0.14), (0.14, 0.16), (0.42, 0.38), (0.26, 0.62), (0.06, 0.96), (-0.06, 0.9), (-0.06, 0.56), (-0.2, 0.34)],
    [(1.05, -0.4), (0.74, -0.36), (0.6, -0.12), (0.74, 0.08), (0.92, 0.1), (1.05, 0.4)],
    [(0.3, -0.94), (0.52, -0.86), (0.4, -0.66), (0.28, -0.76)],
]


def gradient(size, stops):
    column = Image.new("RGBA", (1, size[1]))
    for y in range(size[1]):
        t = y / size[1] * (len(stops) - 1)
        i = min(int(t), len(stops) - 2)
        column.putpixel((0, y), tuple(round(a + (b - a) * (t - i)) for a, b in zip(stops[i], stops[i + 1])) + (255,))
    return column.resize(size)


def globe(r):
    """The O: a globe with a tire around it."""
    size = int(r * 2.5)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(out)
    c = size / 2
    for k in range(22):
        a = math.tau * k / 22
        p = [(c + math.cos(a + t) * q, c + math.sin(a + t) * q) for t, q in ((-0.1, r * 0.95), (0.1, r * 0.95), (0.085, r * 1.09), (-0.085, r * 1.09))]
        d.polygon(p, fill=(58, 48, 92, 255))
    d.ellipse((c - r, c - r, c + r, c + r), fill=(58, 48, 92, 255))
    d.ellipse((c - r * 0.9, c - r * 0.9, c + r * 0.9, c + r * 0.9), outline=(104, 92, 150, 255), width=int(r * 0.035))
    d.ellipse((c - r * 0.84, c - r * 0.84, c + r * 0.84, c + r * 0.84), fill=(255, 255, 255, 255))
    d.ellipse((c - r * 0.77, c - r * 0.77, c + r * 0.77, c + r * 0.77), fill=INK)
    s = r * 0.72
    sea = Image.new("L", (size, size), 0)
    ImageDraw.Draw(sea).ellipse((c - s, c - s, c + s, c + s), fill=255)
    ball = gradient((size, size), [(80, 215, 255), (20, 120, 235), (30, 60, 180)])
    land = Image.new("L", (size, size), 0)
    for outline in LAND:
        ImageDraw.Draw(land).polygon([(c + x * s, c + y * s) for x, y in outline], fill=255)
    land = land.filter(ImageFilter.GaussianBlur(r * 0.035)).point(lambda v: min(255, max(0, (v - 100) * 6)))
    ball.paste((60, 215, 110, 255), (0, 0), land)
    shine = Image.new("L", (size, size), 0)
    ImageDraw.Draw(shine).ellipse((c - s * 0.62, c - s * 0.86, c - s * 0.08, c - s * 0.62), fill=150)
    ball.paste((255, 255, 255, 255), (0, 0), shine.rotate(28))
    out.paste(ball, (0, 0), sea)
    return out


def spread(mask, r):
    """Grows a mask by r pixels with round corners."""
    return mask.filter(ImageFilter.GaussianBlur(r * 0.6)).point(lambda v: min(255, max(0, (v - 18) * 12)))


def main():
    face = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    colors = {"GEO": [(255, 250, 150), (255, 205, 40), (255, 130, 10)], "KART": [(255, 150, 90), (255, 60, 70), (215, 10, 95)]}
    x = 80 * K
    for i, letter in enumerate("GEOKART"):
        ramp = colors["GEO" if i < 3 else "KART"]
        # Letters grow from both ends toward the middle and rise along a gentle arc.
        middle = 1 - abs(i - 3) / 3
        grow = 1.0 + 0.10 * (1 - middle)
        y = H * 0.5 - 22 * K * middle
        if letter == "O":
            tile = globe(124 * K)
            face.alpha_composite(tile, (int(x - 32 * K), int(y - tile.height / 2)))
            x += 240 * K
            continue
        left, top, right, bottom = FONT.getbbox(letter)
        w, h = right - left, bottom - top
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).text((-left, -top), letter, font=FONT, fill=255)
        mask = mask.resize((int(w * 1.06), int(h * grow)), Image.LANCZOS)
        tile = gradient(mask.size, ramp)
        tile.putalpha(mask)
        tile = tile.rotate((3 - i) * 1.6, expand=True, resample=Image.BICUBIC)
        face.alpha_composite(tile, (int(x), int(y - tile.height / 2)))
        # Slanted letters need tightening where a gap opens up.
        x += mask.width + {"K": -34, "A": 0, "R": -14}.get(letter, 7) * K

    shape = face.getchannel("A")
    white = spread(shape, 9 * K)
    ink = spread(white, 15 * K)
    block = Image.new("L", (W, H), 0)
    for k in range(0, 26 * K, 2):
        block.paste(255, (int(-k * 0.35), k), ink)
    logo = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    logo.paste(INK, (0, 0), block)
    logo.paste((255, 255, 255, 255), (0, 0), white)
    gap = spread(shape, 2 * K)
    logo.paste(INK, (0, 0), gap)
    logo.alpha_composite(face)
    logo = logo.crop(logo.getbbox())
    logo.resize((1200, round(logo.height * 1200 / logo.width)), Image.LANCZOS).save(sys.argv[1])


if __name__ == "__main__":
    main()
