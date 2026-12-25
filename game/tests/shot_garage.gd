extends SceneTree
## godot --path game -s res://tests/shot_garage.gd -- <folder>
## Pictures of each garage page, with coins to spend.

var _n := 0


func _initialize() -> void:
	load("res://scripts/main.gd").track_index = 2
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _snap() -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/garage_%d.png" % [OS.get_cmdline_user_args()[0], _n])
	_n += 1


func _run() -> void:
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	while Curtain.up:
		await process_frame
	var m := current_scene
	Shop.path = "user://shot_records.cfg"
	Shop.bank = 5000
	Shop.owned = {}
	Shop.cars = {}
	m._showroom._spin = 0.0
	m._menu.open(Menu.Page.GARAGE)
	Shop.upgrade(m.car, 0)
	Shop.upgrade(m.car, 0)
	Shop.upgrade(m.car, 1)
	var page := func() -> GaragePage:
		return m._menu.get_children().filter(func(c: Node) -> bool: return c is GaragePage and not c.is_queued_for_deletion())[0]
	page.call()._build()
	await _snap()
	for step: Array in [["paint", 10, 2], ["rims", 5, 5], ["graphic", 7, 0], ["graphic", 1, 9], ["graphic", 5, 4], ["graphic", 6, 1], ["graphic", 4, 10], ["graphic", 3, 6], ["graphic", 2, 8]]:
		GaragePage.tab = step[0]
		m.car = step[2]
		m._fill_menu()
		page.call().set_car(step[2])
		page.call()._try(step[1])
		m._showroom._yaw = 2.5 if _n % 2 else 0.6
		await _snap()
	quit()
