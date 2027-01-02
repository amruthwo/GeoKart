extends SceneTree
## Pictures of a track for the menus, without any cars: some to choose from, or the chosen one.
## godot --path game --resolution 960x540 -s res://tests/shot_tracks.gd -- <folder> <track>           16 around the lap, and up to 5 at famous sights
## godot --path game --resolution 960x540 -s res://tests/shot_tracks.gd -- <folder> <track> <name>    only that one, as <track>.png
## Then make it 480x270 and keep it as game/art/tracks/<track>.webp.

const PLAIN := ["church", "mosque", "christian", "muslim", "tower_", "gate_"]


func _initialize() -> void:
	var main = load("res://scripts/main.gd")
	main.track_index = main.TRACKS.find(OS.get_cmdline_user_args()[1])
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	while current_scene == null or not current_scene.is_node_ready() or Curtain.up:
		await process_frame
	var main := current_scene
	main.set_style(1)
	for i in 30:
		await process_frame
	main.set_physics_process(false)
	main.set_process(false)
	for layer in root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for car: Node3D in main._views:
		car.visible = false
	var t: Track = main.track
	var spots := {}     # name: [distance, what to turn towards]
	var from := t.start + 20.0
	var long := (t.finish if t.open else t.length) - from - 40.0
	for i in 16:
		spots["s%02d" % i] = [from + long * i / 16.0, null]
	for m: Array in t.real.get("monuments", []):
		if PLAIN.any(func(p: String) -> bool: return String(m[0]).begins_with(p)):
			continue
		var at := Vector3(m[1], m[3], m[2])
		var best := [0.0, 0.0]
		for d in range(int(from), int(from + long), 8):
			var way := at - t.point_at(d)
			var far := Vector2(way.x, way.z).length()
			var ahead := t.point_at(d + 12.0) - t.point_at(d)
			var score := way.normalized().dot(ahead.normalized()) - absf(far - 130.0) / 700.0
			if far > 45.0 and score > best[0]:
				best = [score, float(d)]
		if best[0] > 0.45 and spots.size() < 21:
			spots["m_%s" % m[0]] = [best[1], at]
	var cam: Camera3D = main._camera
	for name: String in spots:
		if args.size() > 2 and name != args[2]:
			continue
		var d: float = spots[name][0]
		cam.global_position = t.surface_at(d, 0.0) + Vector3.UP * 3.4
		var aim := t.surface_at(d + 24.0, 0.0) + Vector3.UP * 2.2
		if spots[name][1] != null:
			var way: Vector3 = (spots[name][1] + Vector3.UP * 12.0 - cam.global_position).normalized()
			aim = cam.global_position + ((aim - cam.global_position).normalized() * 0.5 + way * 0.5) * 20.0
		cam.look_at(aim)
		cam.reset_physics_interpolation()
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [args[0], args[1] if args.size() > 2 else "%s_%s" % [args[1], name]])
	quit()
