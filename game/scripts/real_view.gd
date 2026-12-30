class_name RealView
extends CustomView
## A race on real streets: open crossings, ramps and sidewalks instead of a racetrack with walls. For now only the test town.

const ASPHALT := Color(0.115, 0.115, 0.13)
const CONCRETE := Color(0.42, 0.41, 0.4)
const WALK := Color(0.36, 0.345, 0.325)
const CURB := Color(0.52, 0.51, 0.49)
const GRASS := Color(0.13, 0.25, 0.07)
const EARTH := Color(0.16, 0.24, 0.08)
const PAINT_WHITE := Color(0.82, 0.82, 0.8)
const PAINT_YELLOW := Color(0.9, 0.58, 0.05)
const RAIL := 0.95
const UP := Vector3.UP

var _tool: SurfaceTool
var _traffic: Array[Node3D] = []


func _dirty() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(shadows := false) -> void:
	_tool.set_material(_shader("res://scripts/real.gdshader"))
	var node := MeshInstance3D.new()
	node.mesh = _tool.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _face(points: Array, up: Vector3, tone: Color, paint := 0.0, rough := 1.0) -> void:
	_tool.set_color(tone)
	_tool.set_normal(up)
	_tool.set_uv(Vector2(paint, rough))
	for i in range(1, points.size() - 1):
		for p: Vector3 in [points[0], points[i], points[i + 1]]:
			_tool.add_vertex(p)


func _flat_box(r: Array, y: float, tone: Color, by := 60.0) -> void:
	var x: float = r[0]
	while x < r[2]:
		var next := minf(x + by, r[2])
		_face([Vector3(x, y, r[1]), Vector3(next, y, r[1]), Vector3(next, y, r[3]), Vector3(x, y, r[3])], UP, tone)
		x = next


func _build_ground() -> void:
	_dirty()
	_flat_box([-1500, -1500, 1500, 1500], -0.35, GRASS, 300.0)
	for s: Array in track.real["slopes"]:
		var p := _spots(s)
		_face(p, (p[1] - p[0]).cross(p[3] - p[0]).normalized() * signf((p[1] - p[0]).cross(p[3] - p[0]).y), EARTH)
	_finish()


static func _spots(flat: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(0, flat.size(), 3):
		out.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	return out


func _build_road() -> void:
	_dirty()
	_flat_box(track.real["town"], 0.0, ASPHALT)
	for r: Array in track.real["avenues"]:
		_flat_box(r, 0.0, ASPHALT)
	for strip: Array in track.real["strips"]:
		var p := _spots(strip.slice(1))
		var last := []
		for i in p.size():
			var way := p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]
			var out := Vector3(-way.z, 0, way.x).normalized() * float(strip[0])
			var now := [p[i] - out, p[i] + out]
			if i:
				_face([last[0], last[1], now[1], now[0]], UP, ASPHALT)
				if absf(absf(p[i].x) - 450.0) < 14.0 and p[i].y > 3.0:
					# The underside, where an avenue passes below.
					var low := UP * 1.1
					_face([last[0] - low, last[1] - low, now[1] - low, now[0] - low], Vector3.DOWN, CONCRETE * 0.6)
					for s in 2:
						_face([last[s] - low, last[s], now[s], now[s] - low], out.normalized() * (s * 2 - 1), CONCRETE)
			last = now
	_flat_box([-900, -16.6, 900, -11.4], 6.96, EARTH)
	for x: float in track.real["bridges"]:
		for s: float in [-1.0, 1.0]:
			# The walls that hold up the ends of the bridge.
			var w := x + s * 11.0
			_face([Vector3(w, -0.4, -52.5), Vector3(w, 6.9, -40.8), Vector3(w, 6.9, 12.8), Vector3(w, -0.4, 24.5)], Vector3(-s, 0, 0), CONCRETE * 0.85)
	for b: Array in track.real["blocks"]:
		var ring: Array[Vector3] = []
		for i in range(1, b.size(), 2):
			ring.append(Vector3(b[i], 0.1, b[i + 1]))
		_face(ring, UP, WALK)
		if b[0] == 0:
			var middle := (ring[0] + ring[10]) / 2.0
			var size := (ring[0] - ring[10]).abs() / 2.0 - Vector3(2.7, 0, 2.7)
			if size.x > 1.0 and size.z > 1.0:
				_flat_box([middle.x - size.x, middle.z - size.z, middle.x + size.x, middle.z + size.z], 0.13, GRASS)
		var center := (ring[0] + ring[10]) / 2.0
		for i in ring.size():
			var a := ring[i]
			var c := ring[(i + 1) % ring.size()]
			var out := Vector3(c.z - a.z, 0, a.x - c.x).normalized()
			if out.dot(a - center) < 0.0:
				out = -out
			_face([a, c, c - UP * 0.1, a - UP * 0.1], out, CURB)
			_face([a, c, c - out * 0.22, a - out * 0.22], UP, CURB, 1.0)
	_finish()
	_dirty()
	var many := 0
	for l: Array in track.real["lines"]:
		var a := Vector3(l[2], l[3] + 0.03, l[4])
		var c := Vector3(l[5], l[6] + 0.03, l[7])
		var side := Vector3(-(c.z - a.z), 0, c.x - a.x).normalized() * float(l[1]) / 2.0
		_face([a - side, c - side, c + side, a + side], UP, PAINT_YELLOW if l[0] == 1 else PAINT_WHITE, 1.0, 0.0)
		many += 1
		if many % 700 == 0:
			_finish()
			_dirty()
	for f: Array in track.real["faces"]:
		var p := _spots(f.slice(1))
		_face(p.map(func(v: Vector3) -> Vector3: return v + UP * 0.03), UP, PAINT_WHITE, 1.0, 0.0)
	# The start line, right across the freeway.
	var line := track.start + 1.2
	for k in 28:
		for row in 2:
			var a := track.point_at(line) + track.right_at(line) * (k - 14) * 0.8 + UP * 0.04
			var ahead := Vector3(0.8, 0, 0)
			var p := a + ahead * (row - 1)
			_face([p, p + ahead, p + ahead + track.right_at(line) * 0.8, p + track.right_at(line) * 0.8], UP, Color(0.9, 0.9, 0.9) if (k + row) % 2 else Color(0.03, 0.03, 0.03), 1.0, 0.0)
	_finish()


## Concrete along the freeway and its ramps, and low fences between buildings in town.
func _build_walls() -> void:
	_dirty()
	for flat: Array in track.real["rails"]:
		var p := _spots(flat)
		for i in p.size() - 1:
			var out := Vector3(-(p[i + 1].z - p[i].z), 0, p[i + 1].x - p[i].x).normalized() * 0.16
			var top := UP * RAIL
			for s: float in [-1.0, 1.0]:
				_face([p[i] + out * s * 1.7, p[i + 1] + out * s * 1.7, p[i + 1] + out * s + top, p[i] + out * s + top], out.normalized() * s, CONCRETE)
			_face([p[i] - out + top, p[i + 1] - out + top, p[i + 1] + out + top, p[i] + out + top], UP, CONCRETE * 1.15)
	for f: Array in track.real["fences"]:
		var a := Vector3(f[0], 0.1, f[1])
		var c := Vector3(f[2], 0.1, f[3])
		var out := Vector3(-(c.z - a.z), 0, c.x - a.x).normalized() * 0.12
		for s: float in [-1.0, 1.0]:
			_face([a + out * s, c + out * s, c + out * s + UP * 0.9, a + out * s + UP * 0.9], out.normalized() * s, Color(0.4, 0.2, 0.14))
		_face([a - out + UP * 0.9, c - out + UP * 0.9, c + out + UP * 0.9, a + out + UP * 0.9], UP, CURB)
	_finish(true)


func _build_banks() -> void:
	pass


func _build_ends() -> void:
	pass


func _arch_reach() -> float:
	return 13.0


func _build_arrows() -> void:
	pass


func _build_extras() -> void:
	var trees := []
	for t: Array in track.city["trees"]:
		trees.append([t[0], t[1], 0.5 + float(t[2]), t[3]])
	track.city["trees"] = trees
	_build_trees()
	_close_streets()
	_build_signals()
	for g: Array in track.real["gantries"]:
		var node := Node3D.new()
		node.basis = _facing(Vector3(-g[3], 0, -g[4]))
		node.position = Vector3(g[0], g[1], g[2])
		add_child(node)
		RoadSign.gantry(node, g[6], "america", g[5])
	var cars: Array[Transform3D] = []
	var paints := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	const PAINTS: Array[Color] = [Color(0.92, 0.92, 0.94), Color(0.2, 0.22, 0.28), Color(0.75, 0.16, 0.16), Color(0.2, 0.4, 0.75), Color(0.68, 0.7, 0.74), Color(0.95, 0.75, 0.15)]
	for c: Array in track.real["parked"]:
		cars.append(Transform3D(Basis(UP, atan2(c[2], c[3])), Vector3(c[0], 0, c[1])))
		paints.append(PAINTS[rng.randi() % 6])
	_build_parked(cars, paints)
	_build_crowd(_turned(track.real["crowds"]))
	_stamp(Roadside.make("lamp", _dark()), _turned(track.real["lamps"]), false, 220.0)
	var spots := {}
	for p: Array in track.real["props"]:
		if not spots.has(p[0]):
			spots[p[0]] = [] as Array[Transform3D]
		spots[p[0]].append(Transform3D(Basis(UP, p[3]), Vector3(p[1], 0.1, p[2])))
	for kind: String in spots:
		_stamp(Roadside.make(kind, _dark()), spots[kind], false, 160.0)
	# Life goes on over on the other side of the freeway.
	for k in 14:
		var car := Node3D.new()
		add_child(car)
		var before := get_child_count()
		_build_parked([Transform3D(Basis(UP, -PI / 2.0), Vector3.ZERO)], PackedColorArray([PAINTS[k % 6]]))
		for node in get_children().slice(before):
			node.reparent(car, false)
		car.position = Vector3(-850.0 + k * 122.0 + rng.randf_range(-30.0, 30.0), 7.02, -28.0 + (k % 4 - 1.5) * 4.8)
		car.set_meta("pace", 24.0 + (k % 4) * 1.5)
		_traffic.append(car)
	_build_horizon()
	_build_birds()


func _process(dt: float) -> void:
	super(dt)
	for car in _traffic:
		car.position.x -= dt * float(car.get_meta("pace"))
		if car.position.x < -860.0:
			car.position.x += 1720.0


## Standing here, facing the other way from this direction: toward the race.
func _turned(list: Array) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for p: Array in list:
		out.append(Transform3D(_facing(Vector3(-p[2], 0, -p[3])), Vector3(p[0], 0.0, p[1])))
	return out


## Striped barricades across the streets the race doesn't take, with arrows where it turns.
func _close_streets() -> void:
	var boards: Array[Transform3D] = []
	var colors := PackedColorArray()
	var arrows := {1.0: [] as Array[Transform3D], -1.0: [] as Array[Transform3D]}
	for c: Array in track.real["closures"]:
		var at := Transform3D(_facing(Vector3(-c[3], 0, -c[4])), Vector3(c[0], c[1], c[2]))
		var wide: float = c[5]
		var count := roundi(wide / 0.62)
		for row in 2:
			for k in count:
				boards.append(at.translated_local(Vector3((k + 0.5) / count * wide - wide / 2.0, 0.5 + row * 0.5, 0)).scaled_local(Vector3(wide / count, 0.32, 0.1)))
				colors.append(Color(0.95, 0.35, 0.1) if (k + row) % 2 else Color(0.95, 0.95, 0.92))
		for k in roundi(wide / 3.0) + 1 if wide > 0.0 else 0:
			boards.append(at.translated_local(Vector3(k * wide / roundi(wide / 3.0) - wide / 2.0, 0.6, -0.1)).scaled_local(Vector3(0.12, 1.2, 0.12)))
			colors.append(Color(0.85, 0.85, 0.85))
		if c[6] != 0:
			arrows[float(c[6])].append(at.translated_local(UP * 2.2))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_colored(BoxMesh.new(), boards, colors, paint)
	for way: float in arrows:
		var quad := QuadMesh.new()
		quad.size = Vector2(6.2, 1.8)
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/chevron.gdshader")
		m.set_shader_parameter("way", way)
		quad.material = m
		_multimesh(quad, arrows[way], Vector3.ZERO)


## Traffic lights on long arms over the crossings, with the name of the street that crosses.
func _build_signals() -> void:
	var steel := SetPieces.paint(Color(0.32, 0.34, 0.36), 0.1)
	var case := SetPieces.paint(Color(0.85, 0.6, 0.08), 0.2)
	for s: Array in track.real["signals"]:
		var node := Node3D.new()
		node.transform = Transform3D(_facing(Vector3(-s[2], 0, -s[3])), Vector3(s[0], 0.1, s[1]))
		add_child(node)
		var reach: float = s[4]
		SetPieces.box(node, Vector3(0.26, 6.6, 0.26), Vector3(0, 3.3, 0), steel)
		SetPieces.box(node, Vector3(reach, 0.18, 0.18), Vector3(-reach / 2.0, 6.3, 0), steel)
		for x: float in [reach - 0.6, reach * 0.5]:
			SetPieces.box(node, Vector3(0.6, 1.7, 0.4), Vector3(-x, 5.9, 0.15), case)
			for k in 3:
				SetPieces.box(node, Vector3(0.38, 0.38, 0.1), Vector3(-x, 6.42 - k * 0.52, 0.38), SetPieces.paint(Color(0.1, 1.0, 0.35), 1.6) if k == 2 else SetPieces.paint([Color(0.3, 0.05, 0.04), Color(0.32, 0.22, 0.03)][k], 0.0))
		SetPieces.box(node, Vector3(3.2, 0.72, 0.08), Vector3(-2.1, 5.75, 0.2), SetPieces.paint(Color(0.02, 0.36, 0.2), 0.4))
		var name := Label3D.new()
		name.text = s[5]
		name.font_size = 96
		name.outline_size = 0
		name.pixel_size = 0.0046
		name.position = Vector3(-2.1, 5.75, 0.26)
		node.add_child(name)
