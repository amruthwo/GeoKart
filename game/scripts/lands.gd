class_name Lands
extends RefCounted
## What the land itself looks like, whoever lives there: what grows, how the ground is colored, and how roads are
## edged. Region says how people build. A track names its land in city.land.
## "greens" tint the treetops and "firs" is the share of evergreens.

const ALL := {
	"blueridge": {
		"kit": {"trees": [0, 1, 0], "fields": ["logs", "rock", "bear"]},
		"greens": [Color(0.62, 0.86, 0.5), Color(0.78, 0.95, 0.5), Color(0.5, 0.76, 0.46), Color(0.92, 1.0, 0.55), Color(0.56, 0.8, 0.58)],
		"firs": 0.16, "bloom": Color(0.86, 0.42, 0.75), "tall": 1.0,
		"floor": Color(0.2, 0.27, 0.11), "verge": [Vector3(0.09, 0.19, 0.04), Vector3(0.22, 0.34, 0.09)],
		"guard": "stone", "wood": Color(0.27, 0.24, 0.21), "rock": Color(0.27, 0.27, 0.26),
	},
}


## For everywhere else: what the climate makes of it. "most" is how thick its woods get, from 0 to 4.
const CLIMATES := {
	"temperate": {"firs": 0.2, "tall": 1.0, "most": 3, "floor": Color(0.21, 0.28, 0.11), "rock": Color(0.36, 0.34, 0.31),
		"greens": [Color(0.62, 0.86, 0.5), Color(0.78, 0.95, 0.5), Color(0.5, 0.76, 0.46), Color(0.7, 0.88, 0.45)]},
	"lush": {"firs": 0.0, "tall": 1.05, "most": 4, "floor": Color(0.12, 0.25, 0.08), "rock": Color(0.24, 0.22, 0.2),
		"greens": [Color(0.4, 0.9, 0.42), Color(0.6, 1.0, 0.4), Color(0.32, 0.78, 0.42), Color(0.78, 1.0, 0.45)]},
	"dry": {"firs": 0.25, "tall": 0.72, "most": 2, "floor": Color(0.36, 0.33, 0.17), "rock": Color(0.5, 0.45, 0.36),
		"greens": [Color(0.66, 0.74, 0.5), Color(0.78, 0.8, 0.55), Color(0.56, 0.68, 0.46)]},
	"desert": {"firs": 0.0, "tall": 0.5, "most": 1, "floor": Color(0.55, 0.45, 0.28), "rock": Color(0.52, 0.4, 0.27),
		"greens": [Color(0.8, 0.8, 0.55), Color(0.72, 0.76, 0.56)]},
	"redrock": {"firs": 0.55, "tall": 0.55, "most": 2, "floor": Color(0.5, 0.32, 0.18), "rock": Color(0.5, 0.24, 0.14),
		"greens": [Color(0.62, 0.72, 0.5), Color(0.72, 0.78, 0.52), Color(0.52, 0.66, 0.48)]},
	"savanna": {"firs": 0.0, "tall": 0.7, "most": 1, "floor": Color(0.5, 0.4, 0.17), "rock": Color(0.42, 0.28, 0.18),
		"greens": [Color(0.8, 0.8, 0.4), Color(0.7, 0.78, 0.42)]},
	"prairie": {"firs": 0.3, "tall": 0.85, "most": 2, "floor": Color(0.36, 0.35, 0.16), "rock": Color(0.44, 0.4, 0.33),
		"greens": [Color(0.72, 0.84, 0.45), Color(0.82, 0.88, 0.48), Color(0.6, 0.76, 0.45)]},
	"north": {"firs": 0.75, "tall": 0.85, "most": 3, "floor": Color(0.24, 0.27, 0.13), "rock": Color(0.29, 0.3, 0.32),
		"greens": [Color(0.65, 0.94, 0.65), Color(0.78, 1.01, 0.62), Color(0.57, 0.86, 0.65)]},
	"alpine": {"firs": 0.85, "tall": 1.05, "most": 3, "floor": Color(0.2, 0.28, 0.12), "rock": Color(0.42, 0.43, 0.45),
		"greens": [Color(0.62, 1.00, 0.70), Color(0.73, 1.08, 0.68), Color(0.54, 0.89, 0.65)]},
	"autumn": {"firs": 0.15, "tall": 1.0, "most": 3, "floor": Color(0.36, 0.24, 0.1), "rock": Color(0.32, 0.31, 0.31),
		"greens": [Color(1.7, 0.6, 0.28), Color(1.8, 0.95, 0.3), Color(1.4, 0.42, 0.25), Color(0.8, 0.9, 0.45)]},
	"volcanic": {"firs": 0.1, "tall": 0.7, "most": 2, "floor": Color(0.22, 0.26, 0.12), "rock": Color(0.13, 0.12, 0.13),
		"greens": [Color(0.6, 0.86, 0.45), Color(0.72, 0.94, 0.48)]},
	"steppe": {"firs": 0.4, "tall": 0.7, "most": 2, "floor": Color(0.38, 0.35, 0.2), "rock": Color(0.4, 0.36, 0.31),
		"greens": [Color(0.66, 0.76, 0.48), Color(0.76, 0.8, 0.5)]},
	"heath": {"firs": 0.35, "tall": 0.8, "most": 3, "floor": Color(0.27, 0.32, 0.12), "rock": Color(0.35, 0.35, 0.33),
		"greens": [Color(0.6, 0.84, 0.46), Color(0.74, 0.88, 0.45), Color(0.52, 0.74, 0.48)]},
}
const QUIET := 15.0       ## with fewer buildings than this along a kilometer, a road is out of town
const AROUND := 200.0     ## how far each way that is counted
const LEAST_OPEN := 350.0 ## a shorter gap between houses is still in town
const LEAST_TOWN := 250.0 ## and a shorter row of houses doesn't make one
const SOME := 0.2         ## with less open country than this, it's all town
const BESIDE := 45.0      ## what counts as along the road


static func of(city: Dictionary) -> Dictionary:
	if ALL.has(city.get("land", "")):
		return ALL[city["land"]]
	var climate := Region.climate(city.get("region", ""))
	var out: Dictionary = CLIMATES[climate].duplicate()
	out["bloom"] = Region.NATURE[climate][6]
	return out


## Which samples of the road are in town, judging by the buildings along it.
static func _towns(track: Track) -> PackedByteArray:
	var n := track.size()
	var homes := PackedFloat32Array()
	homes.resize(n)
	for b: Dictionary in track.city.get("buildings", []):
		var p: Array = b["p"]
		var at := Vector2(p[0], p[1])
		# Big ones stand further back and count for more.
		var size := 0.0
		for k in range(0, p.size(), 2):
			var j := (k + 2) % p.size()
			size += p[k] * p[j + 1] - p[j] * p[k + 1]
		size = absf(size) / 2.0
		var best := pow(minf(BESIDE + sqrt(size) * 0.5, 64.0), 2.0)
		var close := -1
		for i in track._in_square(at):
			var d := Vector2(track.centers[i].x, track.centers[i].z).distance_squared_to(at)
			if d < best:
				best = d
				close = i
		if close >= 0:
			homes[close] += clampf(size / 250.0, 1.0, 8.0)
	var reach := maxi(roundi(AROUND / (track.length / n)), 1)
	var out := PackedByteArray()
	out.resize(n)
	var sum := 0.0
	for k in range(-reach, reach):
		sum += homes[posmod(k, n)] if not track.open or (k >= 0 and k < n) else 0.0
	for i in n:
		if not track.open or i + reach < n:
			sum += homes[posmod(i + reach, n)]
		var seen := AROUND * 2.0 if not track.open else minf(i, reach) * track.length / n + minf(n - 1 - i, reach) * track.length / n
		out[i] = int(sum >= QUIET * maxf(seen, AROUND) / 1000.0)
		if not track.open or i - reach >= 0:
			sum -= homes[posmod(i - reach, n)]
	_drop_short(track, out, 0, LEAST_OPEN)
	_drop_short(track, out, 1, LEAST_TOWN)
	# Bridges and tunnels stay the same from one end to the other.
	for s: Array in track.city.get("spans", []):
		var on := PackedInt32Array()
		var town := 0
		for i in n:
			if track.dists[i] >= s[0] * track.length - 20.0 and track.dists[i] <= s[1] * track.length + 20.0:
				on.append(i)
				town += out[i]
		for i in on:
			out[i] = int(town * 2 > on.size())
	return out


## Turns stretches of one kind that are too short into the other kind.
static func _drop_short(track: Track, marks: PackedByteArray, kind: int, least: float) -> void:
	var n := marks.size()
	if marks.count(kind) == n or marks.count(kind) == 0:
		return
	var first := 0 if track.open else marks.find(1 - kind)
	var run := PackedInt32Array()
	for k in n + 1:
		var i := (first + k) % n
		if k < n and marks[i] == kind:
			run.append(i)
			continue
		if not run.is_empty() and run.size() * track.length / n < least:
			for j in run:
				marks[j] = 1 - kind
		run.clear()


## Roads out of town are drawn as country roads, with real woods where the map has them.
static func settle(track: Track) -> void:
	var city := track.city
	if city.get("theme", "") != "custom" or not city.has("ground") or not city["ground"].has("g"):
		return
	var town := _towns(track)
	if town.count(0) < town.size() * SOME:
		return
	city = city.duplicate()
	if town.has(1):
		city["town"] = town
	city["theme"] = "country"
	if city["ground"].has("u") and not city.has("forest"):
		_grow_woods(city)
	track.city = city


static func _grow_woods(city: Dictionary) -> void:
	var g: Dictionary = city["ground"]
	var cols := int(g["cols"])
	var cell := float(g["cell"])
	var uses: PackedByteArray = Marshalls.base64_to_raw(g["u"]) if g["u"] is String else PackedByteArray(g["u"])
	var kinds: Array = g["g"]
	var most := int(of(city)["most"])
	var woods := PackedByteArray()
	woods.resize(kinds.size())
	for id in mini(uses.size(), kinds.size()):
		if uses[id] == TrackMaker.Zone.WOODS and int(kinds[id]) != 2:
			woods[id] = most
	# Thinner at the edges.
	var cover := woods.duplicate()
	for id in range(cols + 1, woods.size() - cols - 1):
		if woods[id] > 1 and (woods[id - 1] == 0 or woods[id + 1] == 0 or woods[id - cols] == 0 or woods[id + cols] == 0):
			cover[id] = woods[id] - 1
	# None on houses or side roads.
	for b: Dictionary in city.get("buildings", []):
		var p: Array = b["p"]
		var low := Vector2(INF, INF)
		var high := -low
		for k in range(0, p.size(), 2):
			low = low.min(Vector2(p[k], p[k + 1]))
			high = high.max(Vector2(p[k], p[k + 1]))
		_clear(cover, g, (low + high) / 2.0, low.distance_to(high) / 2.0 + 7.0)
	for s: Array in city.get("streets", []):
		for k in range(2, s.size() - 5, 3):
			var a := Vector2(s[k], s[k + 2])
			var b := Vector2(s[k + 3], s[k + 5])
			var steps := maxi(ceili(a.distance_to(b) / cell), 1)
			for j in steps + 1:
				_clear(cover, g, a.lerp(b, float(j) / steps), float(s[0]) / 2.0 + 5.0)
	if cover.count(0) == cover.size():
		return
	city["forest"] = Marshalls.raw_to_base64(cover)
	# The forest takes the place of the single trees in it.
	city["trees"] = city.get("trees", []).filter(func(t: Array) -> bool:
		var id := roundi((t[2] - float(g["z"])) / cell) * cols + roundi((t[0] - float(g["x"])) / cell)
		return id < 0 or id >= woods.size() or woods[id] == 0)


static func _clear(cover: PackedByteArray, g: Dictionary, at: Vector2, room: float) -> void:
	var cols := int(g["cols"])
	var cell := float(g["cell"])
	var c := (at.x - float(g["x"])) / cell
	var r := (at.y - float(g["z"])) / cell
	var near := room / cell
	for y in range(maxi(ceili(r - near), 0), floori(r + near) + 1):
		for x in range(maxi(ceili(c - near), 0), mini(floori(c + near), cols - 1) + 1):
			if y * cols + x < cover.size() and Vector2(x - c, y - r).length() <= near:
				cover[y * cols + x] = 0
	var id := roundi(r) * cols + roundi(c)
	if id >= 0 and id < cover.size():
		cover[id] = 0
