extends SceneTree
## Plays through the real menu and touch buttons.
## godot --headless --path game -s res://tests/test_touch.gd

var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _initialize() -> void:
	load("res://scripts/main.gd").track_index = 1
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func touch(at: Vector2, down: bool, finger := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = root.get_final_transform() * at
	e.pressed = down
	root.push_input(e)


## Menus are ordinary buttons, which listen to the mouse events that touches turn into.
func click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = root.get_final_transform() * at
		e.global_position = e.position
		e.pressed = down
		root.push_input(e)


func press(m: Node, words: String) -> void:
	for b in m._menu.get_children():
		if b is InkButton and b.words == words and not b.is_queued_for_deletion():
			click(b.position + b.size / 2.0)
			return
	check(false, "there is a %s button" % words)


func drag(at: Vector2, finger := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = root.get_final_transform() * at
	root.push_input(e)


func pad_button(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)


func pad_stick(y: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = y
	Input.parse_input_event(e)


func _run() -> void:
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	while Curtain.up:
		await process_frame
	var m := current_scene
	m.solo = false
	check(m.level == 0 or FileAccess.file_exists("user://settings.cfg"), "a fresh install starts on EASY")
	await ticks(10)
	check(m.phase == m.Phase.TITLE and m.kart.speed > 0.5, "the title screen shows a live race")
	check(m._menu.page == Menu.Page.HOME, "the game opens on the home page")
	m.kart.finish_time = m.race.time
	var demo: Race = m.race
	await ticks(270)
	check(m.race != demo and m.race.time > 0.0 and m.kart.finish_time == 0.0 and m._menu.page == Menu.Page.HOME, "the race behind the menus starts again after it ends")
	press(m, "CUSTOM MAPS")
	await ticks(2)
	check(m._menu.page == Menu.Page.MAPS, "CUSTOM MAPS opens the map shelf")
	press(m, "BACK")
	await ticks(2)
	press(m, "MULTIPLAYER")
	await ticks(2)
	press(m, "BACK")
	await ticks(2)
	press(m, "CUPS")
	await ticks(2)
	check(m._menu.page == Menu.Page.CUPS, "CUPS opens the ten cups")
	press(m, "SUMMIT")
	await ticks(2)
	check(m._menu.page == Menu.Page.CUP and Menu.cup == 9, "tapping a cup shows its races")
	m._menu.open(Menu.Page.SETUP)
	await ticks(2)
	var before: int = m.level
	press(m, "DIFFICULTY")
	await ticks(2)
	check(m.level != before, "tapping a row changes it")
	press(m, "RACE!")
	await ticks(200)
	check(m.phase == m.Phase.RACING and m.race.time > 0.0, "tapping RACE starts one after the countdown")

	var item: Vector2 = m.controls._item_center()
	var wheel := Vector2(215, item.y)
	var mine := func(flying: bool) -> int:
		return m.race.traps.filter(func(t: Race.Trap) -> bool: return t.owner == 0 and (t.speed > 0.0) == flying and t.age < 0.5).size()
	m.kart.shield_time = 60.0
	# Send rivals half a lap away, so nobody runs over what gets dropped.
	for i in range(1, 8):
		m.race.karts[i].place(m.track, m.track.length * 0.5 + i * 8.0)
	m.race.give(m.kart, Race.Item.CONE)
	touch(item, true)
	touch(item, false)
	await ticks(20)
	check(m.kart.guard == Race.Item.CONE, "one tap raises an item and keeps it up")
	touch(item, true)
	touch(item, false)
	await ticks(3)
	check(mine.call(true) == 1 and m.kart.guard == 0, "a second tap fires it ahead")

	m.race.traps.clear()
	m.race.give(m.kart, Race.Item.CONE)
	touch(wheel, true, 1)
	drag(wheel + Vector2(5, 60), 1)
	await ticks(35)
	touch(item, true)
	touch(item, false)
	await ticks(3)
	check(mine.call(false) == 1, "swipe down, then half a second later one tap drops it behind")
	touch(wheel, false, 1)

	m.race.traps.clear()
	m.race.give(m.kart, Race.Item.OIL)
	touch(item, true)
	touch(item, false)
	await ticks(10)
	touch(wheel, true, 1)
	drag(wheel + Vector2(5, -60), 1)
	await ticks(3)
	check(mine.call(true) == 1, "a swipe just after the tap still counts")
	touch(wheel, false, 1)
	await ticks(90)

	touch(wheel, true, 1)
	drag(wheel + Vector2(90, 12), 1)
	await ticks(3)
	check(m.controls.aim_now() == 0 and m.controls.read().steer > 0.5, "steering sideways never sets the aim")
	touch(wheel, false, 1)

	m.race.traps.clear()
	m.race.give(m.kart, Race.Item.CONE)
	pad_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await ticks(30)
	check(m.controls.mode == Controls.Mode.PAD and m.kart.guard == Race.Item.CONE, "holding the gamepad bumper raises it")
	pad_stick(1.0)
	await ticks(3)
	pad_stick(0.0)
	pad_button(JOY_BUTTON_LEFT_SHOULDER, false)
	await ticks(3)
	check(mine.call(false) == 1 and m.kart.guard == 0, "letting go just after pulling the stick back drops it behind")

	touch(m.controls._pause_center(), true)
	touch(m.controls._pause_center(), false)
	await ticks(2)
	var stopped: float = m.race.time
	await ticks(20)
	check(m.phase == m.Phase.PAUSED and m.race.time == stopped, "pause freezes the race")
	press(m, "RESUME")
	await ticks(5)
	check(m.phase == m.Phase.RACING and m.race.time > stopped, "resume carries on")
	m.kart.finish_time = m.race.time
	await ticks(150)
	check(m.phase == m.Phase.DONE and m._menu.results.size() == 8, "finishing shows eight results")
	press(m, "MENU")
	await ticks(3)
	check(m.phase == m.Phase.TITLE and m._menu.page == Menu.Page.SETUP, "MENU leaves the results")
	quit(1 if failures else 0)
