class_name Controls
extends Control
## Turns touch, tilt, gamepad and keyboard into KartInput, and draws the touch buttons.

signal reset_pressed
signal camera_pressed
signal map_pressed
signal pause_pressed

enum Mode { TOUCH, TILT, PAD }

const STEER_RANGE := 110.0   ## pixels of thumb travel for full lock
const SWIPE := 44.0          ## pixels a thumb must travel up or down to aim
const SWIPE_TIME := 240      ## milliseconds it may take
const AIM_LASTS := 1300      ## milliseconds an aim waits for the item button
const LATE_SWIPE := 450      ## milliseconds after pressing that a swipe still counts
const TILT_FULL := deg_to_rad(24.0)
const TILT_DEAD := deg_to_rad(1.5)

var mode := Mode.TOUCH
var mini_map: MiniMap
var kart: KartSim          ## what the gauge and buttons show
var active := true:        ## off while a menu is open
	set(value):
		active = value
		visible = value
		_let_go()
# Aiming is a swipe on the steering side, and works a little before or after pressing the item.
var _raise := false        ## commands waiting for the next tick
var _fire := false
var _fire_aim := 0
var _aim := 0
var _aim_until := 0
var _late_until := 0
var _aim_shown := 0        ## when the current aim was picked
var _swipe_from := Vector2.ZERO
var _swipe_time := 0
var _item_finger := -1
var _used := false         ## this press used an item, so letting go shouldn't fire the raised one
var _guard_held := false   ## gamepad or keyboard guard button
var _wheel_turn := 0.0
var _dial := 0.0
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


var _pad := 0   ## the controller used last, for handhelds with another one connected


func read() -> KartInput:
	var input := KartInput.new()
	# Not the ui_left and ui_right actions: those include the stick, without its curve.
	var keys := float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))
	if mode == Mode.PAD:
		var pad := _pad
		var pads := Input.get_connected_joypads()
		if not pads.is_empty() and not pads.has(pad):
			pad = pads[0]
		var x := Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)
		input.steer = curve(signf(x) * clampf((absf(x) - 0.12) / 0.83, 0, 1))
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT):
			input.steer = -1.0
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT):
			input.steer = 1.0
		input.throttle = maxf(Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT), float(Input.is_joy_button_pressed(pad, JOY_BUTTON_A)))
		input.brake = float(Input.is_joy_button_pressed(pad, JOY_BUTTON_B) or Input.is_joy_button_pressed(pad, JOY_BUTTON_X))
		input.drift = Input.is_joy_button_pressed(pad, JOY_BUTTON_RIGHT_SHOULDER)
		var y := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		if absf(y) > 0.5:
			_set_aim(1 if y < 0.0 else -1, 350)
		elif Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP) or Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN):
			_set_aim(1 if Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP) else -1, 350)
		_hold_guard(Input.is_joy_button_pressed(pad, JOY_BUTTON_LEFT_SHOULDER) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_LEFT) > 0.4)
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
	if mode != Mode.PAD:
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN):
			_set_aim(1 if Input.is_key_pressed(KEY_UP) else -1, 350)
		_hold_guard(Input.is_key_pressed(KEY_SHIFT))
	input.raise = _raise
	input.fire = _fire
	input.aim = _fire_aim
	_raise = false
	_fire = false
	_fire_aim = 0
	return input


## True when the next press uses an item straight away, even with something else raised.
func _instant() -> bool:
	return kart != null and kart.item != 0 and not Race.GUARDS.has(kart.item)


## Buttons: hold to raise, let go to fire.
func _hold_guard(down: bool) -> void:
	if down and not _guard_held:
		_raise = true
		_used = _instant()
		if _used:
			_fire_aim = aim_now()
	elif _guard_held and not down and not _used:
		_shoot()
	_guard_held = down


func _set_aim(way: int, lasts: int) -> void:
	if aim_now() != way:
		_aim_shown = Time.get_ticks_msec()
		if mode != Mode.PAD:
			Input.vibrate_handheld(25, 0.5)
	_aim = way
	_aim_until = Time.get_ticks_msec() + lasts


func aim_now() -> int:
	return _aim if Time.get_ticks_msec() < _aim_until else 0


func _shoot() -> void:
	_late_until = 0
	_fire = true
	_fire_aim = aim_now()
	_aim_until = 0


## Touch: press to raise, press again to fire. After a swipe, one press does both.
func _press_item() -> void:
	if kart == null:
		return
	if _instant():
		_raise = true
		_fire_aim = aim_now()
		_aim_until = 0
	elif aim_now() != 0 or kart.guard != 0:
		_raise = true
		_shoot()
	else:
		_raise = true
		_late_until = Time.get_ticks_msec() + LATE_SWIPE


func _watch_swipe(at: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var moved := at - _swipe_from
	if absf(moved.y) > SWIPE and absf(moved.y) > absf(moved.x) * 1.1:
		_set_aim(1 if moved.y < 0.0 else -1, AIM_LASTS)
		if now < _late_until:
			_late_until = 0
			_shoot()
	elif now - _swipe_time < SWIPE_TIME:
		return
	_swipe_from = at
	_swipe_time = now


func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_pad = event.device
		_set_mode(Mode.PAD)
		if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK:
			reset_pressed.emit()
		if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y:
			camera_pressed.emit()
		if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
			pause_pressed.emit()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		pause_pressed.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_R, KEY_C]:
		if event.keycode == KEY_R:
			reset_pressed.emit()
		else:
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
		_watch_swipe(_steer_pos)
		# Let the origin follow so changing direction responds right away.
		_steer_origin.x = clampf(_steer_origin.x, _steer_pos.x - STEER_RANGE, _steer_pos.x + STEER_RANGE)
		queue_redraw()


func _press(finger: int, at: Vector2) -> void:
	if at.distance_to(_pause_center()) < 52:
		pause_pressed.emit()
		return
	if mini_map and mini_map.contains(at):
		map_pressed.emit()
		return
	if mode == Mode.PAD:
		_set_mode(_touch_mode)
	if at.distance_to(_item_center()) < 88 and _item_finger == -1:
		_item_finger = finger
		_press_item()
	elif at.distance_to(_brake_center()) < 75:
		_brake_fingers[finger] = true
	elif at.x > size.x * 0.5:
		_drift_fingers[finger] = true
	elif _steer_finger == -1:
		_steer_finger = finger
		_steer_origin = at
		_steer_pos = at
		_swipe_from = at
		_swipe_time = Time.get_ticks_msec()


func _release(finger: int) -> void:
	_drift_fingers.erase(finger)
	_brake_fingers.erase(finger)
	if finger == _item_finger:
		_item_finger = -1
	if finger == _steer_finger:
		_steer_finger = -1


func _let_go() -> void:
	_drift_fingers.clear()
	_brake_fingers.clear()
	_steer_finger = -1
	_item_finger = -1
	_guard_held = false
	_raise = false
	_fire = false
	_aim_until = 0


func _notification(what: int) -> void:
	# Android may never report the finger lifting if the app is interrupted.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_let_go()


func set_tilt(on: bool) -> void:
	_touch_mode = Mode.TILT if on else Mode.TOUCH
	_set_mode(_touch_mode)


func _set_mode(value: Mode) -> void:
	if mode != value:
		mode = value
		_steer_finger = -1
		queue_redraw()


func _drift_center() -> Vector2:
	return Vector2(size.x - 170, size.y - 160)


func _brake_center() -> Vector2:
	return Vector2(size.x - 355, size.y - 95)


## In reach of the thumb on a touch screen, and out of the way in the corner with a gamepad.
func _item_center() -> Vector2:
	return Vector2(size.x - 132, size.y - 142) if mode == Mode.PAD else Vector2(size.x - 385, size.y - 262)


## Where words about the item go, above it and never past the edge.
func item_label() -> Vector2:
	var at := _item_center() + Vector2(0, -110)
	return Vector2(minf(at.x, size.x - 250), at.y)


func _pause_center() -> Vector2:
	return Vector2(size.x - 62, 58)


func _process(dt: float) -> void:
	if not active or kart == null:
		return
	_wheel_turn = lerpf(_wheel_turn, kart.steer * 1.7, 1.0 - exp(-18.0 * dt))
	_dial = lerpf(_dial, Units.speed(absf(kart.speed)), 1.0 - exp(-10.0 * dt))
	queue_redraw()


func _draw() -> void:
	var pause := _pause_center()
	Ink.glass(self, 32, pause, 32)
	for x: float in [-9.0, 9.0]:
		draw_rect(Rect2(pause + Vector2(x - 4.5, -12), Vector2(9, 24)), Color(1, 1, 1, 0.75))
	if kart == null:
		return
	_draw_dial(Vector2(size.x * 0.5, size.y - 26))
	_draw_item(_item_center())
	_draw_pick(_item_center())
	if mode == Mode.PAD:
		return
	_draw_drift(_drift_center())
	var braking := not _brake_fingers.is_empty()
	Ink.glass(self, 8, _brake_center(), 66, braking)
	Ink.text(self, "BRAKE", _brake_center(), 36, Color.WHITE, 8, 0.0, 1.0 if braking else 0.7)
	if mode == Mode.TOUCH:
		_draw_wheel()
	_draw_aim(Vector2(215, size.y - 160) if _steer_finger == -1 or mode == Mode.TILT else _steer_origin)


## Confirms a swipe: a bold arrow by the item button, and a burst where the thumb is.
func _draw_pick(at: Vector2) -> void:
	var way := aim_now()
	if way == 0:
		return
	var age := (Time.get_ticks_msec() - _aim_shown) / 1000.0
	var pop := 1.0 + 0.5 * maxf(1.0 - age * 6.0, 0.0)
	var gold := Color(1.0, 0.82, 0.2)
	_big_arrow(at + Vector2(-134, 50), way, 34.0 * pop, gold)
	Ink.text(self, "AHEAD" if way > 0 else "BEHIND", at + Vector2(-134, 104), int(28 * pop), gold)
	if age < 0.35 and mode != Mode.PAD:
		var thumb := _steer_pos if _steer_finger != -1 else Vector2(215, size.y - 160)
		var share := age / 0.35
		draw_arc(thumb, 60 + 80 * share, 0, TAU, 40, Color(gold, 1.0 - share), 10, true)
		_big_arrow(thumb + Vector2(0, -(70 + 70 * share) * way), way, 44.0, Color(gold, 1.0 - share * 0.6))


func _big_arrow(at: Vector2, way: int, r: float, color: Color) -> void:
	for layer: Array in [[r + 7.0, Color(Ink.DARK, color.a)], [r, color]]:
		var k: float = layer[0]
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -k * way), at + Vector2(k, k * 0.25 * way), at + Vector2(k * 0.42, k * 0.25 * way), at + Vector2(k * 0.42, k * way), at + Vector2(-k * 0.42, k * way), at + Vector2(-k * 0.42, k * 0.25 * way), at + Vector2(-k, k * 0.25 * way)]), layer[1])


func _draw_drift(at: Vector2) -> void:
	var down := not _drift_fingers.is_empty()
	Ink.glass(self, 48, at, 104, down)
	# Two curling skid marks.
	for k in 2:
		draw_arc(at + Vector2(-8 + k * 34, 128), 118, -PI * 0.78, -PI * 0.42, 14, Color(1, 1, 1, 0.22), 9, true)
	Ink.text(self, "DRIFT", at + Vector2(0, -8), 60, Color.WHITE, 10, -0.08, 1.0 if down else 0.7)


func _draw_wheel() -> void:
	var held := _steer_finger != -1
	var home := _steer_origin if held else Vector2(215, size.y - 160)
	var at := home
	if held:
		at.x = clampf(_steer_pos.x, home.x - STEER_RANGE, home.x + STEER_RANGE)
	var clear := 0.8 if held else 0.45
	for side: float in [-1.0, 1.0]:
		var on := clampf(kart.steer * side, 0.0, 1.0)
		for k in 2:
			var tip := home + Vector2(side * (STEER_RANGE + 6 + k * 24), 0)
			var arrow := PackedVector2Array([tip + Vector2(0, -20), tip + Vector2(side * 20, 0), tip + Vector2(0, 20)])
			draw_polyline(arrow, Color(1, 1, 1, 0.25 + 0.65 * on), 7, true)
	draw_circle(at, 64, Color(1, 1, 1, 0.07))
	draw_set_transform(at, _wheel_turn)
	draw_arc(Vector2.ZERO, 64, 0, TAU, 48, Color(Ink.DARK, 0.28), 20, true)
	draw_arc(Vector2.ZERO, 64, 0, TAU, 48, Color(1, 1, 1, clear * 0.75), 13, true)
	# A brighter mark at the top shows how far the wheel is turned.
	draw_arc(Vector2.ZERO, 64, -PI / 2 - 0.18, -PI / 2 + 0.18, 6, Color.WHITE, 13, true)
	for angle: float in [0.12, PI - 0.12, PI / 2]:
		draw_line(Vector2.from_angle(angle) * 19, Vector2.from_angle(angle) * 57, Color(1, 1, 1, clear * 0.75), 11)
	draw_circle(Vector2.ZERO, 18, Color(1, 1, 1, clear * 0.75))
	draw_set_transform(Vector2.ZERO)


## Arrows above and below the wheel. They light up when a swipe has set the aim.
func _draw_aim(at: Vector2) -> void:
	if mode == Mode.TILT:
		Ink.glass(self, 48, at, 84, _steer_finger != -1)
		Ink.text(self, "SWIPE", at, 30, Color.WHITE, 7, 0.0, 0.6)
	for way: int in [1, -1]:
		var on := aim_now() == way
		var tip := at + Vector2(0, -way * (122 if on else 112))
		var arrow := PackedVector2Array([tip + Vector2(-24, way * 18), tip, tip + Vector2(24, way * 18)])
		draw_polyline(arrow, Color(1, 1, 1, 0.95 if on else 0.28), 11 if on else 7, true)


## The big button shows what the next press will use. The other item waits beside it.
func _draw_item(at: Vector2) -> void:
	var now := _instant()
	var up := kart.guard != 0 and not now
	var kind := kart.guard if up else kart.item
	var count := kart.guard_count if up else kart.item_count
	var shuffle := 1 + int(kart.item_wait * 14.0) % 6
	var waiting := kart.item if up else kart.guard if kart.guard != 0 else kart.next_item
	if waiting == 0 and kart.item_wait > 0.0 and kind != 0:
		waiting = shuffle
	var rolling := kind == 0 and kart.item_wait > 0.0
	if rolling:
		kind = shuffle
	var beside := at + Vector2(-112, -34)
	if kart.guard != 0:
		# A pulsing ring means it's raised. That stays up while the other one is used.
		var beat := sin(Time.get_ticks_msec() * 0.012)
		draw_circle(at if up else beside, 92 + 4 * beat if up else 46 + 3 * beat, Color(1, 1, 1, 0.22))
	Ink.glass(self, 32, beside, 36)
	if waiting != 0:
		ItemArt.icon(self, waiting, beside, 23)
	Ink.glass(self, 40, at, 74, _item_finger != -1)
	if kind == 0:
		return
	ItemArt.icon(self, kind, at, 46)
	if rolling:
		return
	if count > 1:
		Ink.text(self, "x%d" % count, at + Vector2(52, -48), 40, Color(1.0, 0.85, 0.2))
	var aim := aim_now()
	var throws: bool = kind == Race.Item.CONE or kind == Race.Item.OIL
	var hint := "TAP TO RAISE"
	if now:
		hint = "PRESS LT TO USE" if mode == Mode.PAD else "TAP TO USE"
	elif mode == Mode.PAD:
		hint = "LET GO TO FIRE" if up else "HOLD LT TO RAISE"
	elif up or aim != 0:
		hint = "TAP TO FIRE"
	if now and aim < 0 and kind in [Race.Item.RC, Race.Item.HOOK]:
		hint = "PRESS LT: BEHIND" if mode == Mode.PAD else "TAP: BEHIND"
	if throws and aim != 0 and (up or mode != Mode.PAD):
		hint = ("LET GO: " if mode == Mode.PAD else "TAP: ") + ("AHEAD" if aim > 0 else "BEHIND")
	Ink.text(self, hint, at + Vector2(0, 90), 24, Color.WHITE, 7, 0.0, 0.95 if up else 0.7)


func _draw_dial(at: Vector2) -> void:
	const TOP := 120.0
	var r := 96.0
	var share := clampf(_dial / TOP, 0.0, 1.0)
	var boosting := kart.boost_time > 0.0
	var disc := PackedVector2Array()
	for layer: Array in [[r + 17, Color(Ink.DARK, 0.92)], [r + 12, Color.WHITE], [r + 8, Color(0.14, 0.09, 0.3)]]:
		disc.clear()
		for i in 33:
			disc.append(at + Vector2.from_angle(PI + PI * i / 32.0) * float(layer[0]))
		disc.append(at + Vector2(layer[0], 22))
		disc.append(at + Vector2(-layer[0], 22))
		draw_colored_polygon(disc, layer[1])
	draw_arc(at, r - 6, PI, TAU, 40, Color(1, 1, 1, 0.14), 15)
	var hot := Color(0.2, 0.85, 1.0).lerp(Color(1.0, 0.75, 0.1), smoothstep(0.25, 0.55, share)).lerp(Color(1.0, 0.15, 0.3), smoothstep(0.55, 0.8, share))
	if share > 0.01:
		draw_arc(at, r - 6, PI, PI + PI * share, 40, hot.lightened(0.3) if boosting else hot, 15)
	for i in 13:
		var dir := Vector2.from_angle(PI + PI * i / 12.0)
		draw_line(at + dir * (r - (24 if i % 3 == 0 else 14)), at + dir * r, Color.WHITE, 3)
	var needle := Vector2.from_angle(PI + PI * share + (randf_range(-0.02, 0.02) if boosting else 0.0))
	var across := needle.orthogonal()
	draw_colored_polygon(PackedVector2Array([at + across * 11, at + needle * (r - 5), at - across * 11]), Ink.DARK)
	draw_colored_polygon(PackedVector2Array([at + across * 6, at + needle * (r - 14), at - across * 6]), Color(1.0, 0.25, 0.3))
	Ink.text(self, str(roundi(_dial)), at + Vector2(-8, -20), 62, Color(1.0, 0.9, 0.35) if boosting else Color.WHITE, 16)
	Ink.text(self, Units.speed_name(), at + Vector2(52, 2), 24)
