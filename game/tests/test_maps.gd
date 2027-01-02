extends SceneTree
## Builds tracks from a real map tile of Ankara, without a connection.
## godot --headless --path game -s res://tests/test_maps.gd

var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _initialize() -> void:
	GeoStore.use_services({"finder": "", "photos": "https://a.example/%d/%d.jpg", "heights": "https://a.example/%d.png", "source": "http://a.example"})
	check(GeoStore._at["finder"] == "" and GeoStore._url("photos", [1, 2]) == "https://a.example/1/2.jpg" and GeoStore._at["heights"] == GeoStore.HEIGHTS and GeoStore._at["source"] == GeoStore.SOURCE, "map services can be switched, but not to broken ones")
	GeoStore.use_services(JSON.parse_string(FileAccess.get_file_as_string("res://../services.json")))
	check(GeoStore._at == {"source": GeoStore.SOURCE, "heights": GeoStore.HEIGHTS, "photos": GeoStore.PHOTOS, "finder": GeoStore.FINDER}, "the published services are the usual ones")
	_test_land()
	var ab := [[0.0, 0.0], [10.0, 0.0]]
	check(MapMaker._place_for([5.0, 1.0], ab) == 1 and MapMaker._place_for([14.0, 1.0], ab) == 2 and MapMaker._place_for([-3.0, 0.0], ab) == 0 and MapMaker._place_for([3.0, 0.0], [ab[0]]) == 1, "a tap between A and B steers the route, and one past an end makes it longer")
	_test_looks()
	var steps := PackedVector2Array()
	for k in 7:
		steps.append_array([Vector2(0, k * 40.0), Vector2(160, k * 40.0 + 6.0)] if k % 2 == 0 else [Vector2(160, k * 40.0), Vector2(0, k * 40.0 + 6.0)])
	var winding := Switchbacks.open(steps, CityRules.HAIRPIN, 30.0)
	var long := 0.0
	var tight := INF
	for k in range(1, winding.size() - 1):
		long += winding[k].distance_to(winding[k + 1])
		tight = minf(tight, Switchbacks._radius(winding, k))
	check(long > 1200.0 and tight > CityRules.HAIRPIN * 0.7 and winding[0].distance_to(steps[0]) < 0.1 and winding[-1].distance_to(steps[-1]) < 0.1, "a mountain road keeps its hairpins, wide enough for karts (%d m, radius %.1f)" % [long, tight])
	var odd := []
	var walls := Walls.shader(Walls.of("europe")).get_instance_id()
	check(Walls.shader(Walls.of("europe")).get_instance_id() == walls, "loading a track again keeps its building shader")
	for style: String in Walls.KITS.keys() + Walls.PLACES.keys():
		if not Region.KITS.has(style) and not Region.PLACES.has(style):
			odd.append(style)
	for style: String in Region.KITS.keys() + Region.PLACES.keys():
		for part: String in Walls.of(style):
			if not Walls.LOOK.has(part) and not Walls.PARTS.has(part):
				odd.append(style + "." + part)
		if "//DEFINES" in Walls.shader(Walls.of(style)).code:
			odd.append(style + " shader")
	check(odd.is_empty(), "every style has walls made of known parts %s" % [odd])
	var folder := ProjectSettings.globalize_path("res://tests/data/")
	var tile := GeoTile.decode(FileAccess.get_file_as_bytes(folder + "ankara.pbf"))
	check(tile.layers["transportation"].size() > 200 and tile.layers["building"].size() > 5, "the map tile decodes")
	var key := Vector2i(9687, 6206)
	var net := RoadNet.join({key: RoadNet.prepare(tile)})
	var biggest: int = net._group_size.values().max()
	check(biggest > net.spots.size() * 0.85, "nearly every street connects (%d of %d)" % [biggest, net.spots.size()])
	var junction := GeoTile.new()
	junction.layers = {"transportation": [[2, {"class": "motorway", "oneway": 1}, [PackedVector2Array([Vector2(0, 100), Vector2(4000, 100)])]],
			[2, {"class": "motorway", "oneway": 1, "ramp": 1}, [PackedVector2Array([Vector2(2000, 100), Vector2(3000, 600)])]], [2, {"class": "minor", "ramp": 1}, [PackedVector2Array([Vector2(3000, 600), Vector2(3000, 2000)])]]]}
	var sorts := Array(RoadNet.prepare(junction)["wides"]).map(func(w: int) -> String: return CityTiles.CLASS[w])
	check(sorts.count("ramp") == 1 and "motorway" in sorts and "residential" in sorts, "a freeway's exit is a ramp, not more freeway %s" % [sorts])
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(folder + "ankara_height.png"))
	image.convert(Image.FORMAT_RGB8)

	var middle := Vector2.ONE * net.tile_size / 2.0
	var stops := PackedVector2Array([middle + Vector2(-420, -380), middle + Vector2(400, -300), middle + Vector2(350, 420)])
	var there := net.route(stops, false)
	var around := net.route(stops, true)
	check(not there.has("error") and not around.has("error"), "finds a way through every stop")
	check(around["length"] > there["length"], "a loop comes back to the start")
	check(net.route(stops, true)["line"] == around["line"], "asking twice gives the same way")
	var city := net.route(stops, true, PackedVector2Array(), true)
	check(not city.has("error") and (city["missed"] as Array).size() <= (around["missed"] as Array).size(), "looking for a better way leaves out no stop")
	check(net.route(stops, true)["line"] == around["line"], "keeping to the ground once does not change later ways")
	var ring := []
	for i in 60:
		ring.append([cos(i * TAU / 60.0) * 200.0, 5.0, sin(i * TAU / 60.0) * 200.0])
	check(not CityTiles.broken(ring), "a level lap is fine")
	ring[20][1] = 30.0
	check(CityTiles.broken(ring), "a lap with a wall in it is not")
	var back := []
	for i in 40:
		back.append([i * 10.0, i * 0.2, 0.0])
	for i in 40:
		back.append([390.0 - i * 10.0, 11.0 - i * 0.2, 12.0])
	check(CityTiles.broken(back), "nor one that comes back beside itself at another height")
	var u := {"loop": true, "line": PackedVector2Array([Vector2(0, 0), Vector2(0, 80), Vector2(15, 80), Vector2(15, -100), Vector2(-200, -100)])}
	check(not RoadNet._doubled(u).is_empty(), "going down one half of a street and up the other is noticed")
	u["line"] = PackedVector2Array([Vector2(0, 0), Vector2(0, 80), Vector2(90, 80), Vector2(90, 0)])
	check(RoadNet._doubled(u).is_empty(), "going around a block is not that")
	var image_of := {key: _heights_of(folder)}
	for loop: bool in [true, false]:
		var way := net.route(stops, loop, PackedVector2Array(), true)
		var maker := CityTiles.ready("TEST", way, net, {key: tile}, image_of, "anatolia")
		while not maker.work(50.0):
			pass
		check(maker.problem == "" and maker.out["open"] == not loop, "the city maker builds %s (%s)" % ["a lap" if loop else "A to B", maker.problem])
		if maker.problem == "":
			var made := CityTiles.as_map(maker, way["line"], net)
			var ends := Vector2(made["points"][0][0] - made["points"][-1][0], made["points"][0][2] - made["points"][-1][2]).length()
			check(ends < 30.0 if loop else ends > 300.0, "with its ends %s" % ["together" if loop else "apart"])
	_test_bridges()
	_test_country()
	_test_suburb()
	_test_hairpins()
	var whole: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/rio.json"))
	var packed := JSON.stringify(Track.folded(whole.duplicate(true), true), "", false, true)
	check(packed.contains("folded") and Track.folded(JSON.parse_string(packed), false) == whole, "a track packed for download comes out the same")
	_test_traffic()
	_test_famous()
	var hill := CityGround.new()
	hill.land_from = Vector2(-200, -200)
	hill.land_cell = 100.0
	hill.land_cols = 5
	for i in 25:
		hill.land.append(50.0)
	var dig := hill.add(PackedVector2Array([Vector2(-60, 0), Vector2(60, 0)]), 10.5, 8.5)
	dig.race = true
	dig.tunnel = true
	dig.tall = PackedFloat32Array([20.0, 20.0])
	hill.index()
	check(absf(hill.ground(Vector2(0, 5)) - 20.0) < 0.01, "the race runs through a hill")
	check(absf(hill.ground(Vector2(0, 12)) - 50.0) < 0.01, "and the land beside its tunnel stays where it was")
	var names := {}
	var modeled := 0
	for place in Landmarks.PLACES:
		names[place[0]] = true
		var model := Landmarks.make(place[0], false)
		modeled += int(model.find_children("*", "MeshInstance3D", true, false).size() > 0)
		model.free()
	check(names.size() == Landmarks.PLACES.size(), "every landmark has a name of its own")
	check(modeled == names.size(), "and a model")
	check(Landmarks.inside(Vector2(9, 0), Vector2.ZERO, Vector2(2, 10), PI / 2.0) and not Landmarks.inside(Vector2(0, 9), Vector2.ZERO, Vector2(2, 10), PI / 2.0), "a building's shape turns with it")
	var road := TrackMaker.new()
	road._path = PackedVector2Array(range(-40, 41).map(func(k: int) -> Vector2: return Vector2(k * 5, 0)))
	var sight: Array = road._fit_sight(["arch", 0.0, 0.0, 20.0, 8.0, 30.0, "arch", {"face": 180}], Vector2(0, 6), Vector2(16, 6.4), 40)
	check(sight.size() == 1 and absf(sight[0][1].y) > TrackMaker.SHOULDER + 6.4 and absf(sight[0][1].y) < 45.0, "a landmark on a custom map's road steps aside")
	check(net.route(PackedVector2Array([middle, Vector2(-9000, -9000)]), false).has("error"), "a stop far from any street is refused")

	# Drawing: trace the found way sloppily and expect mostly the same streets back.
	var trace := PackedVector2Array()
	var line: PackedVector2Array = around["line"]
	for i in line.size():
		trace.append(line[i] + Vector2(sin(i * 1.7), cos(i * 2.3)) * 9.0)
	trace.append(trace[0])
	var marks := PackedVector2Array()
	for i in range(0, trace.size() - 4, maxi(trace.size() / 10, 1)):
		marks.append(trace[i])
	var drawn := net.route(marks, true, trace)
	check(not drawn.has("error") and absf(drawn["length"] - around["length"]) < around["length"] * 0.2, "a shaky finger drawing follows the streets")

	for route: Dictionary in [there, around]:
		var maker := TrackMaker.new()
		var made := maker.make("Test", route, net, {key: tile}, {key: image}, "day")
		var what := "loop" if route["loop"] else "A to B"
		check(not made.has("error"), "%s: builds %s" % [what, made.get("error", "")])
		if made.has("error"):
			continue
		var track := Track.from_data(JSON.parse_string(JSON.stringify(made)))
		var steepest := 0.0
		for i in track.size() - 1:
			steepest = maxf(steepest, absf(track.centers[i + 1].y - track.centers[i].y) / track.centers[i].distance_to(track.centers[i + 1]))
		check(steepest < 0.5, "%s: no cliffs (%d%% at worst)" % [what, int(steepest * 100)])
		var blocked := 0
		for b: Dictionary in made["city"]["buildings"]:
			for i in range(0, b["p"].size(), 2):
				var hit := track.locate(Vector3(b["p"][i], 0, b["p"][i + 1])) if track.has_method("locate") else null
				if hit and absf(hit.lateral) < track.half_width + track.verge and hit.dist > 1.0 and hit.dist < track.length - 1.0:
					blocked += 1
		var floating := 0
		for b: Dictionary in made["city"]["buildings"]:
			for i in range(0, b["p"].size(), 2):
				floating += int(b["y"] > maker._land(Vector2(b["p"][i], b["p"][i + 1])) + 0.1)
		for t: Array in made["city"]["trees"]:
			floating += int(absf(t[2] - maker._land(Vector2(t[0], t[1]))) > 0.3)
		check(floating == 0, "%s: nothing floats above the ground (%d do)" % [what, floating])
		check(blocked == 0, "%s: no building stands on the road (%d corners)" % [what, blocked])
		var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 1, 3)
		var drivers: Array[CpuDriver] = []
		for i in 8:
			drivers.append(CpuDriver.new(race, 1, i))
		while race.time < 200.0 and race.karts.any(func(k: KartSim) -> bool: return k.finish_time == 0.0):
			var inputs: Array[KartInput] = []
			for i in 8:
				inputs.append(drivers[i].drive(race.karts[i], track))
			race.step(inputs, 1.0 / 60.0)
		check(race.karts.all(func(k: KartSim) -> bool: return k.finish_time > 0.0), "%s: all eight karts finish" % what)
	# A blank elevation tile once dropped the road 670 m.
	var holed := image.duplicate() as Image
	holed.fill_rect(Rect2i(0, 0, 256, 128), Color.BLACK)
	check(GeoStore.has_holes(holed) and not GeoStore.has_holes(image), "blank elevation is noticed")
	var bare := TrackMaker.new().make("Holes", around, net, {key: tile}, {key: holed}, "day")
	var bumpy := Track.from_data(JSON.parse_string(JSON.stringify(bare)))
	var worst := 0.0
	for i in bumpy.size() - 1:
		worst = maxf(worst, absf(bumpy.centers[i + 1].y - bumpy.centers[i].y) / bumpy.centers[i].distance_to(bumpy.centers[i + 1]))
	check(worst < 0.5, "even with half the elevation missing there are no cliffs (%d%%)" % int(worst * 100))
	var flat := Image.create(256, 256, false, Image.FORMAT_RGB8)
	flat.fill(Color8(131, 132, 0))   # 900 m
	GeoStore.mend(holed, flat, key, 4)
	var fixed := holed.get_pixel(40, 40)
	check(not GeoStore.has_holes(holed) and absf(fixed.r8 * 256.0 + fixed.g8 - 32768.0 - 900.0) < 2.0, "holes are filled from the coarser map")
	check(Region.at(39.93, 32.85) == "ankara" and Region.at(41.02, 28.97) == "istanbul" and Region.at(35.68, 139.7) == "japan" and Region.at(41.22, -111.97) == "utah" and Region.at(51.5, -0.12) == "london", "places get the right regional look")
	check(Region.at(36.06, -112.12) == "grandcanyon" and Region.at(35.2, -111.65) != "grandcanyon", "parks keep to their borders")
	var lost := []
	for name: String in Region.PLACES:
		for spot: Array in Region.PLACES[name]["at"]:
			# These towns are inside parks, which is fine.
			if Region.at(spot[0], spot[1]) != name and not spot in [[46.6, 8.2], [20.8, -156.33], [43.48, -110.76]]:
				lost.append("%s at %s is %s" % [name, spot, Region.at(spot[0], spot[1])])
	check(lost.is_empty(), "every place gets its own look %s" % [lost])
	check(Region.at(36.1147, -115.1728) == "vegas" and Region.at(36.14, -115.43) == "redrock" and Hazards.kind_for("vegas") == "dice", "the Strip is Las Vegas, not the desert next to it")
	var broken := []
	for name: String in Region.KITS.keys() + Region.PLACES.keys():
		var kit := Region.kit(name)
		for thing: String in kit["things"] + kit.get("fields", Region.FIELDS) + kit.get("roofs", []) + [kit["faith"]]:
			var model := Roadside.make(thing, false)
			if model.get_child_count() == 0 and not thing in broken:
				broken.append(thing)
			model.free()
		for kind: int in kit["trees"]:
			Roadside.tree(kind).free()
	check(broken.is_empty(), "every style has all its models %s" % [broken])
	check(Region.PLACES.size() >= 244, "there are %d places with a look of their own" % Region.PLACES.size())
	var plain: Array[String] = []
	var kinds := {}
	for name: String in Region.PLACES:
		var kind := Hazards.kind_for(name)
		kinds[kind] = kinds.get(kind, 0) + 1
		if not Hazards.known(kind):
			plain.append("%s: %s" % [name, kind])
	check(plain.is_empty(), "every hazard has a model %s" % [plain])
	check(kinds.size() >= 100 and kinds.values().max() <= 6, "hazards are varied: %d kinds, the most common in %d places" % [kinds.size(), kinds.values().max()])
	var twins: Array[String] = []
	var seen := {}
	for name: String in Region.PLACES:
		var kit := Region.kit(name)
		var look := str([kit["things"], kit.get("fields", []), kit["trees"]])
		if seen.has(look):
			twins.append("%s = %s" % [name, seen[look]])
		seen[look] = name
	check(twins.is_empty(), "no two places look the same %s" % [twins])
	check(GeoTile.loud("Beşiktaş", 0.58, 0.375) == "BEŞİKTAŞ", "Turkish capitals keep their dots")
	quit(1 if failures else 0)


## Made-up houses belong only where people live and the map is missing their homes.
## The five A to B cities of the cups, with what makes them famous.
func _test_famous() -> void:
	for name: String in ["rio", "hongkong", "seoul", "sydney", "havana"]:
		var track := Track.load_file("res://tracks/%s.json" % name)
		check(track.open and not track.real.is_empty() and not track.real.get("great", []).is_empty() == (name == "sydney"), "%s runs from A to B on real streets" % name)
	var rio := Track.load_file("res://tracks/rio.json")
	var up := (rio.real["monuments"] as Array).filter(func(m: Array) -> bool: return m[0] == "redeemer")
	check(up.size() == 1 and up[0][3] > rio.centers[-1].y + 20.0, "the statue in Rio stands high above the finish")


## Races follow the traffic on freeways, and only towns and freeways get the city builder.
func _test_traffic() -> void:
	var tile := GeoTile.new()
	var road := func(line: Array, tags: Dictionary) -> Array:
		var fine := PackedVector2Array()      # scraps of a few points don't count as streets
		for i in line.size() - 1:
			for k in 20:
				fine.append((line[i] as Vector2).lerp(line[i + 1], k / 20.0).round())
		fine.append(line[-1])
		return [2, tags, [fine]]
	# Two halves of a freeway, joined at both ends. The southern one is the shorter way east, but its traffic goes west.
	tile.layers = {"transportation": [
		road.call([Vector2(500, 2000), Vector2(1500, 2000)], {"class": "motorway", "oneway": -1}),
		road.call([Vector2(500, 2000), Vector2(500, 1900), Vector2(1500, 1900), Vector2(1500, 2000)], {"class": "motorway", "oneway": 1}),
		road.call([Vector2(500, 2000), Vector2(100, 2000)], {"class": "minor"}),
		road.call([Vector2(1500, 2000), Vector2(1900, 2000)], {"class": "minor"})]}
	var key := Vector2i(8000, 6000)
	var net := RoadNet.join({key: RoadNet.prepare(tile)})
	var size := net.tile_size / GeoTile.EXTENT
	var west := Vector2(110, 2000) * size
	var east := Vector2(1890, 2000) * size
	var there := net.route(PackedVector2Array([west, east]), false, PackedVector2Array(), true)
	var back := net.route(PackedVector2Array([east, west]), false, PackedVector2Array(), true)
	check(not there.has("error") and not back.has("error"), "a freeway can be driven both ways %s %s" % [there.get("error", ""), back.get("error", "")])
	if there.has("error") or back.has("error"):
		return
	check(there["length"] > back["length"] + 100.0 * size, "each time on the half where the traffic goes that way")
	check(CityTiles.suits(there, net, {key: tile}), "a freeway gets the city builder")
	for f: Array in tile.layers["transportation"]:
		f[1] = {"class": "secondary"}
	net = RoadNet.join({key: RoadNet.prepare(tile)})
	there = net.route(PackedVector2Array([west, east]), false, PackedVector2Array(), true)
	check(CityTiles.suits(there, net, {key: tile}), "and so does a country road without houses")
	var homes := []
	for i in 60:
		var at := Vector2(100 + i * 30, 2030)
		homes.append(PackedVector2Array([at, at + Vector2(8, 0), at + Vector2(8, 8), at + Vector2(0, 8)]))
	tile.layers["building"] = [[3, {}, homes]]
	check(CityTiles.suits(there, net, {key: tile}), "and with houses along it, it does")


## Country roads lean in bends, level out where streets meet, and the road that's drawn is the one that's driven on.
func _test_country() -> void:
	var road := PackedVector2Array()
	var ids := PackedInt64Array()
	for i in 121:
		road.append(Vector2(i * 10.0, 70.0 * sin(i * 0.105)))
		ids.append(i + 1)
	var ways := [[ids, road, "Road", "secondary"], [PackedInt64Array([61, 900]), PackedVector2Array([road[60], road[60] + Vector2(10, -200)]), "Lane", "residential"]]
	var place := {"name": "TEST", "region": "america", "sloping": true, "bare_land": true, "open": true, "ids": ids, "start": road[0]}
	var maker := CityMaker.new(place, ways, [], {}, func(p: Vector2) -> float: return 20.0 + p.x * 0.05)
	while not maker.work(50.0):
		pass
	check(maker.problem == "" and not maker.out.is_empty(), "a country road without houses gets built (%s)" % maker.problem)
	if maker.out.is_empty():
		return
	var track := Track.from_data(JSON.parse_string(JSON.stringify(maker.out)))
	var ground := CityGround.unpack(track.real["ground"])
	var most := 0.0
	var inward := true
	var off := 0.0
	var beside := 0.0
	for i in range(3, track.size() - 3):
		var bank := track.banks[i]
		most = maxf(most, absf(bank))
		var turn := track.rights[i - 3].signed_angle_to(track.rights[i + 3], Vector3.UP)
		if absf(bank) > 0.03 and absf(turn) > 0.02:
			inward = inward and bank * turn > 0.0
		var p := track.centers[i]
		if Vector2(p.x, p.z).distance_to(road[60]) < 12.0:
			beside = maxf(beside, absf(bank))
		for l: float in [-6.0, 0.0, 6.0]:
			var at := track.surface_at(track.dists[i], l)
			off = maxf(off, absf(ground.ground(Vector2(at.x, at.z)) - at.y))
	check(inward and most > 0.04 and most <= Track.MAX_BANK, "its bends lean inward (%.1f degrees)" % rad_to_deg(atan(most)))
	check(beside < 0.005, "it's level where a street joins (%.3f)" % beside)
	check(off < 0.2, "and it looks as it drives (%.2f m)" % off)


## A road that winds up a mountain in short legs, closer together than karts need.
func _test_hairpins() -> void:
	var line := PackedVector2Array([Vector2(-150, 0)])
	for i in 9:
		var ends := [Vector2(0, i * 13.0), Vector2(70, i * 13.0)]
		if i % 2 == 1:
			ends.reverse()
		line.append_array(ends)
	line.append(Vector2(220, 104))
	var open := Switchbacks.open(line, CityRules.HAIRPIN, CityRules.LEAST_RACE * 2.0 + 9.0)
	var tightest := INF
	var turned := 0.0
	for i in range(1, open.size() - 1):
		tightest = minf(tightest, Switchbacks._radius(open, i))
		turned += absf((open[i] - open[i - 1]).angle_to(open[i + 1] - open[i]))
	check(Switchbacks._crossings(open).is_empty(), "opened hairpins don't cross each other")
	check(tightest > CityRules.HAIRPIN * 0.8, "they're wide enough for karts (%.1f m)" % tightest)
	check(turned > PI * 7.5, "and all eight are still there (%.1f)" % (turned / PI))
	var before := Switchbacks._even(line).size()
	check(open.size() < before * 1.2, "without new ones (%d%% longer)" % (100.0 * open.size() / before - 100.0))


## Where the map knows of a neighborhood but not of its houses, there are houses anyway, with lawns around them.
func _test_suburb() -> void:
	var road := PackedVector2Array()
	var ids := PackedInt64Array()
	for i in 61:
		road.append(Vector2(i * 10.0, 30.0 * sin(i * 0.05)))
		ids.append(i + 1)
	var area := PackedVector2Array([Vector2(-50, -200), Vector2(650, -200), Vector2(650, 200), Vector2(-50, 200)])
	var homes := [0, 0]
	for lived: int in 2:
		var place := {"name": "TEST", "region": "america", "sloping": true, "bare_land": true, "open": true, "ids": ids, "start": road[0]}
		var extra := {"town": [[CityPlan.LIVING, [area]]]} if lived else {}
		var maker := CityMaker.new(place, [[ids, road, "Road", "residential"]], [], extra, func(_p: Vector2) -> float: return 10.0)
		while not maker.work(50.0):
			pass
		check(maker.problem == "" and not maker.out.is_empty(), "a street without drawn houses gets built (%s)" % maker.problem)
		if maker.out.is_empty():
			return
		var clear := true
		var low := true
		for b: Dictionary in maker.out["city"]["buildings"]:
			if not b.has("q"):
				continue
			homes[lived] += 1
			low = low and b["h"] < 7.0
			for k in range(0, b["p"].size(), 2):
				clear = clear and maker._to_streets(Vector2(b["p"][k], b["p"][k + 1])).y > 0.0
		check(clear and low, "its homes are low and off the street")
		check(maker.ground.parks.is_empty() == (lived == 0), "lawns are only where people live")
	check(homes[0] == 0 and homes[1] >= 20, "and homes too (%d and %d)" % homes)


## A race over a bridge, back under it, and a freeway above it all.
func _test_bridges() -> void:
	var line := func(from: Vector2, to: Vector2) -> PackedVector2Array: return PackedVector2Array([from, to])
	var ways := [
		[PackedInt64Array([1, 2]), line.call(Vector2(-300, 0), Vector2(-60, 0)), "One", "secondary"], [PackedInt64Array([2, 3]), line.call(Vector2(-60, 0), Vector2(60, 0)), "", "deck"],
		[PackedInt64Array([3, 4]), line.call(Vector2(60, 0), Vector2(260, 0)), "One", "secondary"], [PackedInt64Array([4, 5]), line.call(Vector2(260, 0), Vector2(260, 220)), "Two", "secondary"],
		[PackedInt64Array([5, 6]), line.call(Vector2(260, 220), Vector2(0, 220)), "Three", "secondary"], [PackedInt64Array([6, 7]), line.call(Vector2(0, 220), Vector2(0, -300)), "Four", "secondary"]]
	var place := {"name": "TEST", "region": "america", "sloping": true, "bare_land": true, "open": true, "ids": PackedInt64Array([1, 2, 3, 4, 5, 6, 7]), "start": Vector2(-300, 0),
		"overs": [[line.call(Vector2(130, -160), Vector2(130, 120)), 1]]}
	var maker := CityMaker.new(place, ways, [], {}, func(_p: Vector2) -> float: return 10.0)
	while not maker.work(50.0):
		pass
	check(maker.problem == "" and not maker.out.is_empty(), "a race with bridges gets built (%s)" % maker.problem)
	if maker.out.is_empty():
		return
	var track := Track.from_data(JSON.parse_string(JSON.stringify(maker.out)))
	var over := 0.0
	var under := 0.0
	for i in track.size():
		var p := track.centers[i]
		if Vector2(p.x, p.z).length() < 8.0:
			if absf(track.right_at(track.dists[i]).x) < 0.5:
				over = p.y
			else:
				under = p.y
	check(over - under > 6.0, "it passes over itself with room below (%.1f m)" % (over - under))
	check(track.off_street(Vector2(0, 40), over) > 10.0 and track.off_street(Vector2(0, 40), under) < 0.0, "nobody drives off the bridge onto the street below")
	var decks: Array = track.real["ground"]["streets"].filter(func(s: Dictionary) -> bool: return s.has("deck") and not s["race"])
	check(decks.size() == 1 and (decks[0]["tall"] as Array).max() > 16.0, "a freeway crosses above it")
	var kart := KartSim.new()
	kart.place(track, 0.0)
	var bot := AutoDriver.new()
	for i in 60 * 70:
		kart.step(bot.drive(kart, track), track, 1.0 / 60)
		if kart.hit.dist > track.finish:
			break
	check(kart.hit.dist > track.finish, "and it can be driven to the end")


func _heights_of(folder: String) -> Image:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes(folder + "ankara_height.png"))
	image.convert(Image.FORMAT_RGB8)
	return image


func _test_land() -> void:
	var m := TrackMaker.new()
	var cols := 40
	var cover := PackedByteArray()
	cover.resize(cols * cols)
	m._zones.resize(cols * cols)
	m._leafy.resize(cols * cols)
	m._ground = {"low": Vector2.ZERO, "cell": 10.0, "cols": cols, "h": cover, "cover": cover}
	var at := Vector2(200, 200)
	var id := m._cell_of(at)
	var asks := func() -> bool: return m._wants_house(at, id, Vector2.RIGHT)
	check(not asks.call(), "no made-up houses on a lone country road")
	for x in 5:
		for y in 3:
			m._lanes[Vector2i(3 + x, 4 + y)] = true
	check(asks.call(), "a street grid with no mapped buildings gets houses")
	m._leafy[id] = 1
	check(not asks.call(), "but not where the photo shows treetops")
	m._leafy[id] = 0
	var kept := true
	for zone: int in [TrackMaker.Zone.WOODS, TrackMaker.Zone.OPEN, TrackMaker.Zone.FIELD]:
		m._zones[id] = zone
		kept = kept and not asks.call()
	check(kept, "nor in woods, parks and fields")
	m._zones[id] = TrackMaker.Zone.BUILT
	m._real[Vector2i(5, 5)] = 9
	check(not asks.call(), "a gap in a well-mapped town stays a gap")
	m._real.clear()
	cover[m._cell_of(at + Vector2(28, 0))] = 2
	m._ground["cover"] = cover
	check(not asks.call(), "nothing blocks the view of the water")
	_buildings()



func _house(points: Array, y: float, h: float) -> Dictionary:
	return {"p": points, "y": y, "h": h, "b": 1.0, "s": 0.5, "t": [1.0, 1.0, 1.0]}


## Overlapping buildings, and roofs on crooked ones.
func _buildings() -> void:
	var block := _house([0, 0, 20, 0, 20, 20, 0, 20], 0.0, 10.0)
	var same := _house([0, 20, 20, 20, 20, 0, 0, 0], 0.0, 8.0)
	check(Overlaps.tidy([block, same]) == [block] and Overlaps.tidy([same, block]) == [block], "a house drawn twice is built once")
	var tower := _house([0, 0, 8, 0, 8, 8, 0, 8], 0.0, 30.0)
	var both := Overlaps.tidy([block, tower])
	check(both.size() == 2 and both[0] == block and float(both[1]["p"].min()) > 0.25 and tower["p"][0] == 0, "a tower steps back from the walls of its block")
	var next := _house([20, 0, 40, 0, 40, 20, 20, 20], 0.0, 10.0)
	check(Overlaps.tidy([block, next]) == [block, next], "neighbors that only touch stay as they are")
	var view := CustomView.new()
	var u := Vector2.RIGHT
	var v := Vector2.DOWN
	var square := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 12), Vector2(0, 12)])
	var crooked := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 12), Vector2(7, 12)])
	check(CustomView._fits(square, u, v, Vector2.ZERO, Vector2(20, 12)) and not CustomView._fits(crooked, u, v, Vector2.ZERO, Vector2(20, 12)), "roofs know which buildings are crooked")
	for hip: bool in [true, false]:
		var st := Surfaces.new()
		view._cut_roof(st, crooked, u, v, Vector2(-0.5, -0.5), Vector2(20.5, 12.5), 0.5, 10.0, 3.0, hip, Color.WHITE, Color.WHITE)
		var corners: PackedVector3Array = st._points
		var over := 0.0
		for c in corners:
			var at := Vector2(c.x, c.z)
			if not Geometry2D.is_point_in_polygon(at, crooked):
				var gap := INF
				for i in crooked.size():
					gap = minf(gap, Geometry2D.get_closest_point_to_segment(at, crooked[i], crooked[(i + 1) % 4]).distance_to(at))
				over = maxf(over, gap)
		check(corners.size() > 12 and over < 1.1, "a %s roof stays with a crooked building (%.2f m over)" % ["hip" if hip else "gable", over])
	view.free()


## Freeways, dirt roads and open country know what they are, and say so again after being packed.
func _test_looks() -> void:
	var g := CityGround.new()
	g.dressed = true
	g.route = PackedVector2Array([Vector2(0, 0), Vector2(200, 0)])
	g.land = PackedFloat32Array([0, 0, 0, 0])
	g.land_cols = 2
	g.land_cell = 1000.0
	g.land_from = Vector2(-300, -300)
	for s: Array in [[Vector2(0, 0), Vector2(200, 0), true, CityGround.FREEWAY], [Vector2(100, 5), Vector2(100, 90), false, CityGround.DIRT]]:
		var street := g.add(PackedVector2Array([s[0], s[1]]), 12.0, 9.0)
		street.race = s[2]
		street.look = s[3]
		street.tall = PackedFloat32Array([0, 0])
	g.wild[Vector2i(5, 5)] = true
	var again := CityGround.unpack(JSON.parse_string(JSON.stringify(g.pack())))
	var known := again.looks()
	var seen := [Vector2(50, 0), Vector2(100, 8), Vector2(100, 60), Vector2(5.5, 5.5) * CityGround.TILE * 4.0, Vector2(20, 80)].map(func(p: Vector2) -> int: return again.look_at(p, known))
	check(again.dressed and seen == [CityGround.FREEWAY, CityGround.FREEWAY, CityGround.DIRT, CityGround.COUNTRY, CityGround.TOWN], "roads look like a freeway, dirt, country or town, and side streets never spill onto the race %s" % [seen])
	# A wood with a clearing, and a field beside it.
	var box := func(x: float, y: float, w: float, h: float) -> PackedVector2Array: return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])
	var maker := CityMaker.new({"region": "iowa"}, [], [], {"uses": [[CityCountry.WOODS, [box.call(0, 0, 96, 96), box.call(36, 36, 24, 24)]], [CityCountry.FIELD, [box.call(96, 0, 60, 96)]]]}, func(_p: Vector2) -> float: return 0.0)
	maker.ground.wild[Vector2i.ZERO] = true
	maker._lap_dots = PackedVector2Array([Vector2(48, 48), Vector2(120, 48)])
	maker._read_uses(0)
	var uses := [Vector2(18, 18), Vector2(48, 48), Vector2(126, 48), Vector2(48, -30)].map(maker._use_at)
	check(uses == [CityCountry.WOODS, CityCountry.OPEN, CityCountry.FIELD, CityCountry.OPEN], "woods, clearings and fields are where the map has them %s" % [uses])
