class_name CityWidths
extends CityRoute
## How wide streets are, which is the space between their buildings, and how far each crossing reaches along its arms.


func _read_house(n: int) -> void:
	var ring: PackedVector2Array = _houses[n][0]
	if to_lap(ring[0]) > SEEN + 60.0 + _size(ring):
		return
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		_walls.put(Rect2(a, Vector2.ZERO).expand(b), PackedVector2Array([a, b]))


func _measure(n: int) -> void:
	var c := _chains[n]
	var key: Variant = c.name if c.name != "" else c
	for k in maxi(ceili((c.long - 12.0) / 6.0), 0):
		var s := 6.0 + k * 6.0
		var p := c.at(s - 0.5)
		var side := c.side(s)
		var gap := 0.0
		var most := 0.0
		for m: float in [-1.0, 1.0]:
			var to := p + side * m * 22.0
			var hit := 99.0
			for w: PackedVector2Array in _walls.around(Rect2(p, Vector2.ZERO).expand(to)):
				var at: Variant = Geometry2D.segment_intersects_segment(p, to, w[0], w[1])
				if at != null:
					hit = minf(hit, p.distance_to(at))
			gap += hit
			most = maxf(most, hit)
		if most < 90.0:
			if not _found.has(key):
				_found[key] = []
			_found[key].append(gap / 2.0)


func _set_widths(_n: int) -> void:
	var least: float = place.get("least_row", LEAST_RACE)
	for c in _chains:
		var some: Array = _found.get(c.name if c.name != "" else c, [])
		var row: float = USUAL.get(c.kind, 6.0)
		if some.size() > 3 and not c.kind in ["motorway", "ramp"]:
			some.sort()
			var f := 0.35 * (some.size() - 1)
			row = lerpf(some[int(f)], some[mini(int(f) + 1, some.size() - 1)], f - int(f))
		row = clampf(row, NARROWEST, WIDEST)
		if c.race:
			row = maxf(row, least)
		c.row = _r(row, 0.1)
		c.half = c.row - (LEAST_WALK if row > 8.0 else row * 0.25)
	var by_name := {}
	for r: Array in _route:
		var c: Chain = r[0]
		var key: Variant = c.name + c.kind.replace("deck", "").replace("tunnel", "") if c.name != "" else c
		c.row = by_name.get_or_add(key, c.row)
		c.half = c.row - LEAST_WALK
	# A short piece between two wide ones would be a pinch.
	for i in _route.size():
		var c: Chain = _route[i][0]
		if c.apart:
			# A bridge is as wide as the freeway it's part of.
			var around := [_route[_around(i - 1, _route.size())][0], _route[_after(i, _route.size())][0]].filter(func(o: Chain) -> bool: return o.kind == "motorway")
			c.row = maxf(least, around[0].row) if c.deck and not around.is_empty() else least
			c.half = c.row - LEAST_WALK
		elif c.long < 30.0:
			c.row = maxf(c.row, minf((_route[_around(i - 1, _route.size())][0] as Chain).row, (_route[_after(i, _route.size())][0] as Chain).row))
			c.half = c.row - LEAST_WALK
	for c in _chains:
		c.ribbon = _band(c.line, c.row)


## How far along this arm until it's clear of the crossing's other streets.
func _clear_of(c: Chain, n: int, walls: bool) -> float:
	var others: Array[PackedVector2Array] = []
	for o: Chain in _at[n]:
		if o != c:
			others.append(o.ribbon if walls else _band(o.line, o.half))
	if others.is_empty():
		return 0.0
	var s := 1.0
	while s < c.long:
		var line := _across(c, _arm(c, n, s), c.row if walls else c.half)
		if not others.any(func(o: PackedVector2Array) -> bool: return not Geometry2D.intersect_polyline_with_polygon(line, o).is_empty()):
			break
		s += 1.0
	return minf(s, c.long)


func _set_level(i: int) -> void:
	var c := _chains[i]
	for e in 2:
		var n := c.a if e == 0 else c.b
		var more := LEAN_LEVEL if not c.race and (_at[n] as Array).any(func(o: Chain) -> bool: return o.race) else _level
		c.level[e] = _clear_of(c, n, true) + more if (_at[n] as Array).size() > 1 else 0.0
		c.paint[e] = _clear_of(c, n, false) + 0.4
		if c.apart:
			c.level[e] = 0.0
			c.paint[e] = 0.0


func _find_turns(_n: int) -> void:
	for i in _route.size() - int(_open):
		var j := (i + 1) % _route.size()
		var c: Chain = _route[i][0]
		var o: Chain = _route[j][0]
		var bend := _bend(j)
		var angle: float = bend[2]
		var n := c.b if _route[i][1] else c.a
		if absf(angle) <= deg_to_rad(28.0) or _swings(j):
			continue
		var size := _reach(angle, (c.half + o.half) / 2.0)
		var radius := size.x
		var reach := size.y
		_turns[n] = [i, bend[0], bend[1], angle, radius, reach]
		var e := 1 if _route[i][1] else 0
		c.level[e] = maxf(c.level[e], reach + 2.0)
		e = 0 if _route[j][1] else 1
		o.level[e] = maxf(o.level[e], reach + 2.0)


## A side street only starts its own slope once it's clear of the whole race, or it would float over it.
func _clear_race(i: int) -> void:
	var c := _chains[i]
	if c.race:
		return
	for e in 2:
		var n := c.a if e == 0 else c.b
		var at: Vector2 = _spot[n]
		var close: Array[PackedVector2Array] = []
		for r: Array in _route:
			var o: Chain = r[0]
			if to_lap(at) < 45.0 and Geometry2D.get_closest_point_to_segment(at, o.line[0], o.line[-1]).distance_to(at) < 60.0 + o.long / 4.0:
				close.append(o.ribbon)
				for m in [o.a, o.b]:
					close.append(CityGround._circle(_spot[m], o.row))
		if not close.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(at, p)):
			continue
		var s := c.level[e]
		while s < c.long:
			var line := _across(c, _arm(c, n, s), c.row)
			if not close.any(func(p: PackedVector2Array) -> bool: return not Geometry2D.intersect_polyline_with_polygon(line, p).is_empty()):
				break
			s += 1.0
		c.level[e] = maxf(c.level[e], minf(s + 0.5, c.long))


## Streets that run alongside the race, often on another level, get no wider than the room there is. Without any, they go.
func _fit_beside(_n: int) -> void:
	var races := Squares.new(24.0)
	for r: Array in _route:
		var o: Chain = r[0]
		for i in 0 if o.apart else o.line.size() - 1:
			races.put(Rect2(o.line[i], Vector2.ZERO).expand(o.line[i + 1]).grow(o.row + 14.0), [o.line[i], o.line[i + 1], o.row])
	var kept: Array[Chain] = []
	for c in _chains:
		var room := c.row
		if not c.race:
			var s := c.level.x + 1.0
			while s < c.long - c.level.y - 1.0:
				var p := c.at(s)
				for o: Array in races.at(p):
					room = minf(room, Geometry2D.get_closest_point_to_segment(p, o[0], o[1]).distance_to(p) - o[2] - 0.3)
				s += 3.0
		if room < LEAST_BESIDE:
			continue
		if room < c.row:
			c.row = _r(room, 0.1)
			c.half = c.row - (LEAST_WALK if c.row > 8.0 else c.row * 0.25)
			c.ribbon = _band(c.line, c.row)
		kept.append(c)
	if kept.size() < _chains.size():
		_chains = kept
		_gather()
