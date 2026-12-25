extends SceneTree
## godot --path game -s res://tests/shot_drift.gd -- <folder>
## Poses the kart at each drift level, left and right, plus the release.

const POSES: Array = [[0.3, 1], [1.2, 1], [2.6, -1], [4.2, 1], [4.2, -1]]


func _initialize() -> void:
	load("res://scripts/main.gd").track_index = 0
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	while Curtain.up:
		await process_frame
	var main := current_scene
	main.bot = AutoDriver.new()
	main.set_view(0)
	main.set_style(1)
	main.set_physics_process(false)
	main.countdown = 0.0
	var kart: KartSim = main.kart
	kart.place(main.track, 30.0)
	kart.speed = 28.0
	for i in POSES.size():
		kart.drift_time = POSES[i][0]
		kart.drift_dir = POSES[i][1]
		kart.steer = POSES[i][1] * 0.6
		await _settle(main, 50)
		_save("%s/drift_%d.png" % [folder, i])
	kart.drift_dir = 0
	kart.boost_time = 1.5
	await _settle(main, 9)
	_save("%s/drift_5.png" % folder)
	quit()


func _settle(main: Node, ticks: int) -> void:
	for t in ticks:
		main._view.show_kart(main.kart, 1.0 / 60)
		await physics_frame
	await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	root.get_texture().get_image().save_png(path)
