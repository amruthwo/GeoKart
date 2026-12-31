"""Puts cities built by game/tests/build_city.gd or as custom maps (the A to B ones) into the game: put_cities.py <folder with the built files> [names]"""
import json, math, os, sys

here = os.path.dirname(os.path.abspath(__file__))
SOURCE = "Map data (c) OpenStreetMap contributors, ODbL 1.0, by OpenFreeMap and OpenMapTiles. Elevation: Terrain Tiles."
for line in open(os.path.join(here, "places", "cities.txt")):
    if line.startswith("#"):
        continue
    file, name, look, _ = line.strip().split("|")
    if sys.argv[2:] and file not in sys.argv[2:]:
        continue
    with open(os.path.join(sys.argv[1], file + ".json")) as f:
        track = json.load(f)
    p = track["points"]
    last = len(p) - int(bool(track.get("open")))
    track["length"] = round(sum(math.dist(p[i], p[(i + 1) % len(p)]) for i in range(last)))
    track["climb"] = round(sum(max(p[(i + 1) % len(p)][1] - p[i][1], 0) for i in range(last)))
    track["name"], track["open"], track["source"] = name, bool(track.get("open")), SOURCE
    for made_by_hand in ["recipe", "version"]:
        track.pop(made_by_hand, None)
    track["city"]["look"] = look
    with open(os.path.join(here, "..", "game", "tracks", file + ".json"), "w") as f:
        json.dump(track, f, separators=(",", ":"), ensure_ascii=False)
    print(file, track["length"], "m,", track["climb"], "m up,", look)
