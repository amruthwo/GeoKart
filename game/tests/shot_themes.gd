extends SceneTree
## The same made-up road dressed in different regional styles: a town street, then open country.
## Add @night to a style to see it after dark.
## godot --path game -s res://tests/shot_themes.gd -- <folder> <style> [style...]

func _initialize() -> void:
	_run.call_deferred()


static func road(style: String, look := "day") -> Dictionary:
	var kit := Region.kit(style)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var points := []
	for i in 70:
		points.append([snappedf(sin(i * 0.11) * 26.0, 0.01), snappedf(sin(i * 0.09) * 2.0, 0.01), i * -9.0])
	var cols := 40
	var h := []
	var g := []
	for r in 80:
		for c in cols:
			var x := -200.0 + c * 10.0
			var z := -700.0 + r * 10.0
			var i := clampf(-z / 9.0, 0.0, 69.0)
			var off := absf(x - sin(i * 0.11) * 26.0)
			h.append(sin(i * 0.09) * 2.0 - 0.9 + maxf(off - 45.0, 0.0) * 0.16 * (1.0 + 0.5 * sin(z * 0.02 + x * 0.03)))
			g.append(0 if kit.has("strata") else 1 if z < -300.0 or off > 48.0 else 0)
	var buildings := []
	for side: float in [-1.0, 1.0]:
		var z := -30.0
		while z > -290.0:
			var wide := rng.randf_range(10.0, 14.0)
			var i := -z / 9.0
			var x := sin(i * 0.11) * 26.0 + side * 24.0
			var floors: Array = kit["floors"]
			var tone: Color = kit["paint"][rng.randi() % kit["paint"].size()]
			var y := sin(i * 0.09) * 2.0 - 1.6
			buildings.append({"p": [x - 5.5, z - wide / 2, x + 5.5, z - wide / 2, x + 5.5, z + wide / 2, x - 5.5, z + wide / 2], "h": minf(rng.randi_range(floors[0], floors[1]), 7) * 2.7 + 1.0, "y": y, "b": 0.7, "s": rng.randf(), "t": [tone.r, tone.g, tone.b], "n": 1})
			z -= wide + rng.randf_range(1.0, 5.0)
	if kit.has("wild"):
		buildings = []
		h = []
		for r in 80:
			for c in cols:
				var x := -200.0 + c * 10.0
				var z := -700.0 + r * 10.0
				var i := clampf(-z / 9.0, 0.0, 69.0)
				var off := absf(x - sin(i * 0.11) * 26.0)
				h.append(sin(i * 0.09) * 2.0 - 0.9 + maxf(off - 40.0, 0.0) * 0.3 + smoothstep(75.0, 100.0, off + 14.0 * sin(z * 0.05)) * 30.0)
	var trees := []
	for k in 230:
		var z := rng.randf_range(-640.0, -20.0)
		var x := sin(-z / 9.0 * 0.11) * 26.0 + (1.0 if k % 2 else -1.0) * (rng.randf_range(34.0, 95.0) if k % 4 else rng.randf_range(15.0, 17.0) if z > -300.0 or k % 8 == 0 else rng.randf_range(75.0, 95.0))
		if z > -300.0 and k % 4 == 0:
			continue
		var i := -z / 9.0
		trees.append([x, z, sin(i * 0.09) * 2.0 - 0.9 + maxf(absf(x - sin(i * 0.11) * 26.0) - 45.0, 0.0) * 0.12, kit["trees"][k % kit["trees"].size()]])
	var props := [] if kit.has("wild") else [[kit["faith"], sin(35 * 0.11) * 26.0 + 32.0, 0.0, -315.0, -PI / 2, 11.0]]
	for z: float in [-60.0, -72.0, -330.0]:
		var i := -z / 9.0
		props.append(["crowd", sin(i * 0.11) * 26.0 - 12.4, sin(i * 0.09) * 2.0 - 0.35, z, PI / 2, 2.0])
	return {"name": style, "open": true, "width": 15.0, "verge": 2.5, "points": points, "boost_pads": [], "city": {"theme": "custom", "look": look, "region": style, "buildings": buildings, "signs": [], "landmarks": [], "trees": trees, "flowers": [], "streets": [], "props": props, "spans": [],
		"horizon": range(72).map(func(k: int) -> float: return 0.05 + 0.04 * sin(k * 0.6)), "ground": {"x": -200.0, "z": -700.0, "cell": 10.0, "cols": cols, "h": h, "g": g}}}


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute("user://tracks")
	for style in args.slice(1):
		var file := FileAccess.open(TrackShelf.path("theme"), FileAccess.WRITE)
		file.store_string(JSON.stringify(road(style.get_slice("@", 0), style.get_slice("@", 1) if "@" in style else "day")))
		file.close()
		load("res://scripts/main.gd").custom_id = "theme"
		change_scene_to_file("res://main.tscn")
		await process_frame
		await process_frame
		while current_scene == null or not current_scene.is_node_ready():
			await process_frame
		while Curtain.up:
			await process_frame
		var m := current_scene
		for layer in m.find_children("*", "CanvasLayer", true, false):
			layer.visible = false
		var eye := Camera3D.new()
		m.add_child(eye)
		eye.far = 1200.0
		var ink: Node3D = m._style_quad
		ink.reparent(eye, false)
		m.set_process(false)
		m.set_physics_process(false)
		var shots := [[70.0, 5.0, 3.2, 46.0], [345.0, -5.0, 6.5, 45.0], [120.0, -7.0, 2.6, 0.0], [190.0, 7.0, 2.6, 0.0]]
		for k in 4:
			var at: Vector3 = m.track.surface_at(shots[k][0], shots[k][1]) + Vector3.UP * float(shots[k][2])
			eye.global_position = at
			eye.look_at(m.track.point_at(shots[k][0] + shots[k][3]) + Vector3.UP * 3.4 if k < 2 else m.track.surface_at(shots[k][0] + 9.0, -shots[k][1] * 3.4) + Vector3.UP * 4.5)
			eye.make_current()
			for i in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/theme_%s_%d.png" % [args[0], style, k])
		print("shot ", style, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
