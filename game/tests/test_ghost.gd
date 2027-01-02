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
	var code := GhostCode.PAGE + GhostCode.write(g, track)
	print("%.1f s lap, %d samples, %d letters" % [g.time, g.spots.size(), code.length()])
	check(code.length() < g.time * 8.0, "a ghost is a link that fits in any message")
	for words: String in ["Beat this! " + code + " good luck", code.left(300) + "\n" + code.substr(300) + "\nBye", code.replace(GhostCode.PAGE, "geokart://ghost/"), code.replace(GhostCode.PAGE, "#ghost=")]:
		var one := GhostCode.read(words)
		check(one != null and one.name == "TESTER" and one.car == 3 and one.look["paint"] == 2 and absf(one.time - g.time) < 0.01 and one.length == g.length, "and comes back the same")
	var back := GhostCode.read(code)
	check(GhostCode.fill(back, track) and back.spots.size() == g.spots.size(), "the road says where it was")
	var offs: Array[float] = []
	var turned := 0.0
	for tick: int in real:
		var now: Variant = back.at(tick / 60.0)
		if now != null:
			offs.append(now[0].distance_to(real[tick]))
			turned = maxf(turned, absf(angle_difference(now[1], g.at(tick / 60.0)[1])))
	offs.sort()
	check(offs[offs.size() / 2] < 0.3 and offs[-1] < 2.5 and turned < 0.5, "the ghost stays about where the car was (%.2f m off usually, %.2f m and %.2f radians at worst)" % [offs[offs.size() / 2], offs[-1], turned])
	check(not GhostCode.fill(GhostCode.read(code), Track.load_file("res://tracks/rome.json")), "but it doesn't fit another road")
	var said := QrCode.read(QrCode.picture(QrCode.make(GhostCode.PAGE, GhostCode.digits(code))))
	check(said == "", "a code too small to see isn't read")
	var card := QrCode.picture(QrCode.make(GhostCode.PAGE, GhostCode.digits(code)))
	card.resize(780, 780, Image.INTERPOLATE_NEAREST)
	card.convert(Image.FORMAT_RGB8)
	var whole := Image.create_empty(1080, 1520, false, Image.FORMAT_RGB8)
	whole.fill(Color(0.95, 0.25, 0.4))
	whole.blit_rect(card, Rect2i(0, 0, 780, 780), Vector2i(150, 664))
	whole.resize(800, 1126, Image.INTERPOLATE_BILINEAR)
	for sent: PackedByteArray in [whole.save_png_to_buffer(), whole.save_jpg_to_buffer(0.4), whole.save_webp_to_buffer(true, 0.4)]:
		var one := GhostCode.read(Links.read_picture(sent))
		check(one != null and one.packed == GhostCode.read(code).packed, "a card holds the ghost, even after a chat app squeezed it")
	check(Links.read_picture(PackedByteArray([0x89, 1, 2])) == "" and QrCode.read(Image.create_empty(300, 300, false, Image.FORMAT_RGB8)) == "", "other pictures hold nothing")
	var survived := true
	for i in 400:
		var broken := code
		var at := randi_range(GhostCode.PAGE.length(), code.length() - 1)
		broken = broken.left(at) + "AZ09-_"[i % 6] + broken.substr(at + randi_range(0, 2))
		var other := GhostCode.read(broken)
		survived = survived and (other == null or not GhostCode.fill(other, track) or other.spots.size() > 1)
	for junk: String in ["", GhostCode.PAGE, GhostCode.PAGE + "AAAA", GhostCode.PAGE + "A".repeat(500), code.left(200)]:
		survived = survived and GhostCode.read(junk) == null
	check(survived, "damaged messages do no harm")
	Records.forget("monaco")
	Records.keep("monaco", 0, g.time, g)
	Records._times = null
	check(absf(Records.best("monaco", 0) - g.time) < 0.001 and Records.best("monaco", 1) == 0.0 and Records.ghost("monaco", 0).name == "TESTER", "records are kept for each kind of weather")
	check(Records.add_friend(GhostCode.read(Records.link("monaco", 0))) == ["TESTER'S GHOST IS READY TO RACE", "monaco"] and Records.ghost("monaco", 0, true) != null, "a friend's ghost is kept")
	back.track = "map:0:1,2:3,4"
	check(Records.add_friend(back)[0].begins_with("THAT GHOST IS FROM A MAP"), "but not without its map")
	check(GhostCard.file_name("monaco", 0).begins_with("TESTER_MONACO_") and GhostCard.file_name("monaco", 0).is_valid_filename(), "its picture says whose it is: " + GhostCard.file_name("monaco", 0))
	# Ghosts from other versions say so, damaged ones don't.
	var bytes := GhostCode._bytes(code.get_slice("#", 1))
	for other: int in [GhostCode.FORM - 1, GhostCode.FORM, GhostCode.FORM + 1]:
		var made := bytes.slice(0, -2)
		made[2] = other
		made.append_array(GhostCode._check(made))
		var words := GhostCode.PAGE + GhostCode.letters(made)
		check((GhostCode.read(words) != null) == (other == GhostCode.FORM) and GhostCode.old_news(words) == ["", GhostCode.NEW, GhostCode.OLD][signi(other - GhostCode.FORM)], "version %d is recognized" % other)
		var with := MapCode.link({"name": "Hill", "recipe": {"way": 1, "stops": [[0.5, 0.4], [0.51, 0.41]]}}, words.get_slice("#", 1))
		var map := MapCode.read(with)
		check(map.get("name") == "Hill" and map.has("ghost") == (other == GhostCode.FORM) and map.get("lost", "") == GhostCode.old_news(words), "and a map it came with is good either way")
	bytes[20] ^= 1
	check(GhostCode.old_news(GhostCode.PAGE + GhostCode.letters(bytes)) == "" and GhostCode.old_news("hello") == "", "a damaged one isn't called old")
	# Times from before 0.4.
	Records.keep("rome", 1, 50.0, g)
	var old := ConfigFile.new()
	old.load(Records.FILE)
	old.erase_section("form")
	old.set_value("best_lap", "Pikes Peak", 171.5)
	old.save(Records.FILE)
	Records._times = null
	check(Records.ghost("rome", 1) == null and Records.best("rome", 1) == 0.0 and Records._times.get_value("before_04_laps", "rome/1") == 50.0, "times and ghosts from before 0.4 don't count")
	# From 0.4, when some of the tracks had other roads.
	Records.keep("rome", 1, 51.0, g)
	Records.keep("stelvio", 1, 52.0, g)
	Records._times.set_value("form", "era", 4)
	Records._save()
	Records._times = null
	check(Records.best("rome", 1) == 51.0 and Records.ghost("rome", 1) != null, "times from 0.4 still count where the road is the same")
	check(Records.best("stelvio", 1) == 0.0 and Records.ghost("stelvio", 1) == null and Records._times.get_value("before_041_laps", "stelvio/1") == 52.0 and FileAccess.file_exists(Records.OLDER_ROADS + "stelvio_1.ghost"), "and are kept aside where it's new")
	Records.forget("rome")
	# Coins are in the same file.
	var coins := Shop.bank
	Shop.bank = 777
	Shop.keep()
	Records.keep("rome", 0, 60.0, null)
	Shop.bank = 0
	Shop.restore()
	check(Shop.bank == 777, "a new best time leaves the coins alone")
	Shop.bank = coins
	Shop.keep()
	Records.forget("rome")
	Records.keep("monaco", 0, g.time, g)
	Records.add_friend(GhostCode.read(Records.link("monaco", 0)))
	Records._times = null
	check(Records.best("monaco", 0) > 0.0 and Records.ghost("monaco", 0) != null, "new ones do, and only start over once")

	Main.track_index = Main.TRACKS.find("monaco")
	Main.trial = true
	change_scene_to_file("res://main.tscn")
	await process_frame
	while current_scene == null or not current_scene.is_node_ready() or Curtain.up:
		await process_frame
	var m = current_scene
	check(m.solo and absf(m.best - g.time) < 0.001, "a time trial knows the time to beat")
	m._menu.open(Menu.Page.SETUP)
	check(m._menu.get_children().any(func(c: Node) -> bool: return c is InkButton and c.words == "SHARE CARD" and not c.disabled), "its page can share the ghost")
	m._menu.go_pressed.emit()
	await process_frame
	while m.countdown > 0.0:
		await process_frame
	for i in 40:
		await physics_frame
	check(m._ghosts.size() == 2 and m._ghosts[0]._shown and m._lap_ghost.spots.size() > 1, "both ghosts are on the road, and this lap is being recorded")
	m.kart.lap_time = 1.2
	m.kart.progress = m.track.lap_length * (m.kart.lap + 1) - 0.01
	m.kart.speed = 20.0
	m.best = 1000.0
	for i in 6:
		await physics_frame
	check(m.kart.finish_time > 0.0 and m._record, "one lap is the whole time trial")
	while m.phase != m.Phase.DONE:
		await physics_frame
	await physics_frame
	var told: Array = m._menu.results.map(func(r: Array) -> String: return r[1])
	check(told == ["YOUR TIME", "OLD BEST", "TESTER'S GHOST"], "then it says how it went: %s" % [told])
	var after: Array = m._menu.get_children().filter(func(c: Node) -> bool: return c is InkButton and not c.is_queued_for_deletion()).map(func(c: InkButton) -> String: return c.words)
	check(after.has("AGAIN!") and after.has("RETURN"), "and to go again, or return")
	m._menu.quit_pressed.emit()
	check(m._menu.page == Menu.Page.SETUP, "returning leads to the track's page")
	for i in 2:
		for b in m._menu.get_children():
			if b is InkButton and not b.is_queued_for_deletion() and b.words == ("REMOVE GHOST" if i == 0 else "SURE?"):
				b.pressed.emit()
				break
	check(Records.ghost("monaco", 0, true) == null and Records.ghost("monaco", 0) != null and m._menu.ghost_note == "TESTER'S GHOST IS GONE", "a friend's ghost can be removed")
	m._menu.go_pressed.emit()
	check(m.phase == m.Phase.RACING and m.kart.finish_time == 0.0 and m.countdown > 0.0 and m._ghosts.size() == 1, "and it can be raced again")
	check(m.best < 6.0 and Records.best("monaco", 0) < 6.0, "a faster lap is a new record (%.2f)" % m.best)
	Records.forget("monaco")
	check(Records.ghost("monaco", 0) == null and Records.best("monaco", 0) == 0.0, "and forgetting clears it all")
	# A link tapped while the menus are up leads to the track it's for.
	g.weather = Weather.RAIN
	Records.keep("monaco", Weather.RAIN, g.time, g)
	var sent := Records.link("monaco", Weather.RAIN)
	m._welcome(GhostCode.read(sent))
	check(m._hud["said"].text.ends_with("MONACO") and current_scene == m, "a link doesn't interrupt a race")
	Main.track_index = Main.TRACKS.find("rome")
	Main.trial = false
	Main.weather = 0
	change_scene_to_file("res://main.tscn")
	await process_frame
	while current_scene == null or current_scene == m or not current_scene.is_node_ready() or Curtain.up:
		await process_frame
	m = current_scene
	m._welcome(GhostCode.read(sent))
	while current_scene == null or current_scene == m or not current_scene.is_node_ready() or Curtain.up:
		await process_frame
	m = current_scene
	check(m._here == "monaco" and m.track.weather == Weather.RAIN and m.solo and m._menu.page == Menu.Page.SETUP and m._menu.ghost_note.begins_with("TESTER"), "but leads to its track from the menus")
	Records.forget("monaco")
	print("%d failures" % failed)
	quit(mini(failed, 1))
