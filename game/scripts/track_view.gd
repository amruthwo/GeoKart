class_name TrackView
extends Node3D
## Builds the visible world for a Track.

const WALL_HEIGHT := 0.9
const CELL := 6.0
const STRETCH := 60        ## rings of road in each piece, about 200 m

var track: Track
var _noise: NoiseTexture2D


func build(source: Track) -> void:
	track = source
	_noise = NoiseTexture2D.new()
	_noise.width = 256
	_noise.height = 256
	_noise.seamless = true
	_noise.generate_mipmaps = true
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	n.fractal_octaves = 4
	_noise.noise = n
	_build_road()
	_build_walls()
	_build_banks()
	_build_ground()
	_build_pads()
	_build_jumps()
	_build_arch(track.start + 1.2)
	if track.open:
		_build_arch(track.finish + 1.2)
		_build_ends()
	_build_arrows()


func _shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	m.set_shader_parameter("noise_tex", _noise)
	return m


## Sweeps a cross-section of (lateral, up) points around the track.
var _only := PackedByteArray()   ## when it's set, just these samples get walls
var _town := PackedByteArray()   ## 1 for samples in town, on roads that go in and out of it


func _sweep(section: PackedVector2Array, material: Material, u_from_lateral := true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rough := not track.dirt.is_empty()
	var mixed := not _town.is_empty()
	var count := track.size()
	var wide := section.size()
	var rings := count if track.open else count + 1
	for i in rings:
		var k := i % count
		var along := track.length if i == count else track.dists[i]
		for s in wide:
			if rough or mixed:
				st.set_uv2(Vector2(track.dirt[k] if rough else 0, _town[k] if mixed else 0))
			st.set_uv(Vector2(section[s].x if u_from_lateral else section[s].y, along))
			st.add_vertex(track.centers[k] + track.rights[k] * section[s].x + Vector3.UP * (section[s].y + track.banks[k] * section[s].x))
	for i in rings - 1:
		if not _only.is_empty() and _only[i % count] == 0:
			continue
		for s in wide - 1:
			var a := i * wide + s
			var b := a + wide
			for v: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(v)
	st.generate_normals()
	_add_stretches(st.commit_to_arrays(), material, (wide - 1) * 6 * STRETCH)


## Cuts a strip into pieces, so the parts out of view or far away cost nothing.
func _add_stretches(arrays: Array, material: Material, each: int) -> void:
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for from in range(0, order.size(), each):
		var piece := order.slice(from, from + each)
		var sorted := piece.duplicate()
		sorted.sort()
		var low := sorted[0]
		var high := sorted[sorted.size() - 1] + 1
		for i in piece.size():
			piece[i] -= low
		var part := []
		part.resize(Mesh.ARRAY_MAX)
		for kind in Mesh.ARRAY_MAX:
			if arrays[kind] != null and kind != Mesh.ARRAY_INDEX:
				var per: int = arrays[kind].size() / arrays[Mesh.ARRAY_VERTEX].size()
				part[kind] = arrays[kind].slice(low * per, high * per)
		part[Mesh.ARRAY_INDEX] = piece
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
		mesh.surface_set_material(0, material)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		add_child(node)


func _road_material() -> ShaderMaterial:
	var m := _shader("res://scripts/road.gdshader")
	m.set_shader_parameter("half_width", track.half_width)
	var look: String = track.city.get("look", "")
	m.set_shader_parameter("dark", 0.45 if look == "night" or (look == "" and track.city.get("theme", "las_vegas") == "las_vegas") else 1.0)
	_set_lines(m)
	return m


func _set_lines(m: ShaderMaterial) -> void:
	m.set_shader_parameter("start_line", track.start + 1.2)
	m.set_shader_parameter("finish_line", track.finish + 1.2 if track.open else -100.0)


## Walls across both ends of an open road.
func _build_ends() -> void:
	var wide := (track.half_width + track.verge + 0.3) * 2.0
	for dist: float in [1.0, track.length - 1.0]:
		var at := _on_road(dist)
		var block := BoxMesh.new()
		block.size = Vector3(wide, 3.0, 0.8)
		block.material = _flat_material(Color(0.95, 0.3, 0.45), 0.2)
		var node := MeshInstance3D.new()
		node.mesh = block
		node.transform = at.translated_local(Vector3.UP * 0.6)
		add_child(node)


func _build_road() -> void:
	var m := _road_material()
	var edge := track.half_width + track.verge + 0.3
	_sweep(PackedVector2Array([Vector2(-edge, 0), Vector2(-track.half_width, 0), Vector2(0, 0), Vector2(track.half_width, 0), Vector2(edge, 0)]), m)
	if _decked():
		# The underside, for driving beneath.
		_sweep(PackedVector2Array([Vector2(edge, -1.6), Vector2(-edge, -1.6)]), _flat_material(Color(0.4, 0.4, 0.46)), false)


## Whether the road crosses bridges, where nothing should hang far below it.
func _decked() -> bool:
	return track.city.get("flyovers", 0) > 0 or not (track.city.get("spans", []) as Array).is_empty()


func _build_walls() -> void:
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.72, 0.74, 0.78)
	wall.roughness = 0.6
	var stripe := StandardMaterial3D.new()
	stripe.albedo_color = Color(1.0, 0.25, 0.45)
	stripe.emission_enabled = true
	stripe.emission = Color(1.0, 0.2, 0.4)
	stripe.emission_energy_multiplier = 0.5
	var x := track.half_width + track.verge
	for side: float in [-1.0, 1.0]:
		var inner := x * side
		var outer := (x + 0.3) * side
		var points := [Vector2(inner, -0.1), Vector2(inner, WALL_HEIGHT), Vector2(outer, WALL_HEIGHT), Vector2(outer, -1.8 if _decked() else -5.0)]
		var band := [Vector2(inner - 0.02 * side, 0.5), Vector2(inner - 0.02 * side, 0.68)]
		if side > 0:
			_sweep(PackedVector2Array(points), wall, false)
			_sweep(PackedVector2Array(band), stripe, false)
		else:
			points.reverse()
			band.reverse()
			_sweep(PackedVector2Array(points), wall, false)
			_sweep(PackedVector2Array(band), stripe, false)


## Mountain roads are cut into the slope, and their outer edge can be far above the ground. Stone walls hold it up.
func _build_banks() -> void:
	if not track.city.has("ground"):
		return
	var g: Dictionary = track.city["ground"]
	var skip := PackedByteArray()
	skip.resize(track.size())
	for s: Array in track.city.get("spans", []):
		for i in track.size():
			if track.dists[i] >= s[0] * track.length - 3.0 and track.dists[i] <= s[1] * track.length + 3.0:
				skip[i] = 1
	var x := track.half_width + track.verge + 0.28
	var top := -1.0
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/stone.gdshader")
	m.set_shader_parameter("night", float(track.city.get("look", "") == "night"))
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var many := 0
		var last := []
		for k in track.size() + (0 if track.open else 1):
			var i := k % track.size()
			var edge := track.centers[i] + track.rights[i] * x * side + Vector3.UP * (track.banks[i] * x * side + top)
			var foot := INF
			for out: float in [0.0, 3.0, 6.0]:
				var h := Ground.height(g, edge.x + track.rights[i].x * side * out, edge.z + track.rights[i].z * side * out)
				if h > -1e5:
					foot = minf(foot, h)
			var now := []
			if not skip[i] and foot < edge.y - 0.5 and not _race_below(i, edge):
				var along := track.length if k == track.size() else track.dists[i]
				now = [edge, Vector3(edge.x, maxf(foot - 1.0, edge.y - 45.0), edge.z), along]
			if not now.is_empty() and not last.is_empty():
				for v: Array in [[last, 0], [last, 1], [now, 0], [now, 0], [last, 1], [now, 1]] if side > 0 else [[last, 0], [now, 0], [last, 1], [now, 0], [now, 1], [last, 1]]:
					var p: Vector3 = v[0][v[1]]
					st.set_uv(Vector2(v[0][2], p.y))
					st.add_vertex(p)
				many += 1
			last = now
		if many > 0:
			st.generate_normals()
			st.index()
			_add_stretches(st.commit_to_arrays(), m, 6 * STRETCH)


## Whether another part of the race passes under the edge of the road here.
func _race_below(i: int, edge: Vector3) -> bool:
	for j in track._in_square(Vector2(edge.x, edge.z)):
		var gap := absf(track.dists[j] - track.dists[i])
		if not track.open:
			gap = minf(gap, track.length - gap)
		if gap > 40.0 and track.centers[j].y < edge.y - 3.0 and Vector2(track.centers[j].x - edge.x, track.centers[j].z - edge.z).length() < track.half_width + track.verge:
			return true
	return false


func _build_ground() -> void:
	var box := AABB(track.centers[0], Vector3.ZERO)
	for c in track.centers:
		box = box.expand(c)
	box = box.grow(150)
	var hills := FastNoiseLite.new()
	hills.frequency = 0.012
	var cols := int(box.size.x / CELL) + 1
	var rows := int(box.size.z / CELL) + 1
	var shoulder := track.half_width + track.verge
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for r in rows:
		for c in cols:
			var p := Vector3(box.position.x + c * CELL, 0, box.position.z + r * CELL)
			var best := INF
			var base := 0.0
			for i in range(0, track.size(), 3):
				var q := track.centers[i]
				var d := (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z)
				if d < best:
					best = d
					base = q.y - track.lift(track.banks[i])
			var away := maxf(sqrt(best) - shoulder - CELL, 0.0)
			p.y = lerpf(base - 1.2, hills.get_noise_2d(p.x, p.z) * 16.0 + away * 0.06, smoothstep(0.0, 60.0, away))
			st.add_vertex(p)
			if away > 4.0 and rng.randf() < 0.1:
				var s := rng.randf_range(0.8, 1.6)
				spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p - Vector3.UP * 0.3))
	for r in rows - 1:
		for c in cols - 1:
			var a := r * cols + c
			for v: int in [a, a + 1, a + cols, a + 1, a + cols + 1, a + cols]:
				st.add_index(v)
	st.generate_normals()
	st.set_material(_shader("res://scripts/ground.gdshader"))
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	add_child(ground)
	_scatter(spots)


func _scatter(spots: Array[Transform3D]) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.3
	trunk.height = 3.0
	trunk.radial_segments = 6
	trunk.rings = 1
	trunk.material = _flat_material(Color(0.25, 0.15, 0.09))
	_multimesh(trunk, spots, Vector3.UP * 1.5)
	for layer in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 2.1 - layer * 0.5
		cone.height = 2.6
		cone.radial_segments = 8
		cone.rings = 1
		cone.material = _flat_material(Color(0.06, 0.21, 0.11).lerp(Color(0.18, 0.38, 0.14), layer / 2.0))
		_multimesh(cone, spots, Vector3.UP * (3.2 + layer * 1.4))


func _multimesh(mesh: Mesh, spots: Array[Transform3D], offset: Vector3) -> void:
	for ids: PackedInt32Array in _patches(spots):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for k in ids.size():
			mm.set_instance_transform(k, spots[ids[k]].translated_local(offset))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		add_child(node)


## Many copies are drawn a patch of the map at a time, so the ones out of view cost nothing.
static func _patches(spots: Array[Transform3D]) -> Array:
	var cells := {}
	for i in spots.size():
		var key := Vector2i((Vector2(spots[i].origin.x, spots[i].origin.z) / 260.0).floor()) if spots.size() > 60 else Vector2i.ZERO
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		cells[key].append(i)
	return cells.values()


func _flat_material(color: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


## Beside the road at its real height, ignoring banking, for things standing on the ground.
func _on_ground(dist: float) -> Transform3D:
	var right := track.right_at(dist)
	var ahead := Vector3(right.z, 0, -right.x)
	return Transform3D(Basis(right, Vector3.UP, -ahead), track.point_at(dist) - Vector3.UP * track.lift(track.bank_at(dist)))


func _on_road(dist: float) -> Transform3D:
	var right := (track.right_at(dist) + Vector3.UP * track.bank_at(dist)).normalized()
	var ahead := (track.point_at(dist + 1.5) - track.point_at(dist - 1.5)).normalized()
	return Transform3D(Basis(right, right.cross(ahead).normalized(), -ahead), track.point_at(dist))


func _build_pads() -> void:
	for dist in track.pads:
		var plane := PlaneMesh.new()
		plane.size = Vector2(6, 5)
		plane.material = _shader("res://scripts/pad.gdshader")
		var node := MeshInstance3D.new()
		node.mesh = plane
		node.transform = _on_road(dist).translated_local(Vector3.UP * 0.05)
		add_child(node)


func _build_jumps() -> void:
	const R := KartSim.RAMP
	for dist in track.jumps:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var x := R.x - 0.35
		var a := [Vector3(-x, 0.03, R.z / 2.0), Vector3(x, 0.03, R.z / 2.0), Vector3(-x, R.y, -R.z / 2.0), Vector3(x, R.y, -R.z / 2.0)]
		var low := [Vector3(-x - 0.35, 0, -R.z / 2.0), Vector3(x + 0.35, 0, -R.z / 2.0)]
		# The way up has arrows. The sides and back are plain, marked by a V below zero.
		for face: Array in [[a[0], a[2], a[3], a[0], a[3], a[1]], [a[0], low[0], a[2]], [a[1], a[3], low[1]], [low[1], a[3], a[2], low[1], a[2], low[0]]]:
			var top: bool = face[1] == a[2] and face.size() == 6
			for v: Vector3 in face:
				st.set_uv(Vector2(v.x / x * 0.5 + 0.5, 0.5 + v.z / R.z) if top else Vector2(0, -9))
				st.add_vertex(v)
		var node := MeshInstance3D.new()
		node.mesh = st.commit()
		node.material_override = _shader("res://scripts/ramp.gdshader")
		node.transform = _on_road(dist)
		add_child(node)


func _arch_reach() -> float:
	return track.half_width + track.verge + 0.6


func _build_arch(dist: float) -> void:
	var arch := Node3D.new()
	arch.transform = _on_road(dist)
	add_child(arch)
	var x := _arch_reach()
	for part: Array in [
		[Vector3(0.7, 10, 0.7), Vector3(-x, 5, 0)], [Vector3(0.7, 10, 0.7), Vector3(x, 5, 0)],
		[Vector3(x * 2 + 0.7, 2.6, 0.5), Vector3(0, 9.0, 0)],
	]:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		mesh.material = _flat_material(Color(0.1, 0.07, 0.25))
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = part[1]
		arch.add_child(node)
	var logo := Sprite3D.new()
	logo.texture = load("res://logo.png")
	logo.pixel_size = 17.0 / logo.texture.get_width()
	logo.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	logo.double_sided = false
	logo.position = Vector3(0, 9.0, 0.35)
	arch.add_child(logo)


## Which way arrows point along a panel's own X axis. Panels face the road, so on the right-hand
## wall (outside = 1) the direction of travel runs toward -X, and on the left-hand wall toward +X.
static func arrow_way(outside: float) -> float:
	return -outside


## Animated arrows on the outside of tight corners.
func _build_arrows() -> void:
	var spots := {1.0: [] as Array[Transform3D], -1.0: [] as Array[Transform3D]}
	var step := 7.0
	var dist := 0.0
	while dist < track.length:
		var turn := track.right_at(dist - 6.0).signed_angle_to(track.right_at(dist + 6.0), Vector3.UP)
		if absf(turn) > 12.0 / 42.0:
			# Turning left (positive) means the outside wall is on the right.
			var outside := signf(turn)
			var road := _on_road(dist)
			var inward := -track.right_at(dist) * outside
			var basis := Basis(Vector3.UP.cross(inward), Vector3.UP, inward)
			spots[outside].append(Transform3D(basis, road.origin + road.basis.x * outside * (track.half_width + track.verge + 0.1) + Vector3.UP * 2.0))
		dist += step
	for outside: float in spots:
		var quad := QuadMesh.new()
		quad.size = Vector2(6.2, 1.8)
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/chevron.gdshader")
		m.set_shader_parameter("way", arrow_way(outside))
		quad.material = m
		_multimesh(quad, spots[outside], Vector3.ZERO)
