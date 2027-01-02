class_name CityView
extends TrackView
## A night city built from real building footprints and heights.

const LAMP_SPACING := 34.0
const CHUNK := 160.0
const NEON: Array[Color] = [Color(1.0, 0.2, 0.55), Color(0.2, 0.85, 1.0), Color(1.0, 0.75, 0.15), Color(0.75, 0.4, 1.0), Color(0.35, 1.0, 0.5)]
const TONES: Array[Color] = [Color(0.62, 0.52, 0.4), Color(0.5, 0.42, 0.42), Color(0.34, 0.36, 0.5), Color(0.58, 0.4, 0.32), Color(0.42, 0.4, 0.46)]

var _wheel: Node3D
var _roof_spots := {}      ## what stands on the roofs


func build(source: Track) -> void:
	super(source)
	_build_buildings()
	_build_extras()
	for mark: Dictionary in track.city["landmarks"]:
		var node := Node3D.new()
		node.position = Vector3(mark["x"], mark["y"], mark["z"])
		node.rotation.y = mark["yaw"]
		add_child(node)
		_build_landmark(node, mark)


func _build_extras() -> void:
	_build_lamps()
	_build_palms()
	_build_signs()
	_build_bridges()
	_build_props()


func _build_landmark(node: Node3D, mark: Dictionary) -> void:
	match mark["kind"]:
		"orb": _build_orb(node, mark["r"])
		"wheel": _build_wheel(node)
		"tower": _build_tower(node)
		"fountain": SetPieces.fountain(node, mark["r"])
		"temple": SetPieces.temple(node)
		"campanile": SetPieces.campanile(node)
		"ship": SetPieces.ship(node)
		"flamingo": SetPieces.flamingo(node, 1.7)
		"balloon": SetPieces.balloon(node)


func _process(dt: float) -> void:
	if _wheel:
		_wheel.rotate_object_local(Vector3.BACK, dt * 0.12)


func _road_material() -> ShaderMaterial:
	var m := super()
	m.set_shader_parameter("verge_dark", Vector3(0.2, 0.15, 0.13))
	m.set_shader_parameter("verge_light", Vector3(0.36, 0.28, 0.22))
	m.set_shader_parameter("lamp_spacing", LAMP_SPACING)
	m.set_shader_parameter("lamp_offset", track.half_width + track.verge)
	return m


func _build_ground() -> void:
	var g: Dictionary = track.city["ground"]
	var h: Array = g["h"]
	var cols := int(g["cols"])
	var rows := h.size() / cols
	var grass: Array = g.get("g", [])
	var land: Color = Region.nature(track.city.get("region", ""))[9]
	var tint := Marshalls.base64_to_raw(g.get("tint", ""))
	var dark := 0.35 if track.city.get("look", "") == "night" else 1.0
	var colors := PackedColorArray()
	var m_srgb := not tint.is_empty()   # these colors are read as sRGB
	for i in h.size():
		if not tint.is_empty():
			colors.append(Color8(tint[i * 3], tint[i * 3 + 1], tint[i * 3 + 2]) * dark)
		elif not grass.is_empty():
			colors.append([Color(0.3, 0.27, 0.25), land, Color(0.07, 0.24, 0.36), Color.BLACK][int(grass[i])])
		if track.weather == Weather.SNOW and not colors.is_empty() and (grass.is_empty() or int(grass[i]) != 2):
			colors[i] = colors[i].lerp(Color(0.44, 0.52, 0.66).linear_to_srgb() * dark if m_srgb else Color(0.44, 0.52, 0.66) * dark, 0.92)
	# Put together by hand: a SurfaceTool needs over 100 MB to smooth a large city's land, which a browser never gives back.
	var spots := PackedVector3Array()
	var ups := PackedVector3Array()
	var tones := PackedColorArray()
	var order := PackedInt32Array()
	var place := PackedInt32Array()   # of each corner in those lists, or -1 if nothing there is drawn
	place.resize(h.size())
	place.fill(-1)
	var cell: float = g["cell"]
	var dug := Ground.dug(track)
	for r in rows - 1:
		for c in cols - 1:
			var a := r * cols + c
			if dug.has(a):
				continue
			if not grass.is_empty() and 3 in [int(grass[a]), int(grass[a + 1]), int(grass[a + cols]), int(grass[a + cols + 1])]:
				continue   # Too far from the road to be worth drawing.
			for v: int in [a, a + 1, a + cols, a + cols + 1]:
				if place[v] < 0:
					place[v] = spots.size()
					spots.append(Vector3(g["x"] + (v % cols) * cell, h[v], g["z"] + (v / cols) * cell))
					ups.append(Vector3.ZERO)
					if not colors.is_empty():
						tones.append(colors[v])
			var at := [place[a], place[a + 1], place[a + cols], place[a + cols + 1]]
			var ha: float = h[a]
			var hb: float = h[a + 1]
			var hc: float = h[a + cols]
			var hd: float = h[a + cols + 1]
			var up := Vector3(ha - hb, cell, ha - hc).normalized()
			ups[at[0]] += up
			ups[at[1]] += up
			ups[at[2]] += up
			up = Vector3(hc - hd, cell, hb - hd).normalized()
			ups[at[1]] += up
			ups[at[3]] += up
			ups[at[2]] += up
			order.append_array([at[0], at[1], at[2], at[1], at[3], at[2]])
	for i in ups.size():
		ups[i] = ups[i].normalized()
	var bare := Color(0.3, 0.3, 0.42) if track.weather == Weather.SNOW else Color(0.13, 0.11, 0.16)
	var m := _flat_material(bare if grass.is_empty() else Color.WHITE)
	m.vertex_color_use_as_albedo = not grass.is_empty()
	m.vertex_color_is_srgb = not tint.is_empty()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # hills at the edge of the land are seen from behind
	var node := MeshInstance3D.new()
	var land_mesh := ArrayMesh.new()
	node.mesh = land_mesh
	if not order.is_empty():
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = spots
		all[Mesh.ARRAY_NORMAL] = ups
		if not tones.is_empty():
			all[Mesh.ARRAY_COLOR] = tones
		all[Mesh.ARRAY_INDEX] = order
		land_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		land_mesh.surface_set_material(0, m)
	if not dug.is_empty():
		var parts := Ground.carve(track, dug, colors)
		var hill := SurfaceTool.new()
		hill.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in parts[0].size():
			var t := parts[1][i]
			hill.set_color(Color(t.x, t.y, t.z))
			hill.add_vertex(parts[0][i])
		hill.index()
		hill.generate_normals()
		hill.set_material(m)
		if not parts[0].is_empty():
			hill.commit(land_mesh)
	add_child(node)


func _building_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/facade.gdshader")
	return m


func _build_buildings() -> void:
	var material := _building_material()
	# Group neighbors into chunks so whole blocks behind the camera are skipped.
	var chunks := {}
	for b: Dictionary in Overlaps.tidy(track.city["buildings"]):
		var key := Vector2i(floori(b["p"][0] / CHUNK), floori(b["p"][1] / CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		chunks[key].append(b)
	# One chunk at a time: unfinished shapes take up a lot of memory, which a browser never gives back. Not in
	# several threads: that saved little and crashed about once in 200 loads.
	for block: Array in chunks.values():
		var st := Surfaces.new()
		for b: Dictionary in block:
			_add_building(st, b)
		var node := MeshInstance3D.new()
		node.mesh = st.commit(material)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		for kind: String in st.roof_spots:
			if not _roof_spots.has(kind):
				_roof_spots[kind] = [] as Array[Transform3D]
			_roof_spots[kind].append_array(st.roof_spots[kind])


func _add_building(st: Surfaces, b: Dictionary) -> void:
	var points := PackedVector2Array()
	for i in range(0, b["p"].size(), 2):
		points.append(Vector2(b["p"][i], b["p"][i + 1]))
	var area := 0.0
	for i in points.size():
		area += points[i].cross(points[(i + 1) % points.size()])
	var seed: float = b["s"]
	var tone := TONES[int(seed * 997) % TONES.size()]
	if b.has("c"):
		tone = Color(b["c"][0], b["c"][1], b["c"][2])
	if b["h"] > 70.0 and int(seed * 1000) % 3 == 0:
		var roof := Node3D.new()
		roof.position = Vector3(points[0].x, b["y"] + b["h"], points[0].y)
		add_child(roof)
		SetPieces.beam(roof, NEON[int(seed * 1000) % NEON.size()].lerp(Color.WHITE, 0.4), Vector3(0.25 * sin(seed * 40.0), 0, 0.25 * cos(seed * 40.0)))
	var tall: float = b["h"] + 2.0
	st.set_color(Color(tone.r, tone.g, tone.b, seed))
	st.set_uv2(Vector2(tall, 0))
	var along := 0.0
	for i in points.size():
		var a := points[i]
		var c := points[(i + 1) % points.size()]
		var run := a.distance_to(c)
		var dir := (c - a) / maxf(run, 0.001)
		var normal := Vector3(dir.y, 0, -dir.x) * signf(area)
		var low: float = b["y"]
		st.set_normal(normal)
		st.quad(Vector3(a.x, low, a.y), Vector3(c.x, low, c.y), Vector3(c.x, low + tall, c.y), Vector3(a.x, low + tall, a.y),
			Vector2(along, 0), Vector2(along + run, 0), Vector2(along + run, tall), Vector2(along, tall))
		along += run
	st.set_uv2(Vector2(tall, 1))
	st.set_normal(Vector3.UP)
	var roof := Geometry2D.triangulate_polygon(points)
	if roof.is_empty():
		roof = CityGround._loosely(points)     # an outline that crosses itself
	for i in roof:
		st.set_uv(Vector2.ZERO)
		st.add_vertex(Vector3(points[i].x, b["y"] + tall, points[i].y))


func _build_lamps() -> void:
	var spots: Array[Transform3D] = []
	var x := track.half_width + track.verge + 0.6
	for i in int(track.length / LAMP_SPACING):
		var side := (i % 2) * 2.0 - 1.0
		var at := _on_ground((i + 0.5) * LAMP_SPACING)
		var origin := at.origin + at.basis.x * side * x
		# Point each arm over the road.
		var arm := -at.basis.x * side
		spots.append(Transform3D(Basis(arm, Vector3.UP, arm.cross(Vector3.UP)), origin))
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.16
	pole.height = 8.0
	pole.radial_segments = 6
	pole.material = _flat_material(Color(0.2, 0.18, 0.28))
	_multimesh(pole, spots, Vector3(0, 4, 0))
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(3.2, 0.12, 0.12)
	arm_mesh.material = pole.material
	_multimesh(arm_mesh, spots, Vector3(1.5, 7.9, 0))
	var head := BoxMesh.new()
	head.size = Vector3(1.1, 0.16, 0.4)
	head.material = _flat_material(Color(1.0, 0.78, 0.45), 3.0)
	_multimesh(head, spots, Vector3(3.0, 7.8, 0))


func _build_palms() -> void:
	var spots: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for p: Array in track.city["palms"]:
		var size := rng.randf_range(0.8, 1.25)
		spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(p[0], p[2] - 0.8, p[1])))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.17
	trunk.bottom_radius = 0.27
	trunk.height = 8.5
	trunk.radial_segments = 7
	trunk.material = _flat_material(Color(0.36, 0.24, 0.16), 0.12)
	_multimesh(trunk, spots, Vector3(0, 4.25, 0))
	_multimesh(_palm_crown(), spots, Vector3(0, 8.4, 0))


func _palm_crown() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in [[8, 0.75, 2.9], [6, 1.5, 2.2]]:
		for k: int in ring[0]:
			var angle: float = TAU * (k + ring[1]) / ring[0]
			var out := Vector3(cos(angle), 0, sin(angle))
			var across := Vector3(-out.z, 0, out.x)
			var last: Array[Vector3] = []
			for s in 5:
				var t := s / 4.0
				var mid: Vector3 = out * ring[2] * t + Vector3.UP * (ring[1] * 1.1 * t - 2.6 * t * t)
				var wide := 0.5 * sin(PI * (0.12 + 0.88 * t)) + 0.02
				# Each frond folds down from its spine.
				var row: Array[Vector3] = [mid - across * wide - Vector3.UP * wide * 0.5, mid, mid + across * wide - Vector3.UP * wide * 0.5]
				if s > 0:
					for v: Vector3 in [last[0], row[0], row[1], last[0], row[1], last[1], last[1], row[1], row[2], last[1], row[2], last[2]]:
						st.add_vertex(v)
				last = row
	st.generate_normals()
	var m := _flat_material(Color(0.14, 0.4, 0.17), 0.12)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()


func _build_signs() -> void:
	for sign_data: Dictionary in track.city["signs"]:
		var side: float = sign_data["side"]
		var wide: float = sign_data["wide"]
		var color := NEON[int(sign_data["color"])]
		var road := _on_ground(sign_data["at"] * track.length)
		var node := Node3D.new()
		if sign_data["style"] == "gantry":
			node.basis = _facing(road.basis.z)
			node.position = road.origin
			add_child(node)
			RoadSign.gantry(node, sign_data, track.city.get("region", ""), track.half_width + track.verge + 0.7)
			continue
		# Angled toward oncoming racers.
		node.basis = _facing(road.basis.z - road.basis.x * side * 0.45)
		node.position = road.origin + road.basis.x * side * float(sign_data.get("out", track.half_width + track.verge + 1.2 + wide * 0.45))
		node.position.y = sign_data.get("y", node.position.y)
		node.scale = Vector3.ONE * float(sign_data.get("size", 1.0))
		add_child(node)
		var seed := fmod(sign_data["at"] * 37.0, 1.0)
		match sign_data["style"]:
			"pylon": SetPieces.pylon(node, sign_data["text"], color, seed)
			"welcome": SetPieces.welcome(node, color)
			"roadside": RoadSign.roadside(node, sign_data, track.city.get("region", ""))
			_: SetPieces.board(node, sign_data["text"], color, wide, seed)


static func _facing(dir: Vector3) -> Basis:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	return Basis(Vector3.UP.cross(flat), Vector3.UP, flat)


func _build_props() -> void:
	var i := 0
	for data: Dictionary in track.city["props"]:
		var side: float = data["side"]
		var road := _on_ground(data["at"] * track.length)
		var node := Node3D.new()
		node.basis = _facing(road.basis.z - road.basis.x * side * 0.8)
		node.position = road.origin + road.basis.x * side * (track.half_width + track.verge + 2.6) - Vector3.UP * 0.6
		add_child(node)
		SetPieces.prop(node, data["kind"], i)
		i += 1


## Footbridges over the boulevard, with an LED banner for approaching racers.
func _build_bridges() -> void:
	var jokes := ["LOOSE SLOTS, LOOSER LUG NUTS", "ALL-YOU-CAN-DRIFT BUFFET", "NO REFUNDS PAST THIS POINT", "WHAT HAPPENS HERE GETS LAPPED"]
	var reach := track.half_width + track.verge + 3.5
	var stone := SetPieces.paint(Color(0.85, 0.76, 0.62), 0.4)
	var i := 0
	for at: float in track.city["bridges"]:
		var road := _on_ground(at * track.length)
		var node := Node3D.new()
		node.basis = _facing(road.basis.z)
		node.position = road.origin
		add_child(node)
		SetPieces.box(node, Vector3(reach * 2, 1.0, 4.6), Vector3(0, 8.4, 0), stone)
		for z: float in [-2.2, 2.2]:
			SetPieces.box(node, Vector3(reach * 2, 1.1, 0.25), Vector3(0, 9.4, z), stone)
		for x: float in [-reach, reach]:
			SetPieces.box(node, Vector3(4.6, 14.5, 5.4), Vector3(x, 5.6, 0), stone)
			SetPieces.box(node, Vector3(5.2, 0.7, 6.0), Vector3(x, 13.0, 0), SetPieces.paint(SetPieces.GOLD, 1.2))
		SetPieces.screen(node, Vector2(19, 2.4), Vector3(0, 9.2, 2.45), NEON[i % NEON.size()], false)
		SetPieces.words(node, jokes[i % jokes.size()], Vector3(0, 9.2, 2.6), 17.2, 1.5, Color(1.0, 0.95, 0.7))
		i += 1


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _build_orb(parent: Node3D, radius: float) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/orb.gdshader")
	mesh.material = m
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position.y = radius * 0.42
	parent.add_child(node)


func _build_wheel(parent: Node3D) -> void:
	_wheel = Node3D.new()
	_wheel.position.y = 50
	_wheel.rotation.y = 0.5
	parent.add_child(_wheel)
	for r: float in [44.0, 41.5]:
		var ring := TorusMesh.new()
		ring.inner_radius = r - 0.5
		ring.outer_radius = r + 0.5
		ring.rings = 48
		ring.ring_segments = 6
		ring.material = _flat_material(Color(0.75, 0.25, 1.0), 1.6)
		var node := MeshInstance3D.new()
		node.mesh = ring
		node.rotation.x = PI / 2
		_wheel.add_child(node)
	for k in 28:
		var angle := TAU * k / 28
		var out := Vector3(cos(angle), sin(angle), 0)
		var pod := SphereMesh.new()
		pod.radius = 1.9
		pod.height = 3.8
		pod.radial_segments = 10
		pod.rings = 5
		pod.material = _flat_material(NEON[k % NEON.size()], 1.5)
		var node := MeshInstance3D.new()
		node.mesh = pod
		node.position = out * 46.2
		_wheel.add_child(node)
		if k % 2 == 0:
			_box(_wheel, Vector3(41, 0.18, 0.18), out * 20.5, _flat_material(Color(0.55, 0.5, 0.75), 0.4)).rotation.z = angle
	for side: float in [-1.0, 1.0]:
		var leg := _box(parent, Vector3(1.4, 54, 1.4), Vector3(side * 9, 25, -3), _flat_material(Color(0.5, 0.45, 0.65), 0.25))
		leg.rotation.z = side * 0.36


func _build_tower(parent: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/lattice.gdshader")
	# Height and half-width of each level, flaring at the base like the original.
	var levels: Array = [[0.0, 17.0], [9.0, 12.5], [19.0, 9.0], [32.0, 6.0], [52.0, 3.4], [75.0, 1.8], [96.0, 0.7]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in levels.size() - 1:
		var low: Array = levels[i]
		var high: Array = levels[i + 1]
		for k in 4:
			var turn := Basis(Vector3.UP, k * PI / 2)
			# The bottom level is four separate legs; above that the faces are solid lattice.
			var spans: Array = [[-1.0, -0.45], [0.45, 1.0]] if i == 0 else [[-1.0, 1.0]]
			for s: Array in spans:
				for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var level: Array = high if c[1] else low
					st.set_uv(Vector2(s[c[0]] * 0.5 + 0.5, c[1]))
					st.add_vertex(turn * Vector3(s[c[0]] * level[1], level[0], level[1]))
	st.set_material(m)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	parent.add_child(node)
	for deck: Array in [[19.0, 19.5], [52.0, 8.0]]:
		_box(parent, Vector3(deck[1], 1.4, deck[1]), Vector3(0, deck[0], 0), _flat_material(Color(1.0, 0.7, 0.3), 0.8))
