class_name TrackShelf
extends RefCounted
## The player's own tracks, one file each.

const FOLDER := "user://tracks/"


static func path(id: String) -> String:
	return FOLDER + id + ".json"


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
	index.set_value(id, "version", track.get("version", 1) if track.has("recipe") else 0)
	index.save(FOLDER + "index.cfg")
	return id


## Made by an older version, with what's needed to build it again.
static func stale(id: String) -> bool:
	var version := int(_index().get_value(id, "version", 0))
	return version > 0 and version < TrackMaker.VERSION


static func remove(id: String) -> void:
	DirAccess.remove_absolute(path(id))
	var index := _index()
	if index.has_section(id):
		index.erase_section(id)
	index.save(FOLDER + "index.cfg")


static func _index() -> ConfigFile:
	var index := ConfigFile.new()
	index.load(FOLDER + "index.cfg")
	return index
