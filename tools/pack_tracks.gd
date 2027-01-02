extends SceneTree
## godot --headless --path game -s ../tools/pack_tracks.gd
## Compresses the built-in tracks for the browser version, as game/tracks/*.json.z (not kept in git).


func _initialize() -> void:
	for f in DirAccess.get_files_at("res://tracks"):
		if f.ends_with(".json"):
			var out := FileAccess.open_compressed("res://tracks/%s.z" % f, FileAccess.WRITE, FileAccess.COMPRESSION_DEFLATE)
			out.store_string(JSON.stringify(Track.folded(JSON.parse_string(FileAccess.get_file_as_string("res://tracks/" + f)), true), "", false, true))
			out.close()
	quit()
