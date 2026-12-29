class_name SanFranciscoView
extends CityView
## San Francisco by day: painted houses on steep blocks, the bay, and a very bendy street.
## Custom maps use this too, in their own colors and at any time of day.

const PAINT: Array[Color] = [
	Color(0.96, 0.78, 0.55), Color(0.66, 0.85, 0.87), Color(0.97, 0.7, 0.68), Color(0.76, 0.86, 0.66), Color(0.82, 0.73, 0.92),
	Color(0.98, 0.9, 0.66), Color(0.55, 0.72, 0.86), Color(0.93, 0.92, 0.88), Color(0.95, 0.6, 0.45), Color(0.62, 0.8, 0.72),
]

var bays := true       ## bay windows on houses
var cornices := true
var bay := 0.0         ## when set, every wall is stretched to a whole number of windows this far apart
var _winding := 1.0   ## which way round the current building's outline runs


func _road_material() -> ShaderMaterial:
	var m := _shader("res://scripts/road.gdshader")
	m.set_shader_parameter("half_width", track.half_width)
	_set_lines(m)
	m.set_shader_parameter("verge_dark", Vector3(0.24, 0.215, 0.2))
	m.set_shader_parameter("verge_light", Vector3(0.36, 0.33, 0.3))
	if track.city.has("brick"):
		m.set_shader_parameter("brick_from", track.city["brick"][0] * track.length)
		m.set_shader_parameter("brick_to", track.city["brick"][1] * track.length)
	return m


func _building_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/facade.gdshader" if track.city.get("look", "") == "night" else "res://scripts/victorian.gdshader")
	return m


func _build_extras() -> void:
	var water := PlaneMesh.new()
	water.size = Vector2(5000, 5000)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/water.gdshader")
	water.material = m
	if track.city.has("sea"):
		SetPieces.add(self, water, Vector3(track.centers[0].x, track.city["sea"], track.centers[0].z))
	else:
		# Land out to the horizon, below everything.
		var low := INF
		for h: float in track.city["ground"]["h"]:
			low = minf(low, h)
		water.material = _flat_material(Color(0.3, 0.27, 0.25) if not track.city.has("region") else Color(0.38, 0.4, 0.27))
		SetPieces.add(self, water, Vector3(track.centers[0].x, low - 4.0, track.centers[0].z))
	_build_trees()
	_build_flowers()
	_build_signs()


func _build_landmark(node: Node3D, mark: Dictionary) -> void:
	match mark["kind"]:
		"coit": BayPieces.coit(node)
		"pyramid": BayPieces.pyramid(node)
		"church": BayPieces.church(node)
		"bridge": BayPieces.bridge(node)
		"prison": BayPieces.prison(node)
		"crab": BayPieces.wharf_sign(node)
		"cablecar": BayPieces.cable_car(node)
		_: super._build_landmark(node, mark)


## Houses get real cornices and bay windows on the sides facing the road.
var _home := 0.0   ## 1000 while drawing a home, which tells the regional walls to leave out the shops


func _add_building(st: SurfaceTool, b: Dictionary) -> void:
	var points := PackedVector2Array()
	for i in range(0, b["p"].size(), 2):
		points.append(Vector2(b["p"][i], b["p"][i + 1]))
	var area := 0.0
	for i in points.size():
		area += points[i].cross(points[(i + 1) % points.size()])
	_winding = signf(area)
	var seed: float = b["s"]
	var tall: float = b["h"]
	var buried: float = b["b"]
	var tone := PAINT[int(seed * 997) % PAINT.size()]
	if b.has("t"):
		tone = Color(b["t"][0], b["t"][1], b["t"][2])
		if track.city.get("look", "") == "night" and bay == 0.0:
			tone = tone.darkened(0.62).lerp(Color(0.2, 0.16, 0.4), 0.3)
	elif b.has("c"):
		# Real color from photos, nudged toward the local palette.
		tone = Color(b["c"][0], b["c"][1], b["c"][2]).lerp(tone, 0.25)
	elif tall > 22.0:
		tone = tone.lerp(Color(0.85, 0.8, 0.72), 0.75)
	st.set_color(Color(tone.r, tone.g, tone.b, seed))
	var fancy := b.has("n")
	var road := points[0]
	if fancy:
		road = track.closest(points[0])
	var along := 0.0
	var cells := 0
	for i in points.size():
		var a := points[i]
		var c := points[(i + 1) % points.size()]
		var run := a.distance_to(c)
		var dir := (c - a) / maxf(run, 0.001)
		var out := Vector2(dir.y, -dir.x) * signf(area)
		if bay > 0.0:
			var count := roundi(run / bay)
			_wall(st, a, c, b["y"], 0.0, tall, cells * bay, cells * bay + (count * bay if count else minf(run, 0.5)), tall, buried)
			cells += maxi(count, 1)
		else:
			_wall(st, a, c, b["y"], 0.0, tall, along, along + run, tall, buried)
		if fancy and cornices and run > 3.5 and (road - (a + c) / 2.0).normalized().dot(out) > 0.25:
			# Cornice.
			var o := out * 0.45
			var e := dir * 0.45
			_wall(st, a + o - e, c + o + e, b["y"], tall - 0.8, tall + 0.15, along, along + run, tall, buried)
			_shelf(st, a - e, c + e, o, b["y"] + tall - 0.8, tall, buried)
			_shelf(st, a - e, c + e, o, b["y"] + tall + 0.15, tall, buried)
			# Bay windows.
			var low := buried + 3.0
			if bays and tall - 1.0 - low > 2.4:
				var count := int(run / 5.4)
				for k in count:
					var mid := a.lerp(c, (k + 0.5) / count)
					var l := mid - dir * 1.6
					var r := mid + dir * 1.6
					var fl := mid - dir * 1.05 + out * 0.95
					var fr := mid + dir * 1.05 + out * 0.95
					# One window in the front, and with whole bays, plain sides.
					var u := [0.0, 2.1, 4.2, 6.3] if bay == 0.0 else [bay - 0.2, bay, bay * 2.0, bay * 2.0 + 0.2]
					_wall(st, l, fl, b["y"], low, tall - 0.8, u[0], u[1], tall, buried)
					_wall(st, fl, fr, b["y"], low, tall - 0.8, u[1], u[2], tall, buried)
					_wall(st, fr, r, b["y"], low, tall - 0.8, u[2], u[3], tall, buried)
					_shelf(st, l, r, out * 0.95, b["y"] + low, tall, buried)
		along += run
	st.set_uv2(Vector2(tall, 1))
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2.ZERO)
	for i in Geometry2D.triangulate_polygon(points):
		st.add_vertex(Vector3(points[i].x, b["y"] + tall, points[i].y))


func _wall(st: SurfaceTool, a: Vector2, c: Vector2, base: float, low: float, high: float, u0: float, u1: float, tall: float, buried: float) -> void:
	var dir := (c - a).normalized()
	st.set_normal(Vector3(dir.y, 0, -dir.x) * _winding)
	st.set_uv2(Vector2(tall + _home, -buried))
	for v: Array in [[a, u0, low], [c, u1, low], [c, u1, high], [a, u0, low], [c, u1, high], [a, u0, high]]:
		st.set_uv(Vector2(v[1], v[2]))
		st.add_vertex(Vector3(v[0].x, base + v[2], v[0].y))


## The flat top or underside of something sticking out of a wall.
func _shelf(st: SurfaceTool, a: Vector2, c: Vector2, out: Vector2, y: float, tall: float, buried: float) -> void:
	st.set_normal(Vector3.DOWN)
	st.set_uv2(Vector2(tall + _home, -buried))
	st.set_uv(Vector2(0, tall - 0.3))
	for p: Vector2 in [a, c, c + out, a, c + out, a + out]:
		st.add_vertex(Vector3(p.x, y, p.y))


func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var spots: Array[Transform3D] = []
	for p: Array in track.city["trees"]:
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.25)), Vector3(p[0], p[2] - 0.6, p[1])))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.14
	trunk.bottom_radius = 0.22
	trunk.height = 3.4
	trunk.radial_segments = 6
	trunk.rings = 1
	trunk.material = _flat_material(Color(0.36, 0.25, 0.18))
	_multimesh(trunk, spots, Vector3(0, 1.7, 0))
	for blob: Array in [[1.75, Vector3(0, 4.2, 0), Color(0.24, 0.46, 0.2)], [1.25, Vector3(0.9, 5.1, 0.5), Color(0.36, 0.58, 0.24)], [1.1, Vector3(-0.8, 5.0, -0.6), Color(0.3, 0.53, 0.22)]]:
		_multimesh(_blob(blob[0], blob[2]), spots, blob[1])


func _blob(radius: float, color: Color) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 1.8
	ball.radial_segments = 8 if radius > 0.5 else 6
	ball.rings = 3 if radius > 0.5 else 2
	ball.material = _flat_material(color)
	return ball


## Hedges and hydrangeas along the bendy block.
func _build_flowers() -> void:
	var hedge: Array[Transform3D] = []
	var blooms: Array[Array] = [[], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var i := 0
	for p: Array in track.city["flowers"]:
		var at := Vector3(p[0], p[2], p[1])
		hedge.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.15, 0.95, 1.15)), at + Vector3.UP * 0.5))
		for k in 4:
			var angle := rng.randf() * TAU
			blooms[(i + k) % 3].append(Transform3D(Basis.IDENTITY, at + Vector3(cos(angle) * 0.8, 1.05 + rng.randf() * 0.35, sin(angle) * 0.8)))
		i += 1
	_multimesh(_blob(1.0, Color(0.2, 0.44, 0.19)), hedge, Vector3.ZERO)
	var colors: Array[Color] = [Color(1.0, 0.35, 0.6), Color(0.6, 0.42, 0.98), Color(1.0, 0.95, 0.98)]
	for k in 3:
		var spots: Array[Transform3D] = []
		spots.assign(blooms[k])
		_multimesh(_blob(0.36, colors[k]), spots, Vector3.ZERO)
