extends SceneTree
## godot --path game -s res://tests/shot_cars.gd -- <picture.png> <folder of .glb files> [names...]
## Lines the cars up, front and back.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(2000, 900)
	var world := Node3D.new()
	root.add_child(world)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.62, 0.72, 0.8)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.8, 0.85, 1.0)
	air.environment.ambient_light_energy = 0.6
	world.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var names: Array = Array(args).slice(2)
	if names.is_empty():
		names = Garage.CARS.map(func(c: Dictionary) -> String: return c["body"])
	for i in names.size():
		var file := GLTFDocument.new()
		var state := GLTFState.new()
		file.append_from_file("%s/%s.glb" % [args[1], names[i]], state)
		var paint := Color(0.8, 0.05, 0.04)
		for c in Garage.CARS:
			if c["body"] == names[i]:
				paint = c["color"]
		for back in 2:
			var car := file.generate_scene(state)
			world.add_child(car)
			var body := car.find_child("Body", true, false) as MeshInstance3D
			for k in body.mesh.get_surface_count():
				var m := body.mesh.surface_get_material(k)
				if m.resource_name == "Paint":
					var coat := m.duplicate() as StandardMaterial3D
					coat.albedo_color = paint
					body.set_surface_override_material(k, coat)
			for hidden: String in ["Cockpit", "SteeringWheel"]:
				car.find_child(hidden, true, false).visible = false
			car.position = Vector3((i % 4) * 5.6 + back * 2.8, -(i / 4) * 3.1, 0)
			car.rotation.y = PI - 0.5 if back == 0 else 0.42
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.keep_aspect = Camera3D.KEEP_WIDTH
	eye.size = 22.6
	world.add_child(eye)
	eye.look_at_from_position(Vector3(9.8, 2.5, 30.0), Vector3(9.8, -2.2, 0))
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0])
	quit()
