class_name CityTiles
extends RefCounted
## Gets a CityMaker what it needs from the map tiles players download: streets with names, houses, parks, mosques, trams.

const CLASS := {120: "motorway", 115: "ramp", 110: "trunk", 100: "primary", 90: "secondary", 80: "tertiary", 65: "residential", 60: "busway", 55: "track"}
## Cities on level ground, where the measured heights are mostly those of buildings.
const FLAT: Array[String] = ["singapore", "kansai", "venice", "netherlands", "miami", "keys"]
const AROUND := 260.0       ## how far from the race streets are looked at
const FAR := 560.0          ## and houses

var _net: RoadNet
var _tiles := {}
var _heights := {}
var _line := PackedVector2Array()
var _near := {}
var _cells := {}
var _land := PackedFloat32Array()
var _from := Vector2i.ZERO
var _cols := 0
var _pixel := 1.0
var _links: Array = []      ## short streets the map does not have
var _bridges := []          ## [line, level] of bridges that cross over the race
var _over := {}             ## the pieces of road they're made of
var _added := {}            ## spots added to streets where former bridges cross them


## The route comes from RoadNet.route, the tiles and heights from GeoStore.
static func ready(title: String, route: Dictionary, net: RoadNet, tiles: Dictionary, heights: Dictionary, region: String) -> CityMaker:
	var c := CityTiles.new()
	c._net = net
	c._tiles = tiles
	c._heights = heights
	c._line = route["line"]
	c._pixel = net.tile_size / 256.0
	c._mark()
	c._read_land()
	var kit := Region.kit(region)
	var place := {"name": title, "region": region, "sloping": true, "flat": region in FLAT, "bare_land": Region.root(region) in ["america", "pacificcoast", "southwest", "mountainwest", "hawaii", "britain"], "ids": PackedInt64Array(), "start": c._line[0], "floors": kit.get("floors", [2, 4]), "yards": 0.4, "trees": [0, 0, 1], "landmarks": c._sights(true), "sights": c._sights(false), "stops": c._stops(), "great": c._great(), "neon": c._neon()}
	var same := c._joined()
	var way := c._no_detours(route["ids"], same)
	var streets := c._streets(same, way)
	place["overs"] = c._bridges
	streets.append_array(c._links)
	for id in way:
		if id < net.spots.size():
			var one: int = same.get(id, id)
			if place["ids"].is_empty() or place["ids"][-1] != one:
				if not place["ids"].is_empty():
					place["ids"].append_array(c._between(place["ids"][-1], one))
				place["ids"].append(one)
	place["open"] = not route["loop"]
	if place["ids"].size() > 1 and route["loop"]:
		place["ids"].append_array(c._between(place["ids"][-1], place["ids"][0]))
	if place["ids"].size() > 1 and place["ids"][0] == place["ids"][-1]:
		place["ids"].remove_at(place["ids"].size() - 1)
	var maker := CityMaker.new(place, streets, c._houses(), c._extras(), c._tall)
	maker.source = c      # a Callable doesn't keep its owner alive
	return maker


## Whether a CityMaker should build this race: it's not too long, and hardly in tunnels.
static func suits(route: Dictionary, _net_here: RoadNet, _tiles_here: Dictionary) -> bool:
	if route["length"] > (CityRules.LONGEST_LAP if route["loop"] else CityRules.LONGEST_RACE):
		return false
	var line: PackedVector2Array = route["line"]
	var off := 0.0
	for i in line.size() - int(not route["loop"]):
		if route["kinds"][i] != RoadNet.GROUND:
			# Bridges have more to look at than tunnels.
			off += line[i].distance_to(line[(i + 1) % line.size()]) * (CityRules.BRIDGE_SHARE if RoadNet.is_bridge(route["kinds"][i]) else 1.0)
	if off > route["length"] * CityRules.MOST_TUNNEL:
		return false
	return true


## How much of a race has houses around it, or is a freeway.
static func _town_share(route: Dictionary, net: RoadNet, tiles: Dictionary) -> float:
	var homes := {}
	for key: Vector2i in tiles:
		for f: Array in (tiles[key] as GeoTile).layers.get("building", []):
			# The map joins the houses of a block into one shape with many rings.
			for ring: PackedVector2Array in f[2] if f[0] == 3 else []:
				if not ring.is_empty():
					var c := Vector2i(((Vector2(key - net.origin) + ring[0] / GeoTile.EXTENT) * net.tile_size / 50.0).floor())
					homes[c] = homes.get(c, 0) + 1
	var fast := {}
	for e in net.wides.size():
		if net.wides[e] >= RoadNet.FREEWAY:
			fast[net.edges[e * 2]] = true
			fast[net.edges[e * 2 + 1]] = true
	var line: PackedVector2Array = route["line"]
	var all := 0
	var town := 0
	for i in line.size() - int(not route["loop"]):
		var j := (i + 1) % line.size()
		var many := maxi(int(line[i].distance_to(line[j]) / 25.0), 1)
		for k in many:
			var c := Vector2i((line[i].lerp(line[j], float(k) / many) / 50.0).floor())
			var count := 0
			for x in range(-1, 2):
				for y in range(-1, 2):
					count += homes.get(c + Vector2i(x, y), 0)
			all += 1
			town += int(count >= 4 or fast.has(route["ids"][i]) and fast.has(route["ids"][j]))
	return float(town) / maxi(all, 1)


## Whether a finished city breaks a rule that every race must keep: no walls to drive up, and no two parts of the lap
## side by side at different heights.
static func broken(points: Array, open := false) -> bool:
	var run := PackedFloat32Array([0.0])
	var squares := {}
	for i in points.size() - int(open):
		var a := Vector3(points[i][0], points[i][1], points[i][2])
		var next: Array = points[(i + 1) % points.size()]
		var b := Vector3(next[0], next[1], next[2])
		var flat := Vector2(b.x - a.x, b.z - a.z).length()
		if flat > 1.0 and absf(b.y - a.y) > flat * CityRules.UNDRIVABLE:
			return true
		run.append(run[-1] + flat)
		var c := Vector2i(floori(a.x / 20.0), floori(a.z / 20.0))
		for x in range(-1, 2):
			for y in range(-1, 2):
				for k: int in squares.get(c + Vector2i(x, y), []):
					var other: Array = points[k]
					var tall := absf(other[1] - a.y)
					if tall > 2.0 and tall < 6.0 and Vector2(other[0] - a.x, other[2] - a.z).length() < 17.0 and run[i] - run[k] > 60.0:
						return true
		if not squares.has(c):
			squares[c] = []
		squares[c].append(i)
	return false


## A finished city as a map of the player's own, with what the shelf, cards and weather want to know.
static func as_map(maker: CityMaker, line: PackedVector2Array, net: RoadNet) -> Dictionary:
	var made := maker.out
	var points: Array = made["points"]
	var long := 0.0
	var low := INF
	var high := -INF
	var open: bool = made.get("open", false)
	for i in points.size() - int(open):
		var a: Array = points[i]
		var b: Array = points[(i + 1) % points.size()]
		long += Vector3(a[0], a[1], a[2]).distance_to(Vector3(b[0], b[1], b[2]))
		low = minf(low, a[1])
		high = maxf(high, a[1])
	made.merge({"length": roundi(long), "climb": roundi(high - low), "open": open, "version": TrackMaker.VERSION, "source": TrackMaker.CREDIT})
	var n := float(1 << RoadNet.ZOOM)
	var at := (Vector2(net.origin) + Vector2(points[0][0], points[0][2]) / net.tile_size) / n
	made["city"]["place"] = [snappedf(rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * at.y)))), 0.001), snappedf(at.x * 360.0 - 180.0, 0.001)]
	made["city"]["high"] = roundi((maker.source as CityTiles)._tall(line[0]))
	made["city"]["flyovers"] = 0
	return made


## Squares of 100 m near the race: 1 within reach of streets, 2 only of houses.
func _mark() -> void:
	for i in _line.size():
		var a := _line[i]
		var b := _line[(i + 1) % _line.size()]
		var many := maxi(ceili(a.distance_to(b) / 60.0), 1)
		for k in many:
			var mid := Vector2i((a.lerp(b, float(k) / many) / 100.0).floor())
			if _cells.has(mid):
				continue
			_cells[mid] = true
			for x in range(-6, 7):
				for y in range(-6, 7):
					var far := Vector2(x, y).length() * 100.0
					var at := mid + Vector2i(x, y)
					if far <= AROUND + 100.0:
						_near[at] = 1
					elif far <= FAR + 60.0 and not _near.has(at):
						_near[at] = 2


func _close(p: Vector2, streets := false) -> bool:
	var v: int = _near.get(Vector2i((p / 100.0).floor()), 0)
	return v == 1 if streets else v > 0


# --- Heights
const DRY := 1.4            ## the lowest that land lies: heights by the sea are often measured below it


## Where the map has water, by the pixels of the elevation: 1 for water.
func _soaked(rows: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_cols * rows)
	for key: Vector2i in _tiles:
		var corner := Vector2((key - _net.origin) * 256 - _from)
		var size := 256.0 / GeoTile.EXTENT
		for f: Array in (_tiles[key] as GeoTile).layers.get("water", []):
			if f[0] != 3 or f[1].get("class", "") == "swimming_pool":
				continue
			var cuts := {}
			for ring: PackedVector2Array in f[2]:
				for i in ring.size():
					var a := corner + ring[i] * size
					var b := corner + ring[(i + 1) % ring.size()] * size
					if a.y > b.y:
						var c := a
						a = b
						b = c
					for y in range(maxi(ceili(a.y - 0.5), 0), mini(ceili(b.y - 0.5), rows)):
						if not cuts.has(y):
							cuts[y] = PackedFloat32Array()
						cuts[y].append(lerpf(a.x, b.x, (y + 0.5 - a.y) / (b.y - a.y)))
			for y: int in cuts:
				var row: PackedFloat32Array = cuts[y]
				row.sort()
				for k in range(0, row.size() - 1, 2):
					for x in range(maxi(ceili(row[k] - 0.5), 0), mini(ceili(row[k + 1] - 0.5), _cols)):
						out[y * _cols + x] = 1
	return out


## The elevation around the race, evened out a little: single measurements are off by some meters between buildings.
func _read_land() -> void:
	var box := Rect2(_line[0], Vector2.ZERO)
	for p in _line:
		box = box.expand(p)
	box = box.grow(930.0)
	_from = Vector2i((box.position / _pixel).floor())
	var to := Vector2i((box.end / _pixel).ceil())
	_cols = to.x - _from.x + 1
	var rows := to.y - _from.y + 1
	var raw := PackedFloat32Array()
	raw.resize(_cols * rows)
	raw.fill(-9999.0)
	for key: Vector2i in _heights:
		var image: Image = _heights[key]
		if image == null:
			continue
		var corner := (key - _net.origin) * 256 - _from
		for y in range(maxi(0, -corner.y), mini(256, rows - corner.y)):
			for x in range(maxi(0, -corner.x), mini(256, _cols - corner.x)):
				var c := image.get_pixel(x, y)
				if c.r8 >= 80:
					raw[(y + corner.y) * _cols + x + corner.x] = maxf(c.r8 * 256.0 + c.g8 + c.b8 / 256.0 - 32768.0, -2.0)
	var soaked := _soaked(rows)
	for i in raw.size():
		if raw[i] > -9000.0 and raw[i] < DRY and soaked[i] == 0:
			raw[i] = DRY
	var beyond := PackedFloat32Array()     # 1 where nothing is known
	beyond.resize(raw.size())
	for i in raw.size():
		beyond[i] = float(raw[i] < -9000.0)
	if beyond.has(1.0):
		# There the land goes on about as high as the nearest that's known: roughly from afar, more closely at the edge.
		for i in raw.size():
			if beyond[i] > 0.0:
				raw[i] = 0.0
		var guess := PackedFloat32Array()
		guess.resize(raw.size())
		guess.fill(DRY)
		var first := true
		for size: int in [160, 40, 10]:
			var sum := _blurred(raw, rows, size)
			var share := _blurred(beyond, rows, size)
			for i in raw.size():
				var known := 1.0 - share[i]
				if beyond[i] > 0.0 and known > 0.02:
					guess[i] = lerpf(guess[i], sum[i] / known, 1.0 if first else clampf(known * 5.0 - 0.1, 0.0, 1.0))
			first = false
		for i in raw.size():
			if beyond[i] > 0.0:
				raw[i] = guess[i]
	for step: int in [1, _cols]:
		_land = raw.duplicate()
		for i in range(step, raw.size() - step):
			raw[i] = (_land[i - step] + 2.0 * _land[i] + _land[i + step]) / 4.0
	_land = raw


func _blurred(v: PackedFloat32Array, rows: int, size: int) -> PackedFloat32Array:
	var image := Image.create_from_data(_cols, rows, false, Image.FORMAT_RF, v.to_byte_array())
	image.resize(maxi(_cols / size, 2), maxi(rows / size, 2), Image.INTERPOLATE_TRILINEAR)
	image.resize(_cols, rows, Image.INTERPOLATE_BILINEAR)
	return image.get_data().to_float32_array()


func _tall(p: Vector2) -> float:
	var f := p / _pixel - Vector2(0.5, 0.5) - Vector2(_from)
	var x := clampi(int(f.x), 0, _cols - 2)
	var y := clampi(int(f.y), 0, _land.size() / _cols - 2)
	var i := y * _cols + x
	var u := clampf(f.x - x, 0.0, 1.0)
	return lerpf(lerpf(_land[i], _land[i + 1], u), lerpf(_land[i + _cols], _land[i + _cols + 1], u), clampf(f.y - y, 0.0, 1.0))


# --- Streets
## Spots that are the same place on both sides of a tile's edge.
func _joined() -> Dictionary:
	var same := {}
	var root := func(n: int) -> int:
		while same.has(n):
			n = same[n]
		return n
	for i in _net.kinds.size():
		var a := _net.edges[i * 2]
		var b := _net.edges[i * 2 + 1]
		if _net.spots[a].distance_squared_to(_net.spots[b]) < 9.0 and _on_rim(_net.spots[a]) and _on_rim(_net.spots[b]):
			var one: int = root.call(a)
			var two: int = root.call(b)
			if one != two:
				same[maxi(one, two)] = mini(one, two)
	# Two junctions closer than a step are one.
	var ways := {}
	for i in _net.kinds.size():
		for k in 2:
			var n: int = root.call(_net.edges[i * 2 + k])
			ways.get_or_add(n, {})[Vector2i(root.call(_net.edges[i * 2 + 1 - k]), _net.kinds[i])] = true
	for i in _net.kinds.size():
		var a := _net.edges[i * 2]
		var b := _net.edges[i * 2 + 1]
		if _net.kinds[i] == RoadNet.GROUND and _net.spots[a].distance_squared_to(_net.spots[b]) < 1.5:
			var one: int = root.call(a)
			var two: int = root.call(b)
			if one != two and ways.get(one, {}).size() != 2 and ways.get(two, {}).size() != 2:
				same[maxi(one, two)] = mini(one, two)
	for n: int in same.keys():
		same[n] = root.call(n)
	return same


func _on_rim(p: Vector2) -> bool:
	var f := p / _net.tile_size
	return absf(f.x - roundf(f.x)) < 0.002 or absf(f.y - roundf(f.y)) < 0.002


## Between two one-way streets side by side, a route may go up one and back down the other just to get across.
## The race crosses straight over instead.
func _no_detours(ids: PackedInt32Array, same: Dictionary) -> PackedInt32Array:
	var way := PackedInt32Array()
	for id in ids:
		if id < _net.spots.size() and (way.is_empty() or way[-1] != same.get(id, id)):
			way.append(same.get(id, id))
	var i := 0
	while i < way.size() - 3:
		var here := _net.spots[way[i]]
		var far := 0.0
		var best := -1
		for j in range(i + 1, way.size()):
			far += _net.spots[way[j - 1]].distance_to(_net.spots[way[j]])
			if far > 220.0:
				break
			if j > i + 1 and j < way.size() - 1 and far < CityRules.PIGTAIL and Geometry2D.segment_intersects_segment(here, _net.spots[way[i + 1]], _net.spots[way[j]], _net.spots[way[j + 1]]) != null and way[i] != way[j + 1]:
				best = j + 1
				break
			var gap := here.distance_to(_net.spots[way[j]])
			if j > i + 1 and gap > 0.5 and gap < 24.0 and far > gap * 4.0 + 20.0 and not _turns_round(way, i, j) and absf(_tall(here) - _tall(_net.spots[way[j]])) < gap * CityRules.LINK_STEEP and _leaves(way, i, j):
				best = j
		if best > 0:
			_links.append([PackedInt64Array([way[i], way[best]]), PackedVector2Array([here, _net.spots[way[best]]]), "", "residential"])
			way = way.slice(0, i + 1) + way.slice(best)
		i += 1
	return way


## Whether a loop in the route turns from street to street somewhere, or is just one road with a hairpin in it.
func _leaves(way: PackedInt32Array, i: int, j: int) -> bool:
	for k in range(i + 1, j):
		if _net.neighbors(way[k]).size() > 2:
			return true
	return false


## Whether a race that crosses over there goes back the way it came. It would have to do that in the width of a street.
func _turns_round(way: PackedInt32Array, i: int, j: int) -> bool:
	if i == 0 or j == way.size() - 1:
		return false
	var before := _net.spots[way[i]] - _net.spots[way[i - 1]]
	var after := _net.spots[way[j + 1]] - _net.spots[way[j]]
	return before.normalized().dot(after.normalized()) < -0.8


## In a city, a bridge over a canal or an archway under a house is just more street. Where something passed below it,
## there's a crossing now.
func _streets(same: Dictionary, route: PackedInt32Array) -> Array:
	var names := _names()
	var raced := {}
	for i in route.size():
		var a: int = same.get(route[i], route[i])
		var b: int = same.get(route[(i + 1) % route.size()], route[(i + 1) % route.size()])
		raced[Vector2i(mini(a, b), maxi(a, b))] = true
	var short := _short_spans(same)
	_find_bridges(same, raced, short)
	var some: Array[Array] = []     # [a, b, name, kind, was above or below the ground]
	var dug := {}
	var open := {}     # spots that streets on the ground lead to
	for i in _net.kinds.size():
		if _net.kinds[i] == RoadNet.GROUND:
			for k in 2:
				open[same.get(_net.edges[i * 2 + k], _net.edges[i * 2 + k])] = true
	for i in _net.kinds.size():
		var a := _net.edges[i * 2]
		var b := _net.edges[i * 2 + 1]
		var p := _net.spots[a]
		var q := _net.spots[b]
		if not _close(p, true) and not _close(q, true):
			continue
		a = same.get(a, a)
		b = same.get(b, b)
		var on_race := raced.has(Vector2i(mini(a, b), maxi(a, b)))
		if a == b or _net.kinds[i] != RoadNet.GROUND and not short.has(i) and not on_race:
			continue
		if RoadNet.is_tunnel(_net.kinds[i]) and not short.has(i) and (p.distance_to(q) > 12.0 or not (open.has(a) or open.has(b))):
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not dug.has(key):     # the map can have a tunnel twice
				some.append([a, b, "", "tunnel", false])
			dug[key] = true
			continue
		if on_race and _is_deck(i, short):
			some.append([a, b, "", "deck", false])
			continue
		if _over.has(i):
			continue
		some.append([a, b, _name_of(names, p, q), CLASS.get(_net.wides[i], "residential"), _net.kinds[i] != RoadNet.GROUND])
	# Where a former bridge crosses a street, both get a new spot.
	var squares := {}
	for i in some.size():
		var box := Rect2(_net.spots[some[i][0]], Vector2.ZERO).expand(_net.spots[some[i][1]])
		CityGround._into(squares, box, 50.0, i)
	var cuts := {}
	var spot := _net.spots.size() + 1000
	for i in some.size():
		if not some[i][4]:
			continue
		var a := _net.spots[some[i][0]]
		var b := _net.spots[some[i][1]]
		var tried := {}
		for x in range(floori(minf(a.x, b.x) / 50.0), floori(maxf(a.x, b.x) / 50.0) + 1):
			for y in range(floori(minf(a.y, b.y) / 50.0), floori(maxf(a.y, b.y) / 50.0) + 1):
				for j: int in squares.get(Vector2i(x, y), []):
					if tried.has(j) or some[j][3] in ["tunnel", "deck"] or some[j][4] and j <= i or some[j][0] in [some[i][0], some[i][1]] or some[j][1] in [some[i][0], some[i][1]]:
						continue
					tried[j] = true
					var hit: Variant = Geometry2D.segment_intersects_segment(a, b, _net.spots[some[j][0]], _net.spots[some[j][1]])
					if hit != null:
						for k: int in [i, j]:
							cuts.get_or_add(k, []).append([hit, spot])
						spot += 1
	var out := []
	for i in some.size():
		var s := some[i]
		var ids := PackedInt64Array([s[0]])
		var points := PackedVector2Array([_net.spots[s[0]]])
		if cuts.has(i):
			var from := points[0]
			cuts[i].sort_custom(func(m: Array, n: Array) -> bool: return from.distance_squared_to(m[0]) < from.distance_squared_to(n[0]))
			for c: Array in cuts[i]:
				ids.append(c[1])
				points.append(c[0])
			_added[Vector2i(s[0], s[1])] = ids.slice(1)
		ids.append(s[1])
		points.append(_net.spots[s[1]])
		out.append([ids, points, s[2], s[3]])
	return out


## A bridge the race keeps: a freeway's, or a long one. Short ones in town are just more street.
func _is_deck(i: int, short: Dictionary) -> bool:
	return RoadNet.is_bridge(_net.kinds[i]) and (_net.wides[i] >= RoadNet.FREEWAY or not short.has(i))


## Finds bridges over the race, each followed both ways until there's room for its ramps.
func _find_bridges(same: Dictionary, raced: Dictionary, short: Dictionary) -> void:
	const RAMP := 150.0
	var at := {}
	var race := {}
	var spots := {}
	for i in _net.kinds.size():
		var a: int = same.get(_net.edges[i * 2], _net.edges[i * 2])
		var b: int = same.get(_net.edges[i * 2 + 1], _net.edges[i * 2 + 1])
		if a == b or not (_close(_net.spots[a], true) or _close(_net.spots[b], true)):
			continue
		if raced.has(Vector2i(mini(a, b), maxi(a, b))):
			spots[a] = true
			spots[b] = true
			CityGround._into(race, Rect2(_net.spots[a], Vector2.ZERO).expand(_net.spots[b]), 50.0, i)
		else:
			for n in [a, b]:
				at.get_or_add(n, []).append(i)
	var ends := func(i: int) -> Array: return [same.get(_net.edges[i * 2], _net.edges[i * 2]), same.get(_net.edges[i * 2 + 1], _net.edges[i * 2 + 1])]
	var used := {}
	for i in _net.kinds.size():
		if used.has(i) or not RoadNet.is_bridge(_net.kinds[i]):
			continue
		var two: Array = ends.call(i)
		if two[0] == two[1] or raced.has(Vector2i(mini(two[0], two[1]), maxi(two[0], two[1]))) or spots.has(two[0]) or spots.has(two[1]):
			continue
		var a := _net.spots[two[0]]
		var b := _net.spots[two[1]]
		var crosses := false
		var box := Rect2(a, Vector2.ZERO).expand(b)
		for x in range(floori(box.position.x / 50.0), floori(box.end.x / 50.0) + 1):
			for y in range(floori(box.position.y / 50.0), floori(box.end.y / 50.0) + 1):
				for j: int in race.get(Vector2i(x, y), []):
					var other: Array = ends.call(j)
					# In town, a short bridge between ordinary streets is a crossing. Freeways never have those.
					var real := not short.has(i) or _net.wides[i] >= RoadNet.FREEWAY or _net.wides[j] >= RoadNet.FREEWAY
					var under := RoadNet.is_bridge(_net.kinds[j]) and _is_deck(j, short) and _net.kinds[j] >= _net.kinds[i]
					if real and not under and Geometry2D.segment_intersects_segment(a, b, _net.spots[other[0]], _net.spots[other[1]]) != null:
						crosses = true
		if not crosses:
			continue
		used[i] = true
		var ids := [two[0], two[1]]
		var pieces := [i]
		for way in 2:
			ids.reverse()
			pieces.reverse()
			var long := 0.0
			while long < RAMP and not spots.has(ids[-1]):
				var here := _net.spots[ids[-1]]
				var ahead := (here - _net.spots[ids[-2]]).normalized()
				var best := 0.75
				var next := -1
				var to := -1
				for e: int in at.get(ids[-1], []):
					if used.has(e) or RoadNet.is_tunnel(_net.kinds[e]):
						continue
					var pair: Array = ends.call(e)
					var far: int = pair[1] if pair[0] == ids[-1] else pair[0]
					var straight := ahead.dot((_net.spots[far] - here).normalized()) + (0.1 if _net.wides[e] == _net.wides[i] else 0.0)
					if straight > best and not ids.has(far):
						best = straight
						next = e
						to = far
				if next < 0:
					break
				used[next] = true
				pieces.append(next)
				ids.append(to)
				long += here.distance_to(_net.spots[to])
		var line := PackedVector2Array()
		for n: int in ids:
			line.append(_net.spots[n])
		_bridges.append([line, _net.kinds[i]])
		for e: int in pieces:
			if RoadNet.is_bridge(_net.kinds[e]):
				_over[e] = true


## The spots that were added on the way from one to the next.
func _between(a: int, b: int) -> PackedInt64Array:
	if _added.has(Vector2i(a, b)):
		return _added[Vector2i(a, b)]
	var back: PackedInt64Array = _added.get(Vector2i(b, a), PackedInt64Array()).duplicate()
	back.reverse()
	return back


## Bridges and tunnels short enough to be part of the street.
func _short_spans(same: Dictionary) -> Dictionary:
	var ends := {}
	for i in _net.kinds.size():
		if _net.kinds[i] != RoadNet.GROUND and (_close(_net.spots[_net.edges[i * 2]], true) or _close(_net.spots[_net.edges[i * 2 + 1]], true)):
			for k in 2:
				var n := _net.edges[i * 2 + k]
				ends.get_or_add(same.get(n, n), []).append(i)
	var done := {}
	var short := {}
	for i: int in _flatten(ends.values()):
		if done.has(i):
			continue
		done[i] = true
		var all := PackedInt32Array([i])
		var long := 0.0
		var k := 0
		while k < all.size():
			var e := all[k]
			long += _net.spots[_net.edges[e * 2]].distance_to(_net.spots[_net.edges[e * 2 + 1]])
			for m in 2:
				var n := _net.edges[e * 2 + m]
				for o: int in ends[same.get(n, n)]:
					if not done.has(o) and RoadNet.is_bridge(_net.kinds[o]) == RoadNet.is_bridge(_net.kinds[e]):
						done[o] = true
						all.append(o)
			k += 1
		if long < (CityRules.LEAST_BRIDGE if RoadNet.is_bridge(_net.kinds[i]) else CityRules.LEAST_TUNNEL):
			for e in all:
				short[e] = true
	return short


static func _flatten(lists: Array) -> Array:
	var out := []
	for l: Array in lists:
		out.append_array(l)
	return out


## Pieces of street names' lines, by squares of 50 m.
func _names() -> Dictionary:
	var out := {}
	_each("transportation_name", 2, func(tags: Dictionary, line: PackedVector2Array) -> void:
		var said := GeoTile.name_of(tags)
		if said == "" or tags.get("class", "") == "path":
			return
		for i in line.size() - 1:
			if _close(line[i], true) or _close(line[i + 1], true):
				CityGround._into(out, Rect2(line[i], Vector2.ZERO).expand(line[i + 1]).grow(8.0), 50.0, [line[i], line[i + 1], said]))
	return out


static func _name_of(names: Dictionary, a: Vector2, b: Vector2) -> String:
	var mid := (a + b) / 2.0
	var best := 7.0
	var out := ""
	for n: Array in names.get(Vector2i((mid / 50.0).floor()), []):
		var way: Vector2 = n[1] - n[0]
		if absf(way.normalized().dot((b - a).normalized())) < 0.85:
			continue
		var d := Geometry2D.get_closest_point_to_segment(mid, n[0], n[1]).distance_to(mid)
		if d < best:
			best = d
			out = n[2]
	return out


# --- What stands between them
## Goes through the shapes of one layer near the race, in meters.
func _each(layer: String, type: int, what: Callable) -> void:
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size
		var size := _net.tile_size / GeoTile.EXTENT
		for f: Array in (_tiles[key] as GeoTile).layers.get(layer, []):
			if f[0] != type:
				continue
			for shape: PackedVector2Array in f[2]:
				if type != 3 and not _close(corner + shape[0] * size) and not _close(corner + shape[-1] * size):
					continue
				var out := PackedVector2Array()
				for p in shape:
					out.append(corner + p * size)
				what.call(f[1], out)


func _houses() -> Array:
	var holy := {}
	_each("poi", 1, func(tags: Dictionary, at: PackedVector2Array) -> void:
		if tags.get("class") == "place_of_worship" and tags.get("subclass", "") in ["muslim", "christian", "hindu", "buddhist", "shinto", "jewish"]:
			CityGround._into(holy, Rect2(at[0], Vector2.ZERO), 50.0, [at[0], tags["subclass"]]))
	var out := []
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size
		var size := _net.tile_size / GeoTile.EXTENT
		for f: Array in (_tiles[key] as GeoTile).layers.get("building", []):
			if f[0] != 3 or float(f[1].get("render_min_height", 0)) > 0.0:
				continue
			var known: float = f[1].get("render_height", 5)
			for ring: PackedVector2Array in f[2]:
				if ring.size() < 3 or not _close(corner + ring[0] * size) or Geometry2D.is_polygon_clockwise(ring) != Geometry2D.is_polygon_clockwise(f[2][0]):
					continue   # far away, or a courtyard
				var box := Rect2(ring[0], Vector2.ZERO)
				for p in ring:
					box = box.expand(p)
				var mid := box.get_center()
				if mid.x < 0 or mid.y < 0 or mid.x >= GeoTile.EXTENT or mid.y >= GeoTile.EXTENT:
					continue   # belongs to the tile next door
				var shape := PackedVector2Array()
				for p in ring:
					var at := corner + p * size
					if shape.is_empty() or shape[-1].distance_to(at) > 0.4:
						shape.append(at)
				if shape.size() > 1 and shape[0].distance_to(shape[-1]) <= 0.4:
					shape.remove_at(shape.size() - 1)
				if shape.size() < 3 or CityMaker._area(shape) < 18.0:
					continue
				if Geometry2D.is_polygon_clockwise(shape):
					shape.reverse()
				var real := Rect2(corner + box.position * size, box.size * size)
				var prays := ""
				for x in range(floori(real.position.x / 50.0), floori(real.end.x / 50.0) + 1):
					for y in range(floori(real.position.y / 50.0), floori(real.end.y / 50.0) + 1):
						for one: Array in holy.get(Vector2i(x, y), []):
							if prays == "" and Geometry2D.is_point_in_polygon(one[0], shape):
								prays = one[1]
				out.append([shape, known if absf(known - 5.0) > 0.01 else 0.0, "", prays])
	return out


func _extras() -> Dictionary:
	var out := {"parks": [], "trees": [], "trams": []}
	_each("landcover", 3, func(tags: Dictionary, ring: PackedVector2Array) -> void:
		if tags.get("class", "") in ["grass", "wood"] and ring.size() > 2 and CityMaker._area(ring) > 250.0:
			if Geometry2D.is_polygon_clockwise(ring):
				ring.reverse()
			out["parks"].append(ring))
	out["water"] = []
	out["unpaved"] = []
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size
		for f: Array in (_tiles[key] as GeoTile).layers.get("transportation", []):
			if f[1].get("surface", "paved" if f[1].get("class", "") != "track" else "unpaved") != "unpaved":
				continue
			for line: PackedVector2Array in f[2]:
				for i in line.size() - 1:
					var a := corner + line[i] * _net.tile_size / GeoTile.EXTENT
					var b := corner + line[i + 1] * _net.tile_size / GeoTile.EXTENT
					if _close(a, true) or _close(b, true):
						out["unpaved"].append([a, b])
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size
		var size := _net.tile_size / GeoTile.EXTENT
		for f: Array in (_tiles[key] as GeoTile).layers.get("water", []):
			if f[0] != 3 or f[1].get("class", "") == "swimming_pool":
				continue
			var first := Geometry2D.is_polygon_clockwise(f[2][0])
			var used := false
			for shape: PackedVector2Array in f[2]:
				if shape.size() < 3:
					continue
				var ring := PackedVector2Array()
				for p in shape:
					ring.append(corner + p * size)
				var hole := Geometry2D.is_polygon_clockwise(shape) != first
				if Geometry2D.is_polygon_clockwise(ring):
					ring.reverse()
				if hole:
					if used:
						out["water"][-1][1].append(ring)
					continue
				used = _by_water(ring)
				if used:
					out["water"].append([ring, []])
	out["uses"] = []
	out["town"] = []
	out["roads"] = []
	const TOWN := {"residential": CityPlan.LIVING, "suburb": CityPlan.LIVING, "quarter": CityPlan.LIVING, "neighbourhood": CityPlan.LIVING, "retail": CityPlan.SELLING, "commercial": CityPlan.SELLING,
			"industrial": CityPlan.WORKING, "garages": CityPlan.WORKING, "school": CityPlan.TEACHING, "college": CityPlan.TEACHING, "university": CityPlan.TEACHING, "kindergarten": CityPlan.TEACHING, "hospital": CityPlan.TEACHING}
	for key: Vector2i in _tiles:
		var corner := Vector2(key - _net.origin) * _net.tile_size
		var size := _net.tile_size / GeoTile.EXTENT
		for f: Array in (_tiles[key] as GeoTile).layers.get("landcover", []):
			var use: int = {"wood": CityCountry.WOODS, "farmland": CityCountry.FIELD, "wetland": CityCountry.BARE, "sand": CityCountry.BARE, "rock": CityCountry.BARE, "ice": CityCountry.BARE}.get(f[1].get("class", ""), CityCountry.OPEN)
			if f[0] == 3 and use != CityCountry.OPEN:
				out["uses"].append([use, f[2].map(func(ring: PackedVector2Array) -> PackedVector2Array: return Transform2D(0.0, Vector2(size, size), 0.0, corner) * ring)])
		for f: Array in (_tiles[key] as GeoTile).layers.get("landuse", []):
			var use: int = TOWN.get(f[1].get("class", ""), CityPlan.NOTHING)
			if f[0] == 3 and use != CityPlan.NOTHING:
				out["town"].append([use, f[2].map(func(ring: PackedVector2Array) -> PackedVector2Array: return Transform2D(0.0, Vector2(size, size), 0.0, corner) * ring)])
	# What's most telling comes last, so it covers the rest: shops and schools stand among homes.
	out["town"].sort_custom(func(one: Array, two: Array) -> bool: return one[0] < two[0])
	_each("transportation_name", 2, func(tags: Dictionary, line: PackedVector2Array) -> void:
		var ref := str(tags.get("ref", "")).get_slice(";", 0).left(7)
		var said := GeoTile.name_of(tags)
		if tags.get("class", "") != "motorway" or said == "" and ref == "":
			return
		for i in line.size() - 1:
			if _close(line[i], true) or _close(line[i + 1], true):
				out["roads"].append([line[i], line[i + 1], GeoTile.loud(said, float(_net.origin.x) / (1 << RoadNet.ZOOM), float(_net.origin.y) / (1 << RoadNet.ZOOM)) if said != "" else ref, ref, str(tags.get("network", ""))]))
	_each("tram", 2, func(_tags: Dictionary, line: PackedVector2Array) -> void: out["trams"].append(line))
	return out


## Whether water comes near the race.
func _by_water(ring: PackedVector2Array) -> bool:
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		for k in maxi(int(a.distance_to(b) / 80.0), 1):
			if _close(a.lerp(b, k / maxf(int(a.distance_to(b) / 80.0), 1.0)), true):
				return true
	return false


## Famous buildings nearby. Mosques come from the map itself.
## Famous buildings around: the few that move, or all the others as [name, spot, half its size, enlarged by, front or null, height].
func _sights(live: bool) -> Array:
	var out := []
	var n := float(1 << RoadNet.ZOOM)
	for mark: Array in Region.LANDMARKS if live else Landmarks.all():
		var world := Vector2((float(mark[2]) + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(float(mark[1])))) / PI) / 2.0) * n
		var at := (world - Vector2(_net.origin)) * _net.tile_size
		if live and mark[0] in Region.LIVE and _close(at):
			out.append([mark[0], at, float(mark[3]), 0.0])
		elif not live and Array(_line).any(func(p: Vector2) -> bool: return p.distance_to(at) < mark[6]):
			out.append([mark[0], at, Vector2(mark[3], mark[4]), mark[5], mark[7], mark[8]])
	return out


## Neon signs of well-known addresses around: [words, style, spot].
func _neon() -> Array:
	var out := []
	var n := float(1 << RoadNet.ZOOM)
	for mark: Array in Region.NEON:
		var world := Vector2((float(mark[3]) + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(float(mark[2])))) / PI) / 2.0) * n
		var at := (world - Vector2(_net.origin)) * _net.tile_size
		if _close(at):
			out.append([mark[0], mark[1], at])
	return out


## Famous bridges around: [middle, color, how tall, whether it's an arch].
func _great() -> Array:
	var out := []
	var n := float(1 << RoadNet.ZOOM)
	for b: Array in Region.BRIDGES:
		var world := Vector2((float(b[1]) + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(float(b[0])))) / PI) / 2.0) * n
		var at := (world - Vector2(_net.origin)) * _net.tile_size
		if b[4] > 1.0 and Array(_line).any(func(p: Vector2) -> bool: return p.distance_to(at) < 500.0):
			out.append([at, b[3], b[4], b.size() > 5])
	return out


## Cafes and bus stops: [kind, spot].
func _stops() -> Array:
	var out := []
	_each("poi", 1, func(tags: Dictionary, at: PackedVector2Array) -> void:
		var kind: String = {"cafe": "terrace", "restaurant": "terrace", "bar": "terrace", "ice_cream": "terrace", "bus": "busstop"}.get(tags.get("class", ""), "")
		if kind != "" and tags.get("subclass", "") != "bus_station":
			out.append([kind, at[0]]))
	return out
