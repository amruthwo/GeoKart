#!/usr/bin/env python3
"""Finds houses that reach into the race's streets, between their crossings. Around turns, streets go on behind the
barricades, where houses may stand.

  tools/check_houses.py game/tracks/realvegas.json ...      built tracks"""
import json, math, os, sys

ROOM = 0.7      # outlines are simplified by half a meter


def check(path):
    track = json.load(open(path))
    ground = (track.get("real") or {}).get("ground") if isinstance(track, dict) else None
    if not ground:
        return
    squares = {}
    for s in ground["streets"]:
        if not s["race"] or s.get("tunnel") or s.get("deck"):
            continue
        line = list(zip(s["p"][::2], s["p"][1::2]))
        runs = [0.0]
        for a, b in zip(line, line[1:]):
            runs.append(runs[-1] + math.dist(a, b))
        first, last = s["level"][0], runs[-1] - s["level"][1]
        for k, (a, b) in enumerate(zip(line, line[1:])):
            for n in range(int(math.dist(a, b) // 10) + 2):
                t = min(n * 10 / max(math.dist(a, b), 0.01), 1)
                x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                for i in (-1, 0, 1):
                    for j in (-1, 0, 1):
                        squares.setdefault((x // 20 + i, y // 20 + j), set()).add((a, b, runs[k], first, last, s["row"]))
    found = []
    for n, house in enumerate(track["city"]["buildings"]):
        ring = list(zip(house["p"][::2], house["p"][1::2]))
        worst = (0, None)
        for a, b in zip(ring, ring[1:] + ring[:1]):
            many = max(1, math.ceil(math.dist(a, b)))
            for k in range(many):
                x, y = a[0] + (b[0] - a[0]) * k / many, a[1] + (b[1] - a[1]) * k / many
                for c, d, run, first, last, row in squares.get((x // 20, y // 20), ()):
                    long = math.dist(c, d)
                    if long < 0.01:
                        continue
                    along = ((x - c[0]) * (d[0] - c[0]) + (y - c[1]) * (d[1] - c[1])) / long
                    if 0 <= along <= long and first <= run + along <= last:
                        into = row - abs((x - c[0]) * (d[1] - c[1]) - (y - c[1]) * (d[0] - c[0])) / long
                        if into > max(worst[0], ROOM):
                            worst = (into, (round(x), round(y)))
        if worst[1]:
            found.append("house %d by %.1f m at %s" % (n, *worst))
    print("HOUSES %-16s %d in the way  %s" % (os.path.basename(path)[:-5], len(found), "; ".join(found[:5])), flush=True)


for path in sys.argv[1:]:
    check(path)
