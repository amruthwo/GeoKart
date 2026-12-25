class_name SetPieces
extends RefCounted
## Landmarks and oversized casino props, all built from simple shapes.

const GOLD := Color(1.0, 0.72, 0.25)
const PINK := Color(1.0, 0.25, 0.55)

static var _cache := {}


static func paint(color: Color, glow := 0.35) -> StandardMaterial3D:
	var key := [color, glow]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.6
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
		_cache[key] = m
	return _cache[key]


static func add(parent: Node3D, mesh: Mesh, at: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.rotation = turn
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func box(parent: Node3D, size: Vector3, at: Vector3, m: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = m
	return add(parent, mesh, at, turn)


static func tube(parent: Node3D, low: float, high: float, tall: float, at: Vector3, m: Material, turn := Vector3.ZERO, sides := 14) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = low
	mesh.top_radius = high
	mesh.height = tall
	mesh.radial_segments = sides
	mesh.rings = 1
	mesh.material = m
	return add(parent, mesh, at, turn)


static func ball(parent: Node3D, size: Vector3, at: Vector3, m: Material, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 18
	mesh.rings = 9
	mesh.material = m
	var node := add(parent, mesh, at, turn)
	node.scale = size
	return node


static func words(parent: Node3D, text: String, at: Vector3, wide: float, tall: float, color: Color, turn := Vector3.ZERO) -> Label3D:
	var font: Font = load("res://fonts/Bangers-Regular.ttf")
	var label := Label3D.new()
	label.text = text
	label.font = font
	label.font_size = 160
	label.outline_size = 30
	label.outline_modulate = Color(0.05, 0.02, 0.1)
	label.line_spacing = -34
	label.modulate = color
	var need := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 160)
	var lines := text.count("\n") + 1
	label.pixel_size = minf(wide / need.x, tall / (lines * 150.0 + 20.0))
	label.position = at
	label.rotation = turn
	parent.add_child(label)
	return label


static func screen(parent: Node3D, size: Vector2, at: Vector3, color: Color, led: bool, seed := 0.0, turn := Vector3.ZERO) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/marquee.gdshader")
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("show", 1.0 if led else 0.0)
	m.set_shader_parameter("seed", seed)
	quad.material = m
	return add(parent, quad, at, turn)


# --- Signs. Each faces +Z, with its base at the origin.

static func board(p: Node3D, text: String, color: Color, wide: float, seed: float) -> void:
	var dark := paint(Color(0.16, 0.1, 0.28), 0.2)
	for x: float in [-0.32, 0.32]:
		box(p, Vector3(0.5, 9.0, 0.5), Vector3(wide * x, 3.0, -0.3), dark)
	box(p, Vector3(wide, 7.4, 0.5), Vector3(0, 10.4, -0.05), dark)
	screen(p, Vector2(wide, 4.0), Vector3(0, 12.0, 0.22), color, false)
	screen(p, Vector2(wide, 3.2), Vector3(0, 8.3, 0.22), color, true, seed)
	words(p, text, Vector3(0, 12.0, 0.36), wide - 1.4, 2.7, color.lerp(Color.WHITE, 0.45))


static func pylon(p: Node3D, text: String, color: Color, seed: float) -> void:
	var tall := maxf(text.length() * 2.05 + 1.4, 12.0)
	box(p, Vector3(4.2, tall + 7.0, 0.9), Vector3(0, tall * 0.5 + 1.5, -0.1), paint(Color(0.16, 0.1, 0.28), 0.2))
	screen(p, Vector2(4.2, tall), Vector3(0, tall * 0.5 + 5.0, 0.37), color, false)
	screen(p, Vector2(4.2, 2.6), Vector3(0, 3.5, 0.37), color, true, seed)
	words(p, "\n".join(text.split("")), Vector3(0, tall * 0.5 + 5.0, 0.5), 2.9, tall - 1.2, color.lerp(Color.WHITE, 0.45))
	# A starburst on top.
	for k in 6:
		box(p, Vector3(0.28, 5.0 if k % 2 else 3.6, 0.2), Vector3(0, tall + 7.0, 0.1), paint(GOLD, 1.4), Vector3(0, 0, k * PI / 6))


static func welcome(p: Node3D, color: Color) -> void:
	for x: float in [-3.2, 3.2]:
		box(p, Vector3(0.45, 13.0, 0.45), Vector3(x, 6.0, -0.2), paint(Color(0.3, 0.5, 1.0), 0.6))
	var face := tube(p, 6.2, 6.2, 0.5, Vector3(0, 9.0, 0), paint(Color(1.0, 0.95, 0.85), 0.75), Vector3(PI / 2, 0, 0), 4)
	face.scale = Vector3(1.15, 1.0, 0.72)
	for line: Array in [["WELCOME", 11.1, 4.6, 1.5, Color(0.9, 0.05, 0.08)], ["TO FABULOUS-ISH", 9.85, 7.4, 1.25, Color(0.05, 0.2, 0.8)], ["LOST WAGES", 8.1, 9.6, 2.5, color.darkened(0.25)]]:
		words(p, line[0], Vector3(0, line[1], 0.45), line[2], line[3], line[4]).outline_size = 0
	for k in 5:
		box(p, Vector3(0.34, 3.4, 0.2), Vector3(0, 14.6, 0.1), paint(GOLD, 1.5), Vector3(0, 0, k * PI / 5))


# --- Landmarks. +Z faces the road.

static func fountain(p: Node3D, radius: float) -> void:
	var water := tube(p, radius, radius, 0.4, Vector3(0, -0.2, 0), paint(Color(0.05, 0.28, 0.55), 0.55), Vector3.ZERO, 40)
	water.scale.z = 0.8
	var rim := TorusMesh.new()
	rim.inner_radius = radius - 0.8
	rim.outer_radius = radius + 0.4
	rim.rings = 40
	rim.ring_segments = 6
	rim.material = paint(Color(0.8, 0.68, 0.5), 0.5)
	add(p, rim, Vector3.ZERO).scale.z = 0.8
	var spots: Array[Vector3] = []
	for k in 36:
		spots.append(Vector3(cos(TAU * k / 36) * radius * 0.72, 0, sin(TAU * k / 36) * radius * 0.52))
	for k in 17:
		spots.append(Vector3((k - 8) * radius * 0.075, 0, sin(k * 0.8) * 2.0))
	var quad := QuadMesh.new()
	quad.size = Vector2(5.0, 26)
	quad.center_offset = Vector3(0, 13, 0)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/fountain.gdshader")
	quad.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	p.add_child(node)


static func temple(p: Node3D) -> void:
	var stone := paint(Color(0.66, 0.54, 0.4), 0.3)
	for k in 3:
		box(p, Vector3(24 - k * 1.6, 0.8, 17 - k * 1.6), Vector3(0, 0.4 + k * 0.8, 0), stone)
	for k in 7:
		for z: float in [-6.0, 6.0]:
			tube(p, 0.95, 0.8, 11.0, Vector3((k - 3) * 3.3, 7.9, z), stone, Vector3.ZERO, 10)
	box(p, Vector3(23, 1.8, 15), Vector3(0, 14.3, 0), stone)
	var roof := PrismMesh.new()
	roof.size = Vector3(24, 5, 15.5)
	roof.material = paint(Color(0.85, 0.5, 0.16), 0.4)
	add(p, roof, Vector3(0, 17.7, 0))
	# A salad bowl, because it's the Salad Palace.
	ball(p, Vector3(5.6, 4.0, 5.6), Vector3(0, 21.5, 0), paint(Color(0.72, 0.4, 0.18), 0.4))
	for k in 9:
		var a := k * 2.4
		ball(p, Vector3(2.0, 1.5, 2.0), Vector3(cos(a) * 1.7, 23.2 + 0.4 * sin(k), sin(a) * 1.7), paint([Color(0.35, 0.9, 0.25), Color(0.2, 0.7, 0.2), Color(1.0, 0.2, 0.15)][k % 3], 0.7))


static func campanile(p: Node3D) -> void:
	var brick := paint(Color(0.78, 0.38, 0.26), 0.45)
	var stone := paint(Color(0.96, 0.9, 0.8), 0.6)
	box(p, Vector3(8, 44, 8), Vector3(0, 21, 0), brick)
	for x: float in [-2.4, 0.0, 2.4]:
		for turn: float in [0.0, PI / 2, PI, -PI / 2]:
			var face := Basis(Vector3.UP, turn)
			box(p, Vector3(0.7, 36, 0.3), face * Vector3(x, 21, 4.05), stone, Vector3(0, turn, 0))
	box(p, Vector3(9.4, 1.4, 9.4), Vector3(0, 43.5, 0), stone)
	for x: float in [-3.2, 0.0, 3.2]:
		for z: float in [-3.2, 3.2]:
			box(p, Vector3(1.1, 6, 1.1), Vector3(x, 47, z), stone)
	box(p, Vector3(5.4, 5, 5.4), Vector3(0, 47, 0), paint(GOLD, 1.5))
	box(p, Vector3(9.4, 1.4, 9.4), Vector3(0, 50.6, 0), stone)
	tube(p, 6.4, 0.1, 13, Vector3(0, 57.7, 0), paint(Color(0.2, 0.72, 0.58), 0.6), Vector3(0, PI / 4, 0), 4)


static func ship(p: Node3D) -> void:
	var wood := paint(Color(0.5, 0.26, 0.12), 0.4)
	tube(p, 14, 14, 0.5, Vector3(0, -0.1, 0), paint(Color(0.05, 0.35, 0.6), 0.55), Vector3.ZERO, 24)
	var hull := ball(p, Vector3(23, 9, 7.5), Vector3(0, 3.4, 0), wood)
	hull.name = "Hull"
	box(p, Vector3(17, 1.6, 6.6), Vector3(0, 6.4, 0), wood)
	box(p, Vector3(5, 4, 6.4), Vector3(-7.6, 8.4, 0), wood)
	box(p, Vector3(18, 0.5, 6.9), Vector3(0, 6.9, 0), paint(GOLD, 0.8))
	for k in 3:
		var x := (k - 1) * 5.6
		var tall := 21.0 if k == 1 else 17.0
		tube(p, 0.3, 0.2, tall, Vector3(x, 6 + tall / 2, 0), wood, Vector3.ZERO, 7)
		for s in 2:
			# Square sails in three angled strips, so they look full of wind.
			var cloth := paint(Color(0.85, 0.08, 0.12) if k == 1 else Color(0.8, 0.72, 0.6), 0.3)
			for strip in 3:
				box(p, Vector3(5.2 - s, 1.95 - s * 0.35, 0.16), Vector3(x, 12.4 + s * 5.9 + (strip - 1) * (1.85 - s * 0.35), 0.75 if strip == 1 else 0.45), cloth, Vector3((strip - 1) * -0.32, 0, 0))
			box(p, Vector3(5.9 - s, 0.25, 0.25), Vector3(x, 15.4 + s * 5.0, 0.1), wood)
	box(p, Vector3(4.4, 2.8, 0.15), Vector3(2.3, 26, 0), paint(Color(0.06, 0.05, 0.1), 0.2))
	words(p, "XD", Vector3(2.3, 26, 0.2), 3.4, 2.2, Color.WHITE)
	tube(p, 0.25, 0.1, 9, Vector3(14, 9, 0), wood, Vector3(0, 0, -1.1), 6)


static func flamingo(p: Node3D, size := 1.0) -> void:
	var root := Node3D.new()
	root.scale = Vector3.ONE * size
	p.add_child(root)
	var pink := paint(PINK, 1.0)
	tube(root, 0.12, 0.12, 5.2, Vector3(0.1, 2.6, 0), pink, Vector3.ZERO, 6)
	# The other leg is tucked up, of course.
	tube(root, 0.12, 0.12, 2.3, Vector3(-0.2, 4.3, 0.5), pink, Vector3(0.9, 0, 0), 6)
	tube(root, 0.12, 0.12, 2.0, Vector3(-0.2, 3.3, 0.3), pink, Vector3(-1.1, 0, 0), 6)
	ball(root, Vector3(4.4, 2.9, 2.5), Vector3(-0.2, 6.2, 0), pink, Vector3(0, 0, 0.25))
	ball(root, Vector3(3.2, 1.6, 1.0), Vector3(-1.4, 6.3, 0.95), paint(Color(1.0, 0.5, 0.75), 1.0), Vector3(0, 0, 0.35))
	# An S-shaped neck.
	for k in 13:
		var t := k / 12.0
		ball(root, Vector3.ONE * lerpf(1.0, 0.62, t), Vector3(1.6 + 1.1 * sin(t * PI * 1.55), 6.8 + t * 4.6, 0), pink)
	ball(root, Vector3(1.35, 1.0, 0.95), Vector3(1.0, 11.6, 0), pink)
	ball(root, Vector3(0.22, 0.22, 1.02), Vector3(1.05, 11.8, 0), paint(Color(0.05, 0.03, 0.1), 0.0))
	tube(root, 0.32, 0.05, 1.5, Vector3(1.95, 11.2, 0), paint(Color(0.1, 0.06, 0.12), 0.1), Vector3(0, 0, -2.2), 8)


static func balloon(p: Node3D) -> void:
	for k in 12:
		var wedge := paint([Color(0.12, 0.3, 1.0), Color(1.0, 0.75, 0.2)][k % 2], 1.0)
		var a := TAU * k / 12
		ball(p, Vector3(7.4, 17.5, 7.4), Vector3(cos(a) * 4.6, 25, sin(a) * 4.6), wedge)
	for k in 4:
		var a := TAU * k / 4 + 0.4
		tube(p, 0.12, 0.12, 9, Vector3(cos(a) * 2.3, 13.5, sin(a) * 2.3), paint(GOLD, 0.8), Vector3.ZERO, 5)
	tube(p, 2.0, 2.7, 3.2, Vector3(0, 8, 0), paint(Color(0.55, 0.3, 0.15), 0.5))
	tube(p, 0.9, 0.7, 7, Vector3(0, 3, 0), paint(Color(0.3, 0.2, 0.45), 0.3))


static func beam(p: Node3D, color: Color, lean: Vector3) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/beam.gdshader")
	m.set_shader_parameter("color", color)
	var node := Node3D.new()
	node.rotation = lean
	p.add_child(node)
	tube(node, 1.5, 11, 260, Vector3(0, 130, 0), m, Vector3.ZERO, 16)


# --- Curbside props, about 4 m across.

static func prop(p: Node3D, kind: String, i: int) -> void:
	match kind:
		"dice":
			for k in 2:
				var mesh := BoxMesh.new()
				mesh.size = Vector3.ONE * 2.2
				var m := ShaderMaterial.new()
				m.shader = load("res://scripts/dice.gdshader")
				m.set_shader_parameter("size", 2.2)
				m.set_shader_parameter("color", Color(0.85, 0.04, 0.08) if i % 2 else Color(0.1, 0.25, 0.95))
				mesh.material = m
				add(p, mesh, Vector3(k * 0.7 - 0.2, 1.1 + k * 2.15, k * 0.2), Vector3(0, k * 0.7 + i, 0))
		"chips":
			for s in 3:
				var at := Vector3([-1.1, 1.1, 0.0][s], 0, [0.3, 0.2, -1.1][s])
				for k: int in [5, 3, 8][s]:
					var color: Color = [Color(0.9, 0.08, 0.12), Color(0.1, 0.65, 0.3), Color(0.12, 0.25, 0.9)][(s + i) % 3]
					tube(p, 1.02, 1.02, 0.36, at + Vector3(sin(k * 2.0) * 0.08, 0.2 + k * 0.42, 0), paint(color, 0.5), Vector3.ZERO, 16)
					tube(p, 0.96, 0.96, 0.42, at + Vector3(sin(k * 2.0) * 0.08, 0.2 + k * 0.42, 0), paint(Color(1, 0.96, 0.9), 0.5), Vector3.ZERO, 16)
		"flamingo":
			flamingo(p, 0.55)
		"slot":
			box(p, Vector3(3.2, 5.0, 1.8), Vector3(0, 2.5, 0), paint(Color(0.8, 0.05, 0.2), 0.5))
			tube(p, 1.6, 1.6, 1.8, Vector3(0, 5.0, 0), paint(GOLD, 0.9), Vector3(PI / 2, 0, 0), 20)
			box(p, Vector3(2.7, 1.5, 0.1), Vector3(0, 3.3, 0.92), paint(Color(1, 1, 0.95), 0.8))
			words(p, "7 7 7", Vector3(0, 3.3, 1.05), 2.3, 1.3, Color(1.0, 0.1, 0.15))
			words(p, "NOPE" if i % 2 else "SPIN", Vector3(0, 5.3, 1.05), 2.0, 0.9, Color.WHITE)
			tube(p, 0.12, 0.12, 2.2, Vector3(1.9, 3.6, 0), paint(Color(0.8, 0.8, 0.85), 0.5), Vector3.ZERO, 6)
			ball(p, Vector3.ONE * 0.7, Vector3(1.9, 4.8, 0), paint(Color(1.0, 0.1, 0.1), 0.8))
		"cards":
			for k in 4:
				var fan := Node3D.new()
				fan.rotation = Vector3(0, 0, (1.5 - k) * 0.3)
				fan.position = Vector3(0, 0, k * 0.08)
				p.add_child(fan)
				box(fan, Vector3(2.0, 3.0, 0.05), Vector3(0, 3.0, 0), paint(Color(0.98, 0.97, 1.0), 0.65))
				words(fan, ["K", "Q", "J", "A"][k], Vector3(-0.45, 3.7, 0.05), 0.9, 1.2, Color(0.9, 0.05, 0.1) if k % 2 else Color(0.08, 0.05, 0.15))
