class_name CityEdges
extends CityHouses
## The edge of the race: barricades across side streets, walls where nothing stands, guardrails beside drops, rock below hillsides.


func _other_level(i: int, j: int) -> bool:
	if not _levels or i >= _box_tall.size() or j >= _box_tall.size():
		return false
	var a := _box_tall[i]
	var b := _box_tall[j]
	return minf(a.x, a.y) > maxf(b.x, b.y) + 3.5 or minf(b.x, b.y) > maxf(a.x, a.y) + 3.5


func _find_edges(i: int) -> void:
	var ring := _boxes[i]
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	for e in 4:
		var left: Array[PackedVector2Array] = [PackedVector2Array([ring[e], ring[(e + 1) % 4]])]
		for j in _boxes.size():
			if j != i and not left.is_empty() and not _other_level(i, j):
				# Of two boxes that share an edge, only the first one keeps it.
				var o := _boxes[j]
				if box.intersects(Rect2(o[0], Vector2.ZERO).expand(o[1]).expand(o[2]).expand(o[3]).grow(1.0)):
					for g in Geometry2D.offset_polygon(o, 0.02 if j < i else -0.02, Geometry2D.JOIN_MITER):
						left = _cut_line(left, g)
		for g in _beyond:
			left = _cut_line(left, g)
		for g in _cut_lines:
			left = _cut_line(left, g)
		_edge_bits.append_array(left)


## Joins the bits of the race's edge, then closes what's open.
func _join_edges(_n: int) -> void:
	var starts := {}
	for i in _edge_bits.size():
		CityGround._into(starts, Rect2(_edge_bits[i][0], Vector2.ZERO).grow(0.3), 1.0, i)
	var after := PackedInt32Array()
	var led := PackedByteArray()
	after.resize(_edge_bits.size())
	after.fill(-1)
	led.resize(_edge_bits.size())
	for i in _edge_bits.size():
		var end := _edge_bits[i][-1]
		var best := 0.09
		for j: int in starts.get(Vector2i(end.floor()), []):
			if j != i and not led[j] and _edge_bits[j][0].distance_squared_to(end) < best:
				best = _edge_bits[j][0].distance_squared_to(end)
				after[i] = j
		if after[i] >= 0:
			led[after[i]] = 1
	var done := {}
	for turn in 2:      # open lines first, then rings
		for i in _edge_bits.size():
			if done.has(i) or turn == 0 and led[i]:
				continue
			var line := PackedVector2Array([_edge_bits[i][0]])
			var k := i
			while k >= 0 and not done.has(k):
				done[k] = true
				line.append(_edge_bits[k][-1])
				k = after[k]
			line = simplify(line, 0.15)
			for m in line.size() - 1:
				if line[m].distance_to(line[m + 1]) > 0.05:
					_close_edge(line[m], line[m + 1])


## Beside the race inside a tunnel, which has walls of its own.
func _by_tunnel(p: Vector2) -> bool:
	return _route.any(func(r: Array) -> bool:
		var c: Chain = r[0]
		if not c.apart:
			return false
		var s := c.project(p)
		return s > 0.5 and s < c.long - 0.5 and c.at(s).distance_to(p) < c.row + 1.5)


func _close_edge(from: Vector2, to: Vector2) -> void:
	var left: Array[PackedVector2Array] = [PackedVector2Array([from, to])]
	var out_to := (to - from).normalized()
	out_to = Vector2(out_to.y, -out_to.x)
	var box := Rect2(from, Vector2.ZERO).expand(to)
	for c: Chain in _arms.around(box):
		var arm := _band(c.line, c.row - 0.3)
		var some := left
		for line in some:
			for part in Geometry2D.intersect_polyline_with_polygon(line, arm):
				_split(part, 9.0, func(a: Vector2, b: Vector2) -> void:
					if a.distance_to(b) >= 0.8 and not _by_tunnel((a + b) / 2.0):
						_close((a + b) / 2.0, out_to, a.distance_to(b)))
		left = _cut_line(left, _band(c.line, c.row + 0.1))
	for k: int in _kept_near.around(box):
		for g in Geometry2D.offset_polygon(_kept[k], 1.6, Geometry2D.JOIN_ROUND):
			if not Geometry2D.is_polygon_clockwise(g):
				left = _cut_line(left, g)
	for line in left:
		_split(line, 6.0, func(a: Vector2, b: Vector2) -> void:
			if a.distance_to(b) > 0.7 and not _by_tunnel((a + b) / 2.0):
				_fences.append([_r(a.x), _r(ground.ground(a)), _r(a.y), _r(b.x), _r(ground.ground(b)), _r(b.y)]))


static func _cut_line(lines: Array[PackedVector2Array], by: PackedVector2Array) -> Array[PackedVector2Array]:
	var out_l: Array[PackedVector2Array] = []
	for line in lines:
		out_l.append_array(Geometry2D.clip_polyline_with_polygon(line, by))
	return out_l


static func _split(line: PackedVector2Array, longest: float, each: Callable) -> void:
	var many := maxi(ceili(line[0].distance_to(line[-1]) / longest), 1)
	for k in many:
		each.call(line[0].lerp(line[-1], float(k) / many), line[0].lerp(line[-1], float(k + 1) / many))


## Out of town, a guard rail takes the place of the wall beside a drop, and rock shows where the road cuts into a hillside.
func _dress_slopes(_n: int) -> void:
	const REACHES: Array[float] = [12.0, 9.0, 6.5]
	if not _sloping:
		return
	# The bits of wall in rows, each beginning where the last one ends.
	var starts := {}
	for i in _fences.size():
		starts[Vector2(_fences[i][0], _fences[i][2])] = i
	var led := {}
	for w: Array in _fences:
		if starts.has(Vector2(w[3], w[5])):
			led[starts[Vector2(w[3], w[5])]] = true
	var done := {}
	for first in _fences.size():
		if led.has(first) or done.has(first):
			continue
		var row: Array = []
		var i := first
		while i >= 0 and not done.has(i):
			done[i] = true
			row.append(_fences[i])
			i = starts.get(Vector2(_fences[i][3], _fences[i][5]), -1)
		var spots := PackedVector2Array([Vector2(row[0][0], row[0][2])])
		for w: Array in row:
			spots.append(Vector2(w[3], w[5]))
		var drops := PackedByteArray()
		var rocks: Array = []
		for k in spots.size():
			var way := (spots[mini(k + 1, spots.size() - 1)] - spots[maxi(k - 1, 0)]).normalized()
			var out_to := Vector2(way.y, -way.x)
			var p := spots[k]
			var foot := ground.ground(p)
			var rural := _free_around(p)
			var far := minf(ground.ground(p + out_to * 9.0), ground.ground(p + out_to * 13.0))
			drops.append(int(rural and far < foot - DROP))
			var rock: Array = []
			for reach in REACHES:
				var end := p + out_to * reach
				var top := ground.ground(end) - foot
				if top < (RISE if rural else RISE * RISE_IN_TOWN) * reach / 12.0 + 0.4:
					continue
				var clear := not ground.wet(end)
				for step: float in [0.3, 0.6, 1.0]:
					var q := p + out_to * (reach * step)
					clear = clear and _to_streets(q).y > 0.4 and _free(q, 0.8) and not _by_sight(q)
				if clear:
					rock = [p, out_to, foot, top, reach]
					break
			rocks.append(rock)
		# Rail and wall don't take turns every few meters: short gaps are closed, then short bits go.
		var run := PackedFloat32Array([0.0])
		for k in range(1, spots.size()):
			run.append(run[-1] + spots[k - 1].distance_to(spots[k]))
		for kind: int in [0, 1]:
			var from := 0
			for k in range(1, drops.size() + 1):
				if k < drops.size() and drops[k] == drops[from]:
					continue
				var inner := from > 0 and k < drops.size()
				var long := run[mini(k, drops.size() - 1)] - run[maxi(from - 1, 0)]
				if drops[from] == kind and (inner if kind == 0 else true) and long < (LEAST_WALL if kind == 0 else LEAST_RAIL):
					for m in range(from, k):
						drops[m] = 1 - kind
				from = k
		for k in row.size():
			if drops[k] and drops[k + 1]:
				_kinds_of_edge[_edge_key(row[k])] = "guards"
		var k := 0
		while k < rocks.size():
			var end := k
			while end < rocks.size() and not rocks[end].is_empty():
				end += 1
			if end - k >= 3:
				_cut_rock(rocks.slice(k, end))
			k = end + 1


static func _edge_key(w: Array) -> Vector4:
	return Vector4(w[0], w[2], w[3], w[5])


## What kind of road each of the race's streets is. Bridges and short links take after the street before them.
func _find_looks(_n: int) -> void:
	ground.dressed = true
	for c in _chains:
		c.look = CityGround.FREEWAY if c.kind in ["motorway", "ramp"] else CityGround.DIRT if _unpaved(c) else CityGround.TOWN
	for turn in 2:
		for i in _route.size():
			var c: Chain = _route[i][0]
			var before: Chain = _route[_around(i - 1, _route.size())][0]
			var after: Chain = _route[_after(i, _route.size())][0]
			if c.look == CityGround.TOWN and (c.apart or c.long < 30.0) and before != c and after != c and CityGround.FREEWAY in [before.look, after.look]:
				c.look = CityGround.FREEWAY


## Whether most of a street runs along pieces the map calls unpaved.
func _unpaved(c: Chain) -> bool:
	var rough: Array = _extra.get("unpaved", [])
	if rough.is_empty():
		return c.kind == "track"
	if _rough_near == null:
		_rough_near = Squares.new(24.0)
		for i in rough.size():
			_rough_near.put(Rect2(rough[i][0], Vector2.ZERO).expand(rough[i][1]).grow(6.0), rough[i])
	var on := 0
	for k in 5:
		var p := c.at(c.long * (k + 0.5) / 5.0)
		for r: Array in _rough_near.around(Rect2(p, Vector2.ZERO)):
			if Geometry2D.get_closest_point_to_segment(p, r[0], r[1]).distance_to(p) < 5.0:
				on += 1
				break
	return on >= 3


## Out of town no concrete stands beside the road: steel along freeways, rocks below hillsides and where people build
## walls of them, and wooden fences everywhere else.
func _dress_edges(_n: int) -> void:
	var known := ground.looks(3.0)
	var stony: bool = "stonewall" in Region.kit(place["region"]).get("fields", [])
	for w: Array in _fences:
		var a := Vector2(w[0], w[2])
		var b := Vector2(w[3], w[5])
		var mid := (a + b) / 2.0
		var look := ground.look_at(mid, known)
		if look == CityGround.TOWN or _kinds_of_edge.has(_edge_key(w)):
			continue
		if look == CityGround.FREEWAY:
			_kinds_of_edge[_edge_key(w)] = "guards"
			continue
		var out_to := Vector2(b.y - a.y, a.x - b.x).normalized()
		var climbs := ground.ground(mid + out_to * 6.0) - ground.ground(mid) > 1.0
		_kinds_of_edge[_edge_key(w)] = "stones" if climbs or stony else "woods"


func _edges_of(kind: String) -> Array:
	return _fences.filter(func(w: Array) -> bool: return _kinds_of_edge.get(_edge_key(w), "walls") == kind)


## One rock face. It gets lower toward both ends, until it's gone.
func _cut_rock(row: Array) -> void:
	const TAPER := 11.0
	var run := PackedFloat32Array([0.0])
	for k in range(1, row.size()):
		run.append(run[-1] + row[k - 1][0].distance_to(row[k][0]))
	if run[-1] < LEAST_ROCK:
		return
	var face: Array = []
	for k in row.size():
		var r: Array = row[k]
		var full := smoothstep(0.0, 1.0, minf(run[k], run[-1] - run[k]) / TAPER)
		var p: Vector2 = r[0]
		var high := clampf(r[3] * 0.8, LOWEST_ROCK, HIGHEST_ROCK) * full
		# The land right behind the wall, so the rock never lies under it.
		var behind := PackedFloat32Array()
		for step: float in [0.35, 1.0, 1.9, 3.0]:
			behind.append(ground.ground(p + r[1] * step) - r[2])
		face.append_array([_r(p.x), _r(r[2]), _r(p.y), _r(r[1].x, 0.001), _r(r[1].y, 0.001), _r(high), _r(r[4]), _r(r[3])] + Array(behind).map(func(y: float) -> float: return _r(y)))
		if k:
			var l: Array = row[k - 1]
			var ring := PackedVector2Array([l[0], r[0], r[0] + r[1] * r[4], l[0] + l[1] * l[4]])
			var box := Rect2(ring[0], Vector2.ZERO)
			for q in ring:
				box = box.expand(q)
			_solid.put(box.grow(4.0), ring)
	_rocks.append(face)


## Moves the race line away from walls, such as those of the small islands that corners bend around.
func _keep_off_walls() -> void:
	var near := {}
	for w: Array in _fences:
		CityGround._into(near, Rect2(w[0], w[2], 0, 0).expand(Vector2(w[3], w[5])).grow(WALL_ROOM * 2.0), 8.0, w)
	var n := _course.size()
	var moved := PackedVector2Array()
	moved.resize(n)
	for turn in 8:
		var some := false
		for i in n:
			var p := Vector2(_course[i][0], _course[i][2]) + moved[i]
			var best := WALL_ROOM * 2.0
			var at := Vector2.INF
			for w: Array in near.get(Vector2i((p / 8.0).floor()), []):
				if absf(w[1] - _course[i][1]) < 3.0:
					var q := Geometry2D.get_closest_point_to_segment(p, Vector2(w[0], w[2]), Vector2(w[3], w[5]))
					if q.distance_to(p) < best:
						best = q.distance_to(p)
						at = q
			if at == Vector2.INF or best < 0.01:
				continue
			var inside := _drivable(p)
			if inside and best >= WALL_ROOM:
				continue
			# From behind the wall, the way back is through it.
			moved[i] += (p - at) / best * ((WALL_ROOM - best) if inside else -(best + WALL_ROOM)) * 0.7
			some = true
		if not some:
			break
		# The points before and after come along, so the line bends instead of kinking.
		var soft := moved.duplicate()
		for i in n:
			soft[i] = moved[i].lerp((moved[_around(i - 1, n)] + moved[_after(i, n)]) / 2.0, 0.4)
		moved = soft
	for i in n:
		if moved[i].length() > 0.05:
			_course[i][0] = _r(_course[i][0] + moved[i].x)
			_course[i][2] = _r(_course[i][2] + moved[i].y)
