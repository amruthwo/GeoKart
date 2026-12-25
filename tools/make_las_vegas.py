"""Turns OpenStreetMap and elevation data into game/tracks/las_vegas.json.

python3 tools/make_las_vegas.py <cache folder> game/tracks/las_vegas.json

Raw downloads are kept in the cache folder, so rerunning doesn't hit the servers again.

Run tools/sample_facades.py on the same cache first to give buildings colors sampled from street photos.
"""
import colorsys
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
from shapely.geometry import LinearRing, LineString, Point, Polygon
from shapely.ops import unary_union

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
# Real place: parody name, neon color, sign shape.
SIGNS = {
    "Caesars Palace Hotel and Casino": ("SALAD PALACE", 2, "board"), "Venetian Expo": ("THE VENUSIAN", 1, "board"),
    "The Palazzo": ("PLAZZ-OH", 3, "pylon"), "Treasure Island Hotel and Casino": ("LEISURE ISLAND", 2, "board"),
    "Harrah's Las Vegas": ("HURRAH'S", 4, "pylon"), "The LINQ Hotel + Experience": ("BLINQ", 1, "pylon"),
    "Flamingo Las Vegas": ("FLAMIN' GO", 0, "pylon"), "Paris Las Vegas": ("PLASTER OF PARIS", 3, "board"),
    "The Cosmopolitan Boulevard Tower": ("COSMIC", 4, "pylon"), "Miracle Mile Shops and Planet Hollywood Self Parking": ("PLANET JOLLYWOOD", 1, "board"),
    "Wynn Employee Parking": ("WINN-ISH", 3, "pylon"), "Best Western Plus Casino Royale-Center Strip": ("CASINO ROYAL-TEA", 0, "board"),
    "Horseshoe Las Vegas Hotel & Casino - A Caesars Rewards Destination": ("HORSE SHOO", 2, "pylon"),
    "Bellagio Las Vegas": ("BELLY-JOE'S", 2, "board"), "Ellis Island Hotel": ("JELLY'S ISLAND", 4, "board"),
    "Fashion Show Mall": ("FASHION WOE MALL", 0, "board"), "Hard Rock Las Vegas": ("SOFT ROCK", 3, "pylon"),
    "The Westin Las Vegas Hotel": ("THE EASTIN", 1, "pylon"), "Grand Prix Plaza": ("GRAND PRIZE PLAZA", 2, "board"),
}
# Hand-picked set pieces: kind, latitude, longitude, radius of clear ground they need.
HEROES = [
    ("wheel", 36.11757, -115.16817, 14.0), ("tower", 36.11253, -115.17215, 19.0), ("fountain", 36.1128, -115.1747, 34.0),
    ("temple", 36.1158, -115.1741, 13.0), ("campanile", 36.1214, -115.1708, 8.0), ("ship", 36.1240, -115.1714, 14.0),
    ("flamingo", 36.1164, -115.1722, 7.0), ("balloon", 36.1136, -115.1722, 9.0),
]
LAMP_SPACING = 34.0  # matches city_view.gd
L = ring.length
taken = []           # (x, z, radius) of everything already standing beside the road


def frame(at):
    """Road position plus forward and right directions at a distance along the lap."""
    p, q = ring.interpolate(at % L), ring.interpolate((at + 1) % L)
    f = np.array([q.x - p.x, q.y - p.y]) / max(p.distance(q), 1e-6)
    return np.array([p.x, p.y]), f, np.array([-f[1], f[0]])


def beside(at, side, out):
    p, _, right = frame(at)
    return p + right * side * (shoulder + out)


def is_free(at, side, out, radius):
    x, z = beside(at, side, out)
    if ring.distance(Point(x, z)) < shoulder + min(out, radius) - 0.5:
        return False    # the road curls back around this spot
    slot = int(at / LAMP_SPACING)
    for k in (slot - 1, slot, slot + 1):
        if (1 if k % 2 else -1) == side and abs((k + 0.5) * LAMP_SPACING - at) < radius + 1:
            return False
    return all(math.hypot(x - a, z - b) > radius + c for a, b, c in taken)


def claim(at, side, out, radius, reach=60.0):
    """Finds the nearest free spot along the road and reserves it."""
    for shift in sorted(np.arange(-reach, reach + 1, 3.0), key=abs):
        if is_free((at + shift) % L, side, out, radius):
            at = (at + shift) % L
            x, z = beside(at, side, out)
            taken.append((x, z, radius))
            return at
    return None


raw, orb = [], None
for e in overpass("buildings.json", f"[out:json][timeout:60][bbox:{','.join(map(str, BBOX))}];way[\"building\"];out tags geom;"):
    if len(e["geometry"]) < 4:
        continue
    poly = Polygon([to_local(p["lat"], p["lon"]) for p in e["geometry"]]).buffer(0)
    if e["tags"].get("name") == "Sphere":
        orb = poly.centroid
    else:
        raw.append((str(e["id"]), e["tags"], poly))


def landmark(kind, lat, lon, radius):
    x, z = to_local(lat, lon)
    p = Point(x, z)
    near = ring.interpolate(ring.project(p))
    if p.distance(near) < radius + shoulder + 3:
        # Slide straight away from the road until it fits.
        k = (radius + shoulder + 3) / max(p.distance(near), 0.01)
        x, z = near.x + (x - near.x) * k, near.y + (z - near.y) * k
    near = ring.interpolate(ring.project(Point(x, z)))
    taken.append((x, z, radius))
    return {"kind": kind, "x": round(x, 1), "z": round(z, 1), "y": round(height(x, z), 1), "r": radius,
            "yaw": round(math.atan2(near.x - x, near.y - z), 3)}


orb_r = round(min(78 * SCALE, ring.distance(orb) - shoulder - 4), 1)
landmarks = [{"kind": "orb", "x": round(orb.x, 1), "z": round(orb.y, 1), "y": round(height(orb.x, orb.y), 1), "r": orb_r, "yaw": 0}]
taken.append((orb.x, orb.y, orb_r))
landmarks += [landmark(*h) for h in HEROES]
heroes = [Point(m["x"], m["z"]).buffer(m["r"] + 1.5) for m in landmarks]
# Open a view from the road to everything except the tall landmarks, which show over rooftops anyway.
views = []
for m in landmarks:
    if m["kind"] not in ("orb", "wheel", "tower"):
        spot = Point(m["x"], m["z"])
        views.append(LineString([spot, ring.interpolate(ring.project(spot))]).buffer(m["r"] * 0.9))

# Pedestrian bridges, where the map has them.
bridges = []
spans = [p.centroid for _, t, p in raw if t["building"] == "bridge"]
# Known crossings on the Strip, in case the map query has none: Flamingo Road, the Venusian, Spring Mountain Road.
spans += [Point(to_local(*c)) for c in ((36.1149, -115.1730), (36.1217, -115.1719), (36.1102, -115.1731))]
extras = CACHE / "extras.json"
if extras.exists():
    for e in json.loads(extras.read_text())["elements"]:
        if "bridge" in e["tags"] and len(e["geometry"]) > 1:
            path_line = LineString([to_local(p["lat"], p["lon"]) for p in e["geometry"]])
            if path_line.intersects(ring):
                spans.append(path_line.intersection(ring).centroid)
for c in spans:
    at = ring.project(c)
    if ring.distance(c) < 25 and radii(path)[int(at / L * len(path)) % len(path)] > 120 and all(min(abs(at - b), L - abs(at - b)) > 70 for b in bridges):
        if is_free(at, 1, 3.5, 3.5) and is_free(at, -1, 3.5, 3.5):
            bridges.append(at)
            for side in (1, -1):
                x, z = beside(at, side, 3.5)
                taken.append((x, z, 3.5))

signs, pads_for_signs = [], []


def add_sign(text, color, style, at, side):
    wide = max(len(text) * 0.95, 8.0) if style != "pylon" else 5.4
    out = 1.2 + wide * 0.45
    at = claim(at, side, out, wide / 2 + 0.8)
    if at is None:
        print("no room for", text)
        return
    signs.append({"text": text, "color": color, "style": style, "at": round(at / L, 5), "side": side, "wide": round(wide, 2)})
    x, z = beside(at, side, out)
    pads_for_signs.append(Point(x, z).buffer(wide / 2 + 1.2))


add_sign("WELCOME TO FABULOUS-ISH LOST WAGES", 0, "welcome", 60.0, 1)
for key, t, poly in raw:
    if t.get("name") in SIGNS:
        near = ring.project(poly.centroid)
        p, _, right = frame(near)
        side = 1 if np.dot(np.array([poly.centroid.x, poly.centroid.y]) - p, right) > 0 else -1
        add_sign(*SIGNS[t["name"]], near, side)

# Curbside oversized casino props in whatever gaps are left.
props = []
kinds = ["dice", "chips", "flamingo", "slot", "cards"]
for i in range(int(L / 62)):
    side = 1 if i % 2 else -1
    at = claim(i * 62.0 + 25, side, 2.6, 2.1, 20.0)
    if at is not None:
        props.append({"kind": kinds[i % len(kinds)], "at": round(at / L, 5), "side": side})

# Palms line the boulevard itself, the long western stretch.
palms = []
for i in range(int(L / 15)):
    for side in (1, -1):
        at = i * 15.0
        if frame(at)[0][0] < to_local(0, -115.1692)[0] and is_free(at, side, 2.2, 0.7):
            x, z = beside(at, side, 2.2)
            palms.append([round(float(x), 1), round(float(z), 1), round(float(height(x, z)), 1)])

# --- Buildings, with room cut out for everything above
tones = json.loads((CACHE / "tones.json").read_text()) if (CACHE / "tones.json").exists() else {}


def stylize(rgb):
    """Keeps a sampled color's hue but pushes it to a bold, evenly lit version."""
    h, l, s = colorsys.rgb_to_hls(*rgb)
    return [round(v, 3) for v in colorsys.hls_to_rgb(h, min(max(l, 0.42), 0.6), min(s * 2.4 + 0.08, 0.75))]


keep_clear = unary_union([corridor, *heroes, *views, *pads_for_signs])
buildings = []
for key, t, poly in raw:
    if t["building"] in ("roof", "carport", "bridge", "construction"):
        continue
    poly = poly.difference(keep_clear)
    if poly.geom_type != "Polygon":
        poly = max(getattr(poly, "geoms", []), key=lambda g: g.area, default=None)
    if poly is None or poly.area < 40:
        continue
    poly = Polygon(poly.simplify(0.6).exterior).buffer(0)
    if poly.geom_type != "Polygon" or poly.intersects(unary_union([*heroes, *pads_for_signs]).buffer(-1.0)):
        continue
    seed = zlib.crc32(key.encode()) % 1000 / 1000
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
    b = {
        "p": [round(v, 1) for xy in list(poly.exterior.coords)[:-1] for v in xy],
        "h": round(tall * SCALE, 1), "y": round(height(c.x, c.y) - 2, 1), "s": round(seed, 3),
    }
    if key in tones:
        b["c"] = stylize(tones[key]["rgb"])
    buildings.append(b)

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


OUT.write_text(json.dumps({
    "name": "Las Vegas", "width": WIDTH, "verge": VERGE, "points": points,
    "boost_pads": sorted(round(p, 4) for p in pads),
    "source": "Roads and buildings (c) OpenStreetMap contributors, ODbL 1.0. Elevation: Terrain Tiles, USGS.",
    "city": {
        "buildings": buildings, "signs": signs, "landmarks": landmarks, "palms": palms,
        "bridges": [round(b / L, 5) for b in bridges], "props": props,
        "ground": {"x": round(float(lo[0]), 1), "z": round(float(lo[1]), 1), "cell": CELL, "cols": cols, "h": ground},
    },
}, separators=(",", ":")))
print(f"lap {ring.length:.0f} m, tightest {radii(path).min():.0f} m, climb {max(ys) - min(ys):.1f} m, {len(buildings)} buildings, "
      f"tallest {max(b['h'] for b in buildings)} m, {sum("c" in b for b in buildings)} with sampled colors, {len(signs)} signs, {len(bridges)} bridges, {len(props)} props, {len(palms)} palms, orb r {orb_r}, simple {ring.is_simple}, {OUT.stat().st_size // 1024} KB")
