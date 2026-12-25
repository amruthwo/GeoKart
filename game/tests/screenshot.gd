extends SceneTree
## godot --path game -s res://tests/screenshot.gd -- <folder>
## The bot drives while screenshots are saved, to check the look without a phone.

const SHOTS: Array[int] = [420, 640, 700, 1060, 1180, 1420]


func _initialize() -> void:
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	current_scene.bot = AutoDriver.new()
	var start := Engine.get_physics_frames()
	for shot in SHOTS:
		while Engine.get_physics_frames() - start < shot:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/shot_%d.png" % [folder, shot])
	print("fps ", Engine.get_frames_per_second(), " draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
