class_name CityHeights
extends CityWidths
## The land, and how high streets are: slopes, bridges, banked bends and water.


## The land's height on an even grid, because asking for it point by point is slow.
func _frame_land(_n: int) -> void:
	var box := Rect2(_lap[0], Vector2.ZERO)
	for p in _lap:
		box = box.expand(p)
	box = box.grow(900.0)
	ground.land_from = box.position
	ground.land_cell = 10.0
	ground.land_cols = ceili(box.size.x / 10.0) + 1
	_land_rows = ceili(box.size.y / 10.0) + 1


func _keep_land(y: int) -> void:
	for x in ground.land_cols:
		ground.land.append(_land.call(ground.land_from + Vector2(x, y) * 10.0))


## Gives those summits back.
func _raise_peaks(_n: int) -> void:
	for l: Array in place.get("sights", []):
		if not PEAKS.has(l[0]):
			continue
		var at: Vector2 = l[1]
		var reach: float = PEAKS[l[0]]
		var top := -INF
		for turn in [0, 1]:
			for y in _land_rows:
				for x in ground.land_cols:
					var d := (ground.land_from + Vector2(x, y) * ground.land_cell).distance_to(at)
					var i := y * ground.land_cols + x
					if turn == 0 and d < reach:
						top = maxf(top, ground.land[i])
					elif turn == 1 and d < reach * 2.0:
						ground.land[i] = maxf(ground.land[i], top - maxf(d - 16.0, 0.0) * 1.1)


## In much of the world, heights were measured from above, roofs and all: downtown looks like a hill. Where the land bulges
## above everything within 300 m, it goes down: by up to their height among towers, by little among low houses.
func _drop_towers(_n: int) -> void:
	if place.get("bare_land", false) or not _sloping:
		return
	const STEP := 4       # land cells in one square of 40 m
	const AROUND := 7     # squares
	var cols := ceili(float(ground.land_cols) / STEP)
	var rows := ceili(float(_land_rows) / STEP)
	var tall := PackedFloat32Array()     # the land
	var roofs := PackedFloat32Array()    # how tall its buildings are, times how much of it they cover
	var covered := PackedFloat32Array()
	tall.resize(cols * rows)
	roofs.resize(cols * rows)
	covered.resize(cols * rows)
	for y in rows:
		for x in cols:
			var sum := 0.0
			var many := 0
			for v in range(y * STEP, mini(y * STEP + STEP, _land_rows)):
				for u in range(x * STEP, mini(x * STEP + STEP, ground.land_cols)):
					sum += ground.land[v * ground.land_cols + u]
					many += 1
			tall[y * cols + x] = sum / many
	for h: Array in _houses:
		var at := ((_middle(h[0]) - ground.land_from) / (10.0 * STEP)).floor()
		if at.x >= 0 and at.y >= 0 and at.x < cols and at.y < rows:
			var share := minf(_area(h[0]) / (100.0 * STEP * STEP), 1.0)
			roofs[int(at.y) * cols + int(at.x)] += share * maxf(h[1], 6.0)
			covered[int(at.y) * cols + int(at.x)] += share
	var soften := func(v: PackedFloat32Array) -> float: return (v[0] + 2.0 * v[1] + v[2]) / 4.0
	for turn in 3:
		roofs = _over(roofs, cols, 1, soften)
		covered = _over(covered, cols, 1, soften)
	var low := _over(tall, cols, AROUND, func(v: PackedFloat32Array) -> float: return Array(v).min())
	low = _over(low, cols, AROUND, func(v: PackedFloat32Array) -> float: return Array(v).max())
	var cut := PackedFloat32Array()
	for i in tall.size():
		var high := roofs[i] / maxf(covered[i], 0.01)
		cut.append((tall[i] - low[i]) * 0.85 if place.get("flat", false) else clampf(tall[i] - low[i], 0.0, high * lerpf(0.3, 1.0, smoothstep(12.0, 45.0, high)) * smoothstep(0.03, 0.15, covered[i])))
	cut = _over(cut, cols, 1, soften)
	_lower_land(cut, cols, STEP)
	# What still stands out as a small dome goes even where the map doesn't know how tall the buildings are.
	for i in tall.size():
		tall[i] -= cut[i]
	cut = _domes(tall, cols)
	for i in cut.size():
		cut[i] = maxf(cut[i] - 1.0, 0.0)
	_lower_land(cut, cols, STEP)


## Takes a height for each square away from the land, smoothly from one to the next.
func _lower_land(cut: PackedFloat32Array, cols: int, step: int) -> void:
	var rows := cut.size() / cols
	for y in _land_rows:
		for x in ground.land_cols:
			var f := Vector2((x + 0.5) / step - 0.5, (y + 0.5) / step - 0.5).clamp(Vector2.ZERO, Vector2(cols - 1.001, rows - 1.001))
			var i := int(f.y) * cols + int(f.x)
			var u := f.x - int(f.x)
			ground.land[y * ground.land_cols + x] -= lerpf(lerpf(cut[i], cut[i + 1], u), lerpf(cut[i + cols], cut[i + cols + 1], u), f.y - int(f.y))


## How far each square rises above all that's around it, if it's part of a bulge less than 400 m wide in every direction.
## Real hills are wider, and ridges go on in one direction. Tall blocks and groves of trees don't.
static func _domes(tall: PackedFloat32Array, cols: int) -> PackedFloat32Array:
	var rows := tall.size() / cols
	var base := PackedFloat32Array()
	base.resize(tall.size())
	base.fill(-INF)
	for way: Vector3i in [Vector3i(1, 0, 5), Vector3i(0, 1, 5), Vector3i(1, 1, 3), Vector3i(1, -1, 3)]:
		# The lowest along a line, then the highest of those: what's left is at least as long as the line.
		var line := tall
		for turn in 2:
			var next := PackedFloat32Array()
			next.resize(line.size())
			for y in rows:
				for x in cols:
					var best := line[y * cols + x]
					for k in range(-way.z, way.z + 1):
						var v := line[clampi(y + way.y * k, 0, rows - 1) * cols + clampi(x + way.x * k, 0, cols - 1)]
						best = maxf(best, v) if turn else minf(best, v)
					next[y * cols + x] = best
			line = next
		for i in base.size():
			base[i] = maxf(base[i], line[i])
	# On a mountainside it's a real summit, however pointed: bulges stand on fairly level ground.
	var low := _over(base, cols, 4, func(v: PackedFloat32Array) -> float: return Array(v).min())
	var high := _over(base, cols, 4, func(v: PackedFloat32Array) -> float: return Array(v).max())
	var out := PackedFloat32Array()
	for i in tall.size():
		out.append((tall[i] - base[i]) * (1.0 - smoothstep(25.0, 50.0, high[i] - low[i])))
	return out


## Every number of a grid from the ones up to "reach" beside it, first along rows, then along columns.
static func _over(grid: PackedFloat32Array, cols: int, reach: int, make: Callable) -> PackedFloat32Array:
	var rows := grid.size() / cols
	for down: bool in [false, true]:
		var out := PackedFloat32Array()
		for y in rows:
			for x in cols:
				var some := PackedFloat32Array()
				for k in range(-reach, reach + 1):
					some.append(grid[clampi(y + k, 0, rows - 1) * cols + x] if down else grid[y * cols + clampi(x + k, 0, cols - 1)])
				out.append(make.call(some))
		grid = out
	return grid


func _set_heights(_n: int) -> void:
	var parent := {}
	for n: int in _at:
		parent[n] = n
	var find := func(n: int) -> int:
		while parent[n] != n:
			n = parent[n]
		return n
	for c in _chains:
		if c.level.x + c.level.y > c.long - 12.0:
			c.level = Vector2(c.long, c.long) / 2.0
			parent[find.call(c.a)] = find.call(c.b)
	var groups := {}
	for n: int in _at:
		var g: int = find.call(n)
		if not groups.has(g):
			groups[g] = []
		groups[g].append(n)
	for g: Array in groups.values():
		var sum := 0.0
		for n: int in g:
			sum += ground.land_at(_spot[n])
		for n: int in g:
			_tall[n] = sum / g.size()
	var held := {}
	if _sloping:
		held = _lean_race()
		# Crossings the race goes over without being linked to them are at its height, too.
		for n: int in _at:
			var p: Vector2 = _spot[n]
			if held.has(n) or to_lap(p) > 20.0:
				continue
			var best := INF
			for r: Array in _route:
				var c: Chain = r[0]
				if c.apart:
					continue
				var s := c.project(p)
				var far := c.at(s).distance_to(p) - c.row
				if far < minf(best, 1.0):
					best = far
					_tall[n] = c.lean[clampi(roundi(s / c.long * (c.lean.size() - 1)), 0, c.lean.size() - 1)]
			if best < INF:
				held[n] = true
		for g: Array in groups.values():
			var near: Array = g.filter(func(n: int) -> bool: return held.has(n))
			if near.is_empty():
				continue
			var sum := 0.0
			for n: int in near:
				sum += _tall[n]
			for n: int in g:
				if not held.has(n):
					_tall[n] = sum / near.size()
	# Level crossings leave less room for the slopes between them. Where that makes one too steep, its ends move closer.
	for turn in 400:
		var calm := true
		for c in _chains:
			var run := c.long - c.level.x - c.level.y
			if run <= 0.5 or not c.lean.is_empty():
				continue
			var most := (run - minf(FOOT, run / 3.0)) * (_steep if c.race else SIDE_STEEP)
			var gap: float = _tall[c.b] - _tall[c.a]
			if absf(gap) <= most + 0.05:
				continue
			var one: Array = groups[find.call(c.a)]
			var two: Array = groups[find.call(c.b)]
			var stuck_one := one.any(func(n: int) -> bool: return held.has(n))
			var stuck_two := two.any(func(n: int) -> bool: return held.has(n))
			if stuck_one and stuck_two:
				continue
			calm = false
			var move := (absf(gap) - most) * 0.4 * signf(gap) * (2.0 if stuck_one or stuck_two else 1.0)
			if not stuck_one:
				for n: int in one:
					_tall[n] += move
			if not stuck_two:
				for n: int in two:
					_tall[n] -= move
		if calm:
			break


## One smooth line over the real land for the whole lap, level only where the race turns.
func _lean_race() -> Dictionary:
	var begins := PackedFloat64Array([0.0])
	for r: Array in _route:
		begins.append(begins[-1] + (r[0] as Chain).long)
	var lap := begins[-1]
	var count := int(lap)
	var gap := lap / count
	var land := PackedFloat64Array()
	var still := PackedByteArray()
	var i := 0
	for k in count:
		var d := k * gap
		while i < _route.size() - 1 and begins[i + 1] <= d:
			i += 1
		var c: Chain = _route[i][0]
		var s := d - begins[i]
		land.append(ground.land_at(c.at(s if _route[i][1] else c.long - s)))
		still.append(0)
	# Tunnels go straight from one mouth to the other, whatever is above.
	for k in _route.size():
		if (_route[k][0] as Chain).tunnel and (_open and k == 0 or not (_route[k - 1][0] as Chain).tunnel):
			var m := k
			while not (_open and m == _route.size() - 1) and (_route[(m + 1) % _route.size()][0] as Chain).tunnel:
				m += 1
			var first := floori(begins[k] / gap) - 2
			var last := ceili((begins[m % _route.size() + 1] + (lap if m >= _route.size() else 0.0)) / gap) + 2
			var one := land[_around(first, count)]
			var two := land[_around(last, count)]
			for d in range(first, last + 1):
				land[_around(d, count)] = lerpf(one, two, float(d - first) / (last - first))
	# So do bridges, and where something passes below them, they rise to make room, with ramps on both sides.
	for k in _route.size():
		if (_route[k][0] as Chain).deck and (_open and k == 0 or not (_route[k - 1][0] as Chain).deck):
			var m := k
			while m - k < _route.size() - 1 and not (_open and m == _route.size() - 1) and (_route[(m + 1) % _route.size()][0] as Chain).deck:
				m += 1
			var first := floori(begins[k] / gap)
			var last := ceili((begins[m % _route.size() + 1] + (lap if m >= _route.size() else 0.0)) / gap)
			# At its ends the measured land may already drop into what it crosses.
			var one := -INF
			var two := -INF
			for d in range(0, 21, 4):
				one = maxf(one, land[_around(first - d, count)])
				two = maxf(two, land[_around(last + d, count)])
			for d in range(first - 20, last + 21):
				var y := lerpf(one, two, clampf(float(d - first) / maxi(last - first, 1), 0.0, 1.0))
				# A long one runs over land that isn't level: never into it.
				land[_around(d, count)] = maxf(y, land[_around(d, count)] + 1.5 if d > first + 25 and d < last - 25 else y) if d >= first and d <= last else maxf(land[_around(d, count)], y - 0.1 * (first - d if d < first else d - last))
	for at: Array in _below_decks(begins, gap):
		for d in range(-110, 111):
			var j: int = at[0] + d
			if not _open or j >= 0 and j < count:
				land[_around(j, count)] = maxf(land[_around(j, count)], at[1] - 0.085 * maxf(absf(d * gap) - 16.0, 0.0))
	# No street is this steep: the heights are wrong there. Bumps lose what sticks out.
	for turn in 2:
		for k in count:
			land[k] = minf(land[k], land[_around(k - 1, count)] + STEEPEST * gap)
		for k in range(count - 1, -1, -1):
			land[k] = minf(land[k], land[_after(k, count)] + STEEPEST * gap)
	# Country roads follow the hillside gently. What was measured there also holds the slopes above and below them.
	var rural := PackedByteArray()
	var spots := PackedVector2Array()
	i = 0
	for k in count:
		while i < _route.size() - 1 and begins[i + 1] <= k * gap:
			i += 1
		var c: Chain = _route[i][0]
		var s := k * gap - begins[i]
		spots.append(c.at(s if _route[i][1] else c.long - s))
		rural.append(int(not c.apart and _in_country(spots[-1])))
	# So do roads along a steep hillside in town: what's measured there is partly the slope above or the drop below.
	# A street straight up a hill has level ground on both sides, and stays as steep as it is.
	var aside := PackedByteArray()
	aside.resize(count)
	for k in count:
		var ahead := (spots[_around(k + 4, count)] - spots[_around(k - 4, count)]).normalized()
		var right := Vector2(-ahead.y, ahead.x) * ASIDE
		if absf(ground.land_at(spots[k] + right) - ground.land_at(spots[k] - right)) > HILLSIDE * 2.0 * ASIDE:
			for m in range(-20, 21):
				if not _open or k + m >= 0 and k + m < count:
					aside[_around(k + m, count)] = 1
	i = 0
	for k in count:
		while i < _route.size() - 1 and begins[i + 1] <= k * gap:
			i += 1
		if aside[k] and not (_route[i][0] as Chain).apart:
			rural[k] = 1
	if rural.has(1):
		# Hairpins are almost level, and the straights between them climb: the inside of the turn is so much shorter
		# that it would be a wall otherwise.
		var steepest := PackedFloat32Array()
		for k in count:
			var bend := absf((spots[k] - spots[_around(k - 6, count)]).angle_to(spots[_around(k + 6, count)] - spots[k]))
			steepest.append((lerpf(GENTLE, HAIRPIN_STEEP, smoothstep(0.17, 0.3, bend)) if rural[k] else STEEPEST) * gap)
		var high := land.duplicate()
		var low := land.duplicate()
		for turn in 2:
			for k in count:
				var most := steepest[k]
				low[k] = minf(low[k], low[_around(k - 1, count)] + most)
				high[k] = maxf(high[k], high[_around(k - 1, count)] - most)
			for k in range(count - 1, -1, -1):
				var most := steepest[k]
				low[k] = minf(low[k], low[_after(k, count)] + most)
				high[k] = maxf(high[k], high[_after(k, count)] - most)
		for k in count:
			if rural[k]:
				land[k] = (low[k] + high[k]) / 2.0
	# Corners are level all the way, however short the blocks beside them are.
	for k in _route.size():
		if _turns.has(_start_of(k)):
			var reach: float = _turns[_start_of(k)][5] + 2.0
			for m in range(ceili((begins[k] - reach) / gap), floori((begins[k] + reach) / gap) + 1):
				still[_around(m, count)] = 1
	var calm := _settle(land, still, _open)
	# Level corners squeeze the climbs between them. Where one gets too steep, the land around it evens out.
	for turn in 12:
		var steep := PackedByteArray()
		steep.resize(count)
		var found := false
		for k in count:
			if absf(calm[_around(k + 10, count)] - calm[k]) > STEEPEST_RACE * 10.0 * gap:
				found = true
				for m in range(-50, 61):
					steep[_around(k + m, count)] = 1
		if not found:
			break
		var sums := PackedFloat64Array([0.0])
		for k in count + 81:
			sums.append(sums[-1] + land[_around(k - 40, count)])
		for k in count:
			if steep[k]:
				land[k] = (sums[k + 81] - sums[k]) / 81.0
		calm = _settle(land, still, _open)
	var held := {}
	for k in _route.size():
		var c: Chain = _route[k][0]
		var many := maxi(int(c.long / 2.0), 2)
		for m in many + 1:
			var s := c.long * m / many
			var f := (begins[k] + (s if _route[k][1] else c.long - s)) / gap
			c.lean.append(lerpf(calm[_around(int(f), count)], calm[_around(int(f) + 1, count)], f - int(f)))
		_tall[c.a] = c.lean[0]
		_tall[c.b] = c.lean[-1]
		held[c.a] = true
		held[c.b] = true
	return held


## Where other streets pass under the race's bridges, and how high the race must be there.
func _below_decks(begins: PackedFloat64Array, gap: float) -> Array:
	var out_p := []
	for k in _route.size():
		var c: Chain = _route[k][0]
		if not c.deck:
			continue
		for o in _chains:
			if o == c or o.apart:
				continue
			# A street that leads onto the bridge can still come back under it further on, as loop ramps do.
			var ends := [c.a, c.b].filter(func(n: int) -> bool: return n == o.a or n == o.b)
			for i in c.line.size() - 1:
				for j in o.line.size() - 1:
					var hit: Variant = Geometry2D.segment_intersects_segment(c.line[i], c.line[i + 1], o.line[j], o.line[j + 1])
					if hit != null and ends.all(func(n: int) -> bool: return (_spot[n] as Vector2).distance_to(hit) > 20.0):
						var s := c.runs[i] + c.line[i].distance_to(hit)
						out_p.append([int((begins[k] + (s if _route[k][1] else c.long - s)) / gap), ground.land_at(hit) + ROOM_BELOW])
	return out_p


## Bridges that cross over the race: high enough where they do, with ramps down to the land.
func _raise_overs() -> void:
	for o: Array in place.get("overs", []):
		var line: PackedVector2Array = o[0]
		var s := Chain.new()
		s.set_line(line)
		s.half = 5.4
		s.row = 6.0
		s.deck = true
		var many := maxi(int(s.long / 2.0), 4)
		var step := s.long / many
		var land := PackedFloat32Array()
		var need := PackedFloat32Array()
		var race := PackedFloat32Array()      # its height below, where it passes
		for k in many + 1:
			var p := s.at(k * step)
			land.append(ground.land_at(p))
			race.append(-INF)
			for r: Array in _route:
				var c: Chain = r[0]
				if c.tunnel:
					continue
				var q := c.project(p)
				if c.at(q).distance_to(p) < c.row + s.row + 1.0:
					race[k] = maxf(race[k], c.rise(q))
			need.append(race[k] + ROOM_BELOW)
		# An end that lies on the race, where a ramp joins it, goes.
		var from := 0
		var to := many
		while from < many and race[from] > -INF:
			from += 1
		while to > 0 and race[to] > -INF:
			to -= 1
		if to - from < 12:
			continue
		var tall := PackedFloat32Array()
		var over := false
		for k in many + 1:
			var y := land[k]
			for j in range(from, to + 1):
				if race[j] > -INF:
					over = true
					y = maxf(y, need[j] - 0.09 * absf(k - j) * step)
			tall.append(y)
		if not over:
			continue
		# Rounded off, but never lower over the race. What was taken off above doesn't count, or it would lift the end.
		for turn in 6:
			var soft := tall.duplicate()
			for k in range(from + 1, to):
				soft[k] = maxf((tall[k - 1] + 2.0 * tall[k] + tall[k + 1]) / 4.0, need[k])
			tall = soft
		while from < to and race[from] == -INF and tall[from + 1] - land[from + 1] < 0.4:
			from += 1
		while to > from and race[to] == -INF and tall[to - 1] - land[to - 1] < 0.4:
			to -= 1
		if to - from < 12:
			continue
		# A stub that breaks off up in the air, right beside the race, looks worse than nothing.
		var stub := false
		for e: Array in [[from, 1], [to, -1]]:
			# It may have been cut off where it ran along the race, so how near its end is counts, too.
			stub = stub or tall[e[0]] - land[e[0]] > 2.0 and to_lap(s.at(e[0] * step)) < 60.0
			if tall[e[0]] - land[e[0]] > 1.2:
				for k in 13:
					stub = stub or race[clampi(e[0] + k * e[1], 0, many)] > -INF
		if stub:
			continue
		var bit := PackedVector2Array()
		for k in range(from, to + 1):
			bit.append(s.at(k * step))
		s.set_line(bit)
		s.tall = tall.slice(from, to + 1)
		s.stops = PackedFloat32Array()
		for k in range(0, to - from + 1, 2):
			s.stops.append(s.long * k / (to - from))
		s.ribbon = _band(s.line, s.row)
		_overs.append(s)
	ground.streets.append_array(_overs)


## Takes away what would stick out of a bridge above it.
func _clear_decks() -> void:
	var near := Squares.new(24.0)
	for c in _decks():
		for i in c.line.size() - 1:
			near.put(Rect2(c.line[i], Vector2.ZERO).expand(c.line[i + 1]).grow(c.row + 2.0), [c, i])
	if near.held.is_empty():
		return
	var free := func(p: Vector2, y: float, tall: float) -> bool:
		for n: Array in near.at(p):
			var c: Chain = n[0]
			var i: int = n[1]
			var q := Geometry2D.get_closest_point_to_segment(p, c.line[i], c.line[i + 1])
			if q.distance_to(p) < c.row + 1.5:
				var above := c.rise(c.runs[i] + q.distance_to(c.line[i]))
				if above > y + 0.5 and above - 1.3 < y + tall:
					return false
		return true
	_trees = _trees.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[2], 8.0))
	_lamps = _lamps.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[4], 8.5))
	_props = _props.filter(func(t: Array) -> bool: return free.call(Vector2(t[1], t[2]), t[4], 4.0))
	_parked = _parked.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[4], 2.2))
	_crowds = _crowds.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[4], 2.4))
	_signals = _signals.filter(func(t: Array) -> bool: return free.call(Vector2(t[0], t[1]), t[6] if t.size() > 6 else ground.ground(Vector2(t[0], t[1])), 7.0))


## The smoothest line that stays close to the land and is level where it must be: a beam laid over it.
## Goes round the lap, so it's solved with some of the lap repeated at both ends.
static func _settle(land: PackedFloat64Array, still: PackedByteArray, open := false) -> PackedFloat64Array:
	const STIFF := 50625.0
	const FLAT := 1.0e7
	var lap := land.size()
	var more := mini(300, lap)
	var n := lap + 2 * more
	var d0 := PackedFloat64Array()
	var d1 := PackedFloat64Array()
	var d2 := PackedFloat64Array()
	var y := PackedFloat64Array()
	for a: PackedFloat64Array in [d0, d1, d2, y]:
		a.resize(n)
	for i in n:
		y[i] = land[clampi(i - more, 0, lap - 1) if open else posmod(i - more, lap)]
		d0[i] += 1.0
		if i < n - 1 and still[clampi(i - more, 0, lap - 1) if open else posmod(i - more, lap)]:
			d0[i] += FLAT
			d0[i + 1] += FLAT
			d1[i] -= FLAT
		if i < n - 2:
			d0[i] += STIFF
			d0[i + 1] += 4.0 * STIFF
			d0[i + 2] += STIFF
			d1[i] -= 2.0 * STIFF
			d1[i + 1] -= 2.0 * STIFF
			d2[i] += STIFF
	# A symmetric matrix with two bands beside its middle: L D L', then back.
	var l1 := PackedFloat64Array()
	var l2 := PackedFloat64Array()
	l1.resize(n)
	l2.resize(n)
	for i in n:
		if i >= 1:
			d0[i] -= l1[i - 1] * l1[i - 1] * d0[i - 1]
			y[i] -= l1[i - 1] * y[i - 1]
		if i >= 2:
			d0[i] -= l2[i - 2] * l2[i - 2] * d0[i - 2]
			y[i] -= l2[i - 2] * y[i - 2]
		if i < n - 1:
			l1[i] = (d1[i] - (l1[i - 1] * l2[i - 1] * d0[i - 1] if i >= 1 else 0.0)) / d0[i]
		if i < n - 2:
			l2[i] = d2[i] / d0[i]
	for i in range(n - 1, -1, -1):
		y[i] /= d0[i]
		if i < n - 1:
			y[i] -= l1[i] * y[i + 1]
		if i < n - 2:
			y[i] -= l2[i] * y[i + 2]
	return y.slice(more, more + lap)


## How long the bends are at both ends of a slope.
func _softness(c: Chain) -> Vector2:
	var run := c.long - c.level.x - c.level.y
	var top := minf(CREST, run / 3.0)
	var foot := minf(FOOT, run / 3.0)
	return Vector2(foot, top) if _tall[c.b] >= _tall[c.a] else Vector2(top, foot)


func _plain_rise(c: Chain, s: float) -> float:
	var a := c.level.x
	var b := c.long - c.level.y
	var ha: float = _tall[c.a]
	var hb: float = _tall[c.b]
	var run := b - a
	if _sloping and run <= 0.5:
		return lerpf(ha, hb, clampf(s / c.long, 0.0, 1.0))
	if run <= 0.5 or s <= a:
		return ha if s <= a else hb
	if s >= b:
		return hb
	var soft := _softness(c)
	var d := s - a
	var pace := 1.0 / (run - (soft.x + soft.y) / 2.0)
	var t := pace * (d - soft.x / 2.0)
	if d < soft.x:
		t = pace * d * d / (2.0 * soft.x)
	elif d > run - soft.y:
		t = 1.0 - pace * (run - d) * (run - d) / (2.0 * soft.y)
	return lerpf(ha, hb, t)


## A long street can go over a hill between its crossings, such as where only stairs cross it.
func _find_hill(i: int) -> void:
	var c := _chains[i]
	var a := c.level.x
	var b := c.long - c.level.y
	if c.lean.is_empty() and b - a >= 60.0:
		var n := int((b - a) / 2.0) + 1
		var most := (_steep if c.race else SIDE_STEEP) * 0.95
		var want := PackedFloat64Array()
		var worst := 0.0
		for k in n:
			var s := lerpf(a, b, float(k) / (n - 1))
			var real := ground.land_at(c.at(s))
			worst = maxf(worst, absf(real - _plain_rise(c, s)))
			var up := minf(_tall[c.a] + most * (s - a), _tall[c.b] + most * (b - s))
			var down := maxf(_tall[c.a] - most * (s - a), _tall[c.b] - most * (b - s))
			want.append(clampf(real, down, maxf(up, down)))
		if worst >= 2.5:
			var off := PackedFloat64Array()
			for k in range(-(n - 1), 2 * n - 1):
				var m := -k if k < 0 else 2 * (n - 1) - k if k > n - 1 else k
				off.append((want[m] - lerpf(want[0], want[-1], float(m) / (n - 1))) * (1.0 if m == k else -1.0))
			off = _blur(off, 2.5)
			for k in n:
				c.hill.append(lerpf(want[0], want[-1], float(k) / (n - 1)) + off[k + n - 1])
	var many := maxi(ceili(c.long), 1)
	for k in many + 1:
		c.tall.append(_r(_rise(c, c.long * k / many)))
	c.stops = _stops(c)


static func _pick(v: PackedFloat32Array, f: float) -> float:
	f = clampf(f, 0.0, 1.0) * (v.size() - 1)
	var i := mini(int(f), v.size() - 2)
	return lerpf(v[i], v[i + 1], f - i)


func _rise(c: Chain, s: float) -> float:
	if not c.lean.is_empty():
		return _pick(c.lean, s / c.long)
	var a := c.level.x
	var b := c.long - c.level.y
	if not c.hill.is_empty() and s > a and s < b:
		return _pick(c.hill, (s - a) / (b - a))
	return _plain_rise(c, s)


## Streets that leave the race at a sharp angle run beside it for a while. Until they part they climb and drop together,
## or one would hang over the other.
func _follow_race(_n: int) -> void:
	if not _sloping:
		return
	const PARTED := 16.0     # this far apart, a street is on its own
	var races := Squares.new(24.0)
	for r: Array in _route:
		var o: Chain = r[0]
		for i in 0 if o.apart else o.line.size() - 1:
			races.put(Rect2(o.line[i], Vector2.ZERO).expand(o.line[i + 1]).grow(o.row + 15.0 + PARTED), [o, i])
	# How much a spot belongs to the race, from 1 to 0, and the race's height there.
	var pull := func(p: Vector2, row: float) -> Vector2:
		var best := INF
		var y := 0.0
		for s: Array in races.at(p):
			var o: Chain = s[0]
			var i: int = s[1]
			var q := Geometry2D.get_closest_point_to_segment(p, o.line[i], o.line[i + 1])
			var d := q.distance_to(p) - o.row
			if d < best:
				best = d
				y = o.rise(o.runs[i] + q.distance_to(o.line[i]))
		return Vector2(1.0 - smoothstep(0.0, PARTED, best - row), y) if best < INF else Vector2.ZERO
	var on := {}         # how much each crossing belongs to the race
	var moved := {}      # how far it moves up or down
	var queue := []
	for r: Array in _route:
		for n: int in [r[0].a, r[0].b]:
			if not on.has(n):
				on[n] = 1.0
				moved[n] = 0.0
				queue.append(n)
	var walks := {}
	while not queue.is_empty():
		var n: int = queue.pop_front()
		for c: Chain in _at[n]:
			if c.race:
				continue
			var many := c.tall.size() - 1
			var left: float = on[n]
			var walk := PackedFloat32Array()
			walk.resize(many + 1)
			for k in many + 1:
				var i := k if c.a == n else many - k
				var here: Vector2 = pull.call(c.at(c.long * i / many), c.row)
				# At the crossing itself they still lie on top of each other.
				left = minf(left, here.x)
				walk[i] = left
				if left <= 0.0:
					break
			if not walks.has(c):
				walks[c] = walk
			else:
				for i in many + 1:
					walks[c][i] = maxf(walks[c][i], walk[i])
			var far := c.other(n)
			if left > on.get(far, 0.0) + 0.001:
				var to: Vector2 = pull.call(_spot[far], c.row)
				on[far] = left
				moved[far] = left * (to.y - (c.tall[-1] if c.a == n else c.tall[0]))
				queue.append(far)
	# Crossings just out of its reach come along part of the way, or a short street would make up the whole difference.
	const FADE := 80.0
	var asked := moved.duplicate()
	for turn in 6:
		var calm := true
		for c in _chains:
			if c.race or c.long >= FADE:
				continue
			for n: int in [c.a, c.b]:
				var far := c.other(n)
				var free: float = 1.0 - maxf(on.get(far, 0.0), pull.call(_spot[far], c.row).x)
				var want: float = asked.get(far, 0.0) + free * moved.get(n, 0.0) * (1.0 - c.long / FADE)
				if absf(want) > absf(moved.get(far, 0.0)) + 0.02:
					moved[far] = want
					calm = false
		if calm:
			break
	for c: Chain in _chains:
		if c.race or not (moved.has(c.a) or moved.has(c.b)):
			continue
		var many := c.tall.size() - 1
		var off := PackedFloat32Array()
		for i in many + 1:
			var w: float = walks[c][i] if walks.has(c) else 0.0
			off.append(w * (pull.call(c.at(c.long * i / many), c.row).y - c.tall[i]) if w > 0.0 else 0.0)
		# Both ends meet the other streets there.
		var gap := Vector2(moved.get(c.a, 0.0) - off[0], moved.get(c.b, 0.0) - off[-1])
		var ease := minf(c.long, 40.0)
		var bends := PackedFloat32Array()
		for i in many + 1:
			var s := c.long * i / many
			var add := off[i] + gap.x * maxf(1.0 - s / ease, 0.0) + gap.y * maxf(1.0 - (c.long - s) / ease, 0.0)
			if c.long < FADE:
				# A short street would spring back to its old height between two ends that moved.
				var even := lerpf(moved.get(c.a, 0.0), moved.get(c.b, 0.0), s / c.long)
				var beside: float = smoothstep(0.6, 1.0, walks[c][i]) if walks.has(c) else 0.0
				add = lerpf(minf(add, even) if even < 0.0 else maxf(add, even), add, beside)
			c.tall[i] = _r(c.tall[i] + add)
			if absf(add) > 0.03 and i % 3 == 0:
				bends.append(s)
		if not bends.is_empty():
			bends.append_array(c.stops)
			bends.sort()
			c.stops = PackedFloat32Array()
			for s in bends:
				if c.stops.is_empty() or s - c.stops[-1] > 0.05:
					c.stops.append(_r(s))
			c.stops[-1] = c.long


## Two side streets close together at different heights would lie over each other. The one that leads to the race stays,
## the other gets as narrow as the room beside it. If that's less than half of it, it goes.
func _part_stacked(_n: int) -> void:
	var sides: Array[Chain] = _chains.filter(func(c: Chain) -> bool: return not c.race)
	var joined := {}
	for r: Array in _route:
		joined[r[0].a] = true
		joined[r[0].b] = true
	var rank := func(c: Chain) -> float: return c.long + (10000.0 if joined.has(c.a) or joined.has(c.b) else 0.0)
	sides.sort_custom(func(c: Chain, d: Chain) -> bool: return rank.call(c) > rank.call(d))
	var there := Squares.new(24.0)
	var gone := {}
	for c in sides:
		var room := c.row
		var s := 1.0
		while s < c.long - 1.0:
			var p := c.at(s)
			var end := s < c.level.x + 1.0 or s > c.long - c.level.y - 1.0
			for other: Array in there.at(p):
				var o: Chain = other[0]
				var i: int = other[1]
				# Streets that meet there lie over each other at their ends.
				if end and (o.a == c.a or o.b == c.a or o.a == c.b or o.b == c.b):
					continue
				var q := Geometry2D.get_closest_point_to_segment(p, o.line[i], o.line[i + 1])
				var d := q.distance_to(p) - o.row - 0.3
				if d < room and absf(o.rise(o.runs[i] + q.distance_to(o.line[i])) - c.rise(s)) > (1.5 if end else 0.6):
					room = d
			s += 3.0
		if room < maxf(c.row / 2.0, 3.0):
			gone[c] = true
			continue
		if room < c.row:
			c.row = _r(room, 0.1)
			c.half = c.row - (LEAST_WALK if c.row > 8.0 else c.row * 0.25)
			c.ribbon = _band(c.line, c.row)
		for i in c.line.size() - 1:
			there.put(Rect2(c.line[i], Vector2.ZERO).expand(c.line[i + 1]).grow(c.row + 14.0), [c, i])
	if not gone.is_empty():
		_chains = _chains.filter(func(c: Chain) -> bool: return not gone.has(c))
		_gather()


## The straight part of a side street is laid at its own height. It starts where no other one at another height lies
## under it any more: until there, the ground goes from one to the other.
func _shorten_straights(_n: int) -> void:
	if not _sloping:
		return
	var there := Squares.new(24.0)
	for c in _chains:
		if not c.race:
			for i in c.line.size() - 1:
				there.put(Rect2(c.line[i], Vector2.ZERO).expand(c.line[i + 1]).grow(c.row + 1.0), [c, i])
	var clear := func(c: Chain, s: float) -> bool:
		var side := c.side(s)
		for m: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var p := c.at(s) + side * c.row * m
			for other: Array in there.at(p):
				var o: Chain = other[0]
				if o == c:
					continue
				var i: int = other[1]
				var q := Geometry2D.get_closest_point_to_segment(p, o.line[i], o.line[i + 1])
				if q.distance_to(p) < o.row and absf(o.rise(o.runs[i] + q.distance_to(o.line[i])) - c.rise(s)) > 0.06:
					return false
		return true
	for c in _chains:
		if c.race:
			continue
		var from := c.level.x
		var to := c.long - c.level.y
		while from < to and not clear.call(c, from):
			from += 1.5
		while to > from and not clear.call(c, to):
			to -= 1.5
		c.level = Vector2(from, c.long - to) if to - from > 3.0 else Vector2(c.long, c.long) / 2.0


## The land makes way for the race's bridges, also where a hillside leans over them from one side.
func _dig_decks(_n: int) -> void:
	const BELOW := 1.7
	for r: Array in _route:
		var c: Chain = r[0]
		if not c.deck:
			continue
		var reach := c.row + 20.0
		var s := 0.0
		while s <= c.long:
			var p := c.at(s)
			var top := c.rise(s) - BELOW
			var from := Vector2i(((p - Vector2.ONE * reach - ground.land_from) / ground.land_cell).ceil())
			var to := Vector2i(((p + Vector2.ONE * reach - ground.land_from) / ground.land_cell).floor())
			for y in range(maxi(from.y, 0), mini(to.y, _land_rows - 1) + 1):
				for x in range(maxi(from.x, 0), mini(to.x, ground.land_cols - 1) + 1):
					var d := (ground.land_from + Vector2(x, y) * ground.land_cell).distance_to(p) - c.row - 11.0
					var i := y * ground.land_cols + x
					ground.land[i] = minf(ground.land[i], top + maxf(d, 0.0) * 0.9)
			s += 4.0


## Bends lean toward their inside, less so in town. Where other streets meet the race it's level, so they fit together.
func _bank_race(_n: int) -> void:
	const STEP := 2.0
	const REACH := 4        # steps on both sides that tell how sharp the bend is
	const EASE := 26.0
	const PER_BEND := 8.0    # life-size bends are wider than those of the smaller tracks Track leans by itself
	const IN_TOWN := 0.6     # houses stand right beside the road there
	var spots: Array = []       # [street, how far along it, whether it's driven from its start]
	var at := PackedVector2Array()
	var level := PackedByteArray()
	var most := PackedFloat32Array()
	for r: Array in _route:
		var c: Chain = r[0]
		var many := maxi(int(c.long / STEP), 2)
		for k in many:
			var s := c.long * k / many
			if not r[1]:
				s = c.long - s
			spots.append([c, s, r[1]])
			at.append(c.at(s))
			var room := func(e: int) -> float: return c.level[e] if (_at[c.a if e == 0 else c.b] as Array).size() > 2 or _turns.has(c.a if e == 0 else c.b) else 0.0
			level.append(int(c.apart or s < room.call(0) + 1.0 and room.call(0) > 0.0 or s > c.long - room.call(1) - 1.0 and room.call(1) > 0.0))
			most.append(Track.MAX_BANK * (1.0 if _in_country(at[-1]) else IN_TOWN))
	var n := at.size()
	if n < 40:
		return
	# Nor does it lean where another street runs close beside it: the two would end up at different heights.
	const ROOM := 3.0
	var beside := Squares.new(16.0)
	for o in _chains:
		for k in int(o.long / 6.0) + 1:
			var p := o.at(k * 6.0)
			beside.put(Rect2(p, Vector2.ZERO).grow(o.row + ROOM), [o, p])
	for i in n:
		var c: Chain = spots[i][0]
		for e: Array in beside.around(Rect2(at[i], Vector2.ZERO).grow(c.row)) if not level[i] else []:
			var o: Chain = e[0]
			if o != c and not (o.race and (o.a in [c.a, c.b] or o.b in [c.a, c.b])) and at[i].distance_to(e[1]) < c.row + o.row + ROOM:
				level[i] = 1
				break
	var bends := PackedFloat32Array()
	for i in n:
		var one := at[i] - at[_around(i - REACH, n)]
		var two := at[_around(i + REACH, n)] - at[i]
		# To the left is above zero, and there the right side goes up.
		var bend := -one.angle_to(two) if one.length() > 0.5 and two.length() > 0.5 else 0.0
		bends.append(clampf(bend / (REACH * STEP) * PER_BEND, -most[i], most[i]))
	for turn in 3:
		var sum := 0.0
		var soft := PackedFloat32Array()
		for k in range(-9, 10):
			sum += bends[_around(k, n)]
		for i in n:
			soft.append(sum / 19.0)
			sum += bends[_around(i + 10, n)] - bends[_around(i - 9, n)]
		bends = soft
	# How far the nearest level place is, both ways.
	var free := PackedFloat32Array()
	for i in n:
		free.append(0.0 if level[i] or _open and (i < 40 or i > n - 20) else 1e6)
	for turn in 2:
		for i in n:
			free[i] = minf(free[i], free[_around(i - 1, n)] + STEP)
		for i in range(n - 1, -1, -1):
			free[i] = minf(free[i], free[_around(i + 1, n)] + STEP)
	var done := {}
	for i in n:
		var c: Chain = spots[i][0]
		var lean := bends[i] * smoothstep(0.0, EASE, free[i])
		if not done.has(c):
			done[c] = []
		done[c].append([spots[i][1], lean * (1.0 if spots[i][2] else -1.0)])
	for c: Chain in done:
		var some: Array = done[c]
		if some.all(func(v: Array) -> bool: return absf(v[1]) < 0.002):
			continue
		if some[0][0] > some[-1][0]:
			some.reverse()
		# Evenly spaced along the street, with its missing end like the sample before it.
		var many := some.size()
		c.cant.resize(many + 1)
		for k in many + 1:
			c.cant[k] = some[clampi(k if some[0][0] < 0.01 else k - 1, 0, many - 1)][1]
		if some[0][0] < 0.01:
			c.cant[many] = c.cant[many - 1] if absf(c.cant[many - 1]) > 0.01 else 0.0
		# The inside edge stays where it was, and everything else rises.
		var tall := PackedFloat32Array()
		var count := maxi(int(c.long), 2)
		for k in count + 1:
			var s := c.long * k / count
			tall.append(_r(c.rise(s) + absf(c.tilt(s)) * c.row))
		c.tall = tall
		var stops := Array(c.stops)
		for k in int(c.long / 3.0):
			if absf(c.tilt(k * 3.0)) > 0.002 or absf(c.tilt(k * 3.0 + 3.0)) > 0.002:
				stops.append(_r(k * 3.0))
		stops.sort()
		c.stops = PackedFloat32Array()
		for v: float in stops:
			if c.stops.is_empty() or v - c.stops[-1] > 0.05:
				c.stops.append(v)


## Where a street's surface has to bend.
func _stops(c: Chain) -> PackedFloat32Array:
	var a := c.level.x
	var b := c.long - c.level.y
	var all := c.runs.duplicate()
	if not c.lean.is_empty():
		var many := maxi(int(c.long / 3.0), 2)
		for k in many + 1:
			all.append(c.long * k / many)
	if b - a > 0.5:
		var soft := _softness(c)
		for k in 5:
			all.append(a + soft.x * k / 4.0)
			all.append(b - soft.y * k / 4.0)
		for k in range(0, c.hill.size(), 3):
			all.append(lerpf(a, b, float(k) / (c.hill.size() - 1)))
	else:
		all.append(c.long / 2.0)
	all.sort()
	var out_s := PackedFloat32Array()
	for v in all:
		if out_s.is_empty() or v - out_s[-1] > 0.05:
			out_s.append(_r(v))
	out_s[-1] = c.long
	return out_s


func _index(_n: int) -> void:
	ground.blend = LEAN_LEVEL - 1.0
	ground.streets.assign(_chains)
	_raise_overs()
	ground.route = _lap
	ground.seen = SEEN - 15.0
	for n: int in _at:
		if (_at[n] as Array).size() > 1 and not (_at[n].size() == 2 and _at[n].any(func(c: Chain) -> bool: return c.apart)):
			var half := 0.0
			var row := 0.0
			for c: Chain in _at[n]:
				half = maxf(half, c.half)
				row = maxf(row, c.row)
			ground.add_crossing(_spot[n], half, row)
	for ring: PackedVector2Array in _extra.get("parks", []):
		if to_lap(_middle(ring)) < SEEN + sqrt(_area(ring)):
			ground.parks.append(ring)
	ground.index()
	_pour_water()


## Water in 24 m squares, a good step below the lowest street beside it.
func _pour_water() -> void:
	const CELL := CityGround.TILE * 2.0
	var bodies: Array = _extra.get("water", [])
	var boxes: Array[Rect2] = []
	var level := PackedFloat32Array()
	var shore := PackedFloat32Array()
	var at_sea := {}
	# Where the race dives under a bridge, the sea has to be lower still.
	for r: Array in _route:
		var c: Chain = r[0]
		var s := 0.0
		while s < c.long:
			_sea = minf(_sea, c.rise(s) - 1.6)
			s += 5.0
	var edges: Array[PackedVector2Array] = []
	for w: Array in bodies:
		var box := Rect2(w[0][0], Vector2.ZERO)
		var low := INF
		for i in w[0].size():
			var a: Vector2 = w[0][i]
			var b: Vector2 = w[0][(i + 1) % w[0].size()]
			box = box.expand(a)
			for k in maxi(int(a.distance_to(b) / 15.0), 1):
				var p := a.lerp(b, k / maxf(int(a.distance_to(b) / 15.0), 1.0))
				if to_lap(p) < 90.0:
					low = minf(low, ground.ground(p))
		if low == INF:      # away from the race: as low as its shore, once
			for p: Vector2 in w[0]:
				if to_lap(p) < 400.0:
					low = minf(low, ground.land_at(p))
			shore.append(low)
			low = INF
		else:
			shore.append(INF)
		boxes.append(box)
		level.append(low)
		var wide: Array[PackedVector2Array] = Geometry2D.offset_polygon(w[0], 1.5)
		edges.append(wide[0] if not wide.is_empty() else w[0])
	# The map's tiles cut water apart. What belongs together is level.
	for turn in 4:
		for i in bodies.size():
			for k in i:
				if level[i] != level[k] and boxes[i].grow(1.0).intersects(boxes[k]) and not Geometry2D.intersect_polygons(edges[i], edges[k]).is_empty():
					level[i] = minf(level[i], level[k])
					level[k] = level[i]
	for i in bodies.size():
		if level[i] == INF:
			level[i] = shore[i]
		if level[i] < 1.6:
			level[i] = _sea + 1.35
			at_sea[i] = true
	var squares := {}
	for p in _lap_dots:
		var mid := Vector2i((p / CELL).floor())
		if not squares.has(mid):
			squares[mid] = 2
	for mid: Vector2i in squares.keys():
		for x in range(-6, 7):
			for y in range(-6, 7):
				squares[mid + Vector2i(x, y)] = 1
	for i in bodies.size():
		if level[i] == INF:
			# Its whole outline is far away. Still one level for all of it: that of its lowest place here.
			for t: Vector2i in squares:
				var mid := (Vector2(t) + Vector2(0.5, 0.5)) * CELL
				if boxes[i].has_point(mid) and Geometry2D.is_point_in_polygon(mid, bodies[i][0]):
					level[i] = minf(level[i], ground.land_at(mid))
		for t: Vector2i in squares:
			var r := Rect2(Vector2(t) * CELL, Vector2(CELL, CELL))
			if boxes[i].intersects(r):
				_cut_water(r, bodies[i], level[i] if level[i] < INF else ground.land_at(r.get_center()), at_sea.has(i))


func _cut_water(r: Rect2, body: Array, y: float, sea: bool) -> void:
	var some: Array[PackedVector2Array] = Geometry2D.intersect_polygons(CityGround._square(r), body[0])
	for hole: PackedVector2Array in body[1]:
		some = CityGround._without(some, hole)
	if CityGround._holed(some) and r.size.x > 2.0:
		for k in 4:
			_cut_water(Rect2(r.position + r.size / 2.0 * Vector2(k % 2, k / 2), r.size / 2.0), body, y, sea)
		return
	# Along a high bank, the river is as low as in its middle.
	var land := ground.land_at(r.get_center())
	for k in 0 if sea or some.is_empty() or land - 5.0 <= y else 49:
		var p := r.get_center() + Vector2(k % 7 - 3, k / 7 - 3) * CityGround.TILE * 1.5
		if Geometry2D.is_point_in_polygon(p, body[0]):
			land = minf(land, ground.land_at(p))
	for s in some:
		if not Geometry2D.is_polygon_clockwise(s) and _area(s) > 0.5:
			ground.add_water(s, (y if sea else maxf(y, land - 5.0)) - 1.3)     # rivers run downhill, the sea is flat
