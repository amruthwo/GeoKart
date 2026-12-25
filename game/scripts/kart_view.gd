class_name KartView
extends Node3D
## Shows a KartSim: lean, stunts, wheels, lights, skid lettering, flames and sound.

const ENGINE_RPMS: Array[int] = [800, 2200, 4600]
const GEAR_TOPS: Array[float] = [0.2, 0.38, 0.58, 0.8, 1.05]  ## fraction of top speed
const EYE := Vector3(-0.36, 1.47, 0.1) * KartSim.SIZE
const NOSE := Vector3(0, 0.75, -2.15) * KartSim.SIZE
const PIVOT := Vector3(0, 0.8, 0) * KartSim.SIZE

var _model: Node3D
var _front: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _spin := 0.0
var _lean := 0.0
var _slide := 0.0
var _pitch := 0.0
var _skid_word := SkidWord.new()
var _flames: Array[MeshInstance3D] = []
var _body: Node3D
var _cockpit: Node3D
var _steering_wheel: Node3D
var _steering_rest: Basis
var _tail: StandardMaterial3D
var _brake_glow: Array[MeshInstance3D] = []
var _engine: Array[AudioStreamPlayer] = []
var _skid: AudioStreamPlayer
var _headlight: SpotLight3D
var _whoosh: AudioStreamPlayer
var _gear := 0
var _rpm := 800.0
var _was_boosting := false
var _was_grounded := true
var _air_time := 0.0
var _squash := 0.0
var _squash_speed := 0.0
var _coin_sound: AudioStreamPlayer
var _hit_sound: AudioStreamPlayer
var _collected := 0
var _hits := 0
var _first_person := false


func _ready() -> void:
	_model = (load("res://cars/pickup.glb") as PackedScene).instantiate()
	add_child(_model)
	_body = _model.find_child("Body", true, false)
	_cockpit = _model.find_child("Cockpit", true, false)
	_steering_wheel = _model.find_child("SteeringWheel", true, false)
	_steering_rest = _steering_wheel.basis
	_cockpit.visible = false
	_steering_wheel.visible = false
	for wheel: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var node: Node3D = _model.find_child(wheel, true, false)
		_wheels.append(node)
		if wheel[5] == "F":
			_front.append(node)
	for x: float in [-0.8, 0.8]:
		_flames.append(_flame(Vector3(x * 0.6, 0.45, 1.95)))
	add_child(_skid_word)
	_setup_brake_lights()
	_headlight = SpotLight3D.new()
	_headlight.position = Vector3(0, 0.9, -1.9)
	_headlight.rotation.x = -0.12
	_headlight.spot_range = 45
	_headlight.spot_angle = 34
	_headlight.light_energy = 5
	_headlight.light_color = Color(1.0, 0.93, 0.78)
	_headlight.visible = false
	_model.add_child(_headlight)
	for rpm in ENGINE_RPMS:
		_engine.append(_player("v8_%d" % rpm, true))
	_skid = _player("skid", true)
	_whoosh = _player("boost", false)
	_coin_sound = _player("coin", false)
	_hit_sound = _player("hit", false)


func _setup_brake_lights() -> void:
	var mesh := (_body as MeshInstance3D).mesh
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m.resource_name == "TailLamp":
			_tail = m.duplicate()
			_tail.albedo_color = Color(0.45, 0.01, 0.01)
			(_body as MeshInstance3D).set_surface_override_material(i, _tail)
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5, 0.5)
	fade.fill_to = Vector2(1.0, 0.5)
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color(1.0, 0.12, 0.06), Color(0, 0, 0)])
	for x: float in [-0.78, 0.78]:
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 1.1
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = fade
		m.disable_fog = true
		quad.material = m
		var glow := MeshInstance3D.new()
		glow.mesh = quad
		glow.position = Vector3(x, 0.92, 1.95)
		glow.visible = false
		_model.add_child(glow)
		_brake_glow.append(glow)


func _player(sound: String, looping: bool) -> AudioStreamPlayer:
	var stream: AudioStreamWAV = load("res://sounds/%s.wav" % sound)
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -80 if looping else -8
	add_child(player)
	if looping:
		player.play()
	return player


func set_night(night: bool) -> void:
	_headlight.visible = night


## The cockpit swaps the body for an interior, and first-person views skip stunt spins.
func set_view(cockpit: bool, first_person: bool) -> void:
	_first_person = first_person
	_skid_word.first_person = first_person
	_body.visible = not cockpit
	_cockpit.visible = cockpit
	_steering_wheel.visible = cockpit
	for wheel in _wheels:
		wheel.visible = not cockpit


func eye(cockpit: bool) -> Transform3D:
	var at := get_global_transform_interpolated()
	return at.translated_local(EYE if cockpit else NOSE)


## Two crossed sheets of animated fire trailing back from an exhaust.
func _flame(at: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for across: Vector3 in [Vector3(0.55, 0, 0), Vector3(0, 0.55, 0)]:
		var tip := Vector3(0, 0.7, 1.2)
		for c: Array in [[-1, 0], [1, 0], [1, 1], [-1, 0], [1, 1], [-1, 1]]:
			st.set_uv(Vector2(c[0] * 0.5 + 0.5, c[1]))
			st.add_vertex(across * float(c[0]) + tip * float(c[1]))
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/flame.gdshader")
	m.set_shader_parameter("seed", at.x * 3.0)
	st.set_material(m)
	var flame := MeshInstance3D.new()
	flame.mesh = st.commit()
	flame.position = at
	flame.visible = false
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(flame)
	return flame


## Winds up backward, whips around, overshoots slightly and settles.
static func _stunt_angle(t: float) -> float:
	if t < 0.16:
		return -0.32 * sin(t / 0.16 * PI / 2)
	if t < 0.84:
		return lerpf(-0.32, TAU + 0.2, smoothstep(0.0, 1.0, (t - 0.16) / 0.68))
	return TAU + 0.2 * cos((t - 0.84) / 0.16 * PI / 2)


func show_kart(kart: KartSim, dt: float) -> void:
	position = kart.pos
	var along := Vector3(-sin(kart.yaw), 0, -cos(kart.yaw))
	var climb := atan(kart.hit.slope) * along.dot(kart.hit.forward) if kart.grounded else 0.1
	_pitch = lerpf(_pitch, climb, 1.0 - exp(-12.0 * dt))
	rotation = Vector3(_pitch, kart.yaw, 0)

	var pace := clampf(kart.speed / kart.top_speed, 0, 1)
	_lean = lerpf(_lean, kart.steer * pace * (0.13 if kart.drift_dir else 0.07), 1.0 - exp(-9.0 * dt))
	_slide = lerpf(_slide, -0.32 * kart.drift_dir, 1.0 - exp(-8.0 * dt))
	# Springy squash on takeoff and landing.
	if kart.grounded != _was_grounded:
		_squash_speed += (-3.4 if kart.grounded and _air_time > 0.3 else 1.5)
	_air_time = 0.0 if kart.grounded else _air_time + dt
	_was_grounded = kart.grounded
	_squash_speed += (-_squash * 420.0 - _squash_speed * 17.0) * dt
	_squash = clampf(_squash + _squash_speed * dt, -0.3, 0.25)
	var stretch := 1.0 + (0.0 if _first_person else _squash)
	var pose := Basis.from_euler(Vector3(0, 0 if _first_person else _slide, _lean * (0.4 if _first_person else 1.0)))
	if kart.stunt_time > 0.0 and not _first_person:
		var done := 1.0 - kart.stunt_time / KartSim.STUNT_LENGTH
		var turn := _stunt_angle(done)
		match kart.stunt_kind:
			0: pose *= Basis(Vector3.RIGHT, -turn)
			1: pose *= Basis(Vector3.FORWARD, turn * kart.stunt_dir)
			2: pose *= Basis(Vector3.UP, -turn * kart.stunt_dir) * Basis(Vector3.FORWARD, 0.3 * sin(done * PI) * kart.stunt_dir)
		# Tuck in while spinning fastest.
		stretch -= 0.12 * sin(done * PI)
	if kart.hit_time > 0.0 and not _first_person:
		var out := 1.0 - kart.hit_time / KartSim.HIT_TIME
		pose *= Basis(Vector3.UP, TAU * 2.0 * (1.0 - pow(1.0 - out, 2.0)))
	_model.visible = kart.hit_time > 0.0 or kart.shield_time <= 0.0 or fmod(kart.shield_time, 0.2) > 0.07
	_model.transform = Transform3D(pose, PIVOT - pose * PIVOT) * Transform3D(Basis.from_scale(Vector3(2.0 - stretch, stretch, 2.0 - stretch) * KartSim.SIZE), Vector3.ZERO)
	_steering_wheel.basis = _steering_rest * Basis(Vector3.UP, -kart.steer * 1.8)
	_spin = wrapf(_spin - kart.speed / (0.4 * KartSim.SIZE) * dt, -PI, PI)
	for wheel in _wheels:
		wheel.rotation = Vector3(_spin, -kart.steer * 0.45 if wheel in _front else 0.0, 0)

	_skid_word.show_drift(kart, dt)
	for i in _flames.size():
		var flame := _flames[i]
		flame.visible = kart.boost_time > 0.0 and not _first_person
		# Big while the boost is fresh, shrinking as it runs out. The shader animates the fire.
		flame.scale = Vector3.ONE * clampf(kart.boost_time * 2.0, 0.45, 1.1)
	_tail.emission_energy_multiplier = 5.0 if kart.braking else 0.15
	for glow in _brake_glow:
		glow.visible = kart.braking and _body.visible
	_update_sound(kart, dt)


func _update_sound(kart: KartSim, dt: float) -> void:
	var pace := absf(kart.speed) / kart.top_speed
	while _gear < GEAR_TOPS.size() - 1 and pace > GEAR_TOPS[_gear]:
		_gear += 1
	while _gear > 0 and pace < GEAR_TOPS[_gear - 1] * 0.86:
		_gear -= 1
	var target := 850.0 + 4300.0 * pace / GEAR_TOPS[_gear]
	if not kart.grounded:
		target += 500.0
	_rpm = lerpf(_rpm, target, 1.0 - exp(-11.0 * dt))
	var load_db := -9.0 if kart.braking else -3.0
	for i in ENGINE_RPMS.size():
		# Blend neighboring recordings by how close they are to the current engine speed.
		var here := log(_rpm)
		var center := log(ENGINE_RPMS[i])
		var weight := 1.0
		if here < center and i > 0:
			weight = clampf(inverse_lerp(log(ENGINE_RPMS[i - 1]), center, here), 0, 1)
		elif here > center and i < ENGINE_RPMS.size() - 1:
			weight = clampf(inverse_lerp(log(ENGINE_RPMS[i + 1]), center, here), 0, 1)
		_engine[i].pitch_scale = clampf(_rpm / ENGINE_RPMS[i], 0.25, 3.0)
		_engine[i].volume_db = linear_to_db(maxf(sqrt(weight), 0.0001)) + load_db - 6.0
	var sliding := kart.drift_dir != 0 and kart.grounded
	_skid.volume_db = move_toward(_skid.volume_db, -15.0 if sliding else -80.0, (500.0 if sliding else 160.0) * dt)
	_skid.pitch_scale = 0.9 + 0.2 * clampf(pace, 0, 1.2)
	var boosting := kart.boost_time > 0.0
	if boosting and not _was_boosting:
		_whoosh.play()
	_was_boosting = boosting
	if kart.collected > _collected:
		# Each coin rings a little higher than the last.
		_coin_sound.pitch_scale = 1.0 + 0.035 * kart.coins
		_coin_sound.play()
	if kart.hits > _hits:
		_hit_sound.play()
	_collected = kart.collected
	_hits = kart.hits
