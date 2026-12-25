extends SceneTree
## godot --path game -s res://tests/shot_race.gd -- <folder>
## Screenshots of the menu, a race with every guard raised, thrown items and the results.

var folder := ""


func _initialize() -> void:
	load("res://scripts/main.gd").track_index = 0
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/race_%s.png" % [folder, name])


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	var m := current_scene
	m.solo = false
	m.car = 0
	await ticks(200)
	await snap("menu")
	m.bot = AutoDriver.new()
	m.set_view(0)
	m.set_style(1)
	m.restart()
	await ticks(30)
	await snap("grid")
	await ticks(240)
	for item in [1, 2, 3, 4, 5, 6]:
		m.race.give(m.kart, item)
		m.kart.guard = item
		m.kart.guard_count = m.kart.item_count
		m.kart.shield_time = 0.0
		await ticks(24)
		await snap("guard_%d" % item)
	m._change("camera", 0)
	m.race.give(m.kart, 5)
	m.kart.guard = 5
	m.kart.guard_count = 1
	m.race._fire(m.kart, false)
	m.race.events.append(["use", 0, 5])
	m._race_view._react(["use", 0, 5])
	await ticks(12)
	await snap("honk")
	for i in 3:
		var trap: Race.Trap = m.race._drop(m.kart, 1 + i % 2, 14.0 + i * 5.0)
		trap.lateral = -3.0 + i * 3.0
		trap.owner = 0
	await ticks(3)
	await snap("traps")
	m.kart.finish_time = 100.0
	await ticks(150)
	await snap("results")
	print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " fps ", Engine.get_frames_per_second())
	quit()
