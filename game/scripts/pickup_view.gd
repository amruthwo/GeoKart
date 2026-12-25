class_name PickupView
extends Node3D
## Shows coins and hazards, and scatters coins when a kart is hit.

static var HIDDEN := Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -500, 0))

var pickups: Pickups
const BATCH := 16           ## coins drawn together, so the ones out of view cost nothing
var _coins: Array[MultiMesh] = []
var _spill: Array[MeshInstance3D] = []
var _spill_speed: Array[Vector3] = []
var _spill_time := 0.0
var _hits := 0
var _held := 0
var _hazards: Array[Node3D] = []


func build(source: Pickups, theme: String) -> void:
	pickups = source
	var coin := CylinderMesh.new()
	coin.top_radius = 0.62
	coin.bottom_radius = 0.62
	coin.height = 0.13
	coin.radial_segments = 20
	coin.rings = 1
	var upright := _stand_up(coin)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/coin.gdshader")
	upright.surface_set_material(0, m)
	for from in range(0, pickups.coins.size(), BATCH):
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = upright
		batch.instance_count = mini(BATCH, pickups.coins.size() - from)
		_coins.append(batch)
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(node)
	for i in KartSim.HIT_COINS:
		var loose := MeshInstance3D.new()
		loose.mesh = upright
		loose.visible = false
		add_child(loose)
		_spill.append(loose)
		_spill_speed.append(Vector3.ZERO)
	for i in pickups.hazards.size():
		var hazard: Node3D
		match theme:
			"las_vegas": hazard = _dice()
			"san_francisco": hazard = BayPieces.crab()
			_: hazard = _barrel()
		hazard.position = pickups.place(pickups.hazards[i])
		hazard.rotation.y = i * 1.3
		add_child(hazard)
		_hazards.append(hazard)
	refresh()


## Turns the flat-lying cylinder on edge, so its faces point along Z.
func _stand_up(mesh: Mesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(mesh, 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	return st.commit()


func _dice() -> Node3D:
	var root := Node3D.new()
	for i in 2:
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 1.5
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/dice.gdshader")
		m.set_shader_parameter("size", 1.5)
		box.material = m
		var die := MeshInstance3D.new()
		die.mesh = box
		die.position = Vector3(i * 1.5 - 0.75, 0.76, i * 0.7)
		die.rotation.y = i * 0.8
		root.add_child(die)
	return root


func _barrel() -> Node3D:
	var root := Node3D.new()
	for i in 3:
		var drum := CylinderMesh.new()
		drum.top_radius = 0.62 - i * 0.06
		drum.bottom_radius = 0.68 - i * 0.06
		drum.height = 0.5
		drum.radial_segments = 14
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.95, 0.95) if i == 1 else Color(1.0, 0.38, 0.05)
		drum.material = m
		var node := MeshInstance3D.new()
		node.mesh = drum
		node.position.y = 0.25 + i * 0.5
		root.add_child(node)
	return root


func refresh() -> void:
	for i in pickups.coins.size():
		_show_coin(i)


func _show_coin(i: int) -> void:
	_coins[i / BATCH].set_instance_transform(i % BATCH, HIDDEN if pickups.waits[i] > 0.0 else Transform3D(Basis.IDENTITY, pickups.place(pickups.coins[i])))


func show_step(kart: KartSim, dt: float) -> void:
	for i in pickups.changed:
		_show_coin(i)
	if kart.hits > _hits and _held > 0:
		_spill_time = 0.9
		for i in _spill.size():
			_spill[i].visible = i < _held
			_spill[i].position = kart.pos + Vector3.UP
			_spill[i].reset_physics_interpolation()
			var angle := kart.yaw + TAU * i / _spill.size()
			_spill_speed[i] = Vector3(sin(angle) * 6.0, 9.0, cos(angle) * 6.0)
	_hits = kart.hits
	_held = kart.coins
	if _spill_time > 0.0:
		_spill_time -= dt
		for i in _spill.size():
			_spill_speed[i].y -= 26.0 * dt
			_spill[i].position += _spill_speed[i] * dt
			if _spill_time <= 0.0:
				_spill[i].visible = false
