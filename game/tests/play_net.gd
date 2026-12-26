extends SceneTree
## Two copies of the real game race each other. Run both at the same time:
## godot --headless --path game -s res://tests/play_net.gd -- host <track number> [folder for pictures]
## godot --headless --path game -s res://tests/play_net.gd -- join <code or address> [folder for pictures]
## Give each its own XDG_DATA_HOME. "join auto" uses the list of nearby games.
## Set GEOKART_BY_WEB=1 for the guest to connect the way browsers do.

var failures := 0
var _args := OS.get_cmdline_user_args()
var _who := ""


func check(ok: bool, label: String) -> void:
	print("%s %s: %s" % ["PASS" if ok else "FAIL", _who, label])
	if not ok:
		failures += 1


func _initialize() -> void:
	_who = _args[0]
	load("res://scripts/main.gd").track_index = 1
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func wait_for(what: Callable, seconds: float) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		if what.call():
			return true
		await physics_frame
	return false


func settled() -> bool:
	return current_scene != null and current_scene.is_node_ready()


func snap(name: String) -> void:
	if _args.size() < 3:
		return
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/net_%s_%s.png" % [_args[2], _who, name])


func page() -> MultiPage:
	for c in current_scene._menu.get_children():
		if c is MultiPage and not c.is_queued_for_deletion():
			return c
	return null


func _run() -> void:
	await wait_for(settled, 30.0)
	var m := current_scene
	var net := Net.shared(self)
	net.by_web = OS.get_environment("GEOKART_BY_WEB") != ""
	m._name = "SPICY NOODLE" if _who == "host" else "TURBO GECKO"
	m._menu.open(Menu.Page.MULTI)
	await wait_for(func() -> bool: return false, 0.3)
	if _who == "host":
		page().host_pressed.emit()
		check(net.role == Net.Role.HOST, "hosts a game")
		m._share(m.TRACKS[int(_args[1])])
		check(await wait_for(func() -> bool: return net.players.size() == 2 and net.all_ready(), 25.0), "someone joins and has the track")
		await wait_for(func() -> bool: return false, 0.6)
		await snap("lobby")
		page().start_pressed.emit()
	else:
		if _args[1] == "auto":
			check(await wait_for(func() -> bool: return not net.found.is_empty(), 20.0), "finds the game nearby")
			await snap("door")
			page().join_pressed.emit(net.found.keys()[0])
		else:
			page().join_pressed.emit(_args[1])
		check(await wait_for(func() -> bool: return net.role == Net.Role.GUEST, 8.0), "joins the lobby")
		await wait_for(func() -> bool: return false, 0.6)
		await snap("lobby")
	check(await wait_for(func() -> bool: return settled() and current_scene._online, 60.0), "gets to the grid")
	m = current_scene
	m.bot = AutoDriver.new()
	check(await wait_for(func() -> bool: return not m._waiting, 60.0), "everyone's ready")
	await wait_for(func() -> bool: return m.countdown <= 0.0, 5.0)
	var hops := 0
	var was: Vector3 = m._views[m.race.me].position
	var hop := 0.0
	for i in 60 * 14:
		await physics_frame
		var at: Vector3 = m._views[m.race.me].position
		if at.distance_to(was) > 1.6:
			hops += 1
			hop = maxf(hop, at.distance_to(was))
		was = at
		if i == 420:
			await snap("race")
			was = m._views[m.race.me].position
	check(m.kart.progress > 100.0, "drives (%.0f m, place %d of %d)" % [m.kart.progress, m.kart.rank, m.race.karts.size()])
	check(hops <= 3, "moves smoothly (%d hops, largest %.1f m)" % [hops, hop])
	if m._guest:
		var sizes := Array(m._guest.corrections)
		sizes.sort()
		print("  corrections: %d, usual %.3f m, worst %.2f m, %d ticks ahead of the last news" % [sizes.size(), sizes[sizes.size() / 2], sizes[-1], m._guest.tick - m._guest.host_tick])
		check(sizes.size() > 200, "keeps hearing from the host")
		check(sizes[int(sizes.size() * 0.9)] < 0.5, "agrees with the host about where it is")
	# Skip to the finish.
	if m._host:
		for i in m.race.humans:
			m.race.karts[i].lap = m.race.laps
	check(await wait_for(func() -> bool: return m.phase == m.Phase.DONE, 10.0), "sees the results")
	await wait_for(func() -> bool: return false, 0.5)
	await snap("done")
	var names: Array = m._menu.results.map(func(r: Array) -> String: return r[1])
	check("SPICY NOODLE" in names and "TURBO GECKO" in names, "with both names on the board")
	if m._host:
		check(m._menu.unfinished == 0, "nobody is left on the road")
		await wait_for(func() -> bool: return false, 1.0)
		m._menu.go_pressed.emit()
	check(await wait_for(func() -> bool: return current_scene._menu.page == Menu.Page.MULTI and not net.racing, 8.0), "returns to the lobby")
	if _who == "host":
		await wait_for(func() -> bool: return false, 1.0)
		net.leave()
		await wait_for(func() -> bool: return false, 0.5)
	else:
		check(await wait_for(func() -> bool: return net.role == Net.Role.OFF, 12.0), "hears that the host left")
		check(MultiPage.notice == "THE HOST LEFT", "and is told why")
		await wait_for(settled, 30.0)
		await wait_for(func() -> bool: return false, 0.5)
	check(current_scene._here == "test_loop" or not current_scene._borrowed, "and gets its own track back")
	print("%s FAILURES: %d" % [_who, failures])
	quit(1 if failures else 0)
