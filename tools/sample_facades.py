"""Learns building colors from open street-level photos. No AI involved, just geometry and statistics.

python3 tools/sample_facades.py <cache folder>      writes <cache folder>/tones.json

For every KartaView photo near the route:
  1. The photo's position and compass heading tell us where the camera pointed.
  2. A ray per image column finds the first OpenStreetMap building it hits, and how far away it is.
  3. The building's height gives the band of pixels that should show its wall.
  4. Asphalt is close to neutral grey, so the road in the same photo corrects its color cast.
  5. Sky, plants and shadows are dropped, and the most common remaining color is that photo's vote.
Votes from several photos are combined, so one hazy or blocked shot doesn't decide a building's color.
Only the resulting colors are used by the game, never the photos themselves.
"""
import io
import json
import math
import sys
import urllib.request
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image
from shapely import STRtree
from shapely.geometry import LineString, Point, Polygon

CACHE = Path(sys.argv[1])
AGENT = {"User-Agent": "geo-track-builder/0.1"}
FOV = math.radians(62)      # typical phone camera held sideways
REACH = 170.0
COLUMNS = 48


def get(url, timeout=20):
    with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=timeout) as r:
        return r.read()


def photo_list():
    path = CACHE / "photos.json"
    if path.exists():
        return json.loads(path.read_text())
    if (CACHE / "route.json").exists():      # written by make_track.py
        route = json.loads((CACHE / "route.json").read_text())
    else:
        members = json.loads((CACHE / "rel.json").read_text())["elements"][0]["members"]
        route = [p for m in members if m["type"] == "way" and m["role"] in ("forward", "backward") for p in m["geometry"]]
    stops = route[:: max(1, len(route) // 28)]
    url = "https://api.kartaview.org/2.0/photo/?lat={lat}&lng={lon}&radius=120&itemsPerPage=60"

    def near(p):
        try:
            return json.loads(get(url.format(**p)))["result"]["data"]
        except (OSError, KeyError, ValueError):
            return []

    with ThreadPoolExecutor(4) as pool:
        found = {x["id"]: x for batch in pool.map(near, stops) for x in batch}
    path.write_text(json.dumps(list(found.values())))
    return list(found.values())


def picture(photo):
    path = CACHE / "photos" / f"{photo['id']}.jpg"
    path.parent.mkdir(exist_ok=True)
    try:
        if not path.exists():
            path.write_bytes(get(photo["imageLthUrl"]))
        return photo, np.asarray(Image.open(io.BytesIO(path.read_bytes())).convert("RGB").resize((640, 480)), float) / 255
    except (OSError, KeyError, ValueError):
        return photo, None


ids, shapes, heights = [], [], []
first = json.loads((CACHE / "buildings.json").read_text())["elements"][0]["geometry"][0]
MX, MY = 111320 * math.cos(math.radians(first["lat"])), 110950
for e in json.loads((CACHE / "buildings.json").read_text())["elements"]:
    if len(e["geometry"]) < 4 or e["tags"]["building"] in ("roof", "carport", "bridge"):
        continue
    ids.append(str(e["id"]))
    shapes.append(Polygon([(p["lon"] * MX, p["lat"] * MY) for p in e["geometry"]]).buffer(0))
    t = e["tags"]
    try:
        heights.append(float(t["height"].split()[0]))
    except (KeyError, ValueError):
        heights.append(float(t["building:levels"]) * 3.6 if t.get("building:levels", "").isdigit() else 12.0)
tree = STRtree(shapes)


def votes(photo, img):
    """Yields (building index, color, weight) for one photo."""
    h, w, _ = img.shape
    if photo.get("projection") != "PLANE" or not float(photo.get("heading") or 0) or img.mean() < 0.22:
        return
    road = img[int(h * 0.62):int(h * 0.74), int(w * 0.3):int(w * 0.7)].reshape(-1, 3)
    cast = np.median(road, axis=0)
    balance = np.clip(cast.mean() / np.maximum(cast, 0.02), 0.75, 1.35)
    img = np.clip(img * balance, 0, 1)
    eye = (float(photo["lng"]) * MX, float(photo["lat"]) * MY)
    if any(shapes[i].contains(Point(eye)) for i in tree.query(Point(eye))):
        return
    focal = (w / 2) / math.tan(FOV / 2)
    pixels = defaultdict(list)
    for c in range(COLUMNS):
        x = int((c + 0.5) / COLUMNS * w)
        angle = math.radians(float(photo["heading"])) + math.atan((x - w / 2) / focal)
        ray = LineString([eye, (eye[0] + REACH * math.sin(angle), eye[1] + REACH * math.cos(angle))])
        hits = [(shapes[i].distance(Point(eye)) if shapes[i].contains(Point(eye)) else ray.intersection(shapes[i]).distance(Point(eye)), i)
                for i in tree.query(ray, predicate="intersects")]
        if not hits:
            continue
        far, i = min(hits)
        if far < 8:
            continue
        # Skip the first 4 m, where cars and people are, and stop short of the roofline.
        low = h / 2 - focal * (4.0 - 1.4) / far
        high = h / 2 - focal * (heights[i] * 0.85 - 1.4) / far
        low, high = int(np.clip(low, 0, h)), int(np.clip(high, 0, h))
        if low - high >= 6:
            pixels[i].append(img[high:low, max(x - 4, 0):x + 5].reshape(-1, 3))
    for i, parts in pixels.items():
        p = np.vstack(parts)
        r, g, b = p.T
        light = p.max(1)
        sky = (b > r + 0.07) & (light > 0.45) | (p.min(1) > 0.93)
        plant = (g > r * 1.04) & (g > b * 1.08)
        p = p[~sky & ~plant & (light > 0.16)]
        if len(p) < 150:
            continue
        # The fullest cell of a coarse color grid is the wall; windows and signs are scattered.
        cells = (p * 7.999).astype(int) @ [64, 8, 1]
        top = np.bincount(cells, minlength=512).argmax()
        yield i, np.median(p[cells == top], axis=0), len(p) / (len(p) + 1500)


photos = photo_list()
photos = photos[:: max(1, len(photos) // 400)]    # plenty, without hammering a free service
tally = defaultdict(list)
used = 0
with ThreadPoolExecutor(6) as pool:
    for photo, img in pool.map(picture, photos):
        if img is None:
            continue
        found = list(votes(photo, img))
        used += bool(found)
        for i, color, weight in found:
            tally[ids[i]].append((color, weight))
tones = {}
for key, v in tally.items():
    colors, weights = np.array([c for c, _ in v]), np.array([w for _, w in v])
    if weights.sum() < 0.3:
        continue
    order = np.argsort(colors.sum(1))
    middle = order[np.searchsorted(np.cumsum(weights[order]), weights.sum() / 2)]
    tones[key] = {"rgb": [round(float(x), 3) for x in colors[middle]], "photos": len(v)}
(CACHE / "tones.json").write_text(json.dumps(tones))
print(f"{len(photos)} photos found, {used} usable, {len(tones)} buildings got a real color")
