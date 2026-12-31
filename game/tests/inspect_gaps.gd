extends SceneTree
## Looks for pinholes in real streets, which the outlines turn into black dots and dashes. Only the street surface is
## drawn, in white, with magenta behind it. On hills, some of what it finds is just the view over a crest.
## Needs a screen. Usage: godot --path . --resolution 960x720 -s res://tests/inspect_gaps.gd -- track views [folder for pictures]
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var many := int(a[1])
	var track := Track.load_file(a[0] if a[0].ends_with(".json") else "res://tracks/%s.json" % a[0])
	var view := RealView.new(); root.add_child(view); view.build(track)
	var white := ShaderMaterial.new(); white.shader = Shader.new()
	white.shader.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nvoid fragment() { ALBEDO = vec3(1.0); }"
	for n in view.find_children("*", "GeometryInstance3D", true, false):
		var ours := false
		if n is MeshInstance3D and n.mesh:
			for k in n.mesh.get_surface_count():
				var m: Material = n.mesh.surface_get_material(k)
				ours = ours or m is ShaderMaterial and m.shader.resource_path.ends_with("/real.gdshader")
		if ours: n.material_override = white
		else: n.visible = false
	for n in view.find_children("*", "WorldEnvironment", true, false): n.free()
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(1, 0, 1)
	var cam := Camera3D.new(); cam.far = 900; cam.fov = 70; cam.environment = env; root.add_child(cam); cam.make_current()
	var near := 0; var mid := 0; var places := {}
	var total := 0; 
	for v in many:
		var d := track.length * (v + 0.5) / many
		cam.position = track.surface_at(d, 0) + Vector3.UP * 2.6; cam.look_at(track.surface_at(fmod(d + 22, track.length), 0) + Vector3.UP * 0.6)
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		if a.size() > 2: im.save_png(a[2] + "/v%d.png" % v)
		var zoom := root.get_visible_rect().size / Vector2(im.get_size())     # the window is stretched
		var b := im.get_data(); var w := im.get_width(); var h := im.get_height(); var n := 0
		for y in range(4, h - 4):
			for x in range(4, w - 4):
				var i := (y * w + x) * 3 + 1
				if b[i] < 128 and ((b[i - 12] > 128 and b[i + 12] > 128) or (b[i - 12 * w] > 128 and b[i + 12 * w] > 128)):
					# Nothing but sky a little above it: that's the horizon, not a gap.
					if y < 24 or b[i - 60 * w] < 128 or b[i - 30 * w] < 128: continue
					n += 1
					var o := cam.project_ray_origin(Vector2(x, y) * zoom); var r := cam.project_ray_normal(Vector2(x, y) * zoom)
					var p := o + r * ((cam.position.y - 2.6 - o.y) / r.y) if r.y < -0.001 else o + r * 999.0
					var far := p.distance_to(o)
					near += int(far < 30.0); mid += int(far >= 30.0 and far < 100.0)
					if far < 100.0: places[Vector2i(p.x / 4.0, p.z / 4.0)] = [places.get(Vector2i(p.x / 4.0, p.z / 4.0), [0])[0] + 1, roundi(d), snapped(p, Vector3.ONE * 0.1), roundi(far)]
		total += n
	var list := places.values(); list.sort_custom(func(p, q): return p[0] > q[0])
	print("GAPS %-16s %d within 30 m, %d at 30-100 m, %d in all, %d views; worst [pixels, from m, spot, away] %s" % [a[0].get_file().get_basename(), near, mid, total, many, list.slice(0, 4)])
	quit()
