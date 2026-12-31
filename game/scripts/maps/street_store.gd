class_name StreetStore
## Keeps finished city streets on the device, because building them takes several seconds. Any change to a city, to how
## streets are built or to the engine gives them another name, so old ones are never used.

const FOLDER := "user://streets"

var water := PackedVector3Array()
var _path := ""


func _init(ground: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return     # nothing is drawn, so there is nothing to keep
	var made := ""
	for file: String in ["maps/city_ground", "real_view", "maps/street_store"]:
		var code := "res://scripts/%s.gd" % file
		made += FileAccess.get_md5(code if FileAccess.file_exists(code) else code + "c")
	_path = "%s/%s.bin" % [FOLDER, ("%s %s %s" % [ground.hash(), made, Engine.get_version_info()["string"]]).md5_text()]


## [square, mesh] for each part, or nothing when this city hasn't been kept.
func recall() -> Array:
	if _path == "" or not FileAccess.file_exists(_path):
		return []
	var file := FileAccess.open_compressed(_path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var kept: Variant = file.get_var() if file else null
	if not kept is Dictionary or not kept.has("done"):
		return []
	var out := []
	for part: Array in kept["parts"]:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[1])
		out.append([part[0], mesh])
	water = kept["water"]
	return out


func keep(parts: Array, sea: PackedVector3Array) -> void:
	water = sea
	if _path == "":
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_make_room()
	# Written under another name first, so a game closed halfway doesn't leave half a city.
	var file := FileAccess.open_compressed(_path + ".part", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return
	file.store_var({"parts": parts.map(func(p: Array) -> Array: return [p[0], p[1].surface_get_arrays(0)]), "water": sea, "done": true})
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
