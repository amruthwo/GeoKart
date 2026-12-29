class_name Showroom
extends SubViewportContainer
## A turntable for looking a car over. Drag to spin and tilt, pinch or scroll to zoom.

const NEAR := 2.6
const FAR := 11.0

var _view := SubViewport.new()
var _eye := Camera3D.new()
var _table := Node3D.new()
var _model: Node3D
var _car := -1
var _yaw := 2.55
var _tilt := 0.24
var _reach := 8.3
var _spin := 0.35           ## turns by itself until touched
var alone := false          ## the garage's buttons are on the lower screen
var _touches := {}
var _ink := MeshInstance3D.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	stretch = true
	_view.own_world_3d = true
	# Reading the picture back for the ink look can come out blank on phones when edges are also smoothed.
	_view.msaa_3d = Viewport.MSAA_DISABLED
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	add_child(_view)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.13, 0.08, 0.32)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.72, 0.76, 1.0)
	air.environment.ambient_light_energy = 0.75
	_view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.95, 0.7, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 20
	_view.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.3, -2.4, 0)
	rim.light_color = Color(1.0, 0.4, 0.8)
	rim.light_energy = 0.5
	_view.add_child(rim)
	SetPieces.tube(_table, 2.75, 2.75, 0.2, Vector3(0, -0.1, 0), SetPieces.paint(Color(0.3, 0.2, 0.62)), Vector3.ZERO, 48)
	SetPieces.tube(_table, 2.85, 2.85, 0.1, Vector3(0, -0.16, 0), SetPieces.paint(Color(1.0, 0.78, 0.2), 1.2), Vector3.ZERO, 48)
	for k in 16:
		SetPieces.box(_table, Vector3(0.34, 0.02, 0.34), Vector3(sin(TAU * k / 16) * 2.45, 0.005, cos(TAU * k / 16) * 2.45), SetPieces.paint(Color(0.95, 0.95, 1.0) if k % 2 else Color(0.1, 0.07, 0.2)), Vector3(0, TAU * k / 16, 0))
	SetPieces.tube(_view_floor(), 30, 30, 0.1, Vector3(0, -0.35, 0), SetPieces.paint(Color(0.17, 0.1, 0.4)), Vector3.ZERO, 48)
	_view.add_child(_table)
	_eye.fov = 42
	_view.add_child(_eye)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.flip_faces = true
	_ink.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/style.gdshader")
	m.render_priority = -128
	_ink.material_override = m
	_ink.extra_cull_margin = 16384
	_ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eye.add_child(_ink)


## The same look as the race. Without ink, nothing is read back, so edges can be smoothed.
func set_inked(on: bool) -> void:
	_ink.visible = on
	_view.msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_2X


func _view_floor() -> Node3D:
	var node := Node3D.new()
	_view.add_child(node)
	return node


func show_car(car: int, look: Dictionary) -> void:
	if car != _car:
		_car = car
		if _model:
			_model.queue_free()
		_model = (load("res://cars/%s.glb" % Garage.CARS[car]["body"]) as PackedScene).instantiate()
		for hidden: String in ["Cockpit", "SteeringWheel"]:
			_model.find_child(hidden, true, false).visible = false
		_table.add_child(_model)
	Shop.dress(_model, car, look)


var _rest: Array[float] = [1.0, 1.0]    ## what each trigger reads when nobody touches it
var _last: Array[float] = [0.0, 0.0]
var _still: Array[float] = [0.0, 0.0]   ## seconds it has read the same


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.2:
		_turn(-stick.x * 2.6 * dt, stick.y * 1.4 * dt)
	var zoom := _squeeze(0, JOY_AXIS_TRIGGER_RIGHT, dt) - _squeeze(1, JOY_AXIS_TRIGGER_LEFT, dt)
	if absf(zoom) > 0.1:
		_zoom(1.0 - zoom * dt)
	_yaw += _spin * dt
	# Center the car in the space right of the menu, and step back on squarer screens so it fits.
	var menu := 0.0 if alone else 740.0 / maxf(size.x, 741.0)
	var wide := tan(deg_to_rad(_eye.fov / 2.0)) * size.x / maxf(size.y, 1.0)
	var away := _reach * maxf(0.29 / ((1.0 - menu) * wide), 1.0)
	var from := Vector3(sin(_yaw) * cos(_tilt), sin(_tilt), cos(_yaw) * cos(_tilt)) * away
	var center := Vector3(0, 0.8, 0)
	_eye.position = center + from
	_eye.look_at(center)
	_eye.h_offset = -away * menu * wide
	_eye.position.y = maxf(_eye.position.y, 0.15)


## How far a trigger is pressed. Some gamepads report a half-pressed trigger that nobody touches, so a reading that
## stays the same for a while counts as not pressed.
func _squeeze(which: int, axis: JoyAxis, dt: float) -> float:
	var now := Input.get_joy_axis(0, axis)
	_still[which] = _still[which] + dt if absf(now - _last[which]) < 0.02 else 0.0
	_last[which] = now
	_rest[which] = now if _still[which] > 1.5 else minf(_rest[which], now)
	return now - _rest[which]


func _turn(yaw: float, tilt: float) -> void:
	_spin = 0.0
	_yaw += yaw
	_tilt = clampf(_tilt + tilt, -0.05, 1.4)


func _zoom(by: float) -> void:
	_reach = clampf(_reach * by, NEAR, FAR)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _touches.size() < 2:
		_turn(-event.relative.x * 0.008, event.relative.y * 0.006)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(0.92)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.08)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_touches.clear()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		if _touches.size() == 2:
			var other: Vector2 = _touches.values()[0] if _touches.keys()[1] == event.index else _touches.values()[1]
			var before: float = (_touches[event.index] as Vector2).distance_to(other)
			_zoom(clampf(before / maxf(event.position.distance_to(other), 1.0), 0.8, 1.25))
		_touches[event.index] = event.position
