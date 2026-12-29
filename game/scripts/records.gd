class_name Records
extends RefCounted
## Best laps on every track in every weather, with a ghost of each, and ghosts that friends sent.

const FILE := "user://records.cfg"
const FOLDER := "user://ghosts/"
## Their roads changed in version 0.3, so times from before don't count there.
const REBUILT: Array[String] = ["eze", "hongkong", "irohazaka", "lapaz", "paris", "singapore"]

static var _times: ConfigFile


static func _open() -> ConfigFile:
	if _times == null:
		_times = ConfigFile.new()
		_times.load(FILE)
	return _times


## 0 when there's no time yet.
static func best(id: String, weather: int) -> float:
	var file := _open()
	var key := "%s/%d" % [id, weather]
	if file.has_section_key("laps", key):
		return file.get_value("laps", key)
	# Up to 0.2.3 they were kept under the track's name.
	if id in REBUILT:
		return 0.0
	var known := Main.TRACKS.find(id)
	var suffix: String = ["", " IN RAIN", " IN SNOW"][weather]
	if known < 0:
		return file.get_value("best_lap", id + suffix, 0.0)
	for old: String in file.get_section_keys("best_lap") if file.has_section("best_lap") else PackedStringArray():
		if old.trim_suffix(suffix).to_upper() == Main.TRACK_NAMES[known] and old.ends_with(suffix):
			return file.get_value("best_lap", old, 0.0)
	return 0.0


static func keep(id: String, weather: int, time: float, ghost: Ghost) -> void:
	var file := _open()
	file.set_value("laps", "%s/%d" % [id, weather], time)
	file.save(FILE)
	if ghost:
		_write(path(id, weather), ghost)


## A map that was deleted, or whose road was built anew.
static func forget(id: String) -> void:
	var file := _open()
	for weather in 3:
		if file.has_section_key("laps", "%s/%d" % [id, weather]):
			file.erase_section_key("laps", "%s/%d" % [id, weather])
		var old: String = id + ["", " IN RAIN", " IN SNOW"][weather]
		if file.has_section_key("best_lap", old):
			file.erase_section_key("best_lap", old)
		for friend: bool in [false, true]:
			if FileAccess.file_exists(path(id, weather, friend)):
				DirAccess.remove_absolute(path(id, weather, friend))
	file.save(FILE)


static func path(id: String, weather: int, friend := false) -> String:
	return "%s%s_%d%s.ghost" % [FOLDER, id.validate_filename(), weather, "_friend" if friend else ""]


static func ghost(id: String, weather: int, friend := false) -> Ghost:
	var bytes := FileAccess.get_file_as_bytes(path(id, weather, friend)) if FileAccess.file_exists(path(id, weather, friend)) else PackedByteArray()
	if bytes.size() < 8:
		return null
	var size := bytes.decode_u32(0)
	if size > Ghost.MOST * 12:
		return null
	return Ghost.from_bytes(bytes.slice(4).decompress(size, FileAccess.COMPRESSION_DEFLATE))


static func _write(to: String, ghost: Ghost) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var plain := ghost.to_bytes()
	var out := PackedByteArray([0, 0, 0, 0])
	out.encode_u32(0, plain.size())
	out.append_array(plain.compress(FileAccess.COMPRESSION_DEFLATE))
	var file := FileAccess.open(to, FileAccess.WRITE)
	if file:
		file.store_buffer(out)


static func drop_friend(id: String, weather: int) -> void:
	if FileAccess.file_exists(path(id, weather, true)):
		DirAccess.remove_absolute(path(id, weather, true))


## The same road has the same key on every phone. Custom maps have a different file name on each, so they go by
## their stops.
static func road_key(id: String) -> String:
	if Track.comes_with(id):
		return id
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(TrackShelf.path(id)))
	if not data is Dictionary or not data.get("recipe") is Dictionary:
		return ""
	var recipe: Dictionary = data["recipe"]
	var spots: Array = recipe.get("stops", [])
	if spots.is_empty():
		spots = recipe.get("line", [])
	if spots.is_empty():
		return ""
	return "map:%d:%d,%d:%d,%d" % [recipe.get("way", 0), roundi(spots[0][0] * 1e7), roundi(spots[0][1] * 1e7), roundi(spots[-1][0] * 1e7), roundi(spots[-1][1] * 1e7)]


## Which of this player's tracks a ghost belongs to, or "".
static func home_of(ghost: Ghost) -> String:
	if not ghost.track.begins_with("map:"):
		return ghost.track if Main.TRACKS.has(ghost.track) else ""
	for t in TrackShelf.all():
		if road_key(t["id"]) == ghost.track:
			return t["id"]
	return ""


## Any of this player's tracks.
static func road(id: String) -> Track:
	return Track.load_file("res://tracks/%s.json" % id if Track.comes_with(id) else TrackShelf.path(id))


## The link for a ghost, or "" when it can't be sent.
static func link(id: String, weather: int) -> String:
	var g := ghost(id, weather)
	if g == null or g.track == "":
		return ""
	var there := road(id)
	var code := GhostCode.write(g, there) if g.fits(there) else ""
	return GhostCode.PAGE + code if code != "" else ""


## Keeps a friend's ghost that came by link. Returns [what to tell the player, the track or ""].
static func add_friend(ghost: Ghost) -> Array:
	var id := home_of(ghost)
	if id == "":
		return ["THAT GHOST IS FROM A MAP YOU DON'T HAVE. ASK FOR THE MAP TOO", ""]
	if not GhostCode.fill(ghost, road(id)):
		return ["THAT GHOST IS FROM ANOTHER VERSION OF THIS ROAD. YOU BOTH NEED THE NEWEST GEOKART", ""]
	_write(path(id, ghost.weather, true), ghost)
	return ["%s'S GHOST IS READY TO RACE" % (ghost.name if ghost.name != "" else "YOUR FRIEND"), id]
