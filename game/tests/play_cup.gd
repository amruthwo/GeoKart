extends SceneTree
## godot --path game -s res://tests/play_cup.gd -- <folder>
## Plays a whole cup through the menus, skipping the driving, and takes pictures of each page.

var _failed := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed += int(not ok)


func _initialize() -> void:
	Cups.path = "user://play_cups.cfg"
	DirAccess.remove_absolute(Cups.path)
	Shop.path = "user://play_cups_shop.cfg"
	load("res://scripts/main.gd").track_index = 1
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _snap(name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/cup_%s.png" % [OS.get_cmdline_user_args()[0], name])


func _press(words: String) -> void:
	for b in current_scene._menu.get_children():
		if b is InkButton and b.words == words and not b.is_queued_for_deletion():
			b.pressed.emit()
			return
	check(false, "there is a button named " + words)


func _loaded(old: Node) -> void:
	while current_scene == null or current_scene == old or not current_scene.is_node_ready():
		await process_frame
	while Curtain.up:
		await process_frame


## Ends the race with the player in this place.
func _finish(place: int) -> void:
	var m := current_scene
	m.countdown = 0.0
	for i in 5:
		await physics_frame
	var others: Array = range(1, 8)
	others.insert(place - 1, 0)
	for i in 8:
		var k: KartSim = m.race.karts[others[i]]
		k.finish_time = 100.0 + i
		k.progress = m.track.lap_length * m.race.laps + 100.0 - i
	for i in 150:
		await physics_frame


func _run() -> void:
	await _loaded(null)
	_press("CUPS")
	await _snap("list")
	_press("CROSSROADS")
	await _snap("page")
	var old := current_scene
	_press("START")
	await _loaded(old)
	var m := current_scene
	check(m._here == "istanbul" and m.phase == m.Phase.RACING and Cups.playing, "START goes to the first race")
	var rivals: Array = Cups.run["cars"].duplicate()
	await _finish(1)
	check(m.phase == m.Phase.DONE and m._menu.results.size() == 8 and m._menu.results[0][3], "the winner leads the standings")
	await _snap("after")
	_press("MENU")
	await process_frame
	check(m._menu.page == Menu.Page.CUP and Cups.run["race"] == 1 and Cups.run["points"][0] == 10, "leaving keeps the points")
	await _snap("resume")
	_press("RACE 2")
	await _loaded(m)
	for race: String in ["cappadocia", "ankara"]:
		m = current_scene
		check(m._here == race and Cups.run["cars"] == rivals, "next is %s, with the same rivals" % race)
		await _finish(2)
		_press("NEXT")
		await _loaded(m)
	m = current_scene
	check(m._here == "bosphorus" and Cups.last_race(), "the last race")
	var bank: int = Shop.bank
	await _finish(1)
	await _snap("final")
	_press("FINISH")
	await process_frame
	check(m._menu.page == Menu.Page.CUP and Cups.trophy(1) == 1 and Cups.run.is_empty() and not Cups.playing, "36 points win the gold trophy")
	check(Shop.bank >= bank + Cups.bonus(1, m.level), "and its coins")
	await _snap("won")
	old = current_scene
	_press("CAPPADOCIA")
	await _loaded(old)
	check(current_scene._here == "cappadocia" and current_scene._menu.page == Menu.Page.SETUP and not Cups.playing, "tapping one race sets up just that")
	await _snap("single")
	quit(1 if _failed else 0)
