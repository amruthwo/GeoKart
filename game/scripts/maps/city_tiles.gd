class_name CityTiles
extends RefCounted
## Gets a CityMaker what it needs from the map tiles players download: streets with names, houses, parks, mosques, trams.

const CLASS := {120: "motorway", 110: "trunk", 100: "primary", 90: "secondary", 80: "tertiary", 65: "residential", 60: "busway", 55: "track"}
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
	var place := {"name": title, "region": region, "sloping": true, "ids": PackedInt64Array(), "start": c._line[0], "floors": kit.get("floors", [2, 4]), "yards": 0.4, "trees": [0, 0, 1], "landmarks": c._sights()}
	var same := c._joined()
	for id: int in route["ids"]:
		if id < net.spots.size():
			var one: int = same.get(id, id)
			if place["ids"].is_empty() or place["ids"][-1] != one:
				place["ids"].append(one)
	if place["ids"].size() > 1 and place["ids"][0] == place["ids"][-1]:
		place["ids"].remove_at(place["ids"].size() - 1)
	var maker := CityMaker.new(place, c._streets(same), c._houses(), c._extras(), c._tall)
	maker.source = c      # a Callable doesn't keep its owner alive
	return maker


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
	# Beyond the tiles, the land goes on as it was at their edge.
	for turn in 2:
		for i in raw.size():
			if raw[i] < -9000.0 and i % _cols > 0 and raw[i - 1] > -9000.0:
				raw[i] = raw[i - 1]
			elif raw[i] < -9000.0 and i >= _cols and raw[i - _cols] > -9000.0:
				raw[i] = raw[i - _cols]
		for i in range(raw.size() - 1, -1, -1):
			if raw[i] < -9000.0 and i % _cols < _cols - 1 and raw[i + 1] > -9000.0:
				raw[i] = raw[i + 1]
			elif raw[i] < -9000.0 and i + _cols < raw.size() and raw[i + _cols] > -9000.0:
				raw[i] = raw[i + _cols]
	for step: int in [1, _cols]:
		_land = raw.duplicate()
		for i in range(step, raw.size() - step):
			raw[i] = (_land[i - step] + 2.0 * _land[i] + _land[i + step]) / 4.0
	_land = raw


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
	for i in _net.kinds.size():
		var a := _net.edges[i * 2]
		var b := _net.edges[i * 2 + 1]
		if _net.spots[a].distance_squared_to(_net.spots[b]) < 9.0 and _on_rim(_net.spots[a]) and _on_rim(_net.spots[b]):
			var one: int = mini(same.get(a, a), same.get(b, b))
			same[a] = one
			same[b] = one
	return same


func _on_rim(p: Vector2) -> bool:
	var f := p / _net.tile_size
	return absf(f.x - roundf(f.x)) < 0.002 or absf(f.y - roundf(f.y)) < 0.002


func _streets(same: Dictionary) -> Array:
	var names := _names()
	var out := []
	for i in _net.kinds.size():
		var a := _net.edges[i * 2]
		var b := _net.edges[i * 2 + 1]
		var p := _net.spots[a]
		var q := _net.spots[b]
		if _net.kinds[i] != RoadNet.GROUND or not _close(p, true) and not _close(q, true):
			continue
		a = same.get(a, a)
		b = same.get(b, b)
		if a != b:
			out.append([PackedInt64Array([a, b]), PackedVector2Array([_net.spots[a], _net.spots[b]]), _name_of(names, p, q), CLASS.get(_net.wides[i], "residential")])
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
		if tags.get("class") == "place_of_worship" and tags.get("subclass") == "muslim":
			CityGround._into(holy, Rect2(at[0], Vector2.ZERO), 50.0, at[0]))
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
				var prays := false
				for x in range(floori(real.position.x / 50.0), floori(real.end.x / 50.0) + 1):
					for y in range(floori(real.position.y / 50.0), floori(real.end.y / 50.0) + 1):
						for p: Vector2 in holy.get(Vector2i(x, y), []):
							prays = prays or Geometry2D.is_point_in_polygon(p, shape)
				out.append([shape, known if absf(known - 5.0) > 0.01 else 0.0, "", prays])
	return out


func _extras() -> Dictionary:
	var out := {"parks": [], "trees": [], "trams": []}
	_each("landcover", 3, func(tags: Dictionary, ring: PackedVector2Array) -> void:
		if tags.get("class", "") in ["grass", "wood"] and ring.size() > 2 and CityMaker._area(ring) > 250.0:
			if Geometry2D.is_polygon_clockwise(ring):
				ring.reverse()
			out["parks"].append(ring))
	_each("tram", 2, func(_tags: Dictionary, line: PackedVector2Array) -> void: out["trams"].append(line))
	return out


## Famous buildings nearby. Mosques come from the map itself.
func _sights() -> Array:
	var out := []
	var n := float(1 << RoadNet.ZOOM)
	for mark in Region.LANDMARKS:
		var world := Vector2((float(mark[2]) + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(float(mark[1])))) / PI) / 2.0) * n
		var at := (world - Vector2(_net.origin)) * _net.tile_size
		if mark[0] != "grandmosque" and _close(at):
			out.append([mark[0], at, float(mark[3]), 0.0])
	return out
