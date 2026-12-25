extends SceneTree
## Builds the cup tracks from tests/data/places.json with the same map maker players use.
## godot --headless --path game -s res://tests/build_cups.gd -- <folder to save in> <name>...


func _initialize() -> void:
	_run.call_deferred()


func _until(test: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000
	while not test.call() and Time.get_ticks_msec() < end:
		await process_frame
	return test.call()


func _run() -> void:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/places.json"))
	var args := OS.get_cmdline_user_args()
	for key in args.slice(1):
		var place: Array = places[key]
		var maker := MapMaker.new()
		root.add_child(maker)
		await process_frame
		maker.set_way(MapMaker.Way.STOPS if place[2] == "loop" else MapMaker.Way.A_TO_B)
		for p: Array in place[3]:
			maker._stops.append([(p[1] + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(p[0]))) / PI) / 2.0])
		maker._place = place[0]
		maker._hint = ""
		maker._plan()
		if not await _until(func() -> bool: return not maker._route.is_empty() and maker.store._asked.is_empty() and maker._busy == "", 45.0):
			print("FAIL ", key, " no way through: ", maker._hint)
			maker.queue_free()
			continue
		maker._hint = ""
		maker.build()
		if not await _until(func() -> bool: return not maker._made.is_empty() or (maker._busy == "" and maker._hint != ""), 90.0) or maker._made.is_empty():
			print("FAIL ", key, " not built: ", maker._hint)
			maker.queue_free()
			continue
		var made: Dictionary = maker._made
		TrackShelf.remove(maker._made_id)
		made["name"] = place[0]
		made["city"]["look"] = place[1]
		made.erase("recipe")
		var path := "%s/%s.json" % [args[0], key]
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(made))
		file.close()
		# How much the road turns, in degrees for each kilometer. Straight streets score under 400.
		var points: Array = made["points"]
		var turn := 0.0
		for i in range(1, points.size() - 1):
			var a := Vector2(points[i][0] - points[i - 1][0], points[i][2] - points[i - 1][2])
			var b := Vector2(points[i + 1][0] - points[i][0], points[i + 1][2] - points[i][2])
			turn += absf(rad_to_deg(a.angle_to(b)))
		var signs := []
		for s: Dictionary in made["city"]["signs"]:
			signs.append(str(s.get("text", s.get("words", ""))))
		print("built %-15s %5d m %s climb %3d m  turns %4d/km  %4d buildings %4d trees %4d KB %s %s" % [key, made["length"], "open" if made["open"] else "loop", made["climb"], turn / made["length"] * 1000.0, made["city"]["buildings"].size(), made["city"]["trees"].size(), FileAccess.get_file_as_bytes(path).size() / 1024, made["city"]["region"], ", ".join(signs.slice(0, 5))])
		maker.queue_free()
	quit()
