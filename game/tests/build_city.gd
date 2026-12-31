extends SceneTree
## Makes a real city from the map tiles players download, as the map builder would.
## godot --headless --path . -s res://tests/build_city.gd -- <file to write> <name> <lat,lon> <lat,lon> <lat,lon> ...


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var n := float(1 << RoadNet.ZOOM)
	var world := PackedVector2Array()
	for a in args.slice(2):
		var p := a.split_floats(",")
		world.append(Vector2((p[1] + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(p[0]))) / PI) / 2.0) * n)
	var low := world[0]
	var high := world[0]
	for p in world:
		low = low.min(p)
		high = high.max(p)
	low -= Vector2.ONE * 0.36
	high += Vector2.ONE * 0.36
	var keys: Array[Vector2i] = []
	for x in range(int(low.x), int(high.x) + 1):
		for y in range(int(low.y), int(high.y) + 1):
			keys.append(Vector2i(x, y))
	var store := GeoStore.new()
	root.add_child(store)
	await process_frame
	var here := [false]
	store.need(keys, func() -> void: here[0] = true)
	var end := Time.get_ticks_msec() + 60000
	while not here[0] and Time.get_ticks_msec() < end:
		await process_frame
	if not here[0]:
		print("CITY the map didn't load")
		quit(1)
		return
	var tiles := {}
	var parts := {}
	var heights := {}
	for key in keys:
		tiles[key] = store.tiles[Vector3i(key.x, key.y, RoadNet.ZOOM)]["tile"]
		parts[key] = store.tiles[Vector3i(key.x, key.y, RoadNet.ZOOM)]["net"]
		heights[key] = store.heights[key]
	var net := RoadNet.join(parts)
	var stops := PackedVector2Array()
	for p in world:
		stops.append((p - Vector2(net.origin)) * net.tile_size)
	var route := net.route(stops, true, PackedVector2Array(), true)
	if route.has("error"):
		print("CITY ", route["error"])
		quit(1)
		return
	var first := args[2].split_floats(",")
	var from := Time.get_ticks_msec()
	var maker := CityTiles.ready(args[1], route, net, tiles, heights, Region.at(first[0], first[1]))
	var began := Time.get_ticks_msec()
	while not maker.work(12.0):
		pass
	print("CITY %s: %d tiles, reading %d ms, making %d ms, slowest %s" % [args[1], keys.size(), began - from, Time.get_ticks_msec() - began, maker.times.keys().filter(func(k: String) -> bool: return maker.times[k] > 60000).map(func(k: String) -> String: return "%s %d" % [k, maker.times[k] / 1000])])
	if maker.problem != "":
		print("CITY PROBLEM: ", maker.problem, "  route %d m" % route["length"])
	else:
		var real: Dictionary = maker.out["real"]
		var city: Dictionary = maker.out["city"]
		print("CITY %d m, turns %s, pads %s, %d streets (%d named), %d barricades, %d walls, %d buildings (%d on the race), monuments %s, no room for %s, %d parks, %d trees, %d rails, landmarks %s, region %s" % [maker._run[-1], real["turns"], maker.out["boost_pads"], maker._chains.size(),
			maker._chains.filter(func(c: CityMaker.Chain) -> bool: return c.name != "").size(), real["closures"].size(), real["walls"].size(), city["buildings"].size(), city["buildings"].filter(func(b: Dictionary) -> bool: return b.has("n")).size(),
			real.get("monuments", []).map(func(m: Array) -> String: return "%s %.2f" % [m[0], m[5]]), maker.missing, real["ground"]["parks"].size(), city["trees"].size(), real["lines"].filter(func(l: Array) -> bool: return l[0] == 2).size(), city["landmarks"].map(func(l: Dictionary) -> String: return l["kind"]), city["region"]])
		var said := {}
		for r: Array in maker._route:
			said["%s (%s, %.1f m)" % [r[0].name, r[0].kind, r[0].row]] = true
		print("CITY along ", said.keys())
		var file := FileAccess.open(args[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(maker.out, "", false))
		file.close()
	store.queue_free()
	await process_frame
	quit()
