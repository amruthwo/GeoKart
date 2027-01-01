class_name GeoStore
extends Node
## Downloads map and elevation tiles, keeps them on the phone, and reads them on worker threads.

signal loaded(key: Vector3i)
signal trouble(words: String)

const SOURCE := "https://tiles.openfreemap.org/planet"
const HEIGHTS := "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/%d/%d/%d.png"
## The 2016 edition is CC BY 4.0. Later ones are not free for every use.
const PHOTOS := "https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless_3857/default/g/14/%d/%d.jpg"
const COARSE := 12           ## elevation used to mend holes in the detailed tiles
const FAR := 10              ## elevation for the hills on the horizon
const FINDER := "https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&accept-language=en&q="
## Lets us move to other services without an app update, which the place search asks of everyone who uses it.
## An empty address there turns the photos or the search off.
const SERVICES := "https://raw.githubusercontent.com/amruthwo/GeoKart/main/services.json"
const AGENT := "User-Agent: GeoKart (github.com/amruthwo/GeoKart)"   ## the services ask apps to say who they are

const FOLDER := "user://maps/"
const DEEPEST := 14
static var _keep := 24 if OS.has_feature("web") else 48   ## tiles held in memory
const KEEP_FILES := 400
const KEEP_FOUND := 200      ## places looked up before
const PAUSE := 1100          ## milliseconds between searches, at least

static var _at := {"source": SOURCE, "heights": HEIGHTS, "photos": PHOTOS, "finder": FINDER}
static var _found := {}      ## words: the answer
static var _searched := -PAUSE
static var _told := false

var tiles := {}              ## Vector3i(x, y, zoom): {"tile", "mesh", "net"}
var heights := {}            ## Vector2i: Image
var photos := {}             ## Vector2i: Image from above, or null when there is none
var horizon := {}            ## Vector2i at zoom 10: Image of elevation, or null
var _coarse := {}            ## Vector2i at zoom 12: Image of elevation
var _holes := {}             ## coarse tile: detailed tiles waiting for it
var _template := ""
var _asked := {}             ## what is being fetched or read right now
var _queue: Array[Array] = []  ## [url, path, handler]
var _idle: Array[HTTPRequest] = []
var _finder := HTTPRequest.new()
var _search_no := 0
var _wanted: Array[Vector3i] = []
var _viewers := {}              ## what each map on screen shows, by its id
var _tasks: Array[int] = []
var _needs: Array[Vector2i] = []
var _on_ready := Callable()



## Browsers say who they are by themselves. Safari would first ask each service whether it may send
## this as well, and they all refuse.
static func _headers() -> PackedStringArray:
	return PackedStringArray() if OS.has_feature("web") else PackedStringArray([AGENT])


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_tidy()
	# OpenFreeMap allows four at a time.
	for i in 4:
		var http := HTTPRequest.new()
		http.use_threads = not OS.has_feature("web")
		http.timeout = 20.0
		add_child(http)
		_idle.append(http)
	_finder.timeout = 12.0
	add_child(_finder)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "found.json")) if FileAccess.file_exists(FOLDER + "found.json") else null
	if saved is Dictionary:
		_found = saved
	if _told:
		_begin()
	else:
		_queue.append([SERVICES, "", func(ok: bool, body: PackedByteArray) -> void:
			_told = _told or ok
			if ok:
				use_services(JSON.parse_string(body.get_string_from_utf8()))
			_begin()])
	_pump()


func _begin() -> void:
	_queue.append([_at["source"], "", _got_source])
	_pump()


static func _url(kind: String, parts: Array) -> String:
	return "" if _at[kind] == "" else _at[kind] % parts


## Takes new addresses, leaving out any that couldn't work.
static func use_services(told: Variant) -> void:
	if not told is Dictionary:
		return
	for key: String in _at:
		var url: Variant = told.get(key)
		var usual: String = {"source": SOURCE, "heights": HEIGHTS, "photos": PHOTOS, "finder": FINDER}[key]
		if url is String and ((url == "" and key in ["photos", "finder"]) or (url.begins_with("https://") and url.count("%") == usual.count("%") and url.count("%d") == usual.count("%d"))):
			_at[key] = url


func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)


## Clears out the map tiles that versions before 0.2.1 saved in browsers.
static func sweep() -> void:
	if OS.has_feature("web") and DirAccess.dir_exists_absolute(FOLDER):
		for f in DirAccess.get_files_at(FOLDER):
			if f.get_extension() in ["pbf", "png", "jpg"]:
				DirAccess.remove_absolute(FOLDER + f)


## Deletes the oldest downloads when there are many.
func _tidy() -> void:
	var files := Array(DirAccess.get_files_at(FOLDER))
	if files.size() <= KEEP_FILES:
		return
	files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(FOLDER + a) < FileAccess.get_modified_time(FOLDER + b))
	for f: String in files.slice(0, files.size() - KEEP_FILES * 3 / 4):
		DirAccess.remove_absolute(FOLDER + f)


func _got_source(ok: bool, body: PackedByteArray) -> void:
	var path := FOLDER + "source.txt"
	var data: Variant = JSON.parse_string(body.get_string_from_utf8()) if ok else null
	if data is Dictionary and data.has("tiles"):
		_template = data["tiles"][0]
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(_template)
	elif FileAccess.file_exists(path):
		_template = FileAccess.get_file_as_string(path)
	else:
		trouble.emit("CAN'T REACH THE MAP. CHECK YOUR CONNECTION")
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			_queue.append([_at["source"], "", _got_source])
			_pump())
		return
	_look()
	_ask_needs()


## The map tiles on screen, most important first. Anything else still waiting is dropped.
func look_at_tiles(keys: Array[Vector3i], viewer := 0) -> void:
	_viewers[viewer] = keys
	_wanted = []
	for id: int in _viewers:
		for key: Vector3i in _viewers[id]:
			if not key in _wanted:
				_wanted.append(key)
	_look()


func forget_viewer(viewer: int) -> void:
	_viewers.erase(viewer)


func _look() -> void:
	var keys := _wanted
	if _template == "":
		return
	_queue = _queue.filter(func(job: Array) -> bool:
		if job.size() > 3 and not (job[3] in keys) and not (Vector2i(job[3].x, job[3].y) in _needs):
			_asked.erase(job[3])
			return false
		return true)
	for key in keys:
		_ask(key)
	_pump()


func _ask(key: Vector3i) -> void:
	if tiles.has(key) or _asked.has(key):
		return
	_asked[key] = true
	var path := FOLDER + "m%d_%d_%d.pbf" % [key.z, key.x, key.y]
	if FileAccess.file_exists(path):
		_run(_read_map.bind(key, path, PackedByteArray()))
		return
	var url := _template.replace("{z}", str(key.z)).replace("{x}", str(key.x)).replace("{y}", str(key.y))
	_queue.append([url, path, func(ok: bool, body: PackedByteArray) -> void:
		if ok:
			_run(_read_map.bind(key, path, body))
		else:
			_asked.erase(key), key])


## Calls back once every one of these zoom 14 tiles and its elevation is ready.
func need(keys: Array[Vector2i], on_ready: Callable) -> void:
	_needs = keys
	_on_ready = on_ready
	_ask_needs()
	_check_needs()


func _ask_needs() -> void:
	if _template == "":
		return
	for key in _needs:
		_ask(Vector3i(key.x, key.y, DEEPEST))
		if not heights.has(key):
			_fetch("h%d_%d.png" % [key.x, key.y], _url("heights", [DEEPEST, key.x, key.y]), _read_height.bind(key))
		if not photos.has(key):
			_fetch("s%d_%d.jpg" % [key.x, key.y], _url("photos", [key.y, key.x]), _read_extra.bind(photos, key, true), func() -> void: photos[key] = null)
		var far := key / (1 << (DEEPEST - FAR))
		if not horizon.has(far):
			_fetch("f%d_%d.png" % [far.x, far.y], _url("heights", [FAR, far.x, far.y]), _read_extra.bind(horizon, far, false), func() -> void: horizon[far] = null)
	_pump()


## Reads a file on a worker thread, downloading it first if needed. Things with a fallback aren't retried.
func _fetch(file: String, url: String, reader: Callable, fallback := Callable()) -> void:
	if _asked.has(file):
		return
	_asked[file] = true
	var path := FOLDER + file
	if FileAccess.file_exists(path):
		_run(reader.bind(path, PackedByteArray()))
		return
	_queue.append([url, path, func(ok: bool, body: PackedByteArray) -> void:
		if ok:
			_run(reader.bind(path, body))
			return
		_asked.erase(file)
		if fallback.is_valid():
			fallback.call()
			_check_needs()
		else:
			trouble.emit("THE MAP IS SLOW TO ANSWER. TRYING AGAIN")
			_retry_later()])


func ready_share() -> float:
	if _needs.is_empty():
		return 1.0
	var have := 0
	for key in _needs:
		have += int(tiles.has(Vector3i(key.x, key.y, DEEPEST))) + int(heights.has(key)) + int(photos.has(key)) + int(horizon.has(key / (1 << (DEEPEST - FAR))))
	return have / (_needs.size() * 4.0)


func _check_needs() -> void:
	if _on_ready.is_valid() and ready_share() >= 1.0:
		var call := _on_ready
		_on_ready = Callable()
		call.call()


func _pump() -> void:
	while not _idle.is_empty() and not _queue.is_empty():
		var job: Array = _queue.pop_front()
		var http: HTTPRequest = _idle.pop_back()
		http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
			_idle.append(http)
			var ok := result == HTTPRequest.RESULT_SUCCESS and code in [200, 204]
			(job[2] as Callable).call(ok, body)
			if not ok and job.size() > 3:
				trouble.emit("THE MAP IS SLOW TO ANSWER. TRYING AGAIN")
				_retry_later()
			_pump(), CONNECT_ONE_SHOT)
		if http.request(job[0], _headers()) != OK:
			http.request_completed.emit(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _retry_later() -> void:
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		_look()
		_ask_needs())


func _run(work: Callable) -> void:
	_tasks = _tasks.filter(func(id: int) -> bool:
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			return false
		return true)
	_tasks.append(WorkerThreadPool.add_task(work))


static func _bytes(path: String, body: PackedByteArray) -> PackedByteArray:
	if body.is_empty() and FileAccess.file_exists(path):
		return FileAccess.get_file_as_bytes(path)
	# A browser remembers downloads by itself, and holds everything the game saves in memory.
	var file := FileAccess.open(path, FileAccess.WRITE) if not OS.has_feature("web") else null
	if file:
		file.store_buffer(body)
	return body


func _read_map(key: Vector3i, path: String, body: PackedByteArray) -> void:
	var tile := GeoTile.decode(_bytes(path, body))
	var entry := {"tile": tile, "arrays": MapArt.arrays(tile, key.z), "net": RoadNet.prepare(tile) if key.z == DEEPEST else {}}
	_done_map.call_deferred(key, entry)


func _done_map(key: Vector3i, entry: Dictionary) -> void:
	_asked.erase(key)
	var mesh := ArrayMesh.new()
	if not (entry["arrays"][Mesh.ARRAY_VERTEX] as PackedVector2Array).is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, entry["arrays"])
	entry["mesh"] = mesh
	entry.erase("arrays")
	tiles[key] = entry
	if tiles.size() > _keep:
		for old: Vector3i in tiles.keys():
			if not (old in _wanted) and not (Vector2i(old.x, old.y) in _needs):
				tiles.erase(old)
				if tiles.size() <= _keep * 3 / 4:
					break
	loaded.emit(key)
	_check_needs()


func _load(path: String, body: PackedByteArray, photo := false) -> Image:
	var image := Image.new()
	var data := _bytes(path, body)
	if (image.load_jpg_from_buffer(data) if photo else image.load_png_from_buffer(data)) != OK:
		DirAccess.remove_absolute(path)
		return null
	image.convert(Image.FORMAT_RGB8)
	return image


func _read_extra(path: String, body: PackedByteArray, into: Dictionary, key: Vector2i, photo: bool) -> void:
	var image := _load(path, body, photo)
	(func() -> void:
		_asked.erase(path.get_file())
		into[key] = image
		_check_needs()).call_deferred()


func _read_height(path: String, body: PackedByteArray, key: Vector2i) -> void:
	var image := _load(path, body)
	if image == null:
		image = Image.create(256, 256, false, Image.FORMAT_RGB8)
	_got_height.call_deferred(key, image, has_holes(image))


## Some detailed tiles are blank in places, which would read as 32 km below the sea.
static func has_holes(image: Image) -> bool:
	for y in range(0, 256, 5):
		for x in range(0, 256, 5):
			if image.get_pixel(x, y).r8 < 80:
				return true
	return false


func _got_height(key: Vector2i, image: Image, holes: bool) -> void:
	if not holes:
		_done_height(key, image)
		return
	var from := key / (1 << (DEEPEST - COARSE))
	if _coarse.has(from):
		_run(_mend.bind(key, image, _coarse[from]))
		return
	if not _holes.has(from):
		_holes[from] = []
	_holes[from].append([key, image])
	_fetch("c%d_%d.png" % [from.x, from.y], _url("heights", [COARSE, from.x, from.y]), _read_coarse.bind(from))
	_pump()


func _read_coarse(path: String, body: PackedByteArray, from: Vector2i) -> void:
	var image := _load(path, body)
	(func() -> void:
		_asked.erase(path.get_file())
		_coarse[from] = image
		for job: Array in _holes.get(from, []):
			_run(_mend.bind(job[0], job[1], image))
		_holes.erase(from)).call_deferred()


func _mend(key: Vector2i, image: Image, from: Image) -> void:
	mend(image, from, key, 1 << (DEEPEST - COARSE))
	_done_height.call_deferred(key, image)


## Fills blank spots from a coarser tile that covers "share" times the width.
static func mend(image: Image, from: Image, key: Vector2i, share: int) -> void:
	if from == null:
		return
	var corner := Vector2(posmod(key.x, share), posmod(key.y, share)) * 256.0
	for y in 256:
		for x in 256:
			if image.get_pixel(x, y).r8 >= 80:
				continue
			var at := (corner + Vector2(x + 0.5, y + 0.5)) / share - Vector2(0.5, 0.5)
			var c := at.floor()
			var f := at - c
			var sum := 0.0
			for k: Array in [[0, 0, (1.0 - f.x) * (1.0 - f.y)], [1, 0, f.x * (1.0 - f.y)], [0, 1, (1.0 - f.x) * f.y], [1, 1, f.x * f.y]]:
				var p := from.get_pixel(clampi(int(c.x) + k[0], 0, 255), clampi(int(c.y) + k[1], 0, 255))
				sum += (p.r8 * 256.0 + p.g8 + p.b8 / 256.0) * float(k[2])
			image.set_pixel(x, y, Color8(int(sum / 256.0), int(sum) % 256, int(fmod(sum, 1.0) * 256.0)))


func _done_height(key: Vector2i, image: Image) -> void:
	_asked.erase("h%d_%d.png" % [key.x, key.y])
	heights[key] = image
	_check_needs()


## Looks a place up by name. Calls back with (x, y, zoom, name) or an empty array.
func find(words: String, answer: Callable) -> void:
	_finder.cancel_request()
	for c in _finder.request_completed.get_connections():
		_finder.request_completed.disconnect(c["callable"])
	var key := words.to_lower()
	if _found.has(key):
		answer.call(_found[key])
		return
	if _at["finder"] == "":
		trouble.emit("SEARCH IS OFF RIGHT NOW. MOVE THE MAP INSTEAD")
		answer.call([])
		return
	_finder.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		var data: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if not (data is Array):
			trouble.emit("SEARCH DIDN'T ANSWER. TRY AGAIN")
			answer.call([])
			return
		var place := []
		if not data.is_empty():
			var lat := deg_to_rad(clampf(float(data[0]["lat"]), -84.0, 84.0))
			var box: Array = data[0]["boundingbox"]
			var span := maxf(absf(float(box[3]) - float(box[2])), absf(float(box[1]) - float(box[0])) * 1.6)
			place = [(float(data[0]["lon"]) + 180.0) / 360.0, (1.0 - asinh(tan(lat)) / PI) / 2.0, clampf(log(360.0 / maxf(span, 0.0001)) / log(2.0) + 0.6, 3.0, 15.2), str(data[0].get("name", words))]
		_remember(key, place)
		answer.call(place), CONNECT_ONE_SHOT)
	_search_no += 1
	var mine := _search_no
	var wait := _searched + PAUSE - Time.get_ticks_msec()
	if wait > 0:
		await get_tree().create_timer(wait / 1000.0).timeout
		if mine != _search_no or not is_inside_tree():
			return
	_searched = Time.get_ticks_msec()
	_finder.request(_at["finder"] + words.uri_encode(), _headers())


## Keeps answers, so the same place is only looked up once.
static func _remember(key: String, place: Array) -> void:
	_found[key] = place
	while _found.size() > KEEP_FOUND:
		_found.erase(_found.keys()[0])
	var file := FileAccess.open(FOLDER + "found.json", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_found))
