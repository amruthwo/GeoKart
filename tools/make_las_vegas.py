"""Turns OpenStreetMap and elevation data into game/tracks/las_vegas.json.

python3 tools/make_las_vegas.py <cache folder> game/tracks/las_vegas.json

Raw downloads are kept in the cache folder, so rerunning doesn't hit the servers again.
"""
import json
import math
import sys
import urllib.parse
import urllib.request
import zlib
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
from shapely.geometry import LinearRing, Point, Polygon

CACHE, OUT = Path(sys.argv[1]), Path(sys.argv[2])
BBOX = (36.103, -115.178, 36.127, -115.156)
CENTER = (36.1155, -115.1670)
SCALE = 0.6          # shrinks the city so a lap suits karts
HILLS = 1.6          # exaggerates the gentle slope
WIDTH, VERGE = 16.0, 3.0
MIN_RADIUS = 24.0
ZOOM = 14
FLOOR = 3.6
TILES = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium"
AGENT = {"User-Agent": "geo-track-builder/0.1"}


def fetch(name, url, data=None):
    path = CACHE / name
    if not path.exists():
        body = urllib.parse.urlencode({"data": data}).encode() if data else None
        with urllib.request.urlopen(urllib.request.Request(url, body, AGENT), timeout=90) as r:
            path.write_bytes(r.read())
    return path


def overpass(name, query):
    return json.loads(fetch(name, "https://overpass-api.de/api/interpreter", query).read_text())["elements"]


def to_local(lat, lon):
    x = (lon - CENTER[1]) * 111320 * math.cos(math.radians(CENTER[0])) * SCALE
    return x, -(lat - CENTER[0]) * 110950 * SCALE


# --- Elevation
def tile_xy(lat, lon):
    n = 2**ZOOM
    return (lon + 180) / 360 * n, (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n


x0, y1 = (int(v) for v in tile_xy(BBOX[0], BBOX[1]))
x1, y0 = (int(v) for v in tile_xy(BBOX[2], BBOX[3]))
rows = []
for ty in range(y0, y1 + 1):
    row = []
    for tx in range(x0, x1 + 1):
        a = np.asarray(Image.open(fetch(f"t_{tx}_{ty}.png", f"{TILES}/{ZOOM}/{tx}/{ty}.png")).convert("RGB"), float)
        row.append(a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768)
    rows.append(np.hstack(row))
terrain = gaussian_filter(np.vstack(rows), 6)


def elevation(x, z):
    lat = CENTER[0] - z / (110950 * SCALE)
    lon = CENTER[1] + x / (111320 * math.cos(math.radians(CENTER[0])) * SCALE)
    tx, ty = tile_xy(lat, lon)
    return float(map_coordinates(terrain, [[(ty - y0) * 256], [(tx - x0) * 256]], order=1, mode="nearest")[0])


# --- Centerline
relation = overpass("rel.json", "[out:json][timeout:60];relation(16696508);out geom;")[0]
line = []
for m in relation["members"]:
    if m["type"] == "way" and m["role"] in ("forward", "backward"):
        g = [to_local(p["lat"], p["lon"]) for p in m["geometry"]]
        g = g[::-1] if m["role"] == "backward" else g
        line += g if not line else g[1:]
line = np.array(line)


def resample(p, step):
    closed = np.vstack([p, p[:1]])
    d = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(closed, axis=0).T))])
    n = int(round(d[-1] / step))
    at = np.arange(n) * d[-1] / n
    return np.column_stack([np.interp(at, d, closed[:, k]) for k in (0, 1)])


def radii(p):
    a, b = p - np.roll(p, 1, 0), np.roll(p, -1, 0) - p
    turn = np.abs(np.arctan2(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0], (a * b).sum(1)))
    return np.hypot(*b.T) / np.maximum(turn, 1e-6)


STEP = 4.0
path = resample(gaussian_filter1d(resample(line, STEP), 1.5, axis=0, mode="wrap"), STEP)
for _ in range(4000):
    tight = radii(path) < MIN_RADIUS
    if not tight.any():
        break
    # Relax only around corners that are too tight, leaving the rest where the real road is.
    w = np.clip(gaussian_filter1d(tight.astype(float), 3, mode="wrap") * 4, 0, 1)[:, None]
    path = path + w * 0.5 * ((np.roll(path, 1, 0) + np.roll(path, -1, 0)) / 2 - path)
    path = resample(path, STEP) if _ % 20 == 19 else path
path = resample(path, STEP)
ring = LinearRing(path)
base = min(elevation(*p) for p in path[::5])


def height(x, z):
    return (elevation(x, z) - base) * SCALE * HILLS


ys = gaussian_filter1d([height(*p) for p in path], 6, mode="wrap")
points = [[round(float(x), 2), round(float(y), 2), round(float(z), 2)] for (x, z), y in zip(path, ys)][::3]

# --- Boost pads on straights, spread around the lap
straight = np.minimum(radii(path), 900)
score = np.array([np.roll(straight, -i)[:30].min() for i in range(len(path))])
pads = []
for i in np.argsort(-score, kind="stable"):
    f = i / len(path)
    if 0.03 < f < 0.97 and all(min(abs(f - p), 1 - abs(f - p)) > 0.13 for p in pads):
        pads.append(f)
    if len(pads) == 6:
        break

# --- Buildings
shoulder = WIDTH / 2 + VERGE
corridor = ring.buffer(shoulder + 5.0)
SIGNS = {
    "Caesars Palace Hotel and Casino": ("SALAD PALACE", 0), "Venetian Expo": ("THE VENUSIAN", 1),
    "The Palazzo": ("THE PLAZZ-OH", 3), "Treasure Island Hotel and Casino": ("LEISURE ISLAND", 2),
    "Harrah's Las Vegas": ("HURRAH'S", 4), "The LINQ Hotel + Experience": ("THE BLINQ", 1),
    "Flamingo Las Vegas": ("FLAMIN' GO", 0), "Paris Las Vegas": ("PLASTER OF PARIS", 3),
    "The Cosmopolitan Boulevard Tower": ("COSMIC POLITAN", 4), "Miracle Mile Shops and Planet Hollywood Self Parking": ("PLANET JOLLYWOOD", 1),
    "Wynn Employee Parking": ("THE WINN-ISH", 3), "Best Western Plus Casino Royale-Center Strip": ("CASINO ROYAL-TEA", 0),
    "Horseshoe Las Vegas Hotel & Casino - A Caesars Rewards Destination": ("HORSE SHOO", 2),
    "Bellagio Las Vegas": ("BELLY-JOE'S", 2), "Ellis Island Hotel": ("JELLY'S ISLAND", 4),
    "Fashion Show Mall": ("FASHION WOE MALL", 0), "Hard Rock Las Vegas": ("SOFT ROCK", 3),
    "The Westin Las Vegas Hotel": ("THE EASTIN", 1), "Grand Prix Plaza": ("GRAND PRIZE PLAZA", 2),
}
buildings, signs, orb = [], [], None
for e in overpass("buildings.json", f"[out:json][timeout:60][bbox:{','.join(map(str, BBOX))}];way[\"building\"];out tags geom;"):
    t = e["tags"]
    if t["building"] in ("roof", "carport", "bridge", "construction") or len(e["geometry"]) < 4:
        continue
    poly = Polygon([to_local(p["lat"], p["lon"]) for p in e["geometry"]]).buffer(0)
    name = t.get("name", "")
    if name == "Sphere":
        orb = poly.centroid
        continue
    if name in SIGNS:
        near = ring.project(poly.centroid)
        p, q = ring.interpolate(near), ring.interpolate((near + 2) % ring.length)
        cross = (q.x - p.x) * (poly.centroid.y - p.y) - (q.y - p.y) * (poly.centroid.x - p.x)
        signs.append({"text": SIGNS[name][0], "color": SIGNS[name][1], "at": near / ring.length, "side": 1 if cross > 0 else -1})
    poly = poly.difference(corridor)
    if poly.geom_type != "Polygon":
        poly = max(getattr(poly, "geoms", []), key=lambda g: g.area, default=None)
    if poly is None or poly.area < 40:
        continue
    poly = Polygon(poly.simplify(0.6).exterior)
    seed = zlib.crc32(str(e["id"]).encode()) % 1000 / 1000
    try:
        tall = float(t["height"].split()[0])
    except (KeyError, ValueError):
        levels = t.get("building:levels", "")
        if levels.isdigit():
            tall = int(levels) * FLOOR
        elif t["building"] == "hotel" and poly.area < 4000:
            tall = (6 + 12 * seed) * FLOOR
        else:
            tall = (2 + 3 * seed) * FLOOR
    c = poly.representative_point()
    buildings.append({
        "p": [round(v, 1) for xy in list(poly.exterior.coords)[:-1] for v in xy],
        "h": round(tall * SCALE, 1), "y": round(height(c.x, c.y) - 2, 1), "s": round(seed, 3),
    })

# Keep signs readable: at least 45 m apart on the same side.
signs.sort(key=lambda s: s["at"])
kept = []
for s in signs:
    while any(k["side"] == s["side"] and abs(k["at"] - s["at"]) * ring.length < 45 for k in kept):
        s["at"] = (s["at"] + 15 / ring.length) % 1
    s["at"] = round(s["at"], 4)
    kept.append(s)

# --- Ground, sunk a little under the road
CELL = 14.0
lo, hi = path.min(0) - 260, path.max(0) + 260
cols, nrows = (int(v) for v in (hi - lo) / CELL + 1)
ground = []
for r in range(nrows):
    for c in range(cols):
        x, z = lo[0] + c * CELL, lo[1] + r * CELL
        h = height(x, z) - 0.5
        q = Point(x, z)
        if ring.distance(q) < shoulder + CELL * 1.5:
            h = min(h, ys[int(ring.project(q) / ring.length * len(ys)) % len(ys)] - 1.0)
        ground.append(round(h, 1))


def landmark(kind, lat, lon, radius):
    x, z = to_local(lat, lon)
    p = Point(x, z)
    room = ring.distance(p) - shoulder - 3
    if room < radius:
        # Slide straight away from the road until it fits.
        n = ring.interpolate(ring.project(p))
        k = (radius + shoulder + 3) / max(p.distance(n), 0.01)
        x, z = n.x + (x - n.x) * k, n.y + (z - n.y) * k
    return {"kind": kind, "x": round(x, 1), "z": round(z, 1), "y": round(height(x, z), 1), "r": radius}


orb_r = round(min(78 * SCALE, ring.distance(orb) - shoulder - 4), 1)
landmarks = [
    {"kind": "orb", "x": round(orb.x, 1), "z": round(orb.y, 1), "y": round(height(orb.x, orb.y), 1), "r": orb_r},
    landmark("wheel", 36.11757, -115.16817, 14.0),
    landmark("tower", 36.11253, -115.17215, 19.0),
]
boxes = [Point(m["x"], m["z"]).buffer(m["r"] * 0.9) for m in landmarks]
buildings = [b for b in buildings if not any(Polygon(np.reshape(b["p"], (-1, 2))).buffer(0).intersects(k) for k in boxes)]

# Palms line the boulevard itself, the long western stretch.
strip = [round(i / len(path), 4) for i in range(len(path)) if path[i][0] < to_local(0, -115.1692)[0]]
OUT.write_text(json.dumps({
    "name": "Las Vegas", "width": WIDTH, "verge": VERGE, "points": points,
    "boost_pads": sorted(round(p, 4) for p in pads),
    "source": "Roads and buildings (c) OpenStreetMap contributors, ODbL 1.0. Elevation: Terrain Tiles, USGS.",
    "city": {
        "buildings": buildings, "signs": kept, "landmarks": landmarks, "palms": [strip[0], strip[-1]],
        "ground": {"x": round(float(lo[0]), 1), "z": round(float(lo[1]), 1), "cell": CELL, "cols": cols, "h": ground},
    },
}, separators=(",", ":")))
print(f"lap {ring.length:.0f} m, tightest {radii(path).min():.0f} m, climb {max(ys) - min(ys):.1f} m, {len(buildings)} buildings, "
      f"tallest {max(b['h'] for b in buildings)} m, {len(kept)} signs, orb r {orb_r}, simple {ring.is_simple}, {OUT.stat().st_size // 1024} KB")
