extends SceneTree
## Makes custom maps on random roads all over the world, to find what goes wrong on roads nobody has picked.
## One at a time, because the map service allows four connections. The same number gives the same roads.
## godot --headless --path . -s res://tests/build_random.gd -- <folder> [number] [names]

## [latitude, longitude, how far around in degrees]
const AROUND := {
	"norway": [61.2, 7.1, 0.25], "faroe": [62.1, -7.0, 0.1], "iceland": [64.1, -21.2, 0.2], "highlands": [57.3, -5.4, 0.2], "wales": [52.95, -3.9, 0.15], "cornwall": [50.2, -5.4, 0.12],
	"tyrol": [47.1, 11.4, 0.2], "dolomites": [46.5, 11.9, 0.15], "corsica": [42.2, 8.8, 0.15], "mallorca": [39.8, 2.75, 0.1], "crete": [35.25, 24.2, 0.15], "greece": [39.7, 21.6, 0.2],
	"netherlands": [52.3, 4.9, 0.2], "venice": [45.5, 12.25, 0.08], "poland": [52.0, 19.5, 0.3], "romania": [45.6, 25.4, 0.2], "istria": [45.2, 13.9, 0.15], "blacksea": [40.95, 40.3, 0.12],
	"morocco": [31.3, -7.4, 0.25], "egypt": [25.7, 32.6, 0.08], "namibia": [-22.6, 17.1, 0.15], "capetown": [-34.0, 18.45, 0.12], "kenya": [-0.4, 36.95, 0.2], "ethiopia": [9.05, 38.75, 0.08],
	"oman": [23.2, 57.4, 0.2], "nepal": [27.75, 85.4, 0.12], "kerala": [10.05, 77.05, 0.12], "delhi": [28.6, 77.2, 0.1], "bhutan": [27.45, 89.6, 0.12], "vietnam": [22.8, 104.95, 0.15],
	"bali": [-8.45, 115.25, 0.12], "taiwan": [24.18, 121.4, 0.12], "hokkaido": [43.3, 142.4, 0.2], "nagasaki": [32.76, 129.87, 0.06], "seoul": [37.55, 127.0, 0.08], "newzealand": [-44.9, 168.7, 0.2],
	"tasmania": [-42.9, 147.2, 0.12], "outback": [-23.7, 133.85, 0.12], "hawaii": [20.8, -156.4, 0.12], "alaska": [61.2, -149.6, 0.15], "colorado": [39.6, -105.6, 0.2], "utah": [38.6, -109.5, 0.15],
	"iowa": [42.0, -93.6, 0.2], "manhattan": [40.75, -73.98, 0.03], "vermont": [44.2, -72.7, 0.2], "keys": [24.7, -81.2, 0.12], "medellin": [6.25, -75.57, 0.08], "atacama": [-22.9, -68.2, 0.12],
	"peru": [-13.5, -71.95, 0.12], "patagonia": [-41.1, -71.4, 0.15], "rio": [-22.95, -43.25, 0.08], "quebec": [47.3, -71.0, 0.2]}
const TRIES := 7


func _initialize() -> void:
	_run.call_deferred()


func _until(test: Callable, seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_no := int(args[1]) if args.size() > 1 else 1
	var names: Array = Array(args.slice(2)) if args.size() > 2 else AROUND.keys()
	DirAccess.make_dir_recursive_absolute(args[0])
	for name: String in names:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(name) + seed_no
		var area: Array = AROUND[name]
		var said := ""
		for turn in TRIES:
			var lat: float = area[0] + rng.randf_range(-1, 1) * area[2]
			var lon: float = area[1] + rng.randf_range(-1, 1) * area[2]
			said = await _make(name, lat, lon, rng, "%s/%s_%d.json" % [args[0], name, seed_no])
			if said.begins_with("built"):
				break
			print("  %s, try %d: %s" % [name, turn + 1, said])
		print("%s %s" % ["MADE" if said.begins_with("built") else "NONE", said if said.begins_with("built") else name])
	quit()


## Looks at an area about 5 km across and takes a random drive on the roads there.
func _make(name: String, lat: float, lon: float, rng: RandomNumberGenerator, path: String) -> String:
	var maker := MapMaker.new()
	root.add_child(maker)
	await process_frame
	var out := await _drive(maker, name, lat, lon, rng, path)
	maker.queue_free()
	await process_frame
	return out


func _drive(maker: MapMaker, name: String, lat: float, lon: float, rng: RandomNumberGenerator, path: String) -> String:
	var n := float(1 << RoadNet.ZOOM)
	var mid := Vector2((lon + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(lat))) / PI) / 2.0) * n
	var keys: Array[Vector2i] = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			keys.append(Vector2i(mid.floor()) + Vector2i(x, y))
	var ready := [false]
	maker.store.need(keys, func() -> void: ready[0] = true)
	await _until(func() -> bool: return ready[0], 60.0)
	if not ready[0]:
		return "the map didn't load"
	var parts := {}
	for key in keys:
		parts[key] = maker.store.tiles[Vector3i(key.x, key.y, RoadNet.ZOOM)]["net"]
	var net := RoadNet.join(parts)
	var spots := Array(net.edges).filter(func(i: int) -> bool: return net._group_size[net._group[i]] >= 40)
	if spots.is_empty():
		return "no roads"
	var said := "no way"
	for turn in 60:
		var loop := rng.randf() < 0.25
		var stops := PackedVector2Array([net.spots[spots[rng.randi() % spots.size()]]])
		for k in 2 if loop else 1:
			stops.append(net.spots[spots[rng.randi() % spots.size()]])
		if stops[0].distance_to(stops[1]) < 900.0 or (loop and stops[0].distance_to(stops[2]) < 900.0):
			continue
		var found := net.route(stops, loop)
		if found.has("error") or not found["missed"].is_empty() or found["length"] < 1500.0 or found["length"] > (6000.0 if loop else 12000.0):
			continue
		var ends: Array = []
		for p in stops:
			ends.append([(p.x / net.tile_size + net.origin.x) / n, (p.y / net.tile_size + net.origin.y) / n])
		maker.set_way(MapMaker.Way.STOPS if loop else MapMaker.Way.A_TO_B)
		maker._stops.assign(ends)
		maker._place = name
		maker._hint_until = 0
		maker._plan()
		var began := Time.get_ticks_msec()
		await _until(func() -> bool: return maker.store._asked.is_empty() and (not maker._route.is_empty() or (Time.get_ticks_msec() > began + 1000 and maker._hint_until > Time.get_ticks_msec())), 45.0)
		if maker._route.is_empty():
			said = "no route: %s" % maker._hint
			continue
		maker._hint_until = 0
		maker.build()
		await _until(func() -> bool: return not maker._made.is_empty() or maker._hint_until > Time.get_ticks_msec(), 60.0)
		if maker._made.is_empty():
			said = "refused: %s" % maker._hint
			print("  %s %s" % [name, said])
			continue
		var made: Dictionary = maker._made
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(made))
		file.close()
		return "built %s: %d m, climb %d m, %s, %d buildings" % [name, made["length"], made["climb"], "loop" if loop else "A to B", made["city"]["buildings"].size()]
	return said
