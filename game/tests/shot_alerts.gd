extends SceneTree
## Screenshots of racing alerts: slipstream, warnings, aiming and the tow hook.
## godot --path game -s res://tests/shot_alerts.gd -- <folder>


func _initialize() -> void:
	load("res://scripts/main.gd").track_index = 2
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	while Curtain.up:
		await process_frame
	var m := current_scene
	m.solo = false
	m._menu.go_pressed.emit()
	m.countdown = 0.0
	m.set_physics_process(false)
	for n in 4:
		var race: Race = m.race
		race.time = 20.0
		for i in 8:
			race.karts[i].place(m.track, 420.0 + i * 190.0, 0.0)
			race.karts[i].speed = 25.0
			race.karts[i].hit_time = 0.0
		var me := race.karts[0]
		var other := race.karts[1]
		me.item = 0
		match n:
			0:
				other.place(m.track, 431.0, 0.0)
				me.drafting = true
				# Growing stronger, then the moment it pays off.
				for k in 4:
					me.draft_time = [0.5, 1.0, 1.65, 0.0][k]
					me.boost_time = float(k == 3)
					for f in (2 if k == 3 else 40):
						await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("%s/al_slip_%d.png" % [OS.get_cmdline_user_args()[0], k])
			1:
				other.place(m.track, 398.0, -2.0)
				other.guard = Race.Item.CONE
				me.item = Race.Item.CONE
				me.item_count = 1
				m.controls._set_aim(-1, 5000)
			2:
				other.place(m.track, 470.0, 2.0)
				other.speed = 25.0
				me.item = Race.Item.HOOK
				me.item_count = 1
				race.karts[2].place(m.track, 385.0, 2.0)
				race.karts[2].hook_target = 0
			3:
				me.item = Race.Item.HOOK
				other.place(m.track, 565.0, 2.0)
		m._camera_yaw = me.yaw
		for i in 8:
			m._views[i].show_kart(race.karts[i], 0.02)
			m._views[i].reset_physics_interpolation()
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/al_%d.png" % [OS.get_cmdline_user_args()[0], n])
	quit()
