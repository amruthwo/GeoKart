class_name MapArt
extends RefCounted
## Turns a map tile into colored triangles, 1024 units across. Safe to use on worker threads.

const SIZE := 1024.0
const LAND := Color(0.96, 0.92, 0.82)
const WATER := Color(0.45, 0.76, 0.93)
const PARK := Color(0.72, 0.87, 0.58)
const BUILDING := Color(0.88, 0.81, 0.7)
const EDGE := Color(0.62, 0.53, 0.5)
const MAIN := Color(1.0, 0.78, 0.36)
const STREET := Color(1.0, 1.0, 0.99)


static func arrays(tile: GeoTile, zoom: int) -> Array:
	var v := PackedVector2Array()
	var c := PackedColorArray()
	for layer: Array in [["landcover", PARK], ["park", PARK], ["water", WATER], ["building", BUILDING]]:
		if layer[0] == "building" and zoom < 14:
			continue
		for f: Array in tile.layers.get(layer[0], []):
			if f[0] != 3 or (layer[0] == "landcover" and not f[1].get("class", "") in ["grass", "wood", "wetland"]):
				continue
			var first := true
			var outward := false
			for ring: PackedVector2Array in f[2]:
				var way := Geometry2D.is_polygon_clockwise(ring)
				if first:
					outward = way
					first = false
				_area(v, c, ring, layer[1] if way == outward else (PARK if layer[0] == "park" else LAND))
	for f: Array in tile.layers.get("boundary", []):
		if f[0] == 2 and int(f[1].get("admin_level", 9)) <= 4 and not f[1].get("maritime", 0):
			for line: PackedVector2Array in f[2]:
				_line(v, c, line, 1.2, Color(0.62, 0.45, 0.65))
	var roads: Array = tile.layers.get("transportation", [])
	for casing: bool in [true, false]:
		for f: Array in roads:
			var kind: String = f[1].get("class", "")
			var wide: float = GeoTile.ROADS[kind]
			var major := wide > 2.5
			if zoom < 12 and not major:
				continue
			wide *= 2.6 if zoom >= 14 else (1.4 if zoom >= 11 else 0.9)
			if casing:
				if zoom >= 11:
					for line: PackedVector2Array in f[2]:
						_line(v, c, line, wide + 1.8, EDGE)
			else:
				for line: PackedVector2Array in f[2]:
					_line(v, c, line, wide, Color(0.93, 0.45, 0.5) if kind == "raceway" else (MAIN if major else STREET))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_COLOR] = c
	return out


static func _area(v: PackedVector2Array, c: PackedColorArray, ring: PackedVector2Array, color: Color) -> void:
	if ring.size() < 3:
		return
	for i in Geometry2D.triangulate_polygon(ring):
		v.append(ring[i] * SIZE / GeoTile.EXTENT)
		c.append(color)


static func _line(v: PackedVector2Array, c: PackedColorArray, line: PackedVector2Array, wide: float, color: Color) -> void:
	for i in line.size() - 1:
		var a := line[i] * SIZE / GeoTile.EXTENT
		var b := line[i + 1] * SIZE / GeoTile.EXTENT
		if a == b:
			continue
		var along := (b - a).normalized() * wide * 0.5
		var side := Vector2(-along.y, along.x)
		a -= along * 0.6
		b += along * 0.6
		for p: Vector2 in [a - side, b - side, b + side, a - side, b + side, a + side]:
			v.append(p)
			c.append(color)
