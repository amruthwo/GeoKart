class_name Shaders
## Keeps every shader for as long as the app runs. On an Adreno 740, a new
## shader that lands where a deleted one was can be drawn as black squares.

static var _kept := {}
static var _rehearsed := {}     ## what has been shown behind the curtain before
static var _switches := PackedStringArray()   ## the settings of a plain material that choose its shader


## The one shader with this code.
static func from_code(code: String) -> Shader:
	if not _kept.has(code):
		var made := Shader.new()
		made.code = code
		_kept[code] = made
	return _kept[code]


## City streets. Only wet ones shine, which is slower to draw.
static func streets(wet: bool) -> Shader:
	var dry: Shader = load("res://scripts/real.gdshader")
	return from_code(dry.code.replace("//WET", "#define WET")) if wet else dry


## Tells the shaders without reflections about the light from the sky and the ground. See matte.gdshaderinc.
static func tell_light(env: Environment) -> void:
	var paint := env.sky.sky_material as ProceduralSkyMaterial
	var sky := paint.sky_top_color.srgb_to_linear().lerp(paint.sky_horizon_color.srgb_to_linear(), 0.03)
	var floor := paint.ground_bottom_color.srgb_to_linear().lerp(paint.ground_horizon_color.srgb_to_linear(), 0.05)
	var plain := env.ambient_light_source != Environment.AMBIENT_SOURCE_SKY
	var even := env.ambient_light_color.srgb_to_linear()
	var all := {"light_above": (even if plain else sky) * env.ambient_light_energy, "light_below": (even if plain else floor) * env.ambient_light_energy,
		"sky_above": sky, "sky_below": floor}
	for what: String in all:
		RenderingServer.global_shader_parameter_set(what, Vector3(all[what].r, all[what].g, all[what].b))


## Keeps the game's own shaders, and those of the plain materials under a node.
static func keep(root: Node) -> void:
	if not _kept.has("files"):
		var files: Array[Shader] = []
		for file in ResourceLoader.list_directory("res://scripts"):
			if file.ends_with(".gdshader"):
				files.append(load("res://scripts/" + file))
		_kept["files"] = files
	var plain := {}
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		plain[node.material_override] = true
		var mesh: Mesh = null
		if node is MeshInstance3D or node is CPUParticles3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
		if mesh:
			for i in mesh.get_surface_count():
				plain[mesh.surface_get_material(i)] = true
		if node is MeshInstance3D:
			for i in node.get_surface_override_material_count():
				plain[node.get_surface_override_material(i)] = true
	for material: Material in plain:
		if material is BaseMaterial3D:
			_keep_plain(material)


## Plain materials with the same switches share a shader, so one of each will do.
static func _keep_plain(material: BaseMaterial3D) -> void:
	var key := _plain_key(material)
	if _kept.has(key):
		return
	var copy: BaseMaterial3D = material.duplicate()
	for i in BaseMaterial3D.TEXTURE_MAX:
		copy.set_texture(i, null)
	_kept[key] = copy


static func _plain_key(material: Material) -> String:
	if _switches.is_empty():
		for p in material.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_BOOL, TYPE_INT]:
				_switches.append(p.name)
	var key := "plain"
	for p in _switches:
		key += " %s" % material.get(p)
	return key


## Shows one of everything that could appear later, tiny and behind the curtain: effects, items, comic words. Otherwise
## the graphics chip prepares each the first time it's seen, and the race stands still for up to half a second.
## Times of day, weather and levels of detail each need their own, so they're part of the key.
static func rehearse(camera: Camera3D, root: Node, setting: String) -> void:
	var stage := Node3D.new()
	var props := Node3D.new()
	props.visible = false
	stage.add_child(props)
	for kind: int in Race.Item.values():
		props.add_child(ItemArt.model(kind))
	props.add_child(ItemArt.slick())
	camera.add_child(stage)
	var spot := 0
	for node: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if stage.is_ancestor_of(node) and not props.is_ancestor_of(node):
			continue
		for copy in _stand_ins(node, setting):
			# In rows in front of the camera, each about a hand wide.
			var box := copy.get_aabb()
			var size := 0.16 / maxf(box.get_longest_axis_size(), 0.01)
			copy.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3((spot % 12 - 5.5) * 0.2, (spot / 12 % 9 - 4) * 0.2, -3.0) - box.get_center() * size)
			copy.cast_shadow = node.cast_shadow
			stage.add_child(copy)
			spot += 1
	while Curtain.up:
		await camera.get_tree().process_frame
		if not is_instance_valid(stage):
			return
	stage.queue_free()


## Small copies of a node, one for each way of drawing it that hasn't been rehearsed yet.
static func _stand_ins(node: GeometryInstance3D, setting: String) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	if node is Label3D:
		if not _first("%s words %d %d" % [setting, node.font_size, node.outline_size]):
			return out
		var words: Label3D = node.duplicate(0)
		for word: Array in RaceView.WORDS.values():
			words.text += word[0]
		words.visible = true
		out.append(words)
		return out
	var many := not node is MeshInstance3D
	var mesh: Mesh = null
	if node is MultiMeshInstance3D:
		mesh = node.multimesh.mesh if node.multimesh else null
	elif node is MeshInstance3D or node is CPUParticles3D:
		mesh = node.mesh
	if mesh == null:
		return out
	var fresh := false
	for i in mesh.get_surface_count():
		var paint := node.material_override
		if paint == null and node is MeshInstance3D:
			paint = node.get_surface_override_material(i)
		if paint == null:
			paint = mesh.surface_get_material(i)
		while paint:
			fresh = _first("%s %s %s %d" % [setting, many, _look(paint), mesh.surface_get_format(i) if mesh is ArrayMesh else 0]) or fresh
			paint = paint.next_pass
	if not fresh:
		return out
	if node is MeshInstance3D:
		var one := MeshInstance3D.new()
		one.mesh = mesh
		for i in mesh.get_surface_count():
			one.set_surface_override_material(i, node.get_surface_override_material(i))
		out.append(one)
	else:
		var crowd := MultiMesh.new()
		crowd.transform_format = MultiMesh.TRANSFORM_3D
		crowd.use_colors = node is CPUParticles3D or node.multimesh.use_colors
		crowd.use_custom_data = node is CPUParticles3D or node.multimesh.use_custom_data
		crowd.mesh = mesh
		crowd.instance_count = 1
		crowd.set_instance_transform(0, Transform3D.IDENTITY)
		if crowd.use_colors:
			crowd.set_instance_color(0, Color.WHITE)
		var one := MultiMeshInstance3D.new()
		one.multimesh = crowd
		out.append(one)
	out[0].material_override = node.material_override
	return out


static func _first(key: String) -> bool:
	if _rehearsed.has(key):
		return false
	_rehearsed[key] = true
	return true


static func _look(material: Material) -> String:
	return str(material.shader.get_rid().get_id() if material.shader else 0) if material is ShaderMaterial else _plain_key(material)
