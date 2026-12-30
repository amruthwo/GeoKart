#!/usr/bin/env python3
"""Makes a race on the real streets of a real neighbourhood, from OpenStreetMap and elevation data.

python3 tools/make_real_city.py tools/places/north_beach.json <data folder> game/tracks/realsf.json

The data folder holds streets.json and build.json and extra.json (Overpass, "out body geom") and terrarium
elevation tiles. Rules, not hand work: streets are as wide as the space between their buildings, crossings are
level, the blocks between them are as steep as the real ones, and every street the race doesn't take is closed
where it meets the race. x is east, z is south, in meters.
"""
import heapq
import json
import math
import random
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
import shapely
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
from shapely import STRtree
from shapely.geometry import LineString, MultiPolygon, Point, Polygon, box
from shapely.ops import unary_union

PLACE, DATA, OUT = json.loads(Path(sys.argv[1]).read_text()), Path(sys.argv[2]), Path(sys.argv[3])
rng = random.Random(5)
LAT, LON = PLACE["center"]
MX, MZ = 111320 * math.cos(math.radians(LAT)), 110950
LEVEL, ROUND, CREST, STEEP = 1.5, 8.0, 3.5, PLACE.get("steepest", 0.24)
SLOPING = PLACE.get("sloping", False)       # streets keep sloping through their crossings, unlike San Francisco's
if SLOPING:
    LEVEL = 7.0
SEEN, FAR = 150, 480                 # how far from the race streets are built, and buildings stand
LEAST_ROW, LEAST_WALK = PLACE.get("least_row", 10.5), 2.6


def local(lat, lon):
    return ((lon - LON) * MX, -(lat - LAT) * MZ)


def r2(*v):
    return [round(float(a), 2) for a in v]


def polys(g):
    if g.is_empty:
        return []
    return [p for p in (g.geoms if hasattr(g, "geoms") else [g]) if p.geom_type == "Polygon" and p.area > 0.2]


def lines_of(g):
    if g.is_empty:
        return []
    if g.geom_type == "MultiLineString":
        g = shapely.line_merge(g)
    return [q for q in (g.geoms if hasattr(g, "geoms") else [g]) if q.geom_type == "LineString"]


# --- Elevation
tiles = sorted(tuple(map(int, p.stem.split("_")[1:])) for p in DATA.glob("e15_*.png"))
TX, TY = min(t[0] for t in tiles), min(t[1] for t in tiles)
NX, NY = max(t[0] for t in tiles) - TX + 1, max(t[1] for t in tiles) - TY + 1
terrain = np.zeros((NY * 256, NX * 256))
for tx, ty in tiles:
    a = np.asarray(Image.open(DATA / f"e15_{tx}_{ty}.png").convert("RGB"), float)
    terrain[(ty - TY) * 256:(ty - TY + 1) * 256, (tx - TX) * 256:(tx - TX + 1) * 256] = a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768
terrain = gaussian_filter(terrain, 2.0)


def dem(x, z):
    lat, lon = LAT - np.asarray(z, float) / MZ, LON + np.asarray(x, float) / MX
    n = 2 ** 15
    px = ((lon + 180) / 360 * n - TX) * 256
    py = ((1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * n - TY) * 256
    return map_coordinates(terrain, [np.atleast_1d(py), np.atleast_1d(px)], order=1, mode="nearest")


# --- Streets, cut into chains between crossings
class Chain:
    def __init__(self, a, b, pts, name, kind):
        self.a, self.b, self.name, self.kind = a, b, name, kind
        self.line = LineString(pts)
        self.long = self.line.length
        self.row, self.half = 0, 0
        self.level = [0.0, 0.0]
        self.hill = None


ways, spot, uses = [], {}, defaultdict(int)
for e in json.loads((DATA / "streets.json").read_text())["elements"]:
    t = e["tags"]
    if t["highway"] == "service" or t.get("tunnel") == "yes" or t.get("bridge") == "yes" or t.get("area") == "yes":
        continue
    pts = [local(g["lat"], g["lon"]) for g in e["geometry"]]
    ways.append((e["nodes"], pts, t.get("name", ""), t["highway"]))
    for i, (n, p) in enumerate(zip(e["nodes"], pts)):
        spot[n] = p
        uses[n] += 1 if 0 < i < len(pts) - 1 else 1
arms_of = defaultdict(int)
for nodes, *_ in ways:
    for i, n in enumerate(nodes):
        arms_of[n] += (i > 0) + (i < len(nodes) - 1)
links = defaultdict(list)            # pieces between crossings, still split where the mapper split them
pieces = []
for nodes, pts, name, kind in ways:
    run = [nodes[0]]
    for n in nodes[1:]:
        run.append(n)
        if arms_of[n] != 2 or n == nodes[-1]:
            pieces.append([run, name, kind])
            run = [n]
joined = True
while joined:                        # join pieces that just carry on
    joined = False
    ends = defaultdict(list)
    for p in pieces:
        ends[p[0][0]].append(p)
        ends[p[0][-1]].append(p)
    for n, two in ends.items():
        if arms_of[n] == 2 and len(two) == 2 and two[0] is not two[1]:
            p, q = two
            if p[0][-1] != n:
                p[0].reverse()
            if q[0][0] != n:
                q[0].reverse()
            if p[0][-1] == n and q[0][0] == n:
                p[0] += q[0][1:]
                pieces.remove(q)
                joined = True
                break
chains = [Chain(p[0][0], p[0][-1], [spot[n] for n in p[0]], p[1], p[2]) for p in pieces if len(p[0]) > 1 and p[0][0] != p[0][-1]]
chains = [c for c in chains if c.long > 1.0]

# --- The route: along named streets from corner to corner
at_node = defaultdict(list)
for c in chains:
    at_node[c.a].append(c)
    at_node[c.b].append(c)


def crossing(one, two):
    found = [n for n, cs in at_node.items() if any(c.name == one for c in cs) and any(c.name == two for c in cs)]
    assert found, (one, two)
    return found


def along(name, a, goals):
    """The way along one street from a crossing to the nearest of these."""
    best, queue = {a: (0, [])}, [a]
    while queue:
        n = queue.pop(0)
        for c in at_node[n]:
            if c.name == name:
                m = c.b if c.a == n else c.a
                d = best[n][0] + c.long
                if m not in best or d < best[m][0] - 0.01:
                    best[m] = (d, best[n][1] + [(c, c.a == n)])
                    queue.append(m)
    goals = [g for g in goals if g in best]
    assert goals, name
    return min(goals, key=lambda g: best[g][0]), best


def shortest(a, b, used):
    """The quickest way between two crossings, on wide streets where there's a choice, and never one twice."""
    slow = {"primary": 1.0, "secondary": 1.0, "tertiary": 1.0, "pedestrian": 1.5, "living_street": 1.6}
    best, queue = {a: (0, [])}, [(0, a)]
    while queue:
        d, n = heapq.heappop(queue)
        if n == b:
            return best[n][1]
        if d > best[n][0]:
            continue
        for c in at_node[n]:
            m, cost = c.b if c.a == n else c.a, d + c.long * slow.get(c.kind, 1.3) * (20 if id(c) in used else 1)
            if m not in best or cost < best[m][0]:
                best[m] = (cost, best[n][1] + [(c, c.a == n)])
                heapq.heappush(queue, (cost, m))
    raise SystemExit("no way between two stops")


if "via" in PLACE:                   # stops instead of street names
    # Only the largest connected net counts, so no stop lands in a closed courtyard.
    net, seen = set(), set()
    for n in list(at_node):
        if n in seen:
            continue
        group, queue = {n}, [n]
        while queue:
            for c in at_node[queue.pop()]:
                for m in (c.a, c.b):
                    if m not in group:
                        group.add(m)
                        queue.append(m)
        seen |= group
        net = max(net, group, key=len)
    stops_at = [min(sorted(net), key=lambda n: math.dist(spot[n], local(*v))) for v in PLACE["via"]]
    route, used = [], set()
    for a, b in zip(stops_at, stops_at[1:] + stops_at[:1]):
        way = shortest(a, b, used)
        used |= {id(c) for c, _ in way}
        route += way
else:
    names = PLACE["route"]
    corners = [crossing(names[i - 1], names[i]) for i in range(len(names))]
    start_node = corners[0][0]
    route, here = [], start_node
    for i, name in enumerate(names):
        goal, best = along(name, here, corners[(i + 1) % len(names)])
        route += best[goal][1]
        here = goal
    if here != start_node:               # the last corner can be two crossings close together
        goal, best = along(names[0], here, [start_node])
        route += best[goal][1]
# Drop pieces driven there and back.
k = 0
while k < len(route):
    if len(route) > 2 and route[k][0] is route[(k + 1) % len(route)][0]:
        for j in sorted((k, (k + 1) % len(route)), reverse=True):
            route.pop(j)
        k = max(k - 2, 0)
    else:
        k += 1
on_route = {id(c) for c, _ in route}


def ordered(c, forward):
    pts = list(c.line.coords)
    return pts if forward else pts[::-1]


route_line = LineString([p for c, f in route for p in ordered(c, f)[:-1]] + [ordered(*route[0])[0]])
near = route_line.buffer(SEEN)
# Wide streets are often mapped as two lines, one for each way. The race's own is enough.
twin = route_line.buffer(12)
chains = [c for c in chains if id(c) in on_route or c.line.intersects(near) and c.line.intersection(twin).length < c.long * 0.6]
at_node = defaultdict(list)
for c in chains:
    at_node[c.a].append(c)
    at_node[c.b].append(c)

# Mapped lines jog from side to side where lanes come and go. Between its turns the race's own streets run smoothly.
def bend_at(i):
    a, b = ordered(*route[i - 1]), ordered(*route[i])
    p, q = LineString(a[::-1]).interpolate(18).coords[0], LineString(b).interpolate(18).coords[0]
    u, v = np.subtract(a[-1], p), np.subtract(q, b[0])
    return abs(math.degrees(math.atan2(u[0] * v[1] - u[1] * v[0], float(np.dot(u, v)))))


first = [i for i in range(len(route)) if bend_at(i) > 28 and route[i - 1][0].name != route[i][0].name]
for i, j in zip(first, first[1:] + [first[0] + len(route)]):
    run = [route[k % len(route)] for k in range(i, j)]
    pts = [p for c, f in run for p in ordered(c, f)[:-1]] + [ordered(*run[-1])[-1]]
    whole = LineString(pts)
    n = max(int(whole.length / 4), 4)
    even = np.array([whole.interpolate(k / n, normalized=True).coords[0] for k in range(n + 1)])
    # Smoothing what's left after taking out the straight line between both ends keeps the ends where they are.
    base = even[0] + (even[-1] - even[0]) * np.linspace(0, 1, n + 1)[:, None]
    off = np.vstack([-(even - base)[::-1], (even - base)[1:], -(even - base)[::-1][1:]])
    calm = LineString(base + gaussian_filter1d(off, 7, axis=0)[n:2 * n + 1])
    s, old = 0.0, 0.0
    for c, f in run:
        old += c.long
        t = calm.length if c is run[-1][0] else calm.project(Point(whole.interpolate(old)))
        line = list(shapely.ops.substring(calm, s, t).simplify(0.05).coords)
        s = t
        c.line = LineString(line if f else line[::-1])
        c.long = c.line.length
        spot[c.a], spot[c.b] = c.line.coords[0], c.line.coords[-1]
for c in chains:
    if id(c) not in on_route:
        c.line = LineString([spot[c.a], *list(c.line.coords)[1:-1], spot[c.b]])
        c.long = c.line.length
route_line = LineString([p for c, f in route for p in ordered(c, f)[:-1]] + [ordered(*route[0])[0]])

# --- Buildings
houses, mosques = [], []
for e in json.loads((DATA / "build.json").read_text())["elements"]:
    t = e["tags"]
    rings = [e["geometry"]] if e["type"] == "way" else [m["geometry"] for m in e.get("members", []) if m.get("role") == "outer" and "geometry" in m]
    for ring in rings:
        if len(ring) < 4 or any(g is None for g in ring):
            continue
        p = Polygon([local(g["lat"], g["lon"]) for g in ring]).buffer(0)
        if p.is_empty or p.area < 18:
            continue
        try:
            tall = float(str(t.get("height", "")).split()[0])
        except (IndexError, ValueError):
            tall = float(t["building:levels"]) * 3.3 if t.get("building:levels", "").isdigit() else 0
        for q in polys(p):
            houses.append([q, tall, t.get("name", "")])
            if t.get("building") == "mosque" or t.get("religion") == "muslim" or any(w in t.get("name", "") for w in PLACE.get("mosques", [])):
                mosques.append(q)
shapes = [h[0] for h in houses]
tree = STRtree(shapes)

# --- How wide streets are: the space between their buildings
measured = defaultdict(list)
for c in chains:
    for s in np.arange(6, c.long - 6, 6):
        p, q = c.line.interpolate(s - 0.5), c.line.interpolate(s + 0.5)
        d = math.hypot(q.x - p.x, q.y - p.y)
        nx, nz = -(q.y - p.y) / d, (q.x - p.x) / d
        gap = []
        for side in (-1, 1):
            ray = LineString([(p.x, p.y), (p.x + nx * side * 22, p.y + nz * side * 22)])
            hits = [shapes[i].intersection(ray).distance(Point(p.x, p.y)) for i in tree.query(ray, predicate="intersects")]
            gap.append(min(hits) if hits else 99)
        if max(gap) < 90:
            measured[c.name or id(c)].append(sum(gap) / 2)
usual = {"primary": 12.5, "secondary": 12, "tertiary": 10.5, "residential": 10.5, "unclassified": 9}
for c in chains:
    found = measured.get(c.name or id(c), [])
    row = float(np.percentile(found, 35)) if len(found) > 3 else usual.get(c.kind, 6)
    row = min(max(row, 3.2), 14)
    if id(c) in on_route:
        row = max(row, LEAST_ROW)
    c.row = round(row, 1)
    walk = LEAST_WALK if row > 8 else row * 0.25
    c.half = c.row - walk
route_names = {}
for c, _ in route:
    c.row = route_names.setdefault(c.name or id(c), c.row)
    c.half = c.row - LEAST_WALK


# --- How far each crossing stays level along each of its arms
def arm(c, n):
    return c.line if c.a == n else LineString(list(c.line.coords)[::-1])


def across(line, s, wide):
    p, q = line.interpolate(max(s - 0.5, 0)), line.interpolate(min(s + 0.5, line.length))
    d = math.hypot(q.x - p.x, q.y - p.y) or 1
    nx, nz = -(q.y - p.y) / d, (q.x - p.x) / d
    m = line.interpolate(s)
    return LineString([(m.x - nx * wide, m.y - nz * wide), (m.x + nx * wide, m.y + nz * wide)])


def clear_of(c, n, mine, theirs):
    """How far along this arm until it's clear of the crossing's other streets."""
    others = [arm(o, n).buffer(getattr(o, theirs), cap_style="flat") for o in at_node[n] if o is not c]
    if not others:
        return 0.0
    u = arm(c, n)
    far = unary_union(others)
    s = 1.0
    while s < u.length and across(u, s, getattr(c, mine)).intersects(far):
        # Two arms that carry on in a line only meet at the node itself.
        s += 1.0
    return min(s, u.length)


parent = {n: n for n in at_node}


def find(n):
    while parent[n] != n:
        n = parent[n]
    return n


for c in chains:
    c.level = [clear_of(c, n, "row", "row") + LEVEL if len(at_node[n]) > 1 else 0.0 for n in (c.a, c.b)]
    c.paint = [clear_of(c, n, "half", "half") + 0.4 for n in (c.a, c.b)]
turn_at = {}
for i, (c, f) in enumerate(route):
    o, g = route[(i + 1) % len(route)]
    a, b = ordered(c, f), ordered(o, g)
    # Looked at over some meters, because maps have tiny kinks at crossings.
    p, q = LineString(a[::-1]).interpolate(18).coords[0], LineString(b).interpolate(18).coords[0]
    u = np.subtract(a[-1], p) / math.dist(a[-1], p)
    v = np.subtract(q, b[0]) / math.dist(b[0], q)
    angle = math.atan2(u[0] * v[1] - u[1] * v[0], float(np.dot(u, v)))      # positive turns right, with z to the south
    n = c.b if f else c.a
    if abs(angle) > math.radians(28):
        turn_at[n] = (i, u, v, angle)
        k = 1 / math.cos(angle / 2)
        radius = min(max(((c.half + o.half) / 2 * k - 3.0) / (k - 1), 11), 45)
        reach = radius * math.tan(abs(angle) / 2)
        turn_at[n] += (radius, reach)
        c.level[1 if f else 0] = max(c.level[1 if f else 0], reach + 2)
        o.level[0 if g else 1] = max(o.level[0 if g else 1], reach + 2)
# A side street only starts its own slope once it's clear of the whole race, or it would float over it.
race_row = unary_union([c.line.buffer(c.row, cap_style="flat") for c, _ in route] + [Point(spot[n]).buffer(o.row) for c, _ in route for n, o in ((c.a, c), (c.b, c))])
for c in chains:
    if not SLOPING or id(c) in on_route:
        continue
    for e, n in enumerate((c.a, c.b)):
        u, s = arm(c, n), c.level[e]
        if u.interpolate(0).distance(race_row) > 0.5:
            continue
        while s < c.long and across(u, s, c.row).intersects(race_row):
            s += 1.0
        c.level[e] = max(c.level[e], min(s + 0.5, c.long))
for c in chains:
    if sum(c.level) > c.long - 12:
        c.level = [c.long / 2, c.long / 2]
        parent[find(c.a)] = find(c.b)
groups = defaultdict(list)
for n in at_node:
    groups[find(n)].append(n)
tall_at = {}
for g in groups.values():
    h = float(np.mean([dem(*spot[n])[0] for n in g]))
    for n in g:
        tall_at[n] = h
# Where streets slope through their crossings, the race follows one smooth line over the real land, level only where it
# turns, and the side streets start from it.
LEAN, held = {}, set()
if SLOPING:
    from scipy.sparse import diags, identity, coo_matrix
    from scipy.sparse.linalg import spsolve
    lap = sum(c.long for c, _ in route)
    count = int(lap)
    gap = lap / count
    begins = np.cumsum([0.0] + [c.long for c, _ in route])
    land, still = np.zeros(count), np.zeros(count)
    for k in range(count):
        i = min(int(np.searchsorted(begins, k * gap, side="right")) - 1, len(route) - 1)
        (c, f), s = route[i], k * gap - begins[i]
        q = c.line.interpolate(s if f else c.long - s)
        land[k] = dem(q.x, q.y)[0]
        start, end = (c.a, c.b) if f else (c.b, c.a)
        if start in turn_at and s < turn_at[start][5] + 2 or end in turn_at and c.long - s < turn_at[end][5] + 2:
            still[k] = 1
    here, after = np.arange(count), (np.arange(count) + 1) % count
    ones = np.ones(count)
    slope = coo_matrix((np.r_[-ones, ones], (np.r_[here, here], np.r_[here, after])), shape=(count, count)).tocsr()
    bend = slope @ slope
    calm = spsolve((identity(count) + 15.0 ** 4 * bend.T @ bend + slope.T @ diags(still * 1e7) @ slope).tocsc(), land)
    print("race slope at most %.0f%%, off the land by at most %.1f m" % (np.abs(np.diff(calm)).max() / gap * 100, np.abs(calm - land).max()))
    for i, (c, f) in enumerate(route):
        u = np.linspace(0, c.long, max(int(c.long / 3), 2) + 1)
        LEAN[id(c)] = (u, np.interp((begins[i] + (u if f else c.long - u)) / gap, np.arange(count + 1), np.r_[calm, calm[0]]))
        held |= {c.a, c.b}
    for c, _ in route:
        tall_at[c.a], tall_at[c.b] = float(LEAN[id(c)][1][0]), float(LEAN[id(c)][1][-1])
    for g in groups.values():
        near_race = [tall_at[n] for n in g if n in held]
        for n in g:
            if near_race and n not in held:
                tall_at[n] = float(np.mean(near_race))
# Level crossings leave less room for the slopes between them. Where that makes one too steep, its ends move closer.
for _ in range(400):
    calm = True
    for c in chains:
        run = c.long - sum(c.level)
        if run <= 0.5 or id(c) in LEAN:
            continue
        most = (run - min(ROUND, run / 3)) * (STEEP if id(c) in on_route else 0.32)
        gap = tall_at[c.b] - tall_at[c.a]
        if abs(gap) > most + 0.05:
            calm = False
            move = math.copysign((abs(gap) - most) * 0.4, gap)
            ends = [groups[find(c.a)], groups[find(c.b)]]
            fast = [any(n in held for n in g) for g in ends]
            if all(fast):
                continue
            for g, stuck, way in zip(ends, fast, (1, -1)):
                for n in g:
                    if not stuck:
                        tall_at[n] += way * move * (2 if any(fast) else 1)
    if calm:
        break


def softness(c):
    """How long the bends are at both ends of a slope: short at the top, where karts take off, long at the bottom."""
    run = c.long - sum(c.level)
    top, foot = min(CREST, run / 3), min(ROUND, run / 3)
    return (foot, top) if tall_at[c.b] >= tall_at[c.a] else (top, foot)


def plain_rise(c, s):
    a, b = c.level[0], c.long - c.level[1]
    ha, hb = tall_at[c.a], tall_at[c.b]
    run = b - a
    if SLOPING and run <= 0.5:
        return ha + (hb - ha) * min(max(s / c.long, 0), 1)
    if run <= 0.5 or s <= a:
        return ha if s <= a else hb
    if s >= b:
        return hb
    one, two = softness(c)
    d, pace = s - a, 1 / (run - (one + two) / 2)
    if d < one:
        t = pace * d * d / (2 * one)
    elif d > run - two:
        t = 1 - pace * (run - d) ** 2 / (2 * two)
    else:
        t = pace * (d - one / 2)
    return ha + (hb - ha) * t


def find_hill(c):
    """A long street can go over a hill between its crossings, such as where only stairs cross it."""
    a, b = c.level[0], c.long - c.level[1]
    c.hill = None
    if b - a < 60:
        return
    at = np.linspace(a, b, int((b - a) / 2) + 1)
    real = np.array([dem(*c.line.interpolate(s).coords[0])[0] for s in at])
    base = np.array([plain_rise(c, s) for s in at])
    if np.abs(real - base).max() < 2.5:
        return
    most = (STEEP if id(c) in on_route else 0.32) * 0.95
    up = np.minimum(tall_at[c.a] + most * (at - a), tall_at[c.b] + most * (b - at))
    down = np.maximum(tall_at[c.a] - most * (at - a), tall_at[c.b] - most * (b - at))
    want = np.clip(real, down, np.maximum(up, down))
    straight = np.linspace(want[0], want[-1], len(at))
    off = want - straight
    calm = gaussian_filter1d(np.concatenate([-off[::-1], off[1:], -off[::-1][1:]]), 2.5)[len(at) - 1:2 * len(at) - 1]
    c.hill = (at, straight + calm)


def rise(c, s):
    """The height of a street, this far along."""
    if id(c) in LEAN:
        return float(np.interp(s, *LEAN[id(c)]))
    if c.hill and c.hill[0][0] < s < c.hill[0][-1]:
        return float(np.interp(s, *c.hill))
    return plain_rise(c, s)


for c in chains:
    if id(c) not in LEAN:
        find_hill(c)


def stops(c):
    """Where a street's surface has to bend."""
    a, b = c.level[0], c.long - c.level[1]
    out = {0.0, c.long}
    if id(c) in LEAN:
        out |= set(map(float, LEAN[id(c)][0]))
    s = 0.0
    for p, q in zip(c.line.coords, list(c.line.coords)[1:]):
        s += math.dist(p, q)
        out.add(min(s, c.long))
    if b - a > 0.5:
        one, two = softness(c)
        out |= {a + one * k / 4 for k in range(5)} | {b - two * k / 4 for k in range(5)}
        if c.hill:
            out |= set(map(float, c.hill[0][::3])) | {a, b}
    else:
        out.add(c.long / 2)
    keep = []
    for v in sorted(out):
        if not keep or v - keep[-1] > 0.05:
            keep.append(v)
    keep[-1] = c.long
    return keep


def normal(c, s):
    p, q = c.line.interpolate(max(s - 0.6, 0)), c.line.interpolate(min(s + 0.6, c.long))
    d = math.hypot(q.x - p.x, q.y - p.y) or 1
    return -(q.y - p.y) / d, (q.x - p.x) / d


def beside(c, s, off):
    p, (nx, nz) = c.line.interpolate(s), normal(c, s)
    return (p.x + nx * off, p.y + nz * off)


tris = defaultdict(list)            # kind -> triangles: 0 road, 1 sidewalk, 2 curb, 3 grass, 4 yards


def quad(kind, a, b, c, d):
    tris[kind].extend([a, b, c, a, c, d])


road_cells, row_cells, slope_road, slope_row = [], [], [], []
for c in chains:
    at = stops(c)
    a, b = c.level[0], c.long - c.level[1]
    for s, t in zip(at, at[1:]):
        edge = lambda w: Polygon([beside(c, s, -w), beside(c, s, w), beside(c, t, w), beside(c, t, -w)]).buffer(0)
        road_cells.append(edge(c.half))
        row_cells.append(edge(c.row))
        if s >= a - 0.01 and t <= b + 0.01 and b - a > 0.5:
            slope_road.append(edge(c.half))
            slope_row.append(edge(c.row))
            y, w = rise(c, s), rise(c, t)
            P = lambda q, v, off, up=0.0: (*(beside(c, q, off)), v + up)
            quad(0, P(s, y, -c.half), P(s, y, c.half), P(t, w, c.half), P(t, w, -c.half))
            for m in (-1, 1):
                quad(1, P(s, y, m * c.half, .1), P(s, y, m * c.row, .1), P(t, w, m * c.row, .1), P(t, w, m * c.half, .1))
                quad(2, P(s, y, m * c.half, .11), P(s, y, m * (c.half + .22), .11), P(t, w, m * (c.half + .22), .11), P(t, w, m * c.half, .11))
                quad(2, P(s, y, m * c.half, .1), P(t, w, m * c.half, .1), P(t, w, m * c.half, -.04), P(s, y, m * c.half, -.04))
discs = [(Point(spot[n]), max(c.half for c in cs), max(c.row for c in cs)) for n, cs in at_node.items() if len(cs) > 1]
road_all = unary_union(road_cells + [p.buffer(h * 0.98) for p, h, _ in discs]).buffer(3.4).buffer(-3.4)
row_all = unary_union(row_cells + [p.buffer(w * 0.98) for p, _, w in discs] + [road_all])
sr, sw = unary_union(slope_road), unary_union(slope_row)
index = STRtree([c.line for c in chains])


def ground(x, z):
    """The height of the ground anywhere: the nearest street's, or the real land away from them."""
    p = Point(x, z)
    best, y = 1e9, 0.0
    for i in index.query(p.buffer(34)):
        c = chains[i]
        d = c.line.distance(p) - c.row
        if d < best:
            best, y = d, rise(c, c.line.project(p))
    if SLOPING:
        # Next to the race, everything starts from the race's own edge.
        close_by = [(chains[i].line.distance(p) - chains[i].row, chains[i]) for i in index.query(p.buffer(24)) if id(chains[i]) in LEAN]
        if close_by:
            d, c = min(close_by, key=lambda v: v[0])
            if d < LEVEL - 1:
                t = max(d, 0) / (LEVEL - 1)
                edge = rise(c, c.line.project(p))
                if d <= 0 or best <= 1:
                    return edge * (1 - t) + y * t
    if best <= 1:
        return y
    land = float(dem(x, z)[0])
    if best > 30:
        return land
    t = (best - 1) / 29
    return y * (1 - t) + land * t


def lay(kind, poly, high, step=0.0):
    if step:
        poly = shapely.segmentize(poly, step)
    for t in shapely.constrained_delaunay_triangles(poly).geoms:
        tris[kind].extend([(x, z, high(x, z)) for x, z in list(t.exterior.coords)[:3]])


# Level crossings.
heights = {n: tall_at[n] for n in at_node}
node_tree = STRtree([Point(spot[n]) for n in at_node])
node_list = list(at_node)
flat_h = lambda p: ground(*p.representative_point().coords[0])
for p in polys(shapely.set_precision(road_all.difference(sr.buffer(-0.03)), 0.01)):
    if p.area > 1.0:
        lay(0, p, ground, 2.5 if SLOPING else 0.0)
walks = polys(shapely.set_precision(row_all.difference(road_all).difference(sw.buffer(-0.03)), 0.01))
for p in walks:
    if p.area < 0.6:
        continue
    if SLOPING:
        p = shapely.segmentize(p, 2.5)
    lay(1, p, lambda x, z: ground(x, z) + 0.1)
    for ring in [p.exterior, *p.interiors]:
        pts = list(ring.coords)
        for a, b in zip(pts, pts[1:]):
            m = Point((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
            if m.distance(road_all) < 0.1:
                ya, yb = ground(*a), ground(*b)
                quad(2, (*a, ya + .1), (*b, yb + .1), (*b, yb - .04), (*a, ya - .04))

# Blocks between the streets, and parks.
parks = []
extra = json.loads((DATA / "extra.json").read_text())["elements"]
for e in extra:
    if e["tags"].get("leisure") == "park" and len(e["geometry"]) > 3:
        parks.append(Polygon([local(g["lat"], g["lon"]) for g in e["geometry"]]).buffer(0))
parks = unary_union(parks)
region = route_line.buffer(SEEN - 15).simplify(8)
for p in polys(region.difference(row_all)):
    for kind, part in ((3, p.intersection(parks)), (4, p.difference(parks))):
        for q in polys(part):
            lay(kind, q, lambda x, z: ground(x, z) + 0.08, 5.0)

# --- The course, and what can be driven on
path, tags = [], []
for i, (c, f) in enumerate(route):
    pts = ordered(c, f)
    n0, n1 = (c.a, c.b) if f else (c.b, c.a)
    line = LineString(pts)
    s0 = turn_at[n0][5] if n0 in turn_at else 0.0
    s1 = c.long - (turn_at[n1][5] if n1 in turn_at else 0.0)
    n = max(int((s1 - s0) / 5.0), 1)
    for k in range(n + (1 if n1 in turn_at else 0)):
        p = line.interpolate(s0 + (s1 - s0) * k / n)
        path.append((p.x, p.y))
    if n1 in turn_at:
        _, u, v, angle, radius, reach = turn_at[n1]
        m = 1 if angle > 0 else -1
        side = np.array([-u[1], u[0]]) * m
        begin = np.array(spot[n1]) - u * reach
        mid = begin + side * radius
        steps = max(int(radius * abs(angle) / 4.0), 3)
        for k in range(1, steps):
            t = abs(angle) * k / steps
            path.append(tuple(mid - side * radius * math.cos(t) + u * radius * math.sin(t)))
# Ease the small kinks where real streets bend.
for _ in range(3):
    path = [tuple((np.array(path[i - 1]) + 2 * np.array(path[i]) + np.array(path[(i + 1) % len(path)])) / 4) for i in range(len(path))]
begin = local(*PLACE["start"])
k0 = min(range(len(path)), key=lambda i: math.dist(path[i], begin))
path = path[k0:] + path[:k0]
route_only = [c for c, _ in route]


def on_road(x, z):
    p = Point(x, z)
    c = min(route_only, key=lambda c: c.line.distance(p) - c.row)
    return rise(c, c.line.project(p))


run_to = np.cumsum([0] + [math.dist(a, b) for a, b in zip(path, path[1:])])
turn_dists = sorted(round(float(run_to[min(range(len(path)), key=lambda i: math.dist(path[i], spot[n]))])) for n in turn_at)
course = [[*r2(x), round(on_road(x, z), 3), *r2(z)] for x, z in path]

areas, boxes, cuts, closures, beyond = [], [], [], [], []


def close(x, z, nx, nz, wide, way=0):
    closures.append([*r2(x, ground(x, z), z), round(float(nx), 4), round(float(nz), 4), *r2(wide), way])


for i, (c, f) in enumerate(route):
    pts = ordered(c, f)
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        d = math.dist(a, b)
        u = np.subtract(b, a) / d
        more = [3.0, 3.0]
        for e, n in enumerate(((c.a, c.b) if f else (c.b, c.a))):
            if n in turn_at and k == (0 if e == 0 else len(pts) - 2):
                more[e] = c.row / max(abs(math.sin(turn_at[n][3])), 0.4) + 3
        p, q = np.array(a) - u * more[0], np.array(b) + u * more[1]
        areas.append(r2(*p, *q, c.half, c.row - c.half))
        w = np.array([-u[1], u[0]]) * c.row
        boxes.append(Polygon([p - w, p + w, q + w, q - w]))
for n, (i, u, v, angle, radius, reach) in turn_at.items():
    c, o = route[i][0], route[(i + 1) % len(route)][0]
    m = 1 if angle > 0 else -1
    lu, lv = np.array([u[1], -u[0]]) * m, np.array([v[1], -v[0]]) * m      # away from the turn
    at = np.array(spot[n])
    # Where the outside edges of the two streets meet.
    base = at + lu * c.row
    t = float(np.dot(at + lv * o.row - base, lv) / np.dot(u, lv)) if abs(np.dot(u, lv)) > 0.05 else 0.0
    corner = base + u * t
    sharp = abs(math.sin(angle / 2))
    A = corner - u * 15.5 * min(sharp / 0.7, 1.3)
    B = corner - u * 4.5 * min(sharp / 0.7, 1.0) + v * 11 * min(sharp / 0.7, 1.0)
    if abs(angle) > math.radians(100):
        B = corner - u * 5.0 + v * 9
    C = corner + v * (2 * c.row / max(abs(math.sin(angle)), 0.5) + 2)
    if abs(angle) < math.radians(60):
        line_up = [A, corner + v * 15.5 * min(sharp / 0.7, 1.3)]
    else:
        line_up = [A, B, C]
    outs = []
    for a, b in zip(line_up, line_up[1:]):
        w = (b - a) / float(np.linalg.norm(b - a))
        outs.append(np.array([w[1], -w[0]]) * m)
    beyond.append(Polygon([*line_up, line_up[-1] + outs[-1] * 45, corner + (outs[0] + outs[-1]) * 45, line_up[0] + outs[0] * 45]).buffer(0))
    for a, b in zip(line_up, line_up[1:]):
        d = float(np.linalg.norm(b - a))
        w = (b - a) / d
        out = np.array([w[1], -w[0]]) * m
        cuts.append(r2(*a, *b) + [round(float(out[0]), 4), round(float(out[1]), 4)])
        many = max(round(d / 7.5), 1)
        for k in range(many):
            close(*(a + (b - a) * (k + 0.5) / many), *out, d / many, m)
drive = unary_union(boxes).difference(unary_union(beyond)).buffer(-0.05).buffer(0.05)
drive = max(polys(drive), key=lambda p: p.area)

# Barricades: wherever a street the race doesn't take meets the edge of the race.
arms = unary_union([c.line.buffer(c.row - 0.3, cap_style="flat") for c in chains if id(c) not in on_route])
cut_lines = unary_union([LineString([(c[0], c[1]), (c[2], c[3])]).buffer(0.6) for c in cuts])
drive_edges = unary_union([LineString(r.coords) for r in [drive.exterior, *drive.interiors]])


def edge_pieces(g, longest):
    for q in lines_of(g):
        q = q.simplify(0.15)
        for a, b in zip(q.coords, list(q.coords)[1:]):
            d = math.dist(a, b)
            many = max(math.ceil(d / longest), 1)
            for k in range(many):
                yield [tuple(a[j] + (b[j] - a[j]) * (k + e) / many for j in (0, 1)) for e in (0, 1)]


for a, b in edge_pieces(drive_edges.intersection(arms).difference(cut_lines), 9):
    d = math.dist(a, b)
    if d < 0.8:
        continue
    nx, nz = (b[1] - a[1]) / d, -(b[0] - a[0]) / d
    mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
    if drive.contains(Point(mx + nx * 0.4, mz + nz * 0.4)):
        nx, nz = -nx, -nz
    close(mx, mz, nx, nz, d)

# --- Buildings stand back from the streets
buildings, kept = [], []
PAINT = [(.96, .78, .55), (.66, .85, .87), (.97, .7, .68), (.76, .86, .66), (.82, .73, .92), (.98, .9, .66), (.55, .72, .86), (.93, .92, .88), (.95, .6, .45), (.62, .8, .72)]
marks = [(kind, *local(lat, lon), room, yaw) for kind, lat, lon, room, yaw in PLACE.get("landmarks", [])]
row_edge = row_all.buffer(0.12)
# Mosques get domes and minarets instead of plain walls, as big as the real ones but clear of every street.
monuments, holy = [], set()
for q in sorted(mosques, key=lambda q: -q.area):
    if q.area < 90 or q.distance(route_line) > (900 if q.area > 900 else 260) or any(q.distance(o) < 1 for o in mosques if o.area > q.area):
        continue
    kind, wide = ("grandmosque", 34.0) if q.area > 900 else ("mosque", 15.0)
    size = math.sqrt(q.area)
    room = q.centroid.distance(row_all)
    scale = min(size / wide, 2.2, room / (wide * 0.62))
    if scale < 0.55:
        continue
    box4 = list(q.minimum_rotated_rectangle.exterior.coords)
    yaw = math.atan2(box4[1][0] - box4[0][0], box4[1][1] - box4[0][1])
    monuments.append([kind, *r2(q.centroid.x, q.centroid.y, min(ground(x, z) for x, z in list(q.exterior.coords)[::max(len(q.exterior.coords) // 8, 1)])), round(yaw, 3), round(scale, 2)])
    holy.add(id(q))
for shape, tall, name in houses:
    d = shape.distance(route_line)
    if id(shape) in holy or d > FAR or any(shape.distance(Point(x, z)) < room * 0.7 for _, x, z, room, _ in marks):
        continue
    if tall <= 0:
        tall = rng.randint(*PLACE["floors"]) * 3.1 if "floors" in PLACE else rng.uniform(8.5, 13)
    if d > 60 and not (tall > 14 and shape.area > 150) and rng.random() < (0.35 if d < 140 else 0.8):
        continue
    p = shape.difference(row_edge) if shape.intersects(row_edge) else shape
    p = max(polys(p), key=lambda q: q.area, default=None)
    if p is None or p.area < 16:
        continue
    p = p.simplify(0.5 if d < 60 else 1.5)
    if p.geom_type != "Polygon" or len(p.exterior.coords) < 4 or p.buffer(-1.2).is_empty:
        continue
    ring = list(p.exterior.coords)[:-1]
    around = [ground(x, z) for x, z in ring]
    low = min(around) - 0.4
    front = shapely.ops.nearest_points(p.boundary, route_line)[0]
    door = ground(front.x, front.y) + 0.1
    b = {"p": [round(v, 1) for q in ring for v in q], "y": round(low, 2), "h": round(max(tall, 5) + max(around) - low if d > 60 else max(tall, 5) + door - low, 1),
         "b": round(max(door - low, 0), 2), "s": round(rng.random(), 3)}
    if p.distance(route_line) < 20:
        b["n"] = 1
        kept.append(p)
    buildings.append(b)

# Low walls where nothing stands beside the race.
fences = []
built = unary_union([p.buffer(1.6) for p in kept])
for a, b in edge_pieces(drive_edges.difference(arms.buffer(0.4)).difference(built).difference(cut_lines), 6):
    if math.dist(a, b) > 0.7:
        fences.append(r2(a[0], ground(*a), a[1], b[0], ground(*b), b[1]))

# --- Paint
paint = []


def stroke(tint, wide, c, s, off, t, off2):
    """A line on a street, from one spot to another along it."""
    cutsat = [v for v in stops(c) if min(s, t) + 0.05 < v < max(s, t) - 0.05]
    at = [s] + (cutsat if t > s else cutsat[::-1]) + [t]
    for a, b in zip(at, at[1:]):
        fa, fb = [(v - s) / ((t - s) or 1) for v in (a, b)]
        if abs(t - s) < 0.01:
            fa, fb = 0, 1
        p, q = beside(c, a, off + (off2 - off) * fa), beside(c, b, off + (off2 - off) * fb)
        paint.append([tint, wide] + r2(p[0], rise(c, a), p[1], q[0], rise(c, b), q[1]))


for c in chains:
    if c.half < 3.4:
        continue
    begin_end = []
    for e, n in enumerate((c.a, c.b)):
        s = c.paint[e]
        sign = 1 if e == 0 else -1
        place = lambda v: v if e == 0 else c.long - v
        if len(at_node[n]) > 2 and s + 7 < c.long / 2:
            many = int(c.half * 2 / 1.3)
            for k in range(many):
                off = -c.half + 0.65 + k * (c.half * 2 - 1.3) / max(many - 1, 1)
                stroke(0, 0.55, c, place(s + 0.5), off, place(s + 3.1), off)
            # Whoever comes toward the crossing keeps to the right and stops here.
            right = -1 if e == 0 else 1
            stroke(0, 0.5, c, place(s + 4.4), right * 0.3, place(s + 4.4), right * (c.half - 0.3))
            begin_end.append(s + 5.2)
        else:
            begin_end.append(s if len(at_node[n]) > 2 else 0.0)
    a, b = begin_end[0], c.long - begin_end[1]
    if b - a < 6 or c.line.distance(route_line) > 110:
        continue
    if c.half > 4.6:
        for off in (-0.17, 0.17):
            stroke(1, 0.13, c, a, off, b, off)
    if c.half > 6.5:
        for off in (-c.half + 2.2, c.half - 2.2):
            for q in np.arange(a + 3.5, b - 3, 7):
                stroke(0, 0.12, c, q, off, q, math.copysign(c.half - 0.2, off))
# Tram rails, wherever a tram runs along a street.
if PLACE.get("tram"):
    for e in extra:
        if e["type"] == "way" and e["tags"].get("railway") == "tram":
            track = LineString([local(g["lat"], g["lon"]) for g in e["geometry"]])
            for off in (-0.72, 0.72):
                rail = track.offset_curve(off)
                for part in lines_of(rail.intersection(road_all.intersection(route_line.buffer(120)))):
                    n = max(int(part.length / 4), 1)
                    at = [part.interpolate(k / n, normalized=True) for k in range(n + 1)]
                    for a, b in zip(at, at[1:]):
                        paint.append([2, 0.14] + r2(a.x, ground(a.x, a.y), a.y, b.x, ground(b.x, b.y), b.y))
faces = []
for n, (i, u, v, angle, radius, reach) in turn_at.items():      # arrows before turns
    c, f = route[i]
    m = 1 if angle > 0 else -1
    s_end = c.paint[1 if f else 0]
    for back in (9, 20):
        s = s_end + 5 + back
        if s > c.long - 6:
            continue
        s = c.long - s if f else s
        fwd = 1 if f else -1
        off = fwd * m * (c.half - 2.2) * (0.72 if m > 0 else 0.3)
        lane = fwd * off * fwd
        stroke(0, 0.3, c, s - fwd * 2.2, off, s + fwd * 0.9, off)
        stroke(0, 0.3, c, s + fwd * 0.76, off, s + fwd * 0.76, off + fwd * m * 0.9)
        tri = [(s + fwd * 1.5, 0.85), (s + fwd * 0.02, 0.85), (s + fwd * 0.76, 1.9)]
        faces.append([0] + [w for q, w0 in tri for w in (lambda p, y: r2(p[0], y, p[1]))(beside(c, q, off + fwd * m * w0), rise(c, q))])

# --- Things on the street
signals, lamps, trees, parked, crowds, props = [], [], [], [], [], []
walk_all = row_all.difference(road_all)
for i, (c, f) in enumerate(route):
    n = c.b if f else c.a
    others = [o for o in at_node[n] if o.name and o.name != c.name and o.row > 7]
    if not others or len(at_node[n]) < 3:
        continue
    pts = ordered(c, f)
    u = np.subtract(pts[-1], pts[-2]) / math.dist(pts[-1], pts[-2])
    right = np.array([-u[1], u[0]])
    o = max(others, key=lambda o: o.row)
    want = np.array(spot[n]) + u * (o.half + 2.0) + right * (c.half + 1.7)
    if signals and min(math.dist(want, (s[0], s[1])) for s in signals) < 25:
        continue
    inner = walk_all.buffer(-0.7).difference(drive.buffer(-1.9))
    p = shapely.ops.nearest_points(inner, Point(*want))[0]
    if p.distance(Point(*want)) < 9:
        name = o.name.upper()
        for long, short in (("STREET", "ST"), ("AVENUE", "AVE"), ("PLACE", "PL")):
            name = name.replace(long, short)
        signals.append(r2(p.x, p.y) + [round(float(u[0]), 3), round(float(u[1]), 3), round(c.half + 2.5, 1), name, *r2(ground(p.x, p.y))])
for c in chains:
    mine = id(c) in on_route
    if c.half < 4.5 or c.line.distance(route_line) > 90:
        continue
    for k, s in enumerate(np.arange(c.level[0] + 3, c.long - c.level[1] - 3, 13)):
        for m in (-1, 1):
            x, z = beside(c, s, m * (c.half + 0.55 if not mine else c.row - 0.55))
            nx, nz = normal(c, s)
            if (k + (m > 0)) % 3 == 0:
                lamps.append(r2(x, z) + [round(m * nx, 3), round(m * nz, 3), *r2(rise(c, s))])
            elif (k + (m > 0)) % 3 == 1 and c.row > 9:
                trees.append(r2(x, z, rise(c, s) + 0.1) + [0])
            elif mine and rng.random() < 0.35:
                props.append([rng.choice(["hydrant", "mailbox", "bench", "bin", "newsbox"]), *r2(x, z), round(math.atan2(-m * nx, -m * nz), 2), *r2(rise(c, s))])
    if not mine:
        for s in np.arange(3, c.long - 3, 6.2):
            for m in (-1, 1):
                x, z = beside(c, s, m * (c.half - 1.15))
                if rng.random() < 0.6 and drive.distance(Point(x, z)) > 5 and not any(math.dist((x, z), spot[n]) < 15 for n in (c.a, c.b)):
                    nx, nz = normal(c, s)
                    way = (nz * m, -nx * m)
                    parked.append(r2(x, z) + [round(way[0], 3), round(way[1], 3), *r2(rise(c, s)), round((rise(c, min(s + 1, c.long)) - rise(c, max(s - 1, 0))) / 2 * m, 3)])
for e in extra:
    if e["type"] == "node" and e["tags"].get("natural") == "tree":
        x, z = local(e["lat"], e["lon"])
        if not drive.buffer(1).contains(Point(x, z)) and Point(x, z).distance(route_line) < 200 and not road_all.contains(Point(x, z)):
            trees.append(r2(x, z, ground(x, z)) + [0])
for p in polys(parks.intersection(region)):
    x0, z0, x1, z1 = p.bounds
    for _ in range(int(p.area / 260)):
        x, z = rng.uniform(x0, x1), rng.uniform(z0, z1)
        if p.buffer(-3).contains(Point(x, z)) and row_all.distance(Point(x, z)) > 2 and not any(q.contains(Point(x, z)) for q in kept):
            trees.append(r2(x, z, ground(x, z)) + [rng.choice([0, 0, 1])])
# Trees in the open ground inside the blocks, or it looks like an endless parking lot.
if PLACE.get("yards"):
    open_ground = region.intersection(route_line.buffer(110)).difference(row_all.buffer(2.5))
    solid = STRtree([Polygon(list(zip(b["p"][::2], b["p"][1::2]))) for b in buildings])
    x0, z0, x1, z1 = open_ground.bounds
    for x in np.arange(x0, x1, 9.5):
        for z in np.arange(z0, z1, 9.5):
            p = Point(x + rng.uniform(-3.5, 3.5), z + rng.uniform(-3.5, 3.5))
            if rng.random() < PLACE["yards"] and open_ground.contains(p) and not len(solid.query(p.buffer(3.2), predicate="intersects")) and all(math.hypot(m[1] - p.x, m[2] - p.y) > 24 * m[5] * (1 if m[0] == "grandmosque" else 0.5) for m in monuments):
                trees.append(r2(p.x, p.y, ground(p.x, p.y)) + [rng.choice(PLACE.get("trees", [0]))])
for c in closures:
    if c[6] or rng.random() < 0.3:
        x, z = c[0] + c[3] * 2.6, c[2] + c[4] * 2.6
        if row_all.contains(Point(x, z)):
            crowds.append(r2(x, z) + [c[3], c[4], *r2(ground(x, z))])

# --- The land further out
x0, z0, x1, z1 = route_line.buffer(900).bounds
CELL = 20.0
gx, gz = np.arange(x0, x1, CELL), np.arange(z0, z1, CELL)
mx, mz = np.meshgrid(gx, gz)
h = dem(mx.ravel(), mz.ravel())
hide = region.buffer(-26)
inside = shapely.contains_xy(hide, mx.ravel(), mz.ravel())
edge_in = shapely.contains_xy(region.buffer(6), mx.ravel(), mz.ravel())
kinds = [3 if a else 2 if v < 0.8 else 0 for a, v in zip(inside, h)]
h = [round(float(-6 if k == 2 else v - (2.2 if e else 0.2)), 1) for v, k, e in zip(h, kinds, edge_in)]

climb = sum(max(b[1] - a[1], 0) for a, b in zip(course, course[1:]))
steep = max(abs(b[1] - a[1]) / math.dist(a[::2], b[::2]) for a, b in zip(course, course[1:]))
long = sum(math.dist(a[::2], b[::2]) for a, b in zip(course, course[1:] + course[:1]))
city = {"theme": "real", "region": PLACE["region"], "look": "day", "ground": {"x": round(x0, 1), "z": round(z0, 1), "cell": CELL, "cols": len(gx), "h": h, "g": kinds}, "sea": -0.4,
        "buildings": buildings, "trees": trees, "signs": [], "props": [], "streets": [], "flowers": [],
        "landmarks": [{"kind": k, "x": round(x, 1), "z": round(z, 1), "y": round(ground(x, z), 1), "r": room, "yaw": yaw} for k, x, z, room, yaw in marks]}
real = {"turns": turn_dists, "areas": areas, "cuts": cuts, "mesh": [[k] + [round(v, 2) for x, z, y in t for v in (x, y, z)] for k, t in tris.items()], "lines": paint, "faces": faces, "walls": fences,
        "closures": closures, "signals": signals, "parked": parked, "crowds": crowds, "lamps": lamps, "props": props, **({"monuments": monuments} if monuments else {}), "arch": round(route[0][0].row + 0.4, 1)}


def find_pads(want=2):
    """Boost pads where the road ahead stays straight the longest: past a corner, never on a crossing, just before a turn or under the starting grid."""
    n = len(path)
    lap = float(run_to[-1]) + math.dist(path[-1], path[0])
    way = [math.atan2(path[(i + 1) % n][1] - path[i][1], path[(i + 1) % n][0] - path[i][0]) for i in range(n)]
    sharp = [float(run_to[i]) for i in range(n) if abs(math.remainder(way[(i + 2) % n] - way[i - 2], math.tau)) > 0.42]
    crossings = [Point(spot[m]) for m in at_node if len(at_node[m]) > 2 and Point(spot[m]).distance(route_line) < 3]
    good = []
    for i in range(n):
        s = float(run_to[i])
        ahead, behind = min((v - s) % lap for v in sharp), min((s - v) % lap for v in sharp)
        drop = course[i][1] - course[(i + 8) % n][1]
        if ahead > 110 and behind > 25 and 30 < s < lap - 110 and drop < 4 and all(q.distance(Point(path[i])) > 15 for q in crossings):
            good.append((min(ahead, 260), s / lap))
    out = []
    for _, f in sorted(good, reverse=True):
        if len(out) < want and all(min(abs(f - o), 1 - abs(f - o)) > 0.25 for o in out):
            out.append(round(f, 4))
    return sorted(out)


pads = PLACE["pads"] if "pads" in PLACE else find_pads()
print("pads", pads, [round(f * long) for f in pads])
OUT.write_text(json.dumps({"name": PLACE["name"], "width": 15, "verge": 2.6, "points": course, "boost_pads": pads, "real": real, "city": city}, separators=(",", ":")))
print(f"{long:.0f} m, climbs {climb:.0f} m, steepest {steep * 100:.0f}%; {len(chains)} streets, {len(areas)} areas, {len(turn_at)} turns {[round(math.degrees(t[3])) for t in turn_at.values()]}, "
      f"{len(closures)} barricades, {len(buildings)} buildings ({len(kept)} on the race), {sum(len(t) for t in tris.values()) // 3} triangles, {len(paint)} lines, {OUT.stat().st_size // 1024} KB")
print("turns at", turn_dists)
print("widths", {k: (v, round(v - LEAST_WALK, 1)) for k, v in route_names.items()}, "drivable pieces", len(polys(unary_union(boxes))))
if len(sys.argv) > 4:                # a plan, to look at
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    fig, ax = plt.subplots(figsize=(16, 13))
    for g, col in ((row_all, "#cbb"), (road_all, "#667"), (drive, "#39f8")):
        for p in polys(g):
            ax.fill(*p.exterior.xy, color=col, lw=0)
            for r in p.interiors:
                ax.fill(*r.xy, color="white" if col != "#39f8" else "#0000", lw=0)
    for b in buildings:
        ax.fill(b["p"][::2], b["p"][1::2], color="#e96" if "n" in b else "#edb", lw=0.2, ec="k")
    ax.plot(*zip(*path), "y-", lw=1.5)
    for c in closures:
        t = np.array([-c[4], c[3]]) * c[5] / 2
        ax.plot([c[0] - t[0], c[0] + t[0]], [c[2] - t[1], c[2] + t[1]], "r-" if c[6] else "m-", lw=2)
    for n in turn_at:
        ax.plot(*spot[n], "go")
    ax.set_xlim(route_line.bounds[0] - 60, route_line.bounds[2] + 60); ax.set_ylim(route_line.bounds[3] + 60, route_line.bounds[1] - 60); ax.set_aspect("equal")
    fig.tight_layout(); fig.savefig(sys.argv[4], dpi=100)
