class_name KartView
extends Node3D
## Shows a KartSim: lean, stunts, wheels, lights, skid lettering, flames and sound.

const ENGINE_RPMS := {"v8": [800, 2200, 4600], "four": [800, 2200, 4600], "electric": [2200]}
const GEAR_TOPS: Array[float] = [0.2, 0.38, 0.58, 0.8, 1.05]  ## fraction of top speed
const SCALE: Array[int] = [0, 0, 2, 4, 4, 7, 7, 9, 9, 12, 12]   ## coins climb a friendly scale
const EYE := Vector3(-0.36, 1.47, 0.1) * KartSim.SIZE
const NOSE := Vector3(0, 0.75, -2.15) * KartSim.SIZE
const PIVOT := Vector3(0, 0.8, 0) * KartSim.SIZE

var car := 0
var look := {}       ## paint, rims and graphics from the shop
var nudge := Vector3.ZERO   ## slides a corrected kart into place in networked races
var turned := 0.0
var _tag: Label3D
var player := true   ## the player's kart gets the detailed sound, lights and lettering
var _rpms: Array = []
var _rival_engine: AudioStreamPlayer3D
var _guard: Node3D
var _guard_kind := 0
var _guard_clock := 0.0
var _model: Node3D
var _front: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _spin := 0.0
var _lean := 0.0
var _lean_speed := 0.0
var _dive := 0.0
var _dive_speed := 0.0
var _last_speed := 0.0
var _slide := 0.0
var _pitch := 0.0
var _bank := 0.0
var _skid_word: SkidWord     ## only behind the player's own kart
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


func _init(which := 0, is_player := true, wearing := {}) -> void:
	look = wearing
	car = which
	player = is_player


func _ready() -> void:
	_model = (load("res://cars/%s.glb" % Garage.CARS[car]["body"]) as PackedScene).instantiate()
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
	_setup_lights_and_paint()
	var engine := Garage.engine(car)
	if not player:
		for wheel in _wheels:
			for part: GeometryInstance3D in wheel.find_children("*", "GeometryInstance3D", true, false) + ([wheel] if wheel is GeometryInstance3D else []):
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rival_engine = AudioStreamPlayer3D.new()
		_rival_engine.stream = _loop("%s_2200" % engine)
		_rival_engine.unit_size = 5.0
		_rival_engine.max_distance = 70.0
		_rival_engine.volume_db = -17.0
		_rival_engine.bus = "Effects"
		add_child(_rival_engine)
		_rival_engine.play(randf())
		return
	_skid_word = SkidWord.new()
	add_child(_skid_word)
	_headlight = SpotLight3D.new()
	_headlight.position = Vector3(0, 0.9, -1.9)
	_headlight.rotation.x = -0.12
	_headlight.spot_range = 45
	_headlight.spot_angle = 34
	_headlight.light_energy = 5
	_headlight.light_color = Color(1.0, 0.93, 0.78)
	_headlight.visible = false
	_model.add_child(_headlight)
	_rpms = ENGINE_RPMS[engine]
	for rpm: int in _rpms:
		_engine.append(_player("%s_%d" % [engine, rpm], true))
	_skid = _player("skid", true)
	_whoosh = _player("boost", false)
	_coin_sound = _player("coin", false)
	_hit_sound = _player("hit", false)


func _setup_lights_and_paint() -> void:
	Shop.dress(_model, car, look)
	_sunny_hood()
	var mesh := (_body as MeshInstance3D).mesh
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m.resource_name == "TailLamp":
			_tail = m.duplicate()
			_tail.albedo_color = Color(0.45, 0.01, 0.01)
			(_body as MeshInstance3D).set_surface_override_material(i, _tail)
	if not player:
		return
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
	var speaker := AudioStreamPlayer.new()
	speaker.stream = _loop(sound) if looping else load("res://sounds/%s.wav" % sound)
	speaker.volume_db = -80 if looping else -13
	speaker.bus = "Effects"
	add_child(speaker)
	if looping:
		speaker.play()
	return speaker


static func _loop(sound: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV = load("res://sounds/%s.wav" % sound)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


func set_night(night: bool) -> void:
	if _headlight:
		_headlight.visible = night


## The cockpit swaps the body for an interior, and first-person views skip stunt spins.
func set_view(cockpit: bool, first_person: bool) -> void:
	_first_person = first_person
	_skid_word.first_person = first_person
	# From inside, the body can't be seen, but the shadow on the road is still its own.
	_only_shadow(_body, cockpit)
	_cockpit.visible = cockpit
	_steering_wheel.visible = cockpit
	for wheel in _wheels:
		_only_shadow(wheel, cockpit)
	for inside: Node3D in [_cockpit, _steering_wheel]:
		for mesh: GeometryInstance3D in [inside] + inside.find_children("*", "GeometryInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The body's shadow would lie in stripes on the hood that's shown from inside, which is in the same place.
func _sunny_hood() -> void:
	var inside := _cockpit as MeshInstance3D
	for i in inside.mesh.get_surface_count():
		if inside.mesh.surface_get_material(i).resource_name != "Paint":
			continue
		var paint := inside.get_active_material(i).duplicate()
		if paint is BaseMaterial3D:
			paint.disable_receive_shadows = true
		elif paint is ShaderMaterial:
			var shader := Shader.new()
			shader.code = (paint.shader as Shader).code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode shadows_disabled;")
			paint.shader = shader
		inside.set_surface_override_material(i, paint)


static func _only_shadow(part: Node3D, yes: bool) -> void:
	for mesh: GeometryInstance3D in [part] + part.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if yes else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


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
	position = kart.pos + nudge
	var along := Vector3(-sin(kart.yaw), 0, -cos(kart.yaw))
	var climb := 0.1
	var tilt := 0.0
	if kart.grounded:
		# On a banked road, both numbers depend on which way the kart points.
		climb = atan(kart.hit.slope * along.dot(kart.hit.forward) + kart.hit.bank * along.dot(kart.hit.right))
		tilt = atan(kart.hit.bank * along.dot(kart.hit.forward))
	_pitch = lerpf(_pitch, climb, 1.0 - exp(-12.0 * dt))
	_bank = lerpf(_bank, tilt, 1.0 - exp(-12.0 * dt))
	rotation = Vector3(_pitch, kart.yaw + turned, _bank)

	var pace := clampf(kart.speed / kart.top_speed, 0, 1)
	# Body roll, nose dive and squat, on springs. Heavy cars move further and settle more slowly.
	var gain := clampf((kart.speed - _last_speed) / dt, -60.0, 40.0)
	_last_speed = kart.speed
	var knock := kart.shove.dot(kart.hit.right) * 0.02
	_lean_speed += ((kart.steer * pace * (0.15 if kart.drift_dir else 0.10) * (0.7 + 0.3 * kart.weight) + knock - _lean) * 130.0 / kart.weight - _lean_speed * 13.0 / sqrt(kart.weight)) * dt
	_lean = clampf(_lean + _lean_speed * dt, -0.35, 0.35)
	_dive_speed += ((gain * 0.0026 - _dive) * 130.0 / kart.weight - _dive_speed * 12.0 / sqrt(kart.weight)) * dt
	_dive = clampf(_dive + _dive_speed * dt, -0.16, 0.12)
	_slide = lerpf(_slide, -0.32 * kart.drift_dir, 1.0 - exp(-8.0 * dt))
	# Springy squash on takeoff and landing.
	if kart.grounded != _was_grounded:
		_squash_speed += (-3.4 if kart.grounded and _air_time > 0.3 else 1.5)
	_air_time = 0.0 if kart.grounded else _air_time + dt
	_was_grounded = kart.grounded
	_squash_speed += (-_squash * 420.0 - _squash_speed * 17.0) * dt
	_squash = clampf(_squash + _squash_speed * dt, -0.3, 0.25)
	if dt > 0.1:
		# A step this long means the kart was just put somewhere. Springs can't follow that, so they start at rest.
		_lean = 0.0
		_lean_speed = 0.0
		_dive = 0.0
		_dive_speed = 0.0
		_squash = 0.0
		_squash_speed = 0.0
	var stretch := 1.0 + (0.0 if _first_person else _squash)
	var pose := Basis.from_euler(Vector3(_dive * (0.4 if _first_person else 1.0), 0 if _first_person else _slide, _lean * (0.4 if _first_person else 1.0)))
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
	elif kart.slick_time > 0.0 and not _first_person:
		pose *= Basis(Vector3.UP, 0.7 * sin(kart.slick_time * 9.0) * kart.slick_time)
	_model.visible = kart.hit_time > 0.0 or kart.shield_time <= 0.0 or fmod(kart.shield_time, 0.2) > 0.07
	_model.transform = Transform3D(pose, PIVOT - pose * PIVOT) * Transform3D(Basis.from_scale(Vector3(2.0 - stretch, stretch, 2.0 - stretch) * KartSim.SIZE), Vector3.ZERO)
	_steering_wheel.basis = _steering_rest * Basis(Vector3.UP, -kart.steer * 1.8)
	_spin = wrapf(_spin - kart.speed / (0.4 * KartSim.SIZE) * dt, -PI, PI)
	for wheel in _wheels:
		wheel.rotation = Vector3(_spin, -kart.steer * 0.45 if wheel in _front else 0.0, 0)

	_show_guard(kart, dt)
	if player:
		_skid_word.show_drift(kart, dt)
	for i in _flames.size():
		var flame := _flames[i]
		flame.visible = kart.boost_time > 0.0 and not _first_person
		# Big while the boost is fresh, shrinking as it runs out. The shader animates the fire.
		flame.scale = Vector3.ONE * clampf(kart.boost_time * 2.0, 0.45, 1.1)
	_tail.emission_energy_multiplier = 5.0 if kart.braking else 0.8
	for glow in _brake_glow:
		glow.visible = kart.braking and not _cockpit.visible
	_update_sound(kart, dt)


## A small name floating over the car, for people, once they are near.
func set_tag(words: String) -> void:
	if _tag == null:
		_tag = Label3D.new()
		_tag.font = Ink.FONT
		_tag.font_size = 72
		_tag.outline_size = 22
		_tag.outline_modulate = Ink.DARK
		_tag.pixel_size = 0.0006
		_tag.fixed_size = true
		_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tag.position = Vector3(0, 2.1, 0)
		_tag.visibility_range_end = 50.0
		add_child(_tag)
	_tag.text = words
	_tag.visible = words != ""


## Shows a raised item on the side it protects.
func _show_guard(kart: KartSim, dt: float) -> void:
	if kart.guard != _guard_kind:
		_guard_kind = kart.guard
		_guard_clock = 0.0
		if _guard:
			_guard.queue_free()
			_guard = null
		if _guard_kind != 0:
			_guard = ItemArt.model(_guard_kind)
			_model.add_child(_guard)
	if _guard == null:
		return
	_guard_clock += dt
	var bob := sin(_guard_clock * 7.0) * 0.08
	var grow := minf(_guard_clock * 6.0, 1.0)
	_guard.visible = not _first_person or _guard_kind == Race.Item.HOOK
	match _guard_kind:
		Race.Item.BUBBLE:
			_guard.position = Vector3(0, 0.85, 0)
			_guard.scale = Vector3(1.75, 1.45, 2.6) * grow * (1.0 + bob * 0.5)
		Race.Item.HONK:
			_guard.position = Vector3(0, 1.75 + bob, 0)
			_guard.scale = Vector3.ONE * 1.2 * grow * (1.0 + maxf(sin(_guard_clock * 22.0), 0.0) * 0.12)
		Race.Item.HOOK:
			_guard.position = Vector3(0, 1.75 + bob, -0.9)
			_guard.scale = Vector3.ONE * 1.3 * grow
		_:
			_guard.position = Vector3(0, 0.25 + bob, 2.75)
			_guard.rotation.y = _guard_clock * 2.0
			_guard.scale = Vector3.ONE * 1.2 * grow


func _update_sound(kart: KartSim, dt: float) -> void:
	var pace := absf(kart.speed) / kart.top_speed
	if not player:
		_rival_engine.pitch_scale = 0.55 + 1.15 * pace + 0.04 * (car % 4)
		return
	while _gear < GEAR_TOPS.size() - 1 and pace > GEAR_TOPS[_gear]:
		_gear += 1
	while _gear > 0 and pace < GEAR_TOPS[_gear - 1] * 0.86:
		_gear -= 1
	var target := 850.0 + 4300.0 * pace / GEAR_TOPS[_gear]
	if not kart.grounded:
		target += 500.0
	_rpm = lerpf(_rpm, target, 1.0 - exp(-11.0 * dt))
	# Settles into the background at a steady speed.
	var load_db := -9.0 if kart.braking else (-3.0 if kart.boost_time > 0.0 else -6.0)
	for i in _rpms.size():
		# Blend neighboring recordings by how close they are to the current engine speed.
		var here := log(_rpm)
		var center := log(_rpms[i])
		var weight := 1.0
		if here < center and i > 0:
			weight = clampf(inverse_lerp(log(_rpms[i - 1]), center, here), 0, 1)
		elif here > center and i < _rpms.size() - 1:
			weight = clampf(inverse_lerp(log(_rpms[i + 1]), center, here), 0, 1)
		_engine[i].pitch_scale = clampf(_rpm / _rpms[i], 0.25, 3.0)
		_engine[i].volume_db = linear_to_db(maxf(sqrt(weight), 0.0001)) + load_db - 11.0
	var sliding := kart.drift_dir != 0 and kart.grounded
	_skid.volume_db = move_toward(_skid.volume_db, -20.0 if sliding else -80.0, (500.0 if sliding else 160.0) * dt)
	_skid.pitch_scale = 0.9 + 0.2 * clampf(pace, 0, 1.2)
	var boosting := kart.boost_time > 0.0
	if boosting and not _was_boosting:
		_whoosh.play()
	_was_boosting = boosting
	if kart.collected > _collected:
		# Each coin rings a little higher than the last.
		_coin_sound.pitch_scale = pow(2.0, SCALE[kart.coins % SCALE.size()] / 12.0)
		_coin_sound.play()
	if kart.hits > _hits:
		_hit_sound.play()
	_collected = kart.collected
	_hits = kart.hits
