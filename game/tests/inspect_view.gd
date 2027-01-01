extends SceneTree
## Drives along tracks and looks for holes: places where the back of the land, rock or road shows, or sky where land should be.
## Needs a screen. Usage: godot --path . --resolution 480x270 -s res://tests/inspect_view.gd -- <folder for pictures> [track ids, or files of custom maps]

const STEP := 24.0          ## meters between looks
const LEAST := 0.004        ## share of the picture that has to be wrong
const PAINT := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
void fragment() { ALBEDO = FRONT_FACING ? vec3(0.0, 0.0, 0.0) : vec3(1.0, 0.0, 0.0); }"""


var _usual := {}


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
	m._race_view.visible = false     # item boxes have blue sides
	var cam := Camera3D.new()
	cam.far = 900.0
	cam.fov = 75.0
	m.add_child(cam)
	cam.make_current()
	var paints: Array[ShaderMaterial] = []
	for code: String in [PAINT, PAINT.replace("vec3(1.0, 0.0, 0.0)", "vec3(0.0, 0.0, 0.0)"), PAINT.replace("vec3(1.0, 0.0, 0.0)", "vec3(step(0.9, UV.y), 0.0, 0.0)")]:
		var shader := Shader.new()
		shader.code = code
		paints.append(ShaderMaterial.new())
		paints[-1].shader = shader
	var country: bool = m.track.city.get("theme", "") == "country"
	_usual.clear()
	for node: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or node.mesh is PrimitiveMesh:
			continue
		var before := [node.material_override]
		var after := []
		for k in node.mesh.get_surface_count():
			before.append(node.get_surface_override_material(k))
			after.append(paints[_paint_for(node.get_active_material(k), country)])
		_usual[node] = [before, after]
	var space := Environment.new()
	space.background_mode = Environment.BG_COLOR
	space.background_color = Color(0, 0, 1)
	# Light from a sky this blue would turn white things blue too.
	space.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	space.ambient_light_color = Color.WHITE
	space.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	cam.environment = space
	var track: Track = m.track
	var bad := []
	var dist := 6.0
	while dist < track.length - 30.0:
		var at := track.surface_at(dist, 0.0) + Vector3.UP * 3.0
		var ahead := track.surface_at(track.on_road(dist + 14.0), 0.0) + Vector3.UP * 1.6
		cam.position = at
		if at.distance_to(ahead) > 1.0:
			cam.look_at(ahead)
		_repaint(true)
		await process_frame
		await RenderingServer.frame_post_draw
		var seen := root.get_texture().get_image()
		seen.resize(160, 90, Image.INTERPOLATE_NEAREST)
		var backs := 0
		var gaps := 0
		for y in 90:
			for x in 160:
				var c := seen.get_pixel(x, y)
				if c.r > 0.98 and c.g < 0.02 and c.b < 0.02:     # not the flowers of flame trees
					backs += 1
				elif c.b > 0.9 and c.r < 0.1 and c.g < 0.1 and y > 62:
					gaps += 1
		var worst := maxi(backs, gaps) / 14400.0
		if worst > LEAST:
			bad.append([worst, dist, "back" if backs >= gaps else "gap"])
		dist += STEP
	_repaint(false)
	cam.environment = null
	bad.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("VIEW %-15s %3d of %d looks show a hole%s" % [id, bad.size(), int(track.length / STEP), ", worst %.1f%% at %d m (%s)" % [bad[0][0] * 100.0, bad[0][1], bad[0][2]] if bad else ""])
	for b: Array in bad.slice(0, 3):
		cam.position = track.surface_at(b[1], 0.0) + Vector3.UP * 3.0
		cam.look_at(track.surface_at(track.on_road(b[1] + 14.0), 0.0) + Vector3.UP * 1.6)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [folder, id, b[1], b[2]])
		_repaint(true)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%d_%s_mask.png" % [folder, id, b[1], b[2]])
		_repaint(false)


func _repaint(on: bool) -> void:
	for node: MeshInstance3D in _usual:
		var before: Array = _usual[node][0]
		var after: Array = _usual[node][1]
		node.material_override = null if on else before[0]
		for k in after.size():
			node.set_surface_override_material(k, after[k] if on else before[k + 1])


## Things drawn from both sides have no holes to see through, except that the back of cut rock means it's hollow.
## Rock is rougher than the rails and fences in the same mesh.
func _paint_for(material: Material, country: bool) -> int:
	if material is BaseMaterial3D:
		return int(material.cull_mode == BaseMaterial3D.CULL_DISABLED)
	if material is ShaderMaterial and material.shader:
		if country and material.shader.resource_path.ends_with("real.gdshader"):
			return 2
		return int(material.shader.code.contains("cull_disabled"))
	return 0
