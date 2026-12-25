"""Makes the Android launcher icons from art/geokart-icon.svg.  python3 tools/make_icons.py   (needs Inkscape)"""
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

OUT = Path("game/icons")
with tempfile.TemporaryDirectory() as tmp:
    png = f"{tmp}/icon.png"
    subprocess.run(["inkscape", "art/geokart-icon.svg", "-w", "1024", "-o", png], check=True, capture_output=True)
    art = np.asarray(Image.open(png).convert("RGB")).copy()

# The front wheel's hub is a gap in the artwork that shows the ocean. Paint it like the rear hub.
box = (slice(610, 800), slice(560, 660))
hub = art[box].astype(int)
hub_mask = (hub[..., 2] > hub[..., 0] + 90) & (hub[..., 2] > 150)
art[box][hub_mask] = (193, 207, 219)
full = Image.fromarray(art)

mask = Image.new("L", (768, 768), 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, 767, 767), 150, fill=255)
legacy = full.resize((768, 768), Image.LANCZOS).convert("RGBA")
legacy.putalpha(mask)
legacy.resize((192, 192), Image.LANCZOS).save(OUT / "icon_192.png")

# Adaptive icons only show the middle 288 of 432 pixels. The rest is for motion, so extend the edges.
ART = 304
pad = (432 - ART) // 2
small = np.asarray(full.resize((ART, ART), Image.LANCZOS))
Image.fromarray(np.pad(small, ((pad, pad), (pad, pad), (0, 0)), mode="edge")).save(OUT / "adaptive_background.png")
Image.new("RGBA", (432, 432), (0, 0, 0, 0)).save(OUT / "adaptive_foreground.png")

# One-color version for themed icons: the car's red panels, lamps and hubs, without the curbs.
a = art.astype(int)
red = (a[..., 0] > 180) & (a[..., 1] < 90) & (a[..., 2] < 90)
labels, _ = ndimage.label(ndimage.binary_dilation(red, iterations=2))
car = labels == np.bincount(labels[300:720, 200:820].ravel())[1:].argmax() + 1
ys, xs = np.nonzero(car)
region = np.zeros_like(car)
region[ys.min():ys.max() + 30, xs.min():xs.max()] = True
bright = (a[..., 0] > 230) & (a[..., 1] > 170) & (a[..., 2] < 90)
hull = ndimage.binary_closing(car, iterations=6)
shape = (car & red) | (bright & region & hull)
glyph = Image.fromarray((shape * 255).astype("uint8")).resize((ART, ART), Image.LANCZOS)
mono = Image.new("RGBA", (432, 432), (255, 255, 255, 0))
alpha = Image.new("L", (432, 432), 0)
alpha.paste(glyph, (pad, pad))
mono.putalpha(alpha)
mono.save(OUT / "adaptive_monochrome.png")
