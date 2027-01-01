class_name CityCourse
extends CityHeights
## The line of the race, and where karts can drive.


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


## Boost pads where the road ahead stays straight the longest: past a corner, never on a crossing, just before a turn or
## under the starting grid.
func _pads() -> Array:
	var want := clampi(roundi(_run[-1] / PAD_EVERY), LEAST_PADS, MOST_PADS)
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
		if ahead <= PAD_AHEAD or behind <= 25.0 or s < (90.0 if _open else 30.0) or s > lap - (200.0 if _open else 110.0) or _course[i][1] - _course[_around(i + 8, n)][1] >= 4.0:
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
