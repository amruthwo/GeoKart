class_name SkidWord
extends Node3D
## Comic "SKRRRT" that grows out of the sliding rear wheel. It gains letters, size and color with
## the drift charge. Releasing a charged drift adds the "T!" and snaps the word across the back of the kart.

const MAX_R := 5
const SPACING := 0.56
const SIZE := 0.75
const START := 1.35 * KartSim.SIZE + 0.15       ## meters from the kart's center to the nearest letter
const BURST_TIME := 0.55
const FADE_TIME := 0.18
const COLORS: Array[Color] = [Color(0.93, 0.95, 1.0), Color(0.1, 0.62, 1.0), Color(1.0, 0.5, 0.0), Color(1.0, 0.05, 0.62)]

var _letters: Array[Label3D] = []
var _text := ""
var _side := 1.0
var _charge := 0.0
var _burst := 0.0
var _fade := 0.0
var _clock := 0.0
var first_person := false


func _ready() -> void:
	var font: Font = load("res://fonts/Bangers-Regular.ttf")
	for i in MAX_R + 4:
		var letter := Label3D.new()
		letter.font = font
		letter.font_size = 160
		letter.pixel_size = 0.0066
		letter.outline_size = 44
		letter.outline_modulate = Color(0.045, 0.025, 0.09)
		letter.no_depth_test = true
		letter.render_priority = 2
		letter.outline_render_priority = 1
		letter.visible = false
		add_child(letter)
		_letters.append(letter)


## The word for a drift charge, before release.
static func word_for(charge: float) -> String:
	if charge < 0.08:
		return ""
	if charge < 0.2:
		return "S"
	if charge < 0.35:
		return "SK"
	var full := inverse_lerp(0.35, KartSim.TIER_TIMES[-1], charge)
	return "SK" + "R".repeat(clampi(1 + int(full * (MAX_R - 1)), 1, MAX_R))


## Blends toward the next level's color, so intensity builds the whole time.
static func color_for(charge: float) -> Color:
	var from := 0.0
	for i in KartSim.TIER_TIMES.size():
		var to := KartSim.TIER_TIMES[i]
		if charge < to:
			return COLORS[i].lerp(COLORS[i + 1], 0.55 * (charge - from) / (to - from))
		from = to
	return COLORS[-1]


func show_drift(kart: KartSim, dt: float) -> void:
	_clock += dt
	if kart.drift_dir != 0:
		_side = -kart.drift_dir
		_charge = kart.drift_time
		_text = word_for(_charge)
		_burst = 0.0
		_fade = FADE_TIME
	elif _fade > 0.0 and _burst <= 0.0 and _text != "":
		if _fade == FADE_TIME and _charge >= KartSim.TIER_TIMES[0] and kart.boost_time > 0.0:
			_text += "T!"
			_burst = BURST_TIME
		else:
			_fade -= dt
	elif _burst > 0.0:
		_burst -= dt
		if _burst <= 0.0:
			_text = ""
			_fade = 0.0
	if _fade <= 0.0:
		_text = ""
	# Face backward along the direction of travel, which is where the camera sits.
	rotation.y = kart.travel - kart.yaw
	# In the cockpit and bumper cameras the word rides beside the road ahead instead.
	position = Vector3(0, 0.3, -6.5).rotated(Vector3.UP, rotation.y) if first_person else Vector3.ZERO
	_layout()


func _layout() -> void:
	var power := clampf(_charge / KartSim.TIER_TIMES[-1], 0.0, 1.0)
	var out := 1.0 - _burst / BURST_TIME if _burst > 0.0 else 0.0
	var alpha := (1.0 - out * out) if _burst > 0.0 else clampf(_fade / FADE_TIME, 0.0, 1.0)
	var color := color_for(_charge)
	if _burst > 0.0:
		color = color.lerp(Color.WHITE, 0.6 * (1.0 - smoothstep(0.0, 0.3, out)))
	var grow := SIZE * lerpf(0.75, 1.0, power)
	var count := _text.length()
	var snap := 0.0 if first_person else 1.0 - pow(1.0 - minf(out * 4.0, 1.0), 3.0)
	for i in _letters.size():
		var letter := _letters[i]
		letter.visible = i < count
		if i >= count:
			continue
		# Always reads left to right, on whichever side the rear is sliding toward.
		var steps := float(i if _side > 0.0 else count - 1 - i)
		var shake := (0.02 + 0.05 * power) * (1.0 - out)
		var phase := _clock * 38.0 + i * 2.1
		letter.text = _text[i]
		var trail := Vector3(_side * (START + steps * SPACING * grow), 0.55 + steps * 0.13 * grow, 0.7)
		# On release the word swings to the middle, arched over the tailgate.
		var middle := i - (count - 1) / 2.0
		var arch := Vector3(middle * 0.5 * SIZE * (1.0 + 0.25 * out), 0.95 - middle * middle * 0.025 + out * 0.2, 1.45)
		letter.position = trail.lerp(arch, snap) + Vector3(sin(phase) * shake * 0.5, cos(phase * 1.3) * shake, 0)
		letter.rotation.z = lerpf(_side * 0.2, -middle * 0.05, snap) + sin(phase * 0.7) * 0.06
		letter.scale = Vector3.ONE * lerpf(grow * (1.0 + 0.03 * steps), SIZE * (0.9 + 0.35 * sin(snap * PI)), snap)
		letter.modulate = Color(color, alpha)
		letter.outline_modulate.a = alpha
