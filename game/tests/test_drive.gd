extends SceneTree
## godot --headless --path game -s res://tests/test_drive.gd

var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _initialize() -> void:
	var track := Track.load_file("res://tracks/test_loop.json")
	print("track %.0f m, %d samples" % [track.length, track.size()])
	_test_geometry(track)
	var slow := _laps(track, false)
	var fast := _laps(track, true)
	check(slow["lap"] >= 2, "bot finishes 2 laps without drifting")
	check(fast["lap"] >= 2, "bot finishes 2 laps with drifting")
	check(fast["boosts"] > 0, "drifting earns boosts (%d)" % fast["boosts"])
	check(fast["last"] < slow["last"], "drifting is faster than not drifting")
	check(fast["air"] > 0.3, "the jump gets the kart airborne")
	check(slow["hash"] == _laps(track, false)["hash"], "same inputs give the same result")
	_test_wall(track)
	_test_reverse(track)
	quit(1 if failures else 0)


func _test_geometry(track: Track) -> void:
	var worst := 0.0
	var tightest := INF
	for i in track.size():
		var p := track.centers[i] + track.rights[i] * 4.0
		worst = maxf(worst, absf(track.locate(p, i).lateral - 4.0))
		var a := track.rights[i].signed_angle_to(track.rights[(i + 1) % track.size()], Vector3.UP)
		if absf(a) > 0.0001:
			tightest = minf(tightest, Track.SPACING / absf(a))
	check(worst < 0.3, "lateral offset is accurate (worst error %.3f m)" % worst)
	check(tightest > track.half_width + track.verge, "corners never fold the road (tightest %.1f m)" % tightest)
	var clearance := INF
	for i in track.size():
		for j in range(i + 1, track.size()):
			var gap := mini(j - i, track.size() - (j - i))
			if gap * Track.SPACING > 60.0:
				clearance = minf(clearance, track.centers[i].distance_to(track.centers[j]))
	check(clearance > 2 * (track.half_width + track.verge), "track never overlaps itself (%.1f m)" % clearance)


func _laps(track: Track, drifts: bool) -> Dictionary:
	var kart := KartSim.new()
	kart.place(track, 0.0)
	var bot := AutoDriver.new()
	bot.drifts = drifts
	var boosts := 0
	var air := 0
	var top := 0.0
	var tick := 0
	while kart.lap < 2 and tick < 60 * 240:
		var tier := kart.drift_tier()
		kart.step(bot.drive(kart, track), track, 1.0 / 60)
		if tier > 0 and kart.drift_dir == 0 and kart.boost_time > 0:
			boosts += 1
		air += 0 if kart.grounded else 1
		top = maxf(top, kart.speed)
		tick += 1
	print("drift=%s lap2=%.2fs top=%.1f m/s air=%.1fs walls=%d boosts=%d" % [drifts, kart.last_lap, top, air / 60.0, kart.wall_hits, boosts])
	return {"lap": kart.lap, "last": kart.last_lap, "air": air / 60.0, "boosts": boosts, "hash": hash([kart.pos, kart.yaw, tick])}


func _test_wall(track: Track) -> void:
	var kart := KartSim.new()
	kart.place(track, 10.0)
	kart.yaw -= PI / 2
	kart.travel = kart.yaw
	var input := KartInput.new()
	input.throttle = 1.0
	var worst := 0.0
	for i in 300:
		kart.step(input, track, 1.0 / 60)
		worst = maxf(worst, absf(kart.hit.lateral))
	check(worst <= track.half_width + track.verge, "walls contain a head-on hit (%.2f m)" % worst)
	check(is_finite(kart.pos.length()), "no invalid numbers after a wall hit")


func _test_reverse(track: Track) -> void:
	var kart := KartSim.new()
	kart.place(track, 20.0)
	var input := KartInput.new()
	input.brake = 1.0
	for i in 600:
		kart.step(input, track, 1.0 / 60)
	check(kart.lap == 0 and kart.progress < 0, "reversing over the line doesn't count a lap")
