#!/usr/bin/env python3
"""Looks for street surfaces that float over the race, or stick out of it, in tracks made by make_real_city.py.
Usage: check_real_city.py track.json [more.json ...]"""
import json, sys
import numpy as np
from scipy.spatial import cKDTree

for name in sys.argv[1:]:
    d = json.load(open(name))
    P = np.array(d["points"], float)
    Q = np.vstack([P, P[:1]])
    fine, dist, run = [], [], 0.0
    for a, b in zip(Q, Q[1:]):
        long = np.hypot(b[0] - a[0], b[2] - a[2])
        for t in np.arange(0, 1, 0.1):
            fine.append(a + (b - a) * t); dist.append(run + long * t)
        run += long
    fine, dist = np.array(fine), np.array(dist)
    tree = cKDTree(fine[:, [0, 2]])
    half = d["real"]["arch"] - 0.4
    found, worst = {}, 0.0
    for m in d["real"]["mesh"]:
        if m[0] > 2:
            continue
        t = np.array(m[1:]).reshape(-1, 3, 3)
        # Points spread over each triangle, so long ones count too.
        for u in np.linspace(0, 1, 7):
            for v in np.linspace(0, 1 - u, max(int(7 * (1 - u)), 1)):
                p = t[:, 0] + (t[:, 1] - t[:, 0]) * u + (t[:, 2] - t[:, 0]) * v
                far, i = tree.query(p[:, [0, 2]])
                off = p[:, 1] - fine[i, 1]
                for k in np.nonzero((far < half - 0.5) & (np.abs(off) > 0.45))[0]:
                    at = int(dist[i[k]] // 10 * 10)
                    if abs(off[k]) > abs(found.get(at, 0)):
                        found[at] = round(float(off[k]), 2)
    print(name.split("/")[-1], "surfaces off the race's height:", len(found), dict(sorted(found.items())))
