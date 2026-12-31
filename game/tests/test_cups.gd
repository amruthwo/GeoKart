extends SceneTree
## godot --headless --path game -s res://tests/test_cups.gd -- points
## godot --headless --path game -s res://tests/test_cups.gd -- <part> <of how many>
## The second form races eight CPU cars on that share of the 40 cup tracks. A track's name races just that one.

var _failed := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed += int(not ok)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 1 and args[0] != "points":
		# One track by name, with the laps it's raced over.
		var laps := 1
		for cup in Cups.LIST + [Cups.EXTRAS]:
			for t: Array in cup["tracks"]:
				if t[0] == args[0]:
					laps = t[2]
		_race(args[0], laps)
	elif args.size() < 2:
		_points()
		_own_cups()
	else:
		var i := 0
		for cup in Cups.LIST:
			for t: Array in cup["tracks"]:
				if i % int(args[1]) == int(args[0]):
					_race(t[0], t[2])
				i += 1
	quit(1 if _failed else 0)


func _points() -> void:
	Cups.path = "user://test_cups.cfg"
	DirAccess.remove_absolute(Cups.path)
	Cups.restore()
	check(Cups.LIST.size() == 10 and Cups.LIST.all(func(c: Dictionary) -> bool: return c["tracks"].size() == 4), "ten cups of four races")
	var good := true
	for cup in Cups.LIST:
		for t: Array in cup["tracks"]:
			good = good and FileAccess.file_exists("res://tracks/%s.json" % t[0]) and Cups.picture(t[0]) != null
	check(good, "every race has a track and a picture")
	Cups.begin(2, 1, 4, 7)
	check(Cups.run["cars"].size() == 8 and Cups.run["cars"][0] == 4 and Cups.run["cars"].count(4) == 1, "seven rivals in other cars")
	var rival: int = Cups.run["cars"][3]
	var cars := Cups.lineup(rival)
	check(cars[0] == rival and cars[3] == 4, "switching to a rival's car swaps with them")
	var first := [0, 1, 2, 3, 4, 5, 6, 7]
	var last := [1, 2, 3, 4, 5, 6, 7, 0]
	check(not Cups.run.has("grid"), "the first race has the usual grid")
	check(Cups.finish_race(first) == 0 and Cups.run["points"][0] == 10 and Cups.run["points"][7] == 1, "points from 10 down to 1")
	var here := Track.load_file("res://tracks/monaco.json")
	var next := Race.new(here, Cups.lineup(Cups.run["cars"][0]), 1, 3, [], 1, Cups.run["grid"])
	check(next.order == first and next.karts[0].rank == 1, "the winner starts the next race in front")
	next = Race.new(here, Cups.lineup(Cups.run["cars"][0]), 1, 3, [], 1, last)
	check(next.karts[0].rank == 8, "and last place at the back")
	# A fast start: the same race with and without it.
	var far := []
	for hits in [0, 1, 3]:
		var run := Race.new(here, [0, 1] as Array[int], 1, 3)
		for t in 150:
			var inputs: Array[KartInput] = [KartInput.new(), KartInput.new()]
			for one in inputs:
				one.throttle = 1.0
			inputs[0].launch = hits if t == 0 else 0
			run.step(inputs, 1.0 / 60)
		far.append(run.karts[0].progress)
	check(far[1] > far[0] + 1.0 and far[2] > far[1] + 4.0, "hitting the countdown gives a faster start (%.1f, %.1f, %.1f m)" % far)
	Cups.run = {}
	Cups.restore()
	check(Cups.run["race"] == 1 and Cups.run["points"][1] == 8, "a cup carries on after a restart")
	Cups.finish_race(last)
	check(Cups.run["points"][0] == 11 and Cups.run["points"][1] == 18, "points add up")
	Cups.finish_race(first)
	check(Cups.standings(first) == [0, 1, 2, 3, 4, 5, 6, 7] or Cups.standings(first)[0] == 1, "standings follow the points")
	var place := Cups.finish_race(first)
	check(place == 2 and Cups.trophy(2, 1) == 2 and Cups.trophy(2, 0) == 0 and Cups.run.is_empty(), "31 points against 34 is silver")
	Cups.begin(2, 1, 0, 7)
	for i in 4:
		place = Cups.finish_race(first)
	check(place == 1 and Cups.trophy(2) == 1, "a better trophy replaces it")
	Cups.begin(2, 1, 0, 7)
	for i in 4:
		place = Cups.finish_race(last)
	Cups.restore()
	check(place == 8 and Cups.trophy(2) == 1, "and a bad day never takes it away")


## Cups the player puts together, and maps sent as text.
func _own_cups() -> void:
	var before := Cups.all().size()
	var at := Cups.add_cup(Cups.free_name(), ["paris", "monaco", "london", "nowhere"])
	Cups.restore()
	check(at == before and Cups.all()[at]["tracks"][0][1] == "PARIS" and not Cups.whole(at), "a cup of the player's own is kept, and notices missing maps")
	Cups.mine[-1]["ids"][3] = "osaka"
	check(Cups.whole(at), "and is whole again")
	Cups.begin(at, 1, 0, 7)
	Cups.drop_cup(at)
	check(Cups.all().size() == before and Cups.run.is_empty(), "deleting it ends its race")
	for way in 3:
		var spots := [[0.51234567, 0.35123456], [0.5124, 0.3513], [0.5126, 0.3511]]
		if way == MapMaker.Way.DRAW:
			for i in 1500:
				spots.append([0.5126 + i * 0.0000004, 0.3511])
		var code := MapCode.write({"name": "Şile Yolu", "city": {"look": "night"}, "recipe": {"way": way, "stops": spots if way < 2 else [], "line": spots if way == 2 else []}})
		var back := MapCode.read("hello\n%s\nbye" % code)
		var got: Array = back.get("recipe", {}).get("line" if way == 2 else "stops", [])
		check(back.get("name") == "Şile Yolu" and back["look"] == "night" and back["recipe"]["way"] == way and absf(got[0][0] - spots[0][0]) < 1e-8 and absf(got[-1][0] - spots[-1][0]) < 1e-8, "a map survives being sent as text (%d letters)" % code.length())
	_links()
	var bad := true
	for words: String in ["", "hello", MapCode.MARK, MapCode.MARK + "AAAA", MapCode.MARK + "zzzzzzzzzzzzzzzzzzzzzz", MapCode.MARK + "__________8"]:
		bad = bad and MapCode.read(words).is_empty()
	check(bad, "nonsense isn't taken for a map")


## Maps as links, alone or with a ghost, and finding the ones that are here already.
func _links() -> void:
	var road := Track.load_file("res://tracks/monaco.json")
	var g := Ghost.new()
	var bot := AutoDriver.new()
	var kart := KartSim.new()
	kart.place(road, road.grid_at(9.0))
	for i in 1200:
		g.note(kart)
		kart.step(bot.drive(kart, road), road, 1.0 / 60.0)
	g.track = "map:0:1,2:3,4"
	g.length = roundi(road.lap_length)
	g.time = 20.0
	g.name = "TESTER"
	g.look = {"paint": 0, "rims": 0, "graphic": 0}
	var lap := GhostCode.write(g, road)
	for way in 3:
		var spots := []
		for i in (500 if way == 2 else 2 + way * 5):
			spots.append([0.5123456789 + i * 0.0000012 + sin(i * 0.3) * 0.0000004, 0.3512345678 - i * 0.0000007])
		var recipe := {"way": way, "stops": spots if way < 2 else [], "line": spots if way == 2 else []}
		var map := {"name": "Şile Yolu", "city": {"look": "night"}, "recipe": recipe}
		for ghost: String in ["", lap]:
			var link := MapCode.link(map, ghost)
			var back := MapCode.read("Look: %s !" % link)
			var got: Array = back.get("recipe", {}).get("line" if way == 2 else "stops", [])
			var off := 0.0
			for i in got.size():
				off = maxf(off, maxf(absf(got[i][0] - spots[i][0]), absf(got[i][1] - spots[i][1])) * 4e7)
			check(back.get("name") == "Şile Yolu" and back["look"] == "night" and got.size() == spots.size() and off < 0.3 and back.has("ghost") == (ghost != ""), "a map%s survives as a link (%d letters, %.2f m off)" % [" with a ghost" if ghost != "" else "", link.length(), off])
			if ghost != "":
				check(back["ghost"].name == "TESTER" and GhostCode.fill(back["ghost"], road) and back["ghost"].spots.size() == g.spots.size(), "and so does the lap on it")
			var card := QrCode.picture(QrCode.make(MapCode.PAGE, GhostCode.digits(link)))
			card.resize(780, 780, Image.INTERPOLATE_NEAREST)
			check(MapCode.read(Links.read_picture(card.save_jpg_to_buffer(0.5))).hash() == back.hash() or ghost != "" and MapCode.read(Links.read_picture(card.save_jpg_to_buffer(0.5)))["ghost"].packed == back["ghost"].packed, "and as a card (%d squares)" % QrCode.make(MapCode.PAGE, GhostCode.digits(link)).size())
			var held := true
			for i in 60:
				var at := randi_range(MapCode.PAGE.length(), link.length() - 2)
				# The last letters can hold bits that don't matter.
				var said := MapCode.read(link.left(at) + ("A" if link[at] != "A" else "B") + link.substr(at + 1))
				held = held and (said.is_empty() or said.get("recipe") == back["recipe"] and said["name"] == back["name"] and said["look"] == back["look"])
			check(held and MapCode.read(link.left(link.length() / 2)).is_empty(), "damaged ones are refused")
		# The same map again, after it was saved.
		var made: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/monaco.json"))
		made.merge({"name": "MINE", "length": 1000, "open": false, "climb": 5, "version": TrackMaker.VERSION, "recipe": recipe}, true)
		var id := TrackShelf.save(made, "test%d" % way)
		check(TrackShelf.find(MapCode.read(MapCode.link(map))["recipe"]) == id, "a map that's here already is recognized")
		check(Records.home_of(_of(Records.road_key(id))) == id and MapCode.read(Records.link(id, 0)).is_empty(), "and its ghosts find it")
		Records.keep(id, 0, g.time, g)
		var both := MapCode.read(Records.link(id, 0))
		check(both.has("ghost") and Records.add_friend(both["ghost"], id)[1] == id and Records.ghost(id, 0, true) != null, "sending a ghost from a custom map brings the map")
		TrackShelf.remove(id)
	check(Records._same_road("map:1:20,30:40,50", "map:1:21,30:40,49") and not Records._same_road("map:1:20,30:40,50", "map:1:23,30:40,50") and not Records._same_road("map:1:20,30:40,50", "monaco"), "rounding doesn't tell roads apart")


func _of(road: String) -> Ghost:
	var g := Ghost.new()
	g.track = road
	return g


func _race(id: String, laps: int) -> void:
	var track := Track.load_file("res://tracks/%s.json" % id)
	var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], laps, 5)
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(race, 2, 50 + i))
	var tight := INF
	var steep := 0.0
	for i in range(2, track.size() - 2):
		var a := Track._flat(track.centers[i] - track.centers[i - 1])
		var b := Track._flat(track.centers[i + 1] - track.centers[i])
		tight = minf(tight, a.length() / maxf(a.angle_to(b), 0.0001))
		steep = maxf(steep, absf(track.centers[i + 1].y - track.centers[i].y) / b.length())
	var highest := 0.0
	while race.time < 800.0 and race.karts.any(func(k: KartSim) -> bool: return k.finish_time == 0.0):
		var inputs: Array[KartInput] = []
		for i in 8:
			inputs.append(drivers[i].drive(race.karts[i], track))
		race.step(inputs, 1.0 / 60.0)
		for k in race.karts:
			highest = maxf(highest, k.pos.y - k.hit.height)
	var times := race.karts.map(func(k: KartSim) -> float: return k.finish_time)
	var ok: bool = times.min() > 25.0 and times.max() < 780.0
	check(ok, "%s: won in %.0f s, last home in %.0f s, average %.0f mph" % [id, times.min(), times.max(), track.lap_length * laps / maxf(times.min(), 1.0) * 2.237])
	check(highest < 7.0 and tight > track.half_width + track.verge and steep < 0.35, "%s: nobody is launched (%.1f m), tightest corner %.0f m, steepest %.0f%%" % [id, highest, tight, steep * 100.0])
