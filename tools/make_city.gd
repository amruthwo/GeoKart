extends SceneTree
## Makes a prebuilt track on the real streets of a city with the game's own CityMaker, from OpenStreetMap and elevation data:
## godot --headless --path game -s ../tools/make_city.gd -- tools/places/old_istanbul.json <data folder> game/tracks/realist.json
## The data folder holds streets.json, build.json and extra.json (Overpass, "out body geom") and terrarium elevation tiles.

var _center := Vector2.ZERO
var _scale := Vector2.ONE
var _tiles := {}


func _spot(lat: float, lon: float) -> Vector2:
	return Vector2((lon - _center.y) * _scale.x, -(lat - _center.x) * _scale.y)


func _line(geometry: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for g: Variant in geometry:
		if g != null:
			out.append(_spot(g["lat"], g["lon"]))
	return out


static func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _ring(geometry: Array) -> PackedVector2Array:
	var ring := _line(geometry)
	if ring.size() > 1 and ring[0].distance_to(ring[-1]) < 0.01:
		ring.remove_at(ring.size() - 1)
	if ring.size() > 2 and Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	return ring


func _pixel(x: int, y: int) -> float:
	var image: Image = _tiles.get(Vector2i(floori(x / 256.0), floori(y / 256.0)))
	if image == null:
		return 0.0
	var c := image.get_pixel(posmod(x, 256), posmod(y, 256))
	return c.r8 * 256.0 + c.g8 + c.b8 / 256.0 - 32768.0


## The land's height, a little smoothed: single measurements are off by some meters between buildings.
func _land(p: Vector2) -> float:
	var lat := _center.x - p.y / _scale.y
	var lon := _center.y + p.x / _scale.x
	var n := 256.0 * 32768.0
	var at_x := (lon + 180.0) / 360.0 * n
	var at_y := (1.0 - asinh(tan(deg_to_rad(lat))) / PI) / 2.0 * n
	var sum := 0.0
	for a in 3:
		for b in 3:
			var fx := at_x + (a - 1) * 3.4641
			var fy := at_y + (b - 1) * 3.4641
			var x := floori(fx)
			var y := floori(fy)
			var tall := lerpf(lerpf(_pixel(x, y), _pixel(x + 1, y), fx - x), lerpf(_pixel(x, y + 1), _pixel(x + 1, y + 1), fx - x), fy - y)
			sum += tall * (0.6666667 if a == 1 else 0.1666667) * (0.6666667 if b == 1 else 0.1666667)
	return sum


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var place: Dictionary = _read(args[0])
	_center = Vector2(place["center"][0], place["center"][1])
	_scale = Vector2(111320.0 * cos(deg_to_rad(_center.x)), 110950.0)
	if place.has("via"):
		place["via"] = place["via"].map(func(v: Array) -> Vector2: return _spot(v[0], v[1]))
	if place.has("start"):
		place["start"] = _spot(place["start"][0], place["start"][1])
	place["landmarks"] = place.get("landmarks", []).map(func(l: Array) -> Array: return [l[0], _spot(l[1], l[2]), float(l[3]), float(l[4])])
	for file in DirAccess.get_files_at(args[1]):
		if file.begins_with("e15_"):
			var id := file.get_basename().split("_")
			_tiles[Vector2i(int(id[1]), int(id[2]))] = Image.load_from_file(args[1].path_join(file))
	var ways := []
	for e: Dictionary in _read(args[1].path_join("streets.json"))["elements"]:
		var t: Dictionary = e["tags"]
		if t["highway"] != "service" and t.get("tunnel") != "yes" and t.get("bridge") != "yes" and t.get("area") != "yes":
			ways.append([PackedInt64Array(e["nodes"]), _line(e["geometry"]), t.get("name", ""), t["highway"]])
	var houses := []
	for e: Dictionary in _read(args[1].path_join("build.json"))["elements"]:
		var t: Dictionary = e["tags"]
		var tall := float(str(t.get("height", "")).get_slice(" ", 0))
		if tall <= 0.0 and str(t.get("building:levels", "")).is_valid_int():
			tall = float(t["building:levels"]) * 3.3
		var name: String = t.get("name", "")
		var holy: bool = t.get("building") == "mosque" or t.get("religion") == "muslim" or place.get("mosques", []).any(func(w: String) -> bool: return name.contains(w))
		var rings: Array = [e["geometry"]] if e["type"] == "way" else e.get("members", []).filter(func(m: Dictionary) -> bool: return m.get("role") == "outer" and m.has("geometry")).map(func(m: Dictionary) -> Array: return m["geometry"])
		for g: Array in rings:
			var ring := _ring(g)
			if ring.size() > 2 and CityMaker._area(ring) >= 18.0:
				houses.append([ring, tall, name, holy])
	var extra := {"parks": [], "trees": [], "trams": []}
	for e: Dictionary in _read(args[1].path_join("extra.json"))["elements"]:
		var t: Dictionary = e["tags"]
		if t.get("leisure") == "park" and e.get("geometry", []).size() > 3:
			extra["parks"].append(_ring(e["geometry"]))
		elif t.get("natural") == "tree" and e["type"] == "node":
			extra["trees"].append(_spot(e["lat"], e["lon"]))
		elif t.get("railway") == "tram" and place.get("tram", false):
			extra["trams"].append(_line(e["geometry"]))
	var maker := CityMaker.new(place, ways, houses, extra, _land)
	var from := Time.get_ticks_msec()
	var slices := 0
	var longest := 0
	while true:
		var a := Time.get_ticks_msec()
		var done := maker.work(12.0)
		longest = maxi(longest, Time.get_ticks_msec() - a)
		slices += 1
		if done:
			break
	print("made in %d ms, %d slices, longest %d ms: %s" % [Time.get_ticks_msec() - from, slices, longest, maker.times.keys().map(func(k: String) -> String: return "%s %d" % [k, maker.times[k] / 1000])])
	if maker.problem != "":
		print("PROBLEM: ", maker.problem)
		quit(1)
		return
	var real: Dictionary = maker.out["real"]
	var city: Dictionary = maker.out["city"]
	print("%d m, turns %s, pads %s, %d streets, %d areas, %d barricades, %d walls, %d buildings (%d on the race), %d lines, %d mosques, %d trees, %d lamps, %d parked, %d signals" % [
		maker._run[-1], real["turns"], maker.out["boost_pads"], real["ground"]["streets"].size(), real["areas"].size(), real["closures"].size(), real["walls"].size(), city["buildings"].size(),
		city["buildings"].filter(func(b: Dictionary) -> bool: return b.has("n")).size(), real["lines"].size(), real.get("monuments", []).size(), city["trees"].size(), real["lamps"].size(), real["parked"].size(), real["signals"].size()])
	var file := FileAccess.open(args[2], FileAccess.WRITE)
	file.store_string(JSON.stringify(maker.out, "", false))
	print(file.get_length() / 1024, " KB")
	quit()
