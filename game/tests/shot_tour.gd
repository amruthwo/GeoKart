extends SceneTree
## godot --path game -s res://tests/shot_tour.gd -- <folder> <track index> [style] [lap fractions...]
## Saves a screenshot at eight places around a lap, or at the given fractions.


func _initialize() -> void:
	var which := OS.get_cmdline_user_args()[1]
	if which.begins_with("c"):   # c0 is the newest of the saved custom tracks
		load("res://scripts/main.gd").custom_id = TrackShelf.all()[int(which.substr(1))]["id"]
	else:
		load("res://scripts/main.gd").track_index = int(which)
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var began := Time.get_ticks_msec()
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	while Curtain.up:
		await process_frame
	print("loaded in ", Time.get_ticks_msec() - began, " ms")
	var main := current_scene
	main.bot = AutoDriver.new()
	main.set_view(0)
	main.set_style(int(args[2]) if args.size() > 2 else 1)
	main.countdown = 0.0
	var stops: Array[float] = []
	for i in range(3, args.size()):
		stops.append(float(args[i]))
	if stops.is_empty():
		for i in 8:
			stops.append((i + 0.12) / 8.0)
	for i in stops.size():
		main.kart.place(main.track, main.track.length * stops[i])
		main.kart.speed = 30.0
		main._camera_yaw = main.kart.yaw
		for t in 45:
			await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/tour_%d.png" % [args[0], i])
	print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " fps ", Engine.get_frames_per_second())
	quit()
