class_name Details
extends RefCounted
## The small things that fill in a custom track: hedges, benches, poles and wires, grass, flowers, passers-by.
## They are worked out when a track opens, so tracks made earlier get them too, and nothing here can be hit.

const CELL := 4.0
## Showpieces stay special: at least this many meters between two of a kind.
const RARE := {"geyser": 260.0, "arch": 110.0, "windmill": 120.0}

var spots := {}                          ## kind: Array[Transform3D]
var walkers: Array[Transform3D] = []
var wires: Array[Transform3D] = []
var _track: Track
var _kit := {}
var _busy := {}
var _ground := {}
var _rng := RandomNumberGenerator.new()
var _zones := PackedByteArray()          ## land use, on tracks new enough to have it
var _towns := {}                         ## 40 m squares with buildings in them


static func make(track: Track, kit: Dictionary) -> Details:
	var d := Details.new()
	d._track = track
	d._kit = kit
	d._ground = track.city["ground"]
	d._rng.seed = hash(track.name)
	d._zones = Marshalls.base64_to_raw(d._ground.get("u", ""))
	d._block()
	d._line_road()
	d._run_wires()
	d._mark_junctions()
	d._farm()
	d._grow()
	return d


func _key(at: Vector2) -> Vector2i:
	return Vector2i((at / CELL).floor())


func _fill(at: Vector2, radius: float) -> void:
	var k := ceili(radius / CELL)
	var c := _key(at)
	for x in range(-k, k + 1):
		for y in range(-k, k + 1):
			if Vector2(x, y).length() * CELL <= radius + 1.5:
				_busy[c + Vector2i(x, y)] = true


## Notes where buildings, streets, trees, signs and models already are.
func _block() -> void:
	var city := _track.city
	for b: Dictionary in city.get("buildings", []):
		var p: Array = b["p"]
		var shape := PackedVector2Array()
		var low := Vector2(INF, INF)
		var high := -low
		for i in range(0, p.size(), 2):
			shape.append(Vector2(p[i], p[i + 1]))
			low = low.min(shape[-1])
			high = high.max(shape[-1])
		for i in shape.size():
			var a := shape[i]
			var c := shape[(i + 1) % shape.size()]
			var steps := maxi(int(a.distance_to(c) / 2.5), 1)
			for k in steps:
				_busy[_key(a.lerp(c, float(k) / steps))] = true
		_towns[Vector2i(((low + high) / 80.0).floor())] = true
		if (high - low).length() < 160.0:
			var x := low.x + 2.0
			while x < high.x:
				var y := low.y + 2.0
				while y < high.y:
					if Geometry2D.is_point_in_polygon(Vector2(x, y), shape):
						_busy[_key(Vector2(x, y))] = true
					y += CELL
				x += CELL
	for s: Array in city.get("streets", []):
		for i in range(2, s.size() - 5, 3):
			var a := Vector2(s[i], s[i + 2])
			var c := Vector2(s[i + 3], s[i + 5])
			var steps := maxi(int(a.distance_to(c) / 3.0), 1)
			for k in steps + 1:
				_fill(a.lerp(c, float(k) / steps), s[0] / 2.0)
	for t: Array in city.get("trees", []):
		_busy[_key(Vector2(t[0], t[1]))] = true
	for p: Array in city.get("props", []):
		_fill(Vector2(p[1], p[3]), maxf(p[5], 1.0) if p[0] != "bunting" else 0.0)
	for s: Dictionary in city.get("signs", []):
		if s.get("style", "") == "gantry":
			for way: float in [-1.0, 1.0]:
				_fill(_beside(s["at"] * _track.length, way, 0.7), 1.0)
			continue
		_fill(_beside(s["at"] * _track.length, s["side"], 1.2 + s["wide"] * 0.45), s["wide"] / 2.0)


## Whether there are no buildings around.
func _lonely(at: Vector2) -> bool:
	var c := Vector2i((at / 40.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			if _towns.has(c + Vector2i(x, y)):
				return false
	return true


func height(at: Vector2) -> float:
	var g := Vector2((at.x - _ground["x"]) / _ground["cell"], (at.y - _ground["z"]) / _ground["cell"])
	var cols := int(_ground["cols"])
	var h: Array = _ground["h"]
	var c := Vector2i(g.floor()).clamp(Vector2i.ZERO, Vector2i(cols - 2, h.size() / cols - 2))
	var f := (g - Vector2(c)).clamp(Vector2.ZERO, Vector2.ONE)
	var id := c.y * cols + c.x
	return lerpf(lerpf(h[id], h[id + 1], f.x), lerpf(h[id + cols], h[id + cols + 1], f.x), f.y)


func cover(at: Vector2) -> int:
	var cols := int(_ground["cols"])
	var c := roundi((at.x - _ground["x"]) / _ground["cell"])
	var r := roundi((at.y - _ground["z"]) / _ground["cell"])
	var g: Array = _ground["g"]
	if c < 0 or r < 0 or c >= cols or r * cols + c >= g.size():
		return 3
	return int(g[r * cols + c])


## What the land is used for here. Unknown on tracks made before that was looked up.
func _zone(at: Vector2) -> int:
	if _zones.is_empty():
		return TrackMaker.Zone.UNKNOWN
	var c := roundi((at.x - _ground["x"]) / _ground["cell"])
	var id := roundi((at.y - _ground["z"]) / _ground["cell"]) * int(_ground["cols"]) + c
	return _zones[id] if c >= 0 and c < int(_ground["cols"]) and id >= 0 and id < _zones.size() else TrackMaker.Zone.UNKNOWN


func _beside(dist: float, side: float, out: float) -> Vector2:
	var at := _track.point_at(dist) + _track.right_at(dist) * side * (_track.half_width + _track.verge + out)
	return Vector2(at.x, at.z)


## Whether the race is on a bridge or in a tunnel here.
func _spanned(dist: float) -> bool:
	for s: Array in _track.city.get("spans", []):
		if dist > s[0] * _track.length - 8.0 and dist < s[1] * _track.length + 8.0:
			return true
	return false


func _clear_of_road(at: Vector2, room: float) -> bool:
	var reach := _track.half_width + _track.verge + room
	return not _track.passes(at, reach)


func _put(kind: String, at: Vector2, turn: float, sink := 0.1, size := 1.0) -> void:
	if not spots.has(kind):
		spots[kind] = [] as Array[Transform3D]
	spots[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(at.x, height(at) - sink, at.y)))
	_busy[_key(at)] = true


func _pick(from: Array) -> String:
	return from[_rng.randi() % from.size()]


## Both sides of the road, from the curb outward.
func _line_road() -> void:
	var city_bits := ["planter", "bench", "bin", "bollards", "planter", "flock", "hedge", "streetsign"]
	var green_bits := ["bush", "rock", "wildflowers", "bush", "hedge", "tuft", "bench"]
	var things: Array = _kit["things"]
	for side: float in [-1.0, 1.0]:
		var dist := 6.0
		var hedge := 0
		var n := 0
		while dist < _track.length - 6.0:
			dist += 4.1
			n += 1
			if _spanned(dist):
				continue
			var way := _track.right_at(dist) * -side
			var turn := atan2(way.x, way.z)
			var near := _beside(dist, side, 1.0)
			var road := _track.point_at(dist).y
			var bend := _track.right_at(dist - 9.0).signed_angle_to(_track.right_at(dist + 9.0), Vector3.UP)
			var flat := absf(height(near) - road) < 2.2
			var free := flat and not _busy.has(_key(near)) and cover(near) < 2 and _clear_of_road(near, 0.4)
			if free and absf(bend) > 0.3 and signf(bend) == side:
				_put("tires", near, turn, 0.1)   # outside of a sharp corner
				continue
			if free and hedge > 0:
				hedge -= 1
				_put("hedge", near, turn, 0.1)
			elif free and n % 3 == 0:
				var kind := _pick(green_bits if cover(near) == 1 or _lonely(near) else city_bits)
				_put(kind, near, turn, 0.1)
				if kind == "hedge":
					hedge = 2 + _rng.randi() % 4
			# A second row, with what this part of the world is known for.
			if n % 4 == 1:
				var back := _beside(dist, side, _rng.randf_range(3.6, 5.5))
				if absf(height(back) - road) < 3.0 and not _busy.has(_key(back)) and cover(back) < 2 and _clear_of_road(back, 2.6):
					# Benches and stalls belong in town. Out here, only the wild parks have their own things.
					var quiet := not _zones.is_empty() and not _kit.has("wild") and _lonely(back)
					if not quiet and _rng.randf() < 0.42:
						_put(_pick(things), back, turn + _rng.randf_range(-0.3, 0.3), 0.08)
						_fill(back, 2.0)
					elif cover(back) == 1 or _lonely(back):
						_put(_pick(["bush", "rock", "wildflowers"]), back, _rng.randf() * TAU, 0.1, _rng.randf_range(0.8, 1.3))
					else:
						for k in 1 + _rng.randi() % 3:
							var spot := back + Vector2(_rng.randf_range(-1.3, 1.3), _rng.randf_range(-1.3, 1.3))
							walkers.append(Transform3D(Basis(Vector3.UP, turn + _rng.randf_range(-1.5, 1.5)), Vector3(spot.x, height(spot), spot.y)))
						_busy[_key(back)] = true


## Poles along one side, with wires that sag between them.
func _run_wires() -> void:
	var last := Transform3D()
	var had := false
	var dist := 20.0
	while dist < _track.length - 20.0:
		var at := _beside(dist, 1.0, 2.4)
		var ok := not _spanned(dist) and not _busy.has(_key(at)) and cover(at) < 2 and absf(height(at) - _track.point_at(dist).y) < 3.0 and _clear_of_road(at, 1.2)
		if ok:
			var way := _track.right_at(dist)
			var now := Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), Vector3(at.x, height(at), at.y))
			_put("pole", at, atan2(-way.z, way.x), 0.0)
			if had and last.origin.distance_to(now.origin) < 60.0:
				for x: float in [-1.15, 0.0, 1.15]:
					var a := last * Vector3(x, 8.75, 0)
					var b := now * Vector3(x, 8.75, 0)
					var before := a
					for k in range(1, 6):
						var t := k / 5.0
						var next := a.lerp(b, t) - Vector3.UP * 4.4 * t * (1.0 - t)
						wires.append(Transform3D(Basis.looking_at(next - before, Vector3.UP).scaled_local(Vector3(0.05, 0.05, before.distance_to(next))), (before + next) / 2.0))
						before = next
			last = now
		had = ok
		dist += 38.0


## Traffic lights where side streets meet the race.
func _mark_junctions() -> void:
	var count := 0
	for s: Array in _track.city.get("streets", []):
		if int(s[1]) != 0 or s[0] < 5.0 or count > 60:
			continue
		for i: int in [2, s.size() - 3]:
			var end := Vector3(s[i], s[i + 1], s[i + 2])
			if not _track.passes(Vector2(end.x, end.z), 40.0):
				continue
			var hit := _track.locate(end)
			if absf(hit.lateral) > _track.half_width + _track.verge + 9.0 or _spanned(hit.dist):
				continue
			var side := signf(hit.lateral) if hit.lateral != 0.0 else 1.0
			var at := _beside(hit.dist - 7.0, side, 0.7)
			if spots.get("traffic", []).any(func(t: Transform3D) -> bool: return t.origin.distance_to(Vector3(at.x, t.origin.y, at.y)) < 18.0) or not _clear_of_road(at, 0.3):
				continue
			var way := -_track.right_at(hit.dist).cross(Vector3.UP)
			_put("traffic", at, atan2(way.x, way.z), 0.1)
			count += 1


## Fields, barns and animals wherever there's open country beside the road.
func _farm() -> void:
	var fields: Array = _kit.get("fields", Region.FIELDS)
	var big := ["butte", "arch", "barn", "redbarn", "farmhouse", "corn", "tea", "lavender", "paddy", "vineyard"]
	var same := ""
	for lane: float in [-1.0, 1.0, -2.0, 2.0, -3.0, 3.0]:
		var side := signf(lane)
		var dist := 25.0 + 6.0 * absf(lane)
		same = ""
		while dist < _track.length - 15.0:
			dist += 15.0
			if _spanned(dist):
				continue
			if same == "" or _rng.randf() < 0.65:
				same = _pick(fields)
			if RARE.has(same):
				var here := _track.point_at(dist)
				if spots.get(same, []).any(func(t: Transform3D) -> bool: return t.origin.distance_to(here) < RARE[same]):
					same = _pick(fields.filter(func(kind: String) -> bool: return not RARE.has(kind)))
			# No crops in the woods, or in the middle of a city park.
			if _zone(_beside(dist, side, 8.0)) in [TrackMaker.Zone.WOODS, TrackMaker.Zone.OPEN] and not _kit.has("wild"):
				continue
			var out := 9.5 if same in big else 5.0
			var at := _beside(dist, side, out + _rng.randf_range(0.0, 1.5) + (absf(lane) - 1.0) * 17.0)
			if not _clear_of_road(at, out - 1.0) or cover(at) > 1 or not (_lonely(at) or (cover(at) == 1 and lane * side < 2.0)):
				continue
			var open := true
			for k in 8:
				var spot := at + Vector2.from_angle(k * TAU / 8.0) * (7.0 if same in big else 3.5)
				open = open and not _busy.has(_key(spot)) and cover(spot) < 2 and absf(height(spot) - height(at)) < (1.3 if same in big else 2.0)
			if not open:
				continue
			var way := _track.right_at(dist) * -side
			_put(same, at, atan2(way.x, way.z), 0.25)
			_fill(at, 7.0 if same in big else 4.0)
			if same == "barn" and _rng.randf() < 0.6:
				_put("silo", at + Vector2(way.z, -way.x) * 7.0, 0.0, 0.3)


## Grass, flowers, bushes and rocks over the green parts.
func _grow() -> void:
	for i in range(0, _track.size(), 2):
		var c := Vector2(_track.centers[i].x, _track.centers[i].z)
		for k in 5:
			var at := c + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(12.0, 48.0)
			if _busy.has(_key(at)) or (cover(at) != 1 and not (cover(at) == 0 and _lonely(at))) or not _clear_of_road(at, 0.8):
				continue
			var roll := _rng.randf()
			_put("tuft" if roll < 0.55 else ("wildflowers" if roll < 0.75 else ("bush" if roll < 0.92 else "rock")), at, _rng.randf() * TAU, 0.1, _rng.randf_range(0.8, 1.7))
