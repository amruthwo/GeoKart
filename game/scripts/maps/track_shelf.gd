class_name TrackShelf
extends RefCounted
## The player's own tracks, one file each.

const FOLDER := "user://tracks/"


static func path(id: String) -> String:
	return FOLDER + id + ".json"


## The route seen from above, scaled into a square from -1 to 1, for drawing on buttons.
static func shape(id: String) -> PackedVector2Array:
	var index := _index()
	var known: Variant = index.get_value(id, "shape", null)
	if known is PackedVector2Array:
		return known
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(id)))
	var out := outline(data["points"]) if data is Dictionary and data.get("points") is Array else PackedVector2Array()
	if index.has_section(id):
		index.set_value(id, "shape", out)
		index.save(FOLDER + "index.cfg")
	return out


static func outline(points: Array, many := 60) -> PackedVector2Array:
	var out := PackedVector2Array()
	var low := Vector2(INF, INF)
	var high := -low
	for i in many:
		var p: Array = points[i * (points.size() - 1) / (many - 1)]
		var at := Vector2(p[0], p[2])
		out.append(at)
		low = low.min(at)
		high = high.max(at)
	var half := maxf(maxf(high.x - low.x, high.y - low.y) / 2.0, 1.0)
	for i in out.size():
		out[i] = (out[i] - (low + high) / 2.0) / half
	return out


## The text that lets a friend build the same map, or "".
static func code(id: String) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(id)))
	return MapCode.write(data) if data is Dictionary else ""


## Newest first: [{"id", "name", "length", "open", "climb"}]
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var index := _index()
	for id: String in index.get_sections():
		if FileAccess.file_exists(path(id)):
			out.append({"id": id, "name": index.get_value(id, "name", "TRACK"), "length": index.get_value(id, "length", 0), "open": index.get_value(id, "open", false), "climb": index.get_value(id, "climb", 0)})
	out.reverse()
	return out


static func save(track: Dictionary, id := "") -> String:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	if id != "" and FileAccess.file_exists(path(id)) and absf(float(_index().get_value(id, "length", 0)) - float(track["length"])) > 5.0:
		Records.forget(id)   # The road changed, so old times mean nothing.
	if id == "":
		id = "t%d" % int(Time.get_unix_time_from_system() * 10.0)
	var file := FileAccess.open(path(id), FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(JSON.stringify(track))
	file.close()
	var index := _index()
	for key: String in ["name", "length", "open", "climb"]:
		index.set_value(id, key, track[key])
	index.set_value(id, "shape", outline(track["points"]))
	index.set_value(id, "version", track.get("version", 1) if track.has("recipe") else 0)
	index.save(FOLDER + "index.cfg")
	return id


static func set_look(id: String, look: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path(id)))
	if not data is Dictionary or not data.get("city") is Dictionary:
		return
	data["city"]["look"] = look
	var file := FileAccess.open(path(id), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))


## Made by an older version, with what's needed to build it again.
static func stale(id: String) -> bool:
	var version := int(_index().get_value(id, "version", 0))
	return version > 0 and version < TrackMaker.VERSION


static func remove(id: String) -> void:
	DirAccess.remove_absolute(path(id))
	Records.forget(id)
	var index := _index()
	if index.has_section(id):
		index.erase_section(id)
	index.save(FOLDER + "index.cfg")


static func _index() -> ConfigFile:
	var index := ConfigFile.new()
	index.load(FOLDER + "index.cfg")
	return index
