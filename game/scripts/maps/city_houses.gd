class_name CityHouses
extends CityLots
## Houses and landmarks. They stand back from the streets.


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
	var sort := Is.ANY
	if tall <= 0.0:
		sort = _sort_of(ring)
		tall = _guess_height(sort, _area(ring))
		if _in_country(_middle(ring)):
			tall = 3.1 if _area(ring) < 60.0 else minf(tall, 3.1 * _rng.randi_range(1, 2))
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
	# "q" has no shops, "w" has a flat roof, "r" a pitched one even where those are rare.
	if sort in [Is.HOME, Is.FLATS, Is.WORKS, Is.HALL] or tall < 8.0 and h[1] > 0.0 and _town_at(_middle(ring)) == LIVING and _area(ring) < 330.0:
		b["q"] = 1
	if sort == Is.HOME and _sprawls() and Region.root(place["region"]) != "southwest":
		b["r"] = 1
	if sort in [Is.STORE, Is.WORKS, Is.HALL]:
		b["w"] = 1
	if d < SEEN and gap < (28.0 if sort == Is.STORE else 20.0):
		b["n"] = 1
		_kept.append(best)
		_kept_near.put(out_box.grow(2.0), _kept.size() - 1)
	_solid.put(out_box.grow(4.0), best)
	_buildings.append(b)
