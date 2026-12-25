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
	while Curtain.up:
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
	for item in [1, 2, 3, 4, 5, 6, 7, 8, 9]:
		m.race.give(m.kart, item)
		if Race.GUARDS.has(item):
			m.kart.guard = item
			m.kart.guard_count = m.kart.item_count
		m.kart.shield_time = 0.0
		await ticks(24)
		await snap("guard_%d" % item)
	m._change("camera", 0)
	m.race._red_light(m.kart)
	var drone := Race.Chaser.new()
	drone.owner = 0
	drone.dist = m.kart.hit.dist + 7.0
	drone.height = 1.8
	await ticks(2)
	m.set_physics_process(false)
	m.race.chasers.append(drone)
	var toy := Race.Chaser.new()
	toy.kind = Race.Item.RC
	toy.dist = m.kart.hit.dist + 5.0
	toy.lateral = m.kart.hit.lateral + 2.4
	m.race.chasers.append(toy)
	m._race_view._show_chasers()
	await snap("drone")
	m.set_physics_process(true)
	m.race.chasers.clear()
	m.kart.red_time = 2.0
	await ticks(4)
	await snap("red")
	m.race.give(m.kart, 5)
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
