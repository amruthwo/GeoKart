extends SceneTree
## Writes art/shapes.json: every built-in track's outline and length, so menus needn't load whole tracks.
## Run after changing a track: godot --headless --path . -s res://tests/build_shapes.gd


## Leaves out points that hardly change the line, so hairpins keep theirs and straights need two.
func thin(line: PackedVector2Array, off: float) -> PackedVector2Array:
	if line.size() < 3:
		return line
	var far := 0.0
	var at := 0
	for i in range(1, line.size() - 1):
		var gap := Geometry2D.get_closest_point_to_segment(line[i], line[0], line[-1]).distance_to(line[i])
		if gap > far:
			far = gap
			at = i
	if far < off:
		return PackedVector2Array([line[0], line[-1]])
	var out := thin(line.slice(0, at + 1), off)
	out.append_array(thin(line.slice(at), off).slice(1))
	return out


func _initialize() -> void:
	var out := {}
	for cup in Cups.LIST + [Cups.EXTRAS]:
		for t: Array in cup["tracks"]:
			var data: Dictionary = JSON.parse_string(Track.read("res://tracks/%s.json" % t[0]))
			var line := []
			for p in thin(TrackShelf.outline(data["points"], 3000), 0.0025):
				line.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001)])
			var track := Track.from_data(data)
			out[t[0]] = {"line": line, "length": roundi(track.lap_length), "open": track.open}
	var file := FileAccess.open("res://art/shapes.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	print(out.size(), " shapes")
	quit()
