class_name CityRoute
extends CityPlan
## The streets, cut into chains between crossings, which of them the race takes, and how its line is smoothed.


func _cut_streets(_n: int) -> void:
	var arms := {}
	for w: Array in _ways:
		var ids: PackedInt64Array = w[0]
		for i in ids.size():
			_spot[ids[i]] = (w[1] as PackedVector2Array)[i]
			arms[ids[i]] = arms.get(ids[i], 0) + int(i > 0) + int(i < ids.size() - 1)
	if place.get("open", false):
		_open = true
		for n: int in [place["ids"][0], place["ids"][-1]]:
			arms[n] = 5      # a street always begins there
	var ends := {}
	var pieces := {}
	var next := 0
	for w: Array in _ways:
		var ids: PackedInt64Array = w[0]
		var run := PackedInt64Array([ids[0]])
		for i in range(1, ids.size()):
			run.append(ids[i])
			if arms[ids[i]] != 2 or i == ids.size() - 1:
				pieces[next] = [run, w[2], w[3]]
				for e in [run[0], run[-1]]:
					if not ends.has(e):
						ends[e] = []
					ends[e].append(next)
				next += 1
				run = PackedInt64Array([ids[i]])
	# Join pieces that just carry on.
	for n: int in ends:
		var two: Array = ends[n]
		if arms[n] != 2 or two.size() != 2 or two[0] == two[1] or (pieces[two[0]][2] in ["tunnel", "deck"] or pieces[two[1]][2] in ["tunnel", "deck"]) and pieces[two[0]][2] != pieces[two[1]][2]:
			continue
		var p: Array = pieces[two[0]]
		var q: Array = pieces[two[1]]
		var first: PackedInt64Array = p[0]
		var second: PackedInt64Array = q[0]
		if first[-1] != n:
			first.reverse()
		if second[0] != n:
			second.reverse()
		var far := second[-1]
		first.append_array(second.slice(1))
		p[0] = first
		if p[1] == "":
			p[1] = q[1]
		pieces.erase(two[1])
		var there: Array = ends[far]
		there[there.find(two[1])] = two[0]
		ends[n] = []
	# A loop that comes back to its own crossing is two streets, when the race goes around it.
	for p: Array in pieces.values():
		var ids: PackedInt64Array = p[0]
		if place.has("ids") and ids.size() > 4 and ids[0] == ids[-1] and place["ids"].has(ids[1]) and place["ids"].has(ids[-2]):
			var half := ids.size() / 2
			pieces[next] = [ids.slice(half), p[1], p[2]]
			p[0] = ids.slice(0, half + 1)
			next += 1
	for p: Array in pieces.values():
		var ids: PackedInt64Array = p[0]
		if ids.size() < 2 or ids[0] == ids[-1]:
			continue
		var line := PackedVector2Array()
		for n in ids:
			if line.is_empty() or line[-1].distance_to(_spot[n]) > 0.01:
				line.append(_spot[n])
		if line.size() < 2:
			continue
		var c := Chain.new()
		c.a = ids[0]
		c.b = ids[-1]
		c.nodes = ids
		c.name = p[1]
		c.kind = p[2]
		c.tunnel = c.kind == "tunnel"
		c.deck = c.kind == "deck"
		c.set_line(line)
		if c.long > 1.0:
			_chains.append(c)
	_gather()


func _find_route(_n: int) -> void:
	if place.has("ids"):
		_route_by_ids()
	elif place.has("via"):
		_route_by_stops()
	else:
		_route_by_names()
	if problem != "":
		return
	# Drop pieces driven there and back.
	var k := 0
	while k < _route.size():
		var j := _after(k, _route.size())
		if j != k and _route.size() > 2 and _route[k][0] == _route[j][0]:
			_route.remove_at(maxi(k, j))
			_route.remove_at(mini(k, j))
			k = maxi(k - 2, 0)
		else:
			k += 1
	# Nobody lines up or slows down in a tunnel.
	while _open and not _route.is_empty() and (_route[0][0] as Chain).tunnel:
		_route.remove_at(0)
	while _open and not _route.is_empty() and (_route[-1][0] as Chain).tunnel:
		_route.remove_at(_route.size() - 1)
	# Nor on the last bit of a bridge: it would hang there without the rest.
	for end: int in [0, -1] if _open else []:
		var stub := 0
		var long := 0.0
		while stub < _route.size() and (_route[stub if end == 0 else -1 - stub][0] as Chain).deck:
			long += (_route[stub if end == 0 else -1 - stub][0] as Chain).long
			stub += 1
		if long < STUB and stub < _route.size():
			for n in stub:
				_route.remove_at(0 if end == 0 else _route.size() - 1)
	if _route.size() < (1 if _open else 3):
		problem = "The streets here don't make a lap."
		return
	for r: Array in _route:
		(r[0] as Chain).race = true
	for i in _route.size() - int(_open):
		var one: Chain = _route[i][0]
		var two: Chain = _route[_after(i, _route.size())][0]
		if one.deck != two.deck:
			var c := two if one.deck else one
			c.butt |= 1 if c.a == _start_of(_after(i, _route.size())) else 2
	_know_lap()
	# Wide streets are often mapped as two lines, one for each way. The race's own is enough.
	var some: Array[Chain] = []
	for c in _chains:
		if not c.race:
			var close := false
			var twin := 0
			var many := maxi(int(c.long / 4.0), 2)
			for i in many + 1:
				var d := to_lap(c.at(c.long * i / many))
				close = close or d < SEEN
				twin += int(d < 12.0)
			if not close or twin >= (many + 1) * 0.6 or c.apart or _over_tunnel(c):
				continue
		some.append(c)
	_chains = some
	_gather()


## Whether a street passes over one of the race's tunnels. The land above them is closed ground.
func _over_tunnel(c: Chain) -> bool:
	for r: Array in _route:
		var o: Chain = r[0]
		if o.tunnel:
			for k in range(1, int(c.long / 3.0)):
				var p := c.at(k * 3.0)
				if o.at(o.project(p)).distance_to(p) < 16.0:
					return true
	return false


func _route_by_stops() -> void:
	# Only the largest connected net counts, so no stop lands in a closed courtyard.
	var seen := {}
	var net := {}
	for n: int in _at:
		if seen.has(n):
			continue
		var group := {n: true}
		var queue := [n]
		while not queue.is_empty():
			var m: int = queue.pop_back()
			for c: Chain in _at[m]:
				var o := c.other(m)
				if not group.has(o):
					group[o] = true
					queue.append(o)
		seen.merge(group)
		if group.size() > net.size():
			net = group
	var stops := []
	for v: Vector2 in place["via"]:
		var best := INF
		var pick := -1
		for n: int in net:
			var d: float = v.distance_to(_spot[n])
			if d > 80.0 and d > best:
				continue
			# Dead ends and alleys make bad stops when a real street is about as near.
			var good: bool = (_at[n] as Array).filter(func(c: Chain) -> bool: return USUAL.has(c.kind)).size() > 1
			d += 0.0 if good else 12.0
			if d < best:
				best = d
				pick = n
		if stops.is_empty() or stops[-1] != pick:
			stops.append(pick)
	var used := {}
	for i in stops.size():
		var way: Array = _shortest(stops[i], stops[(i + 1) % stops.size()], used)
		if way.is_empty() and stops[i] != stops[(i + 1) % stops.size()]:
			problem = "There's no way between two of the stops."
			return
		for r: Array in way:
			used[r[0]] = true
		_route.append_array(way)


## The quickest way between two crossings, on wide streets where there's a choice, and never one twice.
func _shortest(from: int, to: int, used: Dictionary) -> Array:
	var best := {from: 0.0}
	var came := {}
	var open := {from: 0.0}
	while not open.is_empty():
		var n := 0
		var low := INF
		for m: int in open:
			if open[m] < low:
				low = open[m]
				n = m
		open.erase(n)
		if n == to:
			var way := []
			while n != from:
				var r: Array = came[n]
				way.append(r)
				n = (r[0] as Chain).a if r[1] else (r[0] as Chain).b
			way.reverse()
			return way
		for c: Chain in _at[n]:
			var cost: float = low + c.long * SLOW.get(c.kind, 1.3) * (20.0 if used.has(c) else 1.0)
			var m := c.other(n)
			if cost < best.get(m, INF):
				best[m] = cost
				came[m] = [c, c.a == n]
				open[m] = cost
	return []


## Along a way already found, given as the spots it passes.
func _route_by_ids() -> void:
	var first := {}
	for c in _chains:
		first[Vector2i(c.a, c.nodes[1])] = [c, true]
		first[Vector2i(c.b, c.nodes[-2])] = [c, false]
	var ids: PackedInt64Array = place["ids"]
	var n := ids.size()
	var from := -1
	for i in n:
		if _at.has(ids[i]) and first.has(Vector2i(ids[i], ids[(i + 1) % n])):
			from = i
			break
	if _open:
		from = 0
		n -= 1
	if from < 0:
		problem = "This way doesn't follow the streets."
		return
	var i := 0
	while i < n:
		var r: Variant = first.get(Vector2i(ids[(from + i) % ids.size()], ids[(from + i + 1) % ids.size()]))
		if r == null and _spot[ids[(from + i) % ids.size()]].distance_to(_spot[ids[(from + i + 1) % ids.size()]]) < 1.1:
			i += 1      # too short to be a street
			continue
		if r == null:
			problem = "This way leaves the streets on the ground."
			return
		_route.append(r)
		i += (r[0] as Chain).nodes.size() - 1


func _route_by_names() -> void:
	var names: Array = place["route"]
	var corners := []
	for i in names.size():
		var found := []
		for n: int in _at:
			var here: Array = _at[n]
			if here.any(func(c: Chain) -> bool: return c.name == names[i - 1]) and here.any(func(c: Chain) -> bool: return c.name == names[i]):
				found.append(n)
		if found.is_empty():
			problem = "%s and %s don't meet." % [names[i - 1], names[i]]
			return
		corners.append(found)
	var start: int = corners[0][0]
	var here := start
	for i in names.size() + 1:
		if i == names.size() and here == start:
			break
		var goals: Array = corners[(i + 1) % names.size()] if i < names.size() else [start]
		var best := {here: [0.0, []]}
		var queue := [here]
		while not queue.is_empty():
			var n: int = queue.pop_front()
			for c: Chain in _at[n]:
				if c.name == names[i % names.size()]:
					var d: float = best[n][0] + c.long
					if not best.has(c.other(n)) or d < best[c.other(n)][0] - 0.01:
						best[c.other(n)] = [d, best[n][1] + [[c, c.a == n]]]
						queue.append(c.other(n))
		var goal := -1
		for g: int in goals:
			if best.has(g) and (goal < 0 or best[g][0] < best[goal][0]):
				goal = g
		if goal < 0:
			problem = "%s doesn't lead there." % names[i % names.size()]
			return
		_route.append_array(best[goal][1])
		here = goal


## Two corners need room between them. A sidestep along a cross street becomes one bend to and fro,
## and of two close turns the same way, the smaller one becomes part of the street's own curve.
func _calm_turns(first: PackedInt32Array) -> PackedInt32Array:
	var left := first.duplicate()
	while left.size() > 1:
		var worst := 1.0
		var at := -1
		for t in left.size() - int(_open):
			var i := left[t]
			var j := left[(t + 1) % left.size()]
			var long := 0.0
			var k := i
			while true:
				long += (_route[k][0] as Chain).long
				k = (k + 1) % _route.size()
				if k == j:
					break
			var room := long / (_reach(_bend(i)[2], 8.5).y + _reach(_bend(j)[2], 8.5).y + 3.0)
			if room < worst:
				worst = room
				at = t
		if at < 0:
			break
		var next := (at + 1) % left.size()
		var a: float = _bend(left[at])[2]
		var b: float = _bend(left[next])[2]
		var gone := [at if absf(a) < absf(b) else next]
		if a * b < 0.0 and absf(a + b) < deg_to_rad(45.0):
			gone = [maxi(at, next), mini(at, next)]
		for t: int in gone:
			left.remove_at(t)
	return left


## Where a street zigzags too tightly for karts, such as the crooked block of Lombard Street, wide bends take its place.
## The smoothed line has as many points as the whole street has steps.
func _keep_zigzags(whole: CityGround.Street, pts: PackedVector2Array) -> PackedVector2Array:
	const REACH := 28.0
	const WAVE := 62.0
	const SWING := 5.0
	var n := pts.size() - 1
	var out := pts.duplicate()
	var from := -1
	for k in n + 1:
		var s := whole.long * k / n
		var ahead := minf(s + REACH, whole.long)
		var behind := maxf(s - REACH, 0.0)
		var i := clampi(roundi(ahead / whole.long * n), 0, n)
		var j := clampi(roundi(behind / whole.long * n), 0, n)
		# Much longer than the smoothed line, which is itself nearly straight there.
		var soft := 0.0
		for m in range(j, i):
			soft += pts[m].distance_to(pts[m + 1])
		var crooked := k < n and ahead - behind > REACH and ahead - behind > soft * 1.22 and pts[i].distance_to(pts[j]) > soft * 0.96
		if crooked and from < 0:
			from = k
		elif not crooked and from >= 0:
			var long := 0.0
			for m in range(from, k):
				long += pts[m].distance_to(pts[m + 1])
			if long > WAVE * 0.8:
				var waves := maxf(roundf(long / WAVE * 2.0) / 2.0, 1.0)
				var run := 0.0
				for m in range(from, k + 1):
					var ease := smoothstep(0.0, 14.0, minf(run, long - run))
					out[m] += (pts[mini(m + 1, n)] - pts[maxi(m - 1, 0)]).normalized().orthogonal() * sin(run / long * waves * TAU) * SWING * ease
					run += pts[m].distance_to(pts[mini(m + 1, n)])
			from = -1
	return out


## A bend within a street that's tighter than the street is wide folds its inner sidewalk. Eases only those bends.
func _open_bends(pts: PackedVector2Array) -> PackedVector2Array:
	var wide := Array(pts).any(_free_around)
	var least := PackedFloat32Array()
	for turn in 400:
		if turn == 0 or wide and turn % 10 == 0:
			if turn > 0:
				# The points gather where the road bends: spread them out again.
				var even := CityGround.Street.new()
				even.set_line(pts)
				var n := maxi(int(even.long / 4.0), 4)
				pts = PackedVector2Array()
				for k in n + 1:
					pts.append(even.at(even.long * k / n))
			least.clear()
			for p in pts:
				least.append(SWEEPING if _free_around(p) else TIGHTEST)
		var soft := {}
		for k in range(2, pts.size() - 2):
			var one := pts[k] - pts[k - 2]
			var two := pts[k + 2] - pts[k]
			var bend := absf(one.angle_to(two))
			if bend > 0.01 and (one.length() + two.length()) / 2.0 / bend < (least[k] if turn < 60 or least[k] > TIGHTEST else 0.0):
				for m in range(maxi(k - 4, 1), mini(k + 5, pts.size() - 1)):
					soft[m] = true
		if soft.is_empty():
			break
		var next := pts.duplicate()
		for m: int in soft:
			next[m] = pts[m].lerp((pts[m - 1] + pts[m + 1]) / 2.0, 0.6)
		pts = next
	return pts


func _mostly_free(c: CityGround.Street) -> bool:
	var free := 0
	for k in 20:
		free += int(_free_around(c.at(c.long * (k + 0.5) / 20.0)))
	return free >= 12


## How far along a winding road this spot is: on the leg it belongs to, not the closest one.
static func _beside_on(road: CityGround.Street, about: float, p: Vector2) -> float:
	var best := about
	for k in range(-15, 16):
		var s := clampf(about + k * 4.0, 1.0, road.long - 1.0)
		if road.at(s).distance_to(p) < road.at(best).distance_to(p):
			best = s
	return best


## Whether the race swings through here in one wide bend: out in the open, a corner is just another one. But where
## streets meet, it stays a corner, or the crossing would be warped into a curve.
func _swings(i: int) -> bool:
	var n := _start_of(i)
	if not _open or not _free_around(_spot[n]):
		return false
	# A road that keeps its name hasn't been left, whatever joins it in the bend.
	if (_route[i - 1][0] as Chain).name != "" and (_route[i - 1][0] as Chain).name == (_route[i][0] as Chain).name:
		return true
	var fast := ["motorway", "ramp", "track"]
	if (_route[i - 1][0] as Chain).kind in fast and (_route[i][0] as Chain).kind in fast or absf(_bend(i)[2]) < deg_to_rad(OPEN_CORNER):
		return true
	return (_at[n] as Array).filter(func(c: Chain) -> bool: return not c.kind in ["motorway", "track"]).size() < 3


func _smooth_route(_n: int) -> void:
	var first := PackedInt32Array()
	for i in range(int(_open), _route.size()):
		var bend := absf(_bend(i)[2])
		if bend > deg_to_rad(28.0) and (_route[i - 1][0].name != _route[i][0].name or bend > deg_to_rad(50.0)):
			# Out in the open a corner is just another bend.
			if _swings(i):
				continue
			first.append(i)
	first = _calm_turns(first)
	if first.is_empty() or _open:
		first.insert(0, 0)
	for t in first.size():
		var i := first[t]
		var j := first[t + 1] if t + 1 < first.size() else first[0] + _route.size()
		var pts := PackedVector2Array()
		var some := []
		for k in range(i, j):
			var r: Array = _route[k % _route.size()]
			some.append(r)
			var line := _ordered(r)
			pts.append_array(line if k == j - 1 else line.slice(0, -1))
		var whole := CityGround.Street.new()
		whole.set_line(pts)
		var n := maxi(int(whole.long / 4.0), 4)
		var from := pts[0]
		var to := pts[-1]
		# Smoothing what's left after taking out the straight line between both ends keeps the ends where they are.
		var xs := PackedFloat64Array()
		var ys := PackedFloat64Array()
		for k in range(-n, 2 * n + 1):
			var m := -k if k < 0 else 2 * n - k if k > n else k
			var off := (whole.at(whole.long * m / n) - from.lerp(to, float(m) / n)) * (1.0 if m == k else -1.0)
			xs.append(off.x)
			ys.append(off.y)
		xs = _blur(xs, 7.0)
		ys = _blur(ys, 7.0)
		var calm := CityGround.Street.new()
		pts = PackedVector2Array()
		for k in n + 1:
			pts.append(from.lerp(to, float(k) / n) + Vector2(xs[k + n], ys[k + n]))
		calm.set_line(_open_bends(_keep_zigzags(whole, pts)))
		# A road full of hairpins came out as a straight line down the mountain. They open up instead.
		var winds := calm.long < whole.long * 0.87 and whole.long - calm.long > 80.0 and _mostly_free(whole)
		if winds:
			hairpins = true
			calm.set_line(Switchbacks.open(whole.line, HAIRPIN, LEAST_RACE * 2.0 + 9.0, place.get("calm", Switchbacks.CALM)))
		var s := 0.0
		var old := 0.0
		for r: Array in some:
			var c: Chain = r[0]
			old += c.long
			var e := calm.long
			if r != some[-1]:
				e = maxf(_beside_on(calm, old / whole.long * calm.long, whole.at(old)) if winds else calm.project(whole.at(old)), s + 1.0)
			var line := PackedVector2Array([calm.at(s)])
			for k in calm.line.size():
				if calm.runs[k] > s + 0.05 and calm.runs[k] < e - 0.05:
					line.append(calm.line[k])
			line.append(calm.at(e))
			s = e
			line = simplify(line, 0.05)
			if not r[1]:
				line.reverse()
			c.set_line(line)
			_spot[c.a] = line[0]
			_spot[c.b] = line[-1]
	for c in _chains:
		if not c.race:
			var line := c.line.duplicate()
			line[0] = _spot[c.a]
			line[-1] = _spot[c.b]
			c.set_line(line)
	_know_lap()


## Squares with hardly any houses around them are open country.
func _find_country(_n: int) -> void:
	const SIDE := CityGround.TILE * 4.0
	const AROUND := 2
	const FEW := 14
	if place.get("paved", false):
		return
	var homes := _homes
	for h: Array in _houses:
		var c := Vector2i((h[0][0] / SIDE).floor())
		homes[c] = homes.get(c, 0) + 1 + int(_area(h[0]) / 300.0)     # a palace counts for many
	var done := {}
	for q in _lap_dots:
		var mid := Vector2i((q / SIDE).floor())
		for x in range(-6, 7):
			for y in range(-6, 7):
				var c := mid + Vector2i(x, y)
				if done.has(c):
					continue
				done[c] = true
				# The map leaves the streets themselves out of its neighborhoods.
				var lived := 0
				for k in 8:
					lived += int(_town_at((Vector2(c) + Vector2(0.5, 0.5)) * SIDE + Vector2.from_angle(k * TAU / 8.0) * 38.0) != NOTHING)
				if lived >= 3:
					continue
				var many := 0
				for u in range(-AROUND, AROUND + 1):
					for v in range(-AROUND, AROUND + 1):
						many += homes.get(c + Vector2i(u, v), 0)
				if many <= FEW:
					ground.wild[c] = true
	# A park or a wide square doesn't make a city race a country one.
	if Array(_lap_dots).filter(_in_country).size() < _lap_dots.size() * 0.15:
		ground.wild.clear()
