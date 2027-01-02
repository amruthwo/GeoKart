class_name StreetStore
## Keeps finished city streets on the device, because building them takes several seconds. Any change to a city, to how
## streets are built or to the engine gives them another name, so old ones are never used.

const FOLDER := "user://streets"
const SQUARE := 100.0    ## streets are drawn in squares this large

# The city being built ahead of time, on a thread of its own.
static var _task := -1
static var _asked := ""              ## its track
static var _ahead_path := ""         ## where it will be kept, once that's known
static var _ahead: CityGround
static var _quit := false
static var _watching := false
static var _one_writer := Mutex.new()     ## two at once could both clear out old cities
static var _writing := -1            ## a finished city being kept

var water := PackedVector3Array()
var _path := ""


func _init(real: Dictionary, region: String) -> void:
	if DisplayServer.get_name() == "headless":
		return     # nothing is drawn, so there is nothing to keep
	var made := ""
	for file: String in ["maps/city_ground", "real_view", "maps/street_store"]:
		var code := "res://scripts/%s.gd" % file
		made += FileAccess.get_md5(code if FileAccess.file_exists(code) else code + "c")
	_path = "%s/%s.bin" % [FOLDER, ("%s %s %s" % [[real["ground"], real["lines"], real["faces"], Region.yellow_lines(region)].hash(), made, Engine.get_version_info()["string"]]).md5_text()]


## [square, lists for a mesh] for each part, or nothing when this city hasn't been kept.
func recall() -> Array:
	_finish_writing()
	if _path == "" or not FileAccess.file_exists(_path):
		return []
	var file := FileAccess.open(_path, FileAccess.READ)
	var first: Variant = file.get_var() if file else null
	if not first is Dictionary or not first.has("parts"):
		return []
	var parts := []
	for i: int in first["parts"]:
		var size := file.get_32()
		var part: Variant = bytes_to_var(file.get_buffer(file.get_32()).decompress(size, FileAccess.COMPRESSION_ZSTD))
		if not part is Array:
			return []
		parts.append(part)
	water = first["water"]
	return parts


## The finished streets as [square, lists for a mesh], so what's behind or too far away isn't drawn, and near ground hides what's behind it.
## Takes them out of the ground on the way, apart from its water: a large city has a hundred MB of them, and a browser
## never gives back what it once needed.
## The paint lies in the same pieces.
static func cut(ground: CityGround, paint: Array, spread := false, turf := RealView.GRASS) -> Array:
	const TONES: Array[Color] = [RealView.ASPHALT, RealView.WALK, RealView.CURB, RealView.GRASS, Color(0.3, 0.29, 0.27)]
	# Out of town, sidewalks are gravel, along a freeway asphalt, and dirt roads are dirt.
	const ROADS: Array[Color] = [RealView.ASPHALT, RealView.ASPHALT, RealView.ASPHALT, RealView.DIRT]
	const SIDES: Array[Color] = [RealView.WALK, RealView.GRAVEL, RealView.SHOULDER, RealView.DIRT_SIDE]
	const EDGES: Array[Color] = [RealView.CURB, RealView.GRAVEL, RealView.SHOULDER, RealView.DIRT_SIDE]
	var known_looks := ground.looks() if ground.dressed else {}
	var plain := not ground.dressed or known_looks.is_empty() and ground.wild.is_empty()
	var squares := {}
	for kind in CityGround.WATER:
		var spots: PackedVector3Array = ground.spots[kind]
		var known := ground.ups[kind] if kind < ground.ups.size() else PackedVector3Array()
		var run_key := Vector2i.MAX
		var from := 0
		for i in range(0, spots.size() + 1, 3):
			var key := Vector2i.MAX
			if i < spots.size():
				key = Vector2i(floori(spots[i].x / SQUARE), floori(spots[i].z / SQUARE))
			if key == run_key:
				continue
			if i > from:
				if not squares.has(run_key):
					squares[run_key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
				var into: Array = squares[run_key]
				into[0].append_array(spots.slice(from, i))
				var ups := known.slice(from, i)
				var rest := PackedVector3Array()
				# Down stands for no direction of its own: real.gdshader works out which way the triangle faces.
				rest.resize(i - from - ups.size())
				rest.fill(Vector3.DOWN)
				into[1].append_array(ups)
				into[1].append_array(rest)
				var tones := PackedColorArray()
				tones.resize(i - from)
				tones.fill(TONES[kind])
				if not plain and kind > CityGround.CURB:
					# Out of town the ground has the color of the land, which isn't green everywhere.
					for t in range(0, i - from, 3):
						var mid := (spots[from + t] + spots[from + t + 1] + spots[from + t + 2]) / 3.0
						if ground.look_at(Vector2(mid.x, mid.z), {}):
							tones[t] = turf
							tones[t + 1] = turf
							tones[t + 2] = turf
				elif not plain:
					var by_look: Array[Color] = [ROADS, SIDES, EDGES][kind]
					for t in range(0, i - from, 3):
						var mid := (spots[from + t] + spots[from + t + 1] + spots[from + t + 2]) / 3.0
						var look := ground.look_at(Vector2(mid.x, mid.z), known_looks)
						if look:
							tones[t] = by_look[look]
							tones[t + 1] = by_look[look]
							tones[t + 2] = by_look[look]
				into[2].append_array(tones)
			run_key = key
			from = i
		spots = PackedVector3Array()
		known = PackedVector3Array()
		ground.spots[kind] = PackedVector3Array()
		if kind < ground.ups.size():
			ground.ups[kind] = PackedVector3Array()
	var keys := squares.keys()
	var out := []
	out.resize(keys.size())
	var lists := squares.values()
	squares.clear()
	var painted := _sort_paint(paint)
	var job := func(k: int) -> void:
		_lay_paint(lists[k], painted.get(keys[k], []))
		out[k] = [keys[k], _tidy(lists[k])]
		lists[k] = null
	var cores := CityGround._cores() if spread else 1
	if cores > 1:
		CityGround._share_out(keys.size(), cores, job)
	else:
		for k in keys.size():
			if _quit:
				return []
			job.call(k)
	return out


# --- Paint
## The lines and arrows on a city's streets, each as [its corners from above, a corner, how it climbs to the east and south, color].
static func shapes(real: Dictionary, region: String) -> Array:
	var line := RealView.PAINT_YELLOW if Region.yellow_lines(region) else RealView.PAINT_WHITE
	var tones: Array[Color] = [RealView.PAINT_WHITE, line, RealView.RAILS, RealView.PAINT_BLUE, RealView.PAINT_YELLOW]
	var out := []
	for l: Array in real["lines"]:
		var a := Vector2(l[2], l[4])
		var b := Vector2(l[5], l[7])
		var long := a.distance_to(b)
		if long < 0.01:
			continue
		var way := (b - a) / long
		var side := way.orthogonal() * float(l[1]) / 2.0
		out.append([PackedVector2Array([a - side, b - side, b + side, a + side]), Vector3(l[2], l[3], l[4]), way * (float(l[6]) - float(l[3])) / long, tones[int(l[0])]])
	for f: Array in real["faces"]:
		var spots := PackedVector2Array()
		var y := 0.0
		for i in range(1, f.size(), 3):
			spots.append(Vector2(f[i], f[i + 2]))
			y += float(f[i + 1]) / ((f.size() - 1) / 3)
		var mid := spots[0]
		for p in spots:
			mid += (p - spots[0]) / spots.size()
		out.append([spots, Vector3(mid.x, y, mid.y), Vector2.ZERO, tones[0]])
	return out


## The paint that may reach into each square. Triangles belong to the square of their first corner, and hang over its edge.
static func _sort_paint(paint: Array) -> Dictionary:
	const OVER := 16.0
	var out := {}
	for one: Array in paint:
		var box := Rect2(one[0][0], Vector2.ZERO)
		for p: Vector2 in one[0]:
			box = box.expand(p)
		one.append(box)
		for x in range(floori((box.position.x - OVER) / SQUARE), floori((box.end.x + OVER) / SQUARE) + 1):
			for y in range(floori((box.position.y - OVER) / SQUARE), floori((box.end.y + OVER) / SQUARE) + 1):
				out.get_or_add(Vector2i(x, y), []).append(one)
	return out


## Cuts paint along the triangles of the road and lays it on each of them, so the road can't bulge through a line.
## Where two roads share a spot, both get it, and the upper one is seen.
static func _lay_paint(road: Array, paint: Array) -> void:
	const CELL := 4.0
	const LIFT := 0.02
	const NEAR := 0.8       # a road further below or above is another one
	var spots := PackedVector3Array()
	var ups := PackedVector3Array()
	var tones := PackedColorArray()
	var cells := {}
	for one: Array in paint:
		var box: Rect2 = one[4]
		var from := Vector2i((box.position / CELL).floor())
		var to := Vector2i((box.end / CELL).floor())
		for x in range(from.x, to.x + 1):
			for y in range(from.y, to.y + 1):
				if from.x == to.x or from.y == to.y or Geometry2D.intersect_polygons(one[0], _box(Vector2(x, y) * CELL, CELL)).size() > 0:
					cells.get_or_add(Vector2i(x, y), []).append(one)
	var all: PackedVector3Array = road[0]
	var kinds: PackedColorArray = road[2]
	for i in range(0, all.size() if not cells.is_empty() else 0, 3):
		if kinds[i] != RealView.ASPHALT:
			continue
		var a := Vector2(all[i].x, all[i].z)
		var b := Vector2(all[i + 1].x, all[i + 1].z)
		var c := Vector2(all[i + 2].x, all[i + 2].z)
		if absf((b - a).cross(c - a)) < 0.002:
			continue
		var up := (all[i + 1] - all[i]).cross(all[i + 2] - all[i])
		up = (up if up.y > 0.0 else -up).normalized()
		if up.y < 0.5:
			continue
		var low := a.min(b).min(c)
		var high := a.max(b).max(c)
		var box := Rect2(low, high - low)
		var tri := PackedVector2Array([a, b, c])
		var tried := {}
		for x in range(floori(low.x / CELL), floori(high.x / CELL) + 1):
			for y in range(floori(low.y / CELL), floori(high.y / CELL) + 1):
				for one: Array in cells.get(Vector2i(x, y), []):
					if not box.intersects(one[4]) or tried.has(one[1]):
						continue
					tried[one[1]] = true
					var root: Vector3 = one[1]
					for piece in Geometry2D.intersect_polygons(one[0], tri):
						var p := piece[0]
						var at := all[i].y - (up.x * (p.x - a.x) + up.z * (p.y - a.y)) / up.y
						if absf(at - root.y - (one[2] as Vector2).dot(p - Vector2(root.x, root.z))) > NEAR:
							continue
						for k in range(1, piece.size() - 1):
							for q: Vector2 in [piece[0], piece[k], piece[k + 1]]:
								spots.append(Vector3(q.x, all[i].y - (up.x * (q.x - a.x) + up.z * (q.y - a.y)) / up.y + LIFT, q.y))
								ups.append(up)
								tones.append(one[3])
	road[3].resize(all.size())
	road[3].fill(Vector2(0, 2))     # not paint, and as rough as streets are
	var flags := PackedVector2Array()
	flags.resize(spots.size())
	flags.fill(Vector2(1, 0))
	road[0].append_array(spots)
	road[1].append_array(ups)
	road[2].append_array(tones)
	road[3].append_array(flags)


static func _box(from: Vector2, wide: float) -> PackedVector2Array:
	return PackedVector2Array([from, from + Vector2(wide, 0), from + Vector2(wide, wide), from + Vector2(0, wide)])


## Lists for a mesh in which triangles share their corners: most belong to several.
static func _tidy(into: Array) -> Array:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = into[0]
	all[Mesh.ARRAY_NORMAL] = into[1]
	all[Mesh.ARRAY_COLOR] = into[2]
	all[Mesh.ARRAY_TEX_UV] = into[3]
	var tool := SurfaceTool.new()
	tool.create_from_arrays(all)
	tool.index()
	tool.optimize_indices_for_cache()
	return tool.commit_to_arrays()


## Keeps them on a thread of its own where there are any, so the race doesn't wait for it.
func keep_later(tree: SceneTree, parts: Array, sea: PackedVector3Array) -> void:
	water = sea
	if _path == "" or not OS.has_feature("threads"):
		keep(parts, sea)
		return
	_finish_writing()
	_watch(tree)
	_writing = WorkerThreadPool.add_task(keep.bind(parts, sea), false, "keep the streets")


static func _finish_writing() -> void:
	if _writing >= 0:
		WorkerThreadPool.wait_for_task_completion(_writing)
		_writing = -1


static func _watch(tree: SceneTree) -> void:
	if not _watching:
		_watching = true
		tree.root.tree_exiting.connect(func() -> void:
			stop()
			_finish_writing())


func keep(parts: Array, sea: PackedVector3Array) -> void:
	water = sea
	if _path == "":
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_one_writer.lock()
	_write(parts, sea)
	_one_writer.unlock()


func _write(parts: Array, sea: PackedVector3Array) -> void:
	_make_room()
	# Written under another name first, so a game closed halfway doesn't leave half a city.
	var file := FileAccess.open(_path + ".part", FileAccess.WRITE)
	if file == null:
		return
	file.store_var({"parts": parts.size(), "water": sea})
	# One square at a time: all at once would need the whole city in memory two more times.
	for part: Array in parts:
		var plain := var_to_bytes(part)
		var small := plain.compress(FileAccess.COMPRESSION_ZSTD)
		file.store_32(plain.size())
		file.store_32(small.size())
		file.store_buffer(small)
	var fine := file.get_error() == OK
	file.close()
	if fine:
		DirAccess.rename_absolute(_path + ".part", _path)
	else:
		DirAccess.remove_absolute(_path + ".part")


## A city takes 3 to 6 MB. The ones built longest ago go first. Browsers hold all of this in memory, so they keep fewer.
func _make_room() -> void:
	var most := 4 if OS.has_feature("web") else 20
	var files := Array(DirAccess.get_files_at(FOLDER)).map(func(f: String) -> String: return FOLDER.path_join(f))
	files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(a) < FileAccess.get_modified_time(b))
	while files.size() >= most:
		DirAccess.remove_absolute(files.pop_front())


# --- Ahead of time
## Builds and keeps a built-in track's streets while the player does something else, so it loads quickly later.
static func prepare(tree: SceneTree, id: String) -> void:
	if id == _asked or not OS.has_feature("threads") or DisplayServer.get_name() == "headless" or OS.get_processor_count() < 4 or not Track.comes_with(id):
		return
	stop()
	_watch(tree)
	_asked = id
	_task = WorkerThreadPool.add_task(_build_ahead.bind(id), false, "streets of the next city")


static func _build_ahead(id: String) -> void:
	var data: Variant = JSON.parse_string(Track.read("res://tracks/%s.json" % id))
	if _quit or not data is Dictionary or not data.get("real", {}).has("ground"):
		return
	var region: String = data["city"].get("region", "america")
	var store := StreetStore.new(data["real"], region)
	if FileAccess.file_exists(store._path):
		return
	var ground := CityGround.unpack(data["real"]["ground"])
	_ahead_path = store._path
	_ahead = ground
	ground.begin()
	while not _quit and not ground.work(30.0):
		pass
	if _quit:
		return
	var parts := cut(ground, shapes(data["real"], region), false, Region.nature(region)[9])
	if not _quit:
		store.keep(parts, ground.spots[CityGround.WATER])
	_ahead = null


## Ends the work ahead, wherever it is.
static func stop() -> void:
	if _task < 0:
		return
	_quit = true
	if _ahead:
		_ahead.halted = true
	WorkerThreadPool.wait_for_task_completion(_task)
	_quit = false
	_task = -1
	_asked = ""


## A city is about to load. Whatever is being built ahead stops, and if it's this one, what's done is used.
func take_over() -> CityGround:
	stop()
	var ground := _ahead if _ahead_path == _path and _ahead and _ahead.begun else null
	_ahead = null
	_ahead_path = ""
	return ground
