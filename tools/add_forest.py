#!/usr/bin/env python3
"""Tells a built track how thick the forest is around it, and which land theme to use.

python3 tools/add_forest.py built.json out.json <start lat> <start lon> <land> <region> <name>

Tree cover: Hansen/UMD/Google/USGS/NASA, accessed through Global Nature Watch, CC BY 4.0, 30 m squares, as of 2000.
Adds city.forest: one byte per ground cell, 0 open to 4 thick, and takes out the single trees it replaces.
"""
import base64
import io
import json
import math
import sys
import urllib.request

import numpy as np
from PIL import Image

SRC, OUT, LAT, LON, LAND, REGION, NAME = sys.argv[1:8]
URL = "https://tiles.globalforestwatch.org/umd_tree_cover_density_2000/v1.8/dynamic/%d/%d/%d.png?implementation=tcd_%d"
SCALE, ZOOM, LEVELS = 0.8, 14, (10, 30, 50, 75)          # the first two as in track_maker.gd
track = json.load(open(SRC))
city, points = track["city"], np.array(track["points"], float)


def spot(lat, lon):
    n = 2 ** ZOOM
    return (lon + 180) / 360 * n, (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n


tx, ty = spot(float(LAT), float(LON))
size = 40075016.686 * math.cos(math.radians(float(LAT))) / 2 ** ZOOM * SCALE
ox, oy = round(tx - points[0][0] / size), round(ty - points[0][2] / size)
miss = math.hypot((tx - ox) * size - points[0][0], (ty - oy) * size - points[0][2])
assert miss < 250, f"the start is {miss:.0f} m from where the track begins"

g = city["ground"]
cols, cell = g["cols"], g["cell"]
rows = len(g["h"]) // cols
cx, cz = np.meshgrid(g["x"] + np.arange(cols) * cell, g["z"] + np.arange(rows) * cell)
u, v = (cx / size + ox) / 2, (cz / size + oy) / 2        # in tiles of the zoom level above, close to the data's 30 m
cover = np.zeros((rows, cols), np.uint8)
for x in range(int(u.min()), int(u.max()) + 1):
    for y in range(int(v.min()), int(v.max()) + 1):
        here = (u.astype(int) == x) & (v.astype(int) == y)
        for k, level in enumerate(LEVELS):
            ask = urllib.request.Request(URL % (ZOOM - 1, x, y, level), headers={"User-Agent": "GeoKart (github.com/amruthwo/GeoKart)"})
            a = np.asarray(Image.open(io.BytesIO(urllib.request.urlopen(ask, timeout=30).read())).convert("RGBA"))[..., 3] > 0
            cover[here] += a[((v[here] - y) * 256).astype(int).clip(0, 255), ((u[here] - x) * 256).astype(int).clip(0, 255)]

# Squares with a road through them count as half open. Beside the race the forest is as thick as just behind it.
grown = cover.copy()
for dr in (-2, -1, 0, 1, 2):
    for dc in (-2, -1, 0, 1, 2):
        grown = np.maximum(grown, np.roll(cover, (dr, dc), (0, 1)))
near = np.full(cover.shape, 1e9)
for x, _, z in points[::2]:
    c, r = int((x - g["x"]) / cell), int((z - g["z"]) / cell)
    s = np.s_[max(r - 5, 0):r + 6, max(c - 5, 0):c + 6]
    near[s] = np.minimum(near[s], np.hypot(cx[s] - x, cz[s] - z))
cover = np.where(near < 40, grown, cover)


def clear(x, z, room):
    c, r, k = int(round((x - g["x"]) / cell)), int(round((z - g["z"]) / cell)), int(room / cell) + 1
    s = np.s_[max(r - k, 0):r + k + 1, max(c - k, 0):c + k + 1]
    cover[s] = np.where(np.hypot(cx[s] - x, cz[s] - z) < room, 0, cover[s])


for b in city["buildings"]:
    p = np.array(b["p"]).reshape(-1, 2)
    m = p.mean(0)
    clear(*m, np.hypot(*(p - m).T).max() + 7)
for s in city["streets"]:
    p = np.array(s[2:]).reshape(-1, 3)
    for a, b in zip(p, p[1:]):
        for f in np.linspace(0, 1, max(int(math.dist(a, b) / 6), 1) + 1):
            q = a + (b - a) * f
            clear(q[0], q[2], s[0] / 2 + 5)
cover[np.array(g["g"]).reshape(rows, cols) == 2] = 0
city["forest"] = base64.b64encode(cover.tobytes()).decode()
city.update(land=LAND, region=REGION, theme="country", trees=[])
track["name"] = NAME
json.dump(track, open(OUT, "w"), separators=(",", ":"))
drawn = np.array(g["g"]).reshape(rows, cols) != 3
print(f"origin {ox},{oy}, start off by {miss:.0f} m; cover of the drawn land:", {k: f"{(cover[drawn] == k).mean():.0%}" for k in range(5)})
