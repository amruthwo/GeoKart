extends SceneTree
## godot --path game -s res://tests/screenshot.gd -- <folder>
## The bot drives while screenshots are saved, to check the look without a phone.

## Each shot is [physics frame, camera, style, braking].
const SHOTS: Array = [
	[330, 0, 0, false], [438, 0, 1, false], [475, 0, 1, false], [560, 0, 2, false], [700, 1, 1, false],
	[800, 2, 1, false], [930, 3, 1, false], [1060, 0, 1, true], [1420, 0, 1, false],
]


class BrakingDriver extends AutoDriver:
	var brake := 0.0
	func drive(kart: KartSim, track: Track) -> KartInput:
		var input := super(kart, track)
		input.brake = brake
		# Show off a stunt on every boost strip.
		for pad in track.pads:
			if absf(kart.hit.dist - pad) < 2.5:
				input.drift = true
		return input


func _initialize() -> void:
	change_scene_to_file("res://main.tscn")
	_run.call_deferred()


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	var bot := BrakingDriver.new()
	current_scene.bot = bot
	var start := Engine.get_physics_frames()
	for i in SHOTS.size():
		current_scene.set_view(SHOTS[i][1])
		current_scene.set_style(SHOTS[i][2])
		while Engine.get_physics_frames() - start < SHOTS[i][0]:
			bot.brake = float(SHOTS[i][3] and Engine.get_physics_frames() - start > SHOTS[i][0] - 12)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/shot_%d.png" % [folder, i])
		bot.brake = 0.0
	print("fps ", Engine.get_frames_per_second())
	quit()
