class_name KartView
extends Node3D
## Shows a KartSim: body lean, wheels, drift sparks, boost flames and engine sound.

const TIER_COLORS: Array[Color] = [Color(0.7, 0.7, 0.75), Color(0.25, 0.65, 1.0), Color(1.0, 0.6, 0.1), Color(1.0, 0.25, 0.9)]
const SAMPLE_RATE := 22050

var _model: Node3D
var _front: Array[Node3D] = []
var _wheels: Array[Node3D] = []
var _spin := 0.0
var _lean := 0.0
var _slide := 0.0
var _pitch := 0.0
var _sparks: Array[CPUParticles3D] = []
var _flames: Array[CPUParticles3D] = []
var _engine: AudioStreamPlayer


func _ready() -> void:
	_model = (load("res://cars/pickup.glb") as PackedScene).instantiate()
	add_child(_model)
	for wheel: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var node: Node3D = _model.find_child(wheel, true, false)
		_wheels.append(node)
		if wheel[5] == "F":
			_front.append(node)
	for x: float in [-0.8, 0.8]:
		_sparks.append(_particles(Vector3(x, 0.15, 1.35), 0.13, Vector3(x * 0.6, 1.0, 1.6), 5.0, 14))
		_flames.append(_particles(Vector3(x * 0.6, 0.45, 1.95), 0.28, Vector3(0, 0.1, 1), 7.0, 16))
	for f in _flames:
		f.color = Color(0.3, 0.75, 1.0)
	_engine = AudioStreamPlayer.new()
	_engine.stream = _engine_loop()
	_engine.volume_db = -17
	add_child(_engine)
	_engine.play()


func _particles(at: Vector3, size: float, dir: Vector3, velocity: float, amount: int) -> CPUParticles3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	quad.material = m
	var p := CPUParticles3D.new()
	p.mesh = quad
	p.amount = amount
	p.lifetime = 0.35
	p.position = at
	p.direction = dir
	p.spread = 25
	p.initial_velocity_min = velocity * 0.6
	p.initial_velocity_max = velocity
	p.emitting = false
	add_child(p)
	return p


## A short looping engine note, made from a few harmonics.
func _engine_loop() -> AudioStreamWAV:
	var count := SAMPLE_RATE / 5
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in count:
		var t := float(i) / SAMPLE_RATE
		var v := 0.0
		for h: Array in [[55, 0.5], [110, 0.35], [165, 0.22], [220, 0.12], [330, 0.08], [27.5 * 2, 0.1]]:
			v += sin(TAU * float(h[0]) * t) * float(h[1])
		bytes.encode_s16(i * 2, int(clampf(tanh(v * 1.6), -1, 1) * 22000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav


func show_kart(kart: KartSim, dt: float) -> void:
	position = kart.pos
	var along := Vector3(-sin(kart.yaw), 0, -cos(kart.yaw))
	var climb := atan(kart.hit.slope) * along.dot(kart.hit.forward) if kart.grounded else 0.1
	_pitch = lerpf(_pitch, climb, 1.0 - exp(-12.0 * dt))
	rotation = Vector3(_pitch, kart.yaw, 0)

	var pace := clampf(kart.speed / kart.top_speed, 0, 1)
	_lean = lerpf(_lean, kart.steer * pace * (0.13 if kart.drift_dir else 0.07), 1.0 - exp(-9.0 * dt))
	_slide = lerpf(_slide, -0.32 * kart.drift_dir, 1.0 - exp(-8.0 * dt))
	_model.rotation = Vector3(0, _slide, _lean)
	_spin = wrapf(_spin - kart.speed / 0.4 * dt, -PI, PI)
	for wheel in _wheels:
		wheel.rotation = Vector3(_spin, -kart.steer * 0.45 if wheel in _front else 0.0, 0)

	for s in _sparks:
		s.emitting = kart.drift_dir != 0 and kart.grounded
		s.color = TIER_COLORS[kart.drift_tier()]
	for f in _flames:
		f.emitting = kart.boost_time > 0
	_engine.pitch_scale = 0.8 + 1.5 * absf(kart.speed) / kart.top_speed + (0.25 if kart.boost_time > 0 else 0.0)
