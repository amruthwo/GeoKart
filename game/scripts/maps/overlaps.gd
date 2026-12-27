class_name Overlaps
extends RefCounted
## Maps often draw a tower and the block it stands on as two buildings, or the same house twice. Walls in exactly
## the same place flicker, so this leaves out buildings nobody can see and pulls the other walls a little apart.

const APART := 0.32     ## meters between walls that were in the same place
const CLOSE := 0.15     ## walls nearer than this flicker
const SQUARE := 40.0


## The buildings to draw. The track's own list stays as it is.
static func tidy(buildings: Array) -> Array:
	var shapes: Array[PackedVector2Array] = []
	var boxes: Array[Rect2] = []
	var squares := {}
	for k in buildings.size():
		var shape := PackedVector2Array()
		var p: Array = buildings[k]["p"]
		for i in range(0, p.size(), 2):
			shape.append(Vector2(p[i], p[i + 1]))
		if Geometry2D.is_polygon_clockwise(shape):
			shape.reverse()
		var box := Rect2(shape[0], Vector2.ZERO)
		for at in shape:
			box = box.expand(at)
		box = box.grow(CLOSE)
		shapes.append(shape)
		boxes.append(box)
		var from := Vector2i((box.position / SQUARE).floor())
		var to := Vector2i((box.end / SQUARE).floor())
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				squares.get_or_add(Vector2i(x, y), []).append(k)
	var gone := {}
	var clashes := {}
	var seen := {}
	for near: Array in squares.values():
		for n in near.size():
			var a: int = near[n]
			for m in range(n + 1, near.size()):
				var b: int = near[m]
				if gone.has(a):
					break
				if gone.has(b) or not boxes[a].intersects(boxes[b]) or seen.has(Vector2i(a, b)):
					continue
				seen[Vector2i(a, b)] = true
				var high_a := _top(buildings[a])
				var high_b := _top(buildings[b])
				if high_b <= high_a + 0.05 and _inside(shapes[b], boxes[b], shapes[a], boxes[a]):
					gone[b] = true
				elif high_a <= high_b + 0.05 and _inside(shapes[a], boxes[a], shapes[b], boxes[b]):
					gone[a] = true
				elif _share_wall(shapes[a], shapes[b], boxes[a].intersection(boxes[b])) or (absf(high_a - high_b) < CLOSE and _overlap(shapes[a], shapes[b])):
					clashes.get_or_add(a, []).append(b)
					clashes.get_or_add(b, []).append(a)
	var out := []
	var steps := {}
	for k in buildings.size():
		if gone.has(k):
			continue
		var step := 0
		if clashes.has(k):
			var used: Array = clashes[k].filter(func(o: int) -> bool: return not gone.has(o)).map(func(o: int) -> int: return steps.get(o, -1))
			while used.has(step):
				step += 1
			steps[k] = step
		out.append(buildings[k] if step == 0 else _shrunk(buildings[k], shapes[k], step * APART))
	return out


static func _top(b: Dictionary) -> float:
	return float(b["y"]) + float(b["h"])


static func _inside(small: PackedVector2Array, small_box: Rect2, big: PackedVector2Array, big_box: Rect2) -> bool:
	if not big_box.grow(CLOSE).encloses(small_box):
		return false
	for grown in Geometry2D.offset_polygon(big, CLOSE, Geometry2D.JOIN_MITER):
		if Geometry2D.clip_polygons(small, grown).is_empty():
			return true
	return false


static func _overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for part in Geometry2D.intersect_polygons(a, b):
		var area := 0.0
		for i in part.size():
			area += part[i].cross(part[(i + 1) % part.size()]) / 2.0
		if absf(area) > 1.0:
			return true
	return false


## Whether two walls lie along each other and face the same way. Neighbors standing back to back are fine.
static func _share_wall(a: PackedVector2Array, b: PackedVector2Array, where: Rect2) -> bool:
	where = where.grow(CLOSE)
	var others := PackedInt32Array()
	for j in b.size():
		if where.intersects(_around(b[j], b[(j + 1) % b.size()])):
			others.append(j)
	for i in a.size():
		var p := a[i]
		var q := a[(i + 1) % a.size()]
		var long := p.distance_to(q)
		if long < 0.5 or not where.intersects(_around(p, q)):
			continue
		var way := (q - p) / long
		for j in others:
			var r := b[j] - p
			var s := b[(j + 1) % b.size()] - p
			if absf(way.cross(r)) > CLOSE or absf(way.cross(s)) > CLOSE:
				continue
			var from := way.dot(r)
			var to := way.dot(s)
			if to > from and minf(to, long) - maxf(from, 0.0) > 0.5:
				return true
	return false


static func _around(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(a, Vector2.ZERO).expand(b).grow(0.05)


static func _shrunk(b: Dictionary, shape: PackedVector2Array, by: float) -> Dictionary:
	var out := b.duplicate()
	out["h"] = float(b["h"]) - by
	var best := PackedVector2Array()
	for part in Geometry2D.offset_polygon(shape, -by, Geometry2D.JOIN_MITER):
		if part.size() > best.size():
			best = part
	if best.size() < 3:
		return out
	var flat := []
	for at in best:
		flat.append(at.x)
		flat.append(at.y)
	out["p"] = flat
	return out
