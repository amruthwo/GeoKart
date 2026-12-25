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


func drag(at: Vector2, finger := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = root.get_final_transform() * at
	root.push_input(e)


func _run() -> void:
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	var m := current_scene
	m.solo = false
	m._save_setting("camera", m.view)
	await ticks(10)
	check(m.phase == m.Phase.TITLE and m.kart.speed > 0.5, "the title screen shows a live race")
	touch(m._menu._go_center(), true)
	touch(m._menu._go_center(), false)
	await ticks(200)
	check(m.phase == m.Phase.RACING and m.race.time > 0.0, "tapping RACE starts one after the countdown")

	var item: Vector2 = m.controls._item_center()
	m.race.give(m.kart, Race.Item.CONE)
	touch(item, true)
	touch(item, false)
	await ticks(20)
	check(m.kart.guard == Race.Item.CONE, "even an instant tap raises the guard")
	touch(item, true)
	await ticks(3)
	drag(item + Vector2(0, 70))
	await ticks(3)
	touch(item, false)
	await ticks(3)
	var mine: Array = m.race.traps.filter(func(t: Race.Trap) -> bool: return t.owner == 0)
	check(mine.size() == 1 and mine[0].speed == 0.0, "pulling down and letting go drops it behind")
	m.race.give(m.kart, Race.Item.CONE)
	touch(item, true)
	await ticks(30)
	touch(m.controls._drift_center(), true, 1)
	await ticks(2)
	check(m.kart.guard == Race.Item.CONE and m.controls.read().drift, "guarding and drifting work together")
	touch(item, false)
	touch(m.controls._drift_center(), false, 1)
	await ticks(3)
	check(m.race.traps.any(func(t: Race.Trap) -> bool: return t.owner == 0 and t.speed > 0.0), "letting go throws it ahead")

	touch(m.controls._pause_center(), true)
	touch(m.controls._pause_center(), false)
	await ticks(2)
	var stopped: float = m.race.time
	await ticks(20)
	check(m.phase == m.Phase.PAUSED and m.race.time == stopped, "pause freezes the race")
	touch(m._menu._go_center(), true)
	touch(m._menu._go_center(), false)
	await ticks(5)
	check(m.phase == m.Phase.RACING and m.race.time > stopped, "resume carries on")
	m.kart.finish_time = m.race.time
	await ticks(150)
	check(m.phase == m.Phase.DONE and m._menu.results.size() == 8, "finishing shows eight results")
	quit(1 if failures else 0)
