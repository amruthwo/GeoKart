class_name CityGround
extends RefCounted
## Builds the surface of a real city's streets: road, sidewalks, curbs and the ground of the blocks between them.
##
## Straight stretches are plain strips. Everything else (crossings, corners, blocks) is cut out tile by tile, so every
## cut is between a few small shapes, holes never have to be filled, and the work can stop and carry on at any moment,
## which browsers need. Tiles that would hold a hole are split in two.

enum { ROAD, WALK, CURB, GRASS, YARD }

const TILE := 12.0
const MARGIN := 8.0        ## how far around a tile streets are looked at, for its rounded corners
const ROUND := 3.4         ## corners between streets are rounded this much
const STEP := 3.0          ## long edges are split, so the surface can bend
const KEEP := 0.1          ## sidewalks lie this much higher than the road
const HASH := 12.0
const REACH := 30.0        ## the ground eases from the streets' height into the land's over this distance


class Street:
	var line := PackedVector2Array()
	var runs := PackedFloat32Array()    ## how far along each point of the line is
	var long := 0.0
	var row := 0.0                      ## from the middle to the houses
	var half := 0.0                     ## from the middle to the curb
	var level := Vector2.ZERO           ## how much at both ends belongs to the crossings
	var stops := PackedFloat32Array()   ## where the surface bends
	var tall := PackedFloat32Array()    ## heights, evenly spaced from start to end
	var race := false                   ## leads through its crossings; side streets start from its edge

	func rise(s: float) -> float:
		var f := clampf(s / long, 0.0, 1.0) * (tall.size() - 1)
		var i := mini(int(f), tall.size() - 2)
		return lerpf(tall[i], tall[i + 1], f - i)

	func at(s: float) -> Vector2:
		s = clampf(s, 0.0, long)
		var i := clampi(runs.bsearch(s) - 1, 0, line.size() - 2)
		return line[i].lerp(line[i + 1], (s - runs[i]) / maxf(runs[i + 1] - runs[i], 0.0001))

	func side(s: float) -> Vector2:
		var d := at(minf(s + 0.5, long)) - at(maxf(s - 0.5, 0.0))
		return Vector2(-d.y, d.x).normalized()


var streets: Array[Street] = []
var blend := 0.0           ## how far from the race's edge side streets keep to its height, 0 for level crossings
var region := PackedVector2Array()
var parks: Array[PackedVector2Array] = []
var land := PackedFloat32Array()
var land_from := Vector2.ZERO
var land_cols := 1
var land_cell := 6.0

var spots: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var splits := 0            ## tiles that had to be split because of a hole
var cut_tiles := 0

var _seg_a := PackedVector2Array()
var _seg_b := PackedVector2Array()
var _seg_from := PackedFloat32Array()
var _seg_street := PackedInt32Array()
var _near := {}
var _wide := {}
var _discs := {}           ## crossings by square: [middle, half, row]
var _strips := {}          ## strips by tile: [road shape, row shape]
var _queue: Array[Rect2] = []
var _next := 0
var _known := {}


func add(line: PackedVector2Array, row: float, half: float) -> Street:
	var s := Street.new()
	s.line = line
	s.row = row
	s.half = half
	s.runs.resize(line.size())
	for i in range(1, line.size()):
		s.runs[i] = s.runs[i - 1] + line[i - 1].distance_to(line[i])
	s.long = s.runs[-1]
	streets.append(s)
	return s


func add_crossing(at: Vector2, half: float, row: float) -> void:
	_into(_discs, Rect2(at, Vector2.ZERO).grow(row + MARGIN + 1.0), TILE, [at, half, row])


static func _into(squares: Dictionary, box: Rect2, size: float, what: Variant) -> void:
	for x in range(floori(box.position.x / size), floori(box.end.x / size) + 1):
		for y in range(floori(box.position.y / size), floori(box.end.y / size) + 1):
			var key := Vector2i(x, y)
			if squares.has(key):
				squares[key].append(what)
			else:
				squares[key] = [what]


## Call once everything is added.
func begin() -> void:
	for k in streets.size():
		var s := streets[k]
		for i in s.line.size() - 1:
			var n := _seg_a.size()
			_seg_a.append(s.line[i])
			_seg_b.append(s.line[i + 1])
			_seg_from.append(s.runs[i])
			_seg_street.append(k)
			var box := Rect2(s.line[i], Vector2.ZERO).expand(s.line[i + 1])
			_into(_near, box.grow(s.row + MARGIN + 1.0), HASH, n)
			_into(_wide, box.grow(s.row + REACH), HASH * 4.0, n)
		_lay_strip(s)
	var box := Rect2(region[0], Vector2.ZERO)
	for p in region:
		box = box.expand(p)
	for x in range(floori(box.position.x / TILE), ceili(box.end.x / TILE)):
		for y in range(floori(box.position.y / TILE), ceili(box.end.y / TILE)):
			_queue.append(Rect2(x * TILE, y * TILE, TILE, TILE))


## Works for about this long, and says whether it's done.
func work(ms: float) -> bool:
	var until := Time.get_ticks_usec() + int(ms * 1000.0)
	while _next < _queue.size():
		_do_tile(_queue[_next])
		_next += 1
		if _next % 4 == 0 and Time.get_ticks_usec() > until:
			break
	return _next >= _queue.size()


func share() -> float:
	return float(_next) / maxi(_queue.size(), 1)


# --- Heights
func land_at(p: Vector2) -> float:
	var f := (p - land_from) / land_cell
	var rows := land.size() / land_cols
	var x := clampi(int(f.x), 0, land_cols - 2)
	var y := clampi(int(f.y), 0, rows - 2)
	var u := clampf(f.x - x, 0.0, 1.0)
	var v := clampf(f.y - y, 0.0, 1.0)
	var i := y * land_cols + x
	return lerpf(lerpf(land[i], land[i + 1], u), lerpf(land[i + land_cols], land[i + land_cols + 1], u), v)


## The height of the ground anywhere: the nearest street's, easing into the real land away from them.
func ground(p: Vector2) -> float:
	var key := Vector2i(roundi(p.x * 50.0), roundi(p.y * 50.0))
	if _known.has(key):
		return _known[key]
	var out := _ground(p)
	_known[key] = out
	return out


func _ground(p: Vector2) -> float:
	var best := 1e9
	var y := 0.0
	var race_d := 1e9
	var race_y := 0.0
	var from: Variant = _near.get(Vector2i((p / HASH).floor()))
	for pass_nr in 2:
		if from != null:
			var best_i := -1
			var race_i := -1
			for i: int in from:
				var a := _seg_a[i]
				var ab := _seg_b[i] - a
				var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
				var s := streets[_seg_street[i]]
				var d := p.distance_to(a + ab * t) - s.row
				if d < best:
					best = d
					best_i = i
				if blend > 0.0 and s.race and d < race_d:
					race_d = d
					race_i = i
			if best_i >= 0:
				y = _rise_at(best_i, p)
			if race_i >= 0:
				race_y = _rise_at(race_i, p)
		if best <= MARGIN or pass_nr == 1:
			break
		from = _wide.get(Vector2i((p / (HASH * 4.0)).floor()))
	if race_d < blend:
		var t := maxf(race_d, 0.0) / blend
		if race_d <= 0.0 or best <= 1.0:
			return race_y * (1.0 - t) + y * t
	if best <= 1.0:
		return y
	if best > REACH:
		return land_at(p)
	return lerpf(y, land_at(p), (best - 1.0) / (REACH - 1.0))


func _rise_at(i: int, p: Vector2) -> float:
	var a := _seg_a[i]
	var ab := _seg_b[i] - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.000001), 0.0, 1.0)
	return streets[_seg_street[i]].rise(_seg_from[i] + ab.length() * t)


# --- Straight stretches
func _quad(kind: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	spots[kind].append_array([a, b, c, a, c, d])


static func _up(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _lay_strip(s: Street) -> void:
	var from := s.level.x
	var to := s.long - s.level.y
	if to - from <= 0.5:
		return
	var stops := PackedFloat32Array([from])
	for v in s.stops:
		if v > from + 0.05 and v < to - 0.05:
			stops.append(v)
	stops.append(to)
	for i in stops.size() - 1:
		var a := s.at(stops[i])
		var b := s.at(stops[i + 1])
		var na := s.side(stops[i])
		var nb := s.side(stops[i + 1])
		var ya := s.rise(stops[i])
		var yb := s.rise(stops[i + 1])
		var h := s.half
		var r := s.row
		_quad(ROAD, _up(a - na * h, ya), _up(a + na * h, ya), _up(b + nb * h, yb), _up(b - nb * h, yb))
		for m: float in [-1.0, 1.0]:
			_quad(WALK, _up(a + na * h * m, ya + KEEP), _up(a + na * r * m, ya + KEEP), _up(b + nb * r * m, yb + KEEP), _up(b + nb * h * m, yb + KEEP))
			_curb(a + na * h * m, b + nb * h * m, ya, yb, na * m, nb * m)
		var road := PackedVector2Array([a - na * h, a + na * h, b + nb * h, b - nb * h])
		var row := PackedVector2Array([a - na * r, a + na * r, b + nb * r, b - nb * r])
		if Geometry2D.is_polygon_clockwise(row):
			road.reverse()
			row.reverse()
		var box := Rect2(row[0], Vector2.ZERO).expand(row[1]).expand(row[2]).expand(row[3])
		_into(_strips, box, TILE, [road, row])


## The stone edge of a sidewalk: a light top and the face toward the road.
func _curb(a: Vector2, b: Vector2, ya: float, yb: float, na: Vector2, nb: Vector2) -> void:
	_quad(CURB, _up(a, ya + KEEP + 0.01), _up(a + na * 0.22, ya + KEEP + 0.01), _up(b + nb * 0.22, yb + KEEP + 0.01), _up(b, yb + KEEP + 0.01))
	_quad(CURB, _up(a, ya + KEEP), _up(b, yb + KEEP), _up(b, yb - 0.04), _up(a, ya - 0.04))


# --- Tiles
static func _square(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## What's left of some shapes without another one. Holes come out clockwise.
static func _without(shapes: Array[PackedVector2Array], cut: PackedVector2Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for s in shapes:
		out.append_array(Geometry2D.clip_polygons(s, cut))
	return out


static func _holed(shapes: Array[PackedVector2Array]) -> bool:
	return shapes.any(func(s: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(s))


func _halve(r: Rect2) -> void:
	splits += 1
	if r.size.x >= r.size.y:
		var half := Vector2(r.size.x / 2.0, r.size.y)
		_do_tile(Rect2(r.position, half))
		_do_tile(Rect2(r.position + Vector2(half.x, 0), half))
	else:
		var half := Vector2(r.size.x, r.size.y / 2.0)
		_do_tile(Rect2(r.position, half))
		_do_tile(Rect2(r.position + Vector2(0, half.y), half))


func _do_tile(r: Rect2) -> void:
	var inside: Array[PackedVector2Array] = []
	inside.assign(Geometry2D.intersect_polygons(_square(r), region))
	if inside.is_empty():
		return
	var big := r.grow(MARGIN)
	var key := Vector2i((r.get_center() / HASH).floor())
	# The streets around here, each as one ribbon.
	var lines := {}
	for i: int in _near.get(key, []):
		var k := _seg_street[i]
		var reach := streets[k].row
		var box := Rect2(_seg_a[i], Vector2.ZERO).expand(_seg_b[i]).grow(reach)
		if box.intersects(big):
			if lines.has(k):
				lines[k].append(i)
			else:
				lines[k] = [i]
	var roads: Array[PackedVector2Array] = []
	var rows: Array[PackedVector2Array] = []
	for k: int in lines:
		var s := streets[k]
		var some: Array = lines[k]
		some.sort()
		var part := PackedVector2Array()
		for n in some.size():
			var i: int = some[n]
			if n > 0 and some[n - 1] != i - 1:
				_ribbon(part, s, roads, rows)
				part = PackedVector2Array()
			if part.is_empty():
				part.append(_seg_a[i])
			part.append(_seg_b[i])
		_ribbon(part, s, roads, rows)
	if roads.is_empty():
		for s in inside:
			_fill_yard(s)
		return
	cut_tiles += 1
	for d: Array in _discs.get(key, []):
		if big.grow(d[2]).has_point(d[0]):
			roads.append(_circle(d[0], d[1] * 0.98))
			rows.append(_circle(d[0], d[2] * 0.98))
	# Everything that isn't road, with its corners rounded off.
	var off: Array[PackedVector2Array] = [_square(big)]
	for s in roads:
		off = _without(off, s)
	if _holed(off) and r.size.x > 0.7:
		_halve(r)
		return
	if roads.size() > 1:
		var soft: Array[PackedVector2Array] = []
		for s in off:
			for small in Geometry2D.offset_polygon(s, -ROUND, Geometry2D.JOIN_MITER):
				if not Geometry2D.is_polygon_clockwise(small):
					soft.append_array(Geometry2D.offset_polygon(small, ROUND, Geometry2D.JOIN_ROUND))
		off = soft
	var road := inside
	for s in off:
		road = _without(road, s)
	var rest: Array[PackedVector2Array] = []
	for s in off:
		for t in inside:
			rest.append_array(Geometry2D.intersect_polygons(s, t))
	var yard := rest
	for s in rows:
		yard = _without(yard, s)
	var walk := rest
	for s in yard:
		walk = _without(walk, s)
	# The strips are there already.
	var curbs := road
	for s: Array in _strips.get(Vector2i((r.get_center() / TILE).floor()), []):
		road = _without(road, s[0])
		walk = _without(walk, s[1])
	if (_holed(road) or _holed(walk) or _holed(yard)) and r.size.x > 0.7:
		_halve(r)
		return
	for s in road:
		_fill(ROAD, s, 0.0)
	for s in walk:
		_fill(WALK, s, KEEP)
		_edge(s, curbs, r)
	for s in yard:
		_fill_yard(s)


func _ribbon(part: PackedVector2Array, s: Street, roads: Array[PackedVector2Array], rows: Array[PackedVector2Array]) -> void:
	for p in Geometry2D.offset_polyline(part, s.half, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
		roads.append(p)
	for p in Geometry2D.offset_polyline(part, s.row, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
		rows.append(p)


static func _circle(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 24:
		out.append(at + Vector2.from_angle(TAU * k / 24.0) * r)
	return out


func _fill_yard(shape: PackedVector2Array) -> void:
	if parks.is_empty():
		_fill(YARD, shape, 0.08)
		return
	var left: Array[PackedVector2Array] = [shape]
	for p in parks:
		for s in left:
			for g in Geometry2D.intersect_polygons(s, p):
				_fill(GRASS, g, 0.08)
		left = _without(left, p)
	for s in left:
		_fill(YARD, s, 0.08)


func _fill(kind: int, shape: PackedVector2Array, up: float, again := true) -> void:
	# Slivers thinner than a finger can't be seen, but trip up the triangles.
	var clean := PackedVector2Array()
	for i in shape.size():
		var a := shape[i]
		if clean.is_empty() or clean[-1].distance_squared_to(a) > 0.0004:
			clean.append(a)
	while clean.size() > 2 and clean[-1].distance_squared_to(clean[0]) <= 0.0004:
		clean.remove_at(clean.size() - 1)
	if clean.size() < 3:
		return
	var step := STEP if kind < CURB else 6.0
	var ring := PackedVector2Array()
	for i in clean.size():
		var a := clean[i]
		var b := clean[(i + 1) % clean.size()]
		var many := ceili(a.distance_to(b) / step - 0.01)
		for k in maxi(many, 1):
			ring.append(a.lerp(b, float(k) / maxi(many, 1)))
	var order := Geometry2D.triangulate_polygon(ring)
	if order.is_empty() and again:
		# The outline touches itself somewhere: a hair less comes apart there.
		for part in Geometry2D.offset_polygon(clean, -0.01, Geometry2D.JOIN_MITER):
			if not Geometry2D.is_polygon_clockwise(part):
				_fill(kind, part, up, false)
		return
	if order.is_empty():
		order = _loosely(ring)
	var tall := PackedVector3Array()
	for p in ring:
		tall.append(Vector3(p.x, ground(p) + up, p.y))
	var into := spots[kind]
	for i in order:
		into.append(tall[i])
	spots[kind] = into


## Triangles for a shape that can't be cut the clean way.
static func _loosely(ring: PackedVector2Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var all := Geometry2D.triangulate_delaunay(ring)
	for i in range(0, all.size(), 3):
		var mid := (ring[all[i]] + ring[all[i + 1]] + ring[all[i + 2]]) / 3.0
		if Geometry2D.is_point_in_polygon(mid, ring):
			out.append_array([all[i], all[i + 1], all[i + 2]])
	return out


func _edge(shape: PackedVector2Array, road: Array[PackedVector2Array], r: Rect2) -> void:
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var long := a.distance_to(b)
		if long < 0.03:
			continue
		var out := (b - a).orthogonal() / long
		var mid := (a + b) / 2.0 + out * 0.04
		if not r.has_point(mid):
			continue
		if road.any(func(s: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(mid, s)):
			var many := maxi(ceili(long / STEP - 0.01), 1)
			for k in many:
				var p := a.lerp(b, float(k) / many)
				var q := a.lerp(b, float(k + 1) / many)
				_curb(p, q, ground(p), ground(q), -out, -out)
