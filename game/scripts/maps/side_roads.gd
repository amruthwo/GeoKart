class_name SideRoads
extends RefCounted
## The streets around the race, joined up. A track file holds them as loose pieces, some of them cut off where the
## race passes. This finds which belong together, gives them proper junctions, and finds each loose end somewhere
## to go: up to the race's wall, over the race, or down to the ground. It runs when a track opens, so tracks made
## earlier get it too.

enum { TOWN, CONCRETE, COUNTRY, TOWN_PAD, COUNTRY_PAD, CROSSING }   ## what the shader paints, in UV2.y

const JOIN := 4.4            ## pieces that end this close together are one road
const CHUNK := 170.0
const LIFT := 0.16           ## how far streets lie above the ground
const CLEAR := 6.0           ## headroom over the race
const STEEP := 0.15          ## ramps down to the ground
const TALL_WALL := 4.0       ## anything higher stands on pillars instead of a solid bank
const RAIL := 0.8
const CLIMB := 0.3            ## streets on hillsides get no steeper than this, if filling up to FILL meters under them helps
const FILL := 5.0
const CLIFF := 0.75          ## no street goes up this
const STUB := 16.0           ## shorter scraps in midair are left out

class Road:
	var spots := PackedVector3Array()
	var half := PackedFloat32Array()
	var deck := PackedByteArray()      ## for each spot, whether the piece after it is a bridge
	var nodes: Array[int] = [-1, -1]
	var cut := [[], []]                ## left and right corners of an end that meets the race's wall
	var lip := [[], []]                ## corners of an end at a junction, seen from there
	var closed := [false, false]       ## ends in midair, behind a barrier
	var joined := [false, false]       ## ends in the side of another road
	var crossing := [false, false]
	var done := [false, false]         ## loose ends that have been seen to

	func length() -> float:
		var sum := 0.0
		for i in range(1, spots.size()):
			sum += spots[i].distance_to(spots[i - 1])
		return sum

	func flip() -> void:
		spots.reverse()
		half.reverse()
		deck.reverse()
		if deck.size() > 1:   # each mark belongs to the piece after its spot
			deck.append(deck[-1])
			deck.remove_at(0)
		nodes.reverse()
		cut.reverse()
		lip.reverse()
		closed.reverse()
		joined.reverse()
		done.reverse()
		crossing.reverse()

	func drop_last() -> void:
		spots.remove_at(spots.size() - 1)
		half.remove_at(half.size() - 1)
		deck.remove_at(deck.size() - 1)

	func add(p: Vector3, h: float, bridge: bool) -> void:
		if deck.size() > 0:
			deck[-1] = int(bridge)
		spots.append(p)
		half.append(h)
		deck.append(int(bridge))

class Chunk:
	var spots := PackedVector3Array()
	var ups := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()

var roads: Array[Road] = []
var mouths: Array[Vector3] = []             ## where streets meet the race
var pillars: Array[Transform3D] = []        ## posts one meter tall and wide, stretched to fit
var beams: Array[Transform3D] = []          ## what lies across the top of each pillar
var barriers: Array[Transform3D] = []       ## across the ends of closed roads, one meter wide, stretched to fit
var chunks := {}                            ## Vector2i: Chunk
var pads: Array[PackedVector3Array] = []
var _track: Track
var _corner := Vector2.ZERO                 ## the ground, copied to where it can be read quickly
var _cell := 1.0
var _cols := 0
var _rows := 0
var _tall := PackedFloat32Array()
var _bare := PackedByteArray()              ## 1 where no ground is drawn
var _reach := 0.0
var _hidden := PackedByteArray()            ## which samples of the race are in a tunnel
var _built := {}                            ## 4 m squares with a building on them
var _added := {}                            ## 16 m squares: x, z and half the width of new pieces
var _towns := {}                            ## 40 m squares with buildings around
var _at := PackedVector3Array()             ## where each node is
var _arms: Array[Array] = []                ## for each node, [road, which end]


static func make(track: Track) -> SideRoads:
	var s := SideRoads.new()
	s._track = track
	s._read_ground()
	s._reach = track.half_width + track.verge
	s._hidden = Ground.in_tunnel(track)
	s._find_buildings()
	s._join(track.city.get("streets", []))
	s._lay_down()
	s._drop_twins()
	for road in s.roads.duplicate():
		s._keep_clear(road, true)
	for turn in 3:   # a road can have two of them, and taking one away can leave another
		s._finish_ends()
	s._drop_islands()
	s._make_pads()
	s._smooth_out()
	for road in s.roads.duplicate():
		s._keep_clear(road)
	for road in s.roads:
		for e in 2:
			var tip := road.spots[0 if e == 0 else -1]
			if road.nodes[e] >= 0 and s._arms[road.nodes[e]].size() == 1 and road.cut[e].is_empty() and not road.joined[e] and tip.y - s._land(tip) > 1.0:
				road.closed[e] = true
		s._hug(road)
		s._draw(road)
	return s


## Height of the ground as it's drawn, or what was asked for past its edge.
func _land(p: Vector3) -> float:
	var x := (p.x - _corner.x) / _cell
	var z := (p.z - _corner.y) / _cell
	var c := floori(x)
	var r := floori(z)
	if c < 0 or r < 0 or c >= _cols - 1 or r >= _rows - 1:
		return p.y - LIFT
	var a := r * _cols + c
	if _bare[a]:
		return p.y - LIFT
	var u := x - c
	var v := z - r
	if u + v <= 1.0:
		return _tall[a] + (_tall[a + 1] - _tall[a]) * u + (_tall[a + _cols] - _tall[a]) * v
	var d := a + _cols + 1
	return _tall[d] + (_tall[d - 1] - _tall[d]) * (1.0 - u) + (_tall[a + 1] - _tall[d]) * (1.0 - v)


func _read_ground() -> void:
	var g: Dictionary = _track.city["ground"]
	_corner = Vector2(g["x"], g["z"])
	_cell = g["cell"]
	_cols = int(g["cols"])
	_tall = PackedFloat32Array(g["h"])
	_rows = _tall.size() / _cols
	_bare.resize(_tall.size())
	var kinds := PackedInt32Array(g.get("g", []))
	for i in kinds.size():
		if kinds[i] == 3:
			for k: int in [i, i - 1, i - _cols, i - _cols - 1]:
				if k >= 0:
					_bare[k] = 1


## Whether the race passes here in the open. Streets can lie right on top of its tunnels.
func _race_near(at: Vector2, reach: float, low := -INF, high := INF) -> bool:
	for i in _track._in_square(at):
		var c := _track.centers[i]
		if not _hidden[i] and c.y > low and c.y < high and Vector2(c.x, c.z).distance_squared_to(at) < reach * reach:
			return true
	return false


## The top of the race's tunnel under or around a spot, or -INF where there's none at about that height.
func _tunnel_top(at: Vector3, room: float) -> float:
	var top := -INF
	if not _hidden.has(1):
		return top
	var flat := Vector2(at.x, at.z)
	for i in _track._in_square(flat):
		var c := _track.centers[i]
		if _hidden[i] and at.y > c.y - 1.5 and Vector2(c.x, c.z).distance_squared_to(flat) < room * room:
			top = maxf(top, c.y + Ground.TALL + 0.3)
	return top


func _find_buildings() -> void:
	for b: Dictionary in _track.city.get("buildings", []):
		var p: Array = b["p"]
		var shape := PackedVector2Array()
		var low := Vector2(INF, INF)
		var high := -low
		for i in range(0, p.size(), 2):
			shape.append(Vector2(p[i], p[i + 1]))
			low = low.min(shape[-1])
			high = high.max(shape[-1])
		var c := Vector2i(((low + high) / 80.0).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				_towns[c + Vector2i(x, y)] = true
		for x in range(floori(low.x / 4.0), floori(high.x / 4.0) + 1):
			for y in range(floori(low.y / 4.0), floori(high.y / 4.0) + 1):
				_built[Vector2i(x, y)] = true


## Whether a spot is on one of the pieces added here. The rest were there when a track's things were placed.
func covers(at: Vector2) -> bool:
	var key := Vector2i((at / 16.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for p: Vector3 in _added.get(key + Vector2i(x, y), []):
				if Vector2(p.x, p.y).distance_to(at) < p.z:
					return true
	return false


## Remembers a new piece of road between two spots.
func _pave(a: Vector3, b: Vector3, half: float) -> void:
	var steps := maxi(ceili(a.distance_to(b) / 3.0), 1)
	for k in steps + 1:
		var p := a.lerp(b, float(k) / steps)
		if p.y - _land(p) > 4.0:
			continue
		var key := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
		if not _added.has(key):
			_added[key] = []
		_added[key].append(Vector3(p.x, p.z, half + 0.8))


func _in_town(p: Vector3) -> bool:
	return _towns.has(Vector2i(floori(p.x / 40.0), floori(p.z / 40.0)))


# --- Joining up
func _join(pieces: Array) -> void:
	var grid := {}
	var node_of := PackedInt32Array()     # two for each piece
	var count := PackedInt32Array()
	for s: Array in pieces:
		for e: int in [2, s.size() - 3]:
			var p := Vector3(s[e], s[e + 1], s[e + 2])
			var key := Vector2i(floori(p.x / JOIN), floori(p.z / JOIN))
			var best := -1
			var close := JOIN
			for x in range(-1, 2):
				for y in range(-1, 2):
					for n: int in grid.get(key + Vector2i(x, y), []):
						var gap := Vector2(_at[n].x - p.x, _at[n].z - p.z).length()
						if gap < close and absf(_at[n].y - p.y) < 2.2 and not (e != 2 and n == node_of[-1]):
							close = gap
							best = n
			if best < 0:
				best = _at.size()
				_at.append(p)
				count.append(1)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(best)
			else:
				count[best] += 1
				_at[best] += (p - _at[best]) / count[best]
			node_of.append(best)
	var at_node: Array[PackedInt32Array] = []
	at_node.resize(_at.size())
	for k in node_of.size():
		at_node[node_of[k]].append(k)
	var through := PackedByteArray()
	through.resize(_at.size())
	for n in _at.size():
		if at_node[n].size() == 2 and at_node[n][0] / 2 != at_node[n][1] / 2:
			through[n] = int(_leaving(pieces, at_node[n][0], n).dot(_leaving(pieces, at_node[n][1], n)) < 0.75)
	var used := PackedByteArray()
	used.resize(pieces.size())
	for turn in 2:
		# First from every end and junction, then whatever is left: loops without either.
		for k in node_of.size():
			if used[k / 2] or (turn == 0 and through[node_of[k]]):
				continue
			var road := Road.new()
			road.nodes[0] = node_of[k]
			var here := k
			while true:
				var s: Array = pieces[here / 2]
				used[here / 2] = 1
				_append(road, s, here % 2 == 1, _at[node_of[here]], _at[node_of[here ^ 1]])
				var n := node_of[here ^ 1]
				road.nodes[1] = n
				if not through[n]:
					break
				var next := at_node[n][0] if at_node[n][0] != (here ^ 1) else at_node[n][1]
				if used[next / 2]:
					break
				here = next
			if road.spots.size() > 1:
				roads.append(road)
	_arms.resize(_at.size())
	for road in roads:
		if road.nodes[0] == road.nodes[1] and through[road.nodes[0]]:
			road.nodes = [-1, -1]
			continue
		for e in 2:
			_arms[road.nodes[e]].append([road, e])


## Which way a piece heads away from a node.
func _leaving(pieces: Array, k: int, n: int) -> Vector2:
	var s: Array = pieces[k / 2]
	var i: int = 5 if k % 2 == 0 else s.size() - 6
	var way := Vector2(s[i] - _at[n].x, s[i + 2] - _at[n].z)
	if way.length() < 2.0:
		i = 2 if k % 2 else s.size() - 3
		way = Vector2(s[i] - _at[n].x, s[i + 2] - _at[n].z)
	return way.normalized()


func _append(road: Road, s: Array, backward: bool, from: Vector3, to: Vector3) -> void:
	var half: float = s[0] / 2.0
	var bridge := int(s[1]) == 2
	if road.spots.is_empty():
		road.add(from, half, bridge)
	else:
		road.half[-1] = (road.half[-1] + half) / 2.0
	road.deck[-1] = int(bridge)
	var count := (s.size() - 2) / 3
	for i in range(1, count - 1):
		var at := 2 + 3 * (count - 1 - i if backward else i)
		var p := Vector3(s[at], s[at + 1], s[at + 2])
		if p.distance_squared_to(road.spots[-1]) > 4.0 and p.distance_squared_to(to) > 4.0:
			road.add(p, half, bridge)
	road.add(to, half, bridge)


## Streets follow the ground as it's drawn, which can be lower beside the race than when the track was made.
func _lay_down() -> void:
	for road in roads:
		for i in road.spots.size():
			var p := road.spots[i]
			var over := p.y - _land(p)
			if over < 1.0 and not road.deck[i] and not (i > 0 and road.deck[i - 1]):
				p.y = _land(p) + LIFT
				road.spots[i] = p
	# Raised roads rise and fall gently, whatever the ground below does.
	for road in roads:
		for turn in 6:
			for i in range(1, road.spots.size() - 1):
				if road.spots[i].y - _land(road.spots[i]) > 1.0:
					var level := (road.spots[i - 1].y + road.spots[i + 1].y) / 2.0
					road.spots[i].y = lerpf(road.spots[i].y, level, 0.5)
	_ease()
	for n in _at.size():
		if not _arms[n].is_empty():
			var sum := 0.0
			for arm: Array in _arms[n]:
				sum += (arm[0] as Road).spots[0 if arm[1] == 0 else -1].y
			_at[n].y = sum / _arms[n].size()


## Fills in dips, so streets climb evenly instead of following every step in the ground.
func _ease() -> void:
	var most := {}
	for road in roads:
		var top := PackedFloat32Array()
		for p in road.spots:
			top.append(p.y if _race_near(Vector2(p.x, p.z), _reach + 4.0, p.y - 1.0) else maxf(p.y, _land(p) + FILL))
		most[road] = top
	for turn in 4:
		for road in roads:
			var top: PackedFloat32Array = most[road]
			var count := road.spots.size()
			for way: int in [1, -1]:
				for k in range(1, count):
					var i := k if way == 1 else count - 1 - k
					var from := road.spots[i - way]
					var p := road.spots[i]
					p.y = maxf(p.y, minf(from.y - CLIMB * Vector2(p.x - from.x, p.z - from.z).length(), top[i]))
					road.spots[i] = p
		for arms in _arms:
			var high := -INF
			for arm: Array in arms:
				high = maxf(high, (arm[0] as Road).spots[0 if arm[1] == 0 else -1].y)
			for arm: Array in arms:
				var i := 0 if arm[1] == 0 else (arm[0] as Road).spots.size() - 1
				(arm[0] as Road).spots[i].y = minf(high, maxf(most[arm[0]][i], (arm[0] as Road).spots[i].y))


func _is_cliff(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) > maxf(1.5, CLIFF * Vector2(a.x - b.x, a.z - b.z).length())


## Whether a road takes up space the race needs, anywhere between two spots.
func _blocks_race(a: Vector3, b: Vector3, half: float) -> bool:
	var long := a.distance_to(b)
	for k in maxi(ceili(long / 2.0), 1) + 1:
		var p := a.lerp(b, k / maxf(ceilf(long / 2.0), 1.0))
		if _tunnel_top(p, _reach + half + 0.6) > p.y - 0.5:
			return true
	if not _race_near(Vector2(a.x + b.x, a.z + b.z) / 2.0, minf(_reach + half + long / 2.0, 64.0), minf(a.y, b.y) - 5.0, maxf(a.y, b.y) + 1.0):
		return false
	for k in maxi(ceili(long / 2.0), 1) + 1:
		var p := a.lerp(b, k / maxf(ceilf(long / 2.0), 1.0))
		if _race_near(Vector2(p.x, p.z), _track.half_width + half, p.y - 4.4, p.y + 0.3):
			return true
	return false


## Cuts a road short, or in two, where it would block the race or go over a cliff.
func _keep_clear(road: Road, cliffs := false) -> void:
	for i in road.spots.size() - 1:
		if not ((cliffs and _is_cliff(road.spots[i], road.spots[i + 1])) or _blocks_race(road.spots[i], road.spots[i + 1], road.half[i])) or (i == road.spots.size() - 2 and not road.cut[1].is_empty()) or (i == 0 and not road.cut[0].is_empty()):
			continue
		var rest := Road.new()
		rest.spots = road.spots.slice(i + 1)
		rest.half = road.half.slice(i + 1)
		rest.deck = road.deck.slice(i + 1)
		rest.nodes = [_at.size(), road.nodes[1]]
		_at.append(rest.spots[0])
		_arms.append([[rest, 0]])
		if road.nodes[1] >= 0:
			for arm: Array in _arms[road.nodes[1]]:
				if arm[0] == road and arm[1] == 1:
					arm[0] = rest
		rest.cut[1] = road.cut[1]
		rest.lip[1] = road.lip[1]
		rest.closed = [rest.spots[0].y - _land(rest.spots[0]) > 1.0, road.closed[1]]
		rest.joined = [false, road.joined[1]]
		rest.crossing[1] = road.crossing[1]
		road.spots = road.spots.slice(0, i + 1)
		road.half = road.half.slice(0, i + 1)
		road.deck = road.deck.slice(0, i + 1)
		road.nodes[1] = _at.size()
		_at.append(road.spots[-1])
		_arms.append([[road, 1]])
		road.cut[1] = []
		road.lip[1] = []
		road.joined[1] = false
		road.crossing[1] = false
		road.closed[1] = road.spots[-1].y - _land(road.spots[-1]) > 1.0
		roads.append(rest)
		if road.spots.size() < 2:
			_leave_out(road)
		if rest.spots.size() > 1:
			_keep_clear(rest, cliffs)
		else:
			_leave_out(rest)
		return


## Adds spots where the ground bends between two others, so it never pokes through the road.
## The map gives streets as straight pieces with corners between them. This rounds those off.
func _smooth_out() -> void:
	# A street that ends in the side of another needs that side to stay where it is.
	var held := {}
	for road in roads:
		for e in 2:
			if road.joined[e]:
				var tip := road.spots[0 if e == 0 else -1]
				held[Vector2i(floori(tip.x / 6.0), floori(tip.z / 6.0))] = true
	for road in roads:
		_thin(road)
		_round(road, held)


## Leaves out spots that hardly bend the road. They only make it wobble.
func _thin(road: Road) -> void:
	var i := 1
	while i < road.spots.size() - 1:
		var a := road.spots[i - 1]
		var b := road.spots[i]
		var c := road.spots[i + 1]
		var long := Vector2(c.x - a.x, c.z - a.z)
		var part := Vector2(b.x - a.x, b.z - a.z)
		var share := clampf(part.dot(long) / maxf(long.length_squared(), 0.01), 0.0, 1.0)
		var level := absf(b.y - lerpf(a.y, c.y, share)) < 0.3 and absf(road.half[i] - lerpf(road.half[i - 1], road.half[i + 1], share)) < 0.3
		if level and part.distance_to(long * share) < 0.5 and long.length() < 60.0 and road.deck[i] == road.deck[i - 1]:
			road.spots.remove_at(i)
			road.half.remove_at(i)
			road.deck.remove_at(i)
		else:
			i += 1


func _round(road: Road, held: Dictionary) -> void:
	var n := road.spots.size()
	if n < 3:
		return
	var spots := PackedVector3Array([road.spots[0]])
	var half := PackedFloat32Array([road.half[0]])
	var deck := PackedByteArray([road.deck[0]])
	for i in range(1, n - 1):
		var b := road.spots[i]
		var before := road.spots[i - 1] - b
		var after := road.spots[i + 1] - b
		var turn := absf(Vector2(-before.x, -before.z).angle_to(Vector2(after.x, after.z)))
		var near := false
		for x in range(-1, 2):
			for y in range(-1, 2):
				near = near or held.has(Vector2i(floori(b.x / 6.0) + x, floori(b.z / 6.0) + y))
		var room := minf(minf(before.length(), after.length()) * 0.46, 16.0)
		# Bridges over the race, and the ramps to them, were measured to clear it as they are.
		near = near or ((road.deck[i] == 1 or road.deck[i - 1] == 1 or b.y - _land(b) > 1.0) and _race_near(Vector2(b.x, b.z), _reach + 30.0))
		if turn < 0.06 or near or room < 0.6:
			spots.append(b)
			half.append(road.half[i])
			deck.append(road.deck[i])
			continue
		var from := b + before.normalized() * room
		var to := b + after.normalized() * room
		var steps := clampi(ceili(turn / 0.16), 2, 10)
		for k in steps + 1:
			var t := float(k) / steps
			spots.append(from.lerp(b, t).lerp(b.lerp(to, t), t))
			half.append(road.half[i])
			deck.append(road.deck[i - 1] if t < 0.5 else road.deck[i])
	spots.append(road.spots[-1])
	half.append(road.half[-1])
	deck.append(road.deck[-1])
	road.spots = spots
	road.half = half
	road.deck = deck


func _hug(road: Road) -> void:
	var i := 0
	var added := 0
	while i < road.spots.size() - 1 and added < 400:
		var a := road.spots[i]
		var b := road.spots[i + 1]
		var long := a.distance_to(b)
		if road.deck[i] or long < 1.6 or a.y - _land(a) > 0.8 or b.y - _land(b) > 0.8:
			i += 1
			continue
		var side := Vector3(a.z - b.z, 0, b.x - a.x).normalized() * road.half[i] * 0.9
		var worst := 0.07
		var at := 0.0
		for t: float in [0.25, 0.5, 0.75]:
			var p := a.lerp(b, t)
			for off: Vector3 in [Vector3.ZERO, side, -side]:
				var line := lerpf(_land(a + off), _land(b + off), t)
				var over := _land(p + off) - line
				if over > worst:
					worst = over
					at = t
		if at == 0.0:
			i += 1
			continue
		var spot := a.lerp(b, at)
		spot.y = _land(spot) + LIFT
		road.spots.insert(i + 1, spot)
		road.half.insert(i + 1, lerpf(road.half[i], road.half[i + 1], at))
		road.deck.insert(i + 1, 0)
		added += 1


# --- Loose ends
func _finish_ends() -> void:
	var high := []
	var low := []
	var todo := range(_at.size())
	while not todo.is_empty():
		var n: int = todo.pop_back()
		if _arms[n].size() != 1:
			continue
		var road: Road = _arms[n][0][0]
		if _arms[n][0][1] == 0:
			_turn(road)
		if road in high or road in low:
			_turn(road)   # one end at a time
			continue
		if road.done[1]:
			continue
		road.done[1] = true
		if road.length() < STUB * 0.7 and _arms[road.nodes[0]].size() == 1:
			_leave_out(road)
			continue
		if _meet_race(road):
			continue
		if road.spots[-1].y - _land(road.spots[-1]) < 1.4:
			low.append(road)
		elif road.length() < STUB:
			todo.append(_leave_out(road))   # a scrap of something the race replaced
		else:
			high.append(road)
	_pair_up(high, 75.0)
	_pair_up(low, 30.0)
	var near := {}
	for road in roads:
		for p in road.spots:
			var key := Vector2i(floori(p.x / 28.0), floori(p.z / 28.0))
			if not near.has(key):
				near[key] = []
			near[key].append([p, road])
	for road: Road in low:
		if road == null or not road in roads:
			continue
		if _arms[road.nodes[1]].size() != 1:
			_turn(road)
		if _arms[road.nodes[1]].size() == 1 and road.cut[1].is_empty() and not road.joined[1] and not _meet_race(road, 45.0):
			_join_side(road, near, false)
	while not high.is_empty():
		var road: Road = high.pop_back()
		if road == null or not road in roads:
			continue
		if _arms[road.nodes[1]].size() != 1:
			_turn(road)
		if _come_down(road) or _join_side(road, near):
			continue
		# Try again from further back, where there may be more room.
		var whole := [road.spots.duplicate(), road.half.duplicate(), road.deck.duplicate()]
		var long := road.length()
		var down := false
		while not down and road.spots.size() > 3 and road.length() > STUB:
			road.drop_last()
			down = _come_down(road)
		if down:
			continue
		road.spots = whole[0]
		road.half = whole[1]
		road.deck = whole[2]
		if long > 45.0:
			road.closed[1] = true
			continue
		var n := _leave_out(road)
		if _arms[n].size() == 1:
			var next: Road = _arms[n][0][0]
			if next.nodes[0] == n:
				_turn(next)
			next.done[1] = false


## Big roads are mapped as two or more lines, one for each way. Drawn as wide as streets are here they would lie
## on top of each other, so only the longest of them stays.
func _drop_twins() -> void:
	var near := {}
	var order := roads.duplicate()
	for road: Road in order:
		for i in range(1, road.spots.size()):
			var a := road.spots[i - 1]
			var b := road.spots[i]
			var way := Vector2(b.x - a.x, b.z - a.z).normalized()
			for k in maxi(ceili(a.distance_to(b) / 6.0), 1):
				var p := a.lerp(b, k * 6.0 / maxf(a.distance_to(b), 6.0))
				var key := Vector2i(floori(p.x / 12.0), floori(p.z / 12.0))
				if not near.has(key):
					near[key] = []
				near[key].append([p, way, road])
	var long := {}
	for road: Road in order:
		long[road] = road.length()
	order.sort_custom(func(a: Road, b: Road) -> bool: return long[a] < long[b])
	var gone := {}
	for road: Road in order:
		if long[road] < 24.0:
			continue
		var beside := 0
		var all := 0
		for i in range(1, road.spots.size()):
			var p := (road.spots[i - 1] + road.spots[i]) / 2.0
			var way := Vector2(road.spots[i].x - road.spots[i - 1].x, road.spots[i].z - road.spots[i - 1].z).normalized()
			all += 1
			beside += int(_has_twin(road, p, way, near, gone, long))
		if beside >= all * 0.6:
			gone[road] = true
			_leave_out(road)


func _has_twin(road: Road, p: Vector3, way: Vector2, near: Dictionary, gone: Dictionary, long: Dictionary) -> bool:
	var key := Vector2i(floori(p.x / 12.0), floori(p.z / 12.0))
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other: Array in near.get(key + Vector2i(x, y), []):
				if other[2] == road or gone.has(other[2]) or long[other[2]] < long[road] or absf(way.dot(other[1])) < 0.94 or absf(other[0].y - p.y) > 2.0:
					continue
				var gap := Vector2(other[0].x - p.x, other[0].z - p.z)
				if absf(gap.cross(way)) < (road.half[0] + other[2].half[0]) * 2.2 and absf(gap.dot(way)) < 7.0:
					return true
	return false


## Takes a road away. Returns the junction it came from.
func _leave_out(road: Road) -> int:
	roads.erase(road)
	for n in road.nodes:
		_arms[n] = _arms[n].filter(func(arm: Array) -> bool: return arm[0] != road)
	return road.nodes[0]


## Leaves out spurs too short to be streets, then any small group of roads that connects to nothing else.
func _drop_islands() -> void:
	for road in roads.duplicate():
		for e in 2:
			if road in roads and _is_loose(road, e) and road.length() < 11.0:
				_leave_out(road)
	var seen := {}
	for start in roads.duplicate():
		if seen.has(start):
			continue
		seen[start] = true
		var group: Array[Road] = [start]
		var long := 0.0
		var meets := 0
		var k := 0
		while k < group.size():
			var road := group[k]
			k += 1
			long += road.length()
			meets += int(not road.cut[0].is_empty()) + int(not road.cut[1].is_empty()) + 2 * int(road.joined[0] or road.joined[1])
			for n in road.nodes:
				for arm: Array in _arms[n]:
					if not seen.has(arm[0]):
						seen[arm[0]] = true
						group.append(arm[0])
		if long < (110.0 if meets == 0 else 45.0 if meets == 1 else 14.0):
			for road in group:
				_leave_out(road)


## Swaps which end of a road comes first.
func _turn(road: Road) -> void:
	road.flip()
	for n in road.nodes:
		if n >= 0:
			for arm: Array in _arms[n]:
				if arm[0] == road:
					arm[1] = 0 if road.nodes[0] == n else 1


## Two ends that face each other were one road, until the race came between them.
func _pair_up(ends: Array, reach: float) -> void:
	var tips := PackedVector3Array()
	var ways := PackedVector2Array()
	for road: Road in ends:
		tips.append(road.spots[-1])
		ways.append(_heading(road))
	for i in ends.size():
		var a: Road = ends[i]
		if a == null or _arms[a.nodes[1]].size() != 1:
			continue
		var best := -1
		var close := reach
		for j in range(i + 1, ends.size()):
			if absf(tips[j].x - tips[i].x) > close or absf(tips[j].z - tips[i].z) > close:
				continue
			var b: Road = ends[j]
			if b == null or b == a or a.nodes[1] == b.nodes[1] or _arms[b.nodes[1]].size() != 1:
				continue
			var gap := tips[j] - tips[i]
			var flat := Vector2(gap.x, gap.z)
			if flat.length() < close and flat.length() > 1.0 and absf(gap.y) < 0.2 * flat.length() + 1.0 and ways[i].dot(flat.normalized()) > 0.9 and ways[j].dot(-flat.normalized()) > 0.9:
				close = flat.length()
				best = j
		if best >= 0 and _bridge(a, ends[best], reach > 40.0):
			ends[i] = null
			ends[best] = null


## Leads an end into the side of a road next to it.
func _join_side(road: Road, near: Dictionary, bridge := true) -> bool:
	var p := road.spots[-1]
	var way := _heading(road)
	var close := 28.0
	var found := Vector3.INF
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other: Array in near.get(Vector2i(floori(p.x / 28.0) + x, floori(p.z / 28.0) + y), []):
				var q: Vector3 = other[0]
				var flat := Vector2(q.x - p.x, q.z - p.z)
				if other[1] != road and flat.length() < close and flat.length() > 2.0 and absf(q.y - p.y) < 0.2 * flat.length() + 0.5 and flat.normalized().dot(way) > 0.88:
					close = flat.length()
					found = q
	if found == Vector3.INF or _race_near(Vector2(found.x + p.x, found.z + p.z) / 2.0, _reach + road.half[-1], p.y - CLEAR, p.y + 6.0):
		return false
	var half := road.half[-1]
	var out := Vector3(way.x, 0, way.y) * close * 0.5
	for t: float in [0.33, 0.66, 1.0]:
		road.add(p.bezier_interpolate(p + out, found - out * 0.4, found, t) - Vector3.UP * 0.05 * t, half, bridge)
	road.joined[1] = true
	return true


func _heading(road: Road) -> Vector2:
	var way := Vector2.ZERO
	var last := road.spots[-1]
	for i in range(road.spots.size() - 2, -1, -1):
		way = Vector2(last.x - road.spots[i].x, last.z - road.spots[i].z)
		if way.length() > 5.0:
			break
	return way.normalized()


## Carries a street on to the race's wall, if it was about to get there.
func _meet_race(road: Road, room := 14.0) -> bool:
	var from := road.spots[-1]
	var here := Vector2(from.x, from.z)
	var half := road.half[-1]
	if not _race_near(here, _reach + half + room, from.y - 3.5, from.y + 3.5):
		return false
	var toward := (_track.closest(here) - here).normalized()
	for share: float in [0.0, 0.35, 0.7]:
		# Streets beside the race bend toward it a little.
		var way := _heading(road).lerp(toward, share).normalized()
		if way.dot(toward) < 0.45:
			continue
		var side := Vector2(-way.y, way.x) * half
		var ends := []
		for edge: Vector2 in [here - side, here + side]:
			var run := -4.0
			while run > -12.0 and _race_near(edge + way * run, _reach + 0.3, from.y - 7.0, from.y + 7.0):
				run -= 0.5
			while run < room + 1.0 and not _race_near(edge + way * run, _reach + 0.3, from.y - 7.0, from.y + 7.0):
				run += 0.5
			if run < room + 1.0 and run > -12.0:
				ends.append(edge + way * run)
		if ends.size() < 2:
			continue
		var middle: Vector2 = (ends[0] + ends[1]) / 2.0
		var blocked := false
		for t: float in ([0.5] if room < 20.0 else [0.2, 0.35, 0.5, 0.65, 0.8]):
			blocked = blocked or _built.has(Vector2i((here.lerp(middle, t) / 4.0).floor()))
		if blocked or from.y - _land(from) < 1.0 and _is_steep(here, middle):
			continue
		var wall := from.y
		var close := INF
		for i in _track._in_square(middle):
			var c := _track.centers[i]
			var gap := Vector2(c.x, c.z).distance_squared_to(middle)
			if gap < close and not _hidden[i] and absf(c.y - from.y) < 7.0:
				close = gap
				wall = c.y
		var high := from.y - _land(from) > 1.0
		if high and absf(wall - from.y) > 0.25 * here.distance_to(middle) + 0.6:
			continue
		var corners := []
		for e: Vector2 in ends:
			var p := Vector3(e.x, wall - 0.1, e.y)
			if not high:
				p.y = minf(_land(p) + LIFT, wall)
			corners.append(p)
		var last := Vector3(middle.x, (corners[0].y + corners[1].y) / 2.0, middle.y)
		if _tunnel_top(last, _reach + half) > last.y - 0.5:
			continue   # right beside a tunnel's mouth it would end up inside
		# Leave out what lies past the wall.
		while road.spots.size() > 2 and Vector2(road.spots[-1].x - middle.x, road.spots[-1].z - middle.y).dot(way) > -2.0:
			road.drop_last()
		road.add(last, half, high)
		_pave(road.spots[-2], last, half)
		road.cut[1] = corners
		mouths.append(last)
		return true
	return false


## Whether the ground between two spots is steeper anywhere than a road could be. Laid over it, one looks folded.
func _is_steep(a: Vector2, b: Vector2) -> bool:
	const RUN := 4.0
	const MOST := 0.33
	var steps := maxi(ceili(a.distance_to(b) / RUN), 1)
	var before := _land(Vector3(a.x, 0.0, a.y))     # the height passed in only matters past the edge of the land
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		var now := _land(Vector3(p.x, before - LIFT, p.y))
		if absf(now - before) > MOST * maxf(a.distance_to(b) / steps, 1.0) + 0.15:
			return true
		before = now
	return false


## Joins two ends with a bridge, high enough for the race to pass below.
func _bridge(a: Road, b: Road, high: bool) -> bool:
	var from := a.spots[-1]
	var to := b.spots[-1]
	var gap := Vector2(from.x, from.z).distance_to(Vector2(to.x, to.z))
	var steps := maxi(ceili(gap / 6.0), 2)
	var out := _heading(a) * gap / 3.0
	var into := _heading(b) * gap / 3.0
	var spots := PackedVector3Array()
	var rise := 0.0
	var wide := maxf(a.half[-1], b.half[-1])
	for k in steps + 1:
		var t := float(k) / steps
		var flat := Vector2(from.x, from.z).bezier_interpolate(Vector2(from.x, from.z) + out, Vector2(to.x, to.z) + into, Vector2(to.x, to.z), t)
		var p := Vector3(flat.x, lerpf(from.y, to.y, t), flat.y)
		if not high:
			p.y = _land(p) + LIFT
			if _race_near(flat, _reach + wide) or _built.has(Vector2i((flat / 4.0).floor())):
				return false
		spots.append(p)
		for i in _track._in_square(flat) if high else PackedInt32Array():
			var c := _track.centers[i]
			if not _hidden[i] and absf(c.y - p.y) < 14.0 and Vector2(c.x - p.x, c.z - p.z).length() < _reach + wide:
				if c.y - p.y > 3.0:
					return false   # the race is on a bridge of its own here
				rise = maxf(rise, c.y + CLEAR - p.y)
	if rise > 0.0:
		# Both sides climb a little earlier. Each has to come back down before its next junction.
		for road: Road in [a, b]:
			if rise / maxf(road.length(), 1.0) > 0.22:
				return false
		for road: Road in [a, b]:
			var long := minf(road.length(), rise / 0.12)
			var run := 0.0
			for i in range(road.spots.size() - 1, -1, -1):
				if i < road.spots.size() - 1:
					run += road.spots[i].distance_to(road.spots[i + 1])
				var share := 1.0 - run / long
				if share <= 0.0:
					break
				road.spots[i] += Vector3.UP * rise * smoothstep(0.0, 1.0, share)
	for k in range(1, steps):
		_pave(spots[k - 1], spots[k + 1], wide)
		a.add(spots[k] + Vector3.UP * rise, lerpf(a.half[-1], b.half[-1], float(k) / steps), high)
	var was: int = a.nodes[1]
	var gone: int = b.nodes[1]
	b.flip()
	for i in b.spots.size():
		a.add(b.spots[i], b.half[i], high if i == 0 else bool(b.deck[i - 1]))
	a.deck[-1] = b.deck[-1]
	a.cut[1] = b.cut[1]
	a.closed[1] = b.closed[1]
	a.joined[1] = b.joined[1]
	a.done[1] = b.done[1]
	_arms[was] = []
	_arms[gone] = []
	a.nodes[1] = b.nodes[1]
	if b.nodes[1] >= 0:
		for arm: Array in _arms[b.nodes[1]]:
			if arm[0] == b:
				arm[0] = a
				arm[1] = 1
	roads.erase(b)
	return true


## Leads a road that stops in midair down to the ground, bending away from whatever is in its way.
func _come_down(road: Road) -> bool:
	var half := road.half[-1]
	for turn: float in [0.0, 0.016, -0.016, 0.032, -0.032, 0.05, -0.05]:
		var p := road.spots[-1]
		var way := _heading(road)
		var path := PackedVector3Array()
		var ok := false
		var slope := 0.05
		for k in 22:
			way = way.rotated(turn * 5.0)
			slope = minf(slope + 0.05, STEEP)
			p += Vector3(way.x * 5.0, -slope * 5.0, way.y * 5.0)
			var land := _land(p)
			var at := Vector2(p.x, p.z)
			if _race_near(at, _reach + half + 1.0, p.y - CLEAR, p.y + 7.0) or _built.has(Vector2i((at / 4.0).floor())) or land == p.y - LIFT:
				break
			if p.y <= land + LIFT + 0.3:
				p.y = land + LIFT
				path.append(p)
				ok = true
				break
			path.append(p)
		if ok:
			for spot in path:
				_pave(road.spots[-1], spot, half)
				road.add(spot, half, false)
			return true
	return false


# --- Junctions
func _make_pads() -> void:
	for n in _at.size():
		if _arms[n].size() > 1:
			_make_pad(n)


## Where a road is this far from one of its ends.
static func _along(road: Road, e: int, run: float) -> Vector3:
	var count := road.spots.size()
	for i in range(1, count):
		var a := road.spots[i - 1 if e == 0 else count - i]
		var b := road.spots[i if e == 0 else count - 1 - i]
		var step := a.distance_to(b)
		if step >= run or i == count - 1:
			return a.lerp(b, clampf(run / maxf(step, 0.01), 0.0, 1.0))
		run -= step
	return road.spots[0]


func _make_pad(n: int) -> void:
	var center := _at[n]
	var arms := []
	for arm: Array in _arms[n]:
		var road: Road = arm[0]
		var p := _along(road, arm[1], 5.0)
		var way := Vector2(p.x - center.x, p.z - center.z).normalized()
		arms.append([way.angle(), road, arm[1], way, road.half[0 if arm[1] == 0 else -1], 0.0])
	arms.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var count := arms.size()
	for i in count:
		var a: Array = arms[i]
		var b: Array = arms[(i + 1) % count]
		var angle := fposmod(b[0] - a[0], TAU)
		if angle < 2.9 and angle > 0.05:
			a[5] = maxf(a[5], (b[4] + a[4] * cos(angle)) / sin(angle))
			b[5] = maxf(b[5], (a[4] + b[4] * cos(angle)) / sin(angle))
	var town := _in_town(center)
	for a: Array in arms:
		var road: Road = a[1]
		var most := road.length() * (0.4 if _arms[road.nodes[0]].size() > 1 and _arms[road.nodes[1]].size() > 1 else 0.7) if road.nodes[1] >= 0 and road.nodes[0] >= 0 else 15.0
		a[5] = minf(clampf(a[5] + 1.6, a[4] * 0.7, 15.0), most)
		_trim(road, a[2], a[5])
		road.crossing[a[2]] = town and count > 2 and a[4] > 2.4 and road.length() > 12.0
	# The outline: across each arm, then around the corner to the next.
	var ring := PackedVector3Array()
	var open := PackedByteArray()        # 1 where a road leads on
	for i in count:
		var a: Array = arms[i]
		var b: Array = arms[(i + 1) % count]
		var from := _corners(a[1], a[2])
		var to := _corners(b[1], b[2])
		ring.append(from[0])
		open.append(1)
		var p: Vector3 = from[1]
		var q: Vector3 = to[0]
		var bend := (p + q) / 2.0
		var meet: Variant = Geometry2D.line_intersects_line(Vector2(p.x, p.z), a[3], Vector2(q.x, q.z), b[3])
		if meet != null:
			var m: Vector2 = meet
			if (m - Vector2(p.x, p.z)).dot(a[3]) < 0.1 and m.distance_to(Vector2(center.x, center.z)) < 20.0:
				bend = Vector3(m.x, bend.y, m.y)
		for k in 4:
			var t := k / 4.0
			ring.append(p.lerp(bend, t).lerp(bend.lerp(q, t), t))
			open.append(0)
	# Arms close together can overlap past the junction. Their corners meet halfway instead of crossing.
	for i in count:
		var p := ring[i * 5 + 1]
		var next := (i * 5 + 5) % ring.size()
		var q := ring[next]
		if fposmod(arms[(i + 1) % count][0] - arms[i][0], TAU) < 2.9 and Vector2(p.x - center.x, p.z - center.z).cross(Vector2(q.x - center.x, q.z - center.z)) < 0.0:
			for k in range(1, 5):
				ring[i * 5 + k] = (p + q) / 2.0
			ring[next] = (p + q) / 2.0
	pads.append(ring)
	var high := center.y - _land(center) > 1.0
	var graded := false
	if not high:
		for i in ring.size():
			ring[i].y = maxf(ring[i].y, _land(ring[i]) + LIFT)
		graded = _grade(ring)
		if graded:
			var sum := 0.0
			for p in ring:
				sum += p.y
			center.y = sum / ring.size()
	for i in count:
		var road: Road = arms[i][1]
		var e: int = arms[i][2]
		road.lip[e] = [ring[i * 5], ring[i * 5 + 1]]
		road.spots[0 if e == 0 else -1].y = (ring[i * 5].y + ring[i * 5 + 1].y) / 2.0
	var kind := float(TOWN_PAD if town else COUNTRY_PAD)
	for i in ring.size():
		var p := ring[i]
		var q := ring[(i + 1) % ring.size()]
		var flat := Vector2(q.x - p.x, q.z - p.z)
		if flat.length() < 0.05:
			continue
		var off := 0.0 if open[i] else absf(flat.normalized().cross(Vector2(center.x - p.x, center.z - p.z)))
		var paint := Vector2(off if not open[i] else 50.0, kind)
		_triangle(center, p, q, Vector3.UP, Vector2.ZERO, Vector2(off, 0), Vector2(off, 0), paint)
		if graded and not open[i] and maxf(p.y - _land(p), q.y - _land(q)) > 0.4:
			_edge(p, q, Vector3(flat.y, 0, -flat.x).normalized() * (1.0 if Vector3(flat.y, 0, -flat.x).dot(p - center) > 0.0 else -1.0), false)
		if high and not open[i]:
			_edge(p, q, Vector3(flat.y, 0, -flat.x).normalized() * (1.0 if Vector3(flat.y, 0, -flat.x).dot(p - center) > 0.0 else -1.0), true)
	if high:
		_pillar(center, 0.0, Vector2.RIGHT)


## Evens out a junction on bumpy ground: one flat slope along the hillside, high enough that no ground shows through.
func _grade(ring: PackedVector3Array) -> bool:
	var middle := Vector3.ZERO
	for p in ring:
		middle += p / ring.size()
	var lean := Vector2.ZERO
	var wide := Vector2(0.01, 0.01)
	for p in ring:
		lean += Vector2(p.x - middle.x, p.z - middle.z) * (p.y - middle.y)
		wide += Vector2(p.x - middle.x, p.z - middle.z) * Vector2(p.x - middle.x, p.z - middle.z)
	lean = (lean / wide).limit_length(0.55)
	var up := _land(middle) + LIFT - middle.y
	var rough := 0.0
	for p in ring:
		var off := p.y - middle.y - lean.dot(Vector2(p.x - middle.x, p.z - middle.z))
		up = maxf(up, off)
		rough = maxf(rough, absf(off))
		var inner := p.lerp(middle, 0.5)
		up = maxf(up, _land(inner) + LIFT - middle.y - lean.dot(Vector2(inner.x - middle.x, inner.z - middle.z)))
	if maxf(rough, up) < 0.15:
		return false
	for i in ring.size():
		ring[i].y = middle.y + up + lean.dot(Vector2(ring[i].x - middle.x, ring[i].z - middle.z))
	return true


## Takes this much off one end.
func _trim(road: Road, e: int, run: float) -> void:
	if e == 0:
		road.flip()
	while road.spots.size() > 2 and road.spots[-1].distance_to(road.spots[-2]) <= run + 0.8:
		run = maxf(run - road.spots[-1].distance_to(road.spots[-2]), 0.0)
		road.drop_last()
	road.spots[-1] = road.spots[-1].move_toward(road.spots[-2], minf(run, road.spots[-1].distance_to(road.spots[-2]) * 0.8))
	if e == 0:
		road.flip()


## The two corners of an end, in the order they come going around the junction it leads out of.
func _corners(road: Road, e: int) -> Array[Vector3]:
	var p := road.spots[0 if e == 0 else -1]
	var q := road.spots[1 if e == 0 else -2]
	var way := Vector2(q.x - p.x, q.z - p.z).normalized()
	var side := Vector3(-way.y, 0, way.x) * road.half[0 if e == 0 else -1]
	return [p - side, p + side]


# --- Drawing
func _triangle(a: Vector3, b: Vector3, c: Vector3, up: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, paint: Vector2) -> void:
	if (b - a).cross(c - a).dot(up) > 0.0:
		_triangle(a, c, b, up, ua, uc, ub, paint)   # the lit side is the one seen clockwise
		return
	var key := Vector2i(floori(a.x / CHUNK), floori(a.z / CHUNK))
	if not chunks.has(key):
		chunks[key] = Chunk.new()
	var to: Chunk = chunks[key]
	to.spots.append(a)
	to.spots.append(b)
	to.spots.append(c)
	to.uv.append(ua)
	to.uv.append(ub)
	to.uv.append(uc)
	for i in 3:
		to.ups.append(up)
		to.uv2.append(paint)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, up: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, paint: Vector2) -> void:
	if (b - a).cross(c - a).dot(up) > 0.0:
		# The lit side is the one seen clockwise.
		var spot := b
		b = d
		d = spot
		var uv := ub
		ub = ud
		ud = uv
	var key := Vector2i(floori(a.x / CHUNK), floori(a.z / CHUNK))
	if not chunks.has(key):
		chunks[key] = Chunk.new()
	var to: Chunk = chunks[key]
	to.spots.append_array(PackedVector3Array([a, b, c, a, c, d]))
	to.ups.append_array(PackedVector3Array([up, up, up, up, up, up]))
	to.uv.append_array(PackedVector2Array([ua, ub, uc, ua, uc, ud]))
	to.uv2.append_array(PackedVector2Array([paint, paint, paint, paint, paint, paint]))


## A wall between two spots. For these, UV.y is the height above the road.
func _wall(a: Vector3, b: Vector3, low_a: float, low_b: float, high: float, out: Vector3) -> void:
	var long := Vector2(a.x - b.x, a.z - b.z).length()
	_quad(Vector3(a.x, low_a, a.z), Vector3(b.x, low_b, b.z), b + Vector3.UP * high, a + Vector3.UP * high, out, Vector2(0, low_a - a.y), Vector2(long, low_b - b.y), Vector2(long, high), Vector2(0, high), Vector2(0, CONCRETE))


## How far down something solid goes: into the ground, or to the roof of a tunnel the race runs through.
func _under(p: Vector3) -> float:
	return minf(maxf(_land(p) - 0.6, _tunnel_top(p, _reach + 4.0)), p.y - 0.1)


## One side of a raised road: a low wall along the top, and below it either the side of a bridge or a solid bank.
func _edge(a: Vector3, b: Vector3, out: Vector3, bridge: bool, close := true) -> void:
	var deep_a := a.y - 1.0
	var deep_b := b.y - 1.0
	if not bridge:
		deep_a = minf(_land(a) - 0.6, a.y - 0.2)
		deep_b = minf(_land(b) - 0.6, b.y - 0.2)
	# Banks over the race's tunnels stop at the roof instead of reaching down into them.
	deep_a = minf(maxf(deep_a, _tunnel_top(a, _reach + 4.0)), a.y - 0.2)
	deep_b = minf(maxf(deep_b, _tunnel_top(b, _reach + 4.0)), b.y - 0.2)
	var rail := RAIL if bridge or a.y - deep_a > 1.8 or b.y - deep_b > 1.8 else 0.0
	_wall(a, b, deep_a, deep_b, rail, out)
	if rail > 0.0 and close:
		var c := a - out * 0.3
		var d := b - out * 0.3
		_wall(c, d, c.y, d.y, rail, -out)
		_quad(a + Vector3.UP * rail, b + Vector3.UP * rail, d + Vector3.UP * rail, c + Vector3.UP * rail, Vector3.UP, Vector2(0, rail), Vector2(1, rail), Vector2(1, rail), Vector2(0, rail), Vector2(0, CONCRETE))


func _pillar(top: Vector3, wide: float, right: Vector2) -> void:
	var low := _land(top) - 0.5
	if top.y - low < 3.0 or _track.passes(Vector2(top.x, top.z), _reach + 1.5, -INF, top.y - 3.0):
		return
	var tall := top.y - 1.4 - low
	pillars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1, tall, 1)), Vector3(top.x, low + tall / 2.0, top.z)))
	if wide > 0.0:
		beams.append(Transform3D(Basis(Vector3.UP, -right.angle()).scaled_local(Vector3(wide * 1.7, 0.7, 1.5)), top - Vector3.UP * 1.3))


func _draw(road: Road) -> void:
	var count := road.spots.size()
	if count < 2:
		return
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var tall := PackedFloat32Array()
	for i in count:
		var p := road.spots[i]
		var before := road.spots[maxi(i - 1, 0)]
		var after := road.spots[mini(i + 1, count - 1)]
		var a := Vector2(p.x - before.x, p.z - before.z).normalized()
		var b := Vector2(after.x - p.x, after.z - p.z).normalized()
		var way := (a + b).normalized() if a + b != Vector2.ZERO else b
		# Corners stay as wide as the rest of the road.
		var reach := road.half[i] / clampf(way.dot(b if b != Vector2.ZERO else a), 0.7, 1.0)
		var side := Vector3(-way.y, 0, way.x) * reach
		var land := _land(p)
		tall.append(p.y - land - LIFT)
		left.append(p - side)
		right.append(p + side)
		if tall[i] < 0.8 and not road.deck[i] and not (i > 0 and road.deck[i - 1]):
			# Lie flat on sloping ground.
			left[i].y = clampf(_land(left[i]) + LIFT, p.y - road.half[i] * 0.5, p.y + road.half[i] * 0.5)
			right[i].y = clampf(_land(right[i]) + LIFT, p.y - road.half[i] * 0.5, p.y + road.half[i] * 0.5)
			var hump := maxf(p.y - (left[i].y + right[i].y) / 2.0, 0.0)
			left[i].y += hump
			right[i].y += hump
	for e in 2:
		if not road.cut[e].is_empty():
			var i := 0 if e == 0 else count - 1
			left[i] = road.cut[e][0 if e == 1 else 1]
			right[i] = road.cut[e][1 if e == 1 else 0]
		if not road.lip[e].is_empty():
			var i := 0 if e == 0 else count - 1
			left[i] = road.lip[e][0 if e == 0 else 1]
			right[i] = road.lip[e][1 if e == 0 else 0]
	var caps := [PackedVector3Array(), PackedVector3Array()]
	for e in 2:
		if _is_loose(road, e) and not road.closed[e]:
			# A rounded end.
			var i := 0 if e == 0 else count - 1
			var middle := (left[i] + right[i]) / 2.0
			var from := left[i] if e == 0 else right[i]
			var ring := PackedVector3Array()
			for k in 7:
				var spot := middle + (from - middle).rotated(Vector3.UP, PI * k / 6.0)
				spot.y = maxf(_land(spot) + LIFT, middle.y - road.half[i])
				ring.append(spot)
			_grade(ring)
			left[i] = ring[0] if e == 0 else ring[6]
			right[i] = ring[6] if e == 0 else ring[0]
			caps[e] = ring
	var town := _in_town(road.spots[count / 2])
	var kind := float(TOWN if town else COUNTRY)
	var walked := 0.0
	var since := 0.0
	var was_bridge := false
	var close := true
	for i in count - 1:
		var a := road.spots[i]
		var b := road.spots[i + 1]
		var long := a.distance_to(b)
		var half := road.half[i]
		var next := road.half[i + 1]
		var bridge := bool(road.deck[i]) or (tall[i] + tall[i + 1]) / 2.0 > TALL_WALL
		if not bridge and maxf(tall[i], tall[i + 1]) > 0.5:
			# Along the edge of a cliff, a bank would have to reach all the way down.
			for p: Vector3 in [left[i], right[i], left[i + 1], right[i + 1]]:
				bridge = bridge or p.y - _land(p) > TALL_WALL + 2.0
		_quad(left[i], right[i], right[i + 1], left[i + 1], Vector3.UP, Vector2(-half, walked), Vector2(half, walked), Vector2(next, walked + long), Vector2(-next, walked + long), Vector2((half + next) / 2.0, kind))
		var way := Vector2(b.x - a.x, b.z - a.z).normalized()
		var out := Vector3(-way.y, 0, way.x)
		if bridge or maxf(tall[i], tall[i + 1]) > 0.5:
			if i % 6 == 0:
				close = _race_near(Vector2(a.x, a.z), 64.0)   # walls further away can be paper-thin
			_edge(left[i], left[i + 1], -out, bridge, close)
			_edge(right[i], right[i + 1], out, bridge, close)
		if bridge:
			var down := Vector3.UP * 1.0
			_quad(left[i] - down, right[i] - down, right[i + 1] - down, left[i + 1] - down, Vector3.DOWN, Vector2(0, -1), Vector2(half * 2.0, -1), Vector2(half * 2.0, -1), Vector2(0, -1), Vector2(0, CONCRETE))
			since += long
			if since > 22.0:
				since = 0.0
				_pillar(b, next, Vector2(out.x, out.z))
		if bridge != was_bridge and i > 0 and tall[i] > 0.8:
			# Where the bank ends and the bridge begins.
			_wall(left[i], right[i], _under(left[i]), _under(right[i]), -0.1, Vector3(way.x, 0, way.y))
		was_bridge = bridge
		walked += long
	for e in 2:
		_draw_end(road, e, left, right, tall, town, caps[e])


func _draw_end(road: Road, e: int, left: PackedVector3Array, right: PackedVector3Array, tall: PackedFloat32Array, town: bool, cap: PackedVector3Array) -> void:
	var i := 0 if e == 0 else road.spots.size() - 1
	var p := road.spots[i]
	var q := road.spots[1 if e == 0 else i - 1]
	var way := Vector2(p.x - q.x, p.z - q.z).normalized()
	var out := Vector3(way.x, 0, way.y)
	var half := road.half[i]
	if road.crossing[e] and tall[i] < 1.0:
		# A crossing and a stop line, painted just above the road.
		var side := Vector3(-way.y, 0, way.x) * half
		var from := p
		var to := p - out * 3.6
		to.y = lerpf(p.y, q.y, minf(3.6 / maxf(p.distance_to(q), 0.1), 1.0))
		var lift := Vector3.UP * 0.03
		var tilt := Vector3.UP * (right[i].y - left[i].y) / 2.0 * (1.0 if e == 1 else -1.0)
		if p.distance_to(q) > 3.6:
			_quad(from - side - tilt + lift, from + side + tilt + lift, to + side + tilt + lift, to - side - tilt + lift, Vector3.UP, Vector2(-half, 0), Vector2(half, 0), Vector2(half, 3.6), Vector2(-half, 3.6), Vector2(half, CROSSING))
	if not _is_loose(road, e):
		return
	if road.closed[e]:
		# Nowhere to go from here. Closed for repairs, with something solid below.
		var side := Vector3(-way.y, 0, way.x) * half
		var low := _under(p)
		if not _race_near(Vector2(p.x, p.z), _reach + half + 0.5, -INF, p.y - 3.0):
			_wall(p - side, p + side, low, low, RAIL, out)
		else:
			_wall(p - side, p + side, p.y - 1.0, p.y - 1.0, RAIL, out)
		barriers.append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)).scaled_local(Vector3(half * 1.7, 1, 1)), p - out * 1.5))
		return
	var middle := (cap[0] + cap[-1]) / 2.0
	for k in range(1, cap.size()):
		_triangle(middle, cap[k - 1], cap[k], Vector3.UP, Vector2.ZERO, Vector2(half, 0), Vector2(half, 0), Vector2(half, TOWN_PAD if town else COUNTRY_PAD))


## Whether an end leads nowhere at all.
func _is_loose(road: Road, e: int) -> bool:
	return (road.nodes[e] < 0 or _arms[road.nodes[e]].size() == 1) and road.cut[e].is_empty() and not road.joined[e]
