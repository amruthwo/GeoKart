extends SceneTree
## Screenshots of the menus and the map maker, using live map data.
## godot --path game -s res://tests/shot_maps.gd -- <folder>

var _n := 0


func _initialize() -> void:
	load("res://scripts/main.gd").track_index = 2
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _shot() -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/ui_%02d.png" % [OS.get_cmdline_user_args()[0], _n])
	_n += 1


func _until(test: Callable, seconds := 12.0) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame


static func spot(lat: float, lon: float) -> Array:
	return [(lon + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(lat))) / PI) / 2.0]


func _run() -> void:
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	while Curtain.up:
		await process_frame
	var m := current_scene
	for i in 40:
		await process_frame
	await _shot()
	m._menu.open(Menu.Page.SETUP)
	await _shot()
	m._menu.open(Menu.Page.MAPS)
	m._open_maker()
	var maker: MapMaker = m._maker_screen
	await process_frame
	await _until(func() -> bool: return maker.store.tiles.size() > 3 and maker.store._asked.is_empty())
	await _shot()
	maker._find("Galata Tower")
	await _until(func() -> bool: return maker._place != "" and maker.canvas._fly.is_empty() and maker.store._asked.is_empty())
	print("found ", maker._place)
	maker.canvas.go(maker.canvas.x + 0.000012, maker.canvas.y - 0.000006, 14.3)
	for p: Array in [[41.0256, 28.9744], [41.0350, 28.9790], [41.0330, 28.9860], [41.0265, 28.9800]]:
		var at := spot(p[0], p[1])
		maker._tap(at[0], at[1])
	await _until(func() -> bool: return not maker._route.is_empty() and maker.store._asked.is_empty())
	await _shot()
	maker.build()
	await _until(func() -> bool: return maker._card != null)
	print("built ", maker._made.get("name"), " ", maker._made.get("length"))
	await _shot()
	maker._made["city"]["look"] = "sunset"
	TrackShelf.save(maker._made, maker._made_id)
	maker._close_card()
	await process_frame
	maker.set_way(MapMaker.Way.DRAW)
	# A wobbly loop drawn with a finger, by touch events.
	var c := maker.canvas
	var events := 60
	for i in events + 1:
		var a := TAU * i / events
		var at := c.size / 2.0 + Vector2(cos(a) * 260.0, sin(a) * 190.0) + Vector2(sin(i * 1.9), cos(i * 2.7)) * 6.0
		var e: InputEvent
		if i == 0 or i == events:
			e = InputEventScreenTouch.new()
			e.pressed = i == 0
		else:
			e = InputEventScreenDrag.new()
		e.position = root.get_final_transform() * at
		root.push_input(e)
		if i == events / 2:
			await _shot()
	await _until(func() -> bool: return maker._busy == "" and (not maker._route.is_empty() or maker._hint != ""))
	await _shot()
	maker.set_way(MapMaker.Way.A_TO_B)
	for p: Array in [[41.0256, 28.9744], [41.0362, 28.9850]]:
		var at := spot(p[0], p[1])
		maker._tap(at[0], at[1])
	await _until(func() -> bool: return not maker._route.is_empty())
	maker.build()
	await _until(func() -> bool: return maker._card != null)
	maker._made["city"]["look"] = "night"
	TrackShelf.save(maker._made, maker._made_id)
	maker._close_card()
	maker.close()
	await process_frame
	await _shot()
	quit()
