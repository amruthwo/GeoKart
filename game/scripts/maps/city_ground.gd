class_name CityGround
extends RefCounted
## Builds the surface of a real city's streets: road, sidewalks, curbs and the ground of the blocks between them.
##
## Straight stretches are plain strips. Everything else (crossings, corners, blocks) is cut out tile by tile, so every
## cut is between a few small shapes, holes never have to be filled, and the work can stop and carry on at any moment,
## which browsers need. Tiles that would hold a hole are split in two.

enum { ROAD, WALK, CURB, GRASS, YARD, WATER }
enum { TOWN, COUNTRY, FREEWAY, DIRT }      ## looks. Whatever lies in open country has the second one unless it's a freeway or dirt
const DRY := 0.7            ## piers and shores stay above the sea, whatever was measured there

const TILE := 12.0
const MARGIN := 8.0        ## how far around a tile streets are looked at, for its rounded corners
const ROUND := 3.4         ## corners between streets are rounded this much
const STEP := 3.0          ## long edges are split, so the surface can bend
const KEEP := 0.1          ## sidewalks lie this much higher than the road
const HASH := 12.0
const SKIRT := 0.3         ## open ground hangs down this far where it meets a street
const RIM := 0.03
const LAP := 0.015         ## tiles reach this far into each other, or pinholes show between them
const REACH := 30.0        ## the ground eases from the streets' height into the land's over this distance


const FOLD := 0.015                  ## how much steeper a road may get from one flat piece to the next


class Street:
	var line := PackedVector2Array()
	var runs := PackedFloat32Array()    ## how far along each point of the line is
	var long := 0.0
	var row := 0.0                      ## from the middle to the houses
	var half := 0.0                     ## from the middle to the curb
	var level := Vector2.ZERO           ## how much at both ends belongs to the crossings
	var stops := PackedFloat32Array()   ## where the surface bends
	var ribbon := PackedVector2Array()  ## its outline up to the houses
	var tall := PackedFloat32Array()    ## heights, evenly spaced from start to end
	var cant := PackedFloat32Array()    ## how much it leans in bends, evenly spaced: above zero, the side that side() points to is higher
	var race := false                   ## leads through its crossings; side streets start from its edge
	var tunnel := false                 ## runs through the land, which goes on above it
	var deck := false                   ## a bridge: the land and other streets go on below it
	var butt := 0                       ## which ends lead onto a bridge: 1 the first, 2 the last, 3 both
	var buried := Vector2.ZERO          ## how much of a bridge at both ends runs into a hill
	var look := 0                       ## TOWN, FREEWAY or DIRT
	var apart: bool:                    ## has a surface of its own, away from the ground
		get:
			return tunnel or deck

	func set_line(to: PackedVector2Array) -> void:
		line = to
		runs = PackedFloat32Array()
		runs.resize(line.size())
		for i in range(1, line.size()):
			runs[i] = runs[i - 1] + line[i - 1].distance_to(line[i])
		long = runs[-1]

	## How far along the point closest to this one is.
	func project(p: Vector2) -> float:
		var best := INF
		var out := 0.0
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			var d := q.distance_squared_to(p)
			if d < best:
				best = d
				out = runs[i] + q.distance_to(line[i])
		return out

	func rise(s: float) -> float:
		var f := clampf(s / long, 0.0, 1.0) * (tall.size() - 1)
		var i := mini(int(f), tall.size() - 2)
		return lerpf(tall[i], tall[i + 1], f - i)

	## Cuts the surface about every meter where it folds, so a crest looks round. Everywhere else long pieces do.
	func tilt(s: float) -> float:
		if cant.is_empty():
			return 0.0
		var f := clampf(s / long, 0.0, 1.0) * (cant.size() - 1)
		var i := mini(int(f), cant.size() - 2)
		return lerpf(cant[i], cant[i + 1], f - i)

	func finer() -> void:
		var tilt := func(i: int) -> float: return (rise(stops[i + 1]) - rise(stops[i])) / maxf(stops[i + 1] - stops[i], 0.05)
		var out := PackedFloat32Array()
		for i in stops.size() - 1:
			out.append(stops[i])
			var run := stops[i + 1] - stops[i]
			var here: float = tilt.call(i)
			var fold := maxf(absf(here - tilt.call(i - 1)) if i else 0.0, absf(here - tilt.call(i + 1)) if i < stops.size() - 2 else 0.0)
			if fold > FOLD and run > 1.5:
				var many := roundi(run)
				for k in range(1, many):
					out.append(stops[i] + run * k / many)
		out.append(stops[-1])
		stops = out

	func at(s: float) -> Vector2:
		s = clampf(s, 0.0, long)
		var i := clampi(runs.bsearch(s) - 1, 0, line.size() - 2)
		return line[i].lerp(line[i + 1], (s - runs[i]) / maxf(runs[i + 1] - runs[i], 0.0001))

	## Which way the surface faces, evened out over a few meters. The strips are cut wherever something changes, and lit
	## as flat pieces they'd show as stripes across every climb.
	func up_at(s: float) -> Vector3:
		var from := maxf(s - 2.5, 0.0)
		var to := minf(s + 2.5, long)
		var way := side(s).orthogonal()
		if way.dot(at(to) - at(from)) < 0.0:
			way = -way
		var climb := (rise(to) - rise(from)) / maxf(to - from, 0.1)
		var out := side(s) * tilt(s)
		return Vector3(-way.x * climb - out.x, 1.0, -way.y * climb - out.y).normalized()

	func side(s: float) -> Vector2:
		var d := at(minf(s + 0.5, long)) - at(maxf(s - 0.5, 0.0))
		return Vector2(-d.y, d.x).normalized()


var streets: Array[Street] = []
var blend := 0.0           ## how far from the race's edge side streets keep to its height, 0 for level crossings
var route := PackedVector2Array()   ## the lap; the surface reaches this far from it:
var seen := 135.0
var parks: Array[PackedVector2Array] = []
var arches := []           ## [middle, how close]: steel arches carry the bridges here, so they need no pillars
var dressed := false       ## whether streets look different out of town. Cities made before 0.4.1 have sidewalks everywhere
var wild := {}             ## squares of open country, where grass takes the place of paving
var _park_bits := {}
var _park_boxes: Array[Rect2] = []
var land := PackedFloat32Array()
var land_from := Vector2.ZERO
var land_cols := 1
var land_cell := 6.0

var waters: Array = []      ## [shape without holes, height]
var _wet := {}              ## the same by tile

var spots: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var ups: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]   ## which way the corners of the roads and the first ones of the sidewalks face: those of the strips
var _tile := Rect2()        ## the one being laid
var splits := 0            ## tiles that had to be split because of a hole
var cut_tiles := 0

var _seg_a := PackedVector2Array()
var _seg_b := PackedVector2Array()
var _seg_from := PackedFloat32Array()
var _seg_street := PackedInt32Array()
# The same facts about each segment's street, which are looked up hundreds of thousands of times.
const EASE := 5.0           ## meters from a strip's end until the crossing has a height of its own
var _strip_ends := {}       ## where strips of the race end, by square
var _joins := {}            ## spots where two streets of the race meet, by both
var _seg_way := PackedVector2Array()
var _seg_square := PackedFloat64Array()   ## its length squared
var _seg_row := PackedFloat64Array()
var _seg_kind := PackedByteArray()        ## 1 for the race, 2 for tunnels
var _below := {}                         ## the bridges over each square
var _frames: Array[PackedVector2Array] = []   ## beams that carry bridges where pillars have no room right below
var _seg_butt := PackedByteArray()        ## 1 where its start leads onto a bridge, 2 where its end does
var _near := {}
var _wide := {}
var _discs := {}           ## crossings by square: [middle, half, row]
var _strips := {}          ## strips by tile: [road shape, row shape]
var _queue: Array[Rect2] = []
var _next := 0
var begun := false         ## the strips are laid, and the rest can stop and go on at any time
var halted := false        ## set from outside, to give up before the strips are laid
var _known := {}


func add(line: PackedVector2Array, row: float, half: float) -> Street:
	var s := Street.new()
	s.set_line(line)
	s.row = row
	s.half = half
	streets.append(s)
	return s


func add_crossing(at: Vector2, half: float, row: float) -> void:
	_into(_discs, Rect2(at, Vector2.ZERO).grow(row + MARGIN + 1.0), TILE, [at, half, row])


## Water, in pieces without holes.
func add_water(shape: PackedVector2Array, y: float) -> void:
	waters.append([shape, y])
	var box := Rect2(shape[0], Vector2.ZERO)
	for p in shape:
		box = box.expand(p)
	_into(_wet, box, TILE, waters[-1])


func wet(p: Vector2) -> bool:
	for w: Array in _wet.get(Vector2i((p / TILE).floor()), []):
		if Geometry2D.is_point_in_polygon(p, w[0]):
			return true
	return false


static func _into(squares: Dictionary, box: Rect2, size: float, what: Variant) -> void:
	for x in range(floori(box.position.x / size), floori(box.end.x / size) + 1):
		for y in range(floori(box.position.y / size), floori(box.end.y / size) + 1):
			var key := Vector2i(x, y)
			if squares.has(key):
				squares[key].append(what)
			else:
				squares[key] = [what]


## Call once every street is added: makes heights known.
func index() -> void:
	for k in streets.size():
		var s := streets[k]
		if s.deck:
			for i in s.line.size() - 1:
				_into(_below, Rect2(s.line[i], Vector2.ZERO).expand(s.line[i + 1]).grow(s.row + 7.0), HASH, k)
			continue
		for i in s.line.size() - 1:
			var n := _seg_a.size()
			_seg_a.append(s.line[i])
			_seg_b.append(s.line[i + 1])
			_seg_from.append(s.runs[i])
			_seg_street.append(k)
			var box := Rect2(s.line[i], Vector2.ZERO).expand(s.line[i + 1])
			_into(_near, box.grow(s.row + MARGIN + 1.0), HASH, n)
			_into(_wide, box.grow(s.row + REACH), HASH * 4.0, n)


## Written down once the streets are complete, because tunnels and the race are only marked after they're added.
func _note_segments() -> void:
	_seg_way.clear()
	_seg_square.clear()
	_seg_row.clear()
	_seg_kind.clear()
	_seg_butt.clear()
	for i in _seg_a.size():
		var s := streets[_seg_street[i]]
		var way := _seg_b[i] - _seg_a[i]
		_seg_way.append(way)
		_seg_square.append(maxf(way.length_squared(), 0.000001))
		_seg_row.append(s.row)
		_seg_kind.append(2 if s.tunnel else 1 if s.race else 0)
		_seg_butt.append((s.butt & 1 if _seg_from[i] <= 0.0 else 0) | (s.butt & 2 if _seg_b[i] == s.line[-1] else 0))
	_join_race()
	_note_ends()


## Which streets of the race go on into each other, directly or with only tiny ones in between, and where.
func _join_race() -> void:
	const TINY := 45.0      # all of them together
	_joins.clear()
	# Ends a hair apart are the same spot: each is noted in the squares around it, too.
	var ends := {}
	for i in streets.size():
		if streets[i].race and not streets[i].tunnel:
			for p: Vector2 in [streets[i].line[0], streets[i].line[-1]]:
				for x in range(-1, 2):
					for y in range(-1, 2):
						ends.get_or_add(Vector2i(p.floor()) + Vector2i(x, y), []).append([i, p])
	for i in streets.size():
		if not streets[i].race or streets[i].tunnel:
			continue
		for from: Vector2 in [streets[i].line[0], streets[i].line[-1]]:
			var todo: Array = [[from, 0.0, i]]
			while not todo.is_empty():
				var here: Array = todo.pop_back()
				for e: Array in ends.get(Vector2i((here[0] as Vector2).floor()), []):
					var k: int = e[0]
					if k == here[2] or k == i or here[0].distance_squared_to(e[1]) >= 0.01:
						continue
					var key := Vector2i(i, k)
					var where: PackedVector2Array = _joins.get(key, PackedVector2Array())
					if where.has(from):
						continue
					where.append(from)
					_joins[key] = where
					var far: float = here[1] + streets[k].long
					if far < TINY:
						var next := streets[k].line[-1] if streets[k].line[0].distance_squared_to(here[0]) < 0.05 else streets[k].line[0]
						todo.append([next, far, k])


## Where the strips of the race end and the crossings take over: street, how far along, spot, way on, side, and climb.
func _note_ends() -> void:
	_strip_ends.clear()
	for s in streets:
		if not s.race or s.tunnel or not s.deck and s.long - s.level.x - s.level.y <= 0.5:
			continue
		for last: bool in [false, true]:
			var v := s.long - s.level.y if last else s.level.x
			if s.deck:
				v = s.long if last else 0.0     # the road next to a bridge starts at the bridge's height
			elif v <= 0.05 or v >= s.long - 0.05:
				continue
			var back := clampf(v + (-1.0 if last else 1.0), 0.0, s.long)
			var side := s.side(v)
			var on := side.orthogonal()
			if on.dot(s.at(v) - s.at(back)) < 0.0:
				on = -on
			var climb := (s.rise(v) - s.rise(back)) / maxf(absf(v - back), 0.05)
			var spot := Rect2(s.at(v), Vector2.ZERO).grow(s.row + 3.0 + EASE)
			var from := Vector2i((spot.position / HASH).floor())
			var to := Vector2i((spot.end / HASH).floor())
			for x in range(from.x, to.x + 1):
				for y in range(from.y, to.y + 1):
					_strip_ends.get_or_add(Vector2i(x, y), []).append([s, v, s.at(v), on, side, climb])


const LOOK_CELL := 3.0


## Which squares of a few meters belong to freeways and dirt roads, up to this far past their edge.
func looks(past := 0.5) -> Dictionary:
	var out := {}
	# The race comes last, so side streets never spill onto it.
	for s: Street in streets.filter(func(o: Street) -> bool: return not o.race) + streets.filter(func(o: Street) -> bool: return o.race):
		if s.look == TOWN and (not s.race or out.is_empty()):
			continue
		var wide := ceili((s.row + past) / LOOK_CELL * 1.5)
		for k in ceili(s.long / 2.0) + 1:
			var v := minf(k * 2.0, s.long)
			var mid := s.at(v)
			var side := s.side(v)
			for m in range(-wide, wide + 1):
				var c := Vector2i(((mid + side * (s.row + past) * m / wide) / LOOK_CELL).floor())
				if s.look:
					out[c] = s.look
				else:
					out.erase(c)
	return out


func look_at(p: Vector2, known: Dictionary) -> int:
	return known.get(Vector2i((p / LOOK_CELL).floor()), COUNTRY if wild.has(Vector2i((p / (TILE * 4.0)).floor())) else TOWN)


## Everything needed to build the surface again, small enough to keep in a track.
func pack() -> Dictionary:
	var some := []
	for s in streets:
		some.append({"p": _flat(s.line), "row": snappedf(s.row, 0.01), "half": snappedf(s.half, 0.01), "level": [snappedf(s.level.x, 0.01), snappedf(s.level.y, 0.01)],
			"stops": _short(s.stops), "tall": _short(s.tall), "race": int(s.race)})
		if s.tunnel:
			some[-1]["tunnel"] = 1
		if s.deck:
			some[-1]["deck"] = 1
		if s.butt:
			some[-1]["butt"] = s.butt
		if s.look:
			some[-1]["look"] = s.look
		if not s.cant.is_empty():
			some[-1]["cant"] = Array(s.cant).map(func(f: float) -> float: return snappedf(f, 0.001))
	var crossings := {}
	for square: Array in _discs.values():
		for d: Array in square:
			crossings[d] = true
	var discs := []
	for d: Array in crossings:
		discs.append([snappedf(d[0].x, 0.01), snappedf(d[0].y, 0.01), snappedf(d[1], 0.01), snappedf(d[2], 0.01)])
	# Of the land, only what's near enough to be built.
	var box := Rect2(route[0], Vector2.ZERO)
	for p in route:
		box = box.expand(p)
	box = box.grow(seen + TILE * 2.0)
	var from := Vector2i(((box.position - land_from) / land_cell).floor())
	var to := Vector2i(((box.end - land_from) / land_cell).ceil())
	var heights := []
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			heights.append(snappedf(land[y * land_cols + x], 0.1))
	var country := []
	for c: Vector2i in wild:
		country.append_array([c.x, c.y])
	return {"dressed": int(dressed), "streets": some, "arches": arches.map(func(a: Array) -> Array: return [a[0].x, a[0].y, a[1]]), "wild": country, "crossings": discs, "parks": parks.map(_flat), "route": _flat(route), "seen": seen, "blend": blend,
		"water": waters.map(func(w: Array) -> Array: return [_flat(w[0]), snappedf(w[1], 0.01)]),
		"land": {"x": land_from.x + from.x * land_cell, "z": land_from.y + from.y * land_cell, "cell": land_cell, "cols": to.x - from.x + 1, "h": heights}}


static func unpack(d: Dictionary) -> CityGround:
	var g := CityGround.new()
	for c: Dictionary in d["streets"]:
		var s := g.add(_line(c["p"]), c["row"], c["half"])
		s.level = Vector2(c["level"][0], c["level"][1])
		s.stops = PackedFloat32Array(c["stops"])
		s.tall = PackedFloat32Array(c["tall"])
		s.tunnel = c.has("tunnel")
		s.deck = c.has("deck")
		s.butt = int(c.get("butt", 0))
		s.look = int(c.get("look", 0))
		s.cant = PackedFloat32Array(c.get("cant", []))
		s.race = bool(c["race"])
	for c: Array in d["crossings"]:
		g.add_crossing(Vector2(c[0], c[1]), c[2], c[3])
	for p: Array in d["parks"]:
		g.parks.append(_line(p))
	for w: Array in d.get("water", []):
		g.add_water(_line(w[0]), w[1])
	for a: Array in d.get("arches", []):
		g.arches.append([Vector2(a[0], a[1]), a[2]])
	var country: Array = d.get("wild", [])
	for i in range(0, country.size(), 2):
		g.wild[Vector2i(country[i], country[i + 1])] = true
	g.dressed = bool(d.get("dressed", 0))
	g.route = _line(d["route"])
	g.seen = d["seen"]
	g.blend = d["blend"]
	g.land = PackedFloat32Array(d["land"]["h"])
	g.land_from = Vector2(d["land"]["x"], d["land"]["z"])
	g.land_cell = d["land"]["cell"]
	g.land_cols = int(d["land"]["cols"])
	g.index()
	return g


static func _flat(line: PackedVector2Array) -> Array:
	var out := []
	for p in line:
		out.append(snappedf(p.x, 0.01))
		out.append(snappedf(p.y, 0.01))
	return out


static func _short(v: PackedFloat32Array) -> Array:
	return Array(v).map(func(f: float) -> float: return snappedf(f, 0.01))


static func _line(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, v.size(), 2):
		out.append(Vector2(v[i], v[i + 1]))
	return out


## Lays the straight stretches and lines up the tiles, for work().
func begin(spread := false) -> void:
	_note_segments()
	_reach_hills()
	for s in streets:
		if s.race:
			s.finer()
	var cores := _cores() if spread else 1
	if cores == 1:
		for s in streets:
			if halted:
				return
			_lay_strip(s)
	else:
		# A few streets each, about as much work for everyone.
		var all := 0
		for s in streets:
			all += s.stops.size() + 2
		var groups := [[]]
		var done := 0
		for s in streets:
			if done > all * groups.size() / (cores * 4):
				groups.append([])
			groups[-1].append(s)
			done += s.stops.size() + 2
		var parts: Array[CityGround] = []
		for k in groups.size():
			parts.append(_helper([]))
			parts[k]._strips = {}
		_share_out(groups.size(), cores, func(k: int) -> void:
			for s: Street in groups[k]:
				parts[k]._lay_strip(s))
		for part in parts:
			_take_in(part)
			for t: Vector2i in part._strips:
				if not _strips.has(t):
					_strips[t] = [[], []]
				for side in 2:
					_strips[t][side].append_array(part._strips[t][side])
	for s in streets:
		if s.deck and not halted:
			_lay_deck(s)
	var found := {}
	for i in route.size():
		var a := route[i]
		var b := route[(i + 1) % route.size()]
		var many := maxi(ceili(a.distance_to(b) / TILE), 1)
		for k in many:
			var p := a.lerp(b, float(k) / many)
			var mid := Vector2i((p / TILE).floor())
			if found.has(mid):
				continue
			found[mid] = true
	var wide := ceili(seen / TILE)
	var tiles := {}
	for mid: Vector2i in found:
		for x in range(-wide, wide + 1):
			var high := int(sqrt(maxf(wide * wide - x * x, 0.0)))
			for y in range(-high, high + 1):
				tiles[mid + Vector2i(x, y)] = true
	for t: Vector2i in tiles:
		_queue.append(Rect2(Vector2(t) * TILE, Vector2(TILE, TILE)))
	begun = true


## Works for about this long, and says whether it's done.
func work(ms: float) -> bool:
	var until := Time.get_ticks_usec() + int(minf(ms, 1.0e6) * 1000.0)
	while _next < _queue.size():
		_do_tile(_queue[_next])
		_next += 1
		if _next % 4 == 0 and Time.get_ticks_usec() > until:
			break
	return _next >= _queue.size()


## All the work at once, spread over the processor's cores where there are threads. Comes out in the same order either way.
func work_all() -> void:
	var cores := _cores()
	var left := _queue.size() - _next
	if cores == 1 or left < 200:
		work(INF)
		return
	var parts: Array[CityGround] = []
	var many := cores * 4
	for k in many:
		parts.append(_helper(_queue.slice(_next + left * k / many, _next + left * (k + 1) / many)))
	_share_out(many, cores, func(k: int) -> void: parts[k].work(INF))
	for part in parts:
		_take_in(part)
	_next = _queue.size()


static func _cores() -> int:
	# More than four mostly wait for each other.
	return clampi(OS.get_processor_count() - 1, 1, 4) if OS.has_feature("threads") else 1


static func _share_out(many: int, cores: int, job: Callable) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, many, cores, true))


func _take_in(part: CityGround) -> void:
	for kind in spots.size():
		spots[kind].append_array(part.spots[kind])
	for kind in ups.size():
		ups[kind].append_array(part.ups[kind])
	splits += part.splits
	cut_tiles += part.cut_tiles


## The same streets with some of the tiles. What's shared here is only read; what the work changes, each has its own.
func _helper(tiles: Array[Rect2]) -> CityGround:
	var g := CityGround.new()
	for what: String in ["streets", "parks", "arches", "wild", "waters", "route", "seen", "blend", "land", "land_from", "land_cell", "land_cols",
			"_seg_a", "_seg_b", "_seg_from", "_seg_street", "_seg_way", "_seg_square", "_seg_row", "_seg_kind", "_seg_butt", "_joins", "_strip_ends", "_below", "_near", "_wide", "_discs", "_wet", "_strips"]:
		g.set(what, get(what))
	g._queue = tiles
	return g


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


## The height of the ground anywhere: that of the street there, or the nearest one, easing into the real land away from them.
func ground(p: Vector2) -> float:
	var key := Vector2i(roundi(p.x * 50.0), roundi(p.y * 50.0))
	if _known.has(key):
		return _known[key]
	var out := _ground(Vector2(key) / 50.0)     # always the same, whichever tile asks first
	_known[key] = out
	return out


func _ground(p: Vector2) -> float:
	if _seg_way.size() != _seg_a.size():
		_note_segments()
	var best := 1e9
	var y := 0.0
	var race_d := 1e9
	var race_y := 0.0
	var from: Variant = _near.get(Vector2i((p / HASH).floor()))
	var inside := PackedInt32Array()
	var depths := PackedFloat32Array()
	var apart := PackedFloat32Array()
	var between := 0.0
	var latest := -2
	var under := 0.0
	var under_y := 0.0
	if from != null:
		var best_i := -1
		var race_i := -1
		for i: int in from:
			var a := _seg_a[i]
			var ab := _seg_way[i]
			var d := p.distance_to(a + ab * clampf((p - a).dot(ab) / _seg_square[i], 0.0, 1.0)) - _seg_row[i]
			var kind := _seg_kind[i]
			if _seg_butt[i]:
				# Where the race goes onto a bridge, the ground falls away under it.
				var t := (p - a).dot(ab) / _seg_square[i]
				if t < 0.0 and _seg_butt[i] & 1 or t > 1.0 and _seg_butt[i] & 2:
					var past := (-t if t < 0.0 else t - 1.0) * sqrt(_seg_square[i])
					d = maxf(absf((p - a).cross(ab)) / sqrt(_seg_square[i]) - _seg_row[i], 0.0) + past * 4.0
			if kind == 2:
				if d < -0.3 and d < under:
					under = d
					under_y = _rise_at(i, p)
				continue
			if d < best:
				best = d
				best_i = i
			if blend <= 0.0:
				continue
			if kind == 1:
				if d < race_d:
					race_d = d
					race_i = i
				if inside.is_empty():
					continue
			elif d >= 0.0 and inside.is_empty():
				continue
			var street := _seg_street[i]
			var last := _seg_street[inside[-1]] if not inside.is_empty() else -1
			if last == street:
				between = maxf(between, 0.0 if d >= 0.0 or i > latest + 1 else p.distance_to(a) - _seg_row[i])
			latest = i
			if d < 0.0 and kind == 0:
				if last != street:
					inside.append(i)
					depths.append(d)
					apart.append(1.0)
					between = d
				elif d > between:
					between = d
				elif between - minf(depths[-1], d) > 0.01 and between - depths[-1] > 0.01 and between - d > 0.01:
					# The street comes back in a tight bend. Both its legs count, the more clearly they are apart.
					if d < depths[-1]:
						apart[-1] *= clampf((between - depths[-1]) / 2.0, 0.0, 1.0)
						apart.append(1.0)
					else:
						apart.append(clampf((between - d) / 2.0, 0.0, 1.0))
					inside.append(i)
					depths.append(d)
					between = d
				elif d < depths[-1]:
					inside[-1] = i
					depths[-1] = d
					between = d
		if best_i >= 0 and best_i != race_i:
			y = _rise_at(best_i, p)
		# Where side streets lie over each other, one becomes the other bit by bit.
		if inside.size() > 1:
			var sum := 0.0
			var all := 0.0
			for k in inside.size():
				var weight := depths[k] * depths[k] * apart[k]
				sum += weight * _rise_at(inside[k], p)
				all += weight
			y = sum / all
		if race_i >= 0 and (best_i == race_i or race_d < blend and (race_d <= 0.0 or best <= 1.0)):
			race_y = _race_height(from, race_i, race_d, p)
			if best_i == race_i:
				y = race_y
	if under < minf(best, 0.0):
		return under_y
	if best > MARGIN:
		# Out here only the nearest street counts.
		var wider: Variant = _wide.get(Vector2i((p / (HASH * 4.0)).floor()))
		var nearest := -1
		for i: int in wider if wider != null else []:
			if _seg_kind[i] == 2:
				continue
			var a := _seg_a[i]
			var ab := _seg_way[i]
			var t := (p - a).dot(ab) / _seg_square[i]
			var d := p.distance_to(a + ab * clampf(t, 0.0, 1.0)) - _seg_row[i]
			if _seg_butt[i] and (t < 0.0 and _seg_butt[i] & 1 or t > 1.0 and _seg_butt[i] & 2):
				var past := (-t if t < 0.0 else t - 1.0) * sqrt(_seg_square[i])
				d = maxf(absf((p - a).cross(ab)) / sqrt(_seg_square[i]) - _seg_row[i], 0.0) + past * 4.0
			if d < best:
				best = d
				nearest = i
		if best > REACH:
			var land_here := land_at(p)
			return DRY if land_here < DRY and not land.is_empty() else land_here
		if nearest >= 0:
			y = _race_height(wider, nearest, best, p) if _seg_kind[nearest] == 1 and blend > 0.0 else _rise_at(nearest, p)
	if race_d < blend:
		var t := maxf(race_d, 0.0) / blend
		if race_d <= 0.0 or best <= 1.0:
			return race_y * (1.0 - t) + y * t
	if best <= 1.0:
		return y
	var bare := land_at(p)
	if bare < DRY and not land.is_empty():
		bare = DRY
	if best > REACH:
		return bare
	return lerpf(y, bare, (best - 1.0) / (REACH - 1.0))


## The race's height beside its middle. In a bend on a slope, the nearest piece of it changes suddenly, and its height would
## jump there. So the pieces about as near share the say, each as if it went straight on.
func _race_height(from: PackedInt32Array, nearest: int, least: float, p: Vector2) -> float:
	const SHARE := 10.0
	var sum := 0.0
	var all := 0.0
	for i: int in from:
		if _seg_kind[i] != 1:
			continue
		var ab := _seg_way[i]
		var t := (p - _seg_a[i]).dot(ab) / _seg_square[i]
		var d := p.distance_to(_seg_a[i] + ab * clampf(t, 0.0, 1.0)) - _seg_row[i]
		var weight := least + SHARE - d
		var long := sqrt(_seg_square[i])
		if i != nearest and (weight <= 0.0 or not _follows(i, nearest, p)):
			continue
		weight = maxf(weight, 0.01) ** 2
		var s := streets[_seg_street[i]]
		var run := _seg_from[i] + clampf(t * long, -6.0, long + 6.0)
		var lean := s.tilt(run) * clampf(ab.cross(p - _seg_a[i]) / long, -s.row, s.row)
		var past := run - clampf(run, 0.0, s.long)
		run -= past
		var y := s.rise(run)
		if past != 0.0:
			var back := clampf(run - signf(past), 0.0, s.long)
			y += (y - s.rise(back)) * minf(absf(past), 6.0)
		sum += weight * (y + lean)
		all += weight
	# Where a strip ends, its own height counts alone, or a ledge stands between the two. From there it eases away.
	var out := sum / all
	sum = out
	all = 1.0
	for e: Array in _strip_ends.get(Vector2i((p / HASH).floor()), []):
		var s: Street = e[0]
		var off: Vector2 = p - e[2]
		var ahead: float = off.dot(e[3])
		var across: float = off.dot(e[4])
		var say: float = (1.0 - smoothstep(0.0, EASE, absf(ahead))) * (1.0 - smoothstep(s.row + 0.5, s.row + 3.0, absf(across)))
		if say <= 0.0:
			continue
		say /= 1.001 - say
		sum += say * (s.rise(e[1]) + s.tilt(e[1]) * across + e[5] * ahead)
		all += say
	return sum / all


## Whether two pieces near a point are one stretch of road, not two parts of the race that pass each other.
func _follows(i: int, k: int, p: Vector2) -> bool:
	const FAR := 45.0
	if _seg_street[i] == _seg_street[k]:
		return absf(_seg_from[i] - _seg_from[k]) < FAR
	for a: Vector2 in _joins.get(Vector2i(_seg_street[i], _seg_street[k]), PackedVector2Array()):
		if a.distance_squared_to(p) < FAR * FAR:
			return true
	return false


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
	if s.deck:
		return     # later, because bridges side by side share their beams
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
		var ta := s.tilt(stops[i])
		var tb := s.tilt(stops[i + 1])
		_quad(ROAD, _up(a - na * h, ya - ta * h), _up(a + na * h, ya + ta * h), _up(b + nb * h, yb + tb * h), _up(b - nb * h, yb - tb * h))
		var ua := s.up_at(stops[i])
		var ub := s.up_at(stops[i + 1])
		ups[ROAD].append_array([ua, ua, ub, ua, ub, ub])
		for m: float in [-1.0, 1.0]:
			_quad(WALK, _up(a + na * h * m, ya + ta * h * m + KEEP), _up(a + na * r * m, ya + ta * r * m + KEEP), _up(b + nb * r * m, yb + tb * r * m + KEEP), _up(b + nb * h * m, yb + tb * h * m + KEEP))
			ups[WALK].append_array([ua, ua, ub, ua, ub, ub])
			_curb(a + na * h * m, b + nb * h * m, ya + ta * h * m, yb + tb * h * m, na * m, nb * m)
			if not s.tunnel:
				_hold(a + na * r * m, b + nb * r * m, ya + ta * r * m, yb + tb * r * m, (na + nb) * m * 0.03)
		if s.tunnel:
			_cover(a, b, na * r, nb * r, ya, yb, i == 0, i == stops.size() - 2)
	for e in 0 if s.tunnel else 2:
		var v := stops[-1] if e else stops[0]
		var side := s.side(v)
		var ahead := side.orthogonal() * 0.06
		if ahead.dot(s.at(v) - s.at(stops[0] if e else stops[-1])) < 0.0:
			ahead = -ahead
		for k in 6:
			var l := s.row * (k / 3.0 - 1.0)
			var r := s.row * ((k + 1) / 3.0 - 1.0)
			_hold(s.at(v) + side * l, s.at(v) + side * r, s.rise(v) + s.tilt(v) * l, s.rise(v) + s.tilt(v) * r, ahead)     # leans like the road
	# Tiles leave this out, all but a few centimeters, so no gap shows between the two.
	for wide: float in [s.half, s.row]:
		var one := PackedVector2Array()
		var two := PackedVector2Array()
		for v in stops:
			one.append(s.at(v) - s.side(v) * wide)
			two.append(s.at(v) + s.side(v) * wide)
		two.reverse()
		one.append_array(two)
		if Geometry2D.is_polygon_clockwise(one):
			one.reverse()
		for part in Geometry2D.offset_polygon(one, -0.15, Geometry2D.JOIN_MITER):
			if Geometry2D.is_polygon_clockwise(part):
				continue
			var tiles := {}
			for v in stops:
				for m: float in [-1.0, 0.0, 1.0]:
					var at := s.at(v) + s.side(v) * wide * m
					for t: Array in [[-6.0, -6.0], [6.0, -6.0], [-6.0, 6.0], [6.0, 6.0]]:
						tiles[Vector2i(((at + Vector2(t[0], t[1])) / TILE).floor())] = true
			for v in range(int(stops[0]), ceili(stops[-1]) + 1, 6):
				for m in range(-3, 4):
					tiles[Vector2i(((s.at(clampf(v, stops[0], stops[-1])) + s.side(v) * wide * m / 3.0) / TILE).floor())] = true
			for t: Vector2i in tiles:
				if not _strips.has(t):
					_strips[t] = [[], []]
				_strips[t][0 if wide == s.half else 1].append(part)


## The map often ends a bridge at a hillside that was cut back for the streets below it. Such a bridge goes on, level,
## until it's inside the hill or on a street there, instead of stopping in mid-air.
func _reach_hills() -> void:
	const MOST := 60.0
	const STRIDE := 3.0
	for k in streets.size():
		var s := streets[k]
		if not s.deck or s.race:
			continue
		for last: bool in [false, true]:
			var end := s.line[-1] if last else s.line[0]
			var y := s.rise(s.long if last else 0.0)
			if ground(end) > y - 1.5 or streets.any(func(o: Street) -> bool:
					return o != s and o.at(o.project(end)).distance_to(end) < 2.0 and absf(o.rise(o.project(end)) - y) < 1.5):
				continue     # it arrives somewhere
			var way := (end - (s.line[-2] if last else s.line[1])).normalized()
			var far := 0.0
			var free := true
			while free and far <= MOST and ground(end + way * far) < y - 0.6:
				far += STRIDE
				var p := end + way * far
				for m: float in [-1.0, 0.0, 1.0]:
					var q := p + way.orthogonal() * s.row * m
					free = free and not (on_race(q, 1.0) and absf(ground(q) - y) < 7.0) and not (far > 12.0 and _meets_other(s, q, y))
			if not free or far > MOST:
				continue
			far += STRIDE * 2.0
			_go_on(s, last, end + way * far, y, far)
			var square := Rect2(end, Vector2.ZERO).expand(end + way * far).grow(s.row + 7.0)
			_into(_below, square, HASH, k)


## Makes a street longer at one end, level from there on.
static func _go_on(s: Street, last: bool, to: Vector2, y: float, far: float) -> void:
	var before := s.long
	var long := before + far
	var many := maxi(ceili(long / maxf(before / maxi(s.tall.size() - 1, 1), 0.5)), 2)
	var tall := PackedFloat32Array()
	for i in many + 1:
		var at := long * i / many - (0.0 if last else far)
		tall.append(y if at < 0.0 or at > before else s.rise(at))
	var stops := PackedFloat32Array()
	for v in s.stops:
		stops.append(v if last else v + far)
	var k := 0.0
	while k < far:
		stops.append(before + k if last else k)
		k += 4.0
	stops.append(long if last else 0.0)
	stops.sort()
	var line := s.line.duplicate()
	if last:
		line.append(to)
		s.buried.y = 9.0
	else:
		line.insert(0, to)
		s.buried.x = 9.0
	s.set_line(line)
	s.tall = tall
	s.stops = stops


## Land and sidewalks stay below the road of a bridge, and only rise past it a little beside it. Where a bridge begins,
## the land is often as high as its road, or higher.
func _under_bridges(p: Vector2, y: float, kind: int) -> float:
	if kind != GRASS and kind != YARD and kind != WALK:
		return y
	for k: int in _below.get(Vector2i((p / HASH).floor()), []):
		var s := streets[k]
		var at := s.project(p)
		if at < s.buried.x or s.buried.y > 0.0 and at > s.long - s.buried.y:
			continue
		var beside := maxf(s.at(at).distance_to(p) - s.row - 4.0, 0.0)     # the land's triangles are this large
		var most := s.rise(at) - 0.15 + beside * 2.0
		# A street's sidewalk much higher up belongs to a street that passes over it.
		if beside < 3.0 and y > most and (kind != WALK or y < most + 1.0 and s.at(at).distance_to(p) < s.row + 0.5):
			y = most
	return y


## Which way the road next to a bridge's end runs across, so the two meet in one line.
func _across_end(s: Street, last: bool) -> Vector2:
	var spot := s.line[-1] if last else s.line[0]
	var mine := s.side(s.long if last else 0.0)
	for o in streets:
		if o == s or o.deck or o.race != s.race:
			continue
		for e in 2:
			if (o.line[-1] if e else o.line[0]).distance_squared_to(spot) < 0.01:
				var way := (o.line[-1] - o.line[-2]) if e else (o.line[1] - o.line[0])
				var side := way.normalized().orthogonal()
				side *= signf(side.dot(mine))
				if side.dot(mine) > 0.97:
					return side
	return mine


## A bridge: the road with a wall on both sides, solid down to the ground while it's low, and on pillars further up.
func _lay_deck(s: Street) -> void:
	const THICK := 1.2
	const SOLID := 3.4       # with less room than this below, it's a ramp
	const WALL := 1.0
	var stops := PackedFloat32Array([0.0])
	for v in s.stops:
		if v > stops[-1] + 0.05 and v < s.long - 0.05:
			stops.append(v)
	stops.append(s.long)
	var solid := PackedByteArray()
	for i in stops.size() - 1:
		var mid := (stops[i] + stops[i + 1]) / 2.0
		var low := s.rise(mid) - ground(s.at(mid)) < SOLID
		for m: float in [-1.0, 0.0, 1.0]:
			low = low and not _on_street(s.at(mid) + s.side(mid) * s.row * m)
		solid.append(int(low))
	var next_pillar := 11.0
	for i in stops.size() - 1:
		var a := s.at(stops[i])
		var b := s.at(stops[i + 1])
		# A hair longer than it is, so no line shows where it meets the road.
		if i == 0:
			a -= (b - a).normalized() * 0.05
		if i == stops.size() - 2:
			b += (b - a).normalized() * 0.05
		var na := s.side(stops[i]) if i else _across_end(s, false)
		var nb := s.side(stops[i + 1]) if i < stops.size() - 2 else _across_end(s, true)
		var ya := s.rise(stops[i])
		var yb := s.rise(stops[i + 1])
		var h := s.half
		var r := s.row
		_quad(ROAD, _up(a - na * h, ya), _up(a + na * h, ya), _up(b + nb * h, yb), _up(b - nb * h, yb))
		var ua := s.up_at(stops[i])
		var ub := s.up_at(stops[i + 1])
		ups[ROAD].append_array([ua, ua, ub, ua, ub, ub])
		var under := [ya - THICK, yb - THICK]
		for m: float in [-1.0, 1.0]:
			_quad(WALK, _up(a + na * h * m, ya + KEEP), _up(a + na * r * m, ya + KEEP), _up(b + nb * r * m, yb + KEEP), _up(b + nb * h * m, yb + KEEP))
			ups[WALK].append_array([ua, ua, ub, ua, ub, ub])
			_curb(a + na * h * m, b + nb * h * m, ya, yb, na * m, nb * m)
			var pa := a + na * r * m
			var pb := b + nb * r * m
			var qa := a + na * (r + 0.3) * m
			var qb := b + nb * (r + 0.3) * m
			_quad(CURB, _up(pa, ya), _up(pb, yb), _up(pb, yb + WALL), _up(pa, ya + WALL))
			_quad(CURB, _up(pa, ya + WALL), _up(pb, yb + WALL), _up(qb, yb + WALL), _up(qa, ya + WALL))
			var la: float = minf(ground(qa) - 0.3, under[0]) if solid[i] else under[0]
			var lb: float = minf(ground(qb) - 0.3, under[1]) if solid[i] else under[1]
			_quad(CURB, _up(qa, ya + WALL), _up(qb, yb + WALL), _up(qb, lb), _up(qa, la))
		if not solid[i]:
			_quad(CURB, _up(a - na * r, under[0]), _up(b - nb * r, under[1]), _up(b + nb * r, under[1]), _up(a + na * r, under[0]))
		# Where the ramp ends and the pillars begin, and at both ends.
		for e in 2:
			var j := i - 1 + e * 2
			if solid[i] and (j < 0 or j >= solid.size() or not solid[j]):
				var at: Vector2 = [a, b][e]
				var n: Vector2 = [na, nb][e]
				var y: float = [ya, yb][e]
				_quad(CURB, _up(at - n * r, y), _up(at + n * r, y), _up(at + n * r, ground(at + n * r) - 0.3), _up(at - n * r, ground(at - n * r) - 0.3))
		if stops[i + 1] >= next_pillar and not solid[i]:
			var clear := not arches.any(func(a: Array) -> bool: return b.distance_to(a[0]) < a[1])
			for m: float in [-0.55, 0.55]:
				var p := b + nb * r * m
				clear = clear and not _on_street(p) and not _on_street(p + nb.orthogonal() * 1.5) and not _on_street(p - nb.orthogonal() * 1.5)
			if clear and stops[i + 1] < s.long - 4.0:
				for m: float in [-0.55, 0.55]:
					_pillar(b + nb * r * m, nb, under[1])
				next_pillar = stops[i + 1] + 22.0
			elif stops[i + 1] >= next_pillar + 8.0 and stops[i + 1] < s.long - 4.0 and not arches.any(func(a: Array) -> bool: return b.distance_to(a[0]) < a[1]):
				if _frame(s, b, nb, under[1]):
					next_pillar = stops[i + 1] + 22.0


## A beam below the bridge, on pillars beside the streets that run under it. Whether the bridge is held up here.
func _frame(s: Street, at: Vector2, side: Vector2, top: float) -> bool:
	const FAR := 12.0        # how far out a pillar may stand
	const DEEP := 1.1
	const ROOM := 5.2        # above the streets below
	for f in _frames:
		if Geometry2D.segment_intersects_segment(f[0], f[1], at - side * s.row, at + side * s.row) != null or Geometry2D.get_closest_point_to_segment(at, f[0], f[1]).distance_to(at) < 14.0:
			return true      # the bridge beside this one has its beam here
	var feet: Array[Vector2] = []
	for m: float in [-1.0, 1.0]:
		var out := s.row * 0.55
		while out < s.row + FAR:
			var p := at + side * m * out
			var ahead := side.orthogonal() * 1.5
			if not _on_street(p) and not _on_street(p + ahead) and not _on_street(p - ahead) and not _under_other(s, p):
				feet.append(p)
				break
			out += 0.7
	if feet.size() < 2:
		return false
	# Low enough for every bridge it passes below, and high enough for what drives there.
	var carried := top
	var many := ceili(feet[0].distance_to(feet[1]) / 1.5)
	for k in many + 1:
		var p := feet[0].lerp(feet[1], float(k) / many)
		for n: int in _below.get(Vector2i((p / HASH).floor()), []):
			var o := streets[n]
			var v := o.project(p)
			if o != s and o.at(v).distance_to(p) < o.row + 0.5 and o.rise(v) - 1.2 > top - 3.0:
				carried = minf(carried, o.rise(v) - 1.2)
	for k in many + 1:
		var p := feet[0].lerp(feet[1], float(k) / many)
		if _on_street(p) and carried - DEEP - ground(p) < ROOM:
			return false
	var way := (feet[1] - feet[0]).normalized()
	var ahead := way.orthogonal() * 0.7
	var from := feet[0] - way * 0.9
	var to := feet[1] + way * 0.9
	var ring := [from - ahead, to - ahead, to + ahead, from + ahead]
	for k in 4:
		_quad(CURB, _up(ring[k], carried), _up(ring[(k + 1) % 4], carried), _up(ring[(k + 1) % 4], carried - DEEP), _up(ring[k], carried - DEEP))
	_quad(CURB, _up(ring[0], carried - DEEP), _up(ring[1], carried - DEEP), _up(ring[2], carried - DEEP), _up(ring[3], carried - DEEP))
	_quad(CURB, _up(ring[0], carried), _up(ring[1], carried), _up(ring[2], carried), _up(ring[3], carried))
	for p in feet:
		_pillar(p, side, carried - DEEP)
	if top - carried > 0.1:
		for m: float in [-0.55, 0.55]:
			_pillar(at + side * s.row * m, side, top, carried - 0.1)
	_frames.append(PackedVector2Array([from, to]))
	return true


## Whether another bridge is at about this height here.
func _meets_other(s: Street, p: Vector2, y: float) -> bool:
	for k: int in _below.get(Vector2i((p / HASH).floor()), []):
		var o := streets[k]
		var at := o.project(p)
		if o != s and o.at(at).distance_to(p) < o.row + 0.5 and absf(o.rise(at) - y) < 2.5:
			return true
	return false


## Whether another bridge passes over this spot, which a pillar would run into.
func _under_other(s: Street, p: Vector2) -> bool:
	for k: int in _below.get(Vector2i((p / HASH).floor()), []):
		var o := streets[k]
		if o != s and o.at(o.project(p)).distance_to(p) < o.row + 1.2:
			return true
	return false


func _pillar(at: Vector2, side: Vector2, top: float, low := -INF) -> void:
	if low == -INF:
		low = ground(at) - 0.3
	var ahead := side.orthogonal()
	var ring := [at - side * 0.6 - ahead * 0.6, at + side * 0.6 - ahead * 0.6, at + side * 0.6 + ahead * 0.6, at - side * 0.6 + ahead * 0.6]
	for k in 4:
		_quad(CURB, _up(ring[k], top), _up(ring[(k + 1) % 4], top), _up(ring[(k + 1) % 4], low), _up(ring[k], low))


## The ground over a piece of tunnel, from the land on one side to the land on the other. Where the land is too low to
## cover it, the roof shows, with walls down to the ground.
func _cover(a: Vector2, b: Vector2, na: Vector2, nb: Vector2, ya: float, yb: float, first: bool, last: bool) -> void:
	const ROOF := 7.6
	const OUT := 1.02
	var land: Array[float] = []
	var tops: Array[Vector3] = []
	for k: Array in [[a, na, ya], [b, nb, yb]]:
		for m: float in [-OUT, OUT]:
			var at: Vector2 = k[0] + k[1] * m
			var y := ground(at)
			land.append(y)
			tops.append(_up(at, maxf(y, k[2] + ROOF)))
	_quad(YARD, tops[0], tops[1], tops[3], tops[2])
	for m in 2:
		if tops[m].y > land[m] + 0.03 or tops[m + 2].y > land[m + 2] + 0.03:
			_quad(YARD, tops[m], tops[m + 2], tops[m + 2] + Vector3.UP * (land[m + 2] - 0.2 - tops[m + 2].y), tops[m] + Vector3.UP * (land[m] - 0.2 - tops[m].y))
	# Over the mouth.
	for e in 2:
		if [first, last][e]:
			var one := tops[e * 2]
			var two := tops[e * 2 + 1]
			var low: float = [ya, yb][e] + 6.4
			_quad(YARD, one, two, Vector3(two.x, low, two.z), Vector3(one.x, low, one.z))


## A wall where the ground just past the edge of a street belongs to another one, higher up or lower down.
func _hold(a: Vector2, b: Vector2, ya: float, yb: float, out: Vector2) -> void:
	var ga := ground(a + out)
	var gb := ground(b + out)
	if absf(ga - ya) > 0.06 or absf(gb - yb) > 0.06:
		_quad(YARD, _up(a, ya + KEEP), _up(b, yb + KEEP), _up(b, gb), _up(a, ga))


## The stone edge of a sidewalk: a light top and the face toward the road.
func _curb(a: Vector2, b: Vector2, ya: float, yb: float, na: Vector2, nb: Vector2) -> void:
	# A hair longer than it is, and the face reaches the top, or pinholes show between the pieces.
	var long := a.distance_to(b)
	if long > 0.01:
		var more := (b - a) / long * LAP
		var climb := (yb - ya) / long * LAP
		a -= more
		b += more
		ya -= climb
		yb += climb
	_quad(CURB, _up(a, ya + KEEP + 0.01), _up(a + na * 0.22, ya + KEEP + 0.01), _up(b + nb * 0.22, yb + KEEP + 0.01), _up(b, yb + KEEP + 0.01))
	_quad(CURB, _up(a, ya + KEEP + 0.01), _up(b, yb + KEEP + 0.01), _up(b, yb - 0.04), _up(a, ya - 0.04))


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
	_tile = r
	var inside: Array[PackedVector2Array] = [_square(r)]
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
	var strips: Array = _strips.get(Vector2i((r.get_center() / TILE).floor()), [[], []])
	for s: PackedVector2Array in strips[0]:
		road = _without(road, s)
	for s: PackedVector2Array in strips[1]:
		walk = _without(walk, s)
	if (_holed(road) or _holed(walk) or _holed(yard)) and r.size.x > 0.7:
		_halve(r)
		return
	for k: int in lines.keys():
		if streets[k].tunnel:
			lines.erase(k)
	for s in _along_race(road, lines):
		_fill(ROAD, s, 0.0)
	for s in _along_race(walk, lines):
		_fill(WALK, s, KEEP)
	for s in walk:
		_edge(s, curbs, r)
	for s in yard:
		_fill_yard(s)


## Cuts shapes along the edge of the race, so a side street on another level starts to climb or drop there,
## not in the middle of the race.
func _along_race(shapes: Array[PackedVector2Array], lines: Dictionary) -> Array[PackedVector2Array]:
	if blend <= 0.0 or lines.keys().all(func(k: int) -> bool: return streets[k].race):
		return shapes
	# The race as one shape, so it's only cut along its outer edge.
	var race: Array[PackedVector2Array] = []
	for k: int in lines:
		var s := streets[k]
		if not s.race:
			continue
		var part := PackedVector2Array()
		var some: Array = lines[k]
		for n in some.size():
			if part.is_empty() or some[n - 1] != some[n] - 1:
				part.append(_seg_a[some[n]])
			part.append(_seg_b[some[n]])
		for band in Geometry2D.offset_polyline(part, s.row, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
			var apart: Array[PackedVector2Array] = []
			for other in race:
				var both := Geometry2D.merge_polygons(band, other)
				if both.size() == 1:
					band = both[0]
				else:
					apart.append(other)
			apart.append(band)
			race = apart
	var out: Array[PackedVector2Array] = []
	for band in race:
		# Both sides overlap a little, or hairlines show between them.
		var wide := Geometry2D.offset_polygon(band, 0.15, Geometry2D.JOIN_MITER)
		var left: Array[PackedVector2Array] = []
		for shape in shapes:
			var rest := Geometry2D.clip_polygons(shape, band)
			var inside: Array[PackedVector2Array] = []
			for w in wide:
				inside.append_array(Geometry2D.intersect_polygons(shape, w))
			if rest.is_empty() or inside.is_empty() or _holed(inside) or _holed(rest):
				left.append(shape)
				continue
			out.append_array(inside)
			left.append_array(rest)
		shapes = left
	out.append_array(shapes)
	return out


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
	var left: Array[PackedVector2Array] = [shape]
	if not waters.is_empty():
		var mid := Vector2.ZERO
		for p in shape:
			mid += p / shape.size()
		for w: Array in _wet.get(Vector2i((mid / TILE).floor()), []):
			for s in left:
				for g in Geometry2D.intersect_polygons(s, w[0]):
					_pour(g, w[1])
			left = _without(left, w[0])
		if _holed(left):
			# An island in the water: fill it over, the water shows around its quay.
			left = left.filter(func(s: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(s))
	if parks.is_empty() and wild.is_empty():
		for s in left:
			_fill(YARD, s, 0.08)
		return
	for p in _parks_near(shape[0]):
		for s in left:
			for g in Geometry2D.intersect_polygons(s, p):
				_fill(GRASS, g, 0.08)
		left = _without(left, p)
	for s in left:
		_fill(YARD, s, 0.08)


## The pieces of parks around a spot, cut to squares of a few tiles. Whole parks can have a thousand corners.
func _parks_near(p: Vector2) -> Array[PackedVector2Array]:
	const SIDE := TILE * 4.0
	var key := Vector2i((p / SIDE).floor())
	if not _park_bits.has(key):
		var bits: Array[PackedVector2Array] = []
		var box := Rect2(Vector2(key) * SIDE, Vector2(SIDE, SIDE)).grow(TILE)
		if _park_boxes.size() != parks.size():
			_park_boxes.clear()
			for park in parks:
				var around := Rect2(park[0] if not park.is_empty() else Vector2.ZERO, Vector2.ZERO)
				for q in park:
					around = around.expand(q)
				_park_boxes.append(around)
		for n in parks.size():
			if not _park_boxes[n].intersects(box, true):
				continue
			var park := parks[n]
			for bit in Geometry2D.intersect_polygons(park, _square(box)):
				if not Geometry2D.is_polygon_clockwise(bit):
					bits.append(bit)
		for x in range(-1, 2) if not wild.is_empty() else []:
			for y in range(-1, 2):
				bits.append_array(_country(key + Vector2i(x, y), SIDE))
		_park_bits[key] = bits
	return _park_bits[key]


## The part of a square that's open country, with slanted edges where it meets the town.
func _country(at: Vector2i, size: float) -> Array[PackedVector2Array]:
	var here: bool = wild.has(at)
	var corner := Vector2(at) * size
	var out: Array[PackedVector2Array] = []
	var ring := PackedVector2Array()
	for k in 4:
		var one := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1)][k] as Vector2i
		var two := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][k] as Vector2i
		var p := corner + ([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][k] as Vector2) * size
		var a := p - Vector2(one) * size / 2.0
		var b := p - Vector2(two) * size / 2.0
		var cut: bool = wild.has(at + one) != here and wild.has(at + two) != here
		if here:
			ring.append_array([b, a] if cut else [p])
		elif cut:
			var bit := PackedVector2Array([p, a, b])
			if Geometry2D.is_polygon_clockwise(bit):
				bit.reverse()
			out.append(bit)
	if here:
		if Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		out.append(ring)
	return out


## Flat water, with a quay wherever it meets land or a street.
func _pour(shape: PackedVector2Array, y: float) -> void:
	for i in Geometry2D.triangulate_polygon(shape):
		spots[WATER].append(Vector3(shape[i].x, y, shape[i].y))
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var long := a.distance_to(b)
		if long < 0.03:
			continue
		var mid := (a + b) / 2.0 + (b - a).orthogonal() / long * 0.08
		if wet(mid) and not _on_street(mid):
			continue
		var many := maxi(ceili(long / STEP - 0.01), 1)
		for k in many:
			var p := a.lerp(b, float(k) / many)
			var q := a.lerp(b, float(k + 1) / many)
			_quad(CURB, _up(p, ground(p) + KEEP), _up(q, ground(q) + KEEP), _up(q, y - 0.1), _up(p, y - 0.1))


## Whether a spot is on the race's street, or this close to it.
func on_race(p: Vector2, room := 0.0) -> bool:
	for i: int in _near.get(Vector2i((p / HASH).floor()), []):
		var s := streets[_seg_street[i]]
		if s.race and Geometry2D.get_closest_point_to_segment(p, _seg_a[i], _seg_b[i]).distance_to(p) < s.row + room:
			return true
	return false


func _on_street(p: Vector2) -> bool:
	for i: int in _near.get(Vector2i((p / HASH).floor()), []):
		if Geometry2D.get_closest_point_to_segment(p, _seg_a[i], _seg_b[i]).distance_to(p) < streets[_seg_street[i]].row:
			return true
	return false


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
		var axis := 1 if absf(a.x - b.x) < 0.002 else 0 if absf(a.y - b.y) < 0.002 else -1
		if axis >= 0:
			# Tiles meet here. Both split the edge at the same places, or gaps show. Where the ground bends, open
			# ground needs the places in between too: on a cliff, the gap would be as tall as the cliff.
			ring.append(a)
			var way := signf(b[axis] - a[axis])
			var at := (floorf(a[axis] / STEP) + 1.0 if way > 0.0 else ceilf(a[axis] / STEP) - 1.0) * STEP
			while (b[axis] - at) * way > 0.02:
				if (at - a[axis]) * way > 0.02:
					var p := a
					p[axis] = at
					if step == STEP or posmod(roundi(at / STEP), 2) == 0 or _bends(p, axis):
						ring.append(p)
				at += STEP * way
			continue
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
		# Open ground is split the same on both sides, so only streets need to reach across.
		var at := _lapped(p) if kind < CURB else p
		tall.append(_up(at, _under_bridges(at, ground(at) + up, kind)))
	var into := spots[kind]
	for i in order:
		into.append(tall[i])
	if kind == ROAD:
		var faces := _faces(ring, tall)
		var known := ups[ROAD]
		for i in order:
			known.append(faces[i])
		ups[ROAD] = known
	if kind == GRASS or kind == YARD:
		# A skirt where it meets a street. The two have their corners at different places, so on slopes and bends
		# their edges drift a few centimeters apart, and this is what shows through. It starts a little higher than
		# the ground: sidewalks lie higher too, and from this side one could look in under their edge.
		var low := Vector3(0, SKIRT, 0)
		var rim := Vector3(0, RIM, 0)
		for i in ring.size():
			var k := (i + 1) % ring.size()
			if not _on_side(ring[i], ring[k]):
				into.append_array([tall[i] + rim, tall[k] + rim, tall[k] - low, tall[i] + rim, tall[k] - low, tall[i] - low])
	spots[kind] = into


## Which way the road faces at each corner of a piece. Lit as flat triangles, sloping junctions look folded.
func _faces(ring: PackedVector2Array, tall: PackedVector3Array) -> PackedVector3Array:
	const REACHED := 1.5
	var out := PackedVector3Array()
	# Most pieces are one plane, and then all corners face the way it does.
	var mid := Vector3.ZERO
	for p in tall:
		mid += p
	mid /= tall.size()
	var xx := 0.0
	var xz := 0.0
	var zz := 0.0
	var xy := 0.0
	var zy := 0.0
	for p in tall:
		var d := p - mid
		xx += d.x * d.x
		xz += d.x * d.z
		zz += d.z * d.z
		xy += d.x * d.y
		zy += d.z * d.y
	var area := xx * zz - xz * xz
	if area > 0.01:
		var face := Vector3((xz * zy - zz * xy) / area, 1.0, (xz * xy - xx * zy) / area)
		var off := 0.0
		for p in tall:
			off = maxf(off, absf((p - mid).dot(face)))
		if off < 0.03:
			out.resize(ring.size())
			out.fill(face.normalized())
			return out
	for p in ring:
		var here := ground(p)
		var up := Vector3(0, REACHED * 2.0, 0)
		for axis in 2:
			var off := Vector2.ZERO
			off[axis] = REACHED
			var one := ground(p - off) - here
			var two := here - ground(p + off)
			# Beside a ledge only the side the road is on counts.
			if absf(one - two) > 0.35:
				one = one if absf(one) < absf(two) else two
				two = one
			up[axis * 2] = one + two
		out.append(up.normalized())
	return out


## Whether an edge runs along the side of the tile.
func _on_side(a: Vector2, b: Vector2) -> bool:
	for axis in 2:
		for side: float in [_tile.position[axis], _tile.end[axis]]:
			if absf(a[axis] - side) < 0.003 and absf(b[axis] - side) < 0.003:
				return true
	return false


## Whether the ground isn't straight between the two spots a step before and after this one.
func _bends(p: Vector2, axis: int) -> bool:
	var off := Vector2.ZERO
	off[axis] = STEP
	return absf(ground(p) * 2.0 - ground(p - off) - ground(p + off)) > 0.02


## A spot on the edge of the tile, moved a little into the next one. Any other spot stays where it is.
func _lapped(p: Vector2) -> Vector2:
	var out := p
	for axis in 2:
		if absf(p[axis] - _tile.position[axis]) < 0.003:
			out[axis] -= LAP
		elif absf(p[axis] - _tile.end[axis]) < 0.003:
			out[axis] += LAP
	return out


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
				if not _on_bridge((p + q) / 2.0):
					_curb(p, q, ground(p), ground(q), -out, -out)


## Whether the road of a bridge lies right over this spot, as where it begins. No curb belongs across it.
func _on_bridge(p: Vector2) -> bool:
	for k: int in _below.get(Vector2i((p / HASH).floor()), []):
		var s := streets[k]
		var at := s.project(p)
		if s.at(at).distance_to(p) < s.half - 0.1 and absf(s.rise(at) - ground(p)) < 0.6:
			return true
	return false
