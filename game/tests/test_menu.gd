extends SceneTree
## Drives the menus with a pretend gamepad. Run: godot --headless --path . -s res://tests/test_menu.gd

var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what, "" if ok else " (at %s)" % at())
	failed += int(not ok)


func press(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		e.pressure = float(down)
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func at() -> String:
	var b := root.gui_get_focus_owner()
	return b.words if b is InkButton else str(b)


func walk(buttons: Array) -> String:
	for b: JoyButton in buttons:
		await press(b)
	return at()


func _run() -> void:
	const U := JOY_BUTTON_DPAD_UP
	const D := JOY_BUTTON_DPAD_DOWN
	const L := JOY_BUTTON_DPAD_LEFT
	const R := JOY_BUTTON_DPAD_RIGHT
	const A := JOY_BUTTON_A
	const B := JOY_BUTTON_B
	change_scene_to_file("res://main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready() or Curtain.up:
		await process_frame
	var m = current_scene
	check(await walk([D]) == "CUPS", "the first press highlights CUPS")
	check(await walk([R]) == "CUSTOM MAPS" and await walk([R]) == "MULTIPLAYER" and await walk([R]) == "MULTIPLAYER", "right goes along the big cards and stops")
	check(await walk([D]) == "EXIT" and await walk([L]) == "SETTINGS" and await walk([L]) == "GARAGE" and await walk([L]) == "GARAGE", "down goes to the small buttons")
	check(await walk([A]) == "CAR" and m._menu.page == Menu.Page.GARAGE, "the garage starts on the car")
	var car: int = m.car
	check(await walk([R]) == "CAR" and m.car != car, "changing cars keeps the highlight there")
	check(await walk([D]) == "STATS" and await walk([R, R]) == "RIMS" and await walk([A]) == "RIMS", "opening a tab keeps the highlight on it")
	check(await walk([D]) != "RIMS" and await walk([U]) == "RIMS", "down into the choices and back up")
	await walk([L, A, D, R, D])
	var pick := at()
	await press(A)
	check(at() == pick and pick != "" and (await walk([A])).begins_with("BUY"), "trying paint on stays put, and again goes to BUY")
	check(await walk([B]) == "GARAGE" and m._menu.page == Menu.Page.HOME, "back goes to where you came from")
	await walk([U, L, L, A])
	check(at() == "ROAD TRIP" and await walk([D]) == "OLD WORLD" and await walk([R, U]) == "CROSSROADS", "around the cups")
	check(await walk([A]) == "START", "a cup starts on START")
	check(await walk([U]) == "ANKARA" or at() == "TWO CONTINENTS", "with the pictures above")
	check(await walk([D]) == "DIFFICULTY", "and the rows below those")
	check(await walk([D]) == "WEATHER" and await walk([D]) == "CAR" and await walk([D]) == "START" and await walk([L]) == "CAR", "START and the rows reach each other")
	check(await walk([B]) == "CROSSROADS", "and back to the same cup")
	m._menu.open(Menu.Page.CUPS)
	await walk([D, D, D])
	check(at() == "ALL TRACKS" and await walk([R]) == "MY CUPS" and await walk([L, A]) == "LAS VEGAS", "all the tracks as tiles")
	check(await walk([R]) == "GRAND CANYON" and await walk([U]) in ["CUP TRACKS", "MORE TRACKS"] and await walk([U]) == "BACK", "around the tiles")
	check(await walk([B]) == "ALL TRACKS" and await walk([R, A]) == "NEW CUP" and await walk([A]) == "LAS VEGAS", "making a cup")
	await walk([A, R, A, R, A, R, A])
	check(at() == "SAN FRANCISCO", "choosing four keeps the highlight (%s)" % at())
	m._menu.open(Menu.Page.CUPS)
	check(await walk([JOY_BUTTON_RIGHT_SHOULDER]) == "LAS VEGAS" and m._menu.page == Menu.Page.TRIAL, "R switches to the time trials")
	check(await walk([D]) == "GRAND CANYON" and await walk([R, R, L]) != "GRAND CANYON" and TimeList.last == root.gui_get_focus_owner().get_meta("id"), "around the list, a track or a cup at a time")
	await walk([JOY_BUTTON_LEFT_SHOULDER])
	check(m._menu.page == Menu.Page.CUPS, "L switches back")
	for value: float in [0.4, 0.8, 1.0, 0.7, 0.0]:
		var squeeze := InputEventJoypadMotion.new()
		squeeze.axis = JOY_AXIS_TRIGGER_RIGHT
		squeeze.axis_value = value
		Input.parse_input_event(squeeze)
		await process_frame
		await process_frame
	check(m._menu.page == Menu.Page.TRIAL, "one squeeze of a trigger switches once")
	var here := TimeList.last
	check(root.gui_get_focus_owner().get_meta("id") == here, "and the list is where it was")
	for way: JoyButton in [D, U]:
		var hold := InputEventJoypadButton.new()
		hold.button_index = way
		hold.pressed = true
		hold.pressure = 1.0
		Input.parse_input_event(hold)
		await create_timer(3.6).timeout
		hold = hold.duplicate()
		hold.pressed = false
		hold.pressure = 0.0
		Input.parse_input_event(hold)
		await process_frame
		await process_frame
		check(root.gui_get_focus_owner() == m._menu._page._rows[-1 if way == D else 0], "holding %s runs to the %s" % (["down", "end"] if way == D else ["up", "start"]))
	for i in 16:
		await press(R)
	await process_frame
	var end: Control = root.gui_get_focus_owner()
	check(end == m._menu._page._rows[-1] and m._menu._page._scroll.get_global_rect().encloses(end.get_global_rect()), "the last track can be reached and seen")
	await press(D)
	check(root.gui_get_focus_owner() == m._menu._page._rows[0] and m._menu._page._scroll.scroll_vertical == 0, "down from there is the first")
	await press(U)
	check(root.gui_get_focus_owner() == m._menu._page._rows[-1], "and up from the first is the last")
	check(await walk([B]) != "" and m._menu.page == Menu.Page.HOME, "back leaves")
	TimeList.last = ""
	m._menu.open(Menu.Page.HOME)
	m._menu.visible = true
	m._menu.open(Menu.Page.PAUSE)
	check(at() == "RESUME" and await walk([L]) == "LEAVE" and await walk([L]) == "RESTART", "pause: along the bottom")
	check(await walk([U]) == "FRAME RATE" and await walk([U]) == "ART STYLE" and await walk([R]) == "ART STYLE", "pause: up the rows")
	var seen := {}
	for i in 12:
		seen[await walk([U])] = true
	check(at() == "STEERING HELP" and seen.size() >= 5, "pause: the top is the top")
	m._menu.open(Menu.Page.MULTI)
	check(at() == "HOST A GAME" and await walk([D, U]) == "HOST A GAME", "multiplayer starts on HOST A GAME (%s)" % at())
	for one: Array in [["192.168.1.9", "ONE"], ["192.168.1.10", "TWO"], ["10.0.0.4", "THREE"], ["10.0.0.5", "FOUR"], ["10.0.0.4", "THREE"], ["192.168.1.77", "TWO"]]:
		RecentGames.add(JoinCode.encode(one[0]), one[1])
	RecentGames.add("NOTACODE", "NOBODY")
	check(RecentGames.all() == [[JoinCode.encode("192.168.1.77"), "TWO"], [JoinCode.encode("10.0.0.4"), "THREE"], [JoinCode.encode("10.0.0.5"), "FOUR"]], "the last three games are remembered, each code once")
	m._menu.open(Menu.Page.HOME)
	m._menu.open(Menu.Page.MULTI)
	m._net.stop_looking()   # A real game on this Wi-Fi would come first.
	m._net.found.clear()
	m._menu._page._list_games()
	m._menu._page._link()
	check(await walk([R]) == "TWO  " + JoinCode.encode("192.168.1.77") and await walk([L]) == "HOST A GAME", "and are to the right of the page (%s)" % at())
	m._menu.open(Menu.Page.SETTINGS)
	for i in 14:
		await press(D)
	check(at() == "CHECK FOR UPDATES", "settings end with the update button")
	Updates._answer(null)
	check(Updates.said.begins_with("COULDN'T") and Updates.newer == "", "no answer about updates says so")
	Updates._answer({"tag_name": "v" + Updates.version(), "html_url": "https://github.com/x"})
	check(Updates.said == "YOU HAVE THE LATEST" and Updates.newer == "", "this version is the latest")
	Updates._answer({"tag_name": "v99.1.0", "html_url": "https://github.com/x"})
	await process_frame
	await process_frame
	check(at() == "GET VERSION 99.1.0", "a newer one turns the button into a way to get it")
	m._menu.open(Menu.Page.HOME)
	check(m._menu.get_children().any(func(c: Node) -> bool: return c is InkButton and c.words == "GET VERSION 99.1.0"), "and the main menu shows it")
	var sum := "ab".repeat(32)
	var app := {"name": "GeoKart-99.1.0.apk", "size": 96655241, "digest": "sha256:" + sum, "browser_download_url": Updates.FILES + "v99.1.0/GeoKart-99.1.0.apk"}
	Updates._answer({"tag_name": "v99.1.0", "html_url": "https://github.com/x", "assets": [{"name": "GeoKart-99.1.0.apk.sha256", "size": 84}, app]})
	check(Updates._file == {"at": app["browser_download_url"], "size": 96655241, "sum": sum} and not Updates._ready, "the app is found among a release's files")
	app["browser_download_url"] = "https://example.com/GeoKart-99.1.0.apk"
	Updates._answer({"tag_name": "v99.1.0", "html_url": "https://github.com/x", "assets": [app]})
	check(Updates._file.is_empty(), "but not when it's kept anywhere else")
	Updates._answer({"tag_name": "v0.0.1", "html_url": "https://github.com/x"})
	print("%d failures" % failed)
	quit(mini(failed, 1))
