extends SceneTree
## One of each hazard, with the cone's size drawn on the ground.
## godot --path game -s res://tests/shot_hazards.gd -- <folder> [page]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var kinds: Array = ["cone"]
	for kind: String in Hazards.KINDS.values():
		if not kind in kinds:
			kinds.append(kind)
	# Shows one page of 28 at a time.
	var page := int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 0
	kinds = kinds.slice(page * 28, page * 28 + 28)
	var stage := Node3D.new()
	root.add_child(stage)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	stage.add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.36, 0.38, 0.46)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.7, 0.75, 0.9)
	stage.add_child(world)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scripts/prop.gdshader")
	for i in kinds.size():
		var at := Vector3((i % 7 - 3) * 2.6, 0, (i / 7) * 3.0)
		var disc := SetPieces.tube(stage, 0.8, 0.8, 0.02, at, SetPieces.paint(Color(0.2, 0.22, 0.3), 0.1), Vector3.ZERO, 32)
		disc.name = kinds[i]
		var node := MeshInstance3D.new()
		node.mesh = Hazards.mesh(kinds[i])
		node.material_override = paint
		node.position = at
		node.rotation.y = 0.35
		stage.add_child(node)
		var box := node.mesh.get_aabb()
		print("%-10s %.2f wide %.2f deep %.2f tall, %d corners" % [kinds[i], box.size.x, box.size.z, box.end.y, node.mesh.surface_get_array_len(0)])
	var eye := Camera3D.new()
	stage.add_child(eye)
	eye.position = Vector3(0, 9.5, 17.0)
	eye.fov = 48
	eye.look_at(Vector3(0, 0.4, 4.4))
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/hazards%d.png" % page)
	quit()
