class_name CountryView
extends CustomView
## A real road out of town. It drives just like a racetrack, banked bends and all, but its edges are what the land asks for:
## guard rails above a drop, cut rock below a slope, and wooden fences where it's level.

enum Edge { FENCE, RAIL, ROCK, WALL }

const STEEL := Color(0.5, 0.53, 0.56)
const WOOD := Color(0.3, 0.17, 0.09)
const ROCK := Color(0.3, 0.28, 0.265)
const STONE := Color(0.42, 0.4, 0.38)
const OUT := 12.0         ## how far beyond the edge the land is itself again
const STEPS := 5          ## samples looked at each way, so edges don't change every few meters


var _tint := PackedByteArray()
var _land := {}           ## the land theme, on tracks that have one
var _sides := {}          ## what each side of the road is edged with


func build(source: Track) -> void:
	_land = Lands.of(source.city)
	super(source)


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
	m.set_shader_parameter("verge_dark", verge[0])
	m.set_shader_parameter("verge_light", verge[1])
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
	for s: Array in track.city.get("spans", []):
		for i in n:
			if track.dists[i] >= s[0] * track.length - 4.0 and track.dists[i] <= s[1] * track.length + 4.0:
				out[i] = Edge.WALL
	if _land.get("guard", "") == "stone":
		for i in n:
			if out[i] == Edge.RAIL:
				out[i] = Edge.WALL
	return out


func _build_walls() -> void:
	var x := track.half_width + track.verge
	var n := track.size()
	var wood: Color = _land.get("wood", WOOD)
	var rock: Color = _land.get("rock", ROCK)
	var posts: Array[Transform3D] = []
	var stakes: Array[Transform3D] = []
	var markers: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var kinds := _edges(side)
		_sides[side] = kinds
		_dirty()
		for i in n - (1 if track.open else 0):
			var j := (i + 1) % n
			var ways := [track.rights[i] * side, track.rights[j] * side]
			var feet := [_foot(i, side, x), _foot(j, side, x)]
			var kind := kinds[i]
			var toward: Vector3 = -ways[0]
			var turn := Basis(UP, atan2(ways[0].x, ways[0].z))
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
			if kind != Edge.WALL and i % 9 == 0:
				markers.append(Transform3D(turn, feet[0] - ways[0] * 0.5 + UP * 0.45))
			if i % 150 == 149:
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
	return [foot - UP * 0.3 + way * 0.05, foot + UP * tall * (0.3 + 0.15 * rough.call(1)) + way * (0.2 + 0.5 * rough.call(2)),
		foot + UP * tall * (0.65 + 0.15 * rough.call(3)) + way * (0.7 + 0.8 * rough.call(4)), foot + UP * tall * (0.95 + 0.2 * rough.call(5)) + way * (1.7 + 0.7 * rough.call(6)),
		foot + way * OUT + UP * (_land_above(i, side, OUT) - 0.1)]


func _build_props() -> void:
	_details.props = _details.props.filter(func(p: Array) -> bool: return not p[0] in ["lamp", "bunting"])
	super()
