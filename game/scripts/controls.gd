class_name Controls
extends Control
## Turns touch, tilt, gamepad and keyboard into KartInput, and draws the touch buttons.

signal reset_pressed
signal camera_pressed
signal style_pressed
signal track_pressed
signal map_pressed

enum Mode { TOUCH, TILT, PAD }

const STEER_RANGE := 110.0   ## pixels of thumb travel for full lock
const TILT_FULL := deg_to_rad(24.0)
const TILT_DEAD := deg_to_rad(1.5)

var mode := Mode.TOUCH
var camera_name := ""
var style_name := ""
var track_name := ""
var mini_map: MiniMap
var _touch_mode := Mode.TOUCH
var _steer_finger := -1
var _steer_origin := Vector2.ZERO
var _steer_pos := Vector2.ZERO
var _drift_fingers := {}
var _brake_fingers := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## Gentle near the center for small corrections, steep toward full lock.
static func curve(x: float) -> float:
	var a := clampf(absf(x), 0.0, 1.0)
	return signf(x) * (0.45 * a + 0.55 * pow(a, 2.2))


func read() -> KartInput:
	var input := KartInput.new()
	var keys := Input.get_axis("ui_left", "ui_right")
	if mode == Mode.PAD:
		var pad := 0
		var pads := Input.get_connected_joypads()
		if not pads.is_empty():
			pad = pads[0]
		var x := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		input.steer = curve(signf(x) * clampf((absf(x) - 0.12) / 0.83, 0, 1))
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT):
			input.steer = -1.0
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT):
			input.steer = 1.0
		input.throttle = maxf(Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT), float(Input.is_joy_button_pressed(pad, JOY_BUTTON_A)))
		input.brake = maxf(Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT), float(Input.is_joy_button_pressed(pad, JOY_BUTTON_B)))
		input.drift = Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER) or Input.is_joy_button_pressed(pad, JOY_BUTTON_X)
	else:
		# Touch and tilt accelerate on their own so thumbs are free to steer and drift.
		input.throttle = 1.0
		input.brake = float(not _brake_fingers.is_empty())
		input.drift = not _drift_fingers.is_empty()
		if mode == Mode.TILT:
			var g := Input.get_accelerometer()
			var angle := atan2(g.x, Vector2(g.y, g.z).length())
			input.steer = curve(signf(angle) * maxf(absf(angle) - TILT_DEAD, 0) / TILT_FULL)
		elif _steer_finger != -1:
			input.steer = curve((_steer_pos.x - _steer_origin.x) / STEER_RANGE)
	if keys != 0.0:
		input.steer = keys
	if Input.is_key_pressed(KEY_DOWN):
		input.brake = 1.0
	if Input.is_key_pressed(KEY_SPACE):
		input.drift = true
	return input


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_set_mode(Mode.PAD)
		if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK:
			reset_pressed.emit()
		if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y:
			camera_pressed.emit()
	elif event is InputEventScreenTouch:
		var at := get_global_transform_with_canvas().affine_inverse() * (event as InputEventScreenTouch).position
		if event.pressed:
			_press(event.index, at)
		else:
			_release(event.index)
		queue_redraw()
	elif event is InputEventScreenDrag and event.index == _steer_finger:
		_steer_pos = get_global_transform_with_canvas().affine_inverse() * (event as InputEventScreenDrag).position
		# Let the origin follow so changing direction responds right away.
		_steer_origin.x = clampf(_steer_origin.x, _steer_pos.x - STEER_RANGE, _steer_pos.x + STEER_RANGE)
		queue_redraw()


func _press(finger: int, at: Vector2) -> void:
	if _mode_rect().has_point(at):
		_touch_mode = Mode.TILT if _touch_mode == Mode.TOUCH else Mode.TOUCH
		_set_mode(_touch_mode)
		return
	if _reset_rect().has_point(at):
		reset_pressed.emit()
		return
	if _camera_rect().has_point(at):
		camera_pressed.emit()
		return
	if mini_map and mini_map.contains(at):
		map_pressed.emit()
		return
	if _track_rect().has_point(at):
		track_pressed.emit()
		return
	if _style_rect().has_point(at):
		style_pressed.emit()
		return
	if mode == Mode.PAD:
		_set_mode(_touch_mode)
	if at.distance_to(_brake_center()) < 75:
		_brake_fingers[finger] = true
	elif at.x > size.x * 0.5:
		_drift_fingers[finger] = true
	elif _steer_finger == -1:
		_steer_finger = finger
		_steer_origin = at
		_steer_pos = at


func _release(finger: int) -> void:
	_drift_fingers.erase(finger)
	_brake_fingers.erase(finger)
	if finger == _steer_finger:
		_steer_finger = -1


func _notification(what: int) -> void:
	# Android may never report the finger lifting if the app is interrupted.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_drift_fingers.clear()
		_brake_fingers.clear()
		_steer_finger = -1


func _set_mode(value: Mode) -> void:
	if mode != value:
		mode = value
		_steer_finger = -1
		queue_redraw()


func _drift_center() -> Vector2:
	return Vector2(size.x - 170, size.y - 160)


func _brake_center() -> Vector2:
	return Vector2(size.x - 355, size.y - 95)


func _mode_rect() -> Rect2:
	return Rect2(size.x - 330, 20, 140, 60)


func _reset_rect() -> Rect2:
	return Rect2(size.x - 175, 20, 130, 60)


func _camera_rect() -> Rect2:
	return Rect2(size.x - 505, 20, 160, 60)


func _style_rect() -> Rect2:
	return Rect2(size.x - 680, 20, 160, 60)


func _track_rect() -> Rect2:
	return Rect2(size.x - 885, 20, 190, 60)


func _draw() -> void:
	_pill(_track_rect(), track_name)
	_pill(_camera_rect(), camera_name)
	_pill(_style_rect(), style_name)
	_pill(_mode_rect(), ["TOUCH", "TILT", "PAD"][mode])
	_pill(_reset_rect(), "RESET")
	if mode == Mode.PAD:
		return
	_button(_drift_center(), 105, "DRIFT", Color(1.0, 0.55, 0.1), not _drift_fingers.is_empty())
	_button(_brake_center(), 62, "BRAKE", Color(0.95, 0.2, 0.3), not _brake_fingers.is_empty())
	if mode == Mode.TOUCH:
		var home := _steer_origin if _steer_finger != -1 else Vector2(210, size.y - 160)
		var knob := home
		if _steer_finger != -1:
			knob.x = clampf(_steer_pos.x, home.x - STEER_RANGE, home.x + STEER_RANGE)
		draw_line(home - Vector2(STEER_RANGE, 0), home + Vector2(STEER_RANGE, 0), Color(1, 1, 1, 0.25), 14, true)
		draw_circle(knob, 48, Color(1, 1, 1, 0.45))


func _button(at: Vector2, radius: float, label: String, color: Color, down: bool) -> void:
	draw_circle(at, radius, Color(color, 0.8 if down else 0.4))
	draw_arc(at, radius, 0, TAU, 48, Color(1, 1, 1, 0.7), 4, true)
	var font := get_theme_default_font()
	var fs := int(radius * 0.36)
	draw_string(font, at + Vector2(-radius, fs * 0.35), label, HORIZONTAL_ALIGNMENT_CENTER, radius * 2, fs)


func _pill(rect: Rect2, label: String) -> void:
	draw_rect(rect, Color(0.05, 0.03, 0.15, 0.55))
	draw_rect(rect, Color(1, 1, 1, 0.5), false, 2)
	draw_string(get_theme_default_font(), rect.position + Vector2(0, 39), label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 24)
