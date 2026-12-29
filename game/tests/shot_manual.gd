extends SceneTree
## Makes the pictures in the README.
## godot --path game --resolution 1280x720 -s res://tests/shot_manual.gd -- race <file.png> <track> <look> <weather> <share of the lap> [shots]
## godot --path game -s res://tests/shot_manual.gd -- cards <folder>
## godot --path game --resolution 1280x720 -s res://tests/shot_manual.gd -- maps <folder>
## godot --path game --resolution 1280x720 -s res://tests/shot_manual.gd -- ghosts <folder>   (with an XDG_DATA_HOME of its own)
## Add --fixed-fps 30 --write-movie <file.png> before -s, and "film" with a number of seconds after the share, for a clip.

const HEADS := [["story", "THE STORY SO FAR", Color(0.95, 0.25, 0.4)], ["start", "PRESS START", Color(0.12, 0.66, 0.38)], ["controls", "KNOW YOUR CONTROLS", Color(0.1, 0.52, 0.86)], ["garage", "THE GARAGE", Color(0.96, 0.52, 0.1)], ["items", "THINGS TO THROW", Color(0.7, 0.2, 0.8)], ["tour", "THE WORLD TOUR", Color(0.1, 0.6, 0.65)], ["ghosts", "RACE A GHOST", Color(0.25, 0.45, 0.85)], ["weather", "TODAY'S FORECAST", Color(0.3, 0.38, 0.75)], ["maps", "BUILD YOUR OWN TRACK", Color(0.35, 0.6, 0.15)], ["friends", "BRING A FRIEND", Color(0.85, 0.3, 0.55)], ["tips", "SECRET TIPS", Color(0.85, 0.42, 0.12)], ["notes", "DEVELOPER NOTES", Color(0.35, 0.32, 0.55)], ["credits", "CREDITS", Color(0.35, 0.32, 0.55)]]

var _args: PackedStringArray


func _initialize() -> void:
	_args = OS.get_cmdline_user_args()
	Callable(self, "_" + _args[0]).call_deferred()


func save(view: Viewport, path: String) -> void:
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)


func _race() -> void:
	var c := ConfigFile.new()
	c.set_value("race", "weather", int(_args[4]))
	c.set_value("race", "level", 2)
	c.save("user://settings.cfg")
	var main: GDScript = load("res://scripts/main.gd")
	main.track_index = main.TRACKS.find(_args[2])
	change_scene_to_file("res://main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready() or Curtain.up:
		await process_frame
	var m := current_scene
	m.solo = false
	m.car = main.track_index % Garage.CARS.size()
	m.bot = AutoDriver.new()
	m.restart()
	m.controls.visible = _args.size() > 7 and _args[7] == "touch"
	if not m.controls.visible:
		m.controls.process_mode = Node.PROCESS_MODE_DISABLED
	# Hurry to the right place, in steps as short as ever: long ones upset the cars' springs.
	Engine.physics_ticks_per_second = 1200
	Engine.max_physics_steps_per_frame = 40
	Engine.time_scale = 20.0
	while m.kart.progress < m.track.length * float(_args[5]):
		await process_frame
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	m._card.hide()
	# Gather everyone around, so there's a race to see.
	var spots := [9.0, 15.0, 22.0, 30.0, -7.0, -13.0, 40.0]
	for i in 7:
		var k: KartSim = m.race.karts[i + 1]
		k.place(m.track, m.kart.hit.dist + spots[i], [-3.5, 3.0, -0.5, 3.5, 3.0, -3.0, 0.0][i])
		k.progress = m.kart.progress + spots[i]
		k.lap = m.kart.lap
		k.speed = m.kart.speed * 1.04
	if _args.size() > 6 and _args[6] == "film":
		print("FILM FROM ", Engine.get_frames_drawn())
		for i in int(float(_args[7]) * 30.0):
			await process_frame
		quit()
		return
	for i in (int(_args[6]) if _args.size() > 6 else 1):
		for k in 40:
			await physics_frame
		await save(root, _args[1].replace(".png", "_%d.png" % i))
	quit()


## A lap of Monaco with two ghosts, the page after it, and a ghost card that works.
func _ghosts() -> void:
	var track := Track.load_file("res://tracks/monaco.json")
	var laps: Array[Ghost] = []
	for i in 2:
		var kart := KartSim.new()
		kart.place(track, track.grid_at(9.0), 2.7 if i else -2.7)
		kart.progress = -9.0
		var bot := AutoDriver.new()
		var g := Ghost.new()
		var steps := 0
		while kart.lap < 1:
			g.note(kart)
			kart.step(bot.drive(kart, track), track, 1.0 / 60.0)
			steps += 1
		g.spots.append(kart.pos)
		g.yaws.append(kart.yaw)
		g.track = "monaco"
		g.length = roundi(track.lap_length)
		g.time = steps / 60.0
		g.name = "INK"
		g.car = [4, 10][i]
		g.look = {"paint": 0, "rims": 0, "graphic": 0}
		laps.append(g)
	Records.keep("monaco", 0, laps[0].time, laps[0])
	Records._write(Records.path("monaco", 0, true), laps[1])
	(await GhostCard.make(self, "monaco", 0)).save_png(_args[1] + "/ghost_card.png")
	var main: GDScript = load("res://scripts/main.gd")
	main.track_index = main.TRACKS.find("monaco")
	main.trial = true
	change_scene_to_file("res://main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready() or Curtain.up:
		await process_frame
	var m := current_scene
	m._menu.go_pressed.emit()
	m.controls.visible = false
	m.controls.process_mode = Node.PROCESS_MODE_DISABLED
	m.countdown = 0.01
	await physics_frame
	await physics_frame
	# Into the lap, a little behind both ghosts, which are on either side.
	var from := float(_args[2]) if _args.size() > 2 else 6.0
	for i in 2:
		var g: Ghost = m._ghosts[i].ghost
		g.spots = laps[i].spots.slice([1, 2][i])
		g.yaws = laps[i].yaws.slice([1, 2][i])
		for k in g.spots.size():
			g.spots[k] += track.right_at(track.locate(g.spots[k]).dist) * [2.6, -2.2][i]
	var hit := track.locate(laps[0].at(from)[0])
	m.kart.place(m.track, hit.dist, hit.lateral)
	m.kart.progress = hit.dist - track.start
	m.kart.speed = 24.0
	m.kart.lap_time = from
	m.race.time = from
	for i in 12:
		await physics_frame
	m._card.scale = Vector2.ZERO   # it shows itself again
	m.controls.hide()
	await process_frame
	await save(root, _args[1] + "/ghost_race.png")
	m.kart.lap_time = laps[0].time - 1.35
	m.race.time = m.kart.lap_time
	m.kart.progress = m.track.lap_length - 0.01
	while m.phase != m.Phase.DONE:
		await physics_frame
	for i in 20:
		await process_frame
	await save(root, _args[1] + "/ghost_done.png")
	quit()


class Card extends Control:
	var paint: Callable
	func _draw() -> void:
		paint.call(self)


## Draws something on a see-through picture of its own.
func _card(size: Vector2i, path: String, paint: Callable) -> void:
	var view := SubViewport.new()
	view.size = size
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var card := Card.new()
	card.size = size
	card.paint = paint
	view.add_child(card)
	await process_frame
	await process_frame
	await save(view, path)
	view.queue_free()


func _cards() -> void:
	var folder := _args[1]
	for head: Array in HEADS:
		await _card(Vector2i(1200, 110), "%s/head_%s.png" % [folder, head[0]], func(ci: Control) -> void:
			Ink.plate(ci, Rect2(30, 14, 1140, 74), head[2], 26.0)
			for i in 9:
				for k in 2:
					ci.draw_colored_polygon(PackedVector2Array([Vector2(1000 + i * 18 - k * 8, 26 + k * 25), Vector2(1009 + i * 18 - k * 8, 26 + k * 25), Vector2(1001 + i * 18 - k * 8, 51 + k * 25), Vector2(992 + i * 18 - k * 8, 51 + k * 25)]), Color.WHITE if (i + k) % 2 else Ink.DARK)
			ci.draw_set_transform(Vector2(80, 73), 0.0)
			ci.draw_string_outline(Ink.FONT, Vector2.ZERO, head[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 62, 16, Ink.DARK)
			ci.draw_string(Ink.FONT, Vector2.ZERO, head[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 62, Color.WHITE))
	for kind in range(1, 10):
		await _card(Vector2i(160, 160), "%s/item_%d.png" % [folder, kind], func(ci: Control) -> void:
			Ink.badge(ci, 8, Vector2(80, 78), 68, Color(0.27, 0.18, 0.55))
			ItemArt.icon(ci, kind, Vector2(80, 78), 46))
	for i in Garage.CARS.size():
		await _car(i, "%s/car_%s.png" % [folder, Garage.CARS[i]["body"]])
	await _tour_poster("%s/tour.png" % folder)
	quit()


func _car(i: int, path: String) -> void:
	var car: Dictionary = Garage.CARS[i]
	var view := SubViewport.new()
	view.size = Vector2i(560, 300)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.8, 0.84, 1.0)
	air.environment.ambient_light_energy = 0.75
	view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	view.add_child(sun)
	var model: Node3D = (load("res://cars/%s.glb" % car["body"]) as PackedScene).instantiate()
	view.add_child(model)
	var body := model.find_child("Body", true, false) as MeshInstance3D
	for k in body.mesh.get_surface_count():
		var m := body.mesh.surface_get_material(k)
		if m.resource_name == "Paint":
			var coat := m.duplicate() as StandardMaterial3D
			coat.albedo_color = car["color"]
			body.set_surface_override_material(k, coat)
	for hidden: String in ["Cockpit", "SteeringWheel"]:
		model.find_child(hidden, true, false).visible = false
	model.rotation.y = PI - 0.62
	var eye := Camera3D.new()
	eye.fov = 20
	view.add_child(eye)
	eye.look_at_from_position(Vector3(0, 2.3, 9.0), Vector3(0, 0.72, 0))
	await process_frame
	await _card(Vector2i(560, 480), path, func(ci: Control) -> void:
		var tint: Color = (car["color"] as Color).lerp(Color(0.13, 0.08, 0.32), 0.62)
		Ink.plate(ci, Rect2(18, 14, 520, 444), tint, 14.0)
		ci.draw_circle(Vector2(280, 205), 122, Color(1, 1, 1, 0.09))
		ci.draw_texture(view.get_texture(), Vector2(0, 62))
		ci.draw_string_outline(Ink.FONT, Vector2(20, 72), car["name"], HORIZONTAL_ALIGNMENT_CENTER, 520, 54, 14, Ink.DARK)
		ci.draw_string(Ink.FONT, Vector2(20, 72), car["name"], HORIZONTAL_ALIGNMENT_CENTER, 520, 54, Color(1.0, 0.83, 0.25))
		for k in 4:
			var at := Vector2(52 + (k % 2) * 246, 372 + (k / 2) * 42)
			ci.draw_string(Ink.FONT, at + Vector2(0, 20), ["SPEED", "ZIP", "TURN", "HEFT"][k], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
			for n in 5:
				var full := clampf(float(car["stats"][k]) - n, 0.0, 1.0)
				var box := Rect2(at + Vector2(78 + n * 28, 0), Vector2(23, 20))
				ci.draw_rect(box, Color(0, 0, 0, 0.45))
				ci.draw_rect(Rect2(box.position, Vector2(23 * full, 20)), [Color(1.0, 0.35, 0.45), Color(1.0, 0.78, 0.2), Color(0.3, 0.85, 0.5), Color(0.4, 0.7, 1.0)][k]))
	view.queue_free()


func _tour_poster(path: String) -> void:
	var photos := {}
	for cup: Dictionary in Cups.LIST:
		for t: Array in cup["tracks"]:
			photos[t[0]] = Cups.picture(t[0])
	await _card(Vector2i(1600, 1640), path, func(ci: Control) -> void:
		for i in 10:
			var cup: Dictionary = Cups.LIST[i]
			var at := Vector2(20 + (i % 2) * 790, 16 + (i / 2) * 324)
			Ink.plate(ci, Rect2(at, Vector2(764, 296)), (cup["color"] as Color).darkened(0.25), 10.0)
			ci.draw_string_outline(Ink.FONT, at + Vector2(34, 54), "%s CUP" % cup["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 12, Ink.DARK)
			ci.draw_string(Ink.FONT, at + Vector2(34, 54), "%s CUP" % cup["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color(1.0, 0.83, 0.25))
			for k in 4:
				var t: Array = cup["tracks"][k]
				var box := Rect2(at + Vector2(28 + k * 178, 74), Vector2(168, 150))
				ci.draw_rect(box.grow(4), Ink.DARK)
				var photo: Texture2D = photos[t[0]]
				var full := photo.get_size()
				var wide := full.y * box.size.x / box.size.y
				ci.draw_texture_rect_region(photo, box, Rect2((full.x - wide) / 2.0, 0, wide, full.y))
				var words := str(t[1])
				var letters := 25
				while Ink.FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > 172:
					letters -= 1
				ci.draw_string(Ink.FONT, Vector2(box.position.x - 4, at.y + 254), words, HORIZONTAL_ALIGNMENT_CENTER, 176, letters, Color.WHITE)
				ci.draw_string(Ink.FONT, Vector2(box.position.x - 4, at.y + 278), str(t[3]), HORIZONTAL_ALIGNMENT_CENTER, 176, 17, Color(1, 1, 1, 0.75)))


## Finds a place, marks a route, builds it and lines up on it.
func _maps() -> void:
	var folder := _args[1]
	var maker := MapMaker.new()
	root.add_child(maker)
	for i in 3:
		await process_frame
	var go := func(lat: float, lon: float, zoom: float) -> void:
		maker.canvas.go((lon + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(lat))) / PI) / 2.0, zoom)
	var until := func(ready: Callable) -> void:
		var end := Time.get_ticks_msec() + 40000
		while not ready.call() and Time.get_ticks_msec() < end:
			await process_frame
	go.call(41.3640, 2.1580, 15.0)   # Montjuic, Barcelona
	await until.call(func() -> bool: return maker.store._asked.is_empty() and maker.store._template != "")
	for i in 10:
		await process_frame
	await save(root, folder + "/maps_find.png")
	for at: Vector2 in [Vector2(41.3702, 2.1510), Vector2(41.3631, 2.1660)]:
		maker._tap((at.y + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(at.x))) / PI) / 2.0)
	await until.call(func() -> bool: return not maker._route.is_empty() and maker.store._asked.is_empty())
	go.call(41.3665, 2.1590, 15.0)
	await until.call(func() -> bool: return maker.store._asked.is_empty())
	for i in 10:
		await process_frame
	await save(root, folder + "/maps_route.png")
	maker.build()
	await until.call(func() -> bool: return maker._card != null)
	for i in 10:
		await process_frame
	await save(root, folder + "/maps_card.png")
	quit()
