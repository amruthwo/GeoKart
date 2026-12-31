class_name Shaders
## Keeps every shader for as long as the app runs. On an Adreno 740, a new
## shader that lands where a deleted one was can be drawn as black squares.

static var _kept := {}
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
	if _switches.is_empty():
		for p in material.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_BOOL, TYPE_INT]:
				_switches.append(p.name)
	var key := "plain"
	for p in _switches:
		key += " %s" % material.get(p)
	if _kept.has(key):
		return
	var copy: BaseMaterial3D = material.duplicate()
	for i in BaseMaterial3D.TEXTURE_MAX:
		copy.set_texture(i, null)
	_kept[key] = copy
