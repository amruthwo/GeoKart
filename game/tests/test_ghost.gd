extends SceneTree
## Best times and ghosts: recorded, kept, shared as text and raced against.
## godot --headless --path game -s res://tests/test_ghost.gd

var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed += int(not ok)


func _run() -> void:
	var track := Track.load_file("res://tracks/monaco.json")
	var kart := KartSim.new()
	kart.place(track, track.start - 8.0)
	var bot := AutoDriver.new()
	var g := Ghost.new()
	var real := {}
	while kart.lap < 1 and kart.lap_time < 400.0:
		g.note(kart)
		real[roundi(kart.lap_time * 60.0)] = kart.pos
		kart.step(bot.drive(kart, track), track, 1.0 / 60)
	g.track = "monaco"
	g.length = roundi(track.lap_length)
	g.time = kart.last_lap
	g.name = "TESTER"
	g.car = 3
	g.look = {"paint": 2, "rims": 1, "graphic": 0}
	var code := g.code()
	print("%.1f s lap, %d samples, %d letters" % [g.time, g.spots.size(), code.length()])
	check(code.length() < g.time * 45.0, "a ghost is short enough for a message")
	var back := Ghost.read("Beat this: " + code.left(300) + "\n" + code.substr(300) + " good luck")
	check(back != null and back.name == "TESTER" and back.car == 3 and back.look["paint"] == 2 and absf(back.time - g.time) < 0.01, "and comes back the same")
	var worst := 0.0
	for tick: int in real:
		var now: Variant = back.at(tick / 60.0)
		if now != null:
			worst = maxf(worst, now[0].distance_to(real[tick]))
	check(worst < 0.6, "the ghost stays where the car was (%.2f m off at worst)" % worst)
	var survived := true
	for i in 400:
		var broken := code
		var at := randi_range(10, code.length() - 1)
		broken = broken.left(at) + "AZ09-_"[i % 6] + broken.substr(at + randi_range(0, 2))
		var other := Ghost.read(broken)
		survived = survived and (other == null or other.spots.size() > 1)
	for junk: String in ["", "GEOGHOST1:", "GEOGHOST1:AAAA", "GEOGHOST1:" + "A".repeat(500), code.left(200)]:
		survived = survived and Ghost.read(junk) == null
	check(survived, "damaged messages do no harm")
	Records.forget("monaco")
	Records.keep("monaco", 0, g.time, g)
	Records._times = null
	check(absf(Records.best("monaco", 0) - g.time) < 0.001 and Records.best("monaco", 1) == 0.0 and Records.ghost("monaco", 0).name == "TESTER", "records are kept for each kind of weather")
	check(Records.add_friend(back).begins_with("TESTER'S GHOST") and Records.ghost("monaco", 0, true) != null, "a friend's ghost is kept")
	back.track = "map:0:1,2:3,4"
	check(Records.add_friend(back).begins_with("THAT GHOST IS FROM A MAP"), "but not without its map")
	# Times from before 0.3.
	var old := ConfigFile.new()
	old.set_value("best_lap", "Rome", 71.5)
	old.set_value("best_lap", "Rome IN RAIN", 80.25)
	old.set_value("best_lap", "Death Road", 99.0)
	Records._times = old
	check(Records.best("rome", 0) == 71.5 and Records.best("rome", 1) == 80.25 and Records.best("rome", 2) == 0.0, "older records still count")
	check(Records.best("lapaz", 0) == 0.0, "but not on roads that changed")
	Records._times = null

	Main.track_index = Main.TRACKS.find("monaco")
	Main.trial = true
	change_scene_to_file("res://main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready() or Curtain.up:
		await process_frame
	var m = current_scene
	check(m.solo and absf(m.best - g.time) < 0.001, "a time trial knows the time to beat")
	m._menu.open(Menu.Page.SETUP)
	check(m._menu.get_children().any(func(c: Node) -> bool: return c is InkButton and c.words == "SHARE GHOST" and not c.disabled), "its page can share the ghost")
	m._menu.go_pressed.emit()
	await process_frame
	while m.countdown > 0.0:
		await process_frame
	for i in 40:
		await physics_frame
	check(m._ghosts.size() == 2 and m._ghosts[0]._shown and m._lap_ghost.spots.size() > 1, "both ghosts are on the road, and this lap is being recorded")
	m.kart.lap_time = 5.0
	m.kart.progress = m.track.lap_length * (m.kart.lap + 1) - 0.01
	m.kart.speed = 20.0
	m.best = 1000.0
	for i in 6:
		await physics_frame
	check(m.best < 6.0 and Records.best("monaco", 0) < 6.0, "a faster lap is a new record (%.2f)" % m.best)
	Records.forget("monaco")
	check(Records.ghost("monaco", 0) == null and Records.best("monaco", 0) == 0.0, "and forgetting clears it all")
	print("%d failures" % failed)
	quit(mini(failed, 1))
