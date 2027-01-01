extends SceneTree
## Builds one route of the world test (tests/world.txt) the way the game builds a custom map, and notes how that went.
## Called by tools/world_test.sh, one route at a time, each with a map cache of its own.
## Usage: godot --headless --path . -s res://tests/build_world.gd -- <folder> <name>

const PATIENCE := 100000


func _initialize() -> void:
	_run.call_deferred()


static func routes() -> Dictionary:
	var out := {}
	for line in FileAccess.get_file_as_string("res://tests/world.txt").split("\n"):
		var f := line.split(" ", false)
		if f.size() == 4 and not line.begins_with("#"):
			out[f[0]] = {"kind": f[1], "loop": f[2] == "loop", "stops": Array(f[3].split(";")).map(func(p: String) -> Array:
				var at := p.split_floats(",")
				return [(at[1] + 180.0) / 360.0, (1.0 - asinh(tan(deg_to_rad(at[0]))) / PI) / 2.0])}
	return out


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var route: Dictionary = routes()[args[1]]
	var maker := MapMaker.new()
	root.add_child(maker)
	maker.remake({"id": "", "name": args[1].to_upper(), "look": "day", "recipe": {"way": MapMaker.Way.STOPS if route["loop"] else MapMaker.Way.A_TO_B, "stops": route["stops"], "line": []}})
	var began := Time.get_ticks_msec()
	var tried: CityMaker = null
	var said := ""
	var quiet := 0
	while maker._made.is_empty() and Time.get_ticks_msec() - began < PATIENCE:
		await process_frame
		tried = maker._city if maker._city else tried
		if maker._hint != "":
			said = maker._hint
		# Nothing going on and nothing made: it has given up.
		quiet = quiet + 1 if maker._busy == "" and maker._city == null and said != "" and Time.get_ticks_msec() - began > 9000 else 0
		if quiet > 300:
			break
	var note := {"name": args[1], "kind": route["kind"], "seconds": snappedf((Time.get_ticks_msec() - began) / 1000.0, 0.1)}
	if maker._made.is_empty():
		note["made"] = "nothing"
		note["why"] = said
	else:
		note["made"] = "city" if maker._made.has("real") else "plain"
		if note["made"] == "plain":
			if tried:
				note["why"] = "given up: " + (tried.problem if tried.problem != "" else "a broken line")
			else:
				note["why"] = "unsuited: %.1f km, %d%% town" % [maker._route["length"] / 1000.0, roundi(CityTiles._town_share(maker._route, maker._net, maker._tiles_here()) * 100.0)]
		var file := FileAccess.open("%s/%s.json" % [args[0], args[1]], FileAccess.WRITE)
		file.store_string(JSON.stringify(maker._made))
		file.close()
	var out := FileAccess.open("%s/%s.note" % [args[0], args[1]], FileAccess.WRITE)
	out.store_string(JSON.stringify(note))
	out.close()
	print("BUILT %-13s %s" % [args[1], JSON.stringify(note)])
	quit()
