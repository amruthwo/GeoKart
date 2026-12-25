class_name CustomView
extends SanFranciscoView
## Tracks made on the phone. Everything comes from the track file, dressed for its part of the world.

var _kit := {}
var _far := Node3D.new()       ## hills and clouds, which stay as far away as the horizon
var _sky := Node3D.new()
var _birds: Array[Node3D] = []


func build(source: Track) -> void:
	_kit = Region.KITS[source.city.get("region", "europe")]
	bays = source.city.get("region", "") == "pacificcoast"
	super.build(source)


func _build_extras() -> void:
	super._build_extras()
	_build_streets()
	_build_props()
	_build_spans()
	_build_horizon()
	_build_birds()


func _dark() -> bool:
	return track.city.get("look", "") == "night"


func _process(dt: float) -> void:
	super._process(dt)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_far.position = Vector3(camera.global_position.x, 0, camera.global_position.z)
	_sky.rotation.y += dt * 0.004
	for i in _birds.size():
		_birds[i].rotation.y += dt * (0.22 + 0.05 * i)


## Height of the drawn ground.
func _ground_at(x: float, z: float) -> float:
	var g: Dictionary = track.city["ground"]
	var cols := int(g["cols"])
	var h: Array = g["h"]
	var c := clampi(roundi((x - g["x"]) / g["cell"]), 0, cols - 1)
	var r := clampi(roundi((z - g["z"]) / g["cell"]), 0, h.size() / cols - 1)
	return h[r * cols + c]


## Whether the racing road passes through here at about this height.
func _on_track(at: Vector2, reach: float, low := -INF, high := INF) -> bool:
	for i in range(0, track.size(), 3):
		var c := track.centers[i]
		if Vector2(c.x, c.z).distance_squared_to(at) < reach * reach and c.y > low and c.y < high:
			return true
	return false


# --- Buildings
func _add_building(st: SurfaceTool, b: Dictionary) -> void:
	super._add_building(st, b)
	var points := PackedVector2Array()
	for i in range(0, b["p"].size(), 2):
		points.append(Vector2(b["p"][i], b["p"][i + 1]))
	var tall: float = b["h"]
	var top: float = b["y"] + tall
	# The snuggest box along the longest wall.
	var along := Vector2.RIGHT
	var longest := 0.0
	for i in points.size():
		var d := points[(i + 1) % points.size()] - points[i]
		if d.length() > longest:
			longest = d.length()
			along = d.normalized()
	var across := Vector2(-along.y, along.x)
	var low := Vector2(INF, INF)
	var high := -low
	var area := 0.0
	for i in points.size():
		var p := Vector2(points[i].dot(along), points[i].dot(across))
		low = low.min(p)
		high = high.max(p)
		area += points[i].cross(points[(i + 1) % points.size()]) / 2.0
	var size := high - low
	var dark := 0.4 if _dark() else 1.0
	var boxy := absf(area) > size.x * size.y * 0.8
	var style: String = _kit["roof"]
	if boxy and style != "flat" and tall - float(b["b"]) < 21.0 and maxf(size.x, size.y) < 34.0:
		var tone: Color = _kit["tiles"]
		tone = tone.lerp(Color(tone.g, tone.g, tone.b), float(b["s"]) * 0.25) * (0.85 + 0.3 * fmod(b["s"] * 13.0, 1.0)) * dark
		var over := 1.0 if style == "eaves" else 0.5
		var rise := minf(minf(size.x, size.y) * (0.42 if style == "gable" else 0.28), 4.5)
		_roof(st, along, across, low - Vector2.ONE * over, high + Vector2.ONE * over, top - 0.1, rise, style != "gable", tone)
	elif boxy and minf(size.x, size.y) > 7.0:
		# Flat roofs get a stair house, and in the city a water tank.
		var c := (low + high) / 2.0 + size * 0.18
		_block(st, along, across, c, Vector2(3.0, 2.6), top, 2.3, Color(0.75, 0.72, 0.68) * dark)
		_block(st, along, across, c - size * 0.36, Vector2(1.7, 1.7), top, 1.5, (_kit["tiles"] as Color).lerp(Color(0.7, 0.75, 0.8), 0.5) * dark)
	if b.has("n") and _kit["balcony"]:
		_balconies(st, points, signf(area), b, dark)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, up: Vector3, tone: Color, uv_a := Vector2.ZERO, uv_b := Vector2.ZERO, uv_c := Vector2.ZERO) -> void:
	st.set_color(Color(tone.r, tone.g, tone.b, 0.5))
	st.set_normal(up)
	st.set_uv2(Vector2(10, 2))
	for v: Array in [[a, uv_a], [b, uv_b], [c, uv_c]]:
		st.set_uv(v[1])
		st.add_vertex(v[0])


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, up: Vector3, tone: Color) -> void:
	var wide := a.distance_to(b)
	var deep := a.distance_to(d)
	_tri(st, a, b, c, up, tone, Vector2.ZERO, Vector2(wide, 0), Vector2(wide, deep))
	_tri(st, a, c, d, up, tone, Vector2.ZERO, Vector2(wide, deep), Vector2(0, deep))


func _roof(st: SurfaceTool, u: Vector2, v: Vector2, low: Vector2, high: Vector2, y: float, rise: float, hip: bool, tone: Color) -> void:
	if high.x - low.x < high.y - low.y:
		# Run the ridge along the longer side.
		var t := u
		u = v
		v = -t
		var l := Vector2(low.y, -high.x)
		high = Vector2(high.y, -low.x)
		low = l
	var at := func(a: float, b: float, h: float) -> Vector3:
		var p := u * a + v * b
		return Vector3(p.x, y + h, p.y)
	var mid := (low.y + high.y) / 2.0
	var half := (high.y - low.y) / 2.0
	var inset := minf(half, (high.x - low.x) * 0.45) if hip else 0.0
	var r0: Vector3 = at.call(low.x + inset, mid, rise)
	var r1: Vector3 = at.call(high.x - inset, mid, rise)
	var c0: Vector3 = at.call(low.x, low.y, 0.0)
	var c1: Vector3 = at.call(high.x, low.y, 0.0)
	var c2: Vector3 = at.call(high.x, high.y, 0.0)
	var c3: Vector3 = at.call(low.x, high.y, 0.0)
	var lean := Vector3(v.x, 0, v.y) * (rise / half)
	var side := Vector3(u.x, 0, u.y)
	_quad(st, c0, c1, r1, r0, (Vector3.UP - lean).normalized(), tone)
	_quad(st, c2, c3, r0, r1, (Vector3.UP + lean).normalized(), tone)
	_tri(st, c1, c2, r1, (Vector3.UP * 0.6 + side).normalized(), tone if hip else Color(0.86, 0.8, 0.7) * tone.v)
	_tri(st, c3, c0, r0, (Vector3.UP * 0.6 - side).normalized(), tone if hip else Color(0.86, 0.8, 0.7) * tone.v)


func _block(st: SurfaceTool, u: Vector2, v: Vector2, c: Vector2, size: Vector2, y: float, tall: float, tone: Color) -> void:
	var p := PackedVector3Array()
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q := u * (c.x + k.x * size.x / 2.0) + v * (c.y + k.y * size.y / 2.0)
		p.append(Vector3(q.x, y, q.y))
	var up := Vector3.UP * tall
	for k in 4:
		var a := p[k]
		var b := p[(k + 1) % 4]
		_quad(st, a, b, b + up, a + up, (b - a).normalized().cross(Vector3.UP), tone)
	_quad(st, p[0] + up, p[1] + up, p[2] + up, p[3] + up, Vector3.UP, tone)


## A balcony on every floor above the shops, on walls that face the road.
func _balconies(st: SurfaceTool, points: PackedVector2Array, way: float, b: Dictionary, dark: float) -> void:
	var tone := Color(b["t"][0], b["t"][1], b["t"][2]).lightened(0.35) * dark
	var middle := Vector2.ZERO
	for p in points:
		middle += p
	middle /= points.size()
	var road := middle
	var best := INF
	for q in _near:
		if q.distance_squared_to(middle) < best:
			best = q.distance_squared_to(middle)
			road = q
	for i in points.size():
		var a := points[i]
		var c := points[(i + 1) % points.size()]
		var run := a.distance_to(c)
		var dir := (c - a) / maxf(run, 0.001)
		var out := Vector2(dir.y, -dir.x) * way
		if run < 6.0 or (road - (a + c) / 2.0).normalized().dot(out) < 0.6:
			continue
		var o := Vector3(out.x, 0, out.y) * 1.15
		var y: float = b["b"] + 2.85
		while y < float(b["h"]) - 2.4:
			for k in int(run / 5.2):
				var m := a.lerp(c, (k + 0.5) / int(run / 5.2))
				var l := Vector3(m.x - dir.x * 1.5, b["y"] + y, m.y - dir.y * 1.5)
				var r := Vector3(m.x + dir.x * 1.5, b["y"] + y, m.y + dir.y * 1.5)
				var rail := Vector3.UP * 0.85
				_quad(st, l, r, r + o, l + o, Vector3.UP, tone)
				_quad(st, l + o, r + o, r + o + rail, l + o + rail, o.normalized(), tone)
				_quad(st, l, l + o, l + o + rail, l + rail, Vector3(-dir.x, 0, -dir.y), tone)
				_quad(st, r, r + o, r + o + rail, r + rail, Vector3(dir.x, 0, dir.y), tone)
			y += 2.8


# --- Trees
func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var kinds := {}
	for p: Array in track.city["trees"]:
		var kind := int(p[3]) if p.size() > 3 else 0
		if not kinds.has(kind):
			kinds[kind] = [] as Array[Transform3D]
		kinds[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.3)), Vector3(p[0], p[2] - 0.5, p[1])))
	var bark := Color(0.36, 0.25, 0.18)
	for kind: int in kinds:
		var parts: Array = []
		match kind:
			1: parts = [[_cone(0.25, 0.2, 2.0, bark), 1.0], [_cone(2.0, 0.6, 2.4, Color(0.14, 0.36, 0.2)), 2.7], [_cone(1.6, 0.35, 2.2, Color(0.17, 0.41, 0.22)), 4.3], [_cone(1.15, 0.0, 2.4, Color(0.2, 0.46, 0.25)), 6.0]]
			2: parts = [[_cone(0.18, 0.15, 1.2, bark), 0.6], [_cone(0.95, 0.8, 3.0, Color(0.13, 0.33, 0.17)), 2.4], [_cone(0.8, 0.0, 4.0, Color(0.15, 0.38, 0.19)), 5.8]]
			4: parts = [[_cone(0.42, 0.36, 4.2, Color(0.25, 0.5, 0.26)), 2.1]]
			6: parts = [[_cone(0.24, 0.16, 3.6, bark), 1.8], [_blob(2.7, Color(0.42, 0.52, 0.2)), 4.4]]
			7: parts = [[_cone(0.16, 0.12, 4.6, Color(0.92, 0.9, 0.86)), 2.3], [_blob(1.3, Color(0.5, 0.66, 0.26)), 4.6], [_blob(1.0, Color(0.58, 0.74, 0.3)), 6.1]]
			3:
				_multimesh(_cone(0.26, 0.17, 7.0, Color(0.52, 0.4, 0.28)), kinds[kind], Vector3(0, 3.5, 0))
				_multimesh(_palm_crown(), kinds[kind], Vector3(0, 7.0, 0))
				continue
			_:
				var pink := kind == 5
				var leaf := Color(1.0, 0.66, 0.78) if pink else Color(0.24, 0.46, 0.2)
				_multimesh(_cone(0.24, 0.15, 3.4, bark), kinds[kind], Vector3(0, 1.7, 0))
				_multimesh(_blob(1.75, leaf), kinds[kind], Vector3(0, 4.2, 0))
				_multimesh(_blob(1.25, leaf.lightened(0.14)), kinds[kind], Vector3(0.9, 5.1, 0.5))
				_multimesh(_blob(1.1, leaf.lightened(0.07)), kinds[kind], Vector3(-0.8, 5.0, -0.6))
				continue
		for part: Array in parts:
			var spots: Array[Transform3D] = kinds[kind]
			if kind == 6 and part[0] is SphereMesh:
				var wide: Array[Transform3D] = []
				for t in spots:
					wide.append(t.translated_local(Vector3(0, 4.6, 0)) * Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.36, 1.0)), Vector3.ZERO))
				_multimesh(part[0], wide, Vector3.ZERO)
			else:
				_multimesh(part[0], spots, Vector3(0, part[1], 0))
		if kind == 4:
			for side: float in [-1.0, 1.0]:
				_multimesh(_cone(0.24, 0.2, 1.5, Color(0.28, 0.54, 0.28)), kinds[kind], Vector3(side * 0.85, 2.9 + side * 0.4, 0))
				_multimesh(_blob(0.36, Color(0.28, 0.54, 0.28)), kinds[kind], Vector3(side * 0.6, 2.2 + side * 0.4, 0))


func _cone(low: float, high: float, tall: float, color: Color) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = low
	m.top_radius = high
	m.height = tall
	m.radial_segments = 8
	m.rings = 1
	m.material = _flat_material(color)
	return m


# --- Things beside the road
## Draws every copy of a model in one go per part.
func _stamp(model: Node3D, spots: Array[Transform3D], shadows := true) -> void:
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		var moved: Array[Transform3D] = []
		for t in spots:
			moved.append(t * part.transform)
		var ball := part.mesh as SphereMesh
		if ball:
			ball.radial_segments = 14
			ball.rings = 6
		_multimesh(part.mesh, moved, Vector3.ZERO)
		var node := get_child(get_child_count() - 1) as MultiMeshInstance3D
		node.material_override = part.material_override
		if not shadows:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.free()


func _build_props() -> void:
	var spots := {}
	for p: Array in track.city.get("props", []):
		if not spots.has(p[0]):
			spots[p[0]] = [] as Array[Transform3D]
		spots[p[0]].append(Transform3D(Basis(Vector3.UP, p[4]), Vector3(p[1], p[2], p[3])))
	for kind: String in spots:
		match kind:
			"crowd": _build_crowd(spots[kind])
			"bunting": _build_bunting(spots[kind])
			_: _stamp(Roadside.make(kind, _dark()), spots[kind], kind != "lamp")
	if track.city.get("region", "") in ["anatolia", "savanna", "southwest"]:
		var high: Array[Transform3D] = []
		for k in 5:
			var c := track.point_at(track.length * (0.08 + k * 0.2))
			high.append(Transform3D(Basis(Vector3.UP, k * 1.3), c + Vector3(sin(k * 2.4) * 120.0, 48.0 + k * 13.0, cos(k * 2.4) * 120.0)))
		var balloon := Node3D.new()
		SetPieces.balloon(balloon)
		_stamp(balloon, high, false)


func _colored(mesh: Mesh, spots: Array[Transform3D], colors: PackedColorArray, material: Material) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _build_crowd(groups: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var bodies: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var shirts := PackedColorArray()
	var skins := PackedColorArray()
	for g in groups:
		for k in 6:
			var t := g.translated_local(Vector3(-2.6 + k * 1.05 + rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.9, 0.5)))
			var size := rng.randf_range(0.85, 1.15)
			bodies.append(t.translated_local(Vector3(0, 0.75 * size, 0)).scaled_local(Vector3.ONE * size))
			heads.append(t.translated_local(Vector3(0, 1.62 * size, 0)).scaled_local(Vector3.ONE * size))
			shirts.append(Color.from_hsv(rng.randf(), rng.randf_range(0.45, 0.85), rng.randf_range(0.75, 1.0)))
			skins.append([Color(0.98, 0.82, 0.68), Color(0.86, 0.64, 0.46), Color(0.62, 0.42, 0.3), Color(0.42, 0.28, 0.2)][rng.randi() % 4])
	var body := CylinderMesh.new()
	body.bottom_radius = 0.24
	body.top_radius = 0.36
	body.height = 1.4
	body.radial_segments = 7
	body.rings = 1
	var head := SphereMesh.new()
	head.radius = 0.27
	head.height = 0.56
	head.radial_segments = 8
	head.rings = 4
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/crowd.gdshader")
	_colored(body, bodies, shirts, m)
	_colored(head, heads, skins, m)


## Strings of little flags across the road.
func _build_bunting(spans: Array[Transform3D]) -> void:
	var flags: Array[Transform3D] = []
	var colors := PackedColorArray()
	var posts: Array[Transform3D] = []
	var paint: Array = _kit["paint"]
	var wide := (track.half_width + track.verge) * 2.0 + 1.6
	for g in spans:
		for side: float in [-1.0, 1.0]:
			posts.append(g.translated_local(Vector3(side * wide / 2.0, 3.6, 0)))
		for k in 22:
			var t := (k + 0.5) / 22.0 * 2.0 - 1.0
			flags.append(g.translated_local(Vector3(t * wide / 2.0, 6.0 + t * t * 1.0, 0)).rotated_local(Vector3.FORWARD, PI))
			colors.append((paint[k % paint.size()] as Color).lerp(Color.from_hsv(k * 0.27, 0.85, 1.0), 0.65))
	var flag := PrismMesh.new()
	flag.size = Vector3(0.72, 0.9, 0.05)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	_colored(flag, flags, colors, m)
	_multimesh(_cone(0.12, 0.1, 7.4, Color(0.92, 0.9, 0.86)), posts, Vector3.ZERO)


# --- Streets, bridges and tunnels
func _build_streets() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/street.gdshader")
	m.set_shader_parameter("night", float(_dark()))
	var chunks := {}
	var pillars: Array[Transform3D] = []
	var cars: Array[Transform3D] = []
	var paints := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for s: Array in track.city.get("streets", []):
		var key := Vector2i(floori(s[2] / 170.0), floori(s[4] / 170.0))
		if not chunks.has(key):
			var fresh := SurfaceTool.new()
			fresh.begin(Mesh.PRIMITIVE_TRIANGLES)
			chunks[key] = fresh
		var st: SurfaceTool = chunks[key]
		var half: float = s[0] / 2.0
		var kind := int(s[1])
		var count := (s.size() - 2) / 3
		var walked := 0.0
		var before := []
		for i in count:
			var c := Vector3(s[2 + i * 3], s[3 + i * 3], s[4 + i * 3])
			var n := mini(i + 1, count - 1)
			var b := maxi(n - 1, 0)
			var way := Vector3(s[2 + n * 3] - s[2 + b * 3], 0, s[4 + n * 3] - s[4 + b * 3]).normalized()
			var right := Vector3(-way.z, 0, way.x)
			var now := [c - right * half, c + right * half, walked, c]
			if i > 0:
				walked += (before[3] as Vector3).distance_to(c)
				now[2] = walked
				_street_quad(st, before[0], before[1], now[1], now[0], half, before[2], walked, false)
				if kind > 0:
					for side in 2:
						var a: Vector3 = before[side]
						var d: Vector3 = now[side]
						var rail := Vector3.UP * (0.8 if kind == 2 else 0.0)
						var a_low := a - Vector3.UP * 1.0
						var d_low := d - Vector3.UP * 1.0
						if kind == 1 and not _on_track(Vector2(a.x, a.z), track.half_width + track.verge + 4.0, -INF, a.y - 3.0):
							a_low.y = minf(_ground_at(a.x, a.z) - 1.0, a.y - 0.2)
							d_low.y = minf(_ground_at(d.x, d.z) - 1.0, d.y - 0.2)
						_street_quad(st, a_low, a + rail, d + rail, d_low, half, 0, 1, true)
				if kind == 2:
					var drop := Vector3.UP
					_street_quad(st, before[0] - drop, before[1] - drop, now[1] - drop, now[0] - drop, half, 0, 1, true)
					if i % 4 == 2:
						var floor_y := _ground_at(c.x, c.z) - 0.5
						if c.y - floor_y > 2.5 and not _on_track(Vector2(c.x, c.z), track.half_width + track.verge + 1.5):
							pillars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1, (c.y - 1.0 - floor_y), 1)), Vector3(c.x, (c.y - 1.0 + floor_y) / 2.0, c.z)))
				elif kind == 0 and half > 2.4 and i % 2 == 0 and rng.randf() < 0.3 and cars.size() < 260:
					var side := 1.0 if rng.randf() < 0.5 else -1.0
					cars.append(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), c + right * side * (half - 1.4)))
					paints.append([Color(0.92, 0.92, 0.94), Color(0.2, 0.22, 0.28), Color(0.75, 0.16, 0.16), Color(0.2, 0.4, 0.75), Color(0.68, 0.7, 0.74), Color(0.95, 0.75, 0.15)][rng.randi() % 6])
			before = now
	for st: SurfaceTool in chunks.values():
		st.generate_normals()
		var node := MeshInstance3D.new()
		node.mesh = st.commit()
		node.material_override = m
		add_child(node)
	if not pillars.is_empty():
		_multimesh(_cone(0.8, 0.8, 1.0, Color(0.55, 0.54, 0.55)), pillars, Vector3.ZERO)
	_build_parked(cars, paints)


func _street_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, half: float, from: float, to: float, plain: bool) -> void:
	st.set_uv2(Vector2(half, float(plain)))
	for v: Array in [[a, -half, from], [b, half, from], [c, half, to], [a, -half, from], [c, half, to], [d, -half, to]]:
		st.set_uv(Vector2(v[1], v[2]))
		st.add_vertex(v[0])


func _build_parked(spots: Array[Transform3D], colors: PackedColorArray) -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.4
	var body := BoxMesh.new()
	body.size = Vector3(1.5, 0.62, 3.6)
	var cabin := PrismMesh.new()
	cabin.size = Vector3(1.3, 0.62, 2.1)
	var low: Array[Transform3D] = []
	var high: Array[Transform3D] = []
	for t in spots:
		low.append(t.translated_local(Vector3(0, 0.62, 0)))
		high.append(t.translated_local(Vector3(0, 1.18, -0.15)))
	_colored(body, low, colors, paint)
	var glass := BoxMesh.new()
	glass.size = Vector3(1.32, 0.52, 1.9)
	glass.material = _flat_material(Color(0.12, 0.17, 0.24))
	if not high.is_empty():
		_multimesh(glass, high, Vector3.ZERO)
		var wheels: Array[Transform3D] = []
		for t in spots:
			for x: float in [-0.7, 0.7]:
				for z: float in [-1.15, 1.15]:
					wheels.append(t.translated_local(Vector3(x, 0.32, z)).rotated_local(Vector3.FORWARD, PI / 2.0))
		_multimesh(_cone(0.32, 0.32, 0.22, Color(0.08, 0.08, 0.1)), wheels, Vector3.ZERO)


## Pillars and towers under the race's own bridges, and walls, roofs and lights in its tunnels.
func _build_spans() -> void:
	var pillars: Array[Transform3D] = []
	for s: Array in track.city.get("spans", []):
		var from: float = s[0] * track.length
		var to: float = s[1] * track.length
		if int(s[2]) > RoadNet.TUNNEL:
			_build_tunnel(from, to)
			continue
		var dist := from + 6.0
		while dist < to - 3.0:
			var c := track.point_at(dist)
			var right := track.right_at(dist)
			for side: float in [-1.0, 1.0]:
				var p := c + right * side * track.half_width * 0.75
				var low := _ground_at(p.x, p.z) - 1.0
				if c.y - low > 3.0 and not _on_track(Vector2(p.x, p.z), track.half_width + track.verge + 1.5, -INF, c.y - 3.5):
					pillars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.3, c.y - 0.4 - low, 1.3)), Vector3(p.x, (c.y - 0.4 + low) / 2.0, p.z)))
			dist += 22.0
		if to - from > 170.0 and int(s[3]) > 0:
			_build_suspension(from, to)
	if not pillars.is_empty():
		_multimesh(_cone(0.8, 0.8, 1.0, Color(0.6, 0.59, 0.6)), pillars, Vector3.ZERO)


func _build_suspension(from: float, to: float) -> void:
	var steel := _flat_material(Color(0.82, 0.84, 0.9), 0.1)
	var x := track.half_width + track.verge + 0.9
	var towers := [lerpf(from, to, 0.22), lerpf(from, to, 0.78)]
	const TALL := 34.0
	for dist: float in towers:
		var t := _on_road(dist)
		var node := Node3D.new()
		node.transform = t
		add_child(node)
		for side: float in [-1.0, 1.0]:
			_box(node, Vector3(1.4, TALL + 24.0, 1.8), Vector3(side * x, TALL / 2.0 - 12.0, 0), steel)
		for y: float in [9.5, 21.0, 32.0]:
			_box(node, Vector3(x * 2.0, 1.4, 1.2), Vector3(0, y, 0), steel)
	var high := func(d: float) -> float:
		var mid: float = (towers[0] + towers[1]) / 2.0
		var half: float = (towers[1] - towers[0]) / 2.0
		var u := absf(d - mid) / half
		if u <= 1.0:
			return 3.0 + (TALL - 3.0) * u * u
		return maxf(TALL * (1.0 - (absf(d - mid) - half) / (from + (to - from) * 0.22 - from)), 0.5)
	var ropes: Array[Transform3D] = []
	var dist := from
	while dist < to - 8.0:
		for side: float in [-1.0, 1.0]:
			var a := track.point_at(dist) + track.right_at(dist) * side * x + Vector3.UP * float(high.call(dist))
			var b := track.point_at(dist + 8.0) + track.right_at(dist + 8.0) * side * x + Vector3.UP * float(high.call(dist + 8.0))
			ropes.append(Transform3D(Basis.looking_at(b - a, Vector3.UP).scaled_local(Vector3(0.4, 0.4, a.distance_to(b))), (a + b) / 2.0))
			var foot := track.point_at(dist) + track.right_at(dist) * side * x
			ropes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.14, maxf(a.y - foot.y, 0.1), 0.14)), (a + foot) / 2.0))
		dist += 8.0
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	bar.material = steel
	_multimesh(bar, ropes, Vector3.ZERO)


func _build_tunnel(from: float, to: float) -> void:
	var x := track.half_width + track.verge + 0.35
	const TALL := 6.4
	var concrete := _flat_material(Color(0.52, 0.5, 0.52), 0.12)
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	var light := _flat_material(Color(1.0, 0.86, 0.55), 1.6)
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	for part: Array in [[[Vector2(-x, -0.5), Vector2(-x, TALL * 0.7), Vector2(-x * 0.72, TALL), Vector2(x * 0.72, TALL), Vector2(x, TALL * 0.7), Vector2(x, -0.5)], concrete], [[Vector2(-x + 0.05, 3.0), Vector2(-x + 0.05, 3.3)], light], [[Vector2(x - 0.05, 3.0), Vector2(x - 0.05, 3.3)], light]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wide: int = part[0].size()
		var rings := maxi(int((to - from) / 4.0), 1) + 1
		for i in rings:
			var t := _on_road(lerpf(from, to, float(i) / (rings - 1)))
			for p: Vector2 in part[0]:
				st.add_vertex(t * Vector3(p.x, p.y, 0))
		for i in rings - 1:
			for k in wide - 1:
				var a := i * wide + k
				for v: int in [a, a + wide, a + 1, a + 1, a + wide, a + wide + 1]:
					st.add_index(v)
		st.generate_normals()
		st.set_material(part[1])
		var node := MeshInstance3D.new()
		node.mesh = st.commit()
		add_child(node)
	for dist: float in [from, to]:
		var gate := Node3D.new()
		gate.transform = _on_road(dist)
		add_child(gate)
		_box(gate, Vector3(x * 2.0 + 4.0, 2.2, 1.2), Vector3(0, TALL + 0.9, 0), concrete)
		for side: float in [-1.0, 1.0]:
			_box(gate, Vector3(2.0, TALL + 3.0, 1.2), Vector3(side * (x + 1.0), TALL / 2.0 - 1.0, 0), concrete)


# --- Far away
func _build_horizon() -> void:
	add_child(_far)
	_far.add_child(_sky)
	var look: String = track.city.get("look", "day")
	var haze: Color = {"night": Color(0.2, 0.08, 0.26), "sunset": Color(0.86, 0.58, 0.5)}.get(look, Color(0.6, 0.74, 0.84))
	var hills: Array = track.city.get("horizon", [])
	if hills.size() > 8:
		var step := TAU / (hills.size() * 4)
		for layer in 2:
			var radius := 840.0 - layer * 60.0
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var last := []
			for i in hills.size() * 4 + 1:
				var f := i / 4.0
				var a: float = hills[int(f) % hills.size()]
				var b: float = hills[(int(f) + 1) % hills.size()]
				var rise := lerpf(a, b, smoothstep(0.0, 1.0, fmod(f, 1.0))) * 1.5
				# A little ruggedness, and lower foothills in front.
				var h := rise * radius * (1.0 if layer == 0 else 0.55) + 4.0 + 5.0 * absf(sin(i * 0.9 + layer * 2.0)) * clampf(rise * 12.0, 0.15, 1.0)
				var way := Vector3(cos(step * i), 0, sin(step * i)) * radius
				var now := [way - Vector3.UP * 160.0, way + Vector3.UP * h]
				if i > 0:
					for v: Vector3 in [last[0], last[1], now[1], last[0], now[1], now[0]]:
						st.add_vertex(v)
				last = now
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.disable_fog = true
			m.albedo_color = haze.lerp(Color(0.2, 0.42, 0.44) if look != "night" else Color(0.05, 0.03, 0.12), 0.25 + 0.22 * layer)
			var node := MeshInstance3D.new()
			node.mesh = st.commit()
			node.material_override = m
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_far.add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var puffs: Array[Transform3D] = []
	for k in 15:
		var angle := TAU * k / 15.0 + rng.randf() * 0.3
		var at := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(560.0, 740.0) + Vector3.UP * rng.randf_range(130.0, 290.0)
		var size := rng.randf_range(20.0, 42.0)
		var side := Vector3(-sin(angle), 0, cos(angle))
		for j in 4:
			puffs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.55, 1.0) * size * [1.0, 0.75, 0.7, 0.5][j]), at + side * size * [0.0, 0.95, -0.9, 1.7][j] + Vector3.UP * size * [0.12, 0.0, -0.04, -0.1][j]))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.disable_fog = true
	white.albedo_color = {"night": Color(0.2, 0.13, 0.34), "sunset": Color(1.0, 0.8, 0.7)}.get(look, Color(1, 1, 1))
	ball.material = white
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = puffs.size()
	for i in puffs.size():
		mm.set_instance_transform(i, puffs[i])
	var clouds := MultiMeshInstance3D.new()
	clouds.multimesh = mm
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_child(clouds)


func _build_birds() -> void:
	if _dark():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(0, 0, -0.5), Vector3(1.5, 0, 0.1), Vector3(0, 0, 0.4), Vector3(0, 0, -0.5), Vector3(-1.5, 0, 0.1), Vector3(0, 0, 0.4)]:
		st.add_vertex(v)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/bird.gdshader")
	st.set_material(m)
	var bird := st.commit()
	for k in 5:
		var pivot := Node3D.new()
		pivot.position = track.point_at(track.length * (0.1 + 0.2 * k)) + Vector3.UP * (22.0 + 5.0 * (k % 3))
		add_child(pivot)
		_birds.append(pivot)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bird
		mm.instance_count = 7
		for i in 7:
			var row := (i + 1) / 2
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(42.0 + (row * 2.4 if i % 2 else -row * 2.4), row * 0.3, row * 2.6)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		pivot.add_child(node)
