class_name CityPlan
extends CityRules
## What all parts of the city builder share: everything it knows about the race so far, and small helpers.
## The parts build on each other, one topic each, in this order:
##   CityRules with the numbers, CityPlan, CityRoute, CityWidths, CityHeights, CityCourse, CityHouses, CityEdges, CityDressing, and CityMaker, which runs them.
## x is east, y is south, in meters. docs/rulebook.md explains the rules.

const LAND_CELL := 20.0


class Chain:
	extends CityGround.Street
	var a := 0
	var b := 0
	var name := ""
	var kind := ""
	var paint := Vector2.ZERO       ## where the paint starts at both ends
	var nodes := PackedInt64Array()
	var hill := PackedFloat32Array()    ## heights every 2 m between the level parts, over a hill no crossing knows of
	var lean := PackedFloat32Array()    ## heights every 2 m, for the race's streets

	func other(n: int) -> int:
		return b if a == n else a


## Finds what's near, for points and lines.
class Squares:
	var size := 16.0
	var held := {}

	func _init(cell := 16.0) -> void:
		size = cell

	func put(box: Rect2, what: Variant) -> void:
		CityGround._into(held, box, size, what)

	func at(p: Vector2) -> Array:
		return held.get(Vector2i((p / size).floor()), [])

	func around(box: Rect2) -> Array:
		var out := {}
		for x in range(floori(box.position.x / size), floori(box.end.x / size) + 1):
			for y in range(floori(box.position.y / size), floori(box.end.y / size) + 1):
				for what: Variant in held.get(Vector2i(x, y), []):
					out[what] = true
		return out.keys()


var place := {}
var hairpins := false          ## whether some had to be opened
var problem := ""               ## why there is no race, if there isn't
var out := {}                   ## the finished track
var ground := CityGround.new()
var source: RefCounted          ## whoever gives the land's heights
var _ways: Array = []           ## [ids, points, name, kind]
var _houses: Array = []         ## [ring, height or 0, name, mosque]
## What people use the land for, by squares.
enum { NOTHING, LIVING, SELLING, WORKING, TEACHING }
const USE_CELL := 12.0
var _town := {}
var _extra := {}                ## "parks": rings, "trees": points, "trams": lines
var _land: Callable
var _sloping := true
var _steep := STEEP
var _level := LEAN_LEVEL
var _rng := RandomNumberGenerator.new()
var _plan: Array = []           ## [name, how many, what to do with each]
var _step := 0
var _i := 0
var times := {}
var _spot := {}
var _chains: Array[Chain] = []
var _at := {}                   ## crossing -> its chains
var _route: Array = []          ## [chain, forward]
var _lap := PackedVector2Array()
var _lap_near := Squares.new(48.0)
var _lap_dots := PackedVector2Array()
var _walls := Squares.new(12.0)     ## edges of buildings
var _found := {}
var _land_rows := 0
var _yards := {}                ## where houses stand, by squares
var _turns := {}                ## crossing -> [place in the route, u, v, angle, radius, reach]
var _tall := {}
var _path := PackedVector2Array()
var _run := PackedFloat32Array()
var _views: Array[Array] = []
var _overs: Array[Chain] = []    ## bridges that cross over the race
var _open := false                  ## from A to B instead of a lap
var _course: Array = []
var _boxes: Array[PackedVector2Array] = []
var _beyond: Array[PackedVector2Array] = []
var _cut_lines: Array[PackedVector2Array] = []
var _arms := Squares.new(24.0)
var _kept: Array[PackedVector2Array] = []
var _kept_near := Squares.new(24.0)
var _solid := Squares.new(24.0)
var _holy := {}
var _edge_bits: Array[PackedVector2Array] = []
var _areas: Array = []
var _country: Array = []        ## farm things and plants out of town: [kind, x, y, turn, height, size]
var _poles: Array = []          ## of power lines
var _gantries: Array = []
var _seen_looks := {}
var _homes := {}               ## how many houses there are, by square
var _tilts: Array = []         ## how much the race leans at each point of the course
var _levels := false           ## the race has bridges, maybe over itself
var _box_tall: Array[Vector2] = []   ## how high both ends of each box are
var _cuts: Array = []
var _closures: Array = []
var _buildings: Array = []
var _monuments: Array = []
var _sea := -0.4
var _taken: Array[PackedVector2Array] = []   ## where they stand
var missing: Array = []                      ## famous buildings there was no room for
var _cafes := {}               ## cafes and bus stops by where they are
var _fences: Array = []
var _paint: Array = []
var _faces: Array = []
var _signals: Array = []
var _lamps: Array = []
var _trees: Array = []
var _parked: Array = []
var _crowds: Array = []
var _on_walks: Array = []
var _rules := {}            ## how streets are painted there, from Region.ROADS
var _props: Array = []
var _neon: Array = []
var _rough_near: Squares = null     ## the map's unpaved roads
var _kinds_of_edge := {}   ## what stands at the edge in place of a wall: [x, y, x, y] of the piece: "guards", "woods" or "stones"
var _rocks: Array = []      ## rock faces: rows of [foot, way out, height, how far out it ends, height there]


## The next one: around the lap, or staying at the end of a road from A to B.
func _after(i: int, n: int) -> int:
	return mini(i + 1, n - 1) if _open else (i + 1) % n


func _around(i: int, n: int) -> int:
	return clampi(i, 0, n - 1) if _open else posmod(i, n)


func share() -> float:
	return float(_step) / _plan.size()


static func _r(v: float, by := 0.01) -> float:
	return snappedf(v, by)


func _gather() -> void:
	_at = {}
	for c in _chains:
		for n in [c.a, c.b]:
			if not _at.has(n):
				_at[n] = []
			_at[n].append(c)


static func _ordered(r: Array) -> PackedVector2Array:
	var line: PackedVector2Array = (r[0] as Chain).line.duplicate()
	if not r[1]:
		line.reverse()
	return line


## The lap as one line, and squares to find what's near it.
func _know_lap() -> void:
	_lap = PackedVector2Array()
	for r: Array in _route:
		var line := _ordered(r)
		_lap.append_array(line if _open and r == _route[-1] else line.slice(0, -1))
	_lap_near = Squares.new(48.0)
	_lap_dots = PackedVector2Array()
	for i in _lap.size():
		var a := _lap[i]
		var b := _lap[_after(i, _lap.size())]
		_lap_near.put(Rect2(a, Vector2.ZERO).expand(b).grow(SEEN), i)
		var many := maxi(int(a.distance_to(b) / 25.0), 0)
		for k in many + 1:
			if _lap_dots.is_empty() or k > 0 or _lap_dots[-1].distance_to(a) > 25.0:
				_lap_dots.append(a.lerp(b, float(k) / (many + 1)))


## How far the race is: exact when near, roughly right when far.
func to_lap(p: Vector2) -> float:
	var best := INF
	for i: int in _lap_near.at(p):
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, _lap[i], _lap[_after(i, _lap.size())]).distance_squared_to(p))
	if best < SEEN * SEEN:
		return sqrt(best)
	for q in _lap_dots:
		best = minf(best, q.distance_squared_to(p))
	return sqrt(best)


func _on_lap(p: Vector2) -> Vector2:
	var best := INF
	var out_p := p
	for i in _lap.size():
		var q := Geometry2D.get_closest_point_to_segment(p, _lap[i], _lap[_after(i, _lap.size())])
		if q.distance_squared_to(p) < best:
			best = q.distance_squared_to(p)
			out_p = q
	return out_p


static func _along(line: PackedVector2Array, d: float) -> Vector2:
	for i in line.size() - 1:
		var long := line[i].distance_to(line[i + 1])
		if d <= long:
			return line[i].lerp(line[i + 1], d / maxf(long, 0.0001))
		d -= long
	return line[-1]


## The way into and out of the crossing before this piece of the route, seen over some meters, because maps have kinks there.
func _bend(i: int) -> Array:
	var a := _ordered(_route[i - 1])
	var b := _ordered(_route[i])
	var back := a.duplicate()
	back.reverse()
	var u := (a[-1] - _along(back, 18.0)).normalized()
	var v := (_along(b, 18.0) - b[0]).normalized()
	return [u, v, atan2(u.cross(v), u.dot(v))]


static func _blur(v: PackedFloat64Array, by: float) -> PackedFloat64Array:
	var reach := int(by * 4.0 + 0.5)
	var weights := PackedFloat64Array()
	var all := 0.0
	for k in range(-reach, reach + 1):
		weights.append(exp(-0.5 * k * k / (by * by)))
		all += weights[-1]
	var out_v := PackedFloat64Array()
	out_v.resize(v.size())
	for i in v.size():
		var sum := 0.0
		for k in range(-reach, reach + 1):
			sum += weights[k + reach] * v[clampi(i + k, 0, v.size() - 1)]
		out_v[i] = sum / all
	return out_v


## A line with the points left out that hardly matter.
static func simplify(line: PackedVector2Array, by: float) -> PackedVector2Array:
	if line.size() < 3:
		return line
	var keep := {0: true, line.size() - 1: true}
	var queue := [[0, line.size() - 1]]
	while not queue.is_empty():
		var span: Array = queue.pop_back()
		var worst := by
		var at := -1
		for i in range(span[0] + 1, span[1]):
			var d := Geometry2D.get_closest_point_to_segment(line[i], line[span[0]], line[span[1]]).distance_to(line[i])
			if d > worst:
				worst = d
				at = i
		if at >= 0:
			keep[at] = true
			queue.append([span[0], at])
			queue.append([at, span[1]])
	var out_l := PackedVector2Array()
	for i in line.size():
		if keep.has(i):
			out_l.append(line[i])
	return out_l


## Mapped lines jog from side to side where lanes come and go. Between its turns the race runs smoothly.
## How far from the crossing a corner of this angle begins.
static func _reach(angle: float, half: float) -> Vector2:
	var k := 1.0 / cos(angle / 2.0)
	var radius := clampf((half * k - 3.0) / (k - 1.0), 11.0, 45.0)
	return Vector2(radius, radius * tan(absf(angle) / 2.0))


## Whether hardly any houses stand close by, so that the road can swing wide.
func _free_around(p: Vector2) -> bool:
	if _town_at(p) != NOTHING:
		return false
	const FAR := 55.0
	if _yards.is_empty():
		for h: Array in _houses:
			var c := Vector2i((h[0][0] / FAR).floor())
			_yards.get_or_add(c, []).append(h[0][0])
		_yards[Vector2i(1 << 30, 0)] = []
	var many := 0
	var mid := Vector2i((p / FAR).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for q: Vector2 in _yards.get(mid + Vector2i(x, y), []):
				many += int(q.distance_to(p) < FAR)
	return many < 4


static func _area(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i in ring.size():
		sum += (ring[i] - ring[0]).cross(ring[(i + 1) % ring.size()] - ring[0])
	return absf(sum) / 2.0


static func _middle(ring: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	var all := 0.0
	for i in ring.size():
		var a := ring[i] - ring[0]
		var b := ring[(i + 1) % ring.size()] - ring[0]
		var w := a.cross(b)
		all += w
		sum += (a + b) / 3.0 * w
	return ring[0] + (sum / all if absf(all) > 0.001 else Vector2.ZERO)


## From one corner of its box to the other. A casino can have its first corner 250 m from the race and its door beside it.
static func _size(ring: PackedVector2Array) -> float:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	return box.size.length()


static func _band(line: PackedVector2Array, wide: float) -> PackedVector2Array:
	var all := Geometry2D.offset_polyline(line, wide, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)
	var best := PackedVector2Array()
	for p in all:
		if not Geometry2D.is_polygon_clockwise(p) and (best.is_empty() or _area(p) > _area(best)):
			best = p
	return best


static func _arm(c: Chain, n: int, s: float) -> float:
	return s if c.a == n else c.long - s


static func _across(c: Chain, s: float, wide: float) -> PackedVector2Array:
	var p := c.at(s)
	var side := c.side(s) * wide
	return PackedVector2Array([p - side, p + side])


## Everything with a surface over the ground: the race's own bridges, and those that cross it.
func _decks() -> Array[Chain]:
	var all := _overs.duplicate()
	for r: Array in _route:
		if (r[0] as Chain).deck:
			all.append(r[0])
	return all


func _in_country(p: Vector2) -> bool:
	return ground.wild.has(Vector2i((p / (CityGround.TILE * 4.0)).floor()))


## How far a point is from the nearest curb and from the nearest row of houses; below 0 is inside.
func _to_streets(p: Vector2) -> Vector2:
	var best := Vector2(99.0, 99.0)
	for i: int in ground._near.get(Vector2i((p / CityGround.HASH).floor()), []):
		var s := ground.streets[ground._seg_street[i]]
		var d := Geometry2D.get_closest_point_to_segment(p, ground._seg_a[i], ground._seg_b[i]).distance_to(p)
		best = Vector2(minf(best.x, d - s.half), minf(best.y, d - s.row))
	return best


func _town_at(p: Vector2) -> int:
	return _town.get(Vector2i((p / USE_CELL).floor()), NOTHING)


func _read_town(_n: int) -> void:
	_fill_squares(_extra.get("town", []), _town)


## Fills in the squares near the race that these areas cover, row by row. Each is [what, rings].
func _fill_squares(areas: Array, into: Dictionary) -> void:
	if areas.is_empty():
		return
	var near := {}
	for q in _lap_dots:
		var c := Vector2i((q / USE_CELL).floor())
		if near.has(c) and near.has(c + Vector2i(13, 13)) and near.has(c - Vector2i(13, 13)):
			continue
		for x in range(-13, 14):
			for y in range(-13, 14):
				near[c + Vector2i(x, y)] = true
	var box := Rect2(_lap_dots[0], Vector2.ZERO)
	for q in _lap_dots:
		box = box.expand(q)
	box = box.grow(14.0 * USE_CELL)
	for use: Array in areas:
		var low := Vector2(INF, INF)
		var high := -low
		for ring: PackedVector2Array in use[1]:
			for p in ring:
				low = low.min(p)
				high = high.max(p)
		if not box.intersects(Rect2(low, high - low)):
			continue
		for y in range(floori(maxf(low.y, box.position.y) / USE_CELL), floori(minf(high.y, box.end.y) / USE_CELL) + 1):
			var mid := (y + 0.5) * USE_CELL
			var hits := PackedFloat32Array()
			for ring: PackedVector2Array in use[1]:
				for i in ring.size():
					var a := ring[i]
					var b := ring[(i + 1) % ring.size()]
					if (a.y <= mid) != (b.y <= mid):
						hits.append(a.x + (b.x - a.x) * (mid - a.y) / (b.y - a.y))
			hits.sort()
			for k in range(0, hits.size() - 1, 2):
				for x in range(ceili(maxf(hits[k], box.position.x) / USE_CELL - 0.5), floori(minf(hits[k + 1], box.end.x) / USE_CELL - 0.5) + 1):
					if near.has(Vector2i(x, y)):
						into[Vector2i(x, y)] = use[0]


## The crossing where a part of the route begins.
func _start_of(i: int) -> int:
	return (_route[i][0] as Chain).a if _route[i][1] else (_route[i][0] as Chain).b


func _close(p: Vector2, out_to: Vector2, wide: float, way := 0) -> void:
	_closures.append([_r(p.x), _r(ground.ground(p)), _r(p.y), _r(out_to.x, 0.0001), _r(out_to.y, 0.0001), _r(wide), way])


func _drivable(p: Vector2) -> bool:
	return _boxes.any(func(b: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, b)) \
			and not _beyond.any(func(b: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, b))


func _free(p: Vector2, room: float) -> bool:
	for ring: PackedVector2Array in _solid.at(p):
		if Geometry2D.is_point_in_polygon(p, ring):
			return false
		for i in ring.size():
			if Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % ring.size()]).distance_to(p) < room:
				return false
	return true


## Lines from the road to famous buildings in parks. No trees grow in them, so everyone gets to see what's there.
func _find_views() -> void:
	for m: Array in _monuments:
		if Landmarks.KINDS.has(m[0]) or m[0] in ["mosque", "jewish", "hindu", "buddhist", "shinto"]:
			continue
		var at := Vector2(m[1], m[2])
		var near := _on_lap(at)
		if near.distance_to(at) < 700.0:
			_views.append([near, at])


func _by_sight(p: Vector2) -> bool:
	for v: Array in _views:
		if Geometry2D.get_closest_point_to_segment(p, v[0], v[1]).distance_to(p) < 22.0:
			return true
	for ring in _taken:
		if Geometry2D.is_point_in_polygon(p, ring):
			return true
		for i in 4:
			if Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % 4]).distance_to(p) < 3.0:
				return true
	return false
