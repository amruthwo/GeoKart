class_name CityMaker
extends RefCounted
## Makes a race on the real streets of a real city. Rules, not hand work: streets are as wide as the space between their
## buildings, the race follows the real slopes, and every street it doesn't take is closed where it meets the race.
## Works in small steps, so a phone or browser never stalls. x is east, y is south, in meters.
## The first version of these rules was tools/make_real_city.py.

const TIGHTEST := 16.0     ## a street's own bends are never tighter than this, in meters
const SWEEPING := 24.0     ## and where no houses are around, not even corners are tighter than this
const STUB := 120.0        ## shorter bits of bridge at either end of a race from A to B are left out
const STRAIGHT_LEVEL := 1.5     ## how much of a side street belongs to a level crossing
const LEAN_LEVEL := 7.0         ## the same where streets slope through their crossings
const FOOT := 8.0               ## how long the bend at the bottom of a slope is
const CREST := 3.5              ## and at the top, where karts take off
const SIDE_STEEP := 0.32
const SEEN := 150.0             ## how far from the race streets are built
const FAR := 480.0              ## and buildings stand
const LEAST_WALK := 2.6
const USUAL := {"primary": 12.5, "secondary": 12.0, "tertiary": 10.5, "residential": 10.5, "unclassified": 9.0}
const SLOW := {"primary": 1.0, "secondary": 1.0, "tertiary": 1.0, "pedestrian": 1.5, "living_street": 1.6}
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


## From the road up to the one on a bridge over it.
const ROOM_BELOW := 7.2

var place := {}
var problem := ""               ## why there is no race, if there isn't
var out := {}                   ## the finished track
var ground := CityGround.new()
var source: RefCounted          ## whoever gives the land's heights

var _ways: Array = []           ## [ids, points, name, kind]
var _houses: Array = []         ## [ring, height or 0, name, mosque]
var _extra := {}                ## "parks": rings, "trees": points, "trams": lines
var _land: Callable
var _sloping := true
var _steep := 0.24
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
var _guards: Array = []     ## guard rails, like walls
var _rocks: Array = []      ## rock faces: rows of [foot, way out, height, how far out it ends, height there]


## `land` gives the height of the real land at a point.
func _init(where: Dictionary, ways: Array, houses: Array, extra: Dictionary, land: Callable) -> void:
	place = where
	_ways = ways
	_houses = houses
	_extra = extra
	_land = land
	_sloping = place.get("sloping", false)
	_steep = place.get("steepest", 0.24)
	_level = LEAN_LEVEL if _sloping else STRAIGHT_LEVEL
	_rng.seed = 5
	_plan = [
		["streets", 1, _cut_streets], ["route", 1, _find_route], ["smooth", 1, _smooth_route], ["country", 1, _find_country], ["land frame", 1, _frame_land], ["land", -1, _keep_land], ["towers", 1, _drop_towers], ["peaks", 1, _raise_peaks],
		["houses", -2, _read_house], ["widths", 0, _measure], ["set widths", 1, _set_widths],
		["levels", 0, _set_level], ["turns", 1, _find_turns], ["clear", 0, _clear_race], ["beside", 1, _fit_beside], ["heights", 1, _set_heights],
		["hills", 0, _find_hill], ["banks", 1, _bank_race], ["dig", 1, _dig_decks], ["forks", 1, _follow_race], ["stacked", 1, _part_stacked], ["straights", 1, _shorten_straights], ["ground", 1, _index], ["course", 1, _make_course], ["areas", 1, _make_areas],
		["sights", 1, _make_sights], ["mosques", 1, _make_monuments], ["buildings", -2, _stand_house], ["edges", 0, _find_edges], ["close", 1, _join_edges], ["neon", 1, _light_up],
		["paint", 0, _paint_street], ["rails", 1, _lay_rails], ["arrows", 1, _paint_arrows], ["signals", 1, _hang_signals],
		["things", 0, _line_street], ["slopes", 1, _dress_slopes], ["trees", 1, _plant], ["finish", 1, _finish],
	]


## Works for about this long, and says whether it's done.
func work(ms: float) -> bool:
	var until := Time.get_ticks_usec() + int(ms * 1000.0)
	while _step < _plan.size() and problem == "":
		var step: Array = _plan[_step]
		var many: int = step[1]
		if many < 0:
			many = _land_rows if many == -1 else _houses.size()
		elif many == 0:
			many = _boxes.size() if step[0] == "edges" else _chains.size()
		var from := Time.get_ticks_usec()
		while _i < many:
			step[2].call(_i)
			_i += 1
			if Time.get_ticks_usec() > until or problem != "":
				break
		times[step[0]] = times.get(step[0], 0) + Time.get_ticks_usec() - from
		if _i >= many:
			_i = 0
			_step += 1
		if Time.get_ticks_usec() > until:
			break
	return _step >= _plan.size() or problem != ""


## The next one: around the lap, or staying at the end of a road from A to B.
func _after(i: int, n: int) -> int:
	return mini(i + 1, n - 1) if _open else (i + 1) % n


func _around(i: int, n: int) -> int:
	return clampi(i, 0, n - 1) if _open else posmod(i, n)


func share() -> float:
	return float(_step) / _plan.size()


static func _r(v: float, by := 0.01) -> float:
	return snappedf(v, by)


# --- Streets, cut into chains between crossings
func _cut_streets(_n: int) -> void:
	var arms := {}
	for w: Array in _ways:
		var ids: PackedInt64Array = w[0]
		for i in ids.size():
			_spot[ids[i]] = (w[1] as PackedVector2Array)[i]
			arms[ids[i]] = arms.get(ids[i], 0) + int(i > 0) + int(i < ids.size() - 1)
	if place.get("open", false):
		_open = true
		for n: int in [place["ids"][0], place["ids"][-1]]:
			arms[n] = 5      # a street always begins there
	var ends := {}
	var pieces := {}
	var next := 0
	for w: Array in _ways:
		var ids: PackedInt64Array = w[0]
		var run := PackedInt64Array([ids[0]])
		for i in range(1, ids.size()):
			run.append(ids[i])
			if arms[ids[i]] != 2 or i == ids.size() - 1:
				pieces[next] = [run, w[2], w[3]]
				for e in [run[0], run[-1]]:
					if not ends.has(e):
						ends[e] = []
					ends[e].append(next)
				next += 1
				run = PackedInt64Array([ids[i]])
	# Join pieces that just carry on.
	for n: int in ends:
		var two: Array = ends[n]
		if arms[n] != 2 or two.size() != 2 or two[0] == two[1] or (pieces[two[0]][2] in ["tunnel", "deck"] or pieces[two[1]][2] in ["tunnel", "deck"]) and pieces[two[0]][2] != pieces[two[1]][2]:
			continue
		var p: Array = pieces[two[0]]
		var q: Array = pieces[two[1]]
		var first: PackedInt64Array = p[0]
		var second: PackedInt64Array = q[0]
		if first[-1] != n:
			first.reverse()
		if second[0] != n:
			second.reverse()
		var far := second[-1]
		first.append_array(second.slice(1))
		p[0] = first
		if p[1] == "":
			p[1] = q[1]
		pieces.erase(two[1])
		var there: Array = ends[far]
		there[there.find(two[1])] = two[0]
		ends[n] = []
	for p: Array in pieces.values():
		var ids: PackedInt64Array = p[0]
		if ids.size() < 2 or ids[0] == ids[-1]:
			continue
		var line := PackedVector2Array()
		for n in ids:
			if line.is_empty() or line[-1].distance_to(_spot[n]) > 0.01:
				line.append(_spot[n])
		if line.size() < 2:
			continue
		var c := Chain.new()
		c.a = ids[0]
		c.b = ids[-1]
		c.nodes = ids
		c.name = p[1]
		c.kind = p[2]
		c.tunnel = c.kind == "tunnel"
		c.deck = c.kind == "deck"
		c.set_line(line)
		if c.long > 1.0:
			_chains.append(c)
	_gather()


func _gather() -> void:
	_at = {}
	for c in _chains:
		for n in [c.a, c.b]:
			if not _at.has(n):
				_at[n] = []
			_at[n].append(c)


# --- The route
func _find_route(_n: int) -> void:
	if place.has("ids"):
		_route_by_ids()
	elif place.has("via"):
		_route_by_stops()
	else:
		_route_by_names()
	if problem != "":
		return
	# Drop pieces driven there and back.
	var k := 0
	while k < _route.size():
		var j := _after(k, _route.size())
		if j != k and _route.size() > 2 and _route[k][0] == _route[j][0]:
			_route.remove_at(maxi(k, j))
			_route.remove_at(mini(k, j))
			k = maxi(k - 2, 0)
		else:
			k += 1
	# Nobody lines up or slows down in a tunnel.
	while _open and not _route.is_empty() and (_route[0][0] as Chain).tunnel:
		_route.remove_at(0)
	while _open and not _route.is_empty() and (_route[-1][0] as Chain).tunnel:
		_route.remove_at(_route.size() - 1)
	# Nor on the last bit of a bridge: it would hang there without the rest.
	for end: int in [0, -1] if _open else []:
		var stub := 0
		var long := 0.0
		while stub < _route.size() and (_route[stub if end == 0 else -1 - stub][0] as Chain).deck:
			long += (_route[stub if end == 0 else -1 - stub][0] as Chain).long
			stub += 1
		if long < STUB and stub < _route.size():
			for n in stub:
				_route.remove_at(0 if end == 0 else _route.size() - 1)
	if _route.size() < (1 if _open else 3):
		problem = "The streets here don't make a lap."
		return
	for r: Array in _route:
		(r[0] as Chain).race = true
	for i in _route.size() - int(_open):
		var one: Chain = _route[i][0]
		var two: Chain = _route[_after(i, _route.size())][0]
		if one.deck != two.deck:
			var c := two if one.deck else one
			c.butt |= 1 if c.a == _start_of(_after(i, _route.size())) else 2
	_know_lap()
	# Wide streets are often mapped as two lines, one for each way. The race's own is enough.
	var some: Array[Chain] = []
	for c in _chains:
		if not c.race:
			var close := false
			var twin := 0
			var many := maxi(int(c.long / 4.0), 2)
			for i in many + 1:
				var d := to_lap(c.at(c.long * i / many))
				close = close or d < SEEN
				twin += int(d < 12.0)
			if not close or twin >= (many + 1) * 0.6 or c.apart or _over_tunnel(c):
				continue
		some.append(c)
	_chains = some
	_gather()


## Whether a street passes over one of the race's tunnels. The land above them is closed ground.
func _over_tunnel(c: Chain) -> bool:
	for r: Array in _route:
		var o: Chain = r[0]
		if o.tunnel:
			for k in range(1, int(c.long / 3.0)):
				var p := c.at(k * 3.0)
				if o.at(o.project(p)).distance_to(p) < 16.0:
					return true
	return false


func _route_by_stops() -> void:
	# Only the largest connected net counts, so no stop lands in a closed courtyard.
	var seen := {}
	var net := {}
	for n: int in _at:
		if seen.has(n):
			continue
		var group := {n: true}
		var queue := [n]
		while not queue.is_empty():
			var m: int = queue.pop_back()
			for c: Chain in _at[m]:
				var o := c.other(m)
				if not group.has(o):
					group[o] = true
					queue.append(o)
		seen.merge(group)
		if group.size() > net.size():
			net = group
	var stops := []
	for v: Vector2 in place["via"]:
		var best := INF
		var pick := -1
		for n: int in net:
			var d: float = v.distance_to(_spot[n])
			if d > 80.0 and d > best:
				continue
			# Dead ends and alleys make bad stops when a real street is about as near.
			var good: bool = (_at[n] as Array).filter(func(c: Chain) -> bool: return USUAL.has(c.kind)).size() > 1
			d += 0.0 if good else 12.0
			if d < best:
				best = d
				pick = n
		if stops.is_empty() or stops[-1] != pick:
			stops.append(pick)
	var used := {}
	for i in stops.size():
		var way: Array = _shortest(stops[i], stops[(i + 1) % stops.size()], used)
		if way.is_empty() and stops[i] != stops[(i + 1) % stops.size()]:
			problem = "There's no way between two of the stops."
			return
		for r: Array in way:
			used[r[0]] = true
		_route.append_array(way)


## The quickest way between two crossings, on wide streets where there's a choice, and never one twice.
func _shortest(from: int, to: int, used: Dictionary) -> Array:
	var best := {from: 0.0}
	var came := {}
	var open := {from: 0.0}
	while not open.is_empty():
		var n := 0
		var low := INF
		for m: int in open:
			if open[m] < low:
				low = open[m]
				n = m
		open.erase(n)
		if n == to:
			var way := []
			while n != from:
				var r: Array = came[n]
				way.append(r)
				n = (r[0] as Chain).a if r[1] else (r[0] as Chain).b
			way.reverse()
			return way
		for c: Chain in _at[n]:
			var cost: float = low + c.long * SLOW.get(c.kind, 1.3) * (20.0 if used.has(c) else 1.0)
			var m := c.other(n)
			if cost < best.get(m, INF):
				best[m] = cost
				came[m] = [c, c.a == n]
				open[m] = cost
	return []


## Along a way already found, given as the spots it passes.
func _route_by_ids() -> void:
	var first := {}
	for c in _chains:
		first[Vector2i(c.a, c.nodes[1])] = [c, true]
		first[Vector2i(c.b, c.nodes[-2])] = [c, false]
	var ids: PackedInt64Array = place["ids"]
	var n := ids.size()
	var from := -1
	for i in n:
		if _at.has(ids[i]) and first.has(Vector2i(ids[i], ids[(i + 1) % n])):
			from = i
			break
	if _open:
		from = 0
		n -= 1
	if from < 0:
		problem = "This way doesn't follow the streets."
		return
	var i := 0
	while i < n:
		var r: Variant = first.get(Vector2i(ids[(from + i) % ids.size()], ids[(from + i + 1) % ids.size()]))
		if r == null and _spot[ids[(from + i) % ids.size()]].distance_to(_spot[ids[(from + i + 1) % ids.size()]]) < 1.1:
			i += 1      # too short to be a street
			continue
		if r == null:
			problem = "This way leaves the streets on the ground."
			return
		_route.append(r)
		i += (r[0] as Chain).nodes.size() - 1


func _route_by_names() -> void:
	var names: Array = place["route"]
	var corners := []
	for i in names.size():
		var found := []
		for n: int in _at:
			var here: Array = _at[n]
			if here.any(func(c: Chain) -> bool: return c.name == names[i - 1]) and here.any(func(c: Chain) -> bool: return c.name == names[i]):
				found.append(n)
		if found.is_empty():
			problem = "%s and %s don't meet." % [names[i - 1], names[i]]
			return
		corners.append(found)
	var start: int = corners[0][0]
	var here := start
	for i in names.size() + 1:
		if i == names.size() and here == start:
			break
		var goals: Array = corners[(i + 1) % names.size()] if i < names.size() else [start]
		var best := {here: [0.0, []]}
		var queue := [here]
		while not queue.is_empty():
			var n: int = queue.pop_front()
			for c: Chain in _at[n]:
				if c.name == names[i % names.size()]:
					var d: float = best[n][0] + c.long
					if not best.has(c.other(n)) or d < best[c.other(n)][0] - 0.01:
						best[c.other(n)] = [d, best[n][1] + [[c, c.a == n]]]
						queue.append(c.other(n))
		var goal := -1
		for g: int in goals:
			if best.has(g) and (goal < 0 or best[g][0] < best[goal][0]):
				goal = g
		if goal < 0:
			problem = "%s doesn't lead there." % names[i % names.size()]
			return
		_route.append_array(best[goal][1])
		here = goal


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


## Two corners need room between them. A sidestep along a cross street becomes one bend to and fro,
## and of two close turns the same way, the smaller one becomes part of the street's own curve.
func _calm_turns(first: PackedInt32Array) -> PackedInt32Array:
	var left := first.duplicate()
	while left.size() > 1:
		var worst := 1.0
		var at := -1
		for t in left.size() - int(_open):
			var i := left[t]
			var j := left[(t + 1) % left.size()]
			var long := 0.0
			var k := i
			while true:
				long += (_route[k][0] as Chain).long
				k = (k + 1) % _route.size()
				if k == j:
					break
			var room := long / (_reach(_bend(i)[2], 8.5).y + _reach(_bend(j)[2], 8.5).y + 3.0)
			if room < worst:
				worst = room
				at = t
		if at < 0:
			break
		var next := (at + 1) % left.size()
		var a: float = _bend(left[at])[2]
		var b: float = _bend(left[next])[2]
		var gone := [at if absf(a) < absf(b) else next]
		if a * b < 0.0 and absf(a + b) < deg_to_rad(45.0):
			gone = [maxi(at, next), mini(at, next)]
		for t: int in gone:
			left.remove_at(t)
	return left


## Where a street zigzags too tightly for karts, such as the crooked block of Lombard Street, wide bends take its place.
## The smoothed line has as many points as the whole street has steps.
func _keep_zigzags(whole: CityGround.Street, pts: PackedVector2Array) -> PackedVector2Array:
	const REACH := 28.0
	const WAVE := 62.0
	const SWING := 5.0
	var n := pts.size() - 1
	var out := pts.duplicate()
	var from := -1
	for k in n + 1:
		var s := whole.long * k / n
		var ahead := minf(s + REACH, whole.long)
		var behind := maxf(s - REACH, 0.0)
		var i := clampi(roundi(ahead / whole.long * n), 0, n)
		var j := clampi(roundi(behind / whole.long * n), 0, n)
		# Much longer than the smoothed line, which is itself nearly straight there.
		var soft := 0.0
		for m in range(j, i):
			soft += pts[m].distance_to(pts[m + 1])
		var crooked := k < n and ahead - behind > REACH and ahead - behind > soft * 1.22 and pts[i].distance_to(pts[j]) > soft * 0.96
		if crooked and from < 0:
			from = k
		elif not crooked and from >= 0:
			var long := 0.0
			for m in range(from, k):
				long += pts[m].distance_to(pts[m + 1])
			if long > WAVE * 0.8:
				var waves := maxf(roundf(long / WAVE * 2.0) / 2.0, 1.0)
				var run := 0.0
				for m in range(from, k + 1):
					var ease := smoothstep(0.0, 14.0, minf(run, long - run))
					out[m] += (pts[mini(m + 1, n)] - pts[maxi(m - 1, 0)]).normalized().orthogonal() * sin(run / long * waves * TAU) * SWING * ease
					run += pts[m].distance_to(pts[mini(m + 1, n)])
			from = -1
	return out


## A bend within a street that's tighter than the street is wide folds its inner sidewalk. Eases only those bends.
func _open_bends(pts: PackedVector2Array) -> PackedVector2Array:
	var wide := Array(pts).any(_free_around)
	var least := PackedFloat32Array()
	for turn in 400:
		if turn == 0 or wide and turn % 10 == 0:
			if turn > 0:
				# The points gather where the road bends: spread them out again.
				var even := CityGround.Street.new()
				even.set_line(pts)
				var n := maxi(int(even.long / 4.0), 4)
				pts = PackedVector2Array()
				for k in n + 1:
					pts.append(even.at(even.long * k / n))
			least.clear()
			for p in pts:
				least.append(SWEEPING if _free_around(p) else TIGHTEST)
		var soft := {}
		for k in range(2, pts.size() - 2):
			var one := pts[k] - pts[k - 2]
			var two := pts[k + 2] - pts[k]
			var bend := absf(one.angle_to(two))
			if bend > 0.01 and (one.length() + two.length()) / 2.0 / bend < (least[k] if turn < 60 or least[k] > TIGHTEST else 0.0):
				for m in range(maxi(k - 4, 1), mini(k + 5, pts.size() - 1)):
					soft[m] = true
		if soft.is_empty():
			break
		var next := pts.duplicate()
		for m: int in soft:
			next[m] = pts[m].lerp((pts[m - 1] + pts[m + 1]) / 2.0, 0.6)
		pts = next
	return pts


## Whether hardly any houses stand close by, so that the road can swing wide.
func _free_around(p: Vector2) -> bool:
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


func _smooth_route(_n: int) -> void:
	var first := PackedInt32Array()
	for i in range(int(_open), _route.size()):
		var bend := absf(_bend(i)[2])
		if bend > deg_to_rad(28.0) and (_route[i - 1][0].name != _route[i][0].name or bend > deg_to_rad(50.0)):
			# Out in the open a corner is just another bend.
			if _open and _free_around(_spot[_start_of(i)]):
				continue
			first.append(i)
	first = _calm_turns(first)
	if first.is_empty() or _open:
		first.insert(0, 0)
	for t in first.size():
		var i := first[t]
		var j := first[t + 1] if t + 1 < first.size() else first[0] + _route.size()
		var pts := PackedVector2Array()
		var some := []
		for k in range(i, j):
			var r: Array = _route[k % _route.size()]
			some.append(r)
			var line := _ordered(r)
			pts.append_array(line if k == j - 1 else line.slice(0, -1))
		var whole := CityGround.Street.new()
		whole.set_line(pts)
		var n := maxi(int(whole.long / 4.0), 4)
		var from := pts[0]
		var to := pts[-1]
		# Smoothing what's left after taking out the straight line between both ends keeps the ends where they are.
		var xs := PackedFloat64Array()
		var ys := PackedFloat64Array()
		for k in range(-n, 2 * n + 1):
			var m := -k if k < 0 else 2 * n - k if k > n else k
			var off := (whole.at(whole.long * m / n) - from.lerp(to, float(m) / n)) * (1.0 if m == k else -1.0)
			xs.append(off.x)
			ys.append(off.y)
		xs = _blur(xs, 7.0)
		ys = _blur(ys, 7.0)
		var calm := CityGround.Street.new()
		pts = PackedVector2Array()
		for k in n + 1:
			pts.append(from.lerp(to, float(k) / n) + Vector2(xs[k + n], ys[k + n]))
		calm.set_line(_open_bends(_keep_zigzags(whole, pts)))
		var s := 0.0
		var old := 0.0
		for r: Array in some:
			var c: Chain = r[0]
			old += c.long
			var e := calm.long if r == some[-1] else maxf(calm.project(whole.at(old)), s + 1.0)
			var line := PackedVector2Array([calm.at(s)])
			for k in calm.line.size():
				if calm.runs[k] > s + 0.05 and calm.runs[k] < e - 0.05:
					line.append(calm.line[k])
			line.append(calm.at(e))
			s = e
			line = simplify(line, 0.05)
			if not r[1]:
				line.reverse()
			c.set_line(line)
			_spot[c.a] = line[0]
			_spot[c.b] = line[-1]
	for c in _chains:
		if not c.race:
			var line := c.line.duplicate()
			line[0] = _spot[c.a]
			line[-1] = _spot[c.b]
			c.set_line(line)
	_know_lap()


## The land's height on an even grid, because asking for it point by point is slow.
func _frame_land(_n: int) -> void:
	var box := Rect2(_lap[0], Vector2.ZERO)
	for p in _lap:
		box = box.expand(p)
	box = box.grow(900.0)
	ground.land_from = box.position
	ground.land_cell = 10.0
	ground.land_cols = ceili(box.size.x / 10.0) + 1
	_land_rows = ceili(box.size.y / 10.0) + 1


func _keep_land(y: int) -> void:
	for x in ground.land_cols:
		ground.land.append(_land.call(ground.land_from + Vector2(x, y) * 10.0))


## Gives those summits back.
func _raise_peaks(_n: int) -> void:
	for l: Array in place.get("sights", []):
		if not PEAKS.has(l[0]):
			continue
		var at: Vector2 = l[1]
		var reach: float = PEAKS[l[0]]
		var top := -INF
		for turn in [0, 1]:
			for y in _land_rows:
				for x in ground.land_cols:
					var d := (ground.land_from + Vector2(x, y) * ground.land_cell).distance_to(at)
					var i := y * ground.land_cols + x
					if turn == 0 and d < reach:
						top = maxf(top, ground.land[i])
					elif turn == 1 and d < reach * 2.0:
						ground.land[i] = maxf(ground.land[i], top - maxf(d - 16.0, 0.0) * 1.1)


## In much of the world, heights were measured from above, roofs and all: downtown looks like a hill. Where the land bulges
## above everything within 300 m, it goes down: by up to their height among towers, by little among low houses.
func _drop_towers(_n: int) -> void:
	if place.get("bare_land", false) or not _sloping:
		return
	const STEP := 4       # land cells in one square of 40 m
	const AROUND := 7     # squares
	var cols := ceili(float(ground.land_cols) / STEP)
	var rows := ceili(float(_land_rows) / STEP)
	var tall := PackedFloat32Array()     # the land
	var roofs := PackedFloat32Array()    # how tall its buildings are, times how much of it they cover
	var covered := PackedFloat32Array()
	tall.resize(cols * rows)
	roofs.resize(cols * rows)
	covered.resize(cols * rows)
	for y in rows:
		for x in cols:
			var sum := 0.0
			var many := 0
			for v in range(y * STEP, mini(y * STEP + STEP, _land_rows)):
				for u in range(x * STEP, mini(x * STEP + STEP, ground.land_cols)):
					sum += ground.land[v * ground.land_cols + u]
					many += 1
			tall[y * cols + x] = sum / many
	for h: Array in _houses:
		var at := ((_middle(h[0]) - ground.land_from) / (10.0 * STEP)).floor()
		if at.x >= 0 and at.y >= 0 and at.x < cols and at.y < rows:
			var share := minf(_area(h[0]) / (100.0 * STEP * STEP), 1.0)
			roofs[int(at.y) * cols + int(at.x)] += share * maxf(h[1], 6.0)
			covered[int(at.y) * cols + int(at.x)] += share
	var soften := func(v: PackedFloat32Array) -> float: return (v[0] + 2.0 * v[1] + v[2]) / 4.0
	for turn in 3:
		roofs = _over(roofs, cols, 1, soften)
		covered = _over(covered, cols, 1, soften)
	var low := _over(tall, cols, AROUND, func(v: PackedFloat32Array) -> float: return Array(v).min())
	low = _over(low, cols, AROUND, func(v: PackedFloat32Array) -> float: return Array(v).max())
	var cut := PackedFloat32Array()
	for i in tall.size():
		var high := roofs[i] / maxf(covered[i], 0.01)
		cut.append((tall[i] - low[i]) * 0.85 if place.get("flat", false) else clampf(tall[i] - low[i], 0.0, high * lerpf(0.3, 1.0, smoothstep(12.0, 45.0, high)) * smoothstep(0.03, 0.15, covered[i])))
	cut = _over(cut, cols, 1, soften)
	_lower_land(cut, cols, STEP)
	# What still stands out as a small dome goes even where the map doesn't know how tall the buildings are.
	for i in tall.size():
		tall[i] -= cut[i]
	cut = _domes(tall, cols)
	for i in cut.size():
		cut[i] = maxf(cut[i] - 1.0, 0.0)
	_lower_land(cut, cols, STEP)


## Takes a height for each square away from the land, smoothly from one to the next.
func _lower_land(cut: PackedFloat32Array, cols: int, step: int) -> void:
	var rows := cut.size() / cols
	for y in _land_rows:
		for x in ground.land_cols:
			var f := Vector2((x + 0.5) / step - 0.5, (y + 0.5) / step - 0.5).clamp(Vector2.ZERO, Vector2(cols - 1.001, rows - 1.001))
			var i := int(f.y) * cols + int(f.x)
			var u := f.x - int(f.x)
			ground.land[y * ground.land_cols + x] -= lerpf(lerpf(cut[i], cut[i + 1], u), lerpf(cut[i + cols], cut[i + cols + 1], u), f.y - int(f.y))


## How far each square rises above all that's around it, if it's part of a bulge less than 400 m wide in every direction.
## Real hills are wider, and ridges go on in one direction. Tall blocks and groves of trees don't.
static func _domes(tall: PackedFloat32Array, cols: int) -> PackedFloat32Array:
	var rows := tall.size() / cols
	var base := PackedFloat32Array()
	base.resize(tall.size())
	base.fill(-INF)
	for way: Vector3i in [Vector3i(1, 0, 5), Vector3i(0, 1, 5), Vector3i(1, 1, 3), Vector3i(1, -1, 3)]:
		# The lowest along a line, then the highest of those: what's left is at least as long as the line.
		var line := tall
		for turn in 2:
			var next := PackedFloat32Array()
			next.resize(line.size())
			for y in rows:
				for x in cols:
					var best := line[y * cols + x]
					for k in range(-way.z, way.z + 1):
						var v := line[clampi(y + way.y * k, 0, rows - 1) * cols + clampi(x + way.x * k, 0, cols - 1)]
						best = maxf(best, v) if turn else minf(best, v)
					next[y * cols + x] = best
			line = next
		for i in base.size():
			base[i] = maxf(base[i], line[i])
	# On a mountainside it's a real summit, however pointed: bulges stand on fairly level ground.
	var low := _over(base, cols, 4, func(v: PackedFloat32Array) -> float: return Array(v).min())
	var high := _over(base, cols, 4, func(v: PackedFloat32Array) -> float: return Array(v).max())
	var out := PackedFloat32Array()
	for i in tall.size():
		out.append((tall[i] - base[i]) * (1.0 - smoothstep(25.0, 50.0, high[i] - low[i])))
	return out


## Every number of a grid from the ones up to "reach" beside it, first along rows, then along columns.
static func _over(grid: PackedFloat32Array, cols: int, reach: int, make: Callable) -> PackedFloat32Array:
	var rows := grid.size() / cols
	for down: bool in [false, true]:
		var out := PackedFloat32Array()
		for y in rows:
			for x in cols:
				var some := PackedFloat32Array()
				for k in range(-reach, reach + 1):
					some.append(grid[clampi(y + k, 0, rows - 1) * cols + x] if down else grid[y * cols + clampi(x + k, 0, cols - 1)])
				out.append(make.call(some))
		grid = out
	return grid


# --- How wide streets are: the space between their buildings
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


func _read_house(n: int) -> void:
	var ring: PackedVector2Array = _houses[n][0]
	if to_lap(ring[0]) > SEEN + 60.0 + _size(ring):
		return
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		_walls.put(Rect2(a, Vector2.ZERO).expand(b), PackedVector2Array([a, b]))


## From one corner of its box to the other. A casino can have its first corner 250 m from the race and its door beside it.
static func _size(ring: PackedVector2Array) -> float:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	return box.size.length()


func _measure(n: int) -> void:
	var c := _chains[n]
	var key: Variant = c.name if c.name != "" else c
	for k in maxi(ceili((c.long - 12.0) / 6.0), 0):
		var s := 6.0 + k * 6.0
		var p := c.at(s - 0.5)
		var side := c.side(s)
		var gap := 0.0
		var most := 0.0
		for m: float in [-1.0, 1.0]:
			var to := p + side * m * 22.0
			var hit := 99.0
			for w: PackedVector2Array in _walls.around(Rect2(p, Vector2.ZERO).expand(to)):
				var at: Variant = Geometry2D.segment_intersects_segment(p, to, w[0], w[1])
				if at != null:
					hit = minf(hit, p.distance_to(at))
			gap += hit
			most = maxf(most, hit)
		if most < 90.0:
			if not _found.has(key):
				_found[key] = []
			_found[key].append(gap / 2.0)


func _set_widths(_n: int) -> void:
	var least: float = place.get("least_row", 10.5)
	for c in _chains:
		var some: Array = _found.get(c.name if c.name != "" else c, [])
		var row: float = USUAL.get(c.kind, 6.0)
		if some.size() > 3:
			some.sort()
			var f := 0.35 * (some.size() - 1)
			row = lerpf(some[int(f)], some[mini(int(f) + 1, some.size() - 1)], f - int(f))
		row = clampf(row, 3.2, 14.0)
		if c.race:
			row = maxf(row, least)
		c.row = _r(row, 0.1)
		c.half = c.row - (LEAST_WALK if row > 8.0 else row * 0.25)
	var by_name := {}
	for r: Array in _route:
		var c: Chain = r[0]
		var key: Variant = c.name if c.name != "" else c
		c.row = by_name.get_or_add(key, c.row)
		c.half = c.row - LEAST_WALK
	# A short piece between two wide ones would be a pinch.
	for i in _route.size():
		var c: Chain = _route[i][0]
		if c.apart:
			c.row = least
			c.half = c.row - LEAST_WALK
		elif c.long < 30.0:
			c.row = maxf(c.row, minf((_route[_around(i - 1, _route.size())][0] as Chain).row, (_route[_after(i, _route.size())][0] as Chain).row))
			c.half = c.row - LEAST_WALK
	for c in _chains:
		c.ribbon = _band(c.line, c.row)


static func _band(line: PackedVector2Array, wide: float) -> PackedVector2Array:
	var all := Geometry2D.offset_polyline(line, wide, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)
	var best := PackedVector2Array()
	for p in all:
		if not Geometry2D.is_polygon_clockwise(p) and (best.is_empty() or _area(p) > _area(best)):
			best = p
	return best


# --- How far each crossing stays level along each of its arms
static func _arm(c: Chain, n: int, s: float) -> float:
	return s if c.a == n else c.long - s


static func _across(c: Chain, s: float, wide: float) -> PackedVector2Array:
	var p := c.at(s)
	var side := c.side(s) * wide
	return PackedVector2Array([p - side, p + side])


## How far along this arm until it's clear of the crossing's other streets.
func _clear_of(c: Chain, n: int, walls: bool) -> float:
	var others: Array[PackedVector2Array] = []
	for o: Chain in _at[n]:
		if o != c:
			others.append(o.ribbon if walls else _band(o.line, o.half))
	if others.is_empty():
		return 0.0
	var s := 1.0
	while s < c.long:
		var line := _across(c, _arm(c, n, s), c.row if walls else c.half)
		if not others.any(func(o: PackedVector2Array) -> bool: return not Geometry2D.intersect_polyline_with_polygon(line, o).is_empty()):
			break
		s += 1.0
	return minf(s, c.long)


func _set_level(i: int) -> void:
	var c := _chains[i]
	for e in 2:
		var n := c.a if e == 0 else c.b
		var more := LEAN_LEVEL if not c.race and (_at[n] as Array).any(func(o: Chain) -> bool: return o.race) else _level
		c.level[e] = _clear_of(c, n, true) + more if (_at[n] as Array).size() > 1 else 0.0
		c.paint[e] = _clear_of(c, n, false) + 0.4
		if c.apart:
			c.level[e] = 0.0
			c.paint[e] = 0.0


func _find_turns(_n: int) -> void:
	for i in _route.size() - int(_open):
		var j := (i + 1) % _route.size()
		var c: Chain = _route[i][0]
		var o: Chain = _route[j][0]
		var bend := _bend(j)
		var angle: float = bend[2]
		var n := c.b if _route[i][1] else c.a
		if absf(angle) <= deg_to_rad(28.0) or _open and _free_around(_spot[n]):
			continue
		var size := _reach(angle, (c.half + o.half) / 2.0)
		var radius := size.x
		var reach := size.y
		_turns[n] = [i, bend[0], bend[1], angle, radius, reach]
		var e := 1 if _route[i][1] else 0
		c.level[e] = maxf(c.level[e], reach + 2.0)
		e = 0 if _route[j][1] else 1
		o.level[e] = maxf(o.level[e], reach + 2.0)


## A side street only starts its own slope once it's clear of the whole race, or it would float over it.
func _clear_race(i: int) -> void:
	var c := _chains[i]
	if c.race:
		return
	for e in 2:
		var n := c.a if e == 0 else c.b
		var at: Vector2 = _spot[n]
		var close: Array[PackedVector2Array] = []
		for r: Array in _route:
			var o: Chain = r[0]
			if to_lap(at) < 45.0 and Geometry2D.get_closest_point_to_segment(at, o.line[0], o.line[-1]).distance_to(at) < 60.0 + o.long / 4.0:
				close.append(o.ribbon)
				for m in [o.a, o.b]:
					close.append(CityGround._circle(_spot[m], o.row))
		if not close.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(at, p)):
			continue
		var s := c.level[e]
		while s < c.long:
			var line := _across(c, _arm(c, n, s), c.row)
			if not close.any(func(p: PackedVector2Array) -> bool: return not Geometry2D.intersect_polyline_with_polygon(line, p).is_empty()):
				break
			s += 1.0
		c.level[e] = maxf(c.level[e], minf(s + 0.5, c.long))


# --- Heights
## Streets that run alongside the race, often on another level, get no wider than the room there is. Without any, they go.
func _fit_beside(_n: int) -> void:
	var races := Squares.new(24.0)
	for r: Array in _route:
		var o: Chain = r[0]
		for i in 0 if o.apart else o.line.size() - 1:
			races.put(Rect2(o.line[i], Vector2.ZERO).expand(o.line[i + 1]).grow(o.row + 14.0), [o.line[i], o.line[i + 1], o.row])
	var kept: Array[Chain] = []
	for c in _chains:
		var room := c.row
		if not c.race:
			var s := c.level.x + 1.0
			while s < c.long - c.level.y - 1.0:
				var p := c.at(s)
				for o: Array in races.at(p):
					room = minf(room, Geometry2D.get_closest_point_to_segment(p, o[0], o[1]).distance_to(p) - o[2] - 0.3)
				s += 3.0
		if room < 3.0:
			continue
		if room < c.row:
			c.row = _r(room, 0.1)
			c.half = c.row - (LEAST_WALK if c.row > 8.0 else c.row * 0.25)
			c.ribbon = _band(c.line, c.row)
		kept.append(c)
	if kept.size() < _chains.size():
		_chains = kept
		_gather()


func _set_heights(_n: int) -> void:
	var parent := {}
	for n: int in _at:
		parent[n] = n
	var find := func(n: int) -> int:
		while parent[n] != n:
			n = parent[n]
		return n
	for c in _chains:
		if c.level.x + c.level.y > c.long - 12.0:
			c.level = Vector2(c.long, c.long) / 2.0
			parent[find.call(c.a)] = find.call(c.b)
	var groups := {}
	for n: int in _at:
		var g: int = find.call(n)
		if not groups.has(g):
			groups[g] = []
		groups[g].append(n)
	for g: Array in groups.values():
		var sum := 0.0
		for n: int in g:
			sum += ground.land_at(_spot[n])
		for n: int in g:
			_tall[n] = sum / g.size()
	var held := {}
	if _sloping:
		held = _lean_race()
		# Crossings the race goes over without being linked to them are at its height, too.
		for n: int in _at:
			var p: Vector2 = _spot[n]
			if held.has(n) or to_lap(p) > 20.0:
				continue
			var best := INF
			for r: Array in _route:
				var c: Chain = r[0]
				if c.apart:
					continue
				var s := c.project(p)
				var far := c.at(s).distance_to(p) - c.row
				if far < minf(best, 1.0):
					best = far
					_tall[n] = c.lean[clampi(roundi(s / c.long * (c.lean.size() - 1)), 0, c.lean.size() - 1)]
			if best < INF:
				held[n] = true
		for g: Array in groups.values():
			var near: Array = g.filter(func(n: int) -> bool: return held.has(n))
			if near.is_empty():
				continue
			var sum := 0.0
			for n: int in near:
				sum += _tall[n]
			for n: int in g:
				if not held.has(n):
					_tall[n] = sum / near.size()
	# Level crossings leave less room for the slopes between them. Where that makes one too steep, its ends move closer.
	for turn in 400:
		var calm := true
		for c in _chains:
			var run := c.long - c.level.x - c.level.y
			if run <= 0.5 or not c.lean.is_empty():
				continue
			var most := (run - minf(FOOT, run / 3.0)) * (_steep if c.race else SIDE_STEEP)
			var gap: float = _tall[c.b] - _tall[c.a]
			if absf(gap) <= most + 0.05:
				continue
			var one: Array = groups[find.call(c.a)]
			var two: Array = groups[find.call(c.b)]
			var stuck_one := one.any(func(n: int) -> bool: return held.has(n))
			var stuck_two := two.any(func(n: int) -> bool: return held.has(n))
			if stuck_one and stuck_two:
				continue
			calm = false
			var move := (absf(gap) - most) * 0.4 * signf(gap) * (2.0 if stuck_one or stuck_two else 1.0)
			if not stuck_one:
				for n: int in one:
					_tall[n] += move
			if not stuck_two:
				for n: int in two:
					_tall[n] -= move
		if calm:
			break


## One smooth line over the real land for the whole lap, level only where the race turns.
func _lean_race() -> Dictionary:
	var begins := PackedFloat64Array([0.0])
	for r: Array in _route:
		begins.append(begins[-1] + (r[0] as Chain).long)
	var lap := begins[-1]
	var count := int(lap)
	var gap := lap / count
	var land := PackedFloat64Array()
	var still := PackedByteArray()
	var i := 0
	for k in count:
		var d := k * gap
		while i < _route.size() - 1 and begins[i + 1] <= d:
			i += 1
		var c: Chain = _route[i][0]
		var s := d - begins[i]
		land.append(ground.land_at(c.at(s if _route[i][1] else c.long - s)))
		still.append(0)
	# Tunnels go straight from one mouth to the other, whatever is above.
	for k in _route.size():
		if (_route[k][0] as Chain).tunnel and (_open and k == 0 or not (_route[k - 1][0] as Chain).tunnel):
			var m := k
			while not (_open and m == _route.size() - 1) and (_route[(m + 1) % _route.size()][0] as Chain).tunnel:
				m += 1
			var first := floori(begins[k] / gap) - 2
			var last := ceili((begins[m % _route.size() + 1] + (lap if m >= _route.size() else 0.0)) / gap) + 2
			var one := land[_around(first, count)]
			var two := land[_around(last, count)]
			for d in range(first, last + 1):
				land[_around(d, count)] = lerpf(one, two, float(d - first) / (last - first))
	# So do bridges, and where something passes below them, they rise to make room, with ramps on both sides.
	for k in _route.size():
		if (_route[k][0] as Chain).deck and (_open and k == 0 or not (_route[k - 1][0] as Chain).deck):
			var m := k
			while m - k < _route.size() - 1 and not (_open and m == _route.size() - 1) and (_route[(m + 1) % _route.size()][0] as Chain).deck:
				m += 1
			var first := floori(begins[k] / gap)
			var last := ceili((begins[m % _route.size() + 1] + (lap if m >= _route.size() else 0.0)) / gap)
			# At its ends the measured land may already drop into what it crosses.
			var one := -INF
			var two := -INF
			for d in range(0, 21, 4):
				one = maxf(one, land[_around(first - d, count)])
				two = maxf(two, land[_around(last + d, count)])
			for d in range(first - 20, last + 21):
				var y := lerpf(one, two, clampf(float(d - first) / maxi(last - first, 1), 0.0, 1.0))
				# A long one runs over land that isn't level: never into it.
				land[_around(d, count)] = maxf(y, land[_around(d, count)] + 1.5 if d > first + 25 and d < last - 25 else y) if d >= first and d <= last else maxf(land[_around(d, count)], y - 0.1 * (first - d if d < first else d - last))
	for at: Array in _below_decks(begins, gap):
		for d in range(-110, 111):
			var j: int = at[0] + d
			if not _open or j >= 0 and j < count:
				land[_around(j, count)] = maxf(land[_around(j, count)], at[1] - 0.085 * maxf(absf(d * gap) - 16.0, 0.0))
	# No street is this steep: the heights are wrong there. Bumps lose what sticks out.
	const STEEPEST := 0.3
	for turn in 2:
		for k in count:
			land[k] = minf(land[k], land[_around(k - 1, count)] + STEEPEST * gap)
		for k in range(count - 1, -1, -1):
			land[k] = minf(land[k], land[_after(k, count)] + STEEPEST * gap)
	# Country roads follow the hillside gently. What was measured there also holds the slopes above and below them.
	const GENTLE := 0.15
	var rural := PackedByteArray()
	i = 0
	for k in count:
		while i < _route.size() - 1 and begins[i + 1] <= k * gap:
			i += 1
		var c: Chain = _route[i][0]
		var s := k * gap - begins[i]
		rural.append(int(not c.apart and _in_country(c.at(s if _route[i][1] else c.long - s))))
	if rural.has(1):
		var high := land.duplicate()
		var low := land.duplicate()
		for turn in 2:
			for k in count:
				var most := (GENTLE if rural[k] else STEEPEST) * gap
				low[k] = minf(low[k], low[_around(k - 1, count)] + most)
				high[k] = maxf(high[k], high[_around(k - 1, count)] - most)
			for k in range(count - 1, -1, -1):
				var most := (GENTLE if rural[k] else STEEPEST) * gap
				low[k] = minf(low[k], low[_after(k, count)] + most)
				high[k] = maxf(high[k], high[_after(k, count)] - most)
		for k in count:
			if rural[k]:
				land[k] = (low[k] + high[k]) / 2.0
	# Corners are level all the way, however short the blocks beside them are.
	for k in _route.size():
		if _turns.has(_start_of(k)):
			var reach: float = _turns[_start_of(k)][5] + 2.0
			for m in range(ceili((begins[k] - reach) / gap), floori((begins[k] + reach) / gap) + 1):
				still[_around(m, count)] = 1
	var calm := _settle(land, still, _open)
	# Level corners squeeze the climbs between them. Where one gets too steep, the land around it evens out.
	const MOST := 0.38     # CityTiles.broken turns away 0.4
	for turn in 12:
		var steep := PackedByteArray()
		steep.resize(count)
		var found := false
		for k in count:
			if absf(calm[_around(k + 10, count)] - calm[k]) > MOST * 10.0 * gap:
				found = true
				for m in range(-50, 61):
					steep[_around(k + m, count)] = 1
		if not found:
			break
		var sums := PackedFloat64Array([0.0])
		for k in count + 81:
			sums.append(sums[-1] + land[_around(k - 40, count)])
		for k in count:
			if steep[k]:
				land[k] = (sums[k + 81] - sums[k]) / 81.0
		calm = _settle(land, still, _open)
	var held := {}
	for k in _route.size():
		var c: Chain = _route[k][0]
		var many := maxi(int(c.long / 2.0), 2)
		for m in many + 1:
			var s := c.long * m / many
			var f := (begins[k] + (s if _route[k][1] else c.long - s)) / gap
			c.lean.append(lerpf(calm[_around(int(f), count)], calm[_around(int(f) + 1, count)], f - int(f)))
		_tall[c.a] = c.lean[0]
		_tall[c.b] = c.lean[-1]
		held[c.a] = true
		held[c.b] = true
	return held


## Where other streets pass under the race's bridges, and how high the race must be there.
func _below_decks(begins: PackedFloat64Array, gap: float) -> Array:
	var out_p := []
	for k in _route.size():
		var c: Chain = _route[k][0]
		if not c.deck:
			continue
		for o in _chains:
			if o == c or o.apart:
				continue
			# A street that leads onto the bridge can still come back under it further on, as loop ramps do.
			var ends := [c.a, c.b].filter(func(n: int) -> bool: return n == o.a or n == o.b)
			for i in c.line.size() - 1:
				for j in o.line.size() - 1:
					var hit: Variant = Geometry2D.segment_intersects_segment(c.line[i], c.line[i + 1], o.line[j], o.line[j + 1])
					if hit != null and ends.all(func(n: int) -> bool: return (_spot[n] as Vector2).distance_to(hit) > 20.0):
						var s := c.runs[i] + c.line[i].distance_to(hit)
						out_p.append([int((begins[k] + (s if _route[k][1] else c.long - s)) / gap), ground.land_at(hit) + ROOM_BELOW])
	return out_p


## Bridges that cross over the race: high enough where they do, with ramps down to the land.
func _raise_overs() -> void:
	for o: Array in place.get("overs", []):
		var line: PackedVector2Array = o[0]
		var s := Chain.new()
		s.set_line(line)
		s.half = 5.4
		s.row = 6.0
		s.deck = true
		var many := maxi(int(s.long / 2.0), 4)
		var step := s.long / many
		var land := PackedFloat32Array()
		var need := PackedFloat32Array()
		var race := PackedFloat32Array()      # its height below, where it passes
		for k in many + 1:
			var p := s.at(k * step)
			land.append(ground.land_at(p))
			race.append(-INF)
			for r: Array in _route:
				var c: Chain = r[0]
				if c.tunnel:
					continue
				var q := c.project(p)
				if c.at(q).distance_to(p) < c.row + s.row + 1.0:
					race[k] = maxf(race[k], c.rise(q))
			need.append(race[k] + ROOM_BELOW)
		# An end that lies on the race, where a ramp joins it, goes.
		var from := 0
		var to := many
		while from < many and race[from] > -INF:
			from += 1
		while to > 0 and race[to] > -INF:
			to -= 1
		if to - from < 12:
			continue
		var tall := PackedFloat32Array()
		var over := false
		for k in many + 1:
			var y := land[k]
			for j in range(from, to + 1):
				if race[j] > -INF:
					over = true
					y = maxf(y, need[j] - 0.09 * absf(k - j) * step)
			tall.append(y)
		if not over:
			continue
		# Rounded off, but never lower over the race.
		for turn in 6:
			var soft := tall.duplicate()
			for k in range(1, many):
				soft[k] = maxf((tall[k - 1] + 2.0 * tall[k] + tall[k + 1]) / 4.0, need[k])
			tall = soft
		while from < to and race[from] == -INF and tall[from + 1] - land[from + 1] < 0.4:
			from += 1
		while to > from and race[to] == -INF and tall[to - 1] - land[to - 1] < 0.4:
			to -= 1
		if to - from < 12:
			continue
		# A stub that breaks off up in the air, right beside the race, looks worse than nothing.
		var stub := false
		for e: Array in [[from, 1], [to, -1]]:
			if tall[e[0]] - land[e[0]] > 1.2:
				for k in 13:
					stub = stub or race[clampi(e[0] + k * e[1], 0, many)] > -INF
		if stub:
			continue
		var bit := PackedVector2Array()
		for k in range(from, to + 1):
			bit.append(s.at(k * step))
		s.set_line(bit)
		s.tall = tall.slice(from, to + 1)
		s.stops = PackedFloat32Array()
		for k in range(0, to - from + 1, 2):
			s.stops.append(s.long * k / (to - from))
		s.ribbon = _band(s.line, s.row)
		_overs.append(s)
	ground.streets.append_array(_overs)


## Everything with a surface over the ground: the race's own bridges, and those that cross it.
func _decks() -> Array[Chain]:
	var all := _overs.duplicate()
	for r: Array in _route:
		if (r[0] as Chain).deck:
			all.append(r[0])
	return all


## Takes away what would stick out of a bridge above it.
func _clear_decks() -> void:
	var near := Squares.new(24.0)
	for c in _decks():
		for i in c.line.size() - 1:
			near.put(Rect2(c.line[i], Vector2.ZERO).expand(c.line[i + 1]).grow(c.row + 2.0), [c, i])
	if near.held.is_empty():
		return
	var free := func(p: Vector2, y: float, tall: float) -> bool:
		for n: Array in near.at(p):
			var c: Chain = n[0]
			var i: int = n[1]
			var q := Geometry2D.get_closest_point_to_segment(p, c.line[i], c.line[i + 1])
			if q.distance_to(p) < c.row + 1.5:
				var above := c.rise(c.runs[i] + q.distance_to(c.line[i]))
				if above > y + 0.5 and above - 1.3 < y + tall:
					return false
		return true
	_trees = _trees.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[2], 8.0))
	_lamps = _lamps.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[4], 8.5))
	_props = _props.filter(func(t: Array) -> bool: return free.call(Vector2(t[1], t[2]), t[4], 4.0))
	_parked = _parked.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[4], 2.2))
	_crowds = _crowds.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[4], 2.4))
	_signals = _signals.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[6] if t.size() > 6 else ground.ground(Vector2(t[0], t[1])), 7.0))


## The smoothest line that stays close to the land and is level where it must be: a beam laid over it.
## Goes round the lap, so it's solved with some of the lap repeated at both ends.
static func _settle(land: PackedFloat64Array, still: PackedByteArray, open := false) -> PackedFloat64Array:
	const STIFF := 50625.0
	const FLAT := 1.0e7
	var lap := land.size()
	var more := mini(300, lap)
	var n := lap + 2 * more
	var d0 := PackedFloat64Array()
	var d1 := PackedFloat64Array()
	var d2 := PackedFloat64Array()
	var y := PackedFloat64Array()
	for a: PackedFloat64Array in [d0, d1, d2, y]:
		a.resize(n)
	for i in n:
		y[i] = land[clampi(i - more, 0, lap - 1) if open else posmod(i - more, lap)]
		d0[i] += 1.0
		if i < n - 1 and still[clampi(i - more, 0, lap - 1) if open else posmod(i - more, lap)]:
			d0[i] += FLAT
			d0[i + 1] += FLAT
			d1[i] -= FLAT
		if i < n - 2:
			d0[i] += STIFF
			d0[i + 1] += 4.0 * STIFF
			d0[i + 2] += STIFF
			d1[i] -= 2.0 * STIFF
			d1[i + 1] -= 2.0 * STIFF
			d2[i] += STIFF
	# A symmetric matrix with two bands beside its middle: L D L', then back.
	var l1 := PackedFloat64Array()
	var l2 := PackedFloat64Array()
	l1.resize(n)
	l2.resize(n)
	for i in n:
		if i >= 1:
			d0[i] -= l1[i - 1] * l1[i - 1] * d0[i - 1]
			y[i] -= l1[i - 1] * y[i - 1]
		if i >= 2:
			d0[i] -= l2[i - 2] * l2[i - 2] * d0[i - 2]
			y[i] -= l2[i - 2] * y[i - 2]
		if i < n - 1:
			l1[i] = (d1[i] - (l1[i - 1] * l2[i - 1] * d0[i - 1] if i >= 1 else 0.0)) / d0[i]
		if i < n - 2:
			l2[i] = d2[i] / d0[i]
	for i in range(n - 1, -1, -1):
		y[i] /= d0[i]
		if i < n - 1:
			y[i] -= l1[i] * y[i + 1]
		if i < n - 2:
			y[i] -= l2[i] * y[i + 2]
	return y.slice(more, more + lap)


## How long the bends are at both ends of a slope.
func _softness(c: Chain) -> Vector2:
	var run := c.long - c.level.x - c.level.y
	var top := minf(CREST, run / 3.0)
	var foot := minf(FOOT, run / 3.0)
	return Vector2(foot, top) if _tall[c.b] >= _tall[c.a] else Vector2(top, foot)


func _plain_rise(c: Chain, s: float) -> float:
	var a := c.level.x
	var b := c.long - c.level.y
	var ha: float = _tall[c.a]
	var hb: float = _tall[c.b]
	var run := b - a
	if _sloping and run <= 0.5:
		return lerpf(ha, hb, clampf(s / c.long, 0.0, 1.0))
	if run <= 0.5 or s <= a:
		return ha if s <= a else hb
	if s >= b:
		return hb
	var soft := _softness(c)
	var d := s - a
	var pace := 1.0 / (run - (soft.x + soft.y) / 2.0)
	var t := pace * (d - soft.x / 2.0)
	if d < soft.x:
		t = pace * d * d / (2.0 * soft.x)
	elif d > run - soft.y:
		t = 1.0 - pace * (run - d) * (run - d) / (2.0 * soft.y)
	return lerpf(ha, hb, t)


## A long street can go over a hill between its crossings, such as where only stairs cross it.
func _find_hill(i: int) -> void:
	var c := _chains[i]
	var a := c.level.x
	var b := c.long - c.level.y
	if c.lean.is_empty() and b - a >= 60.0:
		var n := int((b - a) / 2.0) + 1
		var most := (_steep if c.race else SIDE_STEEP) * 0.95
		var want := PackedFloat64Array()
		var worst := 0.0
		for k in n:
			var s := lerpf(a, b, float(k) / (n - 1))
			var real := ground.land_at(c.at(s))
			worst = maxf(worst, absf(real - _plain_rise(c, s)))
			var up := minf(_tall[c.a] + most * (s - a), _tall[c.b] + most * (b - s))
			var down := maxf(_tall[c.a] - most * (s - a), _tall[c.b] - most * (b - s))
			want.append(clampf(real, down, maxf(up, down)))
		if worst >= 2.5:
			var off := PackedFloat64Array()
			for k in range(-(n - 1), 2 * n - 1):
				var m := -k if k < 0 else 2 * (n - 1) - k if k > n - 1 else k
				off.append((want[m] - lerpf(want[0], want[-1], float(m) / (n - 1))) * (1.0 if m == k else -1.0))
			off = _blur(off, 2.5)
			for k in n:
				c.hill.append(lerpf(want[0], want[-1], float(k) / (n - 1)) + off[k + n - 1])
	var many := maxi(ceili(c.long), 1)
	for k in many + 1:
		c.tall.append(_r(_rise(c, c.long * k / many)))
	c.stops = _stops(c)


static func _pick(v: PackedFloat32Array, f: float) -> float:
	f = clampf(f, 0.0, 1.0) * (v.size() - 1)
	var i := mini(int(f), v.size() - 2)
	return lerpf(v[i], v[i + 1], f - i)


func _rise(c: Chain, s: float) -> float:
	if not c.lean.is_empty():
		return _pick(c.lean, s / c.long)
	var a := c.level.x
	var b := c.long - c.level.y
	if not c.hill.is_empty() and s > a and s < b:
		return _pick(c.hill, (s - a) / (b - a))
	return _plain_rise(c, s)


## Streets that leave the race at a sharp angle run beside it for a while. Until they part they climb and drop together,
## or one would hang over the other.
func _follow_race(_n: int) -> void:
	if not _sloping:
		return
	const PARTED := 16.0     # this far apart, a street is on its own
	var races := Squares.new(24.0)
	for r: Array in _route:
		var o: Chain = r[0]
		for i in 0 if o.apart else o.line.size() - 1:
			races.put(Rect2(o.line[i], Vector2.ZERO).expand(o.line[i + 1]).grow(o.row + 15.0 + PARTED), [o, i])
	# How much a spot belongs to the race, from 1 to 0, and the race's height there.
	var pull := func(p: Vector2, row: float) -> Vector2:
		var best := INF
		var y := 0.0
		for s: Array in races.at(p):
			var o: Chain = s[0]
			var i: int = s[1]
			var q := Geometry2D.get_closest_point_to_segment(p, o.line[i], o.line[i + 1])
			var d := q.distance_to(p) - o.row
			if d < best:
				best = d
				y = o.rise(o.runs[i] + q.distance_to(o.line[i]))
		return Vector2(1.0 - smoothstep(0.0, PARTED, best - row), y) if best < INF else Vector2.ZERO
	var on := {}         # how much each crossing belongs to the race
	var moved := {}      # how far it moves up or down
	var queue := []
	for r: Array in _route:
		for n: int in [r[0].a, r[0].b]:
			if not on.has(n):
				on[n] = 1.0
				moved[n] = 0.0
				queue.append(n)
	var walks := {}
	while not queue.is_empty():
		var n: int = queue.pop_front()
		for c: Chain in _at[n]:
			if c.race:
				continue
			var many := c.tall.size() - 1
			var left: float = on[n]
			var walk := PackedFloat32Array()
			walk.resize(many + 1)
			for k in many + 1:
				var i := k if c.a == n else many - k
				var here: Vector2 = pull.call(c.at(c.long * i / many), c.row)
				# At the crossing itself they still lie on top of each other.
				left = minf(left, here.x)
				walk[i] = left
				if left <= 0.0:
					break
			if not walks.has(c):
				walks[c] = walk
			else:
				for i in many + 1:
					walks[c][i] = maxf(walks[c][i], walk[i])
			var far := c.other(n)
			if left > on.get(far, 0.0) + 0.001:
				var to: Vector2 = pull.call(_spot[far], c.row)
				on[far] = left
				moved[far] = left * (to.y - (c.tall[-1] if c.a == n else c.tall[0]))
				queue.append(far)
	# Crossings just out of its reach come along part of the way, or a short street would make up the whole difference.
	const FADE := 80.0
	var asked := moved.duplicate()
	for turn in 6:
		var calm := true
		for c in _chains:
			if c.race or c.long >= FADE:
				continue
			for n: int in [c.a, c.b]:
				var far := c.other(n)
				var free: float = 1.0 - maxf(on.get(far, 0.0), pull.call(_spot[far], c.row).x)
				var want: float = asked.get(far, 0.0) + free * moved.get(n, 0.0) * (1.0 - c.long / FADE)
				if absf(want) > absf(moved.get(far, 0.0)) + 0.02:
					moved[far] = want
					calm = false
		if calm:
			break
	for c: Chain in _chains:
		if c.race or not (moved.has(c.a) or moved.has(c.b)):
			continue
		var many := c.tall.size() - 1
		var off := PackedFloat32Array()
		for i in many + 1:
			var w: float = walks[c][i] if walks.has(c) else 0.0
			off.append(w * (pull.call(c.at(c.long * i / many), c.row).y - c.tall[i]) if w > 0.0 else 0.0)
		# Both ends meet the other streets there.
		var gap := Vector2(moved.get(c.a, 0.0) - off[0], moved.get(c.b, 0.0) - off[-1])
		var ease := minf(c.long, 40.0)
		var bends := PackedFloat32Array()
		for i in many + 1:
			var s := c.long * i / many
			var add := off[i] + gap.x * maxf(1.0 - s / ease, 0.0) + gap.y * maxf(1.0 - (c.long - s) / ease, 0.0)
			if c.long < FADE:
				# A short street would spring back to its old height between two ends that moved.
				var even := lerpf(moved.get(c.a, 0.0), moved.get(c.b, 0.0), s / c.long)
				var beside: float = smoothstep(0.6, 1.0, walks[c][i]) if walks.has(c) else 0.0
				add = lerpf(minf(add, even) if even < 0.0 else maxf(add, even), add, beside)
			c.tall[i] = _r(c.tall[i] + add)
			if absf(add) > 0.03 and i % 3 == 0:
				bends.append(s)
		if not bends.is_empty():
			bends.append_array(c.stops)
			bends.sort()
			c.stops = PackedFloat32Array()
			for s in bends:
				if c.stops.is_empty() or s - c.stops[-1] > 0.05:
					c.stops.append(_r(s))
			c.stops[-1] = c.long


## Two side streets close together at different heights would lie over each other. The one that leads to the race stays,
## the other gets as narrow as the room beside it. If that's less than half of it, it goes.
func _part_stacked(_n: int) -> void:
	var sides: Array[Chain] = _chains.filter(func(c: Chain) -> bool: return not c.race)
	var joined := {}
	for r: Array in _route:
		joined[r[0].a] = true
		joined[r[0].b] = true
	var rank := func(c: Chain) -> float: return c.long + (10000.0 if joined.has(c.a) or joined.has(c.b) else 0.0)
	sides.sort_custom(func(c: Chain, d: Chain) -> bool: return rank.call(c) > rank.call(d))
	var there := Squares.new(24.0)
	var gone := {}
	for c in sides:
		var room := c.row
		var s := 1.0
		while s < c.long - 1.0:
			var p := c.at(s)
			var end := s < c.level.x + 1.0 or s > c.long - c.level.y - 1.0
			for other: Array in there.at(p):
				var o: Chain = other[0]
				var i: int = other[1]
				# Streets that meet there lie over each other at their ends.
				if end and (o.a == c.a or o.b == c.a or o.a == c.b or o.b == c.b):
					continue
				var q := Geometry2D.get_closest_point_to_segment(p, o.line[i], o.line[i + 1])
				var d := q.distance_to(p) - o.row - 0.3
				if d < room and absf(o.rise(o.runs[i] + q.distance_to(o.line[i])) - c.rise(s)) > (1.5 if end else 0.6):
					room = d
			s += 3.0
		if room < maxf(c.row / 2.0, 3.0):
			gone[c] = true
			continue
		if room < c.row:
			c.row = _r(room, 0.1)
			c.half = c.row - (LEAST_WALK if c.row > 8.0 else c.row * 0.25)
			c.ribbon = _band(c.line, c.row)
		for i in c.line.size() - 1:
			there.put(Rect2(c.line[i], Vector2.ZERO).expand(c.line[i + 1]).grow(c.row + 14.0), [c, i])
	if not gone.is_empty():
		_chains = _chains.filter(func(c: Chain) -> bool: return not gone.has(c))
		_gather()


## The straight part of a side street is laid at its own height. It starts where no other one at another height lies
## under it any more: until there, the ground goes from one to the other.
func _shorten_straights(_n: int) -> void:
	if not _sloping:
		return
	var there := Squares.new(24.0)
	for c in _chains:
		if not c.race:
			for i in c.line.size() - 1:
				there.put(Rect2(c.line[i], Vector2.ZERO).expand(c.line[i + 1]).grow(c.row + 1.0), [c, i])
	var clear := func(c: Chain, s: float) -> bool:
		var side := c.side(s)
		for m: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var p := c.at(s) + side * c.row * m
			for other: Array in there.at(p):
				var o: Chain = other[0]
				if o == c:
					continue
				var i: int = other[1]
				var q := Geometry2D.get_closest_point_to_segment(p, o.line[i], o.line[i + 1])
				if q.distance_to(p) < o.row and absf(o.rise(o.runs[i] + q.distance_to(o.line[i])) - c.rise(s)) > 0.06:
					return false
		return true
	for c in _chains:
		if c.race:
			continue
		var from := c.level.x
		var to := c.long - c.level.y
		while from < to and not clear.call(c, from):
			from += 1.5
		while to > from and not clear.call(c, to):
			to -= 1.5
		c.level = Vector2(from, c.long - to) if to - from > 3.0 else Vector2(c.long, c.long) / 2.0


## The land makes way for the race's bridges, also where a hillside leans over them from one side.
func _dig_decks(_n: int) -> void:
	const BELOW := 1.7
	for r: Array in _route:
		var c: Chain = r[0]
		if not c.deck:
			continue
		var reach := c.row + 20.0
		var s := 0.0
		while s <= c.long:
			var p := c.at(s)
			var top := c.rise(s) - BELOW
			var from := Vector2i(((p - Vector2.ONE * reach - ground.land_from) / ground.land_cell).ceil())
			var to := Vector2i(((p + Vector2.ONE * reach - ground.land_from) / ground.land_cell).floor())
			for y in range(maxi(from.y, 0), mini(to.y, _land_rows - 1) + 1):
				for x in range(maxi(from.x, 0), mini(to.x, ground.land_cols - 1) + 1):
					var d := (ground.land_from + Vector2(x, y) * ground.land_cell).distance_to(p) - c.row - 11.0
					var i := y * ground.land_cols + x
					ground.land[i] = minf(ground.land[i], top + maxf(d, 0.0) * 0.9)
			s += 4.0


## Squares with hardly any houses around them are open country.
func _find_country(_n: int) -> void:
	const SIDE := CityGround.TILE * 4.0
	const AROUND := 2
	const FEW := 14
	if place.get("paved", false):
		return
	var homes := _homes
	for h: Array in _houses:
		var c := Vector2i((h[0][0] / SIDE).floor())
		homes[c] = homes.get(c, 0) + 1 + int(_area(h[0]) / 300.0)     # a palace counts for many
	var done := {}
	for q in _lap_dots:
		var mid := Vector2i((q / SIDE).floor())
		for x in range(-6, 7):
			for y in range(-6, 7):
				var c := mid + Vector2i(x, y)
				if done.has(c):
					continue
				done[c] = true
				var many := 0
				for u in range(-AROUND, AROUND + 1):
					for v in range(-AROUND, AROUND + 1):
						many += homes.get(c + Vector2i(u, v), 0)
				if many <= FEW:
					ground.wild[c] = true
	# A park or a wide square doesn't make a city race a country one.
	if Array(_lap_dots).filter(_in_country).size() < _lap_dots.size() * 0.15:
		ground.wild.clear()


func _in_country(p: Vector2) -> bool:
	return ground.wild.has(Vector2i((p / (CityGround.TILE * 4.0)).floor()))


## Out in the country, bends lean toward their inside. Where other streets meet the race it's level, so they fit together.
func _bank_race(_n: int) -> void:
	const STEP := 2.0
	const REACH := 4        # steps on both sides that tell how sharp the bend is
	const EASE := 26.0
	const PER_BEND := 8.0    # life-size bends are wider than those of the smaller tracks Track leans by itself
	if ground.wild.is_empty():
		return
	var spots: Array = []       # [street, how far along it, whether it's driven from its start]
	var at := PackedVector2Array()
	var level := PackedByteArray()
	for r: Array in _route:
		var c: Chain = r[0]
		var many := maxi(int(c.long / STEP), 2)
		for k in many:
			var s := c.long * k / many
			if not r[1]:
				s = c.long - s
			spots.append([c, s, r[1]])
			at.append(c.at(s))
			var room := func(e: int) -> float: return c.level[e] if (_at[c.a if e == 0 else c.b] as Array).size() > 2 or _turns.has(c.a if e == 0 else c.b) else 0.0
			level.append(int(c.apart or s < room.call(0) + 1.0 and room.call(0) > 0.0 or s > c.long - room.call(1) - 1.0 and room.call(1) > 0.0 or not _in_country(at[-1])))
	var n := at.size()
	if n < 40:
		return
	var bends := PackedFloat32Array()
	for i in n:
		var one := at[i] - at[_around(i - REACH, n)]
		var two := at[_around(i + REACH, n)] - at[i]
		# To the left is above zero, and there the right side goes up.
		var bend := -one.angle_to(two) if one.length() > 0.5 and two.length() > 0.5 else 0.0
		bends.append(clampf(bend / (REACH * STEP) * PER_BEND, -Track.MAX_BANK, Track.MAX_BANK))
	for turn in 3:
		var sum := 0.0
		var soft := PackedFloat32Array()
		for k in range(-9, 10):
			sum += bends[_around(k, n)]
		for i in n:
			soft.append(sum / 19.0)
			sum += bends[_around(i + 10, n)] - bends[_around(i - 9, n)]
		bends = soft
	# How far the nearest level place is, both ways.
	var free := PackedFloat32Array()
	for i in n:
		free.append(0.0 if level[i] or _open and (i < 40 or i > n - 20) else 1e6)
	for turn in 2:
		for i in n:
			free[i] = minf(free[i], free[_around(i - 1, n)] + STEP)
		for i in range(n - 1, -1, -1):
			free[i] = minf(free[i], free[_around(i + 1, n)] + STEP)
	var done := {}
	for i in n:
		var c: Chain = spots[i][0]
		var lean := bends[i] * smoothstep(0.0, EASE, free[i])
		if not done.has(c):
			done[c] = []
		done[c].append([spots[i][1], lean * (1.0 if spots[i][2] else -1.0)])
	for c: Chain in done:
		var some: Array = done[c]
		if some.all(func(v: Array) -> bool: return absf(v[1]) < 0.002):
			continue
		if some[0][0] > some[-1][0]:
			some.reverse()
		# Evenly spaced along the street, with its missing end like the sample before it.
		var many := some.size()
		c.cant.resize(many + 1)
		for k in many + 1:
			c.cant[k] = some[clampi(k if some[0][0] < 0.01 else k - 1, 0, many - 1)][1]
		if some[0][0] < 0.01:
			c.cant[many] = c.cant[many - 1] if absf(c.cant[many - 1]) > 0.01 else 0.0
		# The inside edge stays where it was, and everything else rises.
		var tall := PackedFloat32Array()
		var count := maxi(int(c.long), 2)
		for k in count + 1:
			var s := c.long * k / count
			tall.append(_r(c.rise(s) + absf(c.tilt(s)) * c.row))
		c.tall = tall
		var stops := Array(c.stops)
		for k in int(c.long / 3.0):
			if absf(c.tilt(k * 3.0)) > 0.002 or absf(c.tilt(k * 3.0 + 3.0)) > 0.002:
				stops.append(_r(k * 3.0))
		stops.sort()
		c.stops = PackedFloat32Array()
		for v: float in stops:
			if c.stops.is_empty() or v - c.stops[-1] > 0.05:
				c.stops.append(v)


## Where a street's surface has to bend.
func _stops(c: Chain) -> PackedFloat32Array:
	var a := c.level.x
	var b := c.long - c.level.y
	var all := c.runs.duplicate()
	if not c.lean.is_empty():
		var many := maxi(int(c.long / 3.0), 2)
		for k in many + 1:
			all.append(c.long * k / many)
	if b - a > 0.5:
		var soft := _softness(c)
		for k in 5:
			all.append(a + soft.x * k / 4.0)
			all.append(b - soft.y * k / 4.0)
		for k in range(0, c.hill.size(), 3):
			all.append(lerpf(a, b, float(k) / (c.hill.size() - 1)))
	else:
		all.append(c.long / 2.0)
	all.sort()
	var out_s := PackedFloat32Array()
	for v in all:
		if out_s.is_empty() or v - out_s[-1] > 0.05:
			out_s.append(_r(v))
	out_s[-1] = c.long
	return out_s


func _index(_n: int) -> void:
	ground.blend = LEAN_LEVEL - 1.0
	ground.streets.assign(_chains)
	_raise_overs()
	ground.route = _lap
	ground.seen = SEEN - 15.0
	for n: int in _at:
		if (_at[n] as Array).size() > 1 and not (_at[n].size() == 2 and _at[n].any(func(c: Chain) -> bool: return c.apart)):
			var half := 0.0
			var row := 0.0
			for c: Chain in _at[n]:
				half = maxf(half, c.half)
				row = maxf(row, c.row)
			ground.add_crossing(_spot[n], half, row)
	for ring: PackedVector2Array in _extra.get("parks", []):
		if to_lap(_middle(ring)) < SEEN + sqrt(_area(ring)):
			ground.parks.append(ring)
	ground.index()
	_pour_water()


## Water in 24 m squares, a good step below the lowest street beside it.
func _pour_water() -> void:
	const CELL := CityGround.TILE * 2.0
	var bodies: Array = _extra.get("water", [])
	var boxes: Array[Rect2] = []
	var level := PackedFloat32Array()
	var shore := PackedFloat32Array()
	var at_sea := {}
	# Where the race dives under a bridge, the sea has to be lower still.
	for r: Array in _route:
		var c: Chain = r[0]
		var s := 0.0
		while s < c.long:
			_sea = minf(_sea, c.rise(s) - 1.6)
			s += 5.0
	var edges: Array[PackedVector2Array] = []
	for w: Array in bodies:
		var box := Rect2(w[0][0], Vector2.ZERO)
		var low := INF
		for i in w[0].size():
			var a: Vector2 = w[0][i]
			var b: Vector2 = w[0][(i + 1) % w[0].size()]
			box = box.expand(a)
			for k in maxi(int(a.distance_to(b) / 15.0), 1):
				var p := a.lerp(b, k / maxf(int(a.distance_to(b) / 15.0), 1.0))
				if to_lap(p) < 90.0:
					low = minf(low, ground.ground(p))
		if low == INF:      # away from the race: as low as its shore, once
			for p: Vector2 in w[0]:
				if to_lap(p) < 400.0:
					low = minf(low, ground.land_at(p))
			shore.append(low)
			low = INF
		else:
			shore.append(INF)
		boxes.append(box)
		level.append(low)
		var wide: Array[PackedVector2Array] = Geometry2D.offset_polygon(w[0], 1.5)
		edges.append(wide[0] if not wide.is_empty() else w[0])
	# The map's tiles cut water apart. What belongs together is level.
	for turn in 4:
		for i in bodies.size():
			for k in i:
				if level[i] != level[k] and boxes[i].grow(1.0).intersects(boxes[k]) and not Geometry2D.intersect_polygons(edges[i], edges[k]).is_empty():
					level[i] = minf(level[i], level[k])
					level[k] = level[i]
	for i in bodies.size():
		if level[i] == INF:
			level[i] = shore[i]
		if level[i] < 1.6:
			level[i] = _sea + 1.35
			at_sea[i] = true
	var squares := {}
	for p in _lap_dots:
		var mid := Vector2i((p / CELL).floor())
		if not squares.has(mid):
			squares[mid] = 2
	for mid: Vector2i in squares.keys():
		for x in range(-6, 7):
			for y in range(-6, 7):
				squares[mid + Vector2i(x, y)] = 1
	for i in bodies.size():
		if level[i] == INF:
			# Its whole outline is far away. Still one level for all of it: that of its lowest place here.
			for t: Vector2i in squares:
				var mid := (Vector2(t) + Vector2(0.5, 0.5)) * CELL
				if boxes[i].has_point(mid) and Geometry2D.is_point_in_polygon(mid, bodies[i][0]):
					level[i] = minf(level[i], ground.land_at(mid))
		for t: Vector2i in squares:
			var r := Rect2(Vector2(t) * CELL, Vector2(CELL, CELL))
			if boxes[i].intersects(r):
				_cut_water(r, bodies[i], level[i] if level[i] < INF else ground.land_at(r.get_center()), at_sea.has(i))


func _cut_water(r: Rect2, body: Array, y: float, sea: bool) -> void:
	var some: Array[PackedVector2Array] = Geometry2D.intersect_polygons(CityGround._square(r), body[0])
	for hole: PackedVector2Array in body[1]:
		some = CityGround._without(some, hole)
	if CityGround._holed(some) and r.size.x > 2.0:
		for k in 4:
			_cut_water(Rect2(r.position + r.size / 2.0 * Vector2(k % 2, k / 2), r.size / 2.0), body, y, sea)
		return
	# Along a high bank, the river is as low as in its middle.
	var land := ground.land_at(r.get_center())
	for k in 0 if sea or some.is_empty() or land - 5.0 <= y else 49:
		var p := r.get_center() + Vector2(k % 7 - 3, k / 7 - 3) * CityGround.TILE * 1.5
		if Geometry2D.is_point_in_polygon(p, body[0]):
			land = minf(land, ground.land_at(p))
	for s in some:
		if not Geometry2D.is_polygon_clockwise(s) and _area(s) > 0.5:
			ground.add_water(s, (y if sea else maxf(y, land - 5.0)) - 1.3)     # rivers run downhill, the sea is flat


## How far a point is from the nearest curb and from the nearest row of houses; below 0 is inside.
func _to_streets(p: Vector2) -> Vector2:
	var best := Vector2(99.0, 99.0)
	for i: int in ground._near.get(Vector2i((p / CityGround.HASH).floor()), []):
		var s := ground.streets[ground._seg_street[i]]
		var d := Geometry2D.get_closest_point_to_segment(p, ground._seg_a[i], ground._seg_b[i]).distance_to(p)
		best = Vector2(minf(best.x, d - s.half), minf(best.y, d - s.row))
	return best


# --- The course, and what can be driven on
## The crossing where a part of the route begins.
func _start_of(i: int) -> int:
	return (_route[i][0] as Chain).a if _route[i][1] else (_route[i][0] as Chain).b


func _make_course(_n: int) -> void:
	_levels = _route.any(func(r: Array) -> bool: return (r[0] as Chain).deck)
	# From one turn to the next, starting after the first one.
	var after := 0
	for i in _route.size():
		if not _open and _turns.has(_start_of(i)):
			after = i
			break
	var line := PackedVector2Array()
	var begun := 0
	for step in _route.size():
		var i := (after + step) % _route.size()
		if line.is_empty():
			line.append(_ordered(_route[i])[0])
			begun = _start_of(i)
		line.append_array(_ordered(_route[i]).slice(1))
		var last := _open and step == _route.size() - 1
		var end := -1 if last else _start_of((i + 1) % _route.size())
		if not _turns.has(end) and step < _route.size() - 1:
			continue
		var leg := CityGround.Street.new()
		leg.set_line(line)
		var s0: float = _turns[begun][5] if _turns.has(begun) else 0.0
		var s1: float = leg.long - (_turns[end][5] if _turns.has(end) else 0.0)
		if s1 < s0 + 2.0:
			s0 = (s0 + s1) / 2.0 - 1.0
			s1 = s0 + 2.0
		var n := maxi(int((s1 - s0) / 5.0), 1)
		for k in n + int(_turns.has(end) or last):
			_path.append(leg.at(s0 + (s1 - s0) * k / n))
		if _turns.has(end):
			var t: Array = _turns[end]
			var u: Vector2 = t[1]
			var m := signf(t[3])
			var side := Vector2(-u.y, u.x) * m
			var mid: Vector2 = _spot[end] - u * t[5] + side * t[4]
			var steps := maxi(int(t[4] * absf(t[3]) / 4.0), 3)
			for k in range(1, steps):
				var a := absf(t[3]) * k / steps
				_path.append(mid - side * t[4] * cos(a) + u * t[4] * sin(a))
		line = PackedVector2Array()
	# Ease the small kinks where real streets bend.
	for k in 3:
		var soft := _path.duplicate()
		for i in range(int(_open), _path.size() - int(_open)):
			soft[i] = (_path[i - 1] + 2.0 * _path[i] + _path[(i + 1) % _path.size()]) / 4.0
		_path = soft
	var begin: Vector2 = place.get("start", _path[0])
	# The grid needs a straight behind the line, and some road ahead before the first corner.
	var from := 0
	var least := INF
	var n := _path.size()
	for i in 0 if _open else n:
		var room := 1.0
		for k in range(-12, 8):
			var one := _path[(i + k + n) % n] - _path[(i + k - 1 + n) % n]
			var two := _path[(i + k + 1 + n) % n] - _path[(i + k + n) % n]
			if absf(one.angle_to(two)) > 0.06:
				room = 0.0
				break
		var d := _path[i].distance_to(begin) + (1.0 - room) * 100000.0
		if d < least:
			least = d
			from = i
	_path = _path.slice(from) + _path.slice(0, from)
	var d := 0.0
	for i in _path.size():
		_run.append(d)
		d += _path[i].distance_to(_path[_after(i, _path.size())])
	_run.append(d)
	var last := NAN
	for p in _path:
		var best := INF
		var tall := 0.0
		var tilt := 0.0
		for r: Array in _route:
			var c: Chain = r[0]
			for i in c.line.size() - 1:
				var q := Geometry2D.get_closest_point_to_segment(p, c.line[i], c.line[i + 1])
				var far := q.distance_to(p) - c.row
				if far >= best:
					continue
				var run := c.runs[i] + q.distance_to(c.line[i])
				var lean := c.tilt(run)
				var y := c.rise(run) + lean * c.side(run).dot(p - q)
				# Where the race passes over itself, it stays on the level it's on.
				if _levels and not is_nan(last):
					far += maxf(absf(y - last) - 2.5, 0.0) * 10.0
				if far < best:
					best = far
					tall = y
					tilt = lean * (1.0 if r[1] else -1.0)
		last = tall
		_tilts.append(_r(tilt, 0.001))
		_course.append([_r(p.x), _r(tall, 0.001), _r(p.y)])


func _close(p: Vector2, out_to: Vector2, wide: float, way := 0) -> void:
	_closures.append([_r(p.x), _r(ground.ground(p)), _r(p.y), _r(out_to.x, 0.0001), _r(out_to.y, 0.0001), _r(wide), way])


## Where the outside edges of the two streets of a turn meet.
func _outside(n: int) -> Vector2:
	var t: Array = _turns[n]
	var c: Chain = _route[t[0]][0]
	var o: Chain = _route[(t[0] + 1) % _route.size()][0]
	var u: Vector2 = t[1]
	var v: Vector2 = t[2]
	var m := signf(t[3])
	var lv := Vector2(v.y, -v.x) * m    # away from the turn
	var base := _spot[n] as Vector2 + Vector2(u.y, -u.x) * m * c.row
	if absf(u.dot(lv)) > 0.05:
		return base + u * ((_spot[n] as Vector2 + lv * o.row - base).dot(lv) / u.dot(lv))
	return base


func _make_areas(_n: int) -> void:
	for r: Array in _route:
		var c: Chain = r[0]
		var line := _ordered(r)
		if _levels:
			# In short pieces, each about as high at both ends as in between.
			var fine := PackedVector2Array([line[0]])
			for k in line.size() - 1:
				var many := ceili(line[k].distance_to(line[k + 1]) / 24.0)
				for m in many:
					fine.append(line[k].lerp(line[k + 1], (m + 1.0) / many))
			line = fine
		for k in line.size() - 1:
			var u := (line[k + 1] - line[k]).normalized()
			var more := [3.0, 3.0]
			for e in 2:
				var n := (c.a if r[1] else c.b) if e == 0 else (c.b if r[1] else c.a)
				if _turns.has(n) and k == (0 if e == 0 else line.size() - 2):
					# Just as far as the outside corner. Any further, and it would stick out behind the barricades.
					var need := (_outside(n) - (_spot[n] as Vector2)).dot(-u if e == 0 else u)
					more[e] = minf(c.row / maxf(absf(sin(_turns[n][3])), 0.4) + 3.0, maxf(need, 0.0) + 1.0)
			var p: Vector2 = line[k] - u * more[0]
			var q: Vector2 = line[k + 1] + u * more[1]
			_areas.append([_r(p.x), _r(p.y), _r(q.x), _r(q.y), _r(c.half), _r(c.row - c.half)])
			var heights := Vector2(c.rise(c.project(line[k])), c.rise(c.project(line[k + 1])))
			_box_tall.append(heights)
			if _levels:
				_areas[-1].append_array([_r(heights.x), _r(heights.y)])
			var w := Vector2(-u.y, u.x) * c.row
			_boxes.append(PackedVector2Array([p - w, q - w, q + w, p + w]))
	for n: int in _turns:
		var t: Array = _turns[n]
		var c: Chain = _route[t[0]][0]
		var u: Vector2 = t[1]
		var v: Vector2 = t[2]
		var angle: float = t[3]
		var m := signf(angle)
		var corner := _outside(n)
		var sharp := absf(sin(angle / 2.0)) / 0.7
		var back := 15.5 * minf(sharp, 1.3)
		if absf(angle) > PI / 2.0:
			# Past a right angle, the next street reaches out beyond this one's edge. Start where the two edges cross.
			var o: Chain = _route[(t[0] + 1) % _route.size()][0]
			back = maxf(back, 2.0 * o.row / maxf(absf(sin(angle)), 0.5) + 1.0)
		var one := corner - u * back
		var two := corner - u * 4.5 * minf(sharp, 1.0) + v * 11.0 * minf(sharp, 1.0)
		if absf(angle) > deg_to_rad(100.0):
			two = corner - u * 5.0 + v * 9.0
		var line := PackedVector2Array([one, two, corner + v * (2.0 * c.row / maxf(absf(sin(angle)), 0.5) + 2.0)])
		if absf(angle) < deg_to_rad(60.0):
			line = PackedVector2Array([one, corner + v * 15.5 * minf(sharp, 1.3)])
		var outs := PackedVector2Array()
		for i in line.size() - 1:
			var w := (line[i + 1] - line[i]).normalized()
			outs.append(Vector2(w.y, -w.x) * m)
		var past := line.duplicate()
		past.append(line[-1] + outs[-1] * 45.0)
		past.append(corner + (outs[0] + outs[-1]) * 45.0)
		past.append(line[0] + outs[0] * 45.0)
		if Geometry2D.is_polygon_clockwise(past):
			past.reverse()
		_beyond.append(past)
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			_cuts.append([_r(a.x), _r(a.y), _r(b.x), _r(b.y), _r(outs[i].x, 0.0001), _r(outs[i].y, 0.0001)])
			_cut_lines.append(_band(PackedVector2Array([a, b]), 0.6))
			var many := maxi(roundi(a.distance_to(b) / 7.5), 1)
			for k in many:
				_close(a.lerp(b, (k + 0.5) / many), outs[i], a.distance_to(b) / many, int(m))
	for i in _boxes.size():
		if Geometry2D.is_polygon_clockwise(_boxes[i]):
			_boxes[i].reverse()
	for c in _chains:
		if not c.race:
			var box := Rect2(c.line[0], Vector2.ZERO)
			for p in c.line:
				box = box.expand(p)
			_arms.put(box.grow(c.row), c)


func _drivable(p: Vector2) -> bool:
	return _boxes.any(func(b: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, b)) \
			and not _beyond.any(func(b: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(p, b))


# --- Buildings stand back from the streets
## Domes and minarets instead of plain walls, as big as the real ones but clear of every street.
## Famous buildings in their real places, a little smaller or to the side where streets need the room.
func _make_sights(_n: int) -> void:
	for l: Array in place.get("sights", []):
		var at: Vector2 = l[1]
		var turn := 0.0
		if l[4] != null:
			turn = Landmarks.turn(l[4])
		else:
			var near := _on_lap(at) - at
			turn = atan2(near.x, near.y)
			for h: Array in _houses:
				if absf(h[0][0].x - at.x) < 200.0 and absf(h[0][0].y - at.y) < 200.0 and Geometry2D.is_point_in_polygon(at, h[0]):
					turn = _box(h[0], l[2].x > l[2].y)[1]
		var spot := Vector2.INF
		var share := 1.0
		for s: float in [1.0, 0.88, 0.76, 0.64, 0.52]:
			for k in 25:
				var p := at + (Vector2.ZERO if k == 0 else Vector2.from_angle((k - 1) % 8 * TAU / 8.0) * 9.0 * ((k - 1) / 8 + 1))
				if _fits(p, l[2] * s, turn):
					spot = p
					break
			if spot != Vector2.INF:
				share = s
				break
		var nearer := _in_view(at, l[2], turn, l[5])
		if nearer[0] != Vector2.INF:
			spot = nearer[0]
			share = nearer[1]
		if spot == Vector2.INF:
			missing.append(l[0])
			continue
		_stand(l[0], spot, l[2] * share, turn, share * l[3])
		_open_view(spot, l[2] * share, l[5])
		# The map's own plain block for it goes, wherever that stands.
		for i in _houses.size():
			var mid: Vector2 = _houses[i][0][0]
			if absf(mid.x - at.x) < 250.0 and absf(mid.y - at.y) < 250.0 and (Geometry2D.is_point_in_polygon(at, _houses[i][0]) \
					or float(_houses[i][1]) > maxf(l[5] * 0.6, 20.0) and _middle(_houses[i][0]).distance_to(at) < l[2].length() * 0.9 + 15.0):
				_holy[i] = true


## A landmark nobody sees from the race moves toward it, up to this far, and takes the place of the houses in front.
const PULL := 160.0


func _in_view(at: Vector2, half: Vector2, turn: float, tall: float) -> Array:
	var near := _on_lap(at)
	var far := near.distance_to(at)
	var least := absf((at - near).normalized().dot(Vector2(sin(turn), cos(turn)))) * half.y + absf((at - near).normalized().dot(Vector2(cos(turn), -sin(turn)))) * half.x + 14.0
	var want := maxf(least, tall * 0.8)
	var stay := far < want + 12.0 or far - want > PULL + 40.0 or tall > 100.0 or tall > far * 0.4
	if not stay and far < tall * 3.0:
		var hidden := false
		for h: Array in _houses:
			var mid: Vector2 = h[0][0]
			if hidden or absf(mid.x - at.x) > far + 60.0 or absf(mid.y - at.y) > far + 60.0 or Geometry2D.is_point_in_polygon(at, h[0]):
				continue
			hidden = not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([near, at]), h[0]).is_empty()
		stay = not hidden
	var sunk := far < 520.0 and tall <= 100.0 and _behind_hill(near, at) > 6.0
	if stay and not sunk:
		return [Vector2.INF, 1.0]
	for s: float in [1.0, 0.85, 0.7]:
		var d := maxf(want, far - (PULL + 40.0 if sunk else PULL))
		while d < far - 10.0:
			for off: float in [0.0, 14.0, -14.0, 28.0, -28.0]:
				var p := near.move_toward(at, d) + (at - near).normalized().orthogonal() * off
				# What stands on a hill stays up there.
				if not ground.wet(p) and ground.land_at(p) > ground.land_at(at) - 12.0 and _spread(p, half * s, turn).y < 5.0 and _fits(p, half * s, turn):
					return [p, s]
			d += 7.0
	return [Vector2.INF, 1.0]


## How much of what stands there is hidden by the land in between, seen from the road.
func _behind_hill(near: Vector2, at: Vector2) -> float:
	var eye := ground.ground(near) + 2.5
	var far := near.distance_to(at)
	var steep := -INF
	for k in range(1, 20):
		var d := far * k / 20.0
		if d > 12.0:
			steep = maxf(steep, (ground.ground(near.lerp(at, k / 20.0)) - eye) / d)
	return eye + steep * far - ground.ground(at)


## The spot on the lap with the best look at a building: near it, and driving toward it.
func _best_look(at: Vector2) -> Vector2:
	var best := INF
	var out_spot := _on_lap(at)
	for i in _lap.size():
		var a := _lap[i]
		var b := _lap[_after(i, _lap.size())]
		var long := a.distance_to(b)
		for k in maxi(int(long / 15.0), 1):
			var p := a.lerp(b, k * 15.0 / maxf(long, 15.0))
			var d := p.distance_to(at)
			if d < 60.0 or d > 600.0:
				continue
			var toward := (b - a).normalized().dot((at - p) / d)
			if toward > 0.5 and d / (toward * toward) < best:
				best = d / (toward * toward)
				out_spot = p
	return out_spot


## Keeps houses out of the way of a famous building that isn't tall enough to look over them.
func _open_view(at: Vector2, half: Vector2, tall: float) -> void:
	const MOST := 16
	if tall > 100.0:
		return
	var from := _best_look(at)
	var far := from.distance_to(at)
	if far > 600.0:
		return
	var eye := ground.ground(from) + 2.5
	var top := (ground.ground(at) + tall * 0.35 - eye) / far
	var side := (at - from).normalized().orthogonal()
	var wide := minf(maxf(half.x, half.y), 40.0)
	var cone := PackedVector2Array([from - side * 4.0, from + side * 4.0, at + side * wide, at - side * wide])
	var gone := PackedInt32Array()
	for i in _houses.size():
		var ring: PackedVector2Array = _houses[i][0]
		if _holy.has(i) or ring[0].distance_to(from) > far + 60.0 or Geometry2D.intersect_polygons(ring, cone).is_empty():
			continue
		var mid := _middle(ring)
		if ground.ground(mid) + float(_houses[i][1]) + 5.0 > eye + top * mid.distance_to(from):
			gone.append(i)
	if gone.size() <= MOST:
		for i in gone:
			_holy[i] = true
		_views.append([from, at])


## Whether a building of this shape would stand clear of every street.
func _fits(at: Vector2, half: Vector2, turn: float) -> bool:
	if to_lap(at) > SEEN + half.length() + 20.0:
		return true
	var nx := maxi(ceili(half.x / 4.0), 1)
	var ny := maxi(ceili(half.y / 4.0), 1)
	for x in range(-nx, nx + 1):
		for y in range(-ny, ny + 1):
			var p := at + Vector2(half.x * x / nx, half.y * y / ny).rotated(-turn)
			if _to_streets(p).y < 0.4 or ground.on_race(p, 1.5):
				return false
	return _taken.all(func(ring: PackedVector2Array) -> bool: return Geometry2D.intersect_polygons(ring, Landmarks.corners(at, half, turn)).is_empty())


## The lowest ground around a building, and how much higher the highest is.
func _spread(at: Vector2, half: Vector2, turn: float) -> Vector2:
	var ring := Landmarks.corners(at, half, turn)
	var low := ground.ground(at)
	var high := low
	for i in 4:
		for k in 4:
			var h := ground.ground(ring[i].lerp(ring[(i + 1) % 4], k / 4.0))
			low = minf(low, h)
			high = maxf(high, h)
	return Vector2(low, high - low)


## Built on hilltops, with walls that reach this far down the slopes.
const DEEP := {"ankaracastle": 16.0, "edinburghcastle": 14.0, "saojorge": 14.0, "anitkabir": 14.0}
## They stand on a sharp summit that the height data smooths away: as high as the highest land this close.
const PEAKS := {"redeemer": 130.0}


func _stand(kind: String, at: Vector2, half: Vector2, turn: float, scale: float) -> void:
	var ring := Landmarks.corners(at, half, turn)
	var rise := _spread(at, half, turn)
	var low := rise.x + minf(rise.y * 0.5, 2.0)      # their walls go down a little below the ground
	if DEEP.has(kind):
		low = maxf(low, rise.x + rise.y - 4.0 if rise.y < DEEP[kind] else rise.x + DEEP[kind] - 4.0)
	_monuments.append([kind, _r(at.x), _r(at.y), _r(maxf(low, 0.0)), _r(turn, 0.001), _r(scale)])
	_taken.append(ring)
	var reach := half.length() + 150.0
	for i in _houses.size():
		if absf(_houses[i][0][0].x - at.x) < reach and absf(_houses[i][0][0].y - at.y) < reach and not _holy.has(i):
			if PEAKS.has(kind) and _middle(_houses[i][0]).distance_to(at) < PEAKS[kind]:
				_holy[i] = true      # nothing beside it up there
				continue
			for part in Geometry2D.intersect_polygons(ring, _houses[i][0]):
				if _area(part) > 6.0:
					_holy[i] = true


## Mosques, churches and temples, where the map has them.
func _make_monuments(_n: int) -> void:
	var some := []
	for i in _houses.size():
		if _houses[i][3]:
			some.append([_area(_houses[i][0]), i, _houses[i][3] if _houses[i][3] is String else "muslim"])
	some.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	var many := 0
	for s: Array in some:
		var ring: PackedVector2Array = _houses[s[1]][0]
		var mid := _middle(ring)
		var big: bool = s[0] > 900.0 and s[2] == "muslim"
		if s[0] < 90.0 or _holy.has(s[1]) or to_lap(mid) > (900.0 if big else 260.0):
			continue
		if s[2] != "muslim":
			if many < 30 and _make_church(s[2], ring):
				many += 1
				_holy[s[1]] = true
			continue
		var box := Rect2(ring[0], Vector2.ZERO)
		for p in ring:
			box = box.expand(p)
		box = box.grow(1.0)
		var square := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		if _taken.any(func(r: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(r, square).is_empty()):
			continue
		var wide := 34.0 if big else 15.0
		var room := _to_streets(mid).y
		var scale := minf(minf(sqrt(s[0]) / wide, 2.2), room / (wide * 0.62))
		if scale < 0.55:
			continue
		var low := INF
		for k in range(0, ring.size(), maxi(ring.size() / 8, 1)):
			low = minf(low, ground.ground(ring[k]))
		_monuments.append(["grandmosque" if big else "mosque", _r(mid.x), _r(mid.y), _r(low), _r(_lie(ring), 0.001), _r(scale)])
		_holy[s[1]] = true
		_taken.append(square)


func _make_church(faith: String, ring: PackedVector2Array) -> bool:
	var region: String = place["region"]
	var kind := faith
	var half := Vector2(5.5, 7.5)
	match faith:
		"christian": kind = Landmarks.church(region)
		"hindu":
			if region in ["himalaya", "nepal", "tibet"]:
				kind = "temple_pagoda"
		"buddhist":
			if region in ["himalaya", "nepal", "tibet"]:
				kind = "stupa"
				half = Vector2(4.0, 4.0)
	if Landmarks.full_size(kind):
		half = Landmarks.size(kind)
	var box := _box(ring, half.x > half.y)
	var scale := clampf(sqrt(minf(box[2].y / half.y, 1.8) * minf(box[2].x / half.x, 1.8)), 0.6, 1.6)
	if box[2].x < 3.0:
		return false
	while scale > 0.5:
		if _fits(box[0], half * scale, box[1]):
			_stand(kind, box[0], half * scale, box[1], scale)
			return true
		scale *= 0.88
	return false


## The smallest box around a shape: its middle, the way it is turned with its front to the closer street, and half its size.
func _box(ring: PackedVector2Array, broad := false) -> Array:
	var best := INF
	var out_b := []
	for i in ring.size():
		var way := ring[(i + 1) % ring.size()] - ring[i]
		if way.length() < 1.0:
			continue
		var a := way.angle()
		var box := Rect2(ring[0].rotated(-a), Vector2.ZERO)
		for p in ring:
			box = box.expand(p.rotated(-a))
		if box.get_area() < best:
			best = box.get_area()
			# Turned so that the long side runs from front to back, or from side to side.
			out_b = [box.get_center().rotated(a), -a, box.size / 2.0]
			if (box.size.x > box.size.y) != broad:
				out_b = [out_b[0], -a + PI / 2.0, Vector2(box.size.y, box.size.x) / 2.0]
	if out_b.is_empty():
		return [_middle(ring), 0.0, Vector2.ONE]
	var ahead := Vector2(0, out_b[2].y + 2.0).rotated(-out_b[1])
	if _to_streets(out_b[0] - ahead).y < _to_streets(out_b[0] + ahead).y:
		out_b[1] += PI
	return out_b


## The direction of the smallest box around a shape.
static func _lie(ring: PackedVector2Array) -> float:
	var best := INF
	var out_a := 0.0
	for i in ring.size():
		var way := ring[(i + 1) % ring.size()] - ring[i]
		if way.length() < 0.5:
			continue
		var box := Rect2(ring[0].rotated(-way.angle()), Vector2.ZERO)
		for p in ring:
			box = box.expand(p.rotated(-way.angle()))
		if box.get_area() < best:
			best = box.get_area()
			out_a = way.angle()
	return out_a


func _stand_house(n: int) -> void:
	var h: Array = _houses[n]
	var ring: PackedVector2Array = h[0]
	if _holy.has(n):
		return
	var d := to_lap(ring[0])
	if d < SEEN + _size(ring):
		for i in ring.size():
			var next := ring[(i + 1) % ring.size()]
			var many := maxi(ceili(ring[i].distance_to(next) / 40.0), 2)
			for k in many:
				d = minf(d, to_lap(ring[i].lerp(next, float(k) / many)))
	if d > FAR:
		return
	for l: Array in place.get("landmarks", []):
		if _middle(ring).distance_to(l[1]) < l[2] * 0.7 + sqrt(_area(ring)) / 2.0:
			return
	var tall: float = h[1]
	if tall <= 0.0:
		tall = _rng.randi_range(place["floors"][0], place["floors"][1]) * 3.1 if place.has("floors") else _rng.randf_range(8.5, 13.0)
	var big := _area(ring)
	if d > 60.0 and not (tall > 14.0 and big > 150.0) and _rng.randf() < (0.35 if d < 140.0 else 0.8):
		return
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	var parts: Array[PackedVector2Array] = [ring]
	if d < SEEN + 20.0:
		var close := {}
		for x in range(floori(box.position.x / CityGround.HASH), floori(box.end.x / CityGround.HASH) + 1):
			for y in range(floori(box.position.y / CityGround.HASH), floori(box.end.y / CityGround.HASH) + 1):
				for i: int in ground._near.get(Vector2i(x, y), []):
					close[ground._seg_street[i]] = true
				for c: Array in ground._discs.get(Vector2i(x, y), []):
					close[c] = true
		for c: Variant in close:
			var cut: PackedVector2Array = CityGround._circle(c[0], c[2] + 0.12) if c is Array else ground.streets[c].ribbon
			if not c is Array and ground.streets[c].tunnel:
				cut = _band(ground.streets[c].line, ground.streets[c].row + 2.5)     # its walls are thick
			parts = CityGround._without(parts, cut)
		for c in _decks():
			if Rect2(c.line[0], Vector2.ZERO).expand(c.line[-1]).grow(c.long / 2.0 + 20.0).intersects(box):
				parts = CityGround._without(parts, _band(c.line, c.row + 1.5))
	var best := PackedVector2Array()
	for p in parts:
		if not Geometry2D.is_polygon_clockwise(p) and (best.is_empty() or _area(p) > _area(best)):
			best = p
	if best.size() < 3 or _area(best) < 16.0:
		return
	best.append(best[0])
	# Start from a corner, or simplifying could keep a needless point.
	best = simplify(best, 0.5 if d < 60.0 else 1.5)
	best.remove_at(best.size() - 1)
	if best.size() < 3 or Geometry2D.offset_polygon(best, -1.2).is_empty():
		return
	for k in best.size():
		best[k] = best[k].snappedf(0.1)
	if Geometry2D.triangulate_polygon(best).is_empty():
		# Fewer points made the outline cross itself. Its largest clean part will do.
		var clean := PackedVector2Array()
		for p in Geometry2D.offset_polygon(best, -0.15, Geometry2D.JOIN_MITER):
			if not Geometry2D.is_polygon_clockwise(p) and (clean.is_empty() or _area(p) > _area(clean)):
				clean = p
		for k in clean.size():
			clean[k] = clean[k].snappedf(0.1)
		if clean.size() < 3 or Geometry2D.triangulate_polygon(clean).is_empty():
			return
		best = clean
	var low := INF
	var high := -INF
	for p in best:
		var y := ground.ground(p)
		low = minf(low, y)
		high = maxf(high, y)
	low -= 0.4
	var front := best[0]
	var gap := INF
	for i in best.size():
		var a := best[i]
		var b := best[(i + 1) % best.size()]
		for k in 5:
			var p := a.lerp(b, k / 5.0)
			var far := to_lap(p) if d < SEEN else 0.0
			if far < gap:
				gap = far
				front = p
	var door := ground.ground(front) + 0.1
	var flat := []
	for p in best:
		flat.append(_r(p.x, 0.1))
		flat.append(_r(p.y, 0.1))
	var b := {"p": flat, "y": _r(low), "h": _r(maxf(tall, 5.0) + (high if d > 60.0 else door) - low, 0.1), "b": _r(maxf(door - low, 0.0)), "s": _r(_rng.randf(), 0.001)}
	var out_box := Rect2(best[0], Vector2.ZERO)
	for p in best:
		out_box = out_box.expand(p)
	if d < SEEN and gap < 20.0:
		b["n"] = 1
		_kept.append(best)
		_kept_near.put(out_box.grow(2.0), _kept.size() - 1)
	_solid.put(out_box.grow(4.0), best)
	_buildings.append(b)


# --- The edge of the race: barricades across side streets, low walls where nothing stands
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


# --- Beside drops and below hillsides
## Out of town, a guard rail takes the place of the wall beside a drop, and rock shows where the road cuts into a hillside.
func _dress_slopes(_n: int) -> void:
	const DROP := 2.4
	const RISE := 2.6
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
				if top < (RISE if rural else RISE * 1.7) * reach / 12.0 + 0.4:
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
				if drops[from] == kind and (inner if kind == 0 else true) and long < (30.0 if kind == 0 else 20.0):
					for m in range(from, k):
						drops[m] = 1 - kind
				from = k
		for k in row.size():
			if drops[k] and drops[k + 1]:
				_guards.append(row[k])
		var k := 0
		while k < rocks.size():
			var end := k
			while end < rocks.size() and not rocks[end].is_empty():
				end += 1
			if end - k >= 3:
				_cut_rock(rocks.slice(k, end))
			k = end + 1


## One rock face. It gets lower toward both ends, until it's gone.
func _cut_rock(row: Array) -> void:
	const TAPER := 11.0
	var run := PackedFloat32Array([0.0])
	for k in range(1, row.size()):
		run.append(run[-1] + row[k - 1][0].distance_to(row[k][0]))
	if run[-1] < 14.0:
		return
	var face: Array = []
	for k in row.size():
		var r: Array = row[k]
		var full := smoothstep(0.0, 1.0, minf(run[k], run[-1] - run[k]) / TAPER)
		var p: Vector2 = r[0]
		var high := clampf(r[3] * 0.8, 1.6, 9.0) * full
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


# --- Neon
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


# --- Paint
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
	var c := _chains[i]
	if c.half < 3.4:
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
		if many > 2 and s + 7.0 < c.long / 2.0 and clear:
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


# --- Things on the street
func _hang_signals(_n: int) -> void:
	for r: Array in _route:
		var c: Chain = r[0]
		var n := c.b if r[1] else c.a
		var wide: Chain = null
		for o: Chain in _at[n]:
			if o.name != "" and o.name != c.name and o.row > 7.0 and (wide == null or o.row > wide.row):
				wide = o
		if wide == null or (_at[n] as Array).size() < 3:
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
	if c.half < 4.5 or c.apart or not _close_to_lap(c, 90.0):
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
			var thing := _stop_at(p) if c.race and turn == 2 else ""
			if turn == 0:
				_lamps.append([_r(p.x), _r(p.y), _r(m * side.x, 0.001), _r(m * side.y, 0.001), _r(c.rise(s))])
			elif turn == 1 and c.row > 9.0:
				_trees.append([_r(p.x), _r(p.y), _r(c.rise(s) + 0.1), 0])
			elif c.race and (_rng.randf() < 0.35 or thing != ""):
				_props.append([thing if thing != "" else _furniture()[_rng.randi() % _furniture().size()], _r(p.x), _r(p.y), _r(atan2(-m * side.x, -m * side.y)), _r(c.rise(s))])
		k += 1
		s += 13.0
	if c.race:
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
			if Geometry2D.is_point_in_polygon(p, ring) and to_lap(p) < SEEN - 15.0 and _to_streets(p).y > 2.0 and _free(p, 2.0) and not ground.wet(p) and not _by_sight(p):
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
			if _rng.randf() < place["yards"] and to_lap(p) < 110.0 and _to_streets(p).y > 2.5 and not ground.wet(p) and _free(p, 3.2) \
					and _monuments.all(func(m: Array) -> bool: return not m[0] in ["mosque", "grandmosque"] or Vector2(m[1], m[2]).distance_to(p) > 24.0 * m[5] * (1.0 if m[0] == "grandmosque" else 0.5)) \
					and not _by_sight(p):
				_trees.append([_r(p.x), _r(p.y), _r(ground.ground(p)), kinds[_rng.randi() % kinds.size()]])
	for c: Array in _closures:
		if c[6] or _rng.randf() < 0.3:
			var p := Vector2(c[0] + c[3] * 2.6, c[2] + c[4] * 2.6)
			var beside := Vector2(-c[4], c[3]) * 1.8
			if _to_streets(p).y < 0.0 and not [p, p + beside, p - beside].any(_drivable):
				_crowds.append([_r(p.x), _r(p.y), c[3], c[4], _r(ground.ground(p))])


## Boost pads where the road ahead stays straight the longest: past a corner, never on a crossing, just before a turn or
## under the starting grid.
func _pads() -> Array:
	var want := clampi(roundi(_run[-1] / 1200.0), 2, 6)
	var n := _path.size()
	var lap := _run[-1]
	var sharp := PackedFloat32Array()
	for i in n:
		if _open and (i < 2 or i > n - 4):
			continue
		var one := _path[(i - 1 + n) % n] - _path[(i - 2 + n) % n]
		var two := _path[(i + 3) % n] - _path[(i + 2) % n]
		if absf(one.angle_to(two)) > 0.42:
			sharp.append(_run[i])
	var good := []
	for i in n:
		var s := _run[i]
		var ahead := lap
		var behind := lap
		for v in sharp:
			ahead = minf(ahead, fposmod(v - s, lap))
			behind = minf(behind, fposmod(s - v, lap))
		if ahead <= 110.0 or behind <= 25.0 or s < (90.0 if _open else 30.0) or s > lap - (200.0 if _open else 110.0) or _course[i][1] - _course[_around(i + 8, n)][1] >= 4.0:
			continue
		if _at.keys().any(func(m: int) -> bool: return (_at[m] as Array).size() > 2 and _path[i].distance_to(_spot[m]) < 15.0):
			continue
		good.append([minf(ahead, 260.0), s / lap])
	good.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or a[0] == b[0] and a[1] > b[1])
	var out_p := []
	# Spread over the whole race if there's room for them, closer together if not.
	for apart: float in [0.5] if want == 2 else [0.9, 0.7, 0.5]:
		out_p.clear()
		for g: Array in good:
			if out_p.size() < want and out_p.all(func(o: float) -> bool: return minf(absf(g[1] - o), 1.0 - absf(g[1] - o)) > apart / want):
				out_p.append(_r(g[1], 0.0001))
		if out_p.size() == want:
			break
	out_p.sort()
	return out_p


# --- The finished track
## Where the race runs through tunnels, as shares of the lap.
func _great_bridges() -> Array:
	const ARCH := 503.0      # Sydney's
	var out := []
	for g: Array in place.get("great", []):
		var decks := func(p: Vector2) -> bool:
			return _route.any(func(r: Array) -> bool:
				var c: Chain = r[0]
				return c.deck and c.at(c.project(p)).distance_to(p) < 4.0)
		var mid := 0
		for i in _path.size():
			if _path[i].distance_squared_to(g[0]) < _path[mid].distance_squared_to(g[0]):
				mid = i
		if _path[mid].distance_to(g[0]) > 400.0 or not decks.call(_path[mid]):
			continue
		var from := mid
		var to := mid
		while from > 0 and decks.call(_path[from - 1]):
			from -= 1
		while to < _path.size() - 1 and decks.call(_path[to + 1]):
			to += 1
		var a := _run[from]
		var b := _run[to]
		if g[3]:
			a = maxf(a, _run[mid] - ARCH / 2.0)
			b = minf(b, _run[mid] + ARCH / 2.0)
		if b - a > 170.0:
			out.append([_r(a, 0.1), _r(b, 0.1), [_r(g[1].r), _r(g[1].g), _r(g[1].b)], g[2], int(g[3])])
	return out


func _spans() -> Array:
	var all := []
	for k in _route.size():
		if not (_route[k][0] as Chain).tunnel:
			continue
		var ends := []
		for at: Vector2 in [_spot[_start_of(k)], _spot[(_route[k][0] as Chain).other(_start_of(k))]]:
			var best := INF
			var run := 0.0
			for i in _path.size():
				var next := _path[_after(i, _path.size())]
				var q := Geometry2D.get_closest_point_to_segment(at, _path[i], next)
				if q.distance_to(at) < best:
					best = q.distance_to(at)
					run = _run[i] + q.distance_to(_path[i])
			ends.append(_r(run / _run[-1], 0.00001))
		all.append([ends[0], ends[1], RoadNet.TUNNEL + 1, 0])
	return all


## Moves the race line away from walls, such as those of the small islands that corners bend around.
func _keep_off_walls() -> void:
	const ROOM := 4.5
	var near := {}
	for w: Array in _fences:
		CityGround._into(near, Rect2(w[0], w[2], 0, 0).expand(Vector2(w[3], w[5])).grow(ROOM * 2.0), 8.0, w)
	var n := _course.size()
	var moved := PackedVector2Array()
	moved.resize(n)
	for turn in 8:
		var some := false
		for i in n:
			var p := Vector2(_course[i][0], _course[i][2]) + moved[i]
			var best := ROOM * 2.0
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
			if inside and best >= ROOM:
				continue
			# From behind the wall, the way back is through it.
			moved[i] += (p - at) / best * ((ROOM - best) if inside else -(best + ROOM)) * 0.7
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


func _finish(_n: int) -> void:
	_clear_decks()
	_keep_off_walls()
	var box := Rect2(_lap[0], Vector2.ZERO)
	for p in _lap:
		box = box.expand(p)
	box = box.grow(900.0)
	var cols := ceili(box.size.x / LAND_CELL)
	var heights := []
	var kinds := []
	var green := not ground.wild.is_empty()
	for y in ceili(box.size.y / LAND_CELL):
		for x in cols:
			var p := box.position + Vector2(x, y) * LAND_CELL
			var h := ground.land_at(p)
			var d := to_lap(p)
			var kind := 3 if d < SEEN - 41.0 else 2 if h < 0.8 else 0
			if kind == 0 and green:
				var c := Vector2i((p / (CityGround.TILE * 4.0)).floor())
				var many := 0
				for u in range(-1, 2):
					for v in range(-1, 2):
						many += _homes.get(c + Vector2i(u, v), 0)
				kind = int(many < 6)
			kinds.append(kind)
			heights.append(_sea - 5.6 if kind == 2 else _r(h - (2.2 if d < SEEN - 9.0 else 0.2), 0.1))
	var landmarks := []
	for l: Array in place.get("landmarks", []):
		landmarks.append({"kind": l[0], "x": _r(l[1].x, 0.1), "z": _r(l[1].y, 0.1), "y": _r(ground.ground(l[1]), 0.1), "r": l[2], "yaw": l[3]})
	var turn_at := []
	for n: int in _turns:
		var best := 0
		for i in _path.size():
			if _path[i].distance_squared_to(_spot[n]) < _path[best].distance_squared_to(_spot[n]):
				best = i
		turn_at.append(roundi(_run[best]))
	turn_at.sort()
	var great := _great_bridges()
	for g: Array in great:
		# Nothing stands in the way of the steel.
		var reach := (_route[0][0] as Chain).row + 9.0
		_buildings = _buildings.filter(func(b: Dictionary) -> bool:
			for i in _path.size():
				if _run[i] > g[0] - 20.0 and _run[i] < g[1] + 20.0:
					for k in range(0, b["p"].size(), 2):
						var a := Vector2(b["p"][k], b["p"][k + 1])
						var q := Vector2(b["p"][(k + 2) % b["p"].size()], b["p"][(k + 3) % b["p"].size()])
						if Geometry2D.get_closest_point_to_segment(_path[i], a, q).distance_to(_path[i]) < reach:
							return false
			return true)
		if int(g[4]):
			var mid := _path[_run.bsearch((g[0] + g[1]) / 2.0)]
			ground.arches.append([Vector2(_r(mid.x, 0.1), _r(mid.y, 0.1)), _r((g[1] - g[0]) / 2.0, 0.1)])
	var city := {"theme": "real", "region": place["region"], "look": "day", "sea": _r(_sea),
		"ground": {"x": _r(box.position.x, 0.1), "z": _r(box.position.y, 0.1), "cell": LAND_CELL, "cols": cols, "h": heights, "g": kinds},
		"buildings": _buildings, "trees": _trees, "signs": _neon, "props": [], "streets": [], "flowers": [], "landmarks": landmarks}
	var spans := _spans()
	if not spans.is_empty():
		city["spans"] = spans
	var real := {"turns": turn_at, "areas": _areas, "cuts": _cuts, "ground": ground.pack(), "lines": _paint, "faces": _faces, "walls": _fences.filter(func(w: Array) -> bool: return not _guards.has(w)), "guards": _guards, "rocks": _rocks,
		"closures": _closures, "signals": _signals, "parked": _parked, "crowds": _crowds, "lamps": _lamps, "props": _props, "arch": _r((_route[0][0] as Chain).row + 0.4, 0.1)}
	if not great.is_empty():
		real["great"] = great
	if _tilts.any(func(t: float) -> bool: return t != 0.0):
		real["banks"] = _tilts
	if not _monuments.is_empty():
		real["monuments"] = _monuments
	out = {"name": place["name"], "open": _open, "width": 15, "verge": 2.6, "points": _course, "boost_pads": place["pads"] if place.has("pads") else _pads(), "real": real, "city": city}
