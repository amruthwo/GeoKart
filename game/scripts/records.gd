class_name Records
extends RefCounted
## Best laps on every track in every weather, with a ghost of each, and ghosts that friends sent.

const FILE := "user://records.cfg"
const FOLDER := "user://ghosts/"
## Their roads changed in version 0.3, so times from before don't count there.
const REBUILT: Array[String] = ["eze", "hongkong", "irohazaka", "lapaz", "paris", "singapore"]

static var _times: ConfigFile
static var _shapes := {}


static func _open() -> ConfigFile:
	if _times == null:
		_times = ConfigFile.new()
		_times.load(FILE)
		_set_aside()
	return _times


## Time trials once went round and round, so most laps started at full speed, and nobody could beat those from the
## grid. They're kept in the file, but don't count.
static func _set_aside() -> void:
	if _times.get_value("form", "standing", false):
		return
	for key: String in _times.get_section_keys("laps") if _times.has_section("laps") else PackedStringArray():
		var id := key.get_base_dir()
		var ghost := _read(path(id, int(key.get_file())))
		if not _a_to_b(id) and (ghost == null or ghost.rolling()):
			_times.set_value("rolling", key, _times.get_value("laps", key))
			_times.erase_section_key("laps", key)
	_times.set_value("form", "standing", true)
	_times.save(FILE)


static func _a_to_b(id: String) -> bool:
	if Track.comes_with(id):
		if _shapes.is_empty():
			_shapes = (load("res://art/shapes.json") as JSON).data
		return _shapes.has(id) and _shapes[id]["open"]
	return TrackShelf.all().any(func(t: Dictionary) -> bool: return t["id"] == id and t["open"])


## 0 when there's no time yet.
static func best(id: String, weather: int) -> float:
	var file := _open()
	var key := "%s/%d" % [id, weather]
	if file.has_section_key("laps", key):
		return file.get_value("laps", key)
	# Up to 0.2.3 they were kept under the track's name.
	if id in REBUILT or not _a_to_b(id):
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
	var g := _read(path(id, weather, friend))
	return null if g == null or g.rolling() else g


static func _read(from: String) -> Ghost:
	var bytes := FileAccess.get_file_as_bytes(from) if FileAccess.file_exists(from) else PackedByteArray()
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
		if _same_road(road_key(t["id"]), ghost.track):
			return t["id"]
	return ""


## Places in links are rounded, so the last digit can be one off.
static func _same_road(one: String, other: String) -> bool:
	if one == other:
		return true
	var a := one.replace(":", ",").split(",")
	var b := other.replace(":", ",").split(",")
	return a.size() == 6 and b.size() == 6 and a[1] == b[1] and range(2, 6).all(func(i: int) -> bool: return absi(int(a[i]) - int(b[i])) < 2)


## Any of this player's tracks.
static func road(id: String) -> Track:
	return Track.load_file("res://tracks/%s.json" % id if Track.comes_with(id) else TrackShelf.path(id))


## The link for a ghost, or "" when it can't be sent. On the player's own maps it brings the map along.
static func link(id: String, weather: int) -> String:
	var g := ghost(id, weather)
	if g == null or g.track == "":
		return ""
	var there := road(id)
	var code := GhostCode.write(g, there) if g.fits(there) else ""
	if code == "":
		return ""
	return GhostCode.PAGE + code if Track.comes_with(id) else TrackShelf.link(id, code)


## Keeps a friend's ghost that came by link. Returns [what to tell the player, the track or ""]. "id" is
## its track when that is known already.
static func add_friend(ghost: Ghost, id := "") -> Array:
	if id == "":
		id = home_of(ghost)
	if id == "":
		return ["THAT GHOST IS FROM A MAP YOU DON'T HAVE. ASK FOR A NEW LINK OR CARD", ""]
	if not GhostCode.fill(ghost, road(id)):
		return ["THAT GHOST IS FROM ANOTHER VERSION OF THIS ROAD. YOU BOTH NEED THE NEWEST GEOKART", ""]
	if ghost.rolling():
		return ["THAT GHOST HAD A FLYING START. ASK FOR A NEW ONE", ""]
	_write(path(id, ghost.weather, true), ghost)
	return ["%s'S GHOST IS READY TO RACE" % (ghost.name if ghost.name != "" else "YOUR FRIEND"), id]
