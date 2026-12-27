extends SceneTree
## Pictures of the lower screen's pages. Run: godot --path . -s res://tests/shot_lower.gd -- <folder> [track]

var folder := ""


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	LowerScreen.pretend = Vector2i(1240, 1080)
	_run.call_deferred()


func shoot(name: String, above := false) -> void:
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	LowerScreen.now().view.get_texture().get_image().save_png("%s/lower_%s.png" % [folder, name])
	if above:
		root.get_texture().get_image().save_png("%s/upper_%s.png" % [folder, name])


func _run() -> void:
	if OS.get_cmdline_user_args().size() > 1:
		var main: GDScript = load("res://scripts/main.gd")
		main.track_index = main.TRACKS.find(OS.get_cmdline_user_args()[1])
	change_scene_to_file("res://main.tscn")
	while current_scene == null or not current_scene.is_node_ready() or Curtain.up or LowerScreen.now() == null:
		await process_frame
	var m = current_scene
	Cups.trophies = {"ROAD TRIP/0": 1, "NEON/1": 2, "SUMMIT/2": 3}
	await shoot("shelf")
	m._menu.cup = 9
	m._menu.open(Menu.Page.CUP)
	await shoot("cup")
	m._menu.open(Menu.Page.SETUP)
	await shoot("track", true)
	m._menu.open(Menu.Page.GARAGE)
	await shoot("garage", true)
	GaragePage.tab = "paint"
	m._menu.open(Menu.Page.GARAGE)
	await shoot("paint")
	m._menu.open(Menu.Page.SETTINGS)
	await shoot("settings", true)
	m.phase = m.Phase.RACING
	m.restart()
	m.bot = AutoDriver.new()
	m.countdown = 0.0
	await create_timer(9.0).timeout
	await shoot("race", true)
	m._open_maker()
	await create_timer(5.0).timeout
	m._maker_screen.canvas.go(0.1597, 0.3866, 12.5)
	await create_timer(6.0).timeout
	await shoot("maker", true)
	quit()
