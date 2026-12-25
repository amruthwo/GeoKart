class_name Ground
extends RefCounted
## The land around a real road. Map heights are coarse, so this keeps the land and sea out of the road,
## and cuts clean holes where tunnels go through hills.

const TALL := 6.4        ## headroom in a tunnel
const FINE := 1.2        ## size of the pieces around a tunnel, in meters
const NOWHERE := -1e9


## Height of the drawn ground at a spot, or NOWHERE past its edge.
static func height(g: Dictionary, x: float, z: float) -> float:
	var a := _cell(g, x, z)
	if a < 0:
		return NOWHERE
	var cols := int(g["cols"])
	var h: Array = g["h"]
	var u := fposmod((x - float(g["x"])) / float(g["cell"]), 1.0)
	var v := fposmod((z - float(g["z"])) / float(g["cell"]), 1.0)
	if u + v <= 1.0:
		return h[a] + (h[a + 1] - h[a]) * u + (h[a + cols] - h[a]) * v
	return h[a + cols + 1] + (h[a + cols] - h[a + cols + 1]) * (1.0 - u) + (h[a + 1] - h[a + cols + 1]) * (1.0 - v)


## The patch of ground a spot is in, or -1 where nothing is drawn.
static func _cell(g: Dictionary, x: float, z: float) -> int:
	var cols := int(g["cols"])
	var c := floori((x - float(g["x"])) / float(g["cell"]))
	var r := floori((z - float(g["z"])) / float(g["cell"]))
	if c < 0 or r < 0 or c >= cols - 1 or r >= g["h"].size() / cols - 1:
		return -1
	var a := r * cols + c
	var kinds: Array = g.get("g", [])
	if not kinds.is_empty() and 3 in [int(kinds[a]), int(kinds[a + 1]), int(kinds[a + cols]), int(kinds[a + cols + 1])]:
		return -1
	return a


## Lowers the sea and any ground that would cover the road. Leaves the source data as it was.
static func settle(track: Track) -> void:
	if not track.city.has("ground"):
		return
	var city := track.city.duplicate()
	var g: Dictionary = city["ground"].duplicate()
	var h: Array = g["h"].duplicate()
	g["h"] = h
	city["ground"] = g
	track.city = city
	if city.has("spans"):
		city["spans"] = _reach_ends(track, city["spans"])
	var hidden := in_tunnel(track)
	var wide := track.half_width + track.verge
	var cols := int(g["cols"])
	var lowest := INF
	for i in track.size():
		var c := track.centers[i]
		lowest = minf(lowest, c.y - track.lift(track.banks[i]))
		if hidden[i]:
			continue
		var next := track.centers[track.step_index(i, 1, track.size())]
		for k in range(-4, 14):
			# Across the road here, then halfway to the next sample.
			var side := wide * (k if k < 5 else k - 9) / 4.0
			var middle := c if k < 5 else (c + next) / 2.0
			var p := middle + track.rights[i] * side
			var road := middle.y + track.banks[i] * side
			if height(g, p.x, p.z) > road - 0.6:
				var a := _cell(g, p.x, p.z)
				for id: int in [a, a + 1, a + cols, a + cols + 1]:
					h[id] = minf(h[id], road - 0.9)
	if city.has("sea") and float(city["sea"]) > lowest - 1.1:
		var before := float(city["sea"])
		city["sea"] = lowest - 1.1
		# The sea floor goes down with it.
		var kinds: Array = g.get("g", [])
		for id in kinds.size():
			if int(kinds[id]) == 2 and h[id] < before + 0.5:
				h[id] = minf(h[id], lowest - 2.1)


## A tunnel that stops just short of the end of an open road goes all the way.
static func _reach_ends(track: Track, spans: Array) -> Array:
	var out := []
	for s: Array in spans:
		var t := s.duplicate()
		if track.open and int(s[2]) > RoadNet.TUNNEL:
			if s[0] * track.length < 15.0:
				t[0] = 0.0
			if s[1] * track.length > track.length - 15.0:
				t[1] = 1.0
		out.append(t)
	return out


## Which samples of the road are in a tunnel.
static func in_tunnel(track: Track) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(track.size())
	for s: Array in track.city.get("spans", []):
		if int(s[2]) > RoadNet.TUNNEL:
			for i in track.size():
				if track.dists[i] >= s[0] * track.length and track.dists[i] <= s[1] * track.length:
					out[i] = 1
	return out


## The patches of ground tunnels run through, each with the samples of road near it.
static func dug(track: Track) -> Dictionary:
	var out := {}
	var g: Dictionary = track.city["ground"]
	var cell := float(g["cell"])
	var cols := int(g["cols"])
	var reach := ceili((track.half_width + track.verge + 1.0) / cell)
	var hidden := in_tunnel(track)
	for i in track.size():
		if not hidden[i]:
			continue
		var c := track.centers[i]
		for x in range(-reach, reach + 1):
			for z in range(-reach, reach + 1):
				var a := _cell(g, c.x + x * cell, c.z + z * cell)
				if a >= 0:
					if not out.has(a):
						out[a] = PackedInt32Array()
					out[a].append(i)
	# The rest of the samples matter for telling where a tunnel ends, but only right beside it.
	return out if cols > 0 else {}


## Those patches as triangles, without the parts inside the tunnel. "colors" holds one for each corner of the ground.
static func carve(track: Track, cells: Dictionary, colors: PackedColorArray) -> Array[PackedVector3Array]:
	var g: Dictionary = track.city["ground"]
	var cols := int(g["cols"])
	var cell := float(g["cell"])
	var h: Array = g["h"]
	var spots := PackedVector3Array()
	var tints := PackedVector3Array()
	for a: int in cells:
		var corners := PackedVector3Array()
		var paint := PackedVector3Array()
		for id: int in [a, a + 1, a + cols, a + cols + 1]:
			corners.append(Vector3(float(g["x"]) + (id % cols) * cell, h[id], float(g["z"]) + (id / cols) * cell))
			var c := colors[id] if id < colors.size() else Color.WHITE
			paint.append(Vector3(c.r, c.g, c.b))
		for t: Array in [[0, 1, 2], [1, 3, 2]]:
			_split(track, cells[a], corners[t[0]], corners[t[1]], corners[t[2]], paint[t[0]], paint[t[1]], paint[t[2]], spots, tints)
	return [spots, tints]


static func _split(track: Track, near: PackedInt32Array, a: Vector3, b: Vector3, c: Vector3, ca: Vector3, cb: Vector3, cc: Vector3, spots: PackedVector3Array, tints: PackedVector3Array) -> void:
	var mid := (a + b + c) / 3.0
	var size := maxf(a.distance_to(mid), maxf(b.distance_to(mid), c.distance_to(mid)))
	if _depth(track, near, mid) < -size * 1.15:
		spots.append_array([a, b, c])
		tints.append_array([ca, cb, cc])
		return
	if Vector2(a.x - b.x, a.z - b.z).length() < FINE and Vector2(a.x - c.x, a.z - c.z).length() < FINE:
		if _depth(track, near, a) < 0.0 and _depth(track, near, b) < 0.0 and _depth(track, near, c) < 0.0:
			spots.append_array([a, b, c])
			tints.append_array([ca, cb, cc])
		return
	var ab := (a + b) / 2.0
	var bc := (b + c) / 2.0
	var ac := (a + c) / 2.0
	var tab := (ca + cb) / 2.0
	var tbc := (cb + cc) / 2.0
	var tac := (ca + cc) / 2.0
	_split(track, near, a, ab, ac, ca, tab, tac, spots, tints)
	_split(track, near, ab, b, bc, tab, cb, tbc, spots, tints)
	_split(track, near, ac, bc, c, tac, tbc, cc, spots, tints)
	_split(track, near, bc, ac, ab, tbc, tac, tab, spots, tints)


## How far inside the tunnel a spot is. Negative outside: at least that many meters away.
static func _depth(track: Track, near: PackedInt32Array, p: Vector3) -> float:
	var wide := track.half_width + track.verge + 0.3
	var deepest := -INF
	for i in near:
		var off := p - track.centers[i]
		var side := off.dot(track.rights[i])
		var along := absf(off.x * track.rights[i].z - off.z * track.rights[i].x)
		var up := off.y - track.banks[i] * side
		deepest = maxf(deepest, minf(minf(wide - absf(side), Track.SPACING * 0.6 - along), minf(up + 0.05, TALL - up)))
	return deepest
