class_name RoadNet
extends RefCounted
## The streets of an area as a network that routes can be found through. Positions are meters east and
## south of the area's first tile corner.

const EARTH := 40075016.686
const ZOOM := 14
const GROUND := 0
const FREEWAY := 110         ## as wide as this in tenths of a meter, it's a freeway or a road like one
const TUNNEL := 10           ## bridges are 1 to 4 by level, tunnels 11 to 14

const WIDE := {"motorway": 12.0, "trunk": 11.0, "primary": 10.0, "secondary": 9.0, "tertiary": 8.0, "minor": 6.5, "raceway": 11.0, "busway": 6.0, "track": 5.5}
const RAMP := 115            ## on and off one of those
const TRACK_WIDE := 55       ## tenths of a meter, which only dirt tracks have
const OFF_GROUND := 8.0
const TRACK_COST := 3.0      ## routes keep to streets unless a stop asks for a track

var origin := Vector2i.ZERO      ## tile that positions are measured from
var tile_size := 1.0             ## meters across one tile here
var spots := PackedVector2Array()
var edges := PackedInt32Array()  ## pairs of spots
var kinds := PackedByteArray()   ## per pair: 0 on the ground, or a bridge or tunnel with its level
var wides := PackedByteArray()   ## per pair: width in tenths of a meter
var _only := PackedInt32Array()  ## pairs of spots on freeways that traffic only goes from the first to the second
var _star := AStar2D.new()
var _off_street := PackedInt32Array()   ## spots that only dirt tracks reach
var _kind_of := {}
var _group := PackedInt32Array()
var _group_size := {}


static func is_bridge(kind: int) -> bool:
	return kind > 0 and kind < TUNNEL


static func is_tunnel(kind: int) -> bool:
	return kind > TUNNEL


static func _kind(tags: Dictionary) -> int:
	var level := int(tags.get("layer", 0))
	match tags.get("brunnel", ""):
		"bridge": return clampi(level, 1, 4)
		"tunnel": return TUNNEL + clampi(-level, 1, 4)
	return GROUND


## One tile's streets, split wherever they meet: {"spots", "edges", "kinds"}. Slow, so cache the result.
static func prepare(tile: GeoTile) -> Dictionary:
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	var kind := PackedByteArray()
	var wide := PackedByteArray()
	var only := PackedByteArray()
	var tips := {}
	for f: Array in tile.layers.get("transportation", []):
		var k := _kind(f[1])
		var w := int(float(WIDE.get(f[1].get("class", ""), 6.5)) * 10.0)
		if w >= FREEWAY and int(f[1].get("ramp", 0)) == 1:
			w = RAMP
		var way := int(f[1].get("oneway", 0)) if w >= FREEWAY else 0
		for line: PackedVector2Array in f[2]:
			tips[line[0]] = true
			tips[line[-1]] = true
			for i in line.size() - 1:
				var cut := _clip(line[i], line[i + 1])
				if cut.size() == 2 and cut[0] != cut[1]:
					from.append(cut[0])
					to.append(cut[1])
					kind.append(k)
					wide.append(w)
					only.append(1 if way > 0 else 2 if way < 0 else 0)
	# Streets that cross or touch often share no point in the tile, so find those places.
	const CELL := 96.0
	var grid := {}
	for i in from.size():
		var low := (from[i].min(to[i]) / CELL).floor()
		var high := (from[i].max(to[i]) / CELL).floor()
		for x in range(int(low.x), int(high.x) + 1):
			for y in range(int(low.y), int(high.y) + 1):
				var cell := Vector2i(x, y)
				if not grid.has(cell):
					grid[cell] = PackedInt32Array()
				grid[cell].append(i)
	var cuts := {}
	for cell: Vector2i in grid:
		var here: PackedInt32Array = grid[cell]
		for m in here.size():
			var i := here[m]
			var a := from[i]
			var b := to[i]
			for n in range(m + 1, here.size()):
				var j := here[n]
				var c := from[j]
				var d := to[j]
				if a == c or a == d or b == c or b == d:
					continue
				if maxf(a.x, b.x) < minf(c.x, d.x) - 2.0 or maxf(c.x, d.x) < minf(a.x, b.x) - 2.0 or maxf(a.y, b.y) < minf(c.y, d.y) - 2.0 or maxf(c.y, d.y) < minf(a.y, b.y) - 2.0:
					continue
				var touched := false
				for t: Array in [[a, c, d, j], [b, c, d, j], [c, a, b, i], [d, a, b, i]]:
					if tips.has(t[0]) and Geometry2D.get_closest_point_to_segment(t[0], t[1], t[2]).distance_squared_to(t[0]) < 4.0:
						_add_cut(cuts, t[3], t[0])
						touched = true
				if not touched and kind[i] == kind[j]:
					var hit: Variant = Geometry2D.segment_intersects_segment(a, b, c, d)
					if hit != null:
						var at := (hit as Vector2).round()
						_add_cut(cuts, i, at)
						_add_cut(cuts, j, at)
	var ids := {}
	var out := {"spots": PackedVector2Array(), "edges": PackedInt32Array(), "kinds": PackedByteArray(), "wides": PackedByteArray(), "only": PackedByteArray()}
	for i in from.size():
		var chain: Array = [from[i]]
		if cuts.has(i):
			var extra: Array = cuts[i]
			extra.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.distance_squared_to(from[i]) < q.distance_squared_to(from[i]))
			chain.append_array(extra)
		chain.append(to[i])
		for k in chain.size() - 1:
			if chain[k] == chain[k + 1]:
				continue
			for p: Vector2 in [chain[k], chain[k + 1]]:
				if not ids.has(p):
					ids[p] = out["spots"].size()
					out["spots"].append(p)
				out["edges"].append(ids[p])
			out["kinds"].append(kind[i])
			out["wides"].append(wide[i])
			out["only"].append(only[i])
	return out


static func _add_cut(cuts: Dictionary, i: int, at: Vector2) -> void:
	if not cuts.has(i):
		cuts[i] = []
	cuts[i].append(at)


## The part of a segment inside the tile.
static func _clip(a: Vector2, b: Vector2) -> PackedVector2Array:
	var whole := Rect2(0, 0, GeoTile.EXTENT, GeoTile.EXTENT)
	var inside_a := a.x >= 0 and a.y >= 0 and a.x <= whole.end.x and a.y <= whole.end.y
	var inside_b := b.x >= 0 and b.y >= 0 and b.x <= whole.end.x and b.y <= whole.end.y
	if inside_a and inside_b:
		return PackedVector2Array([a, b])
	var low := 0.0
	var high := 1.0
	var d := b - a
	for side: Array in [[-d.x, a.x], [d.x, GeoTile.EXTENT - a.x], [-d.y, a.y], [d.y, GeoTile.EXTENT - a.y]]:
		if is_zero_approx(side[0]):
			if side[1] < 0.0:
				return PackedVector2Array()
		elif side[0] < 0.0:
			low = maxf(low, side[1] / side[0])
		else:
			high = minf(high, side[1] / side[0])
	if low >= high:
		return PackedVector2Array()
	return PackedVector2Array([(a + d * low).round(), (a + d * high).round()])


## Joins prepared tiles, given as {Vector2i: prepared}.
static func join(tiles: Dictionary) -> RoadNet:
	var net := RoadNet.new()
	net.origin = tiles.keys()[0]
	for key: Vector2i in tiles:
		net.origin = Vector2i(mini(net.origin.x, key.x), mini(net.origin.y, key.y))
	net.tile_size = size_at(net.origin.y + 0.5)
	var rim := {}
	var bridges: Array[Vector2i] = []
	for key: Vector2i in tiles:
		var part: Dictionary = tiles[key]
		var first := net.spots.size()
		var corner := Vector2(key - net.origin) * net.tile_size
		for p: Vector2 in part["spots"]:
			var id := net.spots.size()
			var at := corner + p * net.tile_size / GeoTile.EXTENT
			net.spots.append(at)
			if p.x <= 1 or p.y <= 1 or p.x >= GeoTile.EXTENT - 1 or p.y >= GeoTile.EXTENT - 1:
				var cell := Vector2i((at / 4.0).floor())
				for x in range(-1, 2):
					for y in range(-1, 2):
						for other: int in rim.get(cell + Vector2i(x, y), []):
							if other < first and net.spots[other].distance_to(at) < 3.0:
								bridges.append(Vector2i(other, id))
				if not rim.has(cell):
					rim[cell] = []
				rim[cell].append(id)
		for e: int in part["edges"]:
			net.edges.append(first + e)
		var only: PackedByteArray = part.get("only", PackedByteArray())
		for i in only.size():
			if only[i]:
				var a: int = first + part["edges"][i * 2]
				var b: int = first + part["edges"][i * 2 + 1]
				net._only.append_array([a, b] if only[i] == 1 else [b, a])
		net.kinds.append_array(part["kinds"])
		net.wides.append_array(part["wides"])
	for pair in bridges:
		net.edges.append(pair.x)
		net.edges.append(pair.y)
		net.kinds.append(GROUND)
		net.wides.append(65)
	net._star.reserve_space(net.spots.size() + 64)
	for i in net.spots.size():
		net._star.add_point(i, net.spots[i])
	for i in net.kinds.size():
		var a := net.edges[i * 2]
		var b := net.edges[i * 2 + 1]
		net._star.connect_points(a, b)
		net._kind_of[Vector2i(mini(a, b), maxi(a, b))] = net.kinds[i]
	var street := PackedByteArray()
	street.resize(net.spots.size())
	for i in net.kinds.size():
		if net.wides[i] != TRACK_WIDE:
			street[net.edges[i * 2]] = 1
			street[net.edges[i * 2 + 1]] = 1
	for i in street.size():
		if street[i] == 0:
			net._off_street.append(i)
	net._plain_weights()
	net._find_groups()
	return net


static func size_at(tile_y: float) -> float:
	return EARTH * cos(latitude(tile_y / (1 << ZOOM))) / (1 << ZOOM)


## Latitude in radians for a position 0..1 down the world map.
static func latitude(y: float) -> float:
	return atan(sinh(PI * (1.0 - 2.0 * y)))


func _plain_weights() -> void:
	for i in _off_street:
		_star.set_point_weight_scale(i, TRACK_COST)


## Marks which streets hang together, so stops never land on a cut-off scrap.
func _find_groups() -> void:
	_group.resize(spots.size())
	_group.fill(-1)
	for i in spots.size():
		if _group[i] >= 0:
			continue
		var queue := PackedInt32Array([i])
		_group[i] = i
		var k := 0
		while k < queue.size():
			for n in _star.get_point_connections(queue[k]):
				if _group[n] < 0:
					_group[n] = i
					queue.append(n)
			k += 1
		_group_size[i] = queue.size()


func neighbors(i: int) -> PackedInt64Array:
	return _star.get_point_connections(i)


## The closest place on a street, as [position, edge], or [] when none is within reach. Prefers a group if given.
func closest(at: Vector2, reach := 400.0, group := -1) -> Array:
	var best := reach * reach
	var found := []
	for i in kinds.size():
		var g := _group[edges[i * 2]]
		if (group >= 0 and g != group) or _group_size[g] < 40:
			continue
		var a := spots[edges[i * 2]]
		var b := spots[edges[i * 2 + 1]]
		if minf(a.distance_squared_to(at), b.distance_squared_to(at)) > best + a.distance_squared_to(b):
			continue
		var p := Geometry2D.get_closest_point_to_segment(at, a, b)
		var d := p.distance_squared_to(at)
		if wides[i] == TRACK_WIDE or is_tunnel(kinds[i]):
			# A street close by is the better guess, and nobody means the tunnel deep below them.
			d = pow(sqrt(d) + (200.0 if is_tunnel(kinds[i]) else 60.0), 2.0)
		if d < best:
			best = d
			found = [p, i]
	return found


## A drive through every stop in order. Returns {"line": positions, "kinds": per step} or {"error": text}.
## With a trace, streets near that line are strongly preferred.
## Real city streets stay on the ground where they can: "grounded" makes tunnels and small bridges long detours,
## and looks for another way around long tunnels and corners too sharp to drive.
func route(stops: PackedVector2Array, loop: bool, trace := PackedVector2Array(), grounded := false) -> Dictionary:
	if not grounded or not trace.is_empty():
		return _find_way(stops, loop, trace, grounded, {})
	# On freeways, along with the traffic, unless that's a very long way round.
	var with_traffic := _untangled(stops, loop, true)
	if _only.is_empty() or not with_traffic.has("error") and _awkward(with_traffic).is_empty() and with_traffic["missed"].is_empty() and with_traffic["length"] < 3000.0:
		return with_traffic
	var free := _untangled(stops, loop, false)
	if with_traffic.has("error") or free.has("error"):
		return free if with_traffic.has("error") else with_traffic
	var worse: int = _awkward(with_traffic).size() + 100 * with_traffic["missed"].size() - _awkward(free).size() - 100 * free["missed"].size()
	return free if worse > 0 or worse == 0 and with_traffic["length"] > free["length"] * 1.6 else with_traffic


## The shortest way with the fewest places where a race can't go.
func _untangled(stops: PackedVector2Array, loop: bool, traffic: bool) -> Dictionary:
	var trace := PackedVector2Array()
	var grounded := true
	var against := _only if traffic else PackedInt32Array()
	for i in range(0, against.size(), 2):
		_star.disconnect_points(against[i + 1], against[i], false)
	var best := _untangle(stops, loop, trace, grounded)
	for i in range(0, against.size(), 2):
		_star.connect_points(against[i + 1], against[i], false)
	return best


func _untangle(stops: PackedVector2Array, loop: bool, trace: PackedVector2Array, grounded: bool) -> Dictionary:
	var best := _find_way(stops, loop, trace, grounded, {})
	if best.has("error"):
		return best
	# Leaving out a stop is worse than any corner.
	var score := func(way: Dictionary) -> int: return _awkward(way).size() + 100 * (way["missed"] as Array).size()
	var least: int = score.call(best)
	var avoid := {}
	var last := best
	for turn in 6:
		if least == 0:
			break
		for i in _awkward(last):
			var at: Vector2 = last["line"][i]
			for k in last["ids"].size():
				if last["ids"][k] < spots.size() and at.distance_to(last["line"][k]) < 30.0:
					avoid[last["ids"][k]] = avoid.get(last["ids"][k], 1.0) * 4.0
		last = _find_way(stops, loop, trace, grounded, avoid)
		if last.has("error"):
			break
		if score.call(last) < least:
			least = score.call(last)
			best = last
	return best


## Where a city race can't go: tunnels longer than an archway, and corners that turn back on themselves.
static func _awkward(way: Dictionary) -> PackedInt32Array:
	var out := _sharp(way)
	out.append_array(_doubled(way))
	var line: PackedVector2Array = way["line"]
	var inside := PackedInt32Array()
	var long := 0.0
	for i in line.size():
		if is_tunnel(way["kinds"][i]):
			inside.append(i)
			long += line[i].distance_to(line[(i + 1) % line.size()])
		else:
			if long > 40.0:
				out.append_array(inside)
			inside.clear()
			long = 0.0
	if long > 40.0:
		out.append_array(inside)
	return out


## Where a way goes down one half of a wide street and straight back up the other. The two halves may be at different
## heights, and there's no room for a race on both.
static func _doubled(way: Dictionary) -> PackedInt32Array:
	const APART := 26.0
	const MOST := 220.0
	const TIGHT := 21.0       # farther on, only where the two would overlap
	const STEP := 15.0
	var line: PackedVector2Array = way["line"]
	# In short steps: the map draws a straight road as a single long one, and the turn at its end would be overlooked.
	var dots := PackedVector2Array()
	var from := PackedInt32Array()       # which piece of the line each step is on
	for i in line.size() if way["loop"] else line.size() - 1:
		var b := line[(i + 1) % line.size()]
		var many := maxi(ceili(line[i].distance_to(b) / STEP), 1)
		for k in many:
			dots.append(line[i].lerp(b, float(k) / many))
			from.append(i)
	if not way["loop"]:
		dots.append(line[-1])
		from.append(line.size() - 1)
	var n := dots.size()
	var found := {}
	var near := {}        # steps by square
	for i in n:
		near.get_or_add(Vector2i((dots[i] / APART).floor()), []).append(i)
	for i in n if way["loop"] else n - 1:
		var ahead := (dots[(i + 1) % n] - dots[i]).normalized()
		var cell := Vector2i((dots[i] / APART).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for k: int in near.get(cell + Vector2i(x, y), []):
					if k <= i or not way["loop"] and k >= n - 1:
						continue
					var apart := dots[i].distance_to(dots[k])
					var between := mini(k - i, n - k + i) if way["loop"] else k - i
					if apart > (APART if between * STEP < MOST else TIGHT) or ahead.dot((dots[(k + 1) % n] - dots[k]).normalized()) > -0.8:
						continue
					if between * STEP < MOST and between == k - i:
						for m in range(i + 1, k + 1):
							found[from[m]] = true
					else:
						found[from[i]] = true
						found[from[k]] = true
	return PackedInt32Array(found.keys())


## Where a way turns back on itself within a few meters.
static func _sharp(way: Dictionary) -> PackedInt32Array:
	const ARM := 12.0
	const MOST := 140.0
	var line: PackedVector2Array = way["line"]
	var n := line.size()
	var out := PackedInt32Array()
	for i in n:
		if not way["loop"] and (i == 0 or i == n - 1):
			continue
		var arms := []
		for step: int in [-1, 1]:
			var left := ARM
			var k := i
			var at := line[i]
			while left > 0.0:
				var next := posmod(k + step, n)
				if not way["loop"] and absi(next - k) > 1 or next == i:
					break
				var far := at.distance_to(line[next])
				at = at.move_toward(line[next], left)
				left -= far
				k = next
			arms.append(at)
		if absf(rad_to_deg((line[i] - arms[0]).angle_to(arms[1] - line[i]))) > MOST:
			out.append(i)
	return out


func _find_way(stops: PackedVector2Array, loop: bool, trace: PackedVector2Array, grounded: bool, avoid: Dictionary) -> Dictionary:
	if grounded and trace.is_empty():
		for e in kinds.size():
			if kinds[e] != GROUND and not (is_bridge(kinds[e]) and wides[e] >= FREEWAY):
				_star.set_point_weight_scale(edges[e * 2], OFF_GROUND)
				_star.set_point_weight_scale(edges[e * 2 + 1], OFF_GROUND)
	for id: int in avoid:
		_star.set_point_weight_scale(id, _star.get_point_weight_scale(id) * avoid[id])
	var ids := PackedInt32Array()
	var next := spots.size()
	var group := _shared_group(stops)
	for at in stops:
		var c := closest(at, 400.0, group)
		if c.is_empty():
			var alone := closest(at).is_empty()
			return {"error": ("NO STREET NEAR STOP %d" if alone else "CAN'T FIND THE WAY TO STOP %d. TRY ANOTHER STOP IN BETWEEN") % (ids.size() + 1)}
		var e: int = c[1]
		var a := edges[e * 2]
		var b := edges[e * 2 + 1]
		group = _group[a]
		_star.add_point(next, c[0])
		_star.connect_points(next, a)
		_star.connect_points(next, b)
		for end: int in [a, b]:
			_kind_of[Vector2i(end, next)] = kinds[e]
		ids.append(next)
		next += 1
	var near := _near(trace)
	if not trace.is_empty():
		for i in spots.size():
			_star.set_point_weight_scale(i, near.get(Vector2i((spots[i] / 12.0).floor()), 14.0))
	var path := PackedInt32Array()
	var used := PackedInt32Array()
	var legs := ids.size() if loop else ids.size() - 1
	for k in legs:
		var leg := _star.get_id_path(ids[k], ids[(k + 1) % ids.size()])
		if leg.is_empty():
			path.clear()
			break
		# Take a different way home where possible.
		if trace.is_empty():
			for id in leg.slice(1, -1):
				_star.set_point_weight_scale(id, 5.0)
				used.append(id)
			if grounded:
				# Nor back along the other side of the same avenue: two parts of a race need room for houses between them.
				for id in _beside(PackedInt32Array(Array(leg))):
					_star.set_point_weight_scale(id, 5.0)
					used.append(id)
		path.append_array(PackedInt32Array(Array(leg.slice(0, -1))))
		if k == legs - 1 and not loop:
			path.append(leg[-1])
	for id in used:
		_star.set_point_weight_scale(id, 1.0)
	if not trace.is_empty():
		for i in spots.size():
			_star.set_point_weight_scale(i, 1.0)
	for id: int in avoid:
		_star.set_point_weight_scale(id, 1.0)
	if grounded and trace.is_empty():
		for e in kinds.size():
			if kinds[e] != GROUND and not (is_bridge(kinds[e]) and wides[e] >= FREEWAY):
				_star.set_point_weight_scale(edges[e * 2], 1.0)
				_star.set_point_weight_scale(edges[e * 2 + 1], 1.0)
	_plain_weights()
	var result := {"error": "NO WAY THROUGH FROM HERE"}
	if not path.is_empty():
		result = _finish(_once(_without_spurs(path, loop), loop, ids), loop)
		# Stops that were left out because the only way there and back is the same road.
		result["missed"] = []
		for k in ids.size():
			var gap := INF
			var line: PackedVector2Array = result["line"]
			for i in line.size() - (0 if loop else 1):
				gap = minf(gap, stops[k].distance_to(Geometry2D.get_closest_point_to_segment(stops[k], line[i], line[(i + 1) % line.size()])))
			if gap > 400.0:
				result["missed"].append(k + 1)
	for id in ids:
		_star.remove_point(id)
		_kind_of.erase(id)
	return result


## The spots of the net within 35 m of a way.
func _beside(way: PackedInt32Array) -> PackedInt32Array:
	const NEAR := 35.0
	var cells := {}
	for k in way.size() - 1:
		var a := _star.get_point_position(way[k])
		var b := _star.get_point_position(way[k + 1])
		var many := maxi(ceili(a.distance_to(b) / 15.0), 1)
		for i in many + 1:
			var p := a.lerp(b, float(i) / many)
			cells.get_or_add(Vector2i((p / NEAR).floor()), PackedVector2Array()).append(p)
	var out := PackedInt32Array()
	for i in spots.size():
		var cell := Vector2i((spots[i] / NEAR).floor())
		var close := false
		for x in range(-1, 2):
			for y in range(-1, 2):
				for p: Vector2 in cells.get(cell + Vector2i(x, y), PackedVector2Array()):
					close = close or p.distance_squared_to(spots[i]) < NEAR * NEAR
		if close:
			out.append(i)
	return out


## No road can be driven twice, or the race would meet itself. Whatever lies between the first time and the second
## is left out, unless starting or finishing at the far end keeps more of the route.
func _once(path: PackedInt32Array, loop: bool, stops: PackedInt32Array, ends := true) -> PackedInt32Array:
	var street := {}   # a stop sits partway along a street, and both halves are that street
	for id in stops:
		var on := _star.get_point_connections(id)
		if on.size() == 2:
			street[id] = Vector2i(mini(on[0], on[1]), maxi(on[0], on[1]))
	for again in 200:
		var seen := {}
		var twice := Vector2i(-1, -1)
		var steps := path.size() if loop else path.size() - 1
		for i in steps:
			var a := path[i]
			var b := path[(i + 1) % path.size()]
			var key: Vector2i = street.get(a, street.get(b, Vector2i(mini(a, b), maxi(a, b))))
			# Going on past a stop is still the first time.
			if seen.has(key) and i - int(seen[key]) > 1 and not (loop and i == steps - 1 and int(seen[key]) == 0):
				twice = Vector2i(seen[key], i)
				break
			seen[key] = i
		if twice.x < 0:
			break
		var without := path.slice(0, twice.x + 1)
		without.append_array(path.slice(twice.y + 1))
		var inside := path.slice(twice.x + 1, twice.y + 1)
		if loop:
			path = without if _long(without) > _long(inside) else inside
		elif ends:
			var best := PackedInt32Array()
			for way: PackedInt32Array in [without, path.slice(twice.x + 1), path.slice(0, twice.y + 1)]:
				var clean := _once(way, false, stops, false)
				if _long(clean) > _long(best):
					best = clean
			return best
		else:
			path = without
		path = _without_spurs(path, loop)
	# A little ring that comes back to the same crossing leaves no room for a bridge over it.
	var i := 0
	while i < path.size():
		var last := path.rfind(path[i])
		if last > i:
			var ring := path.slice(i, last + 1)
			if _long(ring) < 320.0:
				ring = path.slice(0, i)
				ring.append_array(path.slice(last))
				path = ring
		i += 1
	return path


func _long(path: PackedInt32Array) -> float:
	var long := 0.0
	for i in path.size() - 1:
		long += _star.get_point_position(path[i]).distance_to(_star.get_point_position(path[i + 1]))
	return long


## Streets that every stop can reach. The nearest one to a stop may be a scrap that leads nowhere else.
## -1 leaves it to the first stop.
func _shared_group(stops: PackedVector2Array) -> int:
	var tried := {}
	for at in stops:
		var c := closest(at)
		if c.is_empty():
			return -1
		tried[_group[edges[c[1] * 2]]] = true
	if tried.size() == 1:
		return tried.keys()[0]
	var best := -1
	var least := INF
	for group: int in tried:
		var sum := 0.0
		for at in stops:
			var c := closest(at, 400.0, group)
			sum += INF if c.is_empty() else at.distance_to(c[0])
		if sum < least:
			least = sum
			best = group
	return best


## Weights around a drawn line: 1 on it, rising quickly with distance.
static func _near(trace: PackedVector2Array) -> Dictionary:
	var out := {}
	for i in trace.size() - 1:
		var steps := maxi(int(trace[i].distance_to(trace[i + 1]) / 12.0), 1)
		for s in steps:
			var at := trace[i].lerp(trace[i + 1], float(s) / steps)
			var cell := Vector2i((at / 12.0).floor())
			for x in range(-4, 5):
				for y in range(-4, 5):
					var d := Vector2(x, y).length() / 2.2
					var key := cell + Vector2i(x, y)
					out[key] = minf(out.get(key, 14.0), 1.0 + d * d * 2.4)
	return out


## Drops there-and-back detours, which appear when a stop sits just off the way.
static func _without_spurs(path: PackedInt32Array, loop: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	for id in path:
		if out.size() > 0 and out[-1] == id:
			continue
		if out.size() > 1 and out[-2] == id:
			out.remove_at(out.size() - 1)
			continue
		out.append(id)
	if loop:
		while out.size() > 3 and out[0] == out[-1]:
			out.remove_at(out.size() - 1)
		while out.size() > 4 and out[1] == out[-1]:
			out.remove_at(0)
		while out.size() > 4 and out[0] == out[-2]:
			out.remove_at(out.size() - 1)
	return out


func _finish(path: PackedInt32Array, loop: bool) -> Dictionary:
	var line := PackedVector2Array()
	var how := PackedByteArray()
	var long := 0.0
	for i in path.size():
		line.append(_star.get_point_position(path[i]))
		var n := path[(i + 1) % path.size()]
		how.append(_kind_of.get(Vector2i(mini(path[i], n), maxi(path[i], n)), GROUND) if loop or i < path.size() - 1 else GROUND)
		if loop or i < path.size() - 1:
			long += _star.get_point_position(path[i]).distance_to(_star.get_point_position(n))
	return {"line": line, "kinds": how, "length": long, "loop": loop, "ids": path}
