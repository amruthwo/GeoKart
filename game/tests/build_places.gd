extends SceneTree
## Builds the tracks that ship with the game with the same map maker players use.
## godot --headless --path game -s res://tests/build_places.gd -- <istanbul|ankara>
## The ones marked as trials are only saved with the player's own tracks, for looking at.

const TRIALS := {
	"mirrorlake": ["Mirror Lake", "day", [[44.2860, -73.9850], [44.2985, -73.9800]]],
	"charles": ["Charles River", "day", [[42.3620, -71.1165], [42.3735, -71.1330]]],
	"chapelhill": ["Chapel Hill", "day", [[35.9250, -79.0370], [35.9420, -79.0230]]],
	"rockcreek": ["Rock Creek", "day", [[38.9370, -77.0520], [38.9580, -77.0440]]],
	"iowa": ["Iowa", "day", [[42.0300, -93.5400], [42.0420, -93.5200]]],
	"levittown": ["Levittown", "day", [[40.7230, -73.5200], [40.7290, -73.5050]]],
	"goldengate": ["Golden Gate", "day", [[37.8068, -122.4750], [37.8330, -122.4806]]],
	"grandcanyon": ["Grand Canyon", "day", [[36.0225, -111.8530], [36.0375, -111.8290]]],
	"champs": ["Champs", "day", [[48.8725, 2.2985], [48.8640, 2.3235]]],
	"wharf": ["North Beach", "day", [[37.8005, -122.4105], [37.7930, -122.4030]]],
	"princes": ["Princes Street", "day", [[55.9505, -3.2070], [55.9535, -3.1880]]],
	"aix": ["Aix", "day", [[43.5316, 5.4474], [43.5262, 5.4530]]],
	"kyoto": ["Kyoto", "day", [[35.0037, 135.7690], [35.0037, 135.7788]]],
	"far": ["Nice to Menton", "day", [[43.6960, 7.2560], [43.7750, 7.5000]]],
	"diagonal": ["Across Osaka", "day", [[34.6200, 135.4300], [34.7450, 135.6000]]],
	"long": ["Long Kyoto", "day", [[34.9600, 135.7600], [35.0440, 135.7600]]],
}
const PLACES := {
	"istanbul": ["Istanbul", "day", [[41.0174, 28.9728], [41.0225, 28.9742], [41.0242, 28.9738], [41.0283, 28.9733], [41.0262, 28.9668], [41.0213, 28.9612], [41.0190, 28.9660]]],
	"ankara": ["Ankara", "day", [[39.9420, 32.8545], [39.9402, 32.8622], [39.9335, 32.8600], [39.9288, 32.8552], [39.9268, 32.8437], [39.9290, 32.8405], [39.9385, 32.8440]]],
}


func _initialize() -> void:
	_run.call_deferred()


func _until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return test.call()


func _run() -> void:
	for key in OS.get_cmdline_user_args():
		var maker := MapMaker.new()
		root.add_child(maker)
		await process_frame
		var place: Array = PLACES.get(key, TRIALS.get(key))
		maker.set_way(MapMaker.Way.STOPS if PLACES.has(key) else MapMaker.Way.A_TO_B)
		for p: Array in place[2]:
			maker._stops.append([(p[1] + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(p[0]))) / PI) / 2.0])
		maker._place = place[0]
		maker._plan()
		if not await _until(func() -> bool: return not maker._route.is_empty() and maker.store._asked.is_empty(), 70.0):
			print("FAIL ", key, " no way through: ", maker._hint)
			continue
		var began := Time.get_ticks_msec()
		if maker._route["city"]:
			maker._route = maker._route["plain"]     # these come from the plain track maker
		maker.build()
		if not await _until(func() -> bool: return not maker._made.is_empty() or maker._hint_until > Time.get_ticks_msec(), 70.0) or maker._made.is_empty():
			print("FAIL ", key, " not built: ", maker._hint)
			continue
		var made: Dictionary = maker._made
		made["name"] = place[0]
		made["city"]["look"] = place[1]
		made.erase("recipe")
		var path := "res://tracks/%s.json" % key if PLACES.has(key) else "user://tracks/%s.json" % key
		if not PLACES.has(key):
			TrackShelf.save(made, key)
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(made))
		file.close()
		var m: TrackMaker = maker._maker
		var real: int = made["city"]["buildings"].filter(func(b: Dictionary) -> bool: return not b.has("x")).size()
		print("  %d real buildings, %d made up, %d street squares, %d trees, map %s" % [real, made["city"]["buildings"].size() - real, m._lanes.size(), made["city"]["trees"].size(), "complete" if m._complete else "patchy"])
		print("built %s: %d m, climb %d m, %d buildings, %d KB, landmarks %s, %.1f s" % [key, made["length"], made["climb"], made["city"]["buildings"].size(), FileAccess.get_file_as_bytes(path).size() / 1024,
			made["city"]["props"].filter(func(p: Array) -> bool: return Landmarks.has(p[0])).map(func(p: Array) -> String: return p[0]), (Time.get_ticks_msec() - began) / 1000.0])
		maker.queue_free()
	quit()
