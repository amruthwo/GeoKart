class_name CityLots
extends CityCourse
## Houses where the map knows that people live, shop or work, but not in which buildings. In many suburbs nobody has
## drawn them yet. And what kind of building each one is, which decides how tall it gets and whether it has shops.

## Where towns spread out: wide lots, houses of one or two floors with a garage, and stores as large as a field.
const SPRAWL: Array[String] = ["america", "pacificcoast", "southwest", "mountainwest", "oceania", "hawaii"]
const MOST_LOTS := 1600

enum Is { ANY, HOME, FLATS, STORE, WORKS, HALL }

var _house_at: Squares         ## the map's houses, by place


func _sprawls() -> bool:
	return Region.root(place["region"]) in SPRAWL


## One house per lot along both sides of the streets, as far as the map leaves the land empty.
func _fill_lots(_n: int) -> void:
	_house_at = Squares.new(24.0)
	for h: Array in _houses:
		_house_at.put(_box_of(h[0]).grow(3.0), h[0])
	if _town.is_empty():
		return
	var wide := _sprawls()
	var made := 0
	for c in _chains:
		if c.deck or c.tunnel or c.apart or c.look != CityGround.TOWN:
			continue
		for way: float in [-1.0, 1.0]:
			var s := c.level.x + 8.0
			while s < c.long - c.level.y - 8.0 and made < MOST_LOTS:
				var use := _town_at(c.at(s) + c.side(s) * way * (c.row + 16.0))
				if use == NOTHING or use == TEACHING:
					s += 12.0
					continue
				# Width and depth of the building, and its distance from the sidewalk.
				var size := Vector3(_rng.randf_range(12.0, 16.0), _rng.randf_range(10.0, 12.5), 6.5) if wide else Vector3(_rng.randf_range(8.5, 11.0), _rng.randf_range(8.5, 10.5), 3.5)
				var gap := 6.0 if wide else 4.5
				if use == SELLING:
					size = Vector3(_rng.randf_range(24.0, 42.0), 18.0, 15.0) if wide else Vector3(_rng.randf_range(12.0, 18.0), 12.0, 3.0)
					gap = 16.0 if wide else 6.0
				elif use == WORKING:
					size = Vector3(_rng.randf_range(28.0, 46.0), _rng.randf_range(20.0, 28.0), 11.0)
					gap = 18.0
				var ring := _lot(c, s + size.x / 2.0, way, size)
				if not ring.is_empty():
					_houses.append([ring, 0.0, "", ""])
					_house_at.put(_box_of(ring).grow(3.0), ring)
					made += 1
					s += size.x + gap
				else:
					s += 7.0


## The outline of a building there, or nothing when something is in the way.
func _lot(c: Chain, s: float, way: float, size: Vector3) -> PackedVector2Array:
	if s > c.long - c.level.y:
		return PackedVector2Array()
	var side := c.side(s) * way
	var along := Vector2(-side.y, side.x)
	var mid := c.at(s) + side * (c.row + size.z + size.y / 2.0)
	if to_lap(mid) > SEEN - 10.0 or _town_at(mid) == NOTHING:
		return PackedVector2Array()
	var ring := PackedVector2Array()
	for k: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		ring.append(mid + along * k.x * size.x + side * k.y * size.y)
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	for k in 4:
		for t: float in [0.0, 0.5]:
			var p := ring[k].lerp(ring[(k + 1) % 4], t)
			if _to_streets(p).y < 2.0 or ground.wet(p) or to_lap(p) < c.row:
				return PackedVector2Array()
	var box := _box_of(ring)
	for other: PackedVector2Array in _house_at.around(box):
		if box.intersects(_box_of(other).grow(2.0)) and not Geometry2D.intersect_polygons(ring, other).is_empty():
			return PackedVector2Array()
	for park: PackedVector2Array in _extra.get("parks", []):
		if Geometry2D.is_point_in_polygon(mid, park):
			return PackedVector2Array()
	return ring


static func _box_of(ring: PackedVector2Array) -> Rect2:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	return box


## Whether there's a bit of space all around a house. Those in a row along the street share their walls.
func _alone(ring: PackedVector2Array) -> bool:
	var near := _house_at.around(_box_of(ring).grow(2.0))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		if a.distance_to(b) < 2.0:
			continue
		var out_of := (b - a).normalized().orthogonal() * 1.0
		for p: Vector2 in [(a + b) / 2.0 + out_of, (a + b) / 2.0 - out_of]:
			for other: PackedVector2Array in near:
				if other != ring and Geometry2D.is_point_in_polygon(p, other):
					return false
	return true


## What a building of unknown height is, from where it stands, its size, and the space around it.
func _sort_of(ring: PackedVector2Array) -> Is:
	var use := _town_at(_middle(ring))
	var big := _area(ring)
	var wide := _sprawls()
	if use == WORKING:
		return Is.WORKS if big > 120.0 else Is.ANY
	if use == TEACHING:
		return Is.HALL
	if use == SELLING:
		return Is.STORE if wide or big > 900.0 else Is.ANY
	if big < 330.0 and _alone(ring) and (use == LIVING or wide):
		return Is.HOME
	if wide and big > 1800.0:
		return Is.STORE if use == NOTHING else Is.FLATS
	return Is.FLATS if use == LIVING and wide else Is.ANY


## How tall it gets, in meters.
func _guess_height(sort: Is, big: float) -> float:
	match sort:
		Is.HOME: return 2.8 if big < 50.0 else 3.4 if _rng.randf() < (0.5 if _sprawls() else 0.25) else 6.2
		Is.FLATS: return 3.1 * _rng.randi_range(2, 3)
		Is.STORE: return 5.2 if big < 900.0 else 7.5
		Is.WORKS: return 6.0 if big < 900.0 else 9.0
		Is.HALL: return 4.2 if big < 400.0 or _rng.randf() < 0.5 else 7.6
	return _rng.randi_range(place["floors"][0], place["floors"][1]) * 3.1 if place.has("floors") else _rng.randf_range(8.5, 13.0)


## Where houses stand on wide lots, the land between them is grass, not paving.
func _lay_lawns(_n: int) -> void:
	if not _sprawls() or Region.root(place["region"]) == "southwest":
		return
	# Squares next to each other become one strip, and equal strips one field.
	var rows := {}
	for c: Vector2i in _town:
		if _town[c] in [LIVING, TEACHING]:
			rows.get_or_add(c.y, []).append(c.x)
	if rows.is_empty():
		return
	var open := {}     # strips that may go on in the next row: from and to -> first row
	var keys := rows.keys()
	keys.sort()
	for k in keys.size() + 1:
		var y: int = keys[k] if k < keys.size() else keys[-1] + 2
		var now := {}
		if k < keys.size():
			var xs: Array = rows[y]
			xs.sort()
			var from: int = xs[0]
			for i in xs.size():
				if i + 1 == xs.size() or xs[i + 1] != xs[i] + 1:
					now[Vector2i(from, xs[i] + 1)] = y
					if i + 1 < xs.size():
						from = xs[i + 1]
		for strip: Vector2i in open:
			if now.has(strip) and k > 0 and keys[k - 1] == y - 1:
				now[strip] = open[strip]
			else:
				var low := Vector2(strip.x, open[strip]) * USE_CELL
				var high := Vector2(strip.y, int(keys[k - 1]) + 1) * USE_CELL
				ground.parks.append(PackedVector2Array([low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]))
		open = now
