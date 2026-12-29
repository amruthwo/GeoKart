extends SceneTree
## Looks for scenery where karts drive: sea over the road, ground poking through it, hillsides, streets,
## buildings and trees inside tunnels. Usage: -- [track ids], or nothing for every track.

const HIGH := 6.0   ## how much room there must be in a tunnel
const CLEAR := 4.2  ## and under streets

var failures := 0
var _hidden := PackedByteArray()


func _initialize() -> void:
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty():
		for f in DirAccess.get_files_at("res://tracks"):
			if f.ends_with(".json") and f != "test_loop.json":
				ids.append(f.get_basename())
	for id in ids:
		_check(id)
	print("AUDIT ", "OK" if failures == 0 else "%d tracks with problems" % failures, " of ", ids.size())
	quit(mini(failures, 1))


func _check(id: String) -> void:
	var track := Track.load_file("res://tracks/%s.json" % id)
	var city := track.city
	var wide := track.half_width + track.verge
	var tunnels := []
	for s: Array in city.get("spans", []):
		if int(s[2]) > RoadNet.TUNNEL:
			tunnels.append([s[0] * track.length, s[1] * track.length])
	var dug := Ground.dug(track) if not tunnels.is_empty() and city.has("ground") else {}
	_hidden = Ground.in_tunnel(track)
	var found := {}
	var note := func(kind: String, at: float, much: float) -> void:
		var f: Array = found.get(kind, [0, 0.0, at])
		found[kind] = [f[0] + 1, maxf(f[1], much), at if much > f[1] else f[2]]
	var dist := 0.0
	while dist < track.length:
		var inside := tunnels.any(func(t: Array) -> bool: return dist >= t[0] and dist <= t[1])
		for k in range(-4, 5):
			var p := track.surface_at(dist, wide * k / 4.0)
			if city.has("sea") and float(city["sea"]) > p.y - 0.3:
				note.call("sea", dist, float(city["sea"]) - p.y)
			if inside and dug.has(Ground._cell(city["ground"], p.x, p.z)):
				continue
			var h := Ground.height(city["ground"], p.x, p.z) if city.has("ground") else -INF
			if h > p.y - 0.02 and h < p.y + HIGH:
				note.call("ground in tunnel" if inside else "ground", dist, h - p.y)
			elif h >= p.y + HIGH and not inside:
				note.call("ground overhead", dist, h - p.y)
		dist += 2.0
	_check_water(track, note)
	_check_spans(track, note)
	# What's left of the hills around tunnels: no corner or middle of any piece may be inside.
	if not dug.is_empty():
		var hidden := Ground.in_tunnel(track)
		var spots := Ground.carve(track, dug, PackedColorArray())[0]
		for t in spots.size() / 3:
			for p: Vector3 in [spots[t * 3], spots[t * 3 + 1], spots[t * 3 + 2], (spots[t * 3] + spots[t * 3 + 1] + spots[t * 3 + 2]) / 3.0]:
				for i in track._in_square(Vector2(p.x, p.z)):
					var off := p - track.centers[i]
					var side := off.dot(track.rights[i])
					if hidden[i] and absf(side) < wide - 0.3 and Vector2(off.x, off.z).length_squared() - side * side < 1.0 and off.y - track.banks[i] * side > 0.15 and off.y - track.banks[i] * side < HIGH:
						note.call("hill in tunnel", track.dists[i], off.y)
						break
	for n in city.get("streets", []).size():
		var s: Array = city["streets"][n]
		for j in range(2, s.size() - 5, 3):
			var a := Vector3(s[j], s[j + 1], s[j + 2])
			var b := Vector3(s[j + 3], s[j + 4], s[j + 5])
			for t in 4:
				if _solid(track, note, "street", a.lerp(b, t / 4.0), 0.0, 0.15) and OS.has_environment("DROP"):
					print("DROP %s street %d %d" % [id, n, (j - 2) / 3])
	for which in city.get("buildings", []).size():
		var b: Dictionary = city["buildings"][which]
		var n: int = b["p"].size() / 2
		for i in n:
			var a := Vector2(b["p"][i * 2], b["p"][i * 2 + 1])
			var c := Vector2(b["p"][(i + 1) % n * 2], b["p"][(i + 1) % n * 2 + 1])
			for t in ceili(a.distance_to(c) / 4.0):
				var q := a.lerp(c, t * 4.0 / a.distance_to(c))
				if _solid(track, note, "building", Vector3(q.x, b["y"], q.y), b["h"], 0.3) and OS.has_environment("DROP"):
					print("DROP %s building %d 0" % [id, which])
	for t: Array in city.get("trees", []):
		_solid(track, note, "tree", Vector3(t[0], t[1], t[2]), 4.0, 0.3)
	if found.is_empty():
		return
	failures += 1
	for kind: String in found:
		print("%-15s %-17s %4d spots, worst %5.1f m at %.3f" % [id, kind, found[kind][0], found[kind][1], found[kind][2] / track.length])


## Rivers, lakes and sea beside the road must lie below it, or they look like cliffs.
func _check_water(track: Track, note: Callable) -> void:
	var g: Dictionary = track.city.get("ground", {})
	if g.is_empty() or not g.has("g"):
		return
	var cols := int(g["cols"])
	var h: Array = g["h"]
	for i in h.size():
		if int(g["g"][i]) != 2:
			continue
		var at := Vector3(g["x"] + i % cols * g["cell"], 0, g["z"] + i / cols * g["cell"])
		var best := 80.0 * 80.0
		var close := -1
		for k in range(0, track.size(), 4):
			var d := Vector2(track.centers[k].x - at.x, track.centers[k].z - at.z).length_squared()
			if d < best:
				best = d
				close = k
		if close >= 0 and not _hidden[close] and h[i] > track.centers[close].y + 2.0:   # ponds can lie a little higher
			note.call("water above road", track.dists[close], h[i] - track.centers[close].y)


## A tunnel that starts where a bridge ends is nearly always a mix-up of levels in the map.
func _check_spans(track: Track, note: Callable) -> void:
	for a: Array in track.city.get("spans", []):
		for b: Array in track.city.get("spans", []):
			var gap := (float(b[0]) - float(a[1])) * track.length
			if gap >= 0.0 and gap < 12.0 and RoadNet.is_tunnel(int(a[2])) != RoadNet.is_tunnel(int(b[2])):
				note.call("bridge at tunnel", a[1] * track.length, gap)


## Something from "at" up to "tall" higher, checked against every piece of road beside it.
func _solid(track: Track, note: Callable, kind: String, at: Vector3, tall: float, slack: float) -> bool:
	for i in track._in_square(Vector2(at.x, at.z)):
		var c := track.centers[i]
		var off := Vector2(at.x - c.x, at.z - c.z)
		var right := Vector2(track.rights[i].x, track.rights[i].z)
		if absf(off.dot(right)) > track.half_width + track.verge - 0.5 or absf(off.dot(Vector2(-right.y, right.x))) > Track.SPACING:
			continue
		if at.y + tall > c.y + slack and at.y < c.y + (Ground.TALL + 1.0 if _hidden[i] else CLEAR):
			note.call(kind, track.dists[i], at.y + tall - c.y)
			return true
	return false
