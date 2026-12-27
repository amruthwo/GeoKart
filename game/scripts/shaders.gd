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
