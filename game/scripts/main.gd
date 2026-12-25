extends Node3D
## Time trial: pick a track and drive laps.

const SAVE := "user://records.cfg"
const SETTINGS := "user://settings.cfg"
const START_BACK := 12.0

enum View { STANDARD, FAR, COCKPIT, BUMPER }
const VIEW_NAMES: Array[String] = ["STANDARD", "FAR", "COCKPIT", "BUMPER"]
const STYLE_NAMES: Array[String] = ["POLISHED", "INK", "POP"]
const BASE_FOV := 62.0
const TRACKS: Array[String] = ["las_vegas", "test_loop"]
const TRACK_NAMES: Array[String] = ["LAS VEGAS", "TEST LOOP"]

static var track_index := -1  ## survives reloading the scene; tools can set it first

var track: Track
var kart := KartSim.new()
var pickups: Pickups
var controls := Controls.new()
var bot: AutoDriver   ## set by tools to drive without a player
var countdown := 3.0
var best := 0.0

var _view := KartView.new()
var _pickup_view: PickupView
var _map := MiniMap.new()
var _bank := 0      ## coins saved for upgrades, from every run
var _banked := 0    ## how many of this run's coins are already in the bank
var _camera := Camera3D.new()
var _camera_yaw := 0.0
var _hud: Dictionary[String, Label] = {}
var _seen_lap := 0
var _style_quad := MeshInstance3D.new()
var view := View.STANDARD
var style := 1


func _ready() -> void:
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	if track_index < 0:
		track_index = clampi(saved.get_value("video", "track", 0), 0, TRACKS.size() - 1)
	track = Track.load_file("res://tracks/%s.json" % TRACKS[track_index])
	var night := not track.city.is_empty()
	if night:
		_build_night()
	else:
		_build_light()
	var world := CityView.new() if night else TrackView.new()
	add_child(world)
	world.build(track)
	pickups = Pickups.new(track)
	_pickup_view = PickupView.new()
	add_child(_pickup_view)
	_pickup_view.build(pickups, night)
	add_child(_view)
	_view.set_night(night)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.far = 900
	_camera.near = 0.06
	add_child(_camera)
	_build_style()
	_build_hud()
	controls.reset_pressed.connect(restart)
	controls.camera_pressed.connect(func() -> void: set_view((view + 1) % VIEW_NAMES.size() as View))
	controls.map_pressed.connect(func() -> void:
		_map.whole = not _map.whole
		_save_setting("whole_map", int(_map.whole)))
	_map.whole = bool(saved.get_value("video", "whole_map", 0))
	controls.track_name = TRACK_NAMES[track_index]
	controls.track_pressed.connect(next_track)
	controls.style_pressed.connect(func() -> void: set_style((style + 1) % STYLE_NAMES.size()))
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	set_view(settings.get_value("video", "camera", View.STANDARD))
	set_style(settings.get_value("video", "style", 1))
	var config := ConfigFile.new()
	if config.load(SAVE) == OK:
		best = config.get_value("best_lap", track.name, 0.0)
		_bank = config.get_value("coins", "bank", 0)
	restart()


## Adds newly collected coins to the bank. Called often, so quitting mid-lap never loses coins.
func _save_coins() -> void:
	var fresh := kart.collected - _banked
	if bot or fresh <= 0:
		return
	_banked = kart.collected
	_bank += fresh
	var config := ConfigFile.new()
	config.load(SAVE)
	config.set_value("coins", "bank", _bank)
	config.save(SAVE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_save_coins()


func restart() -> void:
	_save_coins()
	_banked = 0
	kart = KartSim.new()
	kart.place(track, track.length - START_BACK)
	# The start is just behind the line, so lap 1 begins when the kart crosses it.
	kart.progress = -START_BACK
	pickups = Pickups.new(track)
	_pickup_view.pickups = pickups
	_pickup_view.refresh()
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
	pickups.step(kart, dt)
	_view.show_kart(kart, dt)
	_pickup_view.show_step(kart, dt)
	if kart.lap > _seen_lap:
		_seen_lap = kart.lap
		_save_coins()
		if not bot and (best == 0.0 or kart.last_lap < best):
			best = kart.last_lap
			var config := ConfigFile.new()
			config.load(SAVE)
			config.set_value("best_lap", track.name, best)
			config.save(SAVE)


func _process(dt: float) -> void:
	var pace := clampf(kart.speed / kart.top_speed, 0, 1)
	var boosting := kart.boost_time > 0
	var fov := BASE_FOV + 8.0 * pace + (24.0 if boosting else 0.0)
	_camera.fov = lerpf(_camera.fov, fov, 1.0 - exp(-(7.0 if boosting else 2.5) * dt))
	_camera_yaw = lerp_angle(_camera_yaw, kart.travel, 1.0 - exp(-5.5 * dt))
	if view == View.COCKPIT or view == View.BUMPER:
		_camera.global_transform = _view.eye(view == View.COCKPIT)
	else:
		# Dolly zoom: as the lens widens, move in so the kart stays the same size while the world stretches.
		var zoom := tan(deg_to_rad(BASE_FOV) / 2) / tan(deg_to_rad(_camera.fov) / 2)
		var reach := (10.5 if view == View.FAR else 6.6) * zoom
		var height := 1.0 + (3.8 if view == View.FAR else 2.1) * zoom
		var at := _view.get_global_transform_interpolated().origin
		var back := Vector3(sin(_camera_yaw), 0, cos(_camera_yaw))
		_camera.position = at + back * reach + Vector3.UP * height
		_camera.look_at(at - back * 5.0 + Vector3.UP)
	_update_hud()


func next_track() -> void:
	_save_coins()
	track_index = (track_index + 1) % TRACKS.size()
	_save_setting("track", track_index)
	get_tree().reload_current_scene()


func set_view(value: View) -> void:
	view = value
	_view.set_view(view == View.COCKPIT, view == View.COCKPIT or view == View.BUMPER)
	controls.camera_name = VIEW_NAMES[view]
	controls.queue_redraw()
	_save_setting("camera", view)


func set_style(value: int) -> void:
	style = value
	_style_quad.visible = style > 0
	var m: ShaderMaterial = _style_quad.material_override
	m.set_shader_parameter("bands", 4.0 if style == 2 else 6.0)
	m.set_shader_parameter("saturation", 1.5 if style == 2 else 1.25)
	m.set_shader_parameter("line_width", 2.4 if style == 2 else 1.5)
	m.set_shader_parameter("pop", 1.0 if style == 2 else 0.0)
	controls.style_name = STYLE_NAMES[style]
	controls.queue_redraw()
	_save_setting("style", style)


func _save_setting(key: String, value: int) -> void:
	if bot:
		return
	var settings := ConfigFile.new()
	settings.load(SETTINGS)
	settings.set_value("video", key, value)
	settings.save(SETTINGS)


func _build_style() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.flip_faces = true
	_style_quad.mesh = quad
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/style.gdshader")
	# Drawn before sparks and flames, which would otherwise be painted over.
	m.render_priority = -128
	_style_quad.material_override = m
	_style_quad.extra_cull_margin = 16384
	_style_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_style_quad.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.add_child(_style_quad)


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


func _build_night() -> void:
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-55, 35, 0)
	moon.light_color = Color(0.62, 0.68, 1.0)
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 50
	add_child(moon)
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.015, 0.012, 0.07)
	sky_material.sky_horizon_color = Color(0.42, 0.13, 0.38)
	sky_material.ground_horizon_color = Color(0.3, 0.1, 0.3)
	sky_material.ground_bottom_color = Color(0.03, 0.02, 0.08)
	sky_material.sky_curve = 0.09
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.42, 0.75)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.2, 0.07, 0.24)
	env.fog_density = 0.0012
	env.fog_sky_affect = 0.0
	var node := WorldEnvironment.new()
	node.environment = env
	add_child(node)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(controls)
	_label(layer, "lap", 34, Control.PRESET_TOP_LEFT, Vector2(60, 16))
	_label(layer, "times", 24, Control.PRESET_TOP_LEFT, Vector2(60, 62))
	_label(layer, "coins", 40, Control.PRESET_TOP_LEFT, Vector2(112, 172))
	var icon := CoinIcon.new()
	icon.position = Vector2(82, 200)
	layer.add_child(icon)
	_label(layer, "bank", 24, Control.PRESET_TOP_LEFT, Vector2(60, 226))
	layer.add_child(_map)
	_map.setup(track)
	_map.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_map.offset_left = -MiniMap.RADIUS * 2 - 44
	_map.offset_right = -44
	_map.offset_top = 94
	_map.offset_bottom = 94 + MiniMap.RADIUS * 2
	controls.mini_map = _map
	_label(layer, "speed", 54, Control.PRESET_CENTER_BOTTOM, Vector2(-100, -90))
	_label(layer, "count", 150, Control.PRESET_CENTER, Vector2(-200, -200))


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
	_hud["coins"].text = "%d/%d" % [kart.coins, KartSim.MAX_COINS]
	_hud["bank"].text = "Bank %d" % (_bank + kart.collected - _banked)
	_map.follow(kart)
	_hud["coins"].modulate = Color(1.0, 0.85, 0.3) if kart.coins == KartSim.MAX_COINS else Color.WHITE
	_hud["speed"].text = "%d mph" % roundi(absf(kart.speed) * 2.237)
	_hud["count"].text = str(ceili(countdown)) if countdown > 0 else ("GO!" if kart.lap == 0 and kart.lap_time < 0.8 else "")


static func clock(seconds: float) -> String:
	if seconds <= 0.0:
		return "--"
	return "%d:%05.2f" % [int(seconds) / 60, fmod(seconds, 60)]
