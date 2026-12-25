"""Builds a track from real map data and a short description of a place. No AI involved.

python3 tools/make_track.py tools/places/san_francisco.json <cache folder> game/tracks/san_francisco.json

The description needs only a map area and a few points to drive through. The route between them, the hills,
buildings, trees and boost pads all follow from OpenStreetMap and USGS elevation. Signs and landmarks are optional.
Downloads are kept in the cache folder. For real wall colors, run this once, then tools/sample_facades.py on the
same cache, then this again.
"""
import colorsys
import heapq
import json
import math
import sys
import urllib.parse
import urllib.request
import zlib
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
from shapely import STRtree
from shapely.geometry import LinearRing, LineString, Point, Polygon
from shapely.ops import unary_union

PLACE, CACHE, OUT = json.loads(Path(sys.argv[1]).read_text()), Path(sys.argv[2]), Path(sys.argv[3])
CACHE.mkdir(exist_ok=True)
BBOX = PLACE["bbox"]
CENTER = ((BBOX[0] + BBOX[2]) / 2, (BBOX[1] + BBOX[3]) / 2)
SCALE, HILLS = PLACE.get("scale", 0.8), PLACE.get("hills", 1.0)
WIDTH, VERGE = PLACE.get("width", 16.0), PLACE.get("verge", 3.0)
SHOULDER = WIDTH / 2 + VERGE
ZOOM, FLOOR, STEP = 15, 3.3, 3.0
MX, MZ = 111320 * math.cos(math.radians(CENTER[0])) * SCALE, 110950 * SCALE
TILES = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium"
AGENT = {"User-Agent": "geo-track-builder/0.1"}


def fetch(name, url, data=None):
    path = CACHE / name
    if not path.exists():
        body = urllib.parse.urlencode({"data": data}).encode() if data else None
        with urllib.request.urlopen(urllib.request.Request(url, body, AGENT), timeout=90) as r:
            path.write_bytes(r.read())
    return path


def overpass(name, parts):
    area = ",".join(map(str, BBOX))
    query = f"[out:json][timeout:90];({''.join(p + f'({area});' for p in parts)});out geom tags;"
    return json.loads(fetch(name, "https://overpass-api.de/api/interpreter", query).read_text())["elements"]


def to_local(lat, lon):
    return (lon - CENTER[1]) * MX, -(lat - CENTER[0]) * MZ


# --- Elevation
def tile_xy(lat, lon):
    n = 2**ZOOM
    return (lon + 180) / 360 * n, (1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * n


PAD = 0.004
x0, y1 = (int(v) for v in tile_xy(BBOX[0] - PAD, BBOX[1] - PAD))
x1, y0 = (int(v) for v in tile_xy(BBOX[2] + PAD, BBOX[3] + PAD))
rows = []
for ty in range(y0, y1 + 1):
    row = []
    for tx in range(x0, x1 + 1):
        a = np.asarray(Image.open(fetch(f"e{ZOOM}_{tx}_{ty}.png", f"{TILES}/{ZOOM}/{tx}/{ty}.png")).convert("RGB"), float)
        row.append(a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768)
    rows.append(np.hstack(row))
terrain = gaussian_filter(np.vstack(rows), 2.5)


def elevation(x, z):
    tx, ty = tile_xy(CENTER[0] - np.asarray(z) / MZ, CENTER[1] + np.asarray(x) / MX)
    return map_coordinates(terrain, [np.atleast_1d((ty - y0) * 256), np.atleast_1d((tx - x0) * 256)], order=1, mode="nearest")


# --- Route: the shortest drive through every waypoint and back
roads = overpass("roads.json", ['way["highway"~"^(primary|secondary|tertiary|residential|unclassified|trunk|living_street|service|pedestrian)$"]', 'way["leisure"="park"]'])
graph, spot = defaultdict(list), {}
for e in roads:
    t = e.get("tags", {})
    if t.get("highway") in (None, "service", "pedestrian"):
        continue
    keys = [(round(p["lat"], 6), round(p["lon"], 6)) for p in e["geometry"]]
    for k in keys:
        spot[k] = to_local(*k)
    for a, b in zip(keys, keys[1:]):
        d = math.dist(spot[a], spot[b])
        graph[a].append((d, b))
        graph[b].append((d, a))


def drive(a, b):
    best, queue, back = {a: 0.0}, [(0.0, a)], {}
    while queue:
        d, k = heapq.heappop(queue)
        if k == b:
            break
        if d > best[k]:
            continue
        for run, n in graph[k]:
            if d + run < best.get(n, 1e18):
                best[n], back[n] = d + run, k
                heapq.heappush(queue, (d + run, n))
    out = [b]
    while out[-1] != a:
        out.append(back[out[-1]])
    return out[::-1]


stops = [min(spot, key=lambda k: math.dist(spot[k], to_local(*w))) for w in PLACE["route"]]
line = []
for a, b in zip(stops, stops[1:] + stops[:1]):
    line += drive(a, b)[:-1]
# Drop there-and-back spurs, which appear when a waypoint sits just off the loop.
trimmed = True
while trimmed:
    trimmed = False
    for i in range(len(line)):
        if line[i - 1] == line[(i + 1) % len(line)]:
            for j in sorted({i, (i + 1) % len(line)}, reverse=True):
                line.pop(j)
            trimmed = True
            break
(CACHE / "route.json").write_text(json.dumps([{"lat": a, "lon": b} for a, b in line]))
line = np.array([spot[k] for k in line])

if "slalom" in PLACE:
    # A famously twisty block, redrawn as curves wide enough for eight karts.
    s = PLACE["slalom"]
    a, b = (np.array(to_local(*s[k])) for k in ("from", "to"))
    i, j = (int(np.argmin(np.hypot(*(line - p).T))) for p in (a, b))
    a, b = line[i], line[j]
    t = np.linspace(0, 1, 60)
    way = (b - a) / math.dist(a, b)
    sway = np.sin(t * math.tau * s["waves"]) * s["swing"] * np.clip(np.minimum(t, 1 - t) * 8, 0, 1)
    bends = a + np.outer(t, b - a) + np.outer(sway, [-way[1], way[0]])
    line = np.vstack([line[:i], bends, line[j + 1:]]) if i < j else np.vstack([bends, line[j + 1:i]])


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


def least_radius(p):
    """Slaloms may be tighter than ordinary corners."""
    least = np.full(len(p), PLACE.get("min_radius", 24.0))
    if "slalom" in PLACE:
        near = LineString(bends[4:-4])
        least[[near.distance(Point(q)) < 9 for q in p]] = 15.0
    return least


path = resample(gaussian_filter1d(resample(line, STEP), 1.5, axis=0, mode="wrap"), STEP)
for k in range(4000):
    if k % 20 == 0:
        path = resample(path, STEP)
        least = least_radius(path)
    tight = radii(path) < least
    if not tight.any():
        break
    # Relax only around corners that are too tight, leaving the rest where the real road is.
    w = np.clip(gaussian_filter1d(tight.astype(float), 3, mode="wrap") * 4, 0, 1)[:, None]
    path = path + w * 0.5 * ((np.roll(path, 1, 0) + np.roll(path, -1, 0)) / 2 - path)
path = resample(path, STEP)
if "start" in PLACE:
    path = np.roll(path, -int(np.argmin(np.hypot(*(path - to_local(*PLACE["start"])).T))), axis=0)
ring = LinearRing(path)
L = ring.length
base = float(elevation(*path.T).min())


def height(x, z):
    return (elevation(x, z) - base) * SCALE * HILLS


SEA = (0.4 - base) * SCALE * HILLS - 0.6
# Light smoothing keeps the flat intersections between steep blocks, which is where karts take off.
ys = gaussian_filter1d(height(*path.T), 3.2, mode="wrap")
points = [[round(float(x), 2), round(float(y), 2), round(float(z), 2)] for (x, z), y in zip(path, ys)][::3]

straight = np.minimum(radii(path), 900)
score = np.array([np.roll(straight, -i)[:36].min() for i in range(len(path))])
climb = np.roll(ys, -12) - ys
score = score * np.where(climb > -1.5, 1.0, 0.05)    # no boosts down cliffs
pads = []
for i in np.argsort(-score, kind="stable"):
    f = i / len(path)
    if 0.03 < f < 0.97 and all(min(abs(f - p), 1 - abs(f - p)) > 0.13 for p in pads):
        pads.append(f)
    if len(pads) == 5:
        break

# --- Things beside the road
taken = []


def frame(at):
    p, q = ring.interpolate(at % L), ring.interpolate((at + 1) % L)
    f = np.array([q.x - p.x, q.y - p.y]) / max(p.distance(q), 1e-6)
    return np.array([p.x, p.y]), f, np.array([-f[1], f[0]])


def beside(at, side, out):
    p, _, right = frame(at)
    return p + right * side * (SHOULDER + out)


def is_free(at, side, out, radius):
    x, z = beside(at, side, out)
    if ring.distance(Point(x, z)) < SHOULDER + min(out, radius) - 0.5:
        return False    # the road curls back around this spot
    return all(math.hypot(x - a, z - b) > radius + c for a, b, c in taken)


def claim(at, side, out, radius, reach=60.0):
    for shift in sorted(np.arange(-reach, reach + 1, 3.0), key=abs):
        if is_free((at + shift) % L, side, out, radius):
            at = (at + shift) % L
            taken.append((*beside(at, side, out), radius))
            return at
    return None


def round2(*v):
    return [round(float(a), 1) for a in v]


raw = []
for e in overpass("buildings.json", ['way["building"]']):
    if len(e["geometry"]) >= 4:
        poly = Polygon([to_local(p["lat"], p["lon"]) for p in e["geometry"]]).buffer(0)
        if not poly.is_empty:
            raw.append((str(e["id"]), e["tags"], poly))

landmarks, heroes = [], []
for kind, lat, lon, radius in PLACE.get("landmarks", []):
    p = Point(to_local(lat, lon))
    near = ring.interpolate(ring.project(p))
    need = radius + SHOULDER + 2
    if p.distance(near) < need:
        k = need / max(p.distance(near), 0.01)
        p = Point(near.x + (p.x - near.x) * k, near.y + (p.y - near.y) * k)
    taken.append((p.x, p.y, radius))
    x, z, y = round2(p.x, p.y, max(height(p.x, p.y)[0], SEA))
    landmarks.append({"kind": kind, "x": x, "z": z, "y": y, "r": radius, "yaw": round(math.atan2(near.x - p.x, near.y - p.y), 3)})
    heroes.append(p.buffer(radius + 1))

parks = [Polygon([to_local(p["lat"], p["lon"]) for p in e["geometry"]]).buffer(0) for e in roads if e.get("tags", {}).get("leisure") == "park" and len(e["geometry"]) > 3]
green = unary_union(parks) if parks else Polygon()
# --- Ground
CELL = 10.0
lo, hi = path.min(0) - 230, path.max(0) + 230
for m in landmarks:
    # Reach out to landmarks on dry land, but let the ones at sea stand in the water.
    if m["y"] > SEA + 1:
        lo, hi = np.minimum(lo, (m["x"] - 90, m["z"] - 90)), np.maximum(hi, (m["x"] + 90, m["z"] + 90))
cols, nrows = (int(v) for v in (hi - lo) / CELL + 1)
gx, gz = np.meshgrid(lo[0] + np.arange(cols) * CELL, lo[1] + np.arange(nrows) * CELL)
h = height(gx.ravel(), gz.ravel()) - 0.5
near = STRtree([Point(p) for p in path])
grass = []
for i, (x, z) in enumerate(zip(gx.ravel(), gz.ravel())):
    q = Point(x, z)
    grass.append(int(green.contains(q)))
    if ring.distance(q) < SHOULDER + CELL * 1.6:
        # Stay under every bit of road close by, not only the nearest.
        around = near.query(q.buffer(SHOULDER + CELL * 1.2))
        h[i] = min(h[i], ys[around].min() - 0.9 if len(around) else h[i])


def land(x, z):
    """Height of the ground as drawn, which can differ from the real one near the road."""
    fx, fz = (x - lo[0]) / CELL, (z - lo[1]) / CELL
    i, k = int(fx), int(fz)
    if i < 0 or k < 0 or i >= cols - 1 or k >= nrows - 1:
        return float(height(x, z)[0])
    a, u, v = k * cols + i, fx - i, fz - k
    if u + v <= 1:
        return float(h[a] + (h[a + 1] - h[a]) * u + (h[a + cols] - h[a]) * v)
    d = h[a + cols + 1]
    return float(d + (h[a + cols] - d) * (1 - u) + (h[a + 1] - d) * (1 - v))


signs, sign_pads = [], []


def add_sign(text, color, style, at, side):
    wide = 5.4 if style == "pylon" else max(len(text) * 0.95, 8.0)
    out = 1.2 + wide * 0.45
    at = claim(at, side, out, wide / 2 + 0.8)
    if at is None:
        print("no room for", text)
        return
    signs.append({"text": text, "color": color, "style": style, "at": round(at / L, 5), "side": side, "wide": round(wide, 2)})
    sign_pads.append(Point(beside(at, side, out)).buffer(wide / 2 + 1.2))


for text, color, style, lat, lon, side in PLACE.get("extra_signs", []):
    add_sign(text, color, style, ring.project(Point(to_local(lat, lon))), side)
for key, t, poly in raw:
    if t.get("name") in PLACE.get("signs", {}) and ring.distance(poly) < 90:
        near = ring.project(poly.centroid)
        p, _, right = frame(near)
        add_sign(*PLACE["signs"][t["name"]], near, 1 if np.dot(np.array(poly.centroid.coords[0]) - p, right) > 0 else -1)

span = [0.0, 0.0]
flowers = []
if "slalom" in PLACE:
    span = sorted(ring.project(Point(bends[k])) for k in (3, -4))
    for i in np.arange(span[0], span[1], 1.7):
        for side in (1, -1):
            if is_free(i, side, 1.0, 0.3):
                x, z = beside(i, side, 1.0)
                flowers.append(round2(x, z, height(x, z)[0]))
                flowers[-1][2] = round(float(np.interp(i, np.arange(len(ys)) * L / len(ys), ys)), 1)

rng = np.random.default_rng(5)
trees = []
for i in np.arange(0, L, 13.0):
    for side in (1, -1):
        if not span[0] - 5 < i < span[1] + 5 and rng.random() < 0.55 and is_free(i, side, 1.6, 0.8):
            x, z = beside(i, side, 1.6)
            trees.append(round2(x, z, land(x, z)))
for park in parks:
    a, b, c, d = park.bounds
    for _ in range(int(park.area / 160)):
        q = Point(rng.uniform(a, c), rng.uniform(b, d))
        if park.contains(q) and SHOULDER + 3 < ring.distance(q) < 160:
            trees.append(round2(q.x, q.y, land(q.x, q.y)))

# --- Buildings, with room cut out for everything above
tones = json.loads((CACHE / "tones.json").read_text()) if (CACHE / "tones.json").exists() else {}


def stylize(rgb):
    h, l, s = colorsys.rgb_to_hls(*rgb)
    return [round(v, 3) for v in colorsys.hls_to_rgb(h, min(max(l * 1.25, 0.5), 0.78), min(s * 2.2 + 0.1, 0.7))]


keep_clear = unary_union([ring.buffer(SHOULDER + 3.5), *heroes, *sign_pads])
buildings, sampled = [], 0
for key, t, poly in raw:
    if t["building"] in ("roof", "carport", "bridge", "construction"):
        continue
    away = ring.distance(poly)
    seed = zlib.crc32(key.encode()) % 1000 / 1000
    try:
        tall = float(t["height"].split()[0])
    except (KeyError, ValueError):
        levels = t.get("building:levels", "")
        tall = int(levels) * FLOOR if levels.isdigit() else (2.4 + 1.6 * seed) * FLOOR
    if away > (140 if tall < 24 else 500):
        continue
    poly = poly.difference(keep_clear)
    if poly.geom_type != "Polygon":
        poly = max(getattr(poly, "geoms", []), key=lambda g: g.area, default=None)
    if poly is None or poly.area < 25:
        continue
    # Shave off slivers thinner than 3 m, which would stand up like posts.
    poly = Polygon(poly.simplify(0.7).exterior).buffer(-1.5, join_style=2).buffer(1.5, join_style=2)
    if poly.geom_type == "MultiPolygon":
        poly = max(poly.geoms, key=lambda g: g.area)
    if poly.geom_type != "Polygon" or poly.is_empty:
        continue
    corners = np.array(poly.exterior.coords)[:-1]
    ground_y = np.array([land(*c) for c in [*corners, poly.centroid.coords[0]]])
    low, mid = float(ground_y.min()) - 1.0, float(ground_y.mean())
    b = {"p": round2(*corners.ravel()), "h": round(tall * SCALE + mid - low, 1), "y": round(low, 1), "b": round(mid - low, 1), "s": round(seed, 3)}
    if away < 40 and tall < 24:
        b["n"] = 1
    if key in tones:
        b["c"] = stylize(tones[key]["rgb"])
        sampled += 1
    buildings.append(b)

OUT.write_text(json.dumps({
    "name": PLACE["name"], "width": WIDTH, "verge": VERGE, "points": points,
    "boost_pads": sorted(round(p, 4) for p in pads),
    "source": "Roads and buildings (c) OpenStreetMap contributors, ODbL 1.0. Elevation: Terrain Tiles, USGS.",
    "city": {
        "theme": PLACE["theme"], "buildings": buildings, "signs": signs, "landmarks": landmarks, "trees": trees, "flowers": flowers,
        "brick": [round(s / L, 5) for s in span], "sea": round(SEA, 1),
        "ground": {"x": round(float(lo[0]), 1), "z": round(float(lo[1]), 1), "cell": CELL, "cols": cols, "h": [round(float(v), 1) for v in h], "g": grass},
    },
}, separators=(",", ":")))
grade = np.abs(np.roll(ys, -4) - ys) / (4 * STEP)
print(f"lap {L:.0f} m, tightest {radii(path).min():.0f} m, climb {np.ptp(ys):.0f} m, steepest {grade.max():.0%}, {len(buildings)} buildings, {sampled} with sampled colors, "
      f"{len(signs)} signs, {len(trees)} trees, {len(flowers)} flowers, simple {ring.is_simple}, {OUT.stat().st_size // 1024} KB")
