class_name GeoStore
extends Node
## Downloads map and elevation tiles, keeps them on the phone, and reads them on worker threads.

signal loaded(key: Vector3i)
signal trouble(words: String)

const SOURCE := "https://tiles.openfreemap.org/planet"
const HEIGHTS := "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/14/%d/%d.png"
const FINDER := "https://nominatim.openstreetmap.org/search?format=jsonv2&limit=1&accept-language=en&q="
const AGENT := "User-Agent: geo-track-builder/0.1"
const FOLDER := "user://maps/"
const DEEPEST := 14
const KEEP := 48             ## tiles held in memory
const KEEP_FILES := 400

var tiles := {}              ## Vector3i(x, y, zoom): {"tile", "mesh", "net"}
var heights := {}            ## Vector2i: Image
var _template := ""
var _asked := {}             ## what is being fetched or read right now
var _queue: Array[Array] = []  ## [url, path, handler]
var _idle: Array[HTTPRequest] = []
var _finder := HTTPRequest.new()
var _wanted: Array[Vector3i] = []
var _tasks: Array[int] = []
var _needs: Array[Vector2i] = []
var _on_ready := Callable()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_tidy()
	for i in 5:
		var http := HTTPRequest.new()
		http.use_threads = true
		http.timeout = 20.0
		add_child(http)
		_idle.append(http)
	_finder.timeout = 12.0
	add_child(_finder)
	_queue.append([SOURCE, "", _got_source])
	_pump()


func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)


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
			_queue.append([SOURCE, "", _got_source])
			_pump())
		return
	look_at_tiles(_wanted)
	_ask_needs()


## The map tiles on screen, most important first. Anything else still waiting is dropped.
func look_at_tiles(keys: Array[Vector3i]) -> void:
	_wanted = keys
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
		var mark := "h%d_%d" % [key.x, key.y]
		if heights.has(key) or _asked.has(mark):
			continue
		_asked[mark] = true
		var path := FOLDER + mark + ".png"
		if FileAccess.file_exists(path):
			_run(_read_height.bind(key, path, PackedByteArray()))
		else:
			_queue.append([HEIGHTS % [key.x, key.y], path, func(ok: bool, body: PackedByteArray) -> void:
				if ok:
					_run(_read_height.bind(key, path, body))
				else:
					_asked.erase(mark)])
	_pump()


func ready_share() -> float:
	if _needs.is_empty():
		return 1.0
	var have := 0
	for key in _needs:
		have += int(tiles.has(Vector3i(key.x, key.y, DEEPEST))) + int(heights.has(key))
	return have / (_needs.size() * 2.0)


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
		if http.request(job[0], [AGENT]) != OK:
			http.request_completed.emit(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _retry_later() -> void:
	get_tree().create_timer(2.5).timeout.connect(func() -> void:
		look_at_tiles(_wanted)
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
	var file := FileAccess.open(path, FileAccess.WRITE)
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
	if tiles.size() > KEEP:
		for old: Vector3i in tiles.keys():
			if not (old in _wanted) and not (Vector2i(old.x, old.y) in _needs):
				tiles.erase(old)
				if tiles.size() <= KEEP * 3 / 4:
					break
	loaded.emit(key)
	_check_needs()


func _read_height(key: Vector2i, path: String, body: PackedByteArray) -> void:
	var image := Image.new()
	if image.load_png_from_buffer(_bytes(path, body)) == OK:
		image.convert(Image.FORMAT_RGB8)
	else:
		DirAccess.remove_absolute(path)
		image = Image.create(256, 256, false, Image.FORMAT_RGB8)
		image.fill(Color8(128, 0, 0))
	_done_height.call_deferred(key, image)


func _done_height(key: Vector2i, image: Image) -> void:
	_asked.erase("h%d_%d" % [key.x, key.y])
	heights[key] = image
	_check_needs()


## Looks a place up by name. Calls back with (x, y, zoom, name) or an empty array.
func find(words: String, answer: Callable) -> void:
	_finder.cancel_request()
	for c in _finder.request_completed.get_connections():
		_finder.request_completed.disconnect(c["callable"])
	_finder.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		var data: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if not (data is Array):
			trouble.emit("SEARCH DIDN'T ANSWER. TRY AGAIN")
			answer.call([])
			return
		if data.is_empty():
			answer.call([])
			return
		var lat := deg_to_rad(clampf(float(data[0]["lat"]), -84.0, 84.0))
		var box: Array = data[0]["boundingbox"]
		var span := maxf(absf(float(box[3]) - float(box[2])), absf(float(box[1]) - float(box[0])) * 1.6)
		answer.call([(float(data[0]["lon"]) + 180.0) / 360.0, (1.0 - asinh(tan(lat)) / PI) / 2.0, clampf(log(360.0 / maxf(span, 0.0001)) / log(2.0) + 0.6, 3.0, 15.2), str(data[0].get("name", words))]), CONNECT_ONE_SHOT)
	_finder.request(FINDER + words.uri_encode(), [AGENT])
