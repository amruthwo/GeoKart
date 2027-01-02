class_name CityCountry
extends CityDressing
## What grows and stands beside roads out of town: woods where the map has them, fields with their farms, power lines,
## and the signs over freeways.

enum { OPEN, WOODS, FIELD, BARE }
const FOREST := 115.0             ## how far from the race trees grow
const MOST_TREES := 9000       ## a long route has to share them out
const MOST_BITS := 5000        ## so with grass and flowers
const CROPS: Array[String] = ["corn", "tea", "lavender", "paddy", "vineyard", "sunflowers", "cotton", "wheat", "agave", "pumpkins", "hops", "barley", "rapeseed", "orchard", "olive"]
## What people come to see in some places. They stand all over the land, not only beside the road.
const WONDERS: Array[String] = ["chimney", "hoodoo", "butte", "arch", "sequoia", "joshua"]
const SIGN_EVERY := 900.0      ## meters of freeway

var _uses := {}                ## what the land is used for, by squares


## Fills in the squares that the map's woods and fields cover, row by row.
func _read_uses(_n: int) -> void:
	if ground.wild.is_empty():
		return
	_fill_squares(_extra.get("uses", []), _uses)

func _use_at(p: Vector2) -> int:
	return _uses.get(Vector2i((p / USE_CELL).floor()), OPEN)


## Whether something this large can stand here: out of town, off the streets, on dry and fairly level ground.
func _stands(p: Vector2, room: float, rough: float) -> bool:
	if not _in_country(p) or _to_streets(p).y < room or not _free(p, room) or ground.wet(p) or _by_sight(p):
		return false
	var y := ground.ground(p)
	for k in 6:
		var q := p + Vector2.from_angle(k * TAU / 6.0) * room
		if absf(ground.ground(q) - y) > rough or ground.wet(q):
			return false
	return true


func _take(p: Vector2, room: float) -> void:
	var ring := PackedVector2Array()
	for k in 6:
		ring.append(p + Vector2.from_angle(k * TAU / 6.0) * room)
	_solid.put(Rect2(p, Vector2.ZERO).grow(room + 4.0), ring)


## A spot beside the race and the way to face it. `out` counts from the edge of the road.
func _beside_race(run: float, side: float, out: float) -> Array:
	var i := clampi(_run.bsearch(run), 1, _path.size() - 2)
	var ahead := (_path[i + 1] - _path[i - 1]).normalized()
	var right := Vector2(-ahead.y, ahead.x) * side
	return [_path[i] + right * ((_route[0][0] as Chain).row + out), atan2(-right.x, -right.y)]


## Fields of one crop, and between them barns, animals, and whatever else farms there have.
func _farm(_n: int) -> void:
	if ground.wild.is_empty():
		return
	_find_views()
	_run_poles()
	var kit := Region.kit(place["region"])
	var kinds: Array = kit.get("fields", Region.FIELDS)
	var crops := kinds.filter(func(k: String) -> bool: return k in CROPS)
	var others := kinds.filter(func(k: String) -> bool: return not k in CROPS)
	var wild: bool = kit.has("wild")
	var seen := {}
	var end := _run[-1]
	for side: float in [-1.0, 1.0]:
		var run := 20.0
		while run < end - 20.0:
			var long := _rng.randf_range(70.0, 170.0)
			var here: Vector2 = _beside_race(run + long / 2.0, side, 20.0)[0]
			var use := _use_at(here)
			if not _in_country(here) or use == BARE and not wild or use == WOODS and not wild:
				run += 30.0
				continue
			if not crops.is_empty() and _rng.randf() < (0.75 if use == FIELD else 0.2):
				var crop: String = crops[_rng.randi() % crops.size()]
				for lane in 4:
					var at := run
					while at < run + long - 8.0:
						var spot := _beside_race(at, side, 10.0 + lane * 15.0)
						if _use_at(spot[0]) in [OPEN, FIELD] and _stands(spot[0], 7.0, 1.6):
							_place_country(crop, spot[0], spot[1], 7.0)
						at += 15.0
			elif not others.is_empty():
				var from: int = _rng.randi() % others.size()
				for k in others.size():
					var kind: String = others[(from + k) % others.size()]
					var apart: float = Details.APART.get(kind, Details.USUALLY_APART)
					if seen.get(kind, []).any(func(q: Vector2) -> bool: return q.distance_to(here) < apart):
						continue
					var big := kind in Details.BIG
					var placed := false
					for m in _rng.randi_range(1, Details.GROUP.get(kind, 1)):
						var spot := _beside_race(run + 10.0 + m * (17.0 if big else 9.0), side, (11.0 if big else 7.0) + _rng.randf_range(0.0, 6.0))
						if _stands(spot[0], 7.0 if big else 3.5, 1.5):
							_place_country(kind, spot[0], spot[1] + (0.0 if big else _rng.randf_range(-0.9, 0.9)), 8.0 if big else 4.0)
							placed = true
							if kind in ["barn", "redbarn"]:
								var ahead := Vector2(cos(spot[1]), -sin(spot[1]))
								if _stands(spot[0] + ahead * 11.0, 3.0, 1.5):
									_place_country("silo", spot[0] + ahead * 11.0, 0.0, 4.0)
					if placed:
						seen.get_or_add(kind, []).append(here)
						break
			run += long + _rng.randf_range(4.0, 40.0)
	_raise_wonders(kinds.filter(func(k: String) -> bool: return k in WONDERS))


## The fairy chimneys of Cappadocia, buttes and giant trees, larger the farther away they are.
func _raise_wonders(kinds: Array) -> void:
	if kinds.is_empty():
		return
	for side: float in [-1.0, 1.0]:
		var run := 30.0
		while run < _run[-1] - 30.0:
			var kind: String = kinds[_rng.randi() % kinds.size()]
			var out := _rng.randf_range(16.0, 95.0)
			var middle: Vector2 = _beside_race(run, side, out)[0]
			for m in _rng.randi_range(1, Details.GROUP.get(kind, 1)):
				var p := middle + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, 4.5 * m)
				if to_lap(p) > out * 0.7 and _stands(p, 5.0, 3.0):
					_place_country(kind, p, _rng.randf() * TAU, 4.0, _rng.randf_range(0.9, 1.3) + out / 95.0)
			run += _rng.randf_range(45.0, 85.0) * (2.5 if kind in Details.BIG else 1.0)


func _place_country(kind: String, p: Vector2, turn: float, room: float, size := 1.0) -> void:
	_country.append([kind, _r(p.x), _r(p.y), _r(turn), _r(ground.ground(p) - 0.2), _r(size)])
	if room > 0.0:
		_take(p, room)


## A power line along one side, where no woods are in its way.
func _run_poles() -> void:
	var run := 25.0
	while run < _run[-1] - 20.0:
		var spot := _beside_race(run, 1.0, 3.6)
		var p: Vector2 = spot[0]
		if _use_at(p) != WOODS and _stands(p, 1.0, 1.5) and ground.look_at(_path[clampi(_run.bsearch(run), 0, _path.size() - 1)], _looks_known()) != CityGround.FREEWAY:
			_poles.append([_r(p.x), _r(ground.ground(p)), _r(p.y), _r(spot[1] + PI / 2.0)])
			_take(p, 1.0)
		run += 38.0


func _looks_known() -> Dictionary:
	if _seen_looks.is_empty():
		_seen_looks = ground.looks(3.0)
		_seen_looks[Vector2i.MAX] = CityGround.TOWN
	return _seen_looks


## Trees: thick in the woods, a few together in the open, none on the fields. Then grass, flowers and rocks by the road.
func _grow_country(_n: int) -> void:
	if ground.wild.is_empty():
		return
	const SIDE := 36.0
	const GAP := 6.0
	var land: Dictionary = Lands.CLIMATES[Region.climate(place["region"])]
	var thick: float = land["most"] / 3.0
	# Forests so wide that the map doesn't mention them.
	var forest := Region.kit(place["region"]).has("forest")
	var groves := FastNoiseLite.new()
	groves.frequency = 0.014
	groves.seed = 3
	var squares := {}
	for q in _lap_dots:
		var c := Vector2i((q / SIDE).floor())
		for x in range(-3, 4):
			for y in range(-3, 4):
				squares[c + Vector2i(x, y)] = true
	var grown := []
	for c: Vector2i in squares:
		if not _in_country((Vector2(c) + Vector2(0.5, 0.5)) * SIDE):
			continue
		for k in 36:
			var p := Vector2(c) * SIDE + Vector2(k % 6 + _rng.randf(), k / 6 + _rng.randf()) * GAP
			var use := _use_at(p)
			if use == FIELD or use == BARE:
				continue
			if forest and use == OPEN and groves.get_noise_2dv(p) > -0.3:
				use = WOODS
			var hope := minf(thick, 1.0) * 0.8 if use == WOODS else thick * (0.3 if groves.get_noise_2dv(p) > 0.3 else 0.012)
			if _rng.randf() > hope:
				continue
			var d := to_lap(p)
			if d > FOREST or _rng.randf() > lerpf(1.0, 0.3, smoothstep(35.0, 90.0, d)):
				continue
			if _to_streets(p).y > 2.5 and _free(p, 2.5) and not ground.wet(p) and not _by_sight(p):
				grown.append([d * _rng.randf_range(0.5, 1.5), [_r(p.x), _r(p.y), _r(ground.ground(p)), _rng.randi() % 3]])
	# When there are too many, those closest to the road stay. They hide the rest.
	if grown.size() > MOST_TREES:
		grown.sort_custom(func(one: Array, two: Array) -> bool: return one[0] < two[0])
		grown.resize(MOST_TREES)
	for t: Array in grown:
		_trees.append(t[1])
	var small: Array = ["tuft", "rock", "tuft", "rock", "bush"] if land["most"] < 2 else ["tuft", "tuft", "wildflowers", "bush", "tuft", "wildflowers", "rock"]
	var step := maxf(_run[-1] * 2.0 / MOST_BITS, 3.5)
	var run := 10.0
	while run < _run[-1] - 10.0:
		for side: float in [-1.0, 1.0]:
			var p: Vector2 = _beside_race(run, side, 1.5 + 24.0 * _rng.randf() ** 2)[0]
			if _in_country(p) and _to_streets(p).y > 0.8 and _free(p, 0.5) and not ground.wet(p):
				_place_country(small[_rng.randi() % small.size()], p, _rng.randf() * TAU, 0.0, _rng.randf_range(0.8, 1.7))
		run += step


## Signs over the freeway: which one it is, and how far it is to the street where the race leaves it.
func _sign_freeways(_n: int) -> void:
	var from := 0.0
	var i := 0
	while i < _route.size():
		var c: Chain = _route[i][0]
		if c.look != CityGround.FREEWAY:
			from += c.long
			i += 1
			continue
		var long := 0.0
		var k := i
		while k < _route.size() and (_route[k][0] as Chain).look == CityGround.FREEWAY:
			long += (_route[k][0] as Chain).long
			k += 1
		var next := ""
		for m in range(k, _route.size()):
			if (_route[m][0] as Chain).name != "":
				next = (_route[m][0] as Chain).name
				break
		var at := from + minf(200.0, long / 3.0)
		while at < from + long - 60.0:
			_hang_sign(at, from + long - at, next)
			at += SIGN_EVERY
		from += long
		i = k


func _hang_sign(run: float, left: float, next: String) -> void:
	# The path is a little shorter than the streets it follows.
	var total := 0.0
	for r: Array in _route:
		total += (r[0] as Chain).long
	var i := clampi(_run.bsearch(run * _run[-1] / total), 1, _path.size() - 2)
	var p := _path[i]
	for over in _overs:
		if over.at(over.project(p)).distance_to(p) < 30.0:
			return
	for r: Array in _route:
		if (r[0] as Chain).tunnel and (r[0] as Chain).at((r[0] as Chain).project(p)).distance_to(p) < 30.0:
			return
	var best := 25.0
	var road := []
	for one: Array in _extra.get("roads", []):
		var d := Geometry2D.get_closest_point_to_segment(p, one[0], one[1]).distance_to(p)
		if d < best:
			best = d
			road = one
	if road.is_empty():
		return
	var ahead := (_path[i + 1] - _path[i - 1]).normalized()
	var data := {"text": road[2], "motorway": true}
	if road[3] != "":
		data["ref"] = road[3]
		data["net"] = road[4]
	if next != "":
		data["next"] = next.to_upper()
		data["in"] = _r(left, 1.0)
	_gantries.append([_r(p.x), _r(ground.ground(p)), _r(p.y), _r(ahead.x, 0.001), _r(ahead.y, 0.001), _r((_route[0][0] as Chain).row + 0.9), data])
