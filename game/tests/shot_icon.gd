extends SceneTree
## godot --path game -s res://tests/shot_icon.gd -- <folder> <car number>...
## Pictures of cars for the app icon: one in the game's ink style, and one with a clear background to cut it out.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1024, 1024)
	var room := Showroom.new()
	root.add_child(room)
	await process_frame
	room._table.get_children().map(func(c: Node) -> void: c.visible = false)
	for c in room._view.get_children():
		if c is Node3D and c != room._table and c != room._eye and not c is Light3D:
			c.visible = false
	room.set_process(false)
	var air: Environment = room._view.get_children().filter(func(c: Node) -> bool: return c is WorldEnvironment)[0].environment
	air.background_color = Color8(24, 13, 52)
	for a in args.slice(1):
		var car := int(a)
		room.show_car(car, {"paint": 0})
		room._model.rotation = Vector3(0, 0, 0)
		# Front wheels turned into the slide.
		for wheel in room._model.find_children("*", "Node3D", true, false):
			if "F" in String(wheel.name) and "heel" in String(wheel.name):
				wheel.rotation.y = 0.45
		var yaw := PI + 0.62
		room._eye.fov = 30
		room._eye.position = Vector3(sin(yaw) * 9.0, 3.1, cos(yaw) * 9.0)
		room._eye.look_at(Vector3(0, 0.72, 0))
		room._eye.rotate_object_local(Vector3.FORWARD, 0.07)
		var ink: Node3D = room._ink
		for plain: bool in [false, true]:
			ink.visible = not plain
			room._view.transparent_bg = plain
			air.background_mode = Environment.BG_CLEAR_COLOR if plain else Environment.BG_COLOR
			for i in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			room._view.get_texture().get_image().save_png("%s/icon_%d_%s.png" % [args[0], car, "cut" if plain else "ink"])
	quit()
