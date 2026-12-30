class_name CountryView
extends CustomView
## A real road out of town. It drives just like a racetrack, banked bends and all, but its edges are what the land asks for:
## guard rails above a drop, cut rock below a slope, and wooden fences where it's level.

enum Edge { FENCE, RAIL, ROCK, WALL, TOWN }

const STEEL := Color(0.5, 0.53, 0.56)
const WOOD := Color(0.3, 0.17, 0.09)
const ROCK := Color(0.3, 0.28, 0.265)
const STONE := Color(0.42, 0.4, 0.38)
const OUT := 12.0         ## how far beyond the edge the land is itself again
const TAPER := 16.0       ## how long the ends of a rock face take to go down into the ground
const GAP := 45.0         ## a shorter gap than this between two rock faces is rock as well
const BETWEEN := 150.0    ## between two bridges closer than this there is no room for rock or fences
const ASIDE := 30.0       ## side roads this close to the race are left out, since they can't join it
const SIGHT := 60.0       ## how far before a sign nothing may hide it
const STEPS := 5          ## samples looked at each way, so edges don't change every few meters


var _tint := PackedByteArray()
var _land := {}           ## the land theme, on tracks that have one
var _sides := {}          ## what each side of the road is edged with
var _sight := {}          ## 3 m squares that stay clear, so signs can be read
var _full := {}           ## for each side, how much of its full height the rock has: 0 where it ends


func build(source: Track) -> void:
	_land = Lands.of(source.city)
	track = source
	_town = source.city.get("town", PackedByteArray())
	for side: float in [-1.0, 1.0]:
		_sides[side] = _edges(side)
		_full[side] = _heights(_sides[side])
	_set_streets_aside()
	_set_signs()
	super(source)


## Out of town, billboards become plain road signs close to the road, on a side without rock.
## Then notes what must stay clear so drivers can read every sign beside the road in time.
func _set_signs() -> void:
	var signs := []
	var x := track.half_width + track.verge
	for old: Dictionary in track.city.get("signs", []):
		var s := old.duplicate()
		signs.append(s)
		if s["style"] == "gantry":
			continue
		var dist: float = s["at"] * track.length
		var i := track._index_at(dist)
		if s["style"] == "board" and (_town.is_empty() or _town[i] == 0):
			s["style"] = "roadside"
			var long: int = (s["text"] as String).length()
			s["wide"] = clampf((long * 0.55 if long > 12 else long * 0.8) + 0.8, 4.5, 9.0)
			var here := int(_sides[s["side"]][i] == Edge.ROCK) * 2 + int(_arrows_at(dist, s["side"]))
			var across := int(_sides[-s["side"]][i] == Edge.ROCK) * 2 + int(_arrows_at(dist, -s["side"]))
			if across < here:
				s["side"] = -s["side"]
		var reach: float = 1.2 + float(s["wide"]) * 0.95
		var back := -4.0
		while back < SIGHT:
			var at := track.on_road(dist - back)
			var j := track._index_at(at)
			var most := reach * (1.0 - maxf(back, 0.0) / SIGHT) + 3.0   # treetops are about 3 m wide each way
			var out := 0.0
			while out <= most:
				var p := track.centers[j] + track.rights[j] * float(s["side"]) * (x + out)
				_sight[_patch(p.x, p.z)] = true
				out += 1.5
			back += 1.5
	track.city["signs"] = signs


## Whether the arrows of a bend stand on this side, where they would cover a sign.
func _arrows_at(dist: float, side: float) -> bool:
	for back in range(-14, 36, 7):
		var at := track.on_road(dist - back)
		var turn := track.right_at(at - 6.0).signed_angle_to(track.right_at(at + 6.0), Vector3.UP)
		if absf(turn) > 12.0 / 42.0 and signf(turn) == side:
			return true
	return false


static func _patch(px: float, pz: float) -> Vector2i:
	return Vector2i(floori(px / 3.0), floori(pz / 3.0))


## Whether something tall here would hide a sign.
func hides_sign(px: float, pz: float) -> bool:
	return _sight.has(_patch(px, pz))


## Joins the pieces of side roads and rounds their bends. The parts beside the race go, and the forest takes their place.
func _set_streets_aside() -> void:
	var out := []
	var gone := PackedVector3Array()
	for line: Array in _whole_streets():
		var wide: Array = [line[0], line[1]]
		var spots: PackedVector3Array = line[2]
		var run := PackedVector3Array()
		for k in spots.size() + 1:
			var close := k == spots.size() or _race_within(spots[k], ASIDE)
			if not close:
				run.append(spots[k])
				continue
			if k < spots.size():
				gone.append(spots[k])
			var long := 0.0
			for j in range(1, run.size()):
				long += run[j].distance_to(run[j - 1])
			if long > 40.0:
				var piece := wide.duplicate()
				for q in _rounded(run):
					piece.append_array([q.x, q.y, q.z])
				out.append(piece)
			else:
				gone.append_array(run)
			run = PackedVector3Array()
	track.city = track.city.duplicate()
	track.city["streets"] = out
	if track.city.has("forest"):
		_regrow(gone)


func _race_within(p: Vector3, reach: float) -> bool:
	var at := Vector2(p.x, p.z)
	for i in track._in_square(at):
		var c := track.centers[i]
		if (_town.is_empty() or _town[i] == 0) and Vector2(c.x, c.z).distance_squared_to(at) < reach * reach:
			return true
	return false


## Whether the road nearest to here is in town.
func _in_town(p: Vector3) -> bool:
	if _town.is_empty():
		return false
	var at := Vector2(p.x, p.z)
	var best := INF
	var out := false
	for i in track._in_square(at):
		var d := Vector2(track.centers[i].x, track.centers[i].z).distance_squared_to(at)
		if d < best:
			best = d
			out = _town[i] == 1
	return out


## Side roads come in short pieces that overlap a little. Puts those that carry on from each other back together.
func _whole_streets() -> Array:
	var lines := []
	for s: Array in track.city.get("streets", []):
		var spots := PackedVector3Array()
		for k in range(2, s.size() - 2, 3):
			spots.append(Vector3(s[k], s[k + 1], s[k + 2]))
		var before: Array = lines[-1] if not lines.is_empty() else []
		if not before.is_empty() and before[0] == s[0] and before[1] == s[1] and spots.size() > 1:
			var tail: PackedVector3Array = before[2]
			var way := (spots[1] - spots[0]).normalized()
			if tail[-1].distance_to(spots[0]) < 9.0 and (tail[-1] - tail[-2]).normalized().dot(way) > 0.3:
				# Skip what both have.
				while spots.size() > 1 and (spots[0] - tail[-1]).dot(way) < 2.0:
					spots.remove_at(0)
				tail.append_array(spots)
				before[2] = tail
				continue
		lines.append([s[0], s[1], spots])
	return lines


## The same line without kinks, in height as well.
func _rounded(line: PackedVector3Array) -> PackedVector3Array:
	for turn in 3:
		var next := line.duplicate()
		for k in range(1, line.size() - 1):
			next[k] = line[k] * 0.5 + (line[k - 1] + line[k + 1]) * 0.25
		line = next
	for turn in 2:
		var cut := PackedVector3Array([line[0]])
		for k in line.size() - 1:
			cut.append(line[k].lerp(line[k + 1], 0.25))
			cut.append(line[k].lerp(line[k + 1], 0.75))
		cut.append(line[-1])
		line = cut
	return line


## Forest where a side road was, as thick as what's around it.
func _regrow(spots: PackedVector3Array) -> void:
	var g: Dictionary = track.city["ground"]
	var cols := int(g["cols"])
	var cell := float(g["cell"])
	var old := Marshalls.base64_to_raw(track.city["forest"])
	var cover := old.duplicate()
	var kinds: Array = g["g"]
	var near := ceili(9.0 / cell)
	for p in spots:
		var c := roundi((p.x - float(g["x"])) / cell)
		var r := roundi((p.z - float(g["z"])) / cell)
		var most := 0
		for x in range(-near - 2, near + 3):
			for z in range(-near - 2, near + 3):
				var id := (r + z) * cols + c + x
				if c + x >= 0 and c + x < cols and id >= 0 and id < old.size():
					most = maxi(most, old[id])
		for x in range(-near, near + 1):
			for z in range(-near, near + 1):
				var id := (r + z) * cols + c + x
				if c + x >= 0 and c + x < cols and id >= 0 and id < old.size() and int(kinds[id]) != 2:
					cover[id] = maxi(cover[id], most)
	for b: Dictionary in track.city.get("buildings", []):
		var q: Array = b["p"]
		for k in range(0, q.size(), 2):
			var c := roundi((q[k] - float(g["x"])) / cell)
			var r := roundi((q[k + 1] - float(g["z"])) / cell)
			for x in range(-2, 3):
				for z in range(-2, 3):
					var id := (r + z) * cols + c + x
					if c + x >= 0 and c + x < cols and id >= 0 and id < old.size():
						cover[id] = old[id]
	track.city["forest"] = Marshalls.raw_to_base64(cover)


## Rock goes down into the ground at both ends of a face, so there's never an open end to look into.
func _heights(kinds: PackedInt32Array) -> PackedFloat32Array:
	var n := kinds.size()
	var out := PackedFloat32Array()
	out.resize(n)
	var last := -INF
	var far := PackedFloat32Array()
	far.resize(n)
	far.fill(INF)
	for turn in 2:   # twice around, for faces that go on past the start of a loop
		for i in n:
			var d := track.dists[i] + turn * track.length
			if kinds[i] != Edge.ROCK or (track.open and (i == 0 or i == n - 1)):
				last = d
			far[i] = minf(far[i], d - last)
	var next := INF
	for turn in 2:
		for k in n:
			var i := n - 1 - k
			var d := track.dists[i] - turn * track.length
			if kinds[i] != Edge.ROCK or (track.open and (i == 0 or i == n - 1)):
				next = d
			# The face is drawn up to the next sample, so it has to be down one sample early.
			far[i] = minf(far[i], next - d)
	for i in n:
		out[i] = smoothstep(0.0, TAPER, far[i])
	return out


## The forest floor is dark, so that gaps between the trees look deep.
func _build_ground() -> void:
	var g: Dictionary = track.city["ground"]
	if _land.has("floor") and track.city.has("forest"):
		var cover := Marshalls.base64_to_raw(track.city["forest"])
		var tint := Marshalls.base64_to_raw(g["tint"])
		var deep: Color = _land["floor"]
		for i in cover.size():
			for k in 3:
				tint[i * 3 + k] = roundi(lerpf(tint[i * 3 + k], deep[k] * 255.0, cover[i] * 0.2))
		track.city["ground"] = g.duplicate()
		track.city["ground"]["tint"] = Marshalls.raw_to_base64(tint)
	super()


func _build_extras() -> void:
	super()
	if track.city.has("forest"):
		Forest.grow(self)


## The height of the land this far beyond the edge, on top of the rock where there is some.
func land_beside(i: int, side: float, out: float) -> float:
	var x := track.half_width + track.verge
	if _sides[side][i] == Edge.ROCK and out < OUT:
		var line := _cut(i, side, x)
		var top := Vector2(line[-2].x - line[0].x, line[-2].z - line[0].z).length()
		return lerpf(line[-2].y, line[-1].y, clampf((out - top) / (OUT - top), 0.0, 1.0))
	return _foot(i, side, x).y + _land_above(i, side, out)


func _road_material() -> ShaderMaterial:
	var m := super()
	m.set_shader_parameter("country", 1.0)
	m.set_shader_parameter("yellow", float(Region.root(track.city.get("region", "")) in ["america", "mountainwest", "southwest", "pacificcoast", "latin"]))
	var verge: Array = _land.get("verge", [Vector3(0.23, 0.2, 0.16), Vector3(0.38, 0.34, 0.28)])
	m.set_shader_parameter("gravel_dark", verge[0])
	m.set_shader_parameter("gravel_light", verge[1])
	return m


## How far the land is above the edge of the road, this far beyond it.
func _land_above(i: int, side: float, out: float) -> float:
	var x := track.half_width + track.verge
	var edge := track.centers[i] + track.rights[i] * side * x + UP * track.banks[i] * side * x
	var h := Ground.height(track.city["ground"], edge.x + track.rights[i].x * side * out, edge.z + track.rights[i].z * side * out)
	return clampf(h - edge.y, -30.0, 30.0)


## Whether another stretch of the race is where the slope would go.
func _road_there(i: int, side: float) -> bool:
	var spot := _foot(i, side, track.half_width + track.verge + OUT * 0.6)
	for j in track._in_square(Vector2(spot.x, spot.z)):
		var c := track.centers[j]
		if absi(j - i) > 12 and Vector2(c.x - spot.x, c.z - spot.z).length() < track.half_width + track.verge + OUT * 0.5:
			return true
	return false


func _edges(side: float) -> PackedInt32Array:
	var n := track.size()
	var first := PackedInt32Array()
	for i in n:
		# Right beside the road the land has been lowered to keep it out of the way, so what counts is further off.
		var far := _land_above(i, side, OUT)
		first.append(Edge.ROCK if far > 1.8 and not _road_there(i, side) else Edge.RAIL if minf(far, _land_above(i, side, 20.0)) < -3.0 else Edge.FENCE)
	var out := PackedInt32Array()
	for i in n:
		var votes := [0, 0, 0]
		for k in range(-STEPS, STEPS + 1):
			votes[first[track.step_index(i, k, n)]] += 1
		out.append(votes.find(votes.max()))
	_close_gaps(out, side)
	var spans: Array = (track.city.get("spans", []) as Array).map(func(s: Array) -> Vector2: return Vector2(s[0], s[1]) * track.length)
	spans.sort()
	for k in spans.size():
		# The wall carries on to a next bridge or tunnel that is close.
		var last: float = spans[k].y
		if k + 1 < spans.size() and spans[k + 1].x - last < BETWEEN:
			last = maxf(last, spans[k + 1].x)
		for i in n:
			if track.dists[i] >= spans[k].x - 4.0 and track.dists[i] <= last + 4.0:
				out[i] = Edge.WALL
	if _land.get("guard", "") == "stone":
		for i in n:
			if out[i] == Edge.RAIL:
				out[i] = Edge.WALL
	for i in _town.size():
		if _town[i]:
			out[i] = Edge.TOWN
	return out


## Rock carries on over short gaps, unless another stretch of the race is there.
func _close_gaps(kinds: PackedInt32Array, side: float) -> void:
	var n := kinds.size()
	var last := -1
	for i in n:
		if kinds[i] != Edge.ROCK:
			continue
		if last >= 0 and i - last > 1 and track.dists[i] - track.dists[last] < GAP:
			if range(last + 1, i).all(func(k: int) -> bool: return kinds[k] == Edge.FENCE and not _road_there(k, side)):
				for k in range(last + 1, i):
					kinds[k] = Edge.ROCK
		last = i


func _build_walls() -> void:
	if not _town.is_empty():
		_only = _town
		super()
		_only = PackedByteArray()
		_cap_walls()
	var x := track.half_width + track.verge
	var n := track.size()
	var wood: Color = _land.get("wood", WOOD)
	var rock: Color = _land.get("rock", ROCK)
	var posts: Array[Transform3D] = []
	var stakes: Array[Transform3D] = []
	var markers: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var kinds: PackedInt32Array = _sides[side]
		_dirty()
		for i in n - (1 if track.open else 0):
			var j := (i + 1) % n
			var ways := [track.rights[i] * side, track.rights[j] * side]
			var feet := [_foot(i, side, x), _foot(j, side, x)]
			var kind := kinds[i]
			var toward: Vector3 = -ways[0]
			var turn := Basis(UP, atan2(ways[0].x, ways[0].z))
			if kind == Edge.RAIL or kind == Edge.FENCE:
				# The side of the road, for whoever sees it from further down the hill.
				_face([feet[0] - UP * 0.03, feet[1] - UP * 0.03, feet[1] - UP * 1.8, feet[0] - UP * 1.8], ways[0], rock * 1.3, 0.0, 0.8)
			match kind:
				Edge.RAIL:
					# A steel beam with a fold along the middle.
					for part: Array in [[0.42, 0.1, 0.56, 0.0], [0.56, 0.0, 0.66, 0.1], [0.66, 0.1, 0.8, 0.0]]:
						_face([feet[0] + ways[0] * part[1] + UP * part[0], feet[1] + ways[1] * part[1] + UP * part[0], feet[1] + ways[1] * part[3] + UP * part[2], feet[0] + ways[0] * part[3] + UP * part[2]],
							(toward + UP * (0.6 if part[1] < part[3] else -0.6)).normalized(), STEEL, 0.0, 0.3)
					_face([feet[0] + UP * 0.8, feet[1] + UP * 0.8, feet[1] + ways[1] * 0.12 + UP * 0.8, feet[0] + ways[0] * 0.12 + UP * 0.8], UP, STEEL * 1.2, 0.0, 0.3)
					posts.append(Transform3D(turn, feet[0] + ways[0] * 0.2 + UP * 0.1))
				Edge.FENCE:
					for low: float in [0.4, 0.78]:
						_face([feet[0] + UP * low, feet[1] + UP * low, feet[1] + UP * (low + 0.17), feet[0] + UP * (low + 0.17)], toward, wood, 0.0, 0.6)
						_face([feet[0] + UP * (low + 0.17), feet[1] + UP * (low + 0.17), feet[1] + ways[1] * 0.1 + UP * (low + 0.17), feet[0] + ways[0] * 0.1 + UP * (low + 0.17)], UP, wood * 1.4, 0.0, 0.6)
					stakes.append(Transform3D(turn, feet[0] + ways[0] * 0.12 + UP * 0.35))
				Edge.WALL:
					_face([feet[0] - UP * 0.1, feet[1] - UP * 0.1, feet[1] + UP * 0.9, feet[0] + UP * 0.9], toward, STONE)
					_face([feet[0] + UP * 0.9, feet[1] + UP * 0.9, feet[1] + ways[1] * 0.4 + UP * 0.9, feet[0] + ways[0] * 0.4 + UP * 0.9], UP, STONE * 1.2)
					_face([feet[0] + ways[0] * 0.4 + UP * 0.9, feet[1] + ways[1] * 0.4 + UP * 0.9, feet[1] + ways[1] * 0.4 - UP * 1.8, feet[0] + ways[0] * 0.4 - UP * 1.8], ways[0], STONE * 0.8)
				Edge.ROCK:
					var a := _cut(i, side, x)
					var c := _cut(j, side, x)
					for k in a.size() - 1:
						for three: Array in [[a[k], c[k], c[k + 1]], [a[k], c[k + 1], a[k + 1]]]:
							var up: Vector3 = (three[1] - three[0]).cross(three[2] - three[0]).normalized()
							if up.dot(toward + UP) < 0.0:
								up = -up
							_face(three, up, rock * (0.8 + 0.4 * _luck(i * 7 + k, int(side) + 2)) if k < a.size() - 2 else _turf(a[-1]), 0.0, 1.0 if k < a.size() - 2 else 0.0)
					# The back edge goes on down into the ground, which isn't as even as the rock.
					var back := [a[-1], c[-1], c[-1] + ways[1] * 1.5 - UP * 2.5, a[-1] + ways[0] * 1.5 - UP * 2.5]
					_face(back, (ways[0] + UP).normalized(), _turf(a[-1]), 0.0, 0.0)
			if kind < Edge.WALL and i % 9 == 0:
				markers.append(Transform3D(turn, feet[0] - ways[0] * 0.5 + UP * 0.45))
			if i % 40 == 39:
				_finish(true)
				_dirty()
		_finish(true)
	_posts(Vector3(0.14, 1.1, 0.16), posts, STEEL * 0.8)
	_posts(Vector3(0.16, 1.5, 0.16), stakes, wood * 1.2)
	_posts(Vector3(0.13, 0.9, 0.06), markers, Color(0.92, 0.92, 0.9))
	var bands: Array[Transform3D] = []
	for m in markers:
		bands.append(m.translated_local(UP * 0.24))
	_posts(Vector3(0.15, 0.2, 0.08), bands, Color(0.05, 0.05, 0.06))


## The color of the land here.
func _turf(at: Vector3) -> Color:
	var g: Dictionary = track.city["ground"]
	if _tint.is_empty():
		_tint = Marshalls.base64_to_raw(g.get("tint", ""))
	var c := roundi((at.x - float(g["x"])) / float(g["cell"]))
	var i := (roundi((at.z - float(g["z"])) / float(g["cell"])) * int(g["cols"]) + c) * 3
	if i < 0 or i + 2 >= _tint.size():
		return Color(0.17, 0.27, 0.1)
	return Color8(_tint[i], _tint[i + 1], _tint[i + 2])


func _posts(size: Vector3, spots: Array[Transform3D], tone: Color) -> void:
	if spots.is_empty():
		return
	var box := BoxMesh.new()
	box.size = size
	box.material = _flat_material(tone)
	_multimesh(box, spots, Vector3.ZERO)


func _foot(i: int, side: float, x: float) -> Vector3:
	return track.centers[i] + track.rights[i] * side * x + UP * track.banks[i] * side * x


## The rough face where the road was cut into a slope, from its foot up to the grass.
func _cut(i: int, side: float, x: float) -> Array[Vector3]:
	var foot := _foot(i, side, x)
	var way := track.rights[i] * side
	var tall := clampf(_land_above(i, side, OUT) * 0.55, 1.3, 6.0)
	var rough := func(k: int) -> float: return _luck(i * 13 + k, 5 + int(side))
	var line: Array[Vector3] = [foot - UP * 0.3 + way * 0.05, foot + UP * tall * (0.3 + 0.15 * rough.call(1)) + way * (0.2 + 0.5 * rough.call(2)),
		foot + UP * tall * (0.65 + 0.15 * rough.call(3)) + way * (0.7 + 0.8 * rough.call(4)), foot + UP * tall * (0.95 + 0.2 * rough.call(5)) + way * (1.7 + 0.7 * rough.call(6)),
		foot + way * OUT + UP * (_land_above(i, side, OUT) - 0.1)]
	var full: float = _full[side][i]
	if full < 1.0:
		for k in line.size():
			line[k].y = lerpf(minf(Ground.height(track.city["ground"], line[k].x, line[k].z), foot.y) - 0.3 if k < line.size() - 1 else line[k].y - 0.4, line[k].y, full)
	return line


func _build_trees() -> void:
	track.city["trees"] = (track.city["trees"] as Array).filter(func(t: Array) -> bool: return not hides_sign(t[0], t[1]))
	super()


func _build_props() -> void:
	_details.props = _details.props.filter(func(p: Array) -> bool: return (not p[0] in ["lamp", "bunting"] or _in_town(Vector3(p[1], p[2], p[3]))) and not _in_rock(Vector3(p[1], p[2], p[3])))
	# The ground under the rock was placed before there was rock on it.
	for kind: String in _details.spots:
		var clear: Array[Transform3D] = []
		for t: Transform3D in _details.spots[kind]:
			if not _in_rock(t.origin) and not hides_sign(t.origin.x, t.origin.z) and not (kind == "pole" and track.city.has("forest") and not _in_town(t.origin)):
				clear.append(t)
		_details.spots[kind] = clear
	if track.city.has("forest"):
		_details.wires = _details.wires.filter(func(t: Transform3D) -> bool: return _in_town(t.origin))   # no power lines through the woods
	super()


## Closes the town's walls where they end.
func _cap_walls() -> void:
	var x := track.half_width + track.verge
	var n := track.size()
	_dirty()
	for i in n:
		var before := track.step_index(i, -1, n)
		if _town[i] == _town[before] or i == before:
			continue
		var ahead := (track.centers[i] - track.centers[before]).normalized() * (1.0 if _town[i] == 0 else -1.0)
		for side: float in [-1.0, 1.0]:
			var inner := _foot(i, side, x)
			var outer := _foot(i, side, x + 0.3)
			_face([inner - UP * 1.8, outer - UP * 1.8, outer + UP * WALL_HEIGHT, inner + UP * WALL_HEIGHT], ahead, Color(0.72, 0.74, 0.78))
	_finish()


func _in_rock(p: Vector3) -> bool:
	var x := track.half_width + track.verge
	for i in track._in_square(Vector2(p.x, p.z)):
		if _sides[1.0][i] != Edge.ROCK and _sides[-1.0][i] != Edge.ROCK:
			continue
		var way := p - track.centers[i]
		var next := track.centers[track.step_index(i, 1, track.size())] - track.centers[i]
		if absf(way.dot(next.normalized())) > maxf(next.length(), 3.0):
			continue
		var out := way.dot(track.rights[i])
		if absf(out) > x - 0.5 and absf(out) < x + OUT + 1.5 and _sides[signf(out)][i] == Edge.ROCK:
			return true
	return false
