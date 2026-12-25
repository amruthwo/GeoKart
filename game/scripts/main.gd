extends Node3D
## Phase 1: drive laps of the test track.

const SAVE := "user://records.cfg"
const START_BACK := 12.0

var track: Track
var kart := KartSim.new()
var controls := Controls.new()
var bot: AutoDriver   ## set by tools to drive without a player
var countdown := 3.0
var best := 0.0

var _view := KartView.new()
var _camera := Camera3D.new()
var _camera_yaw := 0.0
var _hud: Dictionary[String, Label] = {}
var _charge: ProgressBar
var _seen_lap := 0


func _ready() -> void:
	track = Track.load_file("res://tracks/test_loop.json")
	_build_light()
	var world := TrackView.new()
	add_child(world)
	world.build(track)
	add_child(_view)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 900
	add_child(_camera)
	_build_hud()
	controls.reset_pressed.connect(restart)
	var config := ConfigFile.new()
	if config.load(SAVE) == OK:
		best = config.get_value("best_lap", track.name, 0.0)
	restart()


func restart() -> void:
	kart = KartSim.new()
	kart.place(track, track.length - START_BACK)
	# The start is just behind the line, so lap 1 begins when the kart crosses it.
	kart.progress = -START_BACK
	countdown = 3.0
	_seen_lap = 0
	_view.show_kart(kart, 1.0)
	_view.reset_physics_interpolation()
	_camera_yaw = kart.yaw


func _physics_process(dt: float) -> void:
	if countdown > 0.0:
		countdown -= dt
		return
	kart.step(bot.drive(kart, track) if bot else controls.read(), track, dt)
	_view.show_kart(kart, dt)
	if kart.lap > _seen_lap:
		_seen_lap = kart.lap
		if not bot and (best == 0.0 or kart.last_lap < best):
			best = kart.last_lap
			var config := ConfigFile.new()
			config.load(SAVE)
			config.set_value("best_lap", track.name, best)
			config.save(SAVE)


func _process(dt: float) -> void:
	var at := _view.get_global_transform_interpolated().origin
	_camera_yaw = lerp_angle(_camera_yaw, kart.travel, 1.0 - exp(-5.5 * dt))
	var back := Vector3(sin(_camera_yaw), 0, cos(_camera_yaw))
	_camera.position = at + back * 6.6 + Vector3.UP * 3.1
	_camera.look_at(at - back * 5.0 + Vector3.UP * 1.0)
	var fov := 62.0 + 10.0 * clampf(kart.speed / kart.top_speed, 0, 1) + (12.0 if kart.boost_time > 0 else 0.0)
	_camera.fov = lerpf(_camera.fov, fov, 1.0 - exp(-5.0 * dt))
	_update_hud()


func _build_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -48, 0)
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70
	add_child(sun)
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.13, 0.3, 0.68)
	sky_material.sky_horizon_color = Color(1.0, 0.72, 0.5)
	sky_material.ground_horizon_color = Color(0.85, 0.62, 0.48)
	sky_material.ground_bottom_color = Color(0.2, 0.22, 0.2)
	sky_material.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.95, 0.72, 0.55)
	env.fog_density = 0.0016
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(controls)
	_label(layer, "lap", 34, Control.PRESET_TOP_LEFT, Vector2(60, 16))
	_label(layer, "times", 24, Control.PRESET_TOP_LEFT, Vector2(60, 62))
	_label(layer, "speed", 54, Control.PRESET_CENTER_BOTTOM, Vector2(-100, -90))
	_label(layer, "count", 150, Control.PRESET_CENTER, Vector2(-200, -200))
	_charge = ProgressBar.new()
	_charge.show_percentage = false
	_charge.max_value = KartSim.TIER_TIMES[-1]
	_charge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_charge.offset_left = -110
	_charge.offset_right = 110
	_charge.offset_top = -112
	_charge.offset_bottom = -98
	layer.add_child(_charge)


func _label(parent: Node, key: String, font_size: int, preset: Control.LayoutPreset, offset: Vector2) -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.15))
	label.set_anchors_preset(preset)
	label.offset_left = offset.x
	label.offset_top = offset.y
	if preset != Control.PRESET_TOP_LEFT:
		label.offset_right = -offset.x
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	_hud[key] = label


func _update_hud() -> void:
	_hud["lap"].text = "LAP %d" % (kart.lap + 1)
	_hud["times"].text = "%s\nLast %s\nBest %s" % [clock(kart.lap_time), clock(kart.last_lap), clock(best)]
	_hud["speed"].text = "%d mph" % roundi(absf(kart.speed) * 2.237)
	_hud["count"].text = str(ceili(countdown)) if countdown > 0 else ("GO!" if kart.lap == 0 and kart.lap_time < 0.8 else "")
	_charge.visible = kart.drift_dir != 0
	_charge.value = kart.drift_time
	_charge.modulate = KartView.TIER_COLORS[kart.drift_tier()]


static func clock(seconds: float) -> String:
	if seconds <= 0.0:
		return "--"
	return "%d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60)]
