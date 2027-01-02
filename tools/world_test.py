#!/usr/bin/env python3
"""The world test: builds 100 routes from all over the world (game/tests/world.txt) the way the game does, checks each
one, and shows what's wrong and what changed since the scores that were kept.

  tools/world_test.py                    everything, about 20 minutes
  tools/world_test.py york siena old     only these routes, or kinds of route
  tools/world_test.py --skip look        without the checks that need a screen
  tools/world_test.py --only build race  only some steps; the rest stays as it was
  tools/world_test.py --keep             afterwards, keeps the scores to compare with (game/tests/world_scores.json)

Steps: build, race (computer racers), streets (surfaces at the wrong height), look (holes), things (trees on the road).
Maps are downloaded once and kept in ~/.cache/geokart-world, so every run sees the same roads."""
import argparse, bisect, glob, json, math, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game")
HOME = os.path.expanduser("~/.cache/geokart-world")
OUT = HOME + "/out"
COPY = HOME + "/game"     # a run takes a while: the game can be worked on meanwhile
KEPT = GAME + "/tests/world_scores.json"
STEPS = ["build", "race", "streets", "look", "things"]
# What counts as a fault: [name, worse when, limit, how it reads]
LIMITS = [
    ("tight", "below", 12.0, "a turn of {} m"),
    ("steep", "above", 30.0, "a slope of {}%"),
    ("bump", "above", 25.0, "a kink of {}% in the slope"),
    ("out", "above", 0, "{} racers don't finish"),
    ("stuck", "above", 0, "racers stuck at {} spots"),
    ("walls", "above", 0, "walls hit often at {} spots"),
    ("heights", "above", 0, "street at the wrong height at {} spots"),
    ("steps", "above", 0, "side streets with a step at {} spots"),
    ("paint", "above", 0, "loose paint at {} spots"),
    ("folds", "above", 0, "folded sidewalks at {} spots"),
    ("stubs", "above", 0, "bridges that end in the air at {} spots"),
    ("holes", "above", 0, "holes in {} looks"),
    ("things", "above", 0, "{} things on the road"),
    ("broken", "above", 0, "{} broken positions"),
    ("errors", "above", 0, "{} script errors"),
]

# Worth a look, but nothing a player would notice: streets behind the barricades on a slope, paint a hand's width off,
# a gap of a few pixels in a look or two.
MINOR = {"steps", "paint", "holes"}


def serious(s, f):
    return [k for k in f if k not in MINOR or k == "holes" and s["holes"] > 2]


def routes():
    out = {}
    for line in open(GAME + "/tests/world.txt"):
        f = line.split()
        if len(f) == 4 and f[0] != "#":
            out[f[0]] = f[1]
    return out


def has_maps(name):
    maps = glob.glob(f"{HOME}/home/{name}/godot/app_userdata/*/maps/*.pbf")
    return bool(maps) and os.path.exists(f"{HOME}/home/{name}/whole")


def godot(name, script, *args, screen=False, home=None):
    env = dict(os.environ, XDG_DATA_HOME=home or f"{HOME}/home/{name}")
    cmd = ["godot", "--path", "."] + (["--resolution", "480x270"] if screen else ["--headless"]) + ["-s", f"res://tests/{script}.gd", "--", *args]
    try:
        done = subprocess.run(cmd, cwd=COPY, env=env, capture_output=True, text=True, timeout=400)
        return done.stdout + done.stderr
    except subprocess.TimeoutExpired:
        return "SCRIPT ERROR: took too long"


def shape(path):
    """Length, climb, and the worst turn, slope and kink of the race itself."""
    t = json.load(open(path))
    p = t["points"]
    run = [0.0]
    for a, b in zip(p, p[1:]):
        run.append(run[-1] + math.dist((a[0], a[2]), (b[0], b[2])))
    def at(d):
        i = min(max(bisect.bisect(run, d) - 1, 0), len(p) - 2)
        u = (d - run[i]) / max(run[i + 1] - run[i], 1e-6)
        return [p[i][k] + (p[i + 1][k] - p[i][k]) * u for k in range(3)]
    tight, steep, bump = (999.0, 0), (0.0, 0), (0.0, 0)
    for d in range(14, int(run[-1]) - 14, 4):
        a, b, c = at(d - 12), at(d), at(d + 12)
        fa, fb, fc = [(q[0], q[2]) for q in (a, b, c)]
        sides = math.dist(fa, fb) * math.dist(fb, fc) * math.dist(fa, fc)
        area = abs((fb[0] - fa[0]) * (fc[1] - fa[1]) - (fb[1] - fa[1]) * (fc[0] - fa[0])) / 2
        tight = min(tight, (sides / max(4 * area, 1e-6), d))
        one, two = (b[1] - a[1]) / 12 * 100, (c[1] - b[1]) / 12 * 100
        steep = max(steep, (abs(one), d))
        bump = max(bump, (abs(two - one), d))
    return {"length": round(run[-1]), "tight": round(tight[0], 1), "tight_at": tight[1], "steep": round(steep[0], 1), "steep_at": steep[1],
            "bump": round(bump[0], 1), "bump_at": bump[1]}


def spots(text):
    """{60: 2, 300: 5} or [60, 300], as Godot prints them."""
    return [int(n) for n in re.findall(r"(?:^|[{\[,])\s*(-?\d+)(?=\s*[:,\]])", text)]


def check(name, step):
    file = f"{OUT}/{name}.json"
    got = {"errors_" + step: 0}
    if step == "build":
        for end in (".json", ".note"):
            if os.path.exists(f"{OUT}/{name}{end}"):
                os.remove(f"{OUT}/{name}{end}")
        said = godot(name, "build_world", OUT, name)
        note = f"{OUT}/{name}.note"
        got.update(json.load(open(note)) if os.path.exists(note) else {"made": "nothing", "why": "no answer"})
        got.setdefault("why", "")
        if os.path.exists(file):
            got.update(shape(file))
            open(f"{HOME}/home/{name}/whole", "w").close()
    elif not os.path.exists(file):
        return {}
    elif step == "race":
        said = godot(name, "inspect_race", file)
        m = re.search(r"^RACE.*$", said, re.M)
        line = m.group(0) if m else ""
        more = lambda what: re.search(what, line)
        got["out"] = int(more(r"(\d+) DON'T").group(1)) if more("DON'T") else 0
        for key, words in (("stuck", "STUCK near"), ("walls", "walls near")):
            hit = more(words + r" (\{.*?\})")
            got[key + "_at"] = spots(hit.group(1)) if hit else []
            got[key] = len(got[key + "_at"])
        hit = more(r"([\d.]+) s,")
        got["lap"] = float(hit.group(1)) if hit else 0
    elif step == "streets":
        said = godot(name, "inspect_streets", file)
        for key, word in (("heights", "STREETS"), ("steps", "STEPS"), ("paint", "PAINT"), ("folds", "FOLDS"), ("stubs", "STUBS")):
            m = re.search(rf"^{word}.*?([{{\[].*)$", said, re.M)
            got[key + "_at"] = spots(m.group(1)) if m else []
            got[key] = len(got[key + "_at"])
    elif step == "look":
        said = godot(name, "inspect_view", f"{HOME}/holes", file, screen=True)
        m = re.search(r"^VIEW\s+\S+\s+(\d+) of (\d+)(.*)$", said, re.M)
        got["holes"] = int(m.group(1)) if m else 0
        got["holes_worst"] = m.group(3).strip(", ") if m else "no answer"
    else:
        said = godot(name, "inspect_things", file, screen=True)
        m = re.search(r"^THINGS\s+\S+\s+(\d+) on the road(.*)$", said, re.M)
        got["things"] = int(m.group(1)) if m else 0
        got["things_what"] = m.group(2).strip(": ") if m else ""
        m = re.search(r"(\d+) BROKEN", said)
        got["broken"] = int(m.group(1)) if m else 0
    wrong = re.findall(r"SCRIPT ERROR: (.*)", said)
    got["errors_" + step] = len(wrong)
    if wrong:
        got["error_words"] = wrong[0]
    return got


def faults(s):
    out = {}
    if s.get("made") == "nothing":
        out["nothing"] = "NOTHING BUILT: " + s.get("why", "").lower()
    elif s.get("made") == "plain" and s.get("kind") != "open":
        out["plain"] = "OLD BUILDER, " + s.get("why", "").lower()
    s = dict(s, errors=sum(v for k, v in s.items() if k.startswith("errors_")))
    for key, way, limit, words in LIMITS:
        v = s.get(key)
        if v is not None and (v < limit if way == "below" else v > limit):
            at = s.get(key + "_at")
            out[key] = words.format(v) + (" near " + ", ".join(map(str, at[:5])) if isinstance(at, list) and at else f" at {at} m" if isinstance(at, int) else "")
            if key == "errors":
                out[key] += ": " + s.get("error_words", "")
    return out


def main():
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("names", nargs="*")
    ask.add_argument("--only", nargs="+", choices=STEPS)
    ask.add_argument("--skip", nargs="+", choices=STEPS, default=[])
    ask.add_argument("--keep", action="store_true")
    ask.add_argument("--report", action="store_true", help="only show the last scores again")
    a = ask.parse_args()
    every = routes()
    names = [n for n, kind in every.items() if not a.names or n in a.names or kind in a.names]
    os.makedirs(OUT, exist_ok=True)
    if not a.report:
        subprocess.run(["rsync", "-a", "--delete", GAME + "/", COPY + "/"], check=True)
        subprocess.run(["godot", "--headless", "--path", ".", "--import"], cwd=COPY, capture_output=True)
    last = HOME + "/scores.json"
    scores = json.load(open(last)) if os.path.exists(last) else {}
    for step in [] if a.report else STEPS:
        if step in a.skip or a.only and step not in a.only:
            continue
        # Maps that aren't here yet are fetched one route at a time: the map service allows few connections.
        new = [n for n in names if step == "build" and not has_maps(n)]
        for some, at_once in ((new, 1), ([n for n in names if n not in new], 3 if step in ("look", "things") else 4)):
            with ThreadPoolExecutor(at_once) as pool:
                for name, got in zip(some, pool.map(lambda n: check(n, step), some)):
                    scores.setdefault(name, {}).update(got)
                    json.dump(scores, open(last, "w"), indent=1)     # a run that's stopped halfway isn't lost
        print(f"{step} done", file=sys.stderr, flush=True)
    kept = json.load(open(KEPT)) if os.path.exists(KEPT) else {}
    count, clean, better, worse = {}, 0, [], []
    for name in names:
        s = scores.get(name, {})
        f = faults(s)
        clean += not serious(s, f)
        for key in f:
            count[key] = count.get(key, 0) + 1
        print(f"{name:13} {every[name]:6} {s.get('made', '?'):7} {s.get('length', 0) / 1000:5.1f} km  " + ("fine" if not f else ("" if serious(s, f) else "fine, but ") + "; ".join(f.values())))
        if name in kept:
            before = faults(kept[name])
            better += [f"{name}: no longer {before[k]}" for k in before if k not in f]
            worse += [f"{name}: {f[k]}" for k in f if k not in before]
    print(f"\n{clean} of {len(names)} routes without a fault a player would notice")
    for key, n in sorted(count.items(), key=lambda c: (c[0] in MINOR, -c[1])):
        print(f"  {n:3} {key}{'  (only worth a look)' if key in MINOR else ''}")
    if kept:
        print("\nBETTER THAN KEPT\n  " + "\n  ".join(better or ["nothing"]) + "\nWORSE THAN KEPT\n  " + "\n  ".join(worse or ["nothing"]))
    if a.keep:
        kept.update({n: {k: v for k, v in scores[n].items() if k != "seconds"} for n in names if n in scores})
        with open(KEPT, "w") as file:
            file.write("{\n" + ",\n".join(json.dumps(n) + ": " + json.dumps(kept[n]) for n in every if n in kept) + "\n}\n")
        print("\nkept")
    sys.exit(bool(worse))


if __name__ == "__main__":
    main()
