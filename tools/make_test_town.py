#!/usr/bin/env python3
"""Makes game/tracks/realtown.json: a made-up town for trying races on real streets.

Unlike other tracks, what can be driven on isn't a ribbon along the course. It's the streets themselves
("areas"), so crossings are open and the course turns across them. x is east, z is south, in meters.
"""
import json
import math
import random
from pathlib import Path

rng = random.Random(12)
HIGH = 7.0                       # the freeway
WALK = 3.0                       # sidewalks
XS = {-600: 6, -450: 9.5, -300: 6, -150: 6, 0: 7, 150: 6.5, 300: 6, 450: 9.5, 600: 6}
ZS = {115: 6, 190: 8.5, 290: 8.5, 380: 6}
NAMES = {-450: "GRAND AVE", 450: "UNION AVE", 150: "ELM LN", 115: "1ST ST", 190: "MAIN ST", 290: "2ND ST", 0: "PINE ST", -150: "OAK ST", -300: "CEDAR ST", 300: "MAPLE ST"}
EAST, WEST, FAR = 740, -740, 480

# How high each crossing is. They're level, and the blocks between them are steep.
HILL_X = [WEST] + list(XS) + [EAST]
HILL_Z = [45] + list(ZS) + [FAR]
HILLS = [[0] * 11,
         [0, 3, 6, 9, 6, 9, 9, 5, 7, 3, 0],
         [0, 6, 13, 8, 8, 14, 15, 3, 13, 6, 0],
         [0, 4, 6, 15, 4, 16, 4, 9, 6, 5, 0],
         [0, 3, 5, 8, 6, 9, 6, 6, 5, 3, 0],
         [0] * 11]
LEVEL, ROUND = 5.0, 8.0          # how far past the curb a crossing stays level, and how gently slopes begin


def share(v, stops, halves):
    """Which two crossings a spot is between, and how far up the slope from one to the other."""
    if v <= stops[0]:
        return 0, 0.0
    for i in range(len(stops) - 1):
        if v <= stops[i + 1]:
            a, b = stops[i] + halves[i] + LEVEL, stops[i + 1] - halves[i + 1] - LEVEL
            run, d = b - a, min(max(v - a, 0), b - a)
            pace = 1 / (run - ROUND)
            if d < ROUND:
                return i, pace * d * d / (2 * ROUND)
            if d > run - ROUND:
                return i, 1 - pace * (run - d) ** 2 / (2 * ROUND)
            return i, pace * (d - ROUND / 2)
    return len(stops) - 2, 1.0


HALF_X = [0] + list(XS.values()) + [0]
HALF_Z = [6.5] + list(ZS.values()) + [0]


def land(x, z):
    i, u = share(x, HILL_X, HALF_X)
    k, v = share(z, HILL_Z, HALF_Z)
    return (HILLS[k][i] * (1 - u) + HILLS[k][i + 1] * u) * (1 - v) + (HILLS[k + 1][i] * (1 - u) + HILLS[k + 1][i + 1] * u) * v


areas, lines, faces, strips, rails, slopes = [], [], [], [], [], []
blocks, fences, buildings, trees, lamps = [], [], [], [], []
closures, signals, gantries, parked, crowds, props = [], [], [], [], [], []


def smooth(points, step=4.0):
    """A curve through all of these points, resampled."""
    out = []
    for i in range(len(points) - 1):
        p = [points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, len(points) - 1)]]
        n = max(int(math.dist(p[1], p[2]) / step), 1)
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * p[1][a] + (p[2][a] - p[0][a]) * t + (2 * p[0][a] - 5 * p[1][a] + 4 * p[2][a] - p[3][a]) * t * t
                                    + (3 * p[1][a] - p[0][a] - 3 * p[2][a] + p[3][a]) * t ** 3) for a in (0, 1)))
    return out + [points[-1]]


def ramp_height(x):
    t = min(max((abs(x) - 315) / 110, 0), 1)
    return HIGH * (1 - t * t * (3 - 2 * t))


def area(x0, z0, x1, z1, half, verge):
    areas.append([round(v, 2) for v in (x0, z0, x1, z1, half, verge)])


def line(tint, wide, a, b):
    lines.append([tint, wide] + [round(v, 2) for v in (*a, *b)])


# --- The course: down the freeway, off the ramp, through town and back up.
exit_ramp = smooth([(150, 1), (200, 5), (250, 11), (300, 19), (350, 29), (400, 39), (430, 44), (450, 45)])
entry_ramp = [(-x, z) for x, z in reversed(exit_ramp)]


def corner(at, before, after, radius):
    """A quarter turn on open pavement."""
    a = [(before[k] > at[k]) - (before[k] < at[k]) for k in (0, 1)]
    b = [(after[k] > at[k]) - (after[k] < at[k]) for k in (0, 1)]
    mid = [at[k] + (a[k] + b[k]) * radius for k in (0, 1)]
    return [tuple(mid[k] - b[k] * radius * math.cos(t) - a[k] * radius * math.sin(t) for k in (0, 1)) for t in [i / 6 * math.pi / 2 for i in range(7)]]


def straight(a, b, step=5.0):
    n = max(int(math.dist(a, b) / step), 1)
    return [tuple(a[k] + (b[k] - a[k]) * i / n for k in (0, 1)) for i in range(1, n)]


turns = [((450, 45), (400, 45), (450, 190), 20), ((450, 190), (450, 45), (150, 190), 23), ((150, 190), (450, 190), (150, 290), 18),
         ((150, 290), (150, 190), (-450, 290), 18), ((-450, 290), (150, 290), (-450, 45), 23), ((-450, 45), (-450, 290), (-400, 45), 20)]
course = [(-60, 0)] + straight((-60, 0), (150, 1))
course += [p for p in exit_ramp if p[0] < 427]
for t in turns:
    bend = corner(*t)
    course += straight(course[-1], bend[0]) + bend
course += [p for p in entry_ramp if p[0] > -427] + straight((-150, 1), (-60, 0))


def height(x, z):
    return ramp_height(x) if z < 45.2 and abs(x) < 431 else land(x, z)


points = [[round(x, 2), round(height(x, z), 3), round(z, 2)] for x, z in course]

# --- What can be driven on.
FREEWAY, SHOULDER = 11.0, 1.2
RAMP = 6.5
area(-235, 0, 235, 0, FREEWAY, SHOULDER)
slant = math.atan2(25, 95)
for m in (1, -1):
    # Past the exit, the freeway is closed along a slant that leads onto the ramp.
    ox, oz = -math.sin(slant) * 7 * m, math.cos(slant) * 7
    area(m * 190 + ox, -11 - 45 * math.tan(slant) + oz, m * 330 + ox, 14 + oz, 7, 0)
for path in (exit_ramp, entry_ramp):
    path = [p for p in path if abs(p[0]) > 196]
    for a, b in zip(path, path[1:]):
        d = math.dist(a, b)
        u = [(b[k] - a[k]) / d * 2.5 for k in (0, 1)]
        area(a[0] - u[0], a[1] - u[1], b[0] + u[0], b[1] + u[1], RAMP, 1.0)
def past(at, line):
    """Just past a crossing, where the buildings start."""
    return line[at] + WALK


TOP = 45 - RAMP - WALK
E, W, ELM = 450 + past(450, XS), -450 - past(-450, XS), past(150, XS)
MAIN, SECOND = past(190, ZS), past(290, ZS)
for x0, z0, x1, z1, half in [(450, TOP, 450, 190 + MAIN, XS[450]), (E, 190, 150 - ELM, 190, ZS[190]), (150, 190 - MAIN, 150, 290 + SECOND, XS[150]),
                             (150 + ELM, 290, W, 290, ZS[290]), (-450, 290 + SECOND, -450, TOP, XS[-450])]:
    area(x0, z0, x1, z1, half, WALK)
crossed = [(450, 115), (300, 190), (0, 290), (-150, 290), (-300, 290), (-450, 190), (-450, 115)]
for x, z in crossed:
    if abs(x) == 450:
        area(x - past(x, XS), z, x + past(x, XS), z, ZS[z], WALK)
    else:
        area(x, z - past(z, ZS), x, z + past(z, ZS), XS[x], WALK)


# --- Where streets are closed: x, height, z, the way a racer faces it, width, and which way the course turns there.
def close(x, z, dx, dz, wide, way=0, y=None):
    closures.append([round(x, 2), round(land(x, z) if y is None else y, 2), round(z, 2), round(dx, 4), round(dz, 4), round(wide, 2), way])


for x, z, dx, dz, half, way in [
    (450, TOP, 0, -1, 9.5, 0), (E, 190, 1, 0, 8.5, 0), (150, 190 - MAIN, 0, -1, 6.5, 0),
    (150 + ELM, 290, 1, 0, 8.5, 0), (-450, 290 + SECOND, 0, 1, 9.5, 0)]:
    close(x, z, dx, dz, half * 2 + WALK * 2, way)
for x, z in crossed:
    for m in (-1, 1):
        if abs(x) == 450:
            close(x + past(x, XS) * m, z, m, 0, (ZS[z] + WALK) * 2)
        else:
            close(x, z + past(z, ZS) * m, 0, m, (XS[x] + WALK) * 2)
# What's straight ahead at a turn leans toward the way out, and the outside is cut off at a slant. Anyone who
# misses the turn slides around it. Each: the corner, which way is out, whether racers arrive along x, where the inside is, the turn.
cuts = []
CUT, LEAN = 11.0, 4.5
for x, z, sx, sz, along_x, inner, way in [
    (E, TOP, 1, -1, True, 45 + RAMP + WALK, 1), (E, 190 + MAIN, 1, 1, False, 450 - past(450, XS), 1), (150 - ELM, 190 - MAIN, -1, -1, True, 190 + MAIN, -1),
    (150 + ELM, 290 + SECOND, 1, 1, False, 150 - ELM, 1), (W, 290 + SECOND, -1, 1, True, 290 - SECOND, 1), (W, TOP, -1, -1, False, -450 + past(-450, XS), 1)]:
    if along_x:
        line_up = [(x, inner), (x - sx * LEAN, z - sz * CUT), (x - sx * (CUT + LEAN), z)]
    else:
        line_up = [(inner, z), (x - sx * CUT, z - sz * LEAN), (x, z - sz * (CUT + LEAN))]
    for a, b in zip(line_up, line_up[1:]):
        d = math.dist(a, b)
        n = ((b[1] - a[1]) / d, (a[0] - b[0]) / d)
        if n[0] * sx + n[1] * sz < 0:
            n = (-n[0], -n[1])
        cuts.append([round(v, 3) for v in (*a, *b, *n)])
        for t in (0.25, 0.75):
            close(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, *n, d / 2, way)
for m in (1, -1):
    n = 9
    for k in range(n):
        x, z = 235 + 95 * (k + 0.5) / n, -11 + 25 * (k + 0.5) / n
        close(m * x, z, m * math.sin(slant), -math.cos(slant), 98.3 / n + 0.1, 1 if m > 0 and k % 2 == 0 else 0, HIGH)


def inside(x, z, but=-1, by=0.3):
    for i, (x0, z0, x1, z1, half, verge) in enumerate(areas):
        if i == but:
            continue
        d = math.dist((x0, z0), (x1, z1))
        ux, uz = (x1 - x0) / d, (z1 - z0) / d
        u, v = (x - x0) * ux + (z - z0) * uz, abs((x - x0) * -uz + (z - z0) * ux)
        if by < u < d - by and v < half + verge - by:
            return True
    return False


# --- The freeway and its ramps stand on banks of earth.
def edge(path, side, out):
    found = []
    for i, p in enumerate(path):
        a, b = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
        d = math.dist(a, b)
        found.append((p[0] - (b[1] - a[1]) / d * out * side, p[1] + (b[0] - a[0]) / d * out * side))
    return found


wide_road = [(x, 0) for x in range(-900, 901, 6)]
other_way = [(x, -28) for x in range(-900, 901, 6)]
ramps = [[p for p in path if 196 < abs(p[0]) < 443] for path in (exit_ramp, entry_ramp)]
for path, half, verge in [(wide_road, FREEWAY, SHOULDER), (other_way, FREEWAY, SHOULDER)] + [(r, RAMP, 1.0) for r in ramps]:
    flat = path in (wide_road, other_way)
    up = [HIGH if flat else ramp_height(x) for x, _ in path]
    strips.append([half + verge + 0.3] + [round(v, 2) for (x, z), y in zip(path, up) for v in (x, y + 0.02, z)])
    for side in (-1, 1):
        rim = edge(path, side, half + verge)
        run = []
        for (x, z), y in zip(rim, up):
            if flat and path is wide_road and side == 1 and (inside(x, z + 0.5) or 235 < abs(x) < 292):
                show = False
            elif not flat and (abs(z) < FREEWAY + SHOULDER + 0.2 or abs(x) > 439):
                show = False
            else:
                show = True
            if show:
                run += [round(x, 2), round(y, 2), round(z, 2)]
            elif run:
                rails.append(run)
                run = []
        if run:
            rails.append(run)
        if flat and (path is wide_road) != (side == 1):
            continue
        for i in range(len(rim) - 1):
            (x0, z0), (x1, z1) = rim[i], rim[i + 1]
            if (up[i] < 0.3 and up[i + 1] < 0.3) or (flat and abs(abs(x0 + x1) / 2 - 450) < 15.5):
                continue
            n = side * (1 if True else 0)
            d = math.dist(rim[i], rim[i + 1])
            ox, oz = -(z1 - z0) / d * n, (x1 - x0) / d * n
            a, b = up[i], up[i + 1]
            slopes.append([round(v, 2) for v in (x0, a, z0, x1, b, z1, x1 + ox * (b + .4) * 1.6, -0.4, z1 + oz * (b + .4) * 1.6, x0 + ox * (a + .4) * 1.6, -0.4, z0 + oz * (a + .4) * 1.6)])

for k in range(5):
    z = -9.2 if k == 0 else (-5.5 + (k - 1) * 3.7)
for off in (0, -28):
    line(1, 0.2, (-900, HIGH, off - 9.6 * (1 if off == 0 else -1)), (900, HIGH, off - 9.6 * (1 if off == 0 else -1)))
    for x in range(-900, 900, 12):
        for z in (-4.8, 0.0, 4.8):
            line(0, 0.18, (x, HIGH, off + z), (x + 4, HIGH, off + z))
line(0, 0.2, (-900, HIGH, -37.6), (900, HIGH, -37.6))
for a, b in ((-900, -290), (-190, 190), (290, 900)):
    line(0, 0.2, (a, HIGH, 9.6), (b, HIGH, 9.6))
for m in (1, -1):
    for x in range(192, 262, 6):
        line(0, 0.3, (m * x, HIGH, 9.6 - max(x - 225, 0) * 0.0), (m * (x + 2.5), HIGH, 9.6))
    r = ramps[0 if m > 0 else 1]
    for side, tint in ((-1, 1), (1, 0)):
        rim = edge(r, side, RAMP - 0.5)
        for a, b in zip(rim, rim[1:]):
            if min(abs(a[0]), abs(b[0])) > (262 if side == -1 else 225) and max(abs(a[0]), abs(b[0])) < 440:
                line(tint, 0.2, (a[0], ramp_height(a[0]), a[1]), (b[0], ramp_height(b[0]), b[1]))
    for k in range(5):
        x = 268 + k * 6
        line(0, 0.5, (m * x, HIGH, 9.8), (m * (x + 4 + k * 0.6), HIGH, 9.9 + (k + 1) * 0.5))


# --- Paint in town.
def tee(x, z):
    """Which arms a crossing has: west, east, north, south."""
    return x > min(XS), x < max(XS), z > 115 or abs(x) == 450, True


def bars(x, z, along_x, half, out):
    """A crosswalk and the stop line behind it, on one arm of a crossing."""
    n = int(half * 2 / 1.3)
    for k in range(n):
        c = -half + 0.65 + k * (half * 2 - 1.3) / max(n - 1, 1)
        a, b = out * 1.0, out * 3.6
        line(0, 0.55, *(((x + a, 0, z + c), (x + b, 0, z + c)) if along_x else ((x + c, 0, z + a), (x + c, 0, z + b))))
    s = out * 5.0
    keep = -out if along_x else out     # traffic keeps right, so it stops on this half
    lo, hi = sorted((keep * 0.3, keep * (half - 0.3)))
    if along_x:
        line(0, 0.5, (x + s, 0, z + lo), (x + s, 0, z + hi))
    else:
        line(0, 0.5, (x + lo, 0, z + s), (x + hi, 0, z + s))


def middle(a, b, along_x, at, half):
    """The lines between two crossings."""
    if b - a < 8:
        return
    p = lambda t, off: (t, 0, at + off) if along_x else (at + off, 0, t)
    for off in ((-0.17, 0.17) if half > 4.6 else ()):
        line(1, 0.13, p(a, off), p(b, off))
    if half <= 4.6:
        for k in range(int((b - a) / 8)):
            line(1, 0.14, p(a + k * 8, 0), p(a + k * 8 + 3, 0))
    if half > 9:
        for off in (-4.7, 4.7):
            for k in range(int((b - a) / 8)):
                line(0, 0.13, p(a + k * 8, off), p(a + k * 8 + 3, off))
    elif half > 8:
        for off in (-half + 2.2, half - 2.2):      # parking lanes
            for k in range(int((b - a) / 7)):
                q = a + 3.5 + k * 7
                line(0, 0.12, p(q, off), p(q, math.copysign(half - 0.2, off)))


for x, hx in XS.items():
    stops = [z for z in ZS]
    if abs(x) == 450:
        stops = [45] + stops
    last = -200 if abs(x) == 450 else 115
    for z in stops:
        hz = ZS.get(z, RAMP)
        north = z > 115 or abs(x) == 450
        if north:
            bars(x, z - hz, False, hx, -1)
        bars(x, z + hz, False, hx, 1)
        if north:
            middle(last + (ZS.get(last, RAMP if last == 45 else 0) + 5.5 if last > -200 else 0), z - hz - 5.5, False, x, hx)
        last = z
    middle(last + 10.5, FAR, False, x, hx)
for z, hz in ZS.items():
    last = None
    for x, hx in XS.items():
        bars(x - hx, z, True, hz, -1)
        bars(x + hx, z, True, hz, 1)
        middle(WEST if last is None else last + XS[last] + 5.5, x - hx - 5.5, True, z, hz)
        last = x
    middle(last + 10.5, EAST, True, z, hz)
bars(450 - 9.5, 45, True, RAMP, -1)


def arrow(x, z, dx, dz, turn):
    """A turn arrow on the road. dx, dz is the way traffic goes."""
    rx, rz = -dz, dx
    at = lambda f, r: (x + dx * f + rx * r * turn, 0, z + dz * f + rz * r * turn)
    line(0, 0.28, at(-2.2, 0), at(0.9, 0))
    line(0, 0.28, at(0.76, 0), at(0.76, 0.9))
    faces.append([0] + [round(v, 2) for q in (at(1.5, 0.85), at(0.02, 0.85), at(0.76, 1.9)) for v in q])


for x, z, dx, dz, turn, side in [(450, 153, 0, 1, 1, 7), (450, 164, 0, 1, 1, 7), (188, 190, -1, 0, -1, 2.6), (177, 190, -1, 0, -1, 2.6), (150, 259, 0, 1, 1, 3.2),
                                 (150, 269, 0, 1, 1, 3.2), (-408, 290, -1, 0, 1, 3.4), (-420, 290, -1, 0, 1, 3.4), (-450, 82, 0, -1, 1, 7), (-450, 70, 0, -1, 1, 7)]:
    arrow(x - dz * side, z + dx * side, dx, dz, turn)

# --- Signals over the crossings, facing the race: where the pole stands, the way racers go, reach, street name.
for x, z, dx, dz, name in [(450, 45, 1, 0, 450), (450, 115, 0, 1, 115), (450, 190, 0, 1, 190), (300, 190, -1, 0, 300), (150, 190, -1, 0, 150), (150, 290, 0, 1, 290),
                           (0, 290, -1, 0, 0), (-150, 290, -1, 0, -150), (-300, 290, -1, 0, -300), (-450, 290, -1, 0, -450), (-450, 190, 0, -1, 190), (-450, 115, 0, -1, 115)]:
    hx, hz = XS[x], ZS.get(z, RAMP)
    ahead, half = (hx, hz) if dx else (hz, hx)
    signals.append([x + dx * (ahead + 1.6) - dz * (half + 1.7), z + dz * (ahead + 1.6) + dx * (half + 1.7), dx, dz, half + 2.5, NAMES[name]])

gantries += [[70, HIGH, 0, 1, 0, 13.2, {"text": "CROSSTOWN FWY", "next": "DOWNTOWN", "in": 400.0, "motorway": True}],
             [205, HIGH, 0, 1, 0, 13.2, {"text": "FREEWAY CLOSED", "next": "EXIT 12  →", "in": 100.0, "motorway": True}],
             [-205, HIGH, 0, 1, 0, 13.2, {"text": "CROSSTOWN FWY", "motorway": True}]]

# --- Blocks of buildings.
BRICKS = [(.68, .36, .27), (.78, .6, .44), (.9, .84, .72), (.6, .66, .68), (.55, .3, .25), (.86, .73, .5), (.72, .78, .7), (.82, .5, .38), (.93, .9, .85)]


def house(x0, z0, x1, z1, tall, front):
    if min(x1 - x0, z1 - z0) < 5:
        return
    # On a slope the wall starts at the lowest corner, and the shops at the middle of the front.
    around = [land(x, z) for x in (x0, (x0 + x1) / 2, x1) for z in (z0, (z0 + z1) / 2, z1)]
    low = min(around) - 0.3
    at = 0.1 + land(*front) if front else max(around)
    buildings.append({"p": [round(v, 1) for v in (x0, z0, x1, z0, x1, z1, x0, z1)], "y": round(low, 2), "h": round(tall + at - low, 1), "b": round(at - low, 2), "s": round(rng.random(), 3),
                      "t": list(rng.choice(BRICKS)), "n": 1})


def block(x0, z0, x1, z1, built=True, low=5, high=13):
    r = min(3.5, (x1 - x0) / 2, (z1 - z0) / 2)
    ring = []
    for cx, cz, start in ((x1 - r, z1 - r, 0), (x0 + r, z1 - r, 90), (x0 + r, z0 + r, 180), (x1 - r, z0 + r, 270)):
        ring += [round(v, 2) for k in range(5) for v in (cx + r * math.cos(math.radians(start + k * 22.5)), cz + r * math.sin(math.radians(start + k * 22.5)))]
    blocks.append([int(built)] + ring)
    i = WALK + 0.15
    a, b, c, d = x0 + i, z0 + i, x1 - i, z1 - i
    if c - a < 4 or d - b < 4:
        return
    if not built:
        fences.extend([[a, b, c, b], [c, b, c, d], [c, d, a, d], [a, d, a, b]])
        return
    deep = min(15, (d - b) / 2 - 1.5, (c - a) / 2 - 1.5)
    for side in (0, 1):
        t = a
        while t < c - 6:
            wide = min(rng.uniform(10, 18), c - t)
            if c - t - wide < 8:
                wide = c - t
            z = b if side == 0 else d - deep
            house(t, z, t + wide, z + deep, rng.uniform(low, high), (t + wide / 2, b if side == 0 else d))
            t += wide
            if t < c - 14 and rng.random() < 0.3:
                fences.append([t, b if side == 0 else d, t + 4, b if side == 0 else d])
                t += 4
    for side in (0, 1):
        t, end = b + deep, d - deep
        while t < end - 6:
            wide = min(rng.uniform(10, 16), end - t)
            if end - t - wide < 8:
                wide = end - t
            x = a if side == 0 else c - deep
            house(x, t, x + deep, t + wide, rng.uniform(low, high), (a if side == 0 else c, t + wide / 2))
            t += wide
    for t in range(int(x0 + 14), int(x1 - 12), 24):
        for z, s in ((z0 + 2.3, 1), (z1 - 2.3, -1)):
            (trees if (t // 24) % 2 else lamps).append([t, z] + ([0, 0] if (t // 24) % 2 else [0, s]))
    for t in range(int(z0 + 14), int(z1 - 12), 24):
        for x, s in ((x0 + 2.3, 1), (x1 - 2.3, -1)):
            (trees if (t // 24) % 2 else lamps).append([x, t] + ([0, 0] if (t // 24) % 2 else [s, 0]))
    props.append([rng.choice(["hydrant", "mailbox", "bench", "bin", "newsbox", "hydrant"]), x0 + 9, z0 + 2.2, math.pi])


cols = [(WEST, 0)] + list(XS.items()) + [(EAST, 0)]
rows = list(ZS.items()) + [(FAR, 0)]
for (xa, ha), (xb, hb) in zip(cols, cols[1:]):
    for (za, ga), (zb, gb) in zip(rows, rows[1:]):
        centre = abs((xa + xb) / 2) < 320 and za < 380
        block(xa + ha, za + ga, xb - hb, zb - gb, True, 8 if centre else 5, 24 if centre and (xa, za) in ((0, 190), (-150, 190), (-150, 290), (0, 290)) else 14 if centre else 9)
block(-236, 62, 236, 109)
for s in (1, -1):
    a, b = sorted((s * 440.5, s * 240))
    block(a, 56, b, 109, False)
    a, b = sorted((s * 459.5, s * 594))
    block(a, 20, b, 109)
    a, b = sorted((s * 440.5, s * 434))
    block(a, 18, b, 36.5, False)
    for za, zb in ((-120, -62), (-200, -128)):
        a, b = sorted((s * 440.5, s * 250))
        block(a, za, b, zb)
        a, b = sorted((s * 459.5, s * 600))
        block(a, za, b, zb)
buildings_near = [(b["p"][0], b["p"][1], b["p"][4], b["p"][5]) for b in buildings]
for _ in range(260):
    x, z = rng.uniform(-430, 430), rng.uniform(16, 104)
    y = 0.0
    if abs(x) < 240 and z > 56 or min(math.dist((x, z), p) for r in ramps for p in r) < 19 or z < 30:
        continue
    trees.append([round(x, 1), round(z, 1), 0, rng.choice([0, 0, 1])])
for _ in range(120):
    x, z = rng.uniform(-240, 240), rng.uniform(-190, -66)
    trees.append([round(x, 1), round(z, 1), 0, rng.choice([0, 0, 1])])

# --- Cars parked past the closed ends, and people watching from behind them.
for x, y, z, dx, dz, wide, way in closures:
    if z < 30 and y == HIGH or not wide or abs(dx * dz) > 0.01 and rng.random() < 0.5:
        continue
    half = wide / 2 - WALK
    for k in range(9):
        out = 7 + k * 6.5
        for side in (-1, 1):
            px, pz = x + dx * out - dz * side * (half - 1.2), z + dz * out + dx * side * (half - 1.2)
            if abs(dx * dz) > 0.01:
                continue
            near = any(abs(px - sx) < sh + 9 for sx, sh in XS.items()) if dx else any(abs(pz - sz) < sh + 9 for sz, sh in list(ZS.items()) + [(0, 45)])
            if not near and abs(px) < 735 and rng.random() < 0.6 and not inside(px, pz, by=-3):
                parked.append([round(px, 1), round(pz, 1), dx * side, dz * side])
    if way or rng.random() < 0.4:
        crowds.append([x + dx * 3.2, z + dz * 3.2, dx, dz])

length = sum(math.dist(a, b) for a, b in zip(course, course[1:] + course[:1]))
city = {"theme": "real", "region": "america", "look": "day", "ground": {"x": -3000, "z": -3000, "cell": 2000, "cols": 4, "h": [-0.65] * 16},
        "buildings": buildings, "trees": trees, "landmarks": [], "signs": [], "props": [], "streets": [], "flowers": []}
real = {"areas": areas, "lines": lines, "faces": faces, "strips": strips, "rails": rails, "slopes": slopes, "blocks": blocks, "fences": fences, "closures": closures,
        "signals": signals, "gantries": gantries, "parked": parked, "crowds": crowds, "lamps": lamps, "props": props,
        "town": [WEST, 109, EAST, FAR], "cuts": cuts, "hills": {"x": HILL_X, "z": HILL_Z, "hx": HALF_X, "hz": HALF_Z, "h": HILLS, "level": LEVEL, "round": ROUND}, "avenues": [[-459.5, -200, -440.5, 109], [440.5, -200, 459.5, 109], [434, 38.5, 441, 51.5], [-441, 38.5, -434, 51.5]], "bridges": [-450, 450]}
track = {"name": "Real Streets", "width": 15, "verge": 2.0, "points": points, "boost_pads": [0.045, 0.62], "real": real, "city": city}
out = Path(__file__).resolve().parent.parent / "game/tracks/realtown.json"
out.write_text(json.dumps(track, separators=(",", ":")))
print(f"{length:.0f} m, {len(points)} points, {len(areas)} areas, {len(buildings)} buildings, {len(lines)} lines, {out.stat().st_size // 1024} KB")
