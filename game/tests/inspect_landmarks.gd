extends SceneTree
## Drives along tracks and says how well each landmark can be seen from the road.
## Needs a screen. Usage: godot --path . --resolution 480x270 -s res://tests/inspect_landmarks.gd -- <folder for pictures> [track ids, or files of custom maps]

const STEP := 24.0          ## meters between looks
const PAINT := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 color = vec3(0.0);
void fragment() { ALBEDO = color; }"""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	var main: GDScript = load("res://scripts/main.gd")
	var ids := args.slice(1)
	if ids.is_empty():
		ids = PackedStringArray(main.TRACKS)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for id in ids:
		main.custom_id = ""
		if id.ends_with(".json"):
			var name := id.get_file().get_basename()
			DirAccess.make_dir_recursive_absolute(TrackShelf.FOLDER)
			DirAccess.copy_absolute(id, ProjectSettings.globalize_path(TrackShelf.path(name)))
			main.custom_id = name
			id = name
		else:
			if not main.TRACKS.has(id):
				main.TRACKS.append(id)
			main.track_index = main.TRACKS.find(id)
		change_scene_to_file("res://main.tscn")
		for i in 3:
			await process_frame
		while current_scene == null or not current_scene.is_node_ready() or Curtain.up:
			await process_frame
		await _look(id, current_scene, folder)
	quit()


func _look(id: String, m: Node, folder: String) -> void:
	for i in 5:
		await process_frame
	m.set_physics_process(false)
	m.set_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	m._menu.visible = false
	var cam := Camera3D.new()
	cam.far = 900.0
	cam.fov = 75.0
	m.add_child(cam)
	cam.make_current()
	cam.far = 2000.0
	var shader := Shader.new()
	shader.code = PAINT
	var black := ShaderMaterial.new()
	black.shader = shader
	var marks: Array = m.track.real.get("monuments", [])
	marks = marks.filter(func(k: Array) -> bool: return Landmarks.has(k[0]) and not Landmarks.KINDS.has(k[0]))
	for node: Node in m.find_children("*", "GeometryInstance3D", true, false):
		node.material_override = black
		if node is MultiMeshInstance3D and node.multimesh.instance_count > 0:
			var at: Vector3 = (node.multimesh as MultiMesh).get_instance_transform(0).origin
			for i in marks.size():
				if absf(at.x - marks[i][1]) < 0.02 and absf(at.z - marks[i][2]) < 0.02 and absf(at.y - marks[i][3]) < 0.02:
					node.material_override = black.duplicate()
					node.material_override.set_shader_parameter("color", Color(1.0 if (i + 1) & 1 else 0.0, 1.0 if (i + 1) & 2 else 0.0, 1.0 if (i + 1) & 4 else 0.0))
	var space := Environment.new()
	space.background_mode = Environment.BG_COLOR
	space.background_color = Color.BLACK
	cam.environment = space
	var track: Track = m.track
	var looks := 0
	var views := []
	var best := []
	for k in marks:
		views.append(0)
		best.append([0.0, 0.0])
	var dist := 6.0
	while dist < track.length - 30.0:
		cam.position = track.surface_at(dist, 0.0) + Vector3.UP * 3.0
		cam.look_at(track.surface_at(track.on_road(dist + 14.0), 0.0) + Vector3.UP * 2.4)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var data := image.get_data()
		var count := PackedInt32Array()
		count.resize(8)
		for p in range(0, data.size(), 6):
			count[int(data[p] > 200) + 2 * int(data[p + 1] > 200) + 4 * int(data[p + 2] > 200)] += 1
		looks += 1
		for i in marks.size():
			var share := count[i + 1] * 2.0 * 3.0 / data.size() if i < 7 else 0.0
			if share > 0.0015:
				views[i] += 1
			if share > best[i][0]:
				best[i] = [share, dist]
		dist += STEP
	print("SEEN %-11s %s" % [id, ", ".join(range(marks.size()).map(func(i: int) -> String: return "%s %d%% of the lap (%.1f%% of the picture at %d m)" % [marks[i][0], roundi(100.0 * views[i] / looks), best[i][0] * 100.0, best[i][1]]))])
