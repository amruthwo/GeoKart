extends SceneTree
## Uses a pretend lower screen by touch and gamepad. Run: godot --headless --path . -s res://tests/test_lower.gd

var failed := 0


func _initialize() -> void:
	LowerScreen.pretend = Vector2i(1240, 1080)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed += int(not ok)


func wait(frames := 6) -> void:
	for i in frames:
		await process_frame
	await create_timer(0.08).timeout


func tap(b: Control) -> void:
	var at := b.get_global_transform() * (b.size / 2.0)
	LowerScreen.now().touch(0, 0, at)
	await wait(2)
	LowerScreen.now().touch(0, 1, at)
	await wait()


func press(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		e.pressure = float(down)
		Input.parse_input_event(e)
		await process_frame
		await process_frame


func below() -> String:
	var b := LowerScreen.now().view.gui_get_focus_owner()
	return b.words if b is InkButton else str(b)


func _run() -> void:
	change_scene_to_file("res://main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready() or Curtain.up or LowerScreen.now() == null:
		await process_frame
	var m = current_scene
	var page := LowerScreen.now().page
	await wait()
	check(page._kind == "shelf", "the menus show the trophies")
	await tap(page._picks[3])
	check(m._menu.page == Menu.Page.CUP and m._menu.cup == 3, "tapping a cup opens it above")
	await wait()
	check(page._kind == "cup", "an open cup shows its four tracks")
	await press(JOY_BUTTON_DPAD_DOWN)
	await wait()
	check(page._pointed() != "" or page._kind == "cup", "a highlighted track can be looked up")
	m._menu.open(Menu.Page.TRIAL)
	await wait()
	var one := page._pointed()
	await press(JOY_BUTTON_DPAD_DOWN)
	await wait()
	check(one != "" and page._pointed() != one and page._told.size() == 4, "time trials show the times of the highlighted track")
	m._menu.open(Menu.Page.GARAGE)
	await wait()
	check(page._kind == "garage" and m._menu._garage_below != null and m._showroom.alone, "the garage's buttons are below")
	var car: int = m.car
	check(below() == "CAR", "a gamepad highlights the car row below: " + below())
	await press(JOY_BUTTON_DPAD_RIGHT)
	check(m.car != car, "and changes cars")
	await press(JOY_BUTTON_DPAD_DOWN)
	check(below() == "STATS", "then goes down to the tabs: " + below())
	await tap(page.garage._tabs[1])
	check(GaragePage.tab == "paint" and page.garage._choices.size() > 0, "touch opens a tab")
	# Try on paint and buy it with nothing but the gamepad.
	Shop.bank = 100000
	page.garage._choices[Shop.PAINTS.find_custom(func(p: Dictionary) -> bool: return p["price"] > 500)].grab_focus()
	for i in 2:
		await press(JOY_BUTTON_A)
		await wait()
	check(below().begins_with("BUY"), "A tries paint on: " + below())
	await press(JOY_BUTTON_A)
	await wait()
	check(Shop.bank < 100000, "and buys it (%d coins left)" % Shop.bank)
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_TRIGGER_RIGHT
	e.axis_value = 0.5
	Input.parse_input_event(e)
	await create_timer(1.8).timeout
	m._showroom._zoom(100.0)
	var reach: float = m._showroom._reach
	await create_timer(0.5).timeout
	check(is_equal_approx(m._showroom._reach, reach), "a trigger that rests half pressed doesn't zoom")
	await press(JOY_BUTTON_B)
	await wait()
	check(m._menu.page == Menu.Page.HOME and not is_instance_valid(page.garage), "B leaves the garage and clears it away")
	m._menu.open(Menu.Page.GARAGE)
	await wait()
	LowerScreen.shared(self).set_on(false)
	await wait()
	check(m._menu._garage_below == null and m._menu._page is GaragePage and m._menu._page.get_parent() == m._menu, "turning the lower screen off puts the garage back above")
	LowerScreen.shared(self).set_on(true)
	m._menu.open(Menu.Page.HOME)
	await wait()
	m._menu.go_pressed.emit()
	await wait()
	check(page._kind == "race" and page._pause.visible and page._rows.size() == m.race.karts.size(), "a race shows everyone in order")
	await tap(page._pause)
	check(m.phase == m.Phase.PAUSED and page._pause.words == "RESUME", "PAUSE pauses")
	await tap(page._pause)
	check(m.phase == m.Phase.RACING, "RESUME goes on")
	m._fill_results()
	m._set_phase(m.Phase.DONE)
	await wait()
	var listed: int = m._menu.results.size()
	await press(JOY_BUTTON_B)
	await wait()
	check(listed > 0 and m.phase == m.Phase.TITLE and m._menu.results.is_empty() and page._kind != "race", "B on the results ends the race, above and below")
	m._set_phase(m.Phase.TITLE)
	m._open_maker()
	await wait()
	check(page._kind == "maker" and page._under.is_inside_tree(), "the map maker has a wider map below")
	var above: MapCanvas = m._maker_screen.canvas
	var x := above.x
	LowerScreen.now().touch(0, 0, Vector2(600, 500))
	LowerScreen.now().touch(0, 2, Vector2(400, 500))
	await wait()
	LowerScreen.now().touch(0, 1, Vector2(400, 500))
	check(above.x > x, "dragging it moves the map above")
	m._maker_screen.close()
	await wait()
	check(page._kind == "shelf" and not page._under.is_inside_tree(), "closing the map maker brings the trophies back")
	var first: Dictionary = LowerPage.facts("monaco")
	check(first["line"].size() > 20 and first["length"] > 1000, "every track's outline is known")
	var blank := []
	for cup in Cups.LIST + [Cups.EXTRAS]:
		for t: Array in cup["tracks"]:
			if LowerPage.facts(t[0]).is_empty():
				blank.append(t[0])
	check(blank.is_empty(), "no track is missing its outline (run build_shapes.gd) %s" % [blank])
	print("%d failed" % failed)
	quit(failed)
