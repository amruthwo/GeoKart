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
const STEEPEST := 0.32
const RUN_UP := 50.0        ## road before the start line and after the finish on A to B tracks
const RUN_OUT := 80.0
const LIFT := 8.5           ## how far a flyover clears the road below
const REACH := 230.0
const SHORTEST := 450.0
const LONGEST := 9000.0
const PALETTES := {
	"pastel": [Color(0.96, 0.78, 0.55), Color(0.66, 0.85, 0.87), Color(0.97, 0.7, 0.68), Color(0.76, 0.86, 0.66), Color(0.82, 0.73, 0.92), Color(0.98, 0.9, 0.66), Color(0.93, 0.92, 0.88)],
	"terracotta": [Color(0.95, 0.72, 0.5), Color(0.96, 0.84, 0.62), Color(0.88, 0.56, 0.42), Color(0.94, 0.9, 0.8), Color(0.86, 0.68, 0.58), Color(0.98, 0.78, 0.6), Color(0.72, 0.78, 0.76)],
	"brick": [Color(0.72, 0.36, 0.28), Color(0.82, 0.5, 0.36), Color(0.62, 0.34, 0.32), Color(0.86, 0.78, 0.66), Color(0.55, 0.45, 0.42), Color(0.75, 0.68, 0.6)],
	"sand": [Color(0.93, 0.82, 0.62), Color(0.88, 0.74, 0.54), Color(0.96, 0.9, 0.76), Color(0.82, 0.66, 0.5), Color(0.9, 0.84, 0.74)],
	"bright": [Color(0.98, 0.76, 0.2), Color(0.2, 0.7, 0.8), Color(0.95, 0.42, 0.4), Color(0.45, 0.75, 0.4), Color(0.94, 0.9, 0.82), Color(0.9, 0.5, 0.72)],
}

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


## Returns the track, or {"error": text}.
func make(title: String, route: Dictionary, net: RoadNet, tiles: Dictionary, heights: Dictionary, look: String) -> Dictionary:
	_net = net
	_tiles = tiles
	_heights = heights
	_loop = route["loop"]
	_rng.seed = hash(title) + int(route["length"])
	_lay(route["line"], route["kinds"])
	progress = 0.1
	var problem := _smooth_out()
	if problem != "":
		return {"error": problem}
	progress = 0.4
	_raise()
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
			return ""
	return "THE ROAD RUNS TOO CLOSE TO ITSELF. TRY MOVING A STOP"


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
	return maxf((c.r8 * 256.0 + c.g8 + c.b8 / 256.0) - 32768.0, -2.0)


func _height(at: Vector2) -> float:
	return (_elevation(at) - _base) * SCALE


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
		_base = minf(_base, land[-1])
	for i in n:
		land[i] = (land[i] - _base) * SCALE
	# Bridges and tunnels run straight from end to end, whatever the ground does.
	var i := 0
	while i < n:
		if _kinds[i] == RoadNet.GROUND:
			i += 1
			continue
		var j := i
		while j < n and _kinds[j] != RoadNet.GROUND:
			j += 1
		var a := land[_at(i - 4)]
		var b := land[_at(j + 4)]
		for k in range(i, j):
			land[k] = lerpf(a, b, float(k - i + 4) / (j - i + 8))
		i = j
	_tall = _blur(land, 14)
	# Cap the steepest hills by working outward from both directions.
	for turn in 3:
		for k in (n if _loop else n - 1):
			var m := _at(k + 1)
			var over := absf(_tall[m] - _tall[k]) - STEEPEST * STEP
			if over > 0.0:
				var way := signf(_tall[m] - _tall[k])
				_tall[k] += way * over / 2.0
				_tall[m] -= way * over / 2.0
	_tall = _blur(_tall, 2)
	# Flyovers where the route crosses itself: the higher road goes over.
	for c in _crossings:
		var over := c.x if _tall[c.x] > _tall[c.y] else c.y
		var under := c.y if over == c.x else c.x
		var lift := LIFT - (_tall[over] - _tall[under])
		if lift > 0.0:
			for k in range(-26, 27):
				if _loop or (over + k >= 0 and over + k < n):
					_tall[_at(over + k)] += lift * (0.5 + 0.5 * cos(PI * clampf((absf(k) - 5.0) / 21.0, 0.0, 1.0)))
	_bucket()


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
	progress = 0.5

	# Paint parks and water onto the patches: 0 ground, 1 grass, 2 water, 3 nothing there.
	var cover := PackedByteArray()
	cover.resize(cols * rows)
	for layer: String in ["landcover", "park", "water"]:
		for key: Vector2i in _tiles:
			for f: Array in _tiles[key].layers.get(layer, []):
				if f[0] == 3 and (layer != "landcover" or f[1].get("class", "") in ["grass", "wood", "farmland", "wetland"]):
					_fill(cover, cols, rows, low, cell, f[2], key, 2 if layer == "water" else 1)
	progress = 0.6
	var ground := []
	var cover_out := []
	var sea_near := false
	var hit_water := 0
	for id in cols * rows:
		var at := low + Vector2(id % cols, id / cols) * cell
		if away[id] > REACH:
			ground.append(0)
			cover_out.append(3)
			continue
		var land := _elevation(at)
		var h := (land - _base) * SCALE - 0.5
		if cover[id] == 2:
			hit_water += 1
			if land < 1.6:
				sea_near = true
			h -= 1.5
		if away[id] < SHOULDER + cell * 1.6:
			# Stay below every bit of road close by.
			var c := Vector2i((at / 24.0).floor())
			var reach := SHOULDER + cell * 1.25
			for x in range(-1, 2):
				for y in range(-1, 2):
					for i: int in _buckets.get(c + Vector2i(x, y), []):
						if _path[i].distance_squared_to(at) < reach * reach:
							h = minf(h, _tall[i] - 0.9)
			if away[id] < SHOULDER and cover[id] == 2 and _kinds[nearest[id]] == RoadNet.GROUND:
				cover[id] = 0
		ground.append(snappedf(h, 0.1))
		cover_out.append(cover[id])
	progress = 0.7

	var signs := _street_signs(long)
	var clear: Array = []
	for s: Dictionary in signs:
		clear.append([_beside(s["at"] * long, s["side"], 1.2 + s["wide"] * 0.45), s["wide"] / 2.0 + 1.5])
	var buildings := _buildings(low, cell, cols, away, nearest, clear)
	progress = 0.92
	var trees := _trees(low, cell, cols, away, cover, clear, long)

	var points := []
	for i in range(0, n, 3):
		points.append([snappedf(_path[i].x, 0.01), snappedf(_tall[i], 0.01), snappedf(_path[i].y, 0.01)])
	var city := {
		"theme": "custom", "look": look, "buildings": buildings, "signs": signs, "landmarks": [], "trees": trees, "flowers": [],
		"flyovers": _crossings.size(),
		"ground": {"x": snappedf(low.x, 0.1), "z": snappedf(low.y, 0.1), "cell": snappedf(cell, 0.0001), "cols": cols, "h": ground, "g": cover_out},
	}
	if sea_near:
		city["sea"] = snappedf((0.4 - _base) * SCALE - 0.6, 0.1)
	progress = 1.0
	return {
		"name": title, "open": not _loop, "width": WIDTH, "verge": VERGE, "points": points, "boost_pads": _pads(),
		"length": int(long if _loop else long - RUN_UP - RUN_OUT), "climb": int(Array(_tall).max() - Array(_tall).min()),
		"source": "Map data (c) OpenStreetMap contributors, ODbL 1.0, by OpenFreeMap and OpenMapTiles. Elevation: Terrain Tiles.",
		"city": city,
	}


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


## Signs carry the names of the streets being driven.
func _street_signs(long: float) -> Array:
	var names := []
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size * SCALE
		for f: Array in _tiles[key].layers.get("transportation_name", []):
			var title := GeoTile.name_of(f[1])
			if title == "" or title.length() > 26:
				continue
			for line: PackedVector2Array in f[2]:
				var moved := PackedVector2Array()
				for p in line:
					moved.append(corner + p * _net.tile_size * SCALE / GeoTile.EXTENT)
				names.append([title, moved])
	var out := []
	var seen := {}
	var side := 1.0
	var dist := 90.0
	while dist < long - 90.0 and out.size() < 12:
		var at := _path[_at(int(dist / STEP))]
		var best := 13.0
		var title := ""
		for entry: Array in names:
			if seen.has(entry[0]):
				continue
			var line: PackedVector2Array = entry[1]
			for i in line.size() - 1:
				var d := Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1]).distance_to(at)
				if d < best:
					best = d
					title = entry[0]
		if title != "":
			var tall := out.size() % 3 == 2 and title.length() < 15
			var wide := 5.4 if tall else maxf(title.length() * 0.95, 8.0)
			for way: float in [side, -side]:
				if _gap(_beside(dist, way, 1.2 + wide * 0.45)) > SHOULDER + wide * 0.4:
					seen[title] = true
					out.append({"text": GeoTile.loud(title, float(_net.origin.x) / (1 << RoadNet.ZOOM), float(_net.origin.y) / (1 << RoadNet.ZOOM)), "color": out.size() % 5, "style": "pylon" if tall else "board", "at": snappedf(dist / long, 0.00001), "side": way, "wide": snappedf(wide, 0.01)})
					side = -way
					dist += 110.0
					break
		dist += 24.0
	return out


func _buildings(low: Vector2, cell: float, cols: int, away: PackedFloat32Array, nearest: PackedInt32Array, clear: Array) -> Array:
	var out := []
	var paint: Array = PALETTES[_palette()]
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
					var h := _height(p)
					least = minf(least, h)
					sum += h
				least -= 1.0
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


## A color family that suits the part of the world.
func _palette() -> String:
	var y := (_net.origin.y + _path[0].y / SCALE / _net.tile_size) / (1 << RoadNet.ZOOM)
	var lat := rad_to_deg(RoadNet.latitude(y))
	var lon := (_net.origin.x + _path[0].x / SCALE / _net.tile_size) / (1 << RoadNet.ZOOM) * 360.0 - 180.0
	if lon > -18.0 and lon < 60.0:
		if lat > 10.0 and lat < 35.5:
			return "sand"
		if lat >= 35.5 and lat < 46.0:
			return "terracotta"
		return "brick" if lat >= 46.0 else "bright"
	if lat > 39.0 and lon < -65.0 and lon > -95.0:
		return "brick"
	return "bright" if absf(lat) < 25.0 else "pastel"


func _trees(low: Vector2, cell: float, cols: int, away: PackedFloat32Array, cover: PackedByteArray, clear: Array, long: float) -> Array:
	var out := []
	var dist := 0.0
	while dist < long and out.size() < 420:
		for side: float in [-1.0, 1.0]:
			var i := _at(int(dist / STEP))
			if _rng.randf() < 0.45 and _kinds[i] == RoadNet.GROUND:
				var at := _beside(dist, side, 1.6)
				var h := _height(at)
				# None poking up through banks or hanging off flyovers.
				if _gap(at) > SHOULDER + 1.0 and absf(h - _tall[i]) < 3.0 and not clear.any(func(s: Array) -> bool: return (s[0] as Vector2).distance_to(at) < float(s[1])):
					out.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(minf(h, _tall[i]), 0.1)])
		dist += 14.0
	for id in cover.size():
		if cover[id] == 1 and away[id] > SHOULDER + 4.0 and away[id] < 130.0 and out.size() < 900 and _rng.randf() < 0.3:
			var at := low + Vector2(id % cols + _rng.randf_range(-0.4, 0.4), id / cols + _rng.randf_range(-0.4, 0.4)) * cell
			if _gap(at) > SHOULDER + 3.0:
				out.append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(_height(at), 0.1)])
	return out


## Boost pads on the longest straights, never pointing down a cliff.
func _pads() -> Array:
	var n := _path.size()
	var scores := []
	for i in range(int(n * 0.04) if _loop else int(120.0 / STEP), int(n * 0.96) if _loop else n - int(170.0 / STEP), 4):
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
		var f := float(s[1]) / n
		if out.all(func(p: float) -> bool: return absf(p - f) > 0.55 / want):
			out.append(snappedf(f, 0.0001))
		if out.size() == want:
			break
	out.sort()
	return out
