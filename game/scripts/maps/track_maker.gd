class_name TrackMaker
extends RefCounted
## Turns a route through real streets into a race track, with the hills, buildings, water and trees
## around it. Runs on a worker thread. The result has the same format as the built-in tracks.

const SCALE := 0.8          ## a little smaller than life, so places come by faster
const WIDTH := 15.0
const VERGE := 2.5
const SHOULDER := WIDTH / 2.0 + VERGE
const STEP := 3.0
const TIGHTEST := 21.0
const HAIRPIN := 16.0        ## the tightest corner allowed where the road doubles back. The inside edge needs room too
const STEEPEST := 0.2
const CLIMB := 0.11          ## the steepest average slope. Mountains above that are scaled down, road and land together
const RUN_UP := 50.0        ## road before the start line and after the finish on A to B tracks
const RUN_OUT := 80.0
const CREST := 90.0         ## the smallest circle a hilltop follows
const LIFT := 8.5           ## how far a flyover clears the road below
const REACH := 230.0
const SIGHT := 420.0        ## how close famous buildings must be to show up
const SHORTEST := 450.0
const LONGEST := 9000.0         ## one lap
const LONGEST_OPEN := 20000.0   ## A to B
const CREDIT := "Map data (c) OpenStreetMap contributors, ODbL 1.0, by OpenFreeMap and OpenMapTiles. Elevation: Terrain Tiles."
const VERSION := 15         ## tracks made by older versions are rebuilt when opened
const DECK := 6.5           ## height of each bridge level
const RAMP := 0.11          ## how steeply roads climb to bridges and dip into tunnels
const NEARBY := 170.0       ## how far out streets are drawn

## What the land is used for, from the map's own zones, then from the photo where the map says nothing.
enum Zone { UNKNOWN, BUILT, OPEN, WOODS, FIELD }   # nothing grows on a FIELD but crops and grass
const BUILT_USES: Array[String] = ["residential", "commercial", "retail", "industrial", "garages", "school", "university", "college", "hospital", "kindergarten", "library", "military", "bus_station"]
const OPEN_USES: Array[String] = ["cemetery", "pitch", "playground", "track", "zoo", "theme_park", "recreation_ground", "grass", "quarry", "dam"]
const FIELD_USES: Array[String] = ["farmland", "wetland", "pitch", "track", "sand", "rock", "ice"]
const BLOCK := 40.0         ## meters across the squares that buildings and streets are counted in
const WELL_MAPPED := 8      ## this many real buildings around means a gap is a real gap
const MOST_TREES := 3200

var progress := 0.0
var _tiles := {}            ## Vector2i: GeoTile
var _heights := {}          ## Vector2i: Image of encoded elevation
var _net: RoadNet
var _loop := true
var _path := PackedVector2Array()
var _tall := PackedFloat32Array()
var _kinds := PackedByteArray()
var _crossings: Array[Vector2i] = []
var _buckets := {}
var _base := 0.0
var _rng := RandomNumberGenerator.new()
var _photos := {}
var _horizon := {}
var _kit := {}
var _sights: Array[Array] = []   ## [model, spot, size, nearest point of the path]
var _busy := {}             ## 6 m squares that something already stands on
var _ground := {}
var _zones := PackedByteArray()
var _leafy := PackedByteArray()  ## 1 where the photo shows treetops
var _shops := PackedByteArray()  ## 1 in shopping streets and business districts
var _covered := {}               ## BLOCK squares: square meters under a roof
var _real := {}                  ## BLOCK squares: how many buildings the map has there
var _homes := {}                 ## BLOCK squares with any building, real or made up
var _lanes := {}                 ## BLOCK squares with a street in them
var _complete := false           ## the map has nearly every building around here
var _spans: Array[Array] = []   ## [first, last, kind] along the path


## Returns the track, or {"error": text}.
func make(title: String, route: Dictionary, net: RoadNet, tiles: Dictionary, heights: Dictionary, look: String, photos := {}, horizon := {}) -> Dictionary:
	_net = net
	_tiles = tiles
	_heights = heights
	_photos = photos
	_horizon = horizon
	_loop = route["loop"]
	_rng.seed = hash(title) + int(route["length"])
	_lay(route["line"], route["kinds"])
	progress = 0.1
	var problem := _smooth_out()
	for again in 3:
		if problem != "" or not _cut_knots():
			break
		problem = _smooth_out()
	if problem != "":
		return {"error": problem}
	progress = 0.4
	_raise()
	var spots := PackedVector3Array()
	for i in _path.size():
		spots.append(Vector3(_path[i].x, _tall[i], _path[i].y))
	if tangled(spots, _loop, WIDTH) > 30.0:
		return {"error": "THE ROAD RUNS OVER ITSELF THERE. TRY MOVING A STOP"}
	return _dress(title, look)


# --- The road
func _lay(line: PackedVector2Array, kinds: PackedByteArray) -> void:
	var points := PackedVector2Array()
	for p in line:
		points.append(p * SCALE)
	var n := points.size()
	var legs := n if _loop else n - 1
	var walked := 0.0
	var want := 0.0
	for i in legs:
		var a := points[i]
		var b := points[(i + 1) % n]
		var run := a.distance_to(b)
		while want < walked + run:
			_path.append(a.lerp(b, (want - walked) / maxf(run, 0.001)))
			_kinds.append(kinds[i])
			want += STEP
		walked += run
	if _path.size() > 2 and _path[0].distance_to(_path[-1]) < STEP * 0.5:
		_path.remove_at(_path.size() - 1)
		_kinds.remove_at(_kinds.size() - 1)


## A sharp corner can round off into a ring that crosses itself, too small for a bridge. Cuts those out.
func _cut_knots() -> bool:
	for c in _crossings:
		if (c.y - c.x) * STEP < 200.0:
			var rest := _path.slice(0, c.x + 1)
			rest.append_array(_path.slice(c.y + 1))
			var how := _kinds.slice(0, c.x + 1)
			how.append_array(_kinds.slice(c.y + 1))
			_path = rest
			_kinds = how
			return true
	return false


func _at(i: int) -> int:
	return posmod(i, _path.size()) if _loop else clampi(i, 0, _path.size() - 1)


func _even_out() -> void:
	var n := _path.size()
	var walked := PackedFloat32Array([0.0])
	var legs := n if _loop else n - 1
	for i in legs:
		walked.append(walked[i] + _path[i].distance_to(_path[(i + 1) % n]))
	var total := walked[-1]
	var count := maxi(roundi(total / STEP), 8)
	var out := PackedVector2Array()
	var how := PackedByteArray()
	var k := 0
	for i in count:
		var want := total * i / (count if _loop else count - 1)
		while k < legs - 1 and walked[k + 1] < want:
			k += 1
		out.append(_path[k].lerp(_path[(k + 1) % n], clampf((want - walked[k]) / maxf(walked[k + 1] - walked[k], 0.001), 0.0, 1.0)))
		how.append(_kinds[k])
	_path = out
	_kinds = how


func _radius(i: int) -> float:
	var a := _path[i] - _path[_at(i - 1)]
	var b := _path[_at(i + 1)] - _path[i]
	return b.length() / maxf(absf(a.angle_to(b)), 0.000001)


## Rounds corners until karts can take them, and pushes neighboring stretches apart, moving only what must move.
func _smooth_out() -> String:
	if _path.size() < 12:
		return "THAT'S TOO SHORT TO RACE"
	var raw := _path.duplicate()
	var raw_kinds := _kinds.duplicate()
	var said := _round_off()
	if _path.size() >= raw.size() * 0.86:
		return said
	# Rounding off flattened a road full of hairpins. Try again, swelling them open instead.
	var plain := _path
	var plain_kinds := _kinds
	_path = raw
	_kinds = raw_kinds
	for k in 6:
		_path[0] = raw[0]
		var old := _path.duplicate()
		for i in _path.size():
			if _loop or (i > 0 and i < _path.size() - 1):
				_path[i] = old[i].lerp((old[_at(i - 1)] + old[_at(i + 1)]) / 2.0, 0.6)
	_even_out()
	if _open_hairpins(120) == "" and _path.size() > plain.size() * 1.1:
		return ""
	_path = plain
	_kinds = plain_kinds
	_push_apart()
	return said


func _round_off() -> String:
	for pass_count in 26:
		for k in 24:
			var busy := {}
			for i in _path.size():
				if (_loop or (i > 0 and i < _path.size() - 1)) and _radius(i) < TIGHTEST:
					for j in range(-5, 6):
						busy[_at(i + j)] = true
			if busy.is_empty():
				break
			# Work only on the busy spots for a while before looking everywhere again.
			var list := PackedInt32Array(busy.keys())
			for again in 10:
				var moved := PackedVector2Array()
				for i in list:
					moved.append(_path[i] if not _loop and (i == 0 or i == _path.size() - 1) else _path[i].lerp((_path[_at(i - 1)] + _path[_at(i + 1)]) / 2.0, 0.6))
				for m in list.size():
					_path[list[m]] = moved[m]
			if k % 4 == 3:
				_even_out()
		_even_out()
		if _path.size() * STEP < SHORTEST:
			return "THAT'S TOO SHORT TO RACE"
		var worst := _push_apart()
		progress = 0.1 + 0.3 * pass_count / 26.0
		if worst < 0.5:
			return _open_hairpins()
	return "THE ROAD RUNS TOO CLOSE TO ITSELF. TRY MOVING A STOP"


## Pushing stretches apart can pinch the hairpins between them. This swells each pinched corner outward,
## the way real switchbacks are built, while keeping the points evenly spaced and the legs apart.
func _open_hairpins(tries := 40) -> String:
	for round_count in tries:
		var n := _path.size()
		var busy := {}
		for i in n:
			if (_loop or (i > 0 and i < n - 1)) and _radius(i) < HAIRPIN * (0.94 if round_count < 25 else 0.85):
				for j in range(-24, 25):
					busy[_at(i + j)] = true
		if busy.is_empty() and _push_apart() < 0.8:
			return ""
		var list := PackedInt32Array(busy.keys())
		list.sort()
		for again in 30:
			for i in list:
				# Points this far apart along the road can't be closer than on a circle of the smallest size.
				for reach: int in [1, 2, 4, 7]:
					var a := _at(i - reach)
					var b := _at(i + reach)
					if b - a != reach * 2 and not _loop:
						continue
					_hold(a, b, 2.0 * HAIRPIN * sin(reach * STEP / HAIRPIN), INF)
				if _at(i + 1) != i:
					_hold(i, _at(i + 1), STEP * 0.9, STEP * 1.3)
				# Spread sharp kinks along the corner.
				if (_loop or (i > 0 and i < n - 1)) and _radius(i) < HAIRPIN:
					_path[i] = _path[i].lerp((_path[_at(i - 1)] + _path[_at(i + 1)]) / 2.0, 0.4)
			if again % 10 == 9:
				_push_apart()
		_even_out()
	return "THE CORNERS HERE ARE TOO TIGHT FOR KARTS. TRY MOVING A STOP"


## Moves two points of the road so their distance is within range.
func _hold(a: int, b: int, least: float, most: float) -> void:
	var between := _path[b] - _path[a]
	var gap := between.length()
	var want := clampf(gap, least, most)
	if absf(gap - want) < 0.001 or gap < 0.001:
		return
	var move := between / gap * (want - gap) * 0.5
	var last := _path.size() - 1
	if _loop or (a > 0 and a < last):
		_path[a] -= move
	if _loop or (b > 0 and b < last):
		_path[b] += move


## Finds crossings, and nudges apart stretches that would overlap. Returns the worst overlap left in meters.
func _push_apart() -> float:
	_bucket()
	_crossings.clear()
	var n := _path.size()
	var need := SHOULDER * 2.0 + 1.5
	var apart := int(need * 1.7 / STEP)
	var close: Array[Vector2i] = []
	for i in n:
		var cell := Vector2i((_path[i] / 24.0).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for j: int in _buckets.get(cell + Vector2i(x, y), []):
					var gap := j - i
					if gap < apart or (_loop and n - gap < apart):
						continue
					if _path[i].distance_squared_to(_path[j]) < need * need:
						close.append(Vector2i(i, j))
						if (_loop or (i < n - 1 and j < n - 1)) and Geometry2D.segment_intersects_segment(_path[i], _path[_at(i + 1)], _path[j], _path[_at(j + 1)]) != null:
							var turn := absf((_path[_at(i + 2)] - _path[_at(i - 2)]).angle_to(_path[_at(j + 2)] - _path[_at(j - 2)]))
							if turn > 0.6 and turn < PI - 0.6 and not _crossings.any(func(c: Vector2i) -> bool: return absi(c.x - i) + absi(c.y - j) < 6):
								_crossings.append(Vector2i(i, j))
	var worst := 0.0
	var shove := {}
	for pair in close:
		if _crossings.any(func(c: Vector2i) -> bool: return absi(c.x - pair.x) < 22 and absi(c.y - pair.y) < 22):
			continue
		var between := _path[pair.y] - _path[pair.x]
		var gap := between.length()
		worst = maxf(worst, need - gap)
		var way := between / gap if gap > 0.1 else Vector2.from_angle(pair.x)
		for side: Array in [[pair.x, -1.0], [pair.y, 1.0]]:
			var push: Vector2 = way * float(side[1]) * (need - gap) * 0.6
			if push.length() > (shove.get(side[0], Vector2.ZERO) as Vector2).length():
				shove[side[0]] = push
	for i: int in shove:
		if _loop or (i > 0 and i < n - 1):
			_path[i] += shove[i]
	if worst >= 0.5:
		# Blend the shoves into the road on either side.
		for again in 6:
			var old := _path.duplicate()
			for i: int in shove:
				for j in range(-3, 4):
					var at := _at(i + j)
					if _loop or (at > 0 and at < n - 1):
						_path[at] = old[at].lerp((old[_at(at - 1)] + old[_at(at + 1)]) / 2.0, 0.5)
	return worst


func _bucket() -> void:
	_buckets.clear()
	for i in _path.size():
		var cell := Vector2i((_path[i] / 24.0).floor())
		if not _buckets.has(cell):
			_buckets[cell] = []
		_buckets[cell].append(i)


# --- Height
## Meters above the sea at a place, from the elevation tiles.
func _elevation(at: Vector2) -> float:
	var g := at / SCALE / _net.tile_size * 256.0 - Vector2(0.5, 0.5)
	var c := g.floor()
	var f := g - c
	return lerpf(lerpf(_texel(int(c.x), int(c.y)), _texel(int(c.x) + 1, int(c.y)), f.x), lerpf(_texel(int(c.x), int(c.y) + 1), _texel(int(c.x) + 1, int(c.y) + 1), f.x), f.y)


func _texel(x: int, y: int) -> float:
	var key := _net.origin + Vector2i(floori(x / 256.0), floori(y / 256.0))
	var image: Image = _heights.get(key)
	if image == null:
		return maxf(_base, 0.0)
	var c := image.get_pixel(posmod(x, 256), posmod(y, 256))
	if c.r8 < 80:
		return maxf(_base, 0.0) if _base < INF else 0.0   # a hole in the data
	var tall := (c.r8 * 256.0 + c.g8 + c.b8 / 256.0) - 32768.0
	if tall < -40.0:
		# Single pixels on land read as deep sea where the data was stitched together.
		for step: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
			var other := image.get_pixel(clampi(posmod(x, 256) + step.x, 0, 255), clampi(posmod(y, 256) + step.y, 0, 255))
			tall = maxf(tall, (other.r8 * 256.0 + other.g8) - 32768.0)
	return maxf(tall, -2.0)


var _squash := 1.0


func _height(at: Vector2) -> float:
	return (_elevation(at) - _base) * SCALE * _squash


func _blur(values: PackedFloat32Array, times: int) -> PackedFloat32Array:
	for k in times:
		var old := values.duplicate()
		for i in values.size():
			values[i] = (old[_at(i - 2)] + old[_at(i - 1)] * 2.0 + old[i] * 3.0 + old[_at(i + 1)] * 2.0 + old[_at(i + 2)]) / 9.0
	return values


func _raise() -> void:
	var n := _path.size()
	_base = INF
	var land := PackedFloat32Array()
	for p in _path:
		land.append(_elevation(p))
	# Judge the lowest point after leaving out strays, so one bad reading can't move the whole track.
	var sorted := land.duplicate()
	sorted.sort()
	_base = sorted[n / 50]
	for i in n:
		land[i] = (land[i] - _base) * SCALE
	_doubt_tunnels(land)
	land = _blur(land, 14)
	var up_and_down := 0.0
	for i in n - 1:
		up_and_down += absf(land[i + 1] - land[i])
	_squash = clampf(CLIMB * n * STEP / maxf(up_and_down, 0.01), 0.35, 1.0)
	for i in n:
		land[i] *= _squash
	_tall = land.duplicate()
	_find_spans()
	for span in _spans:
		_lay_span(land, span[0], span[1], span[2])
	_tall = _limit(_blur(_tall, 3))
	# Flyovers where the route crosses itself: the bridge goes over, or else the higher road.
	for c in _crossings:
		var over := c.x if _tall[c.x] > _tall[c.y] else c.y
		if RoadNet.is_bridge(_kinds[c.x]) != RoadNet.is_bridge(_kinds[c.y]):
			over = c.x if RoadNet.is_bridge(_kinds[c.x]) else c.y
		var under := c.y if over == c.x else c.x
		var lift := LIFT - (_tall[over] - _tall[under])
		if lift > 0.0:
			# Roads that cross at a slant stay over each other for longer, so the bridge is longer too.
			var ends: Array[int] = [5, 5]
			for side in 2:
				while ends[side] < 40 and _above(over + ends[side] * (side * 2 - 1), under):
					ends[side] += 1
			for k in range(-ends[0] - 21, ends[1] + 22):
				if _loop or (over + k >= 0 and over + k < n):
					var past := absf(k) - ends[int(k > 0)]
					_tall[_at(over + k)] += lift * (0.5 + 0.5 * cos(PI * clampf(past / 21.0, 0.0, 1.0)))
			_spans.append([over - ends[0] - 4, over + ends[1] + 4, 1])
	_round_crests()
	_tall = _limit(_tall)
	_bucket()


## Rounds off sharp humps, which would throw a fast car far into the air. Flyovers keep their height.
func _round_crests() -> void:
	var n := _path.size()
	var fixed := PackedByteArray()
	fixed.resize(n)
	for c in _crossings:
		for i: int in [c.x, c.y]:
			for k in range(-30, 31):
				fixed[_at(i + k)] = 1
	var most := pow(3.0 * STEP, 2.0) / CREST
	for turn in 150:
		var sharp := false
		var old := _tall.duplicate()
		for i in n:
			var hump := old[i] * 2.0 - old[_at(i - 3)] - old[_at(i + 3)]
			if hump > most and not fixed[i] and (_loop or (i > 2 and i < n - 3)):
				_tall[i] = old[i] - (hump - most) * 0.4
				sharp = true
		if not sharp:
			break


## Whether this part of a flyover is still over the road it crosses.
func _above(i: int, under: int) -> bool:
	if not _loop and (i < 0 or i >= _path.size()):
		return false
	for k in range(-45, 46):
		if _path[_at(i)].distance_to(_path[_at(under + k)]) < SHOULDER * 2.0 + 1.0:
			return true
	return false


## Meters of road that lie on top of another part of the race at nearly the same height.
static func tangled(points: PackedVector3Array, loop: bool, wide: float) -> float:
	var near := {}
	var n := points.size()
	if n < 3:
		return 0.0
	var step := points[0].distance_to(points[1])
	var apart := int(wide * 3.4 / step)
	for i in n:
		var cell := Vector2i((Vector2(points[i].x, points[i].z) / wide).floor())
		if not near.has(cell):
			near[cell] = []
		near[cell].append(i)
	var many := 0
	for i in n:
		var cell := Vector2i((Vector2(points[i].x, points[i].z) / wide).floor())
		var bad := false
		for x in range(-1, 2):
			for y in range(-1, 2):
				for j: int in near.get(cell + Vector2i(x, y), []):
					var gap := absi(i - j)
					if gap < apart or (loop and n - gap < apart):
						continue
					var way := points[j] - points[i]
					bad = bad or (absf(way.y) < 4.0 and Vector2(way.x, way.z).length() < wide)
		many += int(bad)
	return many * step


## The closest road with no slope steeper than allowed. However bad the elevation data is, there are no cliffs.
func _limit(tall: PackedFloat32Array) -> PackedFloat32Array:
	var n := tall.size()
	var most := STEEPEST * STEP
	var high := tall.duplicate()
	var low := tall.duplicate()
	var turns := 2 if _loop else 1
	for k in range(1, n * turns):
		var i := k % n
		var b := (k - 1) % n
		if not _loop and i == 0:
			continue
		high[i] = maxf(high[i], high[b] - most)
		low[i] = minf(low[i], low[b] + most)
	for k in range(n * turns - 2, -1, -1):
		var i := k % n
		var b := (k + 1) % n
		if not _loop and i == n - 1:
			continue
		high[i] = maxf(high[i], high[b] - most)
		low[i] = minf(low[i], low[b] + most)
	for i in n:
		tall[i] = (high[i] + low[i]) / 2.0
	return tall


func _find_spans() -> void:
	_spans.clear()
	var n := _path.size()
	var first := 0
	if _loop:
		while first < n and _kinds[first] != RoadNet.GROUND:
			first += 1
		if first == n:
			return
	var i := first
	while i < first + n:
		var k := _kinds[i % n]
		if k == RoadNet.GROUND:
			i += 1
			continue
		var j := i
		while j < first + n and _kinds[j % n] != RoadNet.GROUND and RoadNet.is_bridge(_kinds[j % n]) == RoadNet.is_bridge(k):
			k = maxi(k, _kinds[j % n])
			j += 1
		if (j - i) * STEP >= 8.0:
			_spans.append([i, j - 1, k])
		i = j


## The map calls some streets tunnels that only have a building or another deck above them, such as the
## lower level of a bridge. A tunnel is believed when there's a hill or water over it, or when it's long and
## doesn't lead onto a bridge. The rest become part of the bridge they touch, or plain road.
func _doubt_tunnels(land: PackedFloat32Array) -> void:
	var n := _path.size()
	var i := 0
	while i < n:
		if not RoadNet.is_tunnel(_kinds[i]) or (i > 0 and RoadNet.is_tunnel(_kinds[i - 1])):
			i += 1
			continue
		var last := i
		while last + 1 < n and RoadNet.is_tunnel(_kinds[last + 1]):
			last += 1
		var long := (last - i + 1) * STEP
		var bridge := 0
		for k in range(1, 16):
			for at: int in [_at(i - k), _at(last + k)]:
				if RoadNet.is_bridge(_kinds[at]):
					bridge = maxi(bridge, _kinds[at])
		var rise := 0.0
		var wet := 0
		for k in range(i, last + 1):
			rise = maxf(rise, land[k] - lerpf(land[_at(i - 3)], land[_at(last + 3)], float(k - i + 3) / (last - i + 6)))
			wet += int(_on_water(_path[k]))
		var real := rise > 5.0 or wet * STEP > 60.0 or (long > 90.0 and bridge == 0)
		if bridge > 0 and long < 240.0 and rise < 14.0:
			real = false
		if not real:
			var beside := RoadNet.is_bridge(_kinds[_at(i - 1)]) and RoadNet.is_bridge(_kinds[_at(last + 1)])
			for k in range(i, last + 1):
				_kinds[k] = bridge if beside or wet > 0 else RoadNet.GROUND
		i = last + 1


## Whether the map has water at a spot.
func _on_water(at: Vector2) -> bool:
	var g := at / SCALE / _net.tile_size
	var key := _net.origin + Vector2i(g.floor())
	if not _tiles.has(key):
		return false
	var p := (g - g.floor()) * GeoTile.EXTENT
	for f: Array in _tiles[key].layers.get("water", []):
		var inside := false
		for ring: PackedVector2Array in f[2]:
			if Geometry2D.is_point_in_polygon(p, ring):
				inside = not inside
		if inside:
			return true
	return false


## Puts a bridge over whatever is below it, or a tunnel under what's above, with ramps at both ends.
func _lay_span(land: PackedFloat32Array, first: int, last: int, kind: int) -> void:
	var a := land[_at(first - 2)]
	var b := land[_at(last + 2)]
	var count := last - first + 1
	var up := RoadNet.is_bridge(kind)
	var low := INF
	for i in range(first - 3, last + 4):
		low = minf(low, land[_at(i)])
	var hump := clampf(count * STEP * 0.02, 0.0, 7.0) if count * STEP > 150.0 else 0.0
	for i in range(first, last + 1):
		var t := float(i - first + 1) / (count + 1)
		var line := lerpf(a, b, t)
		if up:
			_tall[_at(i)] = maxf(line, low + DECK * kind) + hump * sin(PI * t)
		else:
			_tall[_at(i)] = minf(line, land[_at(i)] - DECK - 1.0)
	for way: int in [-1, 1]:
		var from := first if way < 0 else last
		var y := _tall[_at(from)]
		for k in range(1, 70):
			var i := from + k * way
			if not _loop and (i < 0 or i >= _path.size()):
				break
			if _kinds[_at(i)] != RoadNet.GROUND and RoadNet.is_bridge(_kinds[_at(i)]) != up:
				break   # a tunnel's ramp must not dig up the bridge it leads to
			y += (-RAMP if up else RAMP) * STEP
			if (up and y <= _tall[_at(i)]) or (not up and y >= _tall[_at(i)]):
				break
			_tall[_at(i)] = y


# --- Everything around it
func _dress(title: String, look: String) -> Dictionary:
	var n := _path.size()
	var long := n * STEP
	var low := _path[0]
	var high := _path[0]
	for p in _path:
		low = low.min(p)
		high = high.max(p)
	low -= Vector2.ONE * REACH
	high += Vector2.ONE * REACH
	_sights = _find_sights()
	for s: Array in _sights:
		low = low.min(s[1] - Vector2.ONE * 75.0)
		high = high.max(s[1] + Vector2.ONE * 75.0)
	var cell := clampf(sqrt((high.x - low.x) * (high.y - low.y) / 70000.0), 10.0, 22.0)
	var cols := int((high.x - low.x) / cell) + 1
	var rows := int((high.y - low.y) / cell) + 1

	# How far each patch of ground is from the road, spreading outward from it.
	var away := PackedFloat32Array()
	away.resize(cols * rows)
	away.fill(INF)
	var nearest := PackedInt32Array()
	nearest.resize(cols * rows)
	var queue := PackedInt32Array()
	for i in n:
		var c := Vector2i(((_path[i] - low) / cell).round())
		var id := c.y * cols + c.x
		var d := _path[i].distance_to(low + Vector2(c) * cell)
		if d < away[id]:
			if away[id] == INF:
				queue.append(id)
			away[id] = d
			nearest[id] = i
	var k := 0
	while k < queue.size():
		var id := queue[k]
		k += 1
		var cx := id % cols
		var cy := id / cols
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var x := cx + dx
				var y := cy + dy
				if x < 0 or y < 0 or x >= cols or y >= rows:
					continue
				var other := y * cols + x
				var d := _path[nearest[id]].distance_to(low + Vector2(x, y) * cell)
				if d < away[other] - 0.01 and d < REACH + cell:
					if away[other] == INF:
						queue.append(other)
					away[other] = d
					nearest[other] = nearest[id]
	# Land reaches out to the sights as well.
	for s: Array in _sights:
		var from: Vector2 = _path[s[3]]
		for id in away.size():
			if away[id] > REACH - 1.0:
				var at := low + Vector2(id % cols, id / cols) * cell
				if Geometry2D.get_closest_point_to_segment(at, from, s[1]).distance_to(at) < 65.0:
					away[id] = REACH - 1.0
					nearest[id] = s[3]
	progress = 0.5

	# Paint parks and water onto the patches: 0 ground, 1 grass, 2 water, 3 nothing there.
	var cover := PackedByteArray()
	cover.resize(cols * rows)
	_kit = Region.kit(Region.at(_latitude(), _longitude()))
	_zones.resize(cols * rows)
	_leafy.resize(cols * rows)
	_shops.resize(cols * rows)
	var ocean := PackedByteArray()
	ocean.resize(cols * rows)
	# Later ones win. Whole towns can lie inside a national park, so zones come after parks.
	for layer: String in ["park", "built", "open", "landcover", "water"]:
		for key: Vector2i in _tiles:
			for f: Array in _tiles[key].layers.get("landuse" if layer in ["built", "open"] else layer, []):
				if f[0] != 3:
					continue
				var use: String = f[1].get("class", "")
				var zone := Zone.OPEN
				var paint := 1
				match layer:
					"built":
						if use not in BUILT_USES:
							continue
						zone = Zone.BUILT
						paint = 0
						if use in ["commercial", "retail"]:
							_fill(_shops, cols, rows, low, cell, f[2], key, 1)
					"open":
						if use not in OPEN_USES:
							continue
						if use in FIELD_USES:
							zone = Zone.FIELD
					"landcover":
						if use not in ["grass", "wood", "farmland", "wetland", "sand", "rock", "ice"]:
							continue
						zone = Zone.WOODS if use == "wood" else Zone.FIELD if use in FIELD_USES else Zone.OPEN
						paint = 0 if use in ["sand", "rock", "ice"] else 1
					"water": paint = 2
				if layer == "water" and use == "swimming_pool":
					continue   # often on a roof
				if layer == "water":
					_fill(ocean, cols, rows, low, cell, f[2], key, 1 if use == "ocean" else 2 if use == "river" else 3)
				_fill(cover, cols, rows, low, cell, f[2], key, paint)
				_fill(_zones, cols, rows, low, cell, f[2], key, zone)
	_read_photos(cover, away, cols, low, cell)
	var levels := _water_levels(cover, ocean, away, cols, low, cell)
	progress = 0.6
	var ground := []
	var cover_out := []
	var tints := PackedByteArray()
	tints.resize(cols * rows * 3)
	var sea_near := false
	var hit_water := 0
	for id in cols * rows:
		var at := low + Vector2(id % cols, id / cols) * cell
		if away[id] > REACH:
			ground.append(0)
			cover_out.append(3)
			continue
		var land := _elevation(at)
		if cover[id] == 2:
			# Height data can't be trusted on water: some of it holds depths with the sign lost, or bridges.
			land = -2.0 if ocean[id] == 1 else minf(land, levels[id] + 0.3)
		elif RoadNet.is_bridge(_kinds[nearest[id]]) and away[id] < 55.0:
			land = _under_bridge(land, at, nearest[id])
		var h := (land - _base) * SCALE * _squash - 0.5
		if cover[id] == 2:
			hit_water += 1
			if land < 1.6 or ocean[id] == 1:
				sea_near = true
			h -= 1.5
		if away[id] < SHOULDER + cell * 1.6:
			# Stay below every bit of road close by.
			var c := Vector2i((at / 24.0).floor())
			var reach := SHOULDER + cell * 1.25
			for x in range(-1, 2):
				for y in range(-1, 2):
					for i: int in _buckets.get(c + Vector2i(x, y), []):
						if not RoadNet.is_tunnel(_kinds[i]) and _path[i].distance_squared_to(at) < reach * reach:
							h = minf(h, _tall[i] - 0.9)
			if _kinds[nearest[id]] == RoadNet.GROUND and away[id] < SHOULDER + cell * 0.8:
				# A bank of earth instead of thin air where the land falls away.
				h = maxf(h, minf(_tall[nearest[id]] - 1.6, _lowest(at, reach) - 0.9))
				if cover[id] == 2:
					cover[id] = 0
		ground.append(snappedf(h, 0.1))
		cover_out.append(cover[id])
		var tint := _photo(at, cover[id])
		tints[id * 3] = tint.r8
		tints[id * 3 + 1] = tint.g8
		tints[id * 3 + 2] = tint.b8
	progress = 0.7

	var signs := _street_signs(long)
	_light_up(signs, long)
	var clear: Array = []
	for s: Dictionary in signs:
		if s["style"] == "gantry":
			for way: float in [-1.0, 1.0]:
				clear.append([_beside(s["at"] * long, way, 0.7), 1.2])
			continue
		clear.append([_beside(s["at"] * long, s["side"], 1.2 + s["wide"] * 0.45), s["wide"] / 2.0 + 1.5])
	_ground = {"low": low, "cell": cell, "cols": cols, "h": ground, "cover": cover, "away": away}
	var streets := _drivable(_streets())
	for s: Array in streets:
		if s[1] == 0 and s[0] < 9.0:
			for j in range(2, s.size() - 5, 3):
				var a := Vector2(s[j], s[j + 2])
				var b := Vector2(s[j + 3], s[j + 5])
				for t in int(a.distance_to(b) / 20.0) + 1:
					_lanes[_block(a.lerp(b, t / (a.distance_to(b) / 20.0 + 1.0)))] = true
	progress = 0.76
	var props := _famous()
	props.append_array(_landmarks())
	for p: Array in props:
		clear.append([Vector2(p[1], p[3]), p[5]])
	for s: Array in _sights:
		if s[0] in Region.LIVE:
			clear.append([s[1], s[2]])
	var buildings := _buildings(low, cell, cols, away, nearest, clear)
	for b: Dictionary in buildings:
		var square := _block(_middle(b))
		_real[square] = _real.get(square, 0) + 1
		_covered[square] = _covered.get(square, 0) + int(absf(_area(_outline(b))))
	_settle_homes(buildings)
	_complete = buildings.size() > 60 and buildings.size() > _lanes.size() * 0.8
	progress = 0.88
	for s: Array in clear:
		_claim(s[0], s[1])
	if not _kit.has("wild"):
		_fill_in(buildings, streets, long)
	for b: Dictionary in buildings:
		_homes[_block(_middle(b))] = true
	progress = 0.94
	props.append_array(_roadside(long))
	var trees := _trees(low, cell, cols, away, cover, clear, long)

	var points := []
	for i in range(0, n, 3):
		points.append([snappedf(_path[i].x, 0.01), snappedf(_tall[i], 0.01), snappedf(_path[i].y, 0.01)])
	var city := {
		"theme": "custom", "look": look, "buildings": buildings, "signs": signs, "landmarks": _live(), "trees": trees, "flowers": [],
		"region": Region.at(_latitude(), _longitude()), "place": [snappedf(_latitude(), 0.001), snappedf(_longitude(), 0.001)], "streets": streets, "props": props, "horizon": _skyline(), "spans": _span_list(), "dirt": _dirt(long),
		"flyovers": _crossings.size(),
		"ground": {"x": snappedf(low.x, 0.1), "z": snappedf(low.y, 0.1), "cell": snappedf(cell, 0.0001), "cols": cols, "h": ground, "g": cover_out, "u": Marshalls.raw_to_base64(_zones), "tint": Marshalls.raw_to_base64(tints)},
	}
	if sea_near:
		city["sea"] = snappedf((0.4 - _base) * SCALE * _squash - 0.6, 0.1)
	var above_sea := 0.0
	for t in _tall:
		above_sea += t / _tall.size()
	city["high"] = int(above_sea / (SCALE * _squash) + _base)   # meters above the sea, for whether it snows
	progress = 1.0
	return {
		"version": VERSION, "name": title, "open": not _loop, "width": WIDTH, "verge": VERGE, "points": points, "boost_pads": _pads(),
		"length": int(long if _loop else long - RUN_UP - RUN_OUT), "climb": int(Array(_tall).max() - Array(_tall).min()),
		"source": CREDIT,
		"city": city,
	}


const POOL := 60.0      ## meters across the squares that river levels are worked out in

## How high rivers and lakes are, for each patch. A lake is flat, and no water stands above its own banks.
## "kinds" is 1 for ocean, 2 for rivers and 3 for lakes.
func _water_levels(cover: PackedByteArray, kinds: PackedByteArray, away: PackedFloat32Array, cols: int, low: Vector2, cell: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(cover.size())
	out.fill(INF)
	var seen := PackedByteArray()
	seen.resize(cover.size())
	var rivers := {}   # squares: [heights of the water, heights of the banks]
	for from in cover.size():
		if seen[from] or cover[from] != 2 or away[from] > REACH or kinds[from] < 2:
			continue
		# Everything joined to this patch.
		var body := PackedInt32Array([from])
		var water := PackedFloat32Array()
		var banks := PackedFloat32Array()
		seen[from] = 1
		var k := 0
		while k < body.size():
			var id := body[k]
			k += 1
			var at := Vector2(id % cols, id / cols) * cell
			water.append(_elevation(low + at))
			var square := Vector2i((at / POOL).floor())
			if kinds[from] == 2:
				if not rivers.has(square):
					rivers[square] = [PackedFloat32Array(), PackedFloat32Array()]
				rivers[square][0].append(water[-1])
			for step: int in [-1, 1, -cols, cols]:
				var next := id + step
				if next < 0 or next >= cover.size() or away[next] > REACH:
					continue
				if cover[next] != 2:
					var shore := _elevation(low + Vector2(next % cols, next / cols) * cell)
					banks.append(shore)
					if kinds[from] == 2:
						rivers[square][1].append(shore)
				elif kinds[next] == kinds[from] and not seen[next]:
					seen[next] = 1
					body.append(next)
		if kinds[from] == 3:
			if body.size() < 4:
				for id in body:
					cover[id] = 1   # a puddle, drawn as grass
				continue
			var level := minf(_low_among(water, 0.2), _low_among(banks, 0.1))
			for id in body:
				out[id] = level
	var levels := {}
	for key: Vector2i in rivers:
		var water := PackedFloat32Array()
		var banks := PackedFloat32Array()
		for x in range(-1, 2):
			for y in range(-1, 2):
				if rivers.has(key + Vector2i(x, y)):
					water.append_array(rivers[key + Vector2i(x, y)][0])
					banks.append_array(rivers[key + Vector2i(x, y)][1])
		levels[key] = minf(_low_among(water, 0.2), _low_among(banks, 0.2))
	for id in cover.size():
		if cover[id] == 2 and kinds[id] == 2 and away[id] <= REACH:
			out[id] = _level(levels, Vector2(id % cols, id / cols) * cell)
	return out


## A low value from a list, leaving out the very lowest. INF for an empty list.
static func _low_among(values: PackedFloat32Array, share: float) -> float:
	if values.is_empty():
		return INF
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[int((sorted.size() - 1) * share)]


## The water level at a spot, blended between the squares around it.
func _level(levels: Dictionary, at: Vector2) -> float:
	var g := at / POOL - Vector2(0.5, 0.5)
	var c := Vector2i(g.floor())
	var f := g - g.floor()
	var sum := 0.0
	var weight := 0.0
	for x in 2:
		for y in 2:
			var share := absf(1.0 - x - f.x) * absf(1.0 - y - f.y) + 0.0001
			if levels.has(c + Vector2i(x, y)):
				sum += float(levels[c + Vector2i(x, y)]) * share
				weight += share
	return sum / weight if weight > 0.0 else INF


## Height data often includes the bridges themselves. Away from its ends, a bridge has open air below it.
func _under_bridge(land: float, at: Vector2, near: int) -> float:
	var deck := _tall[near] / (SCALE * _squash) + _base
	if land < deck - DECK:
		return land
	for way: int in [-1, 1]:
		for k in range(1, 13):
			if not RoadNet.is_bridge(_kinds[_at(near + k * way)]):
				return land
	var least := land
	for k in 8:
		for far: float in [40.0, 70.0]:
			least = minf(least, _elevation(at + Vector2.from_angle(TAU * k / 8.0) * far))
	return maxf(least, deck - 40.0)


## Colors in every patch inside a shape. Holes, such as islands, come out right by themselves.
func _fill(cover: PackedByteArray, cols: int, rows: int, low: Vector2, cell: float, rings: Array, key: Vector2i, value: int) -> void:
	var corner := Vector2(key - _net.origin) * _net.tile_size * SCALE - low
	var scale := _net.tile_size * SCALE / GeoTile.EXTENT
	var across := {}
	for ring: PackedVector2Array in rings:
		for i in ring.size():
			var a := (corner + ring[i] * scale) / cell
			var b := (corner + ring[(i + 1) % ring.size()] * scale) / cell
			if a.y > b.y:
				var t := a
				a = b
				b = t
			for y in range(maxi(ceili(a.y), 0), mini(ceili(b.y), rows)):
				if not across.has(y):
					across[y] = []
				across[y].append(a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y))
	for y: int in across:
		var xs: Array = across[y]
		xs.sort()
		for i in range(0, xs.size() - 1, 2):
			for x in range(maxi(ceili(xs[i]), 0), mini(floori(xs[i + 1]) + 1, cols)):
				cover[y * cols + x] = value


func _beside(dist: float, side: float, out: float) -> Vector2:
	var i := _at(int(dist / STEP))
	var forward := (_path[_at(i + 1)] - _path[_at(i - 1)]).normalized()
	return _path[i] + Vector2(-forward.y, forward.x) * side * (SHOULDER + out)


## Meters from a spot to the closest road, up to about 24.
func _gap(at: Vector2) -> float:
	var best := 576.0
	var c := Vector2i((at / 24.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for i: int in _buckets.get(c + Vector2i(x, y), []):
				best = minf(best, _path[i].distance_squared_to(at))
	return sqrt(best)


## Stretches without paving, as [from, to] shares of the track. Roads the map says nothing about count as paved.
func _dirt(long: float) -> Array:
	const FINE := 24.0
	var grid := {}
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size * SCALE
		for f: Array in _tiles[key].layers.get("transportation", []):
			var rough := int(f[1].get("surface", "paved" if f[1].get("class", "") != "track" else "unpaved") == "unpaved")
			for line: PackedVector2Array in f[2]:
				for i in line.size() - 1:
					var a := corner + line[i] * _net.tile_size * SCALE / GeoTile.EXTENT
					var b := corner + line[i + 1] * _net.tile_size * SCALE / GeoTile.EXTENT
					for t in int(a.distance_to(b) / FINE) + 2:
						var cell := Vector2i((a.lerp(b, minf(t * FINE / maxf(a.distance_to(b), 0.1), 1.0)) / FINE).floor())
						if not grid.has(cell):
							grid[cell] = []
						grid[cell].append([a, b, rough])
	var n := _path.size()
	var rough := PackedByteArray()
	rough.resize(n)
	for i in n:
		var c := Vector2i((_path[i] / FINE).floor())
		var best := 14.0
		for x in range(-1, 2):
			for y in range(-1, 2):
				for s: Array in grid.get(c + Vector2i(x, y), []):
					var d := Geometry2D.get_closest_point_to_segment(_path[i], s[0], s[1]).distance_to(_path[i])
					if d < best:
						best = d
						rough[i] = s[2]
	# Short gaps close, and scraps go.
	var runs: Array[Array] = []
	for i in n:
		if rough[i] == 1:
			if not runs.is_empty() and (i - runs[-1][1]) * STEP < 60.0:
				runs[-1][1] = i
			else:
				runs.append([i, i])
	var out := []
	for r in runs:
		if (r[1] - r[0]) * STEP > 60.0:
			out.append([snappedf(r[0] * STEP / long, 0.00001), snappedf(minf(r[1] * STEP / long, 1.0), 0.00001)])
	return out


## Whether a gantry fits: open road, with nothing crossing over it.
func _open_sky(dist: float) -> bool:
	var i := _at(int(dist / STEP))
	return not RoadNet.is_tunnel(_kinds[i]) and not _crossings.any(func(c: Vector2i) -> bool: return absi(c.x - i) < 12 or absi(c.y - i) < 12)


## Signs carry the names of the streets being driven.
func _street_signs(long: float) -> Array:
	var names := []
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size * SCALE
		for f: Array in _tiles[key].layers.get("transportation_name", []):
			var title := GeoTile.name_of(f[1])
			if title == "" or title.length() > 26 or f[1].get("class", "") in ["path", "ferry", "aerialway", "rail"]:
				continue
			for line: PackedVector2Array in f[2]:
				var moved := PackedVector2Array()
				for p in line:
					moved.append(corner + p * _net.tile_size * SCALE / GeoTile.EXTENT)
				names.append([title, moved, f[1]])
	var out := []
	var seen := {}
	var side := 1.0
	var dist := 90.0
	var apart := maxf(110.0, long / 22.0)
	while dist < long - 90.0:
		var at := _path[_at(int(dist / STEP))]
		var best := 13.0
		var title := ""
		var tags := {}
		for entry: Array in names:
			if seen.has(entry[0]):
				continue
			var line: PackedVector2Array = entry[1]
			for i in line.size() - 1:
				var d := Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1]).distance_to(at)
				if d < best:
					best = d
					title = entry[0]
					tags = entry[2]
		var big: bool = tags.get("class", "") in ["motorway", "trunk", "primary", "secondary"]
		if title != "" and (big or out.size() % 3 == 2) and _open_sky(dist):
			seen[title] = true
			var over := {"text": _sign_text(title), "color": out.size() % 5, "style": "gantry", "at": snappedf(dist / long, 0.00001), "side": 1.0, "wide": 0.0}
			if tags.get("ref", "") != "":
				over["ref"] = str(tags["ref"]).get_slice(";", 0).left(7)
				over["net"] = str(tags.get("network", ""))
			if tags.get("class", "") == "motorway":
				over["motorway"] = true
			out.append(over)
			dist += apart
		elif title != "":
			var wide := maxf(title.length() * 0.95, 8.0)
			for way: float in [side, -side]:
				if _gap(_beside(dist, way, 1.2 + wide * 0.45)) > SHOULDER + wide * 0.4:
					seen[title] = true
					out.append({"text": _sign_text(title), "color": out.size() % 5, "style": "board", "at": snappedf(dist / long, 0.00001), "side": way, "wide": snappedf(wide, 0.01)})
					side = -way
					dist += apart
					break
		dist += 24.0
	# Big signs also announce the next street.
	for i in out.size() - 1:
		if out[i]["style"] == "gantry":
			out[i]["next"] = out[i + 1]["text"]
			out[i]["in"] = snappedf((out[i + 1]["at"] - out[i]["at"]) * long, 1.0)
	return out


func _sign_text(title: String) -> String:
	return GeoTile.loud(title, float(_net.origin.x) / (1 << RoadNet.ZOOM), float(_net.origin.y) / (1 << RoadNet.ZOOM))


func _buildings(low: Vector2, cell: float, cols: int, away: PackedFloat32Array, nearest: PackedInt32Array, clear: Array) -> Array:
	var out := []
	var paint: Array = _kit["paint"]
	var keep := SHOULDER + 3.0
	var rows := away.size() / cols
	var half := cell * 0.75
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size * SCALE
		var scale := _net.tile_size * SCALE / GeoTile.EXTENT
		for f: Array in _tiles[key].layers.get("building", []):
			if f[0] != 3 or float(f[1].get("render_min_height", 0)) > 0.0:
				continue
			var known: float = f[1].get("render_height", 5)
			for ring: PackedVector2Array in f[2]:
				if ring.size() < 3 or Geometry2D.is_polygon_clockwise(ring) != Geometry2D.is_polygon_clockwise(f[2][0]):
					continue   # a courtyard
				var middle := Vector2.ZERO
				for p in ring:
					middle += p
				middle /= ring.size()
				if middle.x < 0 or middle.y < 0 or middle.x >= GeoTile.EXTENT or middle.y >= GeoTile.EXTENT:
					continue   # belongs to the tile next door
				var c := Vector2i(((corner + middle * scale - low) / cell).round())
				if c.x < 0 or c.y < 0 or c.x >= cols or c.y >= rows:
					continue
				var id := c.y * cols + c.x
				var seed := fmod(absf(middle.x * 0.618 + middle.y * 0.3719), 1.0)
				var tall := known if absf(known - 5.0) > 0.01 else (2.4 + 1.6 * seed) * 3.3
				if away[id] > (120.0 if tall < 24.0 else REACH):
					continue
				var shape := PackedVector2Array()
				var size := 0.0
				for p in ring:
					var at := corner + p * scale
					if shape.is_empty() or shape[-1].distance_to(at) > 0.8:
						shape.append(at)
						size = maxf(size, at.distance_to(corner + middle * scale))
				if away[id] < size + keep + half:
					shape = _cut(shape, nearest[id], size + keep, keep)
				if shape.size() < 3 or absf(_area(shape)) < 22.0:
					continue
				var center := corner + middle * scale
				if clear.any(func(s: Array) -> bool: return (s[0] as Vector2).distance_to(center) < float(s[1]) + size * 0.7 and _touches(shape, s[0], s[1])):
					continue
				var least := INF
				var sum := 0.0
				for p in shape:
					var h := _land(p)
					least = minf(least, h)
					sum += h
				least = minf(least, _land(center)) - 1.0
				var mid := sum / shape.size()
				var flat := []
				for p in shape:
					flat.append(snappedf(p.x, 0.1))
					flat.append(snappedf(p.y, 0.1))
				var tone: Color = paint[int(seed * 997.0) % paint.size()]
				var marked: String = str(f[1].get("colour", ""))
				if marked.begins_with("#") and marked != "#d4d4d4":
					tone = Color.from_string(marked, tone).lerp(tone, 0.3)
				elif tall > 24.0:
					tone = tone.lerp(Color(0.82, 0.8, 0.78), 0.6)
				var b := {"p": flat, "h": snappedf(tall * SCALE + mid - least, 0.1), "y": snappedf(least, 0.1), "b": snappedf(mid - least, 0.1), "s": snappedf(seed, 0.001),
					"t": [snappedf(tone.r, 0.01), snappedf(tone.g, 0.01), snappedf(tone.b, 0.01)]}
				if absf(known - 5.0) <= 0.01:
					b["guess"] = true
				if away[id] < 34.0 + size and tall < 24.0:
					b["n"] = 1
				out.append(b)
	return out


static func _touches(shape: PackedVector2Array, at: Vector2, radius: float) -> bool:
	if Geometry2D.is_point_in_polygon(at, shape):
		return true
	for i in shape.size():
		if Geometry2D.get_closest_point_to_segment(at, shape[i], shape[(i + 1) % shape.size()]).distance_to(at) < radius:
			return true
	return false


static func _area(shape: PackedVector2Array) -> float:
	var sum := 0.0
	for i in shape.size():
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return sum / 2.0


## Takes the road's corridor out of a building.
func _cut(shape: PackedVector2Array, near: int, reach: float, keep: float) -> PackedVector2Array:
	var middle := Vector2.ZERO
	for p in shape:
		middle += p
	middle /= shape.size()
	# Every stretch of road that comes close, not only the nearest.
	var found := {}
	var span := int(ceilf(reach / 24.0))
	var c := Vector2i((middle / 24.0).floor())
	for x in range(-span, span + 1):
		for y in range(-span, span + 1):
			for i: int in _buckets.get(c + Vector2i(x, y), []):
				if _path[i].distance_to(middle) < reach + 4.0:
					found[i] = true
	if found.is_empty():
		return shape
	var ids := found.keys()
	ids.sort()
	var parts: Array[PackedVector2Array] = [shape]
	var run := PackedVector2Array()
	for k in ids.size():
		run.append(_path[ids[k]])
		if k < ids.size() - 1 and ids[k + 1] == ids[k] + 1:
			continue
		if run.size() == 1:
			run.append(run[0] + Vector2(0.5, 0))
		var left: Array[PackedVector2Array] = []
		for corridor in Geometry2D.offset_polyline(run, keep, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
			if Geometry2D.is_polygon_clockwise(corridor):
				continue
			for part in parts:
				for piece in Geometry2D.clip_polygons(part, corridor):
					if not Geometry2D.is_polygon_clockwise(piece):
						left.append(piece)
			parts = left
			left = []
		run = PackedVector2Array()
	var best := PackedVector2Array()
	for part in parts:
		# Shave off slivers, which would stand up like posts.
		for thin in Geometry2D.offset_polygon(part, -1.4):
			for back in Geometry2D.offset_polygon(thin, 1.4, Geometry2D.JOIN_MITER):
				if absf(_area(back)) > absf(_area(best)):
					best = back
	return best


func _latitude() -> float:
	return rad_to_deg(RoadNet.latitude((_net.origin.y + _path[0].y / SCALE / _net.tile_size) / (1 << RoadNet.ZOOM)))


func _longitude() -> float:
	return (_net.origin.x + _path[0].x / SCALE / _net.tile_size) / (1 << RoadNet.ZOOM) * 360.0 - 180.0


func _trees(low: Vector2, cell: float, cols: int, away: PackedFloat32Array, cover: PackedByteArray, clear: Array, long: float) -> Array:
	var out := []
	var dist := 0.0
	while dist < long and out.size() < 520:
		for side: float in [-1.0, 1.0]:
			var i := _at(int(dist / STEP))
			if _rng.randf() < (0.15 if _by_water(_beside(dist, side, 1.6), _beside(dist, side, 2.6) - _beside(dist, side, 1.6)) else 0.45) and _kinds[i] == RoadNet.GROUND and not _taken(_beside(dist, side, 1.6), 0.0):
				var at := _beside(dist, side, 1.6)
				var h := _land(at)
				# None poking up through banks or hanging off flyovers.
				if _gap(at) > SHOULDER + 1.0 and absf(h - _tall[i]) < 3.0 and not clear.any(func(s: Array) -> bool: return (s[0] as Vector2).distance_to(at) < float(s[1])):
					out.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(h, 0.1), _kit["trees"][_rng.randi() % _kit["trees"].size()]])
		dist += 14.0
	# Woods start right behind the barrier, several trees deep. Leafy streets get a thinner version.
	var stride := maxf(7.0, long * 6.0 / (MOST_TREES * 0.6))
	dist = 3.0
	while dist < long:
		for side: float in [-1.0, 1.0]:
			for row: float in [3.5, 10.0, 18.0]:
				var at := _beside(dist + _rng.randf_range(-2.5, 2.5), side, row + _rng.randf_range(-1.5, 3.5))
				var id := _cell_of(at)
				if id < 0 or cover[id] == 2 or away[id] > REACH:
					continue
				if _zones[id] != Zone.WOODS and not (_leafy[id] == 1 and _rng.randf() < 0.35):
					continue
				if _kinds[_at(int(dist / STEP))] != RoadNet.GROUND or _gap(at) < SHOULDER + 2.0 or _taken(at, 0.0):
					continue
				if row < 5.0 and absf(_land(at) - _tall[_at(int(dist / STEP))]) > 6.0 or clear.any(func(s: Array) -> bool: return (s[0] as Vector2).distance_to(at) < float(s[1])):
					continue
				out.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(_land(at), 0.1), _kit["trees"][_rng.randi() % _kit["trees"].size()]])
		dist += stride
	# Then the land further out, thinned evenly when there's more of it than the phone should draw.
	var chances := PackedFloat32Array()
	chances.resize(cover.size())
	var hoped := 0.0
	for id in cover.size():
		var woods := _zones[id] == Zone.WOODS
		if cover[id] != 2 and _zones[id] != Zone.FIELD and (woods or cover[id] == 1) and away[id] > SHOULDER + (28.0 if woods else 4.0) and away[id] < 130.0:
			chances[id] = 0.75 if woods and away[id] < 80.0 else 0.3
			hoped += chances[id]
	var share := minf(1.0, maxf(MOST_TREES - out.size(), 0.0) / maxf(hoped, 1.0))
	for id in cover.size():
		if chances[id] > 0.0 and _rng.randf() < chances[id] * share:
			var at := low + Vector2(id % cols + _rng.randf_range(-0.4, 0.4), id / cols + _rng.randf_range(-0.4, 0.4)) * cell
			if _gap(at) > SHOULDER + 3.0 and not _taken(at, 1.0):
				out.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(_land(at), 0.1), _kit["trees"][_rng.randi() % _kit["trees"].size()]])
	return out


## Boost pads on the longest straights, never pointing down a cliff.
func _pads() -> Array:
	var n := _path.size()
	var scores := []
	for i in range(int(n * 0.04) if _loop else int(120.0 / STEP), mini(int(n * 0.96), n - int(110.0 / STEP)) if _loop else n - int(170.0 / STEP), 4):
		var least := 900.0
		for k in range(0, 36, 3):
			least = minf(least, _radius(_at(i + k)))
		if _tall[_at(i + 12)] - _tall[i] < -1.5:
			least *= 0.05
		scores.append([least + _rng.randf(), i])
	scores.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out := []
	var want := clampi(int(n * STEP / 480.0), 2, 9)
	for s: Array in scores:
		if s[0] < 40.0:
			break   # a sharp corner comes too soon after all that are left
		var f := float(s[1]) / n
		if out.all(func(p: float) -> bool: return absf(p - f) > 0.55 / want):
			out.append(snappedf(f, 0.0001))
		if out.size() == want:
			break
	out.sort()
	return out


# --- Filling the world in
func _lowest(at: Vector2, reach: float) -> float:
	var best := INF
	var c := Vector2i((at / 24.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for i: int in _buckets.get(c + Vector2i(x, y), []):
				if _path[i].distance_squared_to(at) < reach * reach:
					best = minf(best, _tall[i])
	return best


## The color of the ground from above, brightened to suit the game.
func _photo(at: Vector2, cover: int) -> Color:
	var plain: Color = [Color(0.46, 0.43, 0.36), Color(0.3, 0.46, 0.2), Color(0.2, 0.47, 0.62)][cover]
	var g := at / SCALE / _net.tile_size
	var image: Image = _photos.get(_net.origin + Vector2i(g.floor()))
	if image == null or cover == 2:
		return plain
	var f := (g - g.floor()) * 256.0
	var c := image.get_pixel(clampi(int(f.x), 0, 255), clampi(int(f.y), 0, 255))
	c = Color.from_hsv(c.h, minf(c.s * 1.35, 0.7), clampf(c.v * 1.1 + 0.06, 0.2, 0.58))
	return c.lerp(plain, 0.55 if cover == 1 else 0.25)


## Height of the ground as drawn, which can differ from the real one near the road.
func _land(at: Vector2) -> float:
	var g: Vector2 = (at - _ground["low"]) / float(_ground["cell"])
	var cols: int = _ground["cols"]
	var h: Array = _ground["h"]
	var c := Vector2i(g.floor())
	if c.x < 0 or c.y < 0 or c.x >= cols - 1 or (c.y + 1) * cols + c.x + 1 >= h.size():
		return _height(at)
	var f := g - Vector2(c)
	var id := c.y * cols + c.x
	# The same two triangles the ground is drawn with.
	if f.x + f.y <= 1.0:
		return h[id] + (h[id + 1] - h[id]) * f.x + (h[id + cols] - h[id]) * f.y
	return h[id + cols + 1] + (h[id + cols] - h[id + cols + 1]) * (1.0 - f.x) + (h[id + 1] - h[id + cols + 1]) * (1.0 - f.y)


func _cell_of(at: Vector2) -> int:
	var g := Vector2i(((at - _ground["low"]) / float(_ground["cell"])).round())
	var cols: int = _ground["cols"]
	if g.x < 0 or g.y < 0 or g.x >= cols or g.y * cols + g.x >= (_ground["h"] as Array).size():
		return -1
	return g.y * cols + g.x


func _claim(at: Vector2, radius: float) -> void:
	var k := ceili(radius / 6.0)
	var c := Vector2i((at / 6.0).floor())
	for x in range(-k, k + 1):
		for y in range(-k, k + 1):
			if Vector2(x, y).length() * 6.0 <= radius + 3.0:
				_busy[c + Vector2i(x, y)] = true


func _taken(at: Vector2, radius: float) -> bool:
	var k := ceili(radius / 6.0)
	var c := Vector2i((at / 6.0).floor())
	for x in range(-k, k + 1):
		for y in range(-k, k + 1):
			if _busy.has(c + Vector2i(x, y)) and Vector2(x, y).length() * 6.0 <= radius + 3.0:
				return true
	return false


## Every other street nearby: flat ones lie on the ground, and bridges cross over with ramps and pillars.
## Each is [width, 1 when raised, x, y, z, x, y, z...].
func _streets() -> Array:
	var spots := PackedVector2Array()
	for p in _net.spots:
		spots.append(p * SCALE)
	var near := PackedByteArray()
	near.resize(spots.size())
	var away: PackedFloat32Array = _ground["away"]
	for i in spots.size():
		var id := _cell_of(spots[i])
		near[i] = int(id >= 0 and away[id] < NEARBY + 40.0)
	# How far above the ground each junction is. Bridges push their ends up, and the streets leading there climb.
	var land := {}
	var up := {}
	for i in spots.size():
		if near[i]:
			land[i] = _land(spots[i])
			up[i] = 0.0
	var decks: Array[int] = []
	for e in _net.kinds.size():
		var a := _net.edges[e * 2]
		var b := _net.edges[e * 2 + 1]
		if RoadNet.is_bridge(_net.kinds[e]) and near[a] and near[b]:
			decks.append(e)
			var low := minf(land[a], land[b])
			for k in 4:
				low = minf(low, _land(spots[a].lerp(spots[b], (k + 0.5) / 4.0)))
			for i: int in [a, b]:
				up[i] = maxf(up[i], clampf(low + DECK * _net.kinds[e] - land[i], 0.0, 30.0))
	for turn in 2:
		var queue: Array = up.keys().filter(func(i: int) -> bool: return up[i] > 0.0)
		var k := 0
		while k < queue.size() and k < 60000:
			var i: int = queue[k]
			k += 1
			for m in _net.neighbors(i):
				if up.has(m):
					var want: float = up[i] - RAMP * spots[i].distance_to(spots[m])
					if want > up[m] + 0.05:
						up[m] = want
						queue.append(m)
		if turn == 1:
			break
		# Lift any bridge that would pass too low over the track.
		for e in decks:
			var a := _net.edges[e * 2]
			var b := _net.edges[e * 2 + 1]
			var steps := maxi(int(spots[a].distance_to(spots[b]) / 6.0), 1)
			var short := 0.0
			for s in steps + 1:
				var t := float(s) / steps
				var at := spots[a].lerp(spots[b], t)
				var under := _nearest_road(at, SHOULDER)
				if under >= 0 and _crosses(spots[b] - spots[a], under):
					var clear := lerpf(land[a] + up[a], land[b] + up[b], t) - _tall[under]
					if clear > -2.0:
						short = maxf(short, 7.0 - clear)
			up[a] += short
			up[b] += short
	var out := []
	for e in _net.kinds.size():
		var a := _net.edges[e * 2]
		var b := _net.edges[e * 2 + 1]
		if not (near[a] and near[b]) or RoadNet.is_tunnel(_net.kinds[e]):
			continue
		var bridge := RoadNet.is_bridge(_net.kinds[e])
		var wide := _net.wides[e] / 10.0 * SCALE
		var long := spots[a].distance_to(spots[b])
		if long < 0.5:
			continue
		var over := minf(wide * 0.3, 2.0) / long
		var steps := maxi(ceili(long / 6.0), 1)
		var strip := []
		var raised: bool = bridge or up[a] > 0.4 or up[b] > 0.4
		for s in steps + 1:
			var t := lerpf(-over, 1.0 + over, float(s) / steps)
			var at := spots[a].lerp(spots[b], t)
			var y: float = lerpf(land[a] + up[a], land[b] + up[b], t) if bridge else _land(at) + lerpf(up[a], up[b], t)
			var id := _cell_of(at)
			var road := _nearest_road(at, SHOULDER + 1.2)
			# Streets alongside the track give way to it. Those crossing pass over or under.
			var fits: bool = id >= 0 and away[id] < NEARBY and (road < 0 or (absf(y - _tall[road]) > 5.0 and _crosses(spots[b] - spots[a], road)) or RoadNet.is_tunnel(_kinds[road]))
			if fits:
				strip.append_array([snappedf(at.x, 0.1), snappedf(y + 0.16, 0.01), snappedf(at.y, 0.1)])
				if not bridge:
					_claim(at, wide * 0.5)
			if (not fits or s == steps) and strip.size() >= 6:
				out.append([snappedf(wide, 0.1), 2 if bridge else int(raised)] + strip)
			if not fits:
				strip = []
	return out


func _crosses(way: Vector2, i: int) -> bool:
	var turn := absf(way.angle_to(_path[_at(i + 1)] - _path[_at(i - 1)]))
	return turn > 0.45 and turn < PI - 0.45


## The closest bit of track within reach, or -1.
func _nearest_road(at: Vector2, reach: float) -> int:
	var best := reach * reach
	var found := -1
	var c := Vector2i((at / 24.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for i: int in _buckets.get(c + Vector2i(x, y), []):
				var d := _path[i].distance_squared_to(at)
				if d < best:
					best = d
					found = i
	return found


func _span_list() -> Array:
	var out := []
	var n := float(_path.size())
	for s in _spans:
		var wet := 0
		for i in range(s[0], s[1] + 1):
			var id := _cell_of(_path[_at(i)])
			wet += int(id >= 0 and _ground["cover"][id] == 2)
		out.append([snappedf(s[0] / n, 0.00001), snappedf(s[1] / n, 0.00001), s[2], int(wet * STEP > 60.0)])
	return out


## Real places near the road: [kind, x, y, z, turn, size].
## Well-known buildings near the race, in their real places, or a step back if the road runs through them.
func _find_sights() -> Array[Array]:
	var out: Array[Array] = []
	var n := float(1 << RoadNet.ZOOM)
	var marks: Array = Region.LANDMARKS.duplicate()
	marks.append_array(Landmarks.PLACES)
	for mark: Array in marks:
		var lat := deg_to_rad(float(mark[1]))
		var world := Vector2((float(mark[2]) + 180.0) / 360.0, (1.0 - asinh(tan(lat)) / PI) / 2.0) * n
		var at := (world - Vector2(_net.origin)) * _net.tile_size * SCALE
		var new: bool = mark.size() > 5
		var half := Vector2(mark[3], mark[4]) * SCALE if new else Vector2.ONE * float(mark[3])
		var size := maxf(half.x, half.y)
		var closest := INF
		var road := 0
		for i in _path.size():
			if _path[i].distance_squared_to(at) < closest:
				closest = _path[i].distance_squared_to(at)
				road = i
		closest = sqrt(closest)
		if closest > SIGHT:
			continue
		if new:
			out.append_array(_fit_sight(mark, at, half, road))
			continue
		if closest < SHOULDER + size + 2.0:
			at = _path[road] + (at - _path[road]).normalized() * (SHOULDER + size + 2.0)
			if Array(_path).any(func(p: Vector2) -> bool: return p.distance_to(at) < SHOULDER + size):
				continue
		out.append([mark[0], at, size, road])
	return out


## A building with a front of its own, moved away from the road as far as its shape needs.
func _fit_sight(mark: Array, at: Vector2, half: Vector2, road: int) -> Array:
	var out := _path[road] - at
	var turn: float = Landmarks.turn(mark[7]["face"]) if mark[7].has("face") else atan2(out.x, out.y)
	if out.length() < 0.1:
		out = Vector2(sin(turn), cos(turn))
	var room := half + Vector2.ONE * (SHOULDER + 2.0)
	var free := func(spot: Vector2) -> bool:
		return not Array(_path).any(func(p: Vector2) -> bool: return Landmarks.inside(p, spot, room, turn))
	for k in 12:
		var spot := at - out.normalized() * k * maxf(size_step(half), 4.0)
		if free.call(spot):
			return [[mark[0], spot, maxf(half.x, half.y), road, turn, half]]
	return []


static func size_step(half: Vector2) -> float:
	return minf(half.x, half.y) * 0.4


## Keeps the ground a sight stands on free of everything else.
func _claim_sight(s: Array) -> void:
	if s.size() < 6:
		_claim(s[1], s[2])
		return
	var half: Vector2 = s[5]
	var wide := minf(half.x, half.y)
	var n := ceili(maxf(half.x, half.y) / wide)
	for k in n:
		var off := (k - (n - 1) / 2.0) * wide * 2.0 * (1.0 if n < 2 else (maxf(half.x, half.y) - wide) / (wide * (n - 1)))
		_claim(s[1] + (Vector2(off, 0) if half.x > half.y else Vector2(0, off)).rotated(-float(s[4])), wide)


func _famous() -> Array:
	var out := []
	for s: Array in _sights:
		if s[0] in Region.LIVE:
			_claim(s[1], s[2])
			continue
		var at: Vector2 = s[1]
		_claim_sight(s)
		out.append([s[0], snappedf(at.x, 0.1), snappedf(_land(at), 0.1), snappedf(at.y, 0.1), snappedf(s[4] if s.size() > 5 else _toward_road(at), 0.01), s[2]])
	return out


func _live() -> Array:
	var out := []
	for s: Array in _sights:
		if s[0] in Region.LIVE:
			var at: Vector2 = s[1]
			out.append({"kind": s[0], "x": snappedf(at.x, 0.1), "y": snappedf(_land(at), 0.1), "z": snappedf(at.y, 0.1), "yaw": snappedf(_toward_road(at), 0.01), "r": minf(s[2], 46.8)})
	return out


## Neon signs beside the road, where it passes the places they belong to.
func _light_up(signs: Array, long: float) -> void:
	var n := float(1 << RoadNet.ZOOM)
	for mark in Region.NEON:
		var world := Vector2((float(mark[3]) + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(float(mark[2])))) / PI) / 2.0) * n
		var at := (world - Vector2(_net.origin)) * _net.tile_size * SCALE
		var road := -1
		var close := 130.0
		for i in _path.size():
			if _path[i].distance_to(at) < close:
				close = _path[i].distance_to(at)
				road = i
		if road < 0 or not _open_sky(road * STEP) or road * STEP < 40.0 or road * STEP > long - 40.0:
			continue
		var wide := {"pylon": 5.4, "welcome": 32.3}.get(mark[1], maxf(String(mark[0]).length() * 0.95, 8.0)) as float
		var dist := road * STEP
		for step: float in [0.0, 24.0, -24.0, 48.0, -48.0]:
			var spot := dist + step
			if spot < 40.0 or spot > long - 40.0 or signs.any(func(s: Dictionary) -> bool: return (s["style"] == "gantry" or s.has("neon")) and absf(float(s["at"]) * long - spot) < 26.0):
				continue
			var ahead := _path[_at(int(spot / STEP) + 1)] - _path[_at(int(spot / STEP))]
			var side := 1.0 if ahead.cross(at - _path[_at(int(spot / STEP))]) > 0.0 else -1.0
			var placed := false
			for way: float in [side, -side]:
				if _gap(_beside(spot, way, 1.2 + wide * 0.45)) > SHOULDER + wide * 0.4:
					signs.append({"text": mark[0], "color": signs.size() % 5, "style": mark[1], "at": snappedf(spot / long, 0.00001), "side": way, "wide": snappedf(wide, 0.01), "neon": true})
					placed = true
					break
			if placed:
				break
	# Street names make room.
	var neon := signs.filter(func(s: Dictionary) -> bool: return s.has("neon")).map(func(s: Dictionary) -> float: return float(s["at"]) * long)
	for s: Dictionary in signs.duplicate():
		if s["style"] == "board" and not s.has("neon") and neon.any(func(d: float) -> bool: return absf(d - float(s["at"]) * long) < 45.0):
			signs.erase(s)


func _landmarks() -> Array:
	var out := []
	var count := {}
	var most := {"faith": 10, "fuel": 5, "bus": 22, "cafe": 22, "stadium": 2}
	var sizes := {"faith": 11.0, "fuel": 9.0, "bus": 2.5, "cafe": 3.0, "stadium": 26.0}
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size * SCALE
		for f: Array in _tiles[key].layers.get("poi", []):
			var kind: String = {"place_of_worship": "faith", "fuel": "fuel", "bus": "bus", "cafe": "cafe", "restaurant": "cafe", "stadium": "stadium"}.get(f[1].get("class", ""), "")
			if kind == "" or count.get(kind, 0) >= most[kind]:
				continue
			var at: Vector2 = corner + f[2][0][0] * _net.tile_size * SCALE / GeoTile.EXTENT
			var id := _cell_of(at)
			var size: float = sizes[kind]
			if id < 0 or _ground["away"][id] > (60.0 if size < 5.0 else 130.0):
				continue
			var road := _nearest_road(at, 200.0) if _ground["away"][id] < 24.0 else -1
			if road >= 0:
				# Too close: step back from the curb.
				var way := (at - _path[road]).normalized()
				at = _path[road] + way * maxf(at.distance_to(_path[road]), SHOULDER + size + 1.5)
			elif size < 5.0:
				continue
			if _gap(at) < SHOULDER + size or _taken(at, size):
				continue
			_claim(at, size)
			count[kind] = count.get(kind, 0) + 1
			var name := kind
			if kind == "faith":
				name = {"muslim": "muslim", "christian": "christian", "buddhist": "buddhist", "shinto": "shinto", "hindu": "hindu", "jewish": "jewish"}.get(f[1].get("subclass", ""), _kit["faith"])
			out.append([name, snappedf(at.x, 0.1), snappedf(_land(at), 0.1), snappedf(at.y, 0.1), snappedf(_toward_road(at), 0.01), size])
	return out


func _toward_road(at: Vector2) -> float:
	var best := INF
	var spot := at + Vector2.DOWN
	for i in range(0, _path.size(), 4):
		var d := _path[i].distance_squared_to(at)
		if d < best:
			best = d
			spot = _path[i]
	return atan2(spot.x - at.x, spot.y - at.y)


## Adds plausible houses along streets where the map has none.
func _fill_in(buildings: Array, streets: Array, long: float) -> void:
	var heights := []
	for b: Dictionary in buildings:
		var p: Array = b["p"]
		for i in range(0, p.size(), 2):
			var a := Vector2(p[i], p[i + 1])
			var c := Vector2(p[(i + 2) % p.size()], p[(i + 3) % p.size()])
			for k in maxi(int(a.distance_to(c) / 5.0), 1):
				_claim(a.lerp(c, k / maxf(int(a.distance_to(c) / 5.0), 1.0)), 1.0)
		heights.append(b["h"] - b["b"])
	heights.sort()
	var usual: float = heights[heights.size() / 2] / SCALE if heights.size() > 40 else 0.0
	var room := 1900 - buildings.size()
	# Along the race first, where it shows the most, then the side streets.
	var dist := 10.0
	while dist < long - 10.0 and room > 0:
		var i := _at(int(dist / STEP))
		if _kinds[i] == RoadNet.GROUND and _settled(_path[i]):
			var forward := (_path[_at(i + 1)] - _path[_at(i - 1)]).normalized()
			for side: float in [-1.0, 1.0]:
				room -= int(_add_house(buildings, _path[i], forward, side, SHOULDER + 4.5, usual))
		dist += 8.0
	for s: Array in streets:
		if s[1] != 0 or s[0] > 6.6 or room <= 0:
			continue
		for k in range(2, s.size() - 5, 6):
			var a := Vector2(s[k], s[k + 2])
			var b := Vector2(s[k + 3], s[k + 5])
			var id := _cell_of(a)
			if id < 0 or _ground["away"][id] > 120.0:
				continue
			for side: float in [-1.0, 1.0]:
				room -= int(_add_house(buildings, a, (b - a).normalized(), side, s[0] / 2.0 + 2.5, usual))


## Whether people live around here, judging by small streets nearby.
func _settled(at: Vector2) -> bool:
	return _taken(at + Vector2(38, 0), 18.0) or _taken(at - Vector2(38, 0), 18.0) or _taken(at + Vector2(0, 38), 18.0) or _taken(at - Vector2(0, 38), 18.0)


static func _block(at: Vector2) -> Vector2i:
	return Vector2i((at / BLOCK).floor())


static func _outline(b: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, b["p"].size(), 2):
		out.append(Vector2(b["p"][i], b["p"][i + 1]))
	return out


## Most maps don't say how tall a house is. Where homes are usually low and there's space between them, small
## buildings are houses of one or two floors, without the shops that line a city street.
func _settle_homes(buildings: Array) -> void:
	for b: Dictionary in buildings:
		var guess: bool = b.get("guess", false)
		b.erase("guess")
		var spot := _middle(b)
		if not _homely(spot) or absf(_area(_outline(b))) > 240.0:
			continue
		if guess:
			var tall := (3.6 if fmod(float(b["s"]) * 37.0, 1.0) < 0.45 else 6.2) * SCALE
			b["h"] = snappedf(tall + float(b["b"]), 0.1)
		if float(b["h"]) - float(b["b"]) < 8.0:
			b["q"] = 1


## Whether this looks like a street of homes rather than the middle of a town.
func _homely(at: Vector2) -> bool:
	var id := _cell_of(at)
	return int(_kit["floors"][0]) <= 2 and id >= 0 and _shops[id] == 0 and _around(_covered, at, 1) < BLOCK * BLOCK * 9.0 * 0.26


static func _middle(b: Dictionary) -> Vector2:
	var p: Array = b["p"]
	var sum := Vector2.ZERO
	for i in range(0, p.size(), 2):
		sum += Vector2(p[i], p[i + 1])
	return sum / (p.size() / 2.0)


## Adds up a count kept in BLOCK squares, over the squares around a spot.
static func _around(count: Dictionary, at: Vector2, reach: int) -> int:
	var c := _block(at)
	var sum := 0
	for x in range(-reach, reach + 1):
		for y in range(-reach, reach + 1):
			sum += int(count.get(c + Vector2i(x, y), 0))
	return sum


## Whether to make up a house here. Only where people clearly live but the map is missing their homes: a gap
## in a well-mapped town is a real gap, and woods, fields and the water's edge stay as they are.
func _wants_house(at: Vector2, id: int, away: Vector2) -> bool:
	var zone := _zones[id]
	var known := _around(_real, at, 2)
	# Even a well-mapped town can have a neighborhood nobody has drawn yet: many streets and not one building.
	if zone in [Zone.WOODS, Zone.OPEN, Zone.FIELD] or _leafy[id] == 1 or known >= WELL_MAPPED or (_complete and known > 0):
		return false
	if _by_water(at, away):
		return false
	if zone == Zone.BUILT and not _complete:
		return true
	# No zone either. A town has streets in many directions; a country road has one or two.
	return _around(_lanes, at, 2) >= 9


## Cuts side streets and ramps where they would climb a wall, such as the bank beside the race. Bridges stay whole.
func _drivable(streets: Array) -> Array:
	var out := []
	for s: Array in streets:
		var deck: bool = s[1] == 2
		var part := [s[0], s[1], s[2], s[3], s[4]]
		for i in range(5, s.size() - 2, 3):
			var run := Vector2(s[i] - s[i - 3], s[i + 2] - s[i - 1]).length()
			if (not deck and absf(s[i + 1] - s[i - 2]) > maxf(run * 0.42, 0.5)) or _in_the_way(Vector3(s[i - 3], s[i - 2], s[i - 1]), Vector3(s[i], s[i + 1], s[i + 2])):
				if part.size() >= 8:
					out.append(part)
				part = [s[0], s[1]]
			part.append_array([s[i], s[i + 1], s[i + 2]])
		if part.size() >= 8:
			out.append(part)
	return out


## Whether a piece of street cuts through the space karts need, on the open road or in a tunnel.
func _in_the_way(a: Vector3, b: Vector3) -> bool:
	for t in 5:
		var p := a.lerp(b, t / 4.0)
		var at := Vector2(p.x, p.z)
		var c := Vector2i((at / 24.0).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for i: int in _buckets.get(c + Vector2i(x, y), []):
					var up := p.y - _tall[i]
					if up > 0.05 and up < (Ground.TALL + 1.2 if RoadNet.is_tunnel(_kinds[i]) else 4.4) and _path[i].distance_squared_to(at) < pow(SHOULDER + 0.5, 2.0):
						return true
	return false


## Whether water lies just past a spot, looking away from the road.
func _by_water(at: Vector2, away: Vector2) -> bool:
	for out: float in [0.0, 14.0, 28.0, 42.0]:
		var id := _cell_of(at + away.normalized() * out)
		if id >= 0 and _ground["cover"][id] == 2:
			return true
	return false


## Whether any building stands close enough to make this part of a town.
func _in_town(at: Vector2) -> bool:
	return _around(_homes, at, 1) > 0


## Finds treetops in the photo: dark and clearly green, where roofs and bare ground are neither. Summer crops
## look the same, so in farm country unmapped green counts as fields.
func _read_photos(cover: PackedByteArray, away: PackedFloat32Array, cols: int, low: Vector2, cell: float) -> void:
	var farms := 0
	var land := 0
	for key: Vector2i in _tiles:
		for f: Array in _tiles[key].layers.get("landcover", []):
			if f[0] == 3 and f[1].get("class", "") == "farmland":
				for ring: PackedVector2Array in f[2]:
					farms += int(absf(_area(ring)) / 1000.0)
		land += int(GeoTile.EXTENT * GeoTile.EXTENT / 1000.0)
	var country := farms > land * 0.15
	for id in cover.size():
		if cover[id] == 2 or away[id] > REACH or _zones[id] == Zone.FIELD:
			continue
		var g := (low + Vector2(id % cols, id / cols) * cell) / SCALE / _net.tile_size
		var image: Image = _photos.get(_net.origin + Vector2i(g.floor()))
		if image == null:
			continue
		var f := Vector2i((g - g.floor()) * 256.0)
		var green := 0
		for step: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var p := (f + step).clamp(Vector2i.ZERO, Vector2i(255, 255))
			var c := image.get_pixelv(p)
			green += int(c.v < 0.31 and c.g - c.r > 0.035 and c.g - c.b > 0.004)
		if green < 3:
			continue
		_leafy[id] = 1
		if _zones[id] in [Zone.UNKNOWN, Zone.OPEN]:
			_zones[id] = Zone.FIELD if country else Zone.WOODS
			cover[id] = 1


func _add_house(buildings: Array, at: Vector2, forward: Vector2, side: float, out: float, usual: float) -> bool:
	var floors: Array = _kit["floors"]
	var home := _homely(at)
	var levels := _rng.randi_range(floors[0], mini(floors[1], 2) if home else floors[1])
	var tall := levels * 3.2 + 0.6 if usual == 0.0 else usual * _rng.randf_range(0.75, 1.3)
	var wide := _rng.randf_range(10.0, 15.0) + minf(tall * 0.12, 4.0)
	var deep := _rng.randf_range(9.0, 12.0)
	var away := Vector2(-forward.y, forward.x) * side
	var middle := at + away * (out + deep / 2.0)
	var id := _cell_of(middle)
	if id < 0 or _ground["cover"][id] != 0 or not _wants_house(middle, id, away) or _gap(middle) < SHOULDER + deep * 0.6 or _taken(middle, wide * 0.42):
		return false
	var low := INF
	var sum := 0.0
	var flat := []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := middle + forward * c.x * wide / 2.0 + away * c.y * deep / 2.0
		if _gap(p) < SHOULDER + 2.0:
			return false
		var h := _land(p)
		low = minf(low, h)
		sum += h / 4.0
		flat.append(snappedf(p.x, 0.1))
		flat.append(snappedf(p.y, 0.1))
	if sum - low > 6.0:
		return false   # too steep to build on
	_claim(middle, wide * 0.45)
	low -= 1.0
	var tone: Color = _kit["paint"][_rng.randi() % _kit["paint"].size()]
	var b := {"p": flat, "h": snappedf(tall * SCALE + sum - low, 0.1), "y": snappedf(low, 0.1), "b": snappedf(sum - low, 0.1), "s": snappedf(_rng.randf(), 0.001), "t": [tone.r, tone.g, tone.b], "x": 1}
	if home:
		b["q"] = 1
	if _gap(middle) < 23.0:
		b["n"] = 1
	buildings.append(b)
	return true


## People, lamps, parked cars and regional things: [kind, x, y, z, turn, size].
func _roadside(long: float) -> Array:
	var out := []
	var dist := 4.0
	var k := 0
	while dist < long - 4.0:
		var i := _at(int(dist / STEP))
		var side := 1.0 if k % 2 else -1.0
		var ground := _kinds[i] == RoadNet.GROUND
		var forward := (_path[_at(i + 1)] - _path[_at(i - 1)]).normalized()
		var town := dist < 60.0 or dist > long - 40.0 or _in_town(_path[i])
		var inward := func(s: float) -> float: return atan2(forward.y * s, -forward.x * s)
		if k % (3 if town else 9) == 0 and not RoadNet.is_tunnel(_kinds[i]):
			var at := _beside(dist, side, 0.5)
			if _gap(at) > SHOULDER:
				out.append(["lamp", snappedf(at.x, 0.1), snappedf(_tall[i], 0.1), snappedf(at.y, 0.1), snappedf(inward.call(side), 0.01), 0.5])
		if ground and town and (k % 15 < 3 or dist < 60.0 or dist > long - 40.0):
			for s: float in [-1.0, 1.0]:
				var at := _beside(dist, s, 2.4)
				if _gap(at) > SHOULDER + 1.4 and absf(_land(at) - _tall[i]) < 2.5 and not _taken(at, 1.0):
					_claim(at, 1.5)
					out.append(["crowd", snappedf(at.x, 0.1), snappedf(_tall[i] - 0.35, 0.1), snappedf(at.y, 0.1), snappedf(inward.call(s), 0.01), 2.0])
		elif ground and k % 5 == 4 and (town or _kit.has("wild")):
			var at := _beside(dist, -side, 3.2)
			if _gap(at) > SHOULDER + 2.4 and absf(_land(at) - _tall[i]) < 2.0 and not _taken(at, 2.0):
				_claim(at, 2.5)
				out.append([_kit["things"][(k / 5) % _kit["things"].size()], snappedf(at.x, 0.1), snappedf(_land(at), 0.1), snappedf(at.y, 0.1), snappedf(inward.call(-side), 0.01), 2.0])
		if ground and town and k % 22 == 9 and not _crossings.any(func(c: Vector2i) -> bool: return absi(c.x - i) < 14 or absi(c.y - i) < 14):
			var at := _path[i]
			out.append(["bunting", snappedf(at.x, 0.1), snappedf(_tall[i], 0.1), snappedf(at.y, 0.1), snappedf(atan2(forward.x, forward.y), 0.01), SHOULDER * 2.0 + 1.2])
		dist += 12.0
		k += 1
	return out


## The outline of the real hills far away: how high each direction rises, as height over distance.
func _skyline() -> Array:
	var out := []
	var middle := Vector2.ZERO
	for p in _path:
		middle += p
	middle /= _path.size() * SCALE
	var share := float(1 << (RoadNet.ZOOM - 10))
	for k in 72:
		var way := Vector2.from_angle(TAU * k / 72.0)
		var best := 0.0
		for far: float in [1500.0, 2200.0, 3200.0, 4500.0, 6200.0, 8500.0]:
			var g := (Vector2(_net.origin) + (middle + way * far) / _net.tile_size) / share
			var image: Image = _horizon.get(Vector2i(g.floor()))
			if image == null:
				continue
			var f := (g - g.floor()) * 256.0
			var c := image.get_pixel(clampi(int(f.x), 0, 255), clampi(int(f.y), 0, 255))
			if c.r8 >= 80:
				best = maxf(best, (c.r8 * 256.0 + c.g8 - 32768.0 - _base) * _squash / far)
		out.append(snappedf(best, 0.001))
	return out
