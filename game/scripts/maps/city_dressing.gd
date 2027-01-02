class_name CityDressing
extends CityEdges
## What makes it look lived in: paint, signals, neon signs, trees, and things on the street.


## Signs of well-known addresses, behind the sidewalk on the nearest free spot along the race.
func _light_up(_n: int) -> void:
	const REACH := 260.0
	const LARGER := 1.5      # the houses are as large as life here
	for mark: Array in place.get("neon", []):
		var plain := {"pylon": 5.4, "welcome": 15.0}.get(mark[1], maxf(String(mark[0]).length() * 0.95, 8.0)) as float
		var wide := plain * LARGER
		var best := []
		var least := REACH
		for i in _path.size() - 1:
			var s := _run[i]
			var far := _path[i].distance_to(mark[2])
			if far >= least or s < 60.0 or s > _run[-1] - 60.0 or _neon.any(func(o: Dictionary) -> bool: return absf(float(o["at"]) * _run[-1] - s) < 30.0):
				continue
			var right := (_path[i + 1] - _path[i]).normalized().orthogonal() * -1.0
			var own := signf(right.dot(mark[2] - _path[i]))
			for side: float in [own, -own]:
				# On its own side of the street if there's any room at all.
				var cost := far + (0.0 if side == own else 60.0)
				var out_by := (_route[0][0] as Chain).row + 1.5
				while out_by < 34.0 and cost < least:
					var at := _path[i] + right * side * (out_by + wide * 0.5)
					if _room_for_sign(at, right, wide):
						best = [s, side, out_by + wide * 0.5, at]
						least = cost
						break
					out_by += 2.5
					cost += 2.0
		if best.is_empty():
			continue
		_neon.append({"text": mark[0], "color": _neon.size() % 5, "style": mark[1], "at": _r(best[0] / _run[-1], 0.00001), "side": best[1], "wide": _r(plain), "size": LARGER, "out": _r(best[2]), "y": _r(ground.ground(best[3]))})
		# Trees and houses added later keep away.
		var ring := CityGround._square(Rect2(best[3], Vector2.ZERO).grow(wide * 0.5))
		_solid.put(Rect2(best[3], Vector2.ZERO).grow(wide * 0.5 + 4.0), ring)


## Whether all of a sign, turned toward the traffic, stands clear of streets, houses and water.
func _room_for_sign(at: Vector2, right: Vector2, wide: float) -> bool:
	for way: Vector2 in [Vector2.ZERO, right, -right, right.orthogonal(), -right.orthogonal()]:
		var p := at + way * wide * 0.45
		if _to_streets(p).y < 0.6 or not _free(p, 0.6) or ground.wet(p) or _drivable(p):
			return false
	return true


## A line on a street, from one spot to another along it.
func _stroke(tint: int, wide: float, c: Chain, s: float, off: float, t: float, off2: float) -> void:
	var at := PackedFloat32Array([s])
	var some := c.stops.duplicate()
	if t < s:
		some.reverse()
	for v in some:
		if v > minf(s, t) + 0.05 and v < maxf(s, t) - 0.05:
			at.append(v)
	at.append(t)
	if absf(t - s) < 0.01 and absf(off2 - off) > 3.0 and (s < c.level.x or s > c.long - c.level.y):
		# Across a crossing the surface isn't always even, so long stripes follow it in pieces.
		var many := ceili(absf(off2 - off) / 2.5)
		for k in many:
			_stroke(tint, wide, c, s, lerpf(off, off2, float(k) / many), t, lerpf(off, off2, (k + 1.0) / many))
		return
	if not c.race or c.level.x + c.level.y > 0.0:
		# Near its ends a side street may run over the race, so there its paint is laid in short pieces.
		var fine := PackedFloat32Array([at[0]])
		for i in at.size() - 1:
			var many := ceili(absf(at[i + 1] - at[i]) / 3.0) if minf(at[i], at[i + 1]) < c.level.x + 9.0 or maxf(at[i], at[i + 1]) > c.long - c.level.y - 9.0 else 1
			for k in many:
				fine.append(lerpf(at[i], at[i + 1], (k + 1.0) / many))
		at = fine
	for i in at.size() - 1:
		var fa := 0.0
		var fb := 1.0
		if absf(t - s) >= 0.01:
			fa = (at[i] - s) / (t - s)
			fb = (at[i + 1] - s) / (t - s)
		var p := c.at(at[i]) + c.side(at[i]) * lerpf(off, off2, fa)
		var q := c.at(at[i + 1]) + c.side(at[i + 1]) * lerpf(off, off2, fb)
		if c.race:
			_paint.append([tint, wide, _r(p.x), _r(_paint_height(c, at[i], p)), _r(p.y), _r(q.x), _r(_paint_height(c, at[i + 1], q)), _r(q.y)])
		elif not ground.on_race(p, 0.3) and not ground.on_race(q, 0.3) and not ground.on_race((p + q) / 2.0, 0.3):
			_paint.append([tint, wide, _r(p.x), _r(_paint_height(c, at[i], p)), _r(p.y), _r(q.x), _r(_paint_height(c, at[i + 1], q)), _r(q.y)])


## Within a crossing the surface is shared with other streets. Past it, a street's paint is on the street itself.
func _paint_height(c: Chain, s: float, p: Vector2) -> float:
	return ground.ground(p) if s < c.level.x or s > c.long - c.level.y else c.rise(s) + c.tilt(s) * c.side(s).dot(p - c.at(s))


func _paint_street(i: int) -> void:
	const MERGE := 22.0
	var c := _chains[i]
	if c.half < 3.4 or c.look == CityGround.DIRT:
		return
	var rules := _road_rules()
	var keep := -1.0 if rules["left"] else 1.0
	var ends := PackedFloat32Array()
	for e in 2:
		var s := c.paint[e]
		var many := (_at[c.a if e == 0 else c.b] as Array).size()
		var way := 1.0 if e == 0 else -1.0
		var from := 0.0 if e == 0 else c.long
		# A crosswalk partly on the race, where a street joins at a sharp angle, is left out.
		var clear := c.race or not [0.0, 2.0, 4.4].any(func(on: float) -> bool: return [-c.half, 0.0, c.half].any(
				func(off: float) -> bool: return ground.on_race(c.at(from + way * (s + on)) + c.side(from + way * (s + on)) * off, 0.3)))
		# Nobody paints crosswalks out of town, nor across a freeway.
		if c.look == CityGround.FREEWAY:
			# Ramps join a freeway over a long way, and its lanes go on past them.
			ends.append(0.0)
		elif c.race and s > MERGE:
			# So do lanes that branch off before a crossing.
			ends.append(MERGE)
		elif _in_country(_spot[c.a if e == 0 else c.b]):
			ends.append(s)
		elif many > 2 and s + 7.0 < c.long / 2.0 and clear:
			var bars := int(c.half * 2.0 / 1.3)
			if rules["cross"] == "zebra":
				for k in bars:
					var off := -c.half + 0.65 + k * (c.half * 2.0 - 1.3) / maxi(bars - 1, 1)
					_stroke(0, 0.55, c, from + way * (s + 0.5), off, from + way * (s + 3.1), off)
			else:
				for at: float in [s + 0.6, s + 3.0]:
					if rules["cross"] == "lines":
						_stroke(0, 0.16, c, from + way * at, 0.2 - c.half, from + way * at, c.half - 0.2)
						continue
					for k in bars:
						var off := -c.half + 0.65 + k * (c.half * 2.0 - 1.3) / maxi(bars - 1, 1)
						_stroke(0, 0.24, c, from + way * at, off - 0.12, from + way * at, off + 0.12)
			# Whoever comes toward the crossing keeps to their side and stops here.
			_stroke(0, 0.5 if keep > 0.0 else 0.35, c, from + way * (s + 4.4), -way * keep * 0.3, from + way * (s + 4.4), -way * keep * (c.half - 0.3))
			if rules["diamond"] and c.half > 4.6 and s + 24.0 < c.long / 2.0:
				var mid := -way * keep * minf(c.half / 2.0, 3.0)
				for tip: Array in [[17.0, 0.0, 19.5, 0.75], [19.5, 0.75, 22.0, 0.0], [22.0, 0.0, 19.5, -0.75], [19.5, -0.75, 17.0, 0.0]]:
					_stroke(0, 0.2, c, from + way * (s + tip[0]), mid + tip[1], from + way * (s + tip[2]), mid + tip[3])
			ends.append(s + 5.2)
		else:
			ends.append(s if many > 2 else 0.0)
	var a := ends[0]
	var b := c.long - ends[1]
	if b - a < 6.0 or not _close_to_lap(c, 110.0):
		return
	if c.look == CityGround.FREEWAY:
		_paint_freeway(c, a, b)
		return
	if c.half > 4.6 and rules["solid"]:
		for off: float in [-0.17, 0.17]:
			_stroke(1, 0.13, c, a, off, b, off)
	elif c.half > 4.6:
		var q := a + 1.0
		while q < b - 1.0:
			_stroke(1, 0.15, c, q, 0.0, minf(q + 3.0, b), 0.0)
			q += 7.0
	if c.race and c.half > 4.0 and _in_country(c.at(c.long / 2.0)):
		for off: float in [0.45 - c.half, c.half - 0.45]:
			_stroke(0, 0.14, c, a, off, b, off)
	elif c.half > 6.5 and not c.apart:
		for off: float in [-c.half + 2.2, c.half - 2.2]:
			var tint := 3 if rules["bay"] == "blue" else 0
			if rules["bay"] != "ticks":
				_stroke(tint, 0.1, c, a + 3.5, off, maxf(b - 3.5, a + 3.6), off)
			var q := a + 3.5
			while q < b - 3.0:
				_stroke(tint, 0.12, c, q, off, q, signf(off) * (c.half - 0.2))
				q += 7.0
	elif rules["curb"]:
		for off: float in [0.55 - c.half, 0.3 - c.half, c.half - 0.3, c.half - 0.55]:
			_stroke(4, 0.09, c, a, off, b, off)


## Lanes all in one direction: dashes between them, and lines along both shoulders. The one on the inside is yellow
## where the map's streets have yellow lines.
func _paint_freeway(c: Chain, a: float, b: float) -> void:
	const LANE := 3.9
	var edge := c.half - 0.5
	if c.kind == "ramp":
		edge = minf(edge, 5.0)     # two lanes, with wide shoulders
	var inside := -1.0 if not _road_rules()["left"] else 1.0      # side() points to the right of whoever comes from the start
	if c.race and not _route.any(func(r: Array) -> bool: return r[0] == c and r[1]):
		inside = -inside
	_stroke(1, 0.18, c, a, edge * inside, b, edge * inside)
	# Where a ramp joins, the line beside it is dashed.
	var from := maxf(a, c.paint.x if c.race and (_at[c.a] as Array).size() > 2 else a)
	var to := minf(b, c.long - c.paint.y if c.race and (_at[c.b] as Array).size() > 2 else b)
	if from < to:
		_stroke(0, 0.18, c, from, -edge * inside, to, -edge * inside)
	var dash := a
	while dash + 1.5 < b:
		if dash < from or dash + 1.5 > to:
			_stroke(0, 0.18, c, dash, -edge * inside, dash + 1.5, -edge * inside)
		dash += 4.5
	var lanes := maxi(roundi(edge * 2.0 / LANE), 1)
	# In step along the whole road, whatever pieces it's made of.
	var q := ceilf(a / 12.0) * 12.0
	while q + 3.0 < b:
		for k in range(1, lanes):
			_stroke(0, 0.15, c, q, edge * (2.0 * k / lanes - 1.0), q + 3.0, edge * (2.0 * k / lanes - 1.0))
		q += 12.0


func _road_rules() -> Dictionary:
	if _rules.is_empty():
		_rules = Region.roads(place["region"])
	return _rules


func _close_to_lap(c: Chain, d: float) -> bool:
	if c.race:
		return true
	var many := maxi(int(c.long / 10.0), 1)
	for k in many + 1:
		if to_lap(c.at(c.long * k / many)) < d:
			return true
	return false


## Tram rails, wherever a tram runs along a street.
func _lay_rails(_n: int) -> void:
	for line: PackedVector2Array in _extra.get("trams", []):
		var track := CityGround.Street.new()
		track.set_line(line)
		var many := maxi(int(track.long / 4.0), 1)
		for off: float in [-0.72, 0.72]:
			var last := Vector2.INF
			for k in many + 1:
				var s := track.long * k / many
				var p := track.at(s) + track.side(s) * off
				var here := to_lap(p) < 120.0 and _to_streets(p).x < 0.0
				if here and last != Vector2.INF:
					_paint.append([2, 0.14, _r(last.x), _r(ground.ground(last)), _r(last.y), _r(p.x), _r(ground.ground(p)), _r(p.y)])
				last = p if here else Vector2.INF


## Arrows before turns.
func _paint_arrows(_n: int) -> void:
	for n: int in _turns:
		var t: Array = _turns[n]
		var c: Chain = _route[t[0]][0]
		var f: bool = _route[t[0]][1]
		var m := signf(t[3])
		var fwd := 1.0 if f else -1.0
		for back: float in [9.0, 20.0]:
			var s := c.paint[1 if f else 0] + 5.0 + back
			if s > c.long - 6.0:
				continue
			s = c.long - s if f else s
			# In the lane people drive in: by the curb for a turn to that side, by the middle line for the other.
			var hand := -1.0 if _road_rules()["left"] else 1.0
			var off := fwd * hand * (c.half - 2.2) * (0.72 if m == hand else 0.42)
			_stroke(0, 0.3, c, s - fwd * 2.2, off, s + fwd * 0.9, off)
			_stroke(0, 0.3, c, s + fwd * 0.76, off, s + fwd * 0.76, off + fwd * m * 0.9)
			var face: Array = [0]
			for tip: Vector2 in [Vector2(1.5, 0.85), Vector2(0.02, 0.85), Vector2(0.76, 1.9)]:
				var q := s + fwd * tip.x
				var p := c.at(q) + c.side(q) * (off + fwd * m * tip.y)
				face.append_array([_r(p.x), _r(c.rise(q)), _r(p.y)])
			_faces.append(face)


func _hang_signals(_n: int) -> void:
	for r: Array in _route:
		var c: Chain = r[0]
		var n := c.b if r[1] else c.a
		var wide: Chain = null
		for o: Chain in _at[n]:
			if o.name != "" and o.name != c.name and o.row > 7.0 and (wide == null or o.row > wide.row):
				wide = o
		if wide == null or (_at[n] as Array).size() < 3 or c.look == CityGround.FREEWAY or _in_country(_spot[n]):
			continue
		var line := _ordered(r)
		var u := (line[-1] - line[-2]).normalized()
		var right := Vector2(-u.y, u.x) * (-1.0 if _road_rules()["left"] else 1.0)     # the side people drive on
		var want: Vector2 = _spot[n] + u * (wide.half + 2.0) + right * (c.half + 1.7)
		if _signals.any(func(s: Array) -> bool: return want.distance_to(Vector2(s[0], s[1])) < 25.0):
			continue
		# On a sidewalk, but out of the karts' way.
		var spot := Vector2.INF
		for ring in 17:
			for k in maxi(ring * 6, 1):
				var p := want + Vector2.from_angle(TAU * k / maxi(ring * 6, 1)) * ring * 0.5
				var d := _to_streets(p)
				if d.x > 0.7 and d.y < -0.7 and p.distance_to(_on_lap(p)) > c.half + 0.6:
					spot = p
					break
			if spot != Vector2.INF:
				break
		if spot != Vector2.INF:
			var said := wide.name.to_upper().replace("STREET", "ST").replace("AVENUE", "AVE").replace("PLACE", "PL").replace("-DORI ST", "-DORI")
			_signals.append([_r(spot.x), _r(spot.y), _r(u.x, 0.001), _r(u.y, 0.001), _r(c.half + 2.5, 0.1), said, _r(ground.ground(spot))])


func _line_street(i: int) -> void:
	var c := _chains[i]
	if c.half < 4.5 or c.apart or c.look == CityGround.DIRT or not _close_to_lap(c, 90.0):
		return
	var k := 0
	var s := c.level.x + 3.0
	while s < c.long - c.level.y - 3.0:
		var side := c.side(s)
		for m: float in [-1.0, 1.0]:
			var p := c.at(s) + side * m * (c.row - 0.55 if c.race else c.half + 0.55)
			if _in_country(p) or (ground.on_race(p, 0.4) if not c.race else _on_pavement(p, c)):
				continue     # where streets fork or turn, one's sidewalk can lie on the other
			var turn := (k + int(m > 0.0)) % 3
			if c.look == CityGround.FREEWAY and (turn != 0 or k % 2):
				continue     # only lamps, far apart
			var thing := _stop_at(p) if c.race and turn == 2 else ""
			if turn == 0:
				_lamps.append([_r(p.x), _r(p.y), _r(m * side.x, 0.001), _r(m * side.y, 0.001), _r(c.rise(s))])
			elif turn == 1 and c.row > 9.0:
				_trees.append([_r(p.x), _r(p.y), _r(c.rise(s) + 0.1), 0])
			elif c.race and (_rng.randf() < 0.35 or thing != ""):
				_props.append([thing if thing != "" else _furniture()[_rng.randi() % _furniture().size()], _r(p.x), _r(p.y), _r(atan2(-m * side.x, -m * side.y)), _r(c.rise(s))])
		k += 1
		s += 13.0
	if c.race or c.look == CityGround.FREEWAY:
		return
	s = 3.0
	while s < c.long - 3.0:
		var side := c.side(s)
		for m: float in [-1.0, 1.0]:
			var p := c.at(s) + side * m * (c.half - 1.15)
			if _rng.randf() < 0.6 and not _in_country(p) and to_lap(p) > 17.0 and not _drivable(p) and p.distance_to(_spot[c.a]) >= 15.0 and p.distance_to(_spot[c.b]) >= 15.0:
				var ahead := -m if _road_rules()["left"] else m
				_parked.append([_r(p.x), _r(p.y), _r(side.y * ahead, 0.001), _r(-side.x * ahead, 0.001), _r(c.rise(s)), _r((c.rise(s + 1.0) - c.rise(s - 1.0)) / 2.0 * ahead, 0.001)])
		s += 6.2


## A cafe table or a bus stop, if the map has one here.
func _stop_at(p: Vector2) -> String:
	if _cafes.is_empty():
		for s: Array in place.get("stops", []):
			CityGround._into(_cafes, Rect2(s[1], Vector2.ZERO), 14.0, s)
		_cafes[Vector2i.MAX] = []
	var found := ""
	var best := 13.0
	var c := Vector2i((p / 14.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for s: Array in _cafes.get(c + Vector2i(x, y), []):
				if p.distance_to(s[1]) < best:
					best = p.distance_to(s[1])
					found = s[0]
	return found


## What stands on sidewalks there.
func _furniture() -> Array:
	if _on_walks.is_empty():
		var region: String = place["region"]
		if Region.root(region) in ["america", "mountainwest", "southwest", "pacificcoast"]:
			_on_walks = ["hydrant", "mailbox", "bench", "bin", "newsbox"]
		else:
			_on_walks = ["bench", "bin", "planter", "bollards"]
			for kind: String in Region.kit(region)["things"]:
				if kind in ["phonebox", "postbox", "vending", "bikes", "simit", "kiosk", "lantern", "flowers", "pots", "scooter", "coffee", "gelato", "chestnut"] and kind not in _on_walks:
					_on_walks.append(kind)
	return _on_walks


## Whether a spot beside one of the race's streets is on the pavement of another.
func _on_pavement(p: Vector2, own: Chain) -> bool:
	for r: Array in _route:
		var c: Chain = r[0]
		if c != own and c.at(c.project(p)).distance_to(p) < c.row - 1.2:
			return true
	return false


func _plant(_n: int) -> void:
	_find_views()
	for p: Vector2 in _extra.get("trees", []):
		if to_lap(p) < 200.0 and _to_streets(p).x > 0.0 and not _drivable(p) and not ground.wet(p) and not _by_sight(p) and (_rocks.is_empty() or _free(p, 0.0)):
			_trees.append([_r(p.x), _r(p.y), _r(ground.ground(p)), 0])
	for ring in ground.parks:
		var box := Rect2(ring[0], Vector2.ZERO)
		for p in ring:
			box = box.expand(p)
		for k in int(_area(ring) / 260.0 * box.get_area() / maxf(_area(ring), 1.0)):
			var p := box.position + Vector2(_rng.randf(), _rng.randf()) * box.size
			if Geometry2D.is_point_in_polygon(p, ring) and not _in_country(p) and to_lap(p) < SEEN - 15.0 and _to_streets(p).y > 2.0 and _free(p, 2.0) and not ground.wet(p) and not _by_sight(p):
				_trees.append([_r(p.x), _r(p.y), _r(ground.ground(p)), [0, 0, 1][_rng.randi() % 3]])
	# Trees in the open ground inside the blocks, or it looks like an endless parking lot.
	if place.has("yards"):
		var kinds: Array = place.get("trees", [0])
		var done := {}
		for q in _lap_dots:
			for x in range(-12, 13):
				for y in range(-12, 13):
					done[Vector2i((q / 9.5).round()) + Vector2i(x, y)] = true
		for t: Vector2i in done:
			var p := Vector2(t) * 9.5 + Vector2(_rng.randf_range(-3.5, 3.5), _rng.randf_range(-3.5, 3.5))
			if _rng.randf() < place["yards"] and not _in_country(p) and to_lap(p) < 110.0 and _to_streets(p).y > 2.5 and not ground.wet(p) and _free(p, 3.2) \
					and _monuments.all(func(m: Array) -> bool: return not m[0] in ["mosque", "grandmosque"] or Vector2(m[1], m[2]).distance_to(p) > 24.0 * m[5] * (1.0 if m[0] == "grandmosque" else 0.5)) \
					and not _by_sight(p):
				_trees.append([_r(p.x), _r(p.y), _r(ground.ground(p)), kinds[_rng.randi() % kinds.size()]])
	for c: Array in _closures:
		if c[6] or _rng.randf() < 0.3:
			var p := Vector2(c[0] + c[3] * 2.6, c[2] + c[4] * 2.6)
			var beside := Vector2(-c[4], c[3]) * 1.8
			if _to_streets(p).y < 0.0 and not [p, p + beside, p - beside].any(_drivable):
				_crowds.append([_r(p.x), _r(p.y), c[3], c[4], _r(ground.ground(p))])
