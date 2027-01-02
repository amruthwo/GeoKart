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
	_test_drift(track)
	_test_stunts(track)
	_test_skid_word()
	_test_boost_control()
	_test_grass(track)
	_test_las_vegas()
	_test_coins(track)
	_test_hazards(track)
	_test_stunt_variety(track)
	_test_arrows()
	_test_banking()
	_test_assist()
	_test_dirt()
	_test_wrong_way(track)
	_test_wall_turn()
	_test_notch()
	_test_nearby()
	quit(1 if failures else 0)


## Whatever the angle, a wall slows a kart down but doesn't turn it around.
func _test_wall_turn() -> void:
	for id: String in ["las_vegas", "san_francisco"]:
		var track := Track.load_file("res://tracks/%s.json" % id)
		var worst := 0.0
		var jump := 0.0
		var fast := 0.0
		for degrees: float in [15.0, 40.0, 65.0, 90.0, 100.0]:
			var kart := KartSim.new()
			kart.place(track, 300.0, 0.0)
			kart.yaw += deg_to_rad(degrees)
			kart.travel = kart.yaw
			kart.speed = 28.0
			var from := kart.yaw
			for step in 90:
				var input := KartInput.new()
				input.throttle = 1.0
				var before := kart.yaw
				kart.step(input, track, 1.0 / 60)
				jump = maxf(jump, absf(angle_difference(before, kart.yaw)))
				worst = maxf(worst, absf(angle_difference(from, kart.yaw)))
			if degrees == 90.0:
				fast = kart.speed
		check(jump < deg_to_rad(8.0) and worst < deg_to_rad(125.0), "%s: walls ease karts around (%.0f degrees at most, %.1f in one step, %.0f m/s after a head-on hit)" % [id, rad_to_deg(worst), rad_to_deg(jump), fast])


## A small lip at the edge of the road slows a kart, but it slips past.
func _test_notch() -> void:
	var kart := KartSim.new()
	kart.place(Track.load_file("res://tracks/san_francisco.json"), 300.0, 0.0)
	var heading := Vector3(-sin(kart.travel), 0, -cos(kart.travel))
	var side := Vector3(-heading.z, 0, heading.x)
	kart.speed = 20.0
	var sideways := 0.0
	for step in 60:
		kart.speed = maxf(kart.speed, 3.0)
		kart._glance(side if step % 2 == 0 else heading)
		sideways += Vector3(-sin(kart.travel), 0, -cos(kart.travel)).dot(-side) * kart.speed / 60.0
	check(sideways > 1.0, "a kart gets out of a notch between two walls (%.1f m)" % sideways)


## Karts only look at the streets around them. That has to give the same walls as looking at all of them.
func _test_nearby() -> void:
	var track := Track.load_file("res://tracks/rio.json")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wrong := 0
	var most := 0
	for n in 3000:
		var c := track.centers[rng.randi() % track.centers.size()]
		var p := Vector2(c.x + rng.randf_range(-20, 20), c.z + rng.randf_range(-20, 20))
		var some := [track.past_wall(p, KartSim.BODY), track.off_street(p)]
		var key := Vector2i((p / Track.CLOSE).floor())
		var kept: Array = track._beside[key]
		most = maxi(most, kept[0].size())
		track._beside[key] = [track.areas, track.cuts]
		wrong += int(some != [track.past_wall(p, KartSim.BODY), track.off_street(p)])
		track._beside[key] = kept
	check(wrong == 0 and most < track.areas.size() / 5, "walls are found among the streets nearby (%d of %d at most, %d wrong)" % [most, track.areas.size(), wrong])


func _test_wrong_way(track: Track) -> void:
	var kart := KartSim.new()
	kart.place(track, 40.0, 0.0)
	var ahead := Alerts.backward(kart)
	kart.yaw += PI
	var turned := Alerts.backward(kart)
	kart.speed = -5.0
	var backing := Alerts.backward(kart)
	kart.speed = 5.0
	kart.hit_time = 0.5
	check(not ahead and turned and not backing and not Alerts.backward(kart), "facing backward is the wrong way, but not when backing up or spinning out")


## Letting go of the wheel shouldn't end in the wall, and steering must still work.
func _test_assist() -> void:
	for name: String in ["las_vegas", "monaco"]:
		var track := Track.load_file("res://tracks/%s.json" % name)
		var walls := []
		for helped: bool in [false, true]:
			var kart := KartSim.new()
			kart.place(track, track.grid_at(9.0), 2.7)
			var t := 0.0
			while kart.lap < 1 and t < 200.0:
				var input := KartInput.new()
				input.throttle = 1.0
				input.steer = Assist.steer(kart, track, 0.0) if helped else 0.0
				kart.step(input, track, 1.0 / 60)
				t += 1.0 / 60
			walls.append([kart.wall_hits, kart.lap])
		check(walls[1][1] == 1 and walls[1][0] < 6, "%s: steering help gets round hands-free (%s wall hits)" % [name, walls[1][0]])
	var track := Track.load_file("res://tracks/las_vegas.json")
	var spots := []
	for way: float in [-1.0, 1.0]:
		var kart := KartSim.new()
		kart.place(track, 60.0)
		for i in 90:
			var input := KartInput.new()
			input.throttle = 1.0
			input.steer = Assist.steer(kart, track, way)
			kart.step(input, track, 1.0 / 60)
		spots.append(kart.hit.lateral)
	check(spots[0] < -3.0 and spots[1] > 3.0 and absf(spots[0]) < track.half_width and spots[1] < track.half_width, "with help the player still picks a side, without leaving the road (%.1f, %.1f)" % spots)


## Dirt slides more and is a little slower, but never like grass.
func _test_dirt() -> void:
	var speeds := []
	var slides := []
	for rough: bool in [false, true]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/las_vegas.json"))
		if rough:
			data["city"]["dirt"] = [[0.0, 0.5]]
		var track := Track.from_data(data)
		check(track.unpaved(5) == rough and not track.unpaved(track.size() - 5), "dirt lies where the map says")
		var kart := KartSim.new()
		kart.place(track, 60.0)
		var slide := 0.0
		kart.speed = 31.0
		for i in 70:
			var input := KartInput.new()
			input.throttle = 1.0
			input.steer = 0.0 if i < 45 else 1.0
			kart.step(input, track, 1.0 / 60)
			if i == 44:
				speeds.append(kart.speed)
			slide = maxf(slide, absf(angle_difference(kart.yaw, kart.travel)))
		slides.append(slide)
	check(speeds[1] < speeds[0] and speeds[1] > speeds[0] * 0.9, "dirt is a little slower (%.1f, %.1f m/s)" % speeds)
	check(slides[1] > slides[0] * 1.4, "and more slippery (%.2f, %.2f)" % slides)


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
	while kart.lap < 2 and tick < 60 * 360:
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


func _drift_turn(steer: float) -> Dictionary:
	# A huge flat circle, so walls and hills don't interfere.
	var ring := Track.new()
	var points := PackedVector3Array()
	for i in 24:
		points.append(Vector3(cos(TAU * i / 24), 0, sin(TAU * i / 24)) * 600.0)
	ring.half_width = 400.0
	ring._build(points)
	var kart := KartSim.new()
	kart.place(ring, 0.0)
	kart.speed = 30.0
	var input := KartInput.new()
	input.throttle = 1.0
	input.steer = 1.0
	input.drift = true
	for i in 30:
		kart.step(input, ring, 1.0 / 60)
	input.steer = steer
	for i in 30:
		kart.step(input, ring, 1.0 / 60)
	var yaw := kart.yaw
	var charge := kart.drift_time
	for i in 60:
		kart.step(input, ring, 1.0 / 60)
	return {"rate": absf(wrapf(kart.yaw - yaw, -PI, PI)), "charge": kart.drift_time - charge, "dir": kart.drift_dir}


func _test_drift(_track: Track) -> void:
	var out := _drift_turn(-1.0)
	var neutral := _drift_turn(0.0)
	var into := _drift_turn(1.0)
	print("drift rad/s out=%.2f neutral=%.2f in=%.2f, charge/s %.2f %.2f %.2f" % [out["rate"], neutral["rate"], into["rate"], out["charge"], neutral["charge"], into["charge"]])
	check(out["dir"] == 1 and out["rate"] < 0.1, "countersteering holds a nearly straight drift")
	check(out["rate"] < neutral["rate"] and neutral["rate"] < into["rate"], "steering changes how tight the drift is")
	check(out["charge"] > 0.5 and out["charge"] < neutral["charge"] and neutral["charge"] < into["charge"], "tighter drifts charge faster, straight ones still charge")


func _test_stunts(track: Track) -> void:
	var bot := AutoDriver.new()
	bot.drifts = false
	var results := {}
	for mode: String in ["none", "air", "pad"]:
		var kart := KartSim.new()
		kart.place(track, 0.0)
		var boosted := false
		while kart.lap < 1:
			var input := bot.drive(kart, track)
			var near_pad := false
			for pad in track.pads:
				near_pad = near_pad or absf(kart.hit.dist - pad) < 2.0
			if mode == "air":
				input.drift = not kart.grounded
			elif mode == "pad":
				input.drift = near_pad
			var before := kart.boost_time
			var pending := kart._stunt_pending
			kart.step(input, track, 1.0 / 60)
			boosted = boosted or (pending and not kart._stunt_pending and kart.boost_time > before)
		results[mode] = [kart.stunts, boosted]
	print("stunts ", results)
	check(results["none"][0] == 0, "no stunts without pressing drift")
	check(results["air"][0] > 0 and results["air"][1], "drift in the air does a stunt and boosts on landing")
	check(results["pad"][0] == track.pads.size(), "drift on a boost strip does a stunt")
	# Down a steep hill, a hop is as short as on the flat.
	var points := []
	for i in 80:
		points.append([0, -i * 6.0 * 0.22, -i * 6.0])
	var hill := Track.from_data({"name": "Hill", "open": true, "width": 15, "verge": 5, "points": points})
	var down := KartSim.new()
	down.place(hill, 60.0)
	down.speed = 31.0
	var air := 0.0
	for i in 100:
		var one := KartInput.new()
		one.throttle = 1.0
		one.drift = i >= 60
		down.step(one, hill, 1.0 / 60)
		air = maxf(air, down._air if i > 60 else 0.0)
	check(air > 0.1 and air < 0.3, "hopping downhill stays low (%.2f s in the air)" % air)
	# Ramps throw karts into the air, and drift does a stunt there.
	points = []
	for i in 160:
		points.append([0, 0, -i * 6.0])
	var flat := Track.from_data({"name": "Flat", "open": true, "width": 15, "verge": 5, "points": points})
	check(flat.jumps.size() == 1, "a long straight gets a ramp")
	for stunt: bool in [false, true]:
		var jumper := KartSim.new()
		jumper.place(flat, flat.jumps[0] - 60.0)
		jumper.speed = 31.0
		air = 0.0
		for i in 240:
			var one := KartInput.new()
			one.throttle = 1.0
			one.drift = stunt and jumper._air > 0.15
			jumper.step(one, flat, 1.0 / 60)
			air = maxf(air, jumper._air)
		check(air > 0.35 and air < 1.2 and jumper.stunts == int(stunt), "a ramp gives %.2f s of air%s" % [air, " and a stunt" if stunt else ""])
	var hop := KartSim.new()
	hop.place(track, 20.0)
	var press := KartInput.new()
	for i in 120:
		press.drift = i % 6 < 3
		hop.step(press, track, 1.0 / 60)
	check(hop.stunts == 0, "mashing drift on flat ground doesn't count as stunts")


func _test_skid_word() -> void:
	var last := 0
	var grows := true
	for i in 100:
		var word := SkidWord.word_for(i * 0.05)
		grows = grows and word.length() >= last and ("SK" + "R".repeat(SkidWord.MAX_R)).begins_with(word)
		last = word.length()
	check(grows and last == SkidWord.MAX_R + 2, "SKRRR grows from nothing to full length")
	check(SkidWord.color_for(0.2).s < SkidWord.color_for(1.0).s, "the lettering gains color as it charges")


func _test_boost_control() -> void:
	var kart := KartSim.new()
	var radius := kart.boost_speed / (kart.turn_rate * KartSim.BOOST_STEER)
	check(radius < 28.0, "boosting karts turn within 28 m (%.1f m)" % radius)


func _test_grass(track: Track) -> void:
	var kart := KartSim.new()
	kart.place(track, 20.0, track.half_width + 2.0)
	kart.on_grass = true
	kart.speed = kart.top_speed
	var input := KartInput.new()
	input.throttle = 1.0
	for i in 40:
		kart.step(input, track, 1.0 / 60)
	check(kart.on_grass and kart.speed < KartSim.DRIFT_MIN_SPEED, "grass slows the kart below drifting speed (%.1f m/s)" % kart.speed)
	input.drift = true
	input.steer = 0.6
	var drifted := false
	for i in 10:
		kart.step(input, track, 1.0 / 60)
		drifted = drifted or kart.drift_dir != 0
	check(not drifted, "no drifting on grass")
	kart.place(track, 20.0)
	kart.on_grass = false
	kart.speed = KartSim.DRIFT_MIN_SPEED - 3.0
	input.throttle = 0.4
	for i in 10:
		kart.step(input, track, 1.0 / 60)
		drifted = drifted or kart.drift_dir != 0
	check(not drifted, "no drifting below the minimum speed")


func _test_las_vegas() -> void:
	var vegas := Track.load_file("res://tracks/las_vegas.json")
	print("-- Las Vegas %.0f m" % vegas.length)
	_test_geometry(vegas)
	var slow := _laps(vegas, false)
	var fast := _laps(vegas, true)
	check(slow["lap"] >= 2 and fast["lap"] >= 2, "bots finish Las Vegas")
	var clear := true
	for b: Dictionary in vegas.city["buildings"]:
		for i in range(0, b["p"].size(), 2):
			var p := Vector3(b["p"][i], 0, b["p"][i + 1])
			var hit := vegas.locate(p)
			var gap := Vector2(p.x, p.z).distance_to(Vector2(vegas.point_at(hit.dist).x, vegas.point_at(hit.dist).z))
			clear = clear and gap > vegas.half_width + vegas.verge
	check(clear, "no building stands on the road")
	var clash := 0
	var shapes: Array[PackedVector2Array] = []
	for b: Dictionary in vegas.city["buildings"]:
		var shape := PackedVector2Array()
		for i in range(0, b["p"].size(), 2):
			shape.append(Vector2(b["p"][i], b["p"][i + 1]))
		shapes.append(shape)
	for s: Dictionary in vegas.city["signs"]:
		var at: float = s["at"] * vegas.length
		var right := vegas.right_at(at)
		var back := Vector3(-right.z, 0, right.x)
		var c: Vector3 = vegas.point_at(at) + right * float(s["side"]) * (vegas.half_width + vegas.verge + 1.2 + s["wide"] * 0.45)
		var facing: Vector3 = (back - right * float(s["side"]) * 0.45).normalized()
		var across: Vector3 = Vector3.UP.cross(facing) * float(s["wide"]) * 0.5
		var line := PackedVector2Array([Vector2(c.x - across.x, c.z - across.z), Vector2(c.x + across.x, c.z + across.z)])
		for shape in shapes:
			if not Geometry2D.intersect_polyline_with_polygon(line, shape).is_empty():
				clash += 1
	check(clash == 0, "no sign cuts into a building (%d)" % clash)


func _test_coins(track: Track) -> void:
	var full := KartSim.new()
	for i in 15:
		full.add_coin()
	check(full.coins == 10 and full.collected == 15 and is_equal_approx(full.power(), 1.0 + 10 * KartSim.COIN_BONUS), "ten coins fill the meter for 11%, and extras still count")
	full.take_hit()
	check(full.coins == 10 - KartSim.HIT_COINS and full.collected == 15, "a hit lowers the meter but not the coins earned")
	var speeds: Array[float] = []
	for coins: int in [0, 10]:
		var kart := KartSim.new()
		kart.place(track, 0.0)
		kart.coins = coins
		var bot := AutoDriver.new()
		bot.drifts = false
		for i in 200:
			kart.step(bot.drive(kart, track), track, 1.0 / 60)
		speeds.append(kart.speed)
	check(absf(speeds[1] / speeds[0] - (1.0 + 10 * KartSim.COIN_BONUS)) < 0.02, "coins raise top speed (%.1f to %.1f m/s)" % speeds)
	var pickups := Pickups.new(track)
	var kart := KartSim.new()
	kart.place(track, pickups.coins[0].x, pickups.coins[0].y)
	pickups.step(kart, 1.0 / 60)
	check(kart.coins == 1 and pickups.waits[0] > 0.0, "driving over a coin collects it")
	kart.place(track, 0.0)
	for i in int(60 * (Pickups.COIN_RESPAWN + 1)):
		pickups.step(kart, 1.0 / 60)
	check(pickups.waits[0] == 0.0, "coins come back")


func _test_hazards(track: Track) -> void:
	var pickups := Pickups.new(track)
	var kart := KartSim.new()
	kart.coins = 7
	kart.place(track, pickups.hazards[0].x, pickups.hazards[0].y)
	kart.speed = 30.0
	pickups.step(kart, 1.0 / 60)
	pickups.step(kart, 1.0 / 60)
	check(kart.coins == 7 - KartSim.HIT_COINS and kart.hits == 1 and kart.speed < 15.0, "a hazard costs two coins, once")
	var fair := true
	for name: String in ["test_loop", "las_vegas", "san_francisco"]:
		var t := Track.load_file("res://tracks/%s.json" % name)
		for h in Pickups.new(t).hazards:
			fair = fair and (not t.areas.is_empty() or absf(h.y) + Pickups.HAZARD_REACH < t.half_width + 0.5) and absf(h.y) > Pickups.HAZARD_REACH
	check(fair, "hazards always leave the middle of the road open")


func _test_stunt_variety(track: Track) -> void:
	var seen := {}
	var kart := KartSim.new()
	for i in 24:
		kart.place(track, 40.0 * i)
		kart._start_stunt(7.0)
		seen[kart.stunt_kind] = seen.get(kart.stunt_kind, 0) + 1
	check(seen.size() == 3, "stunts mix flips, rolls and spins %s" % seen)


func _test_arrows() -> void:
	var right := true
	for name: String in ["test_loop", "las_vegas", "san_francisco"]:
		var track := Track.load_file("res://tracks/%s.json" % name)
		for i in track.size():
			var dist := track.dists[i]
			var travel := track.point_at(dist + 2.0) - track.point_at(dist - 2.0)
			for outside: float in [-1.0, 1.0]:
				# Same panel orientation as TrackView: X runs along UP x (toward the road).
				var panel_x := Vector3.UP.cross(-track.rights[i] * outside)
				right = right and (panel_x * TrackView.arrow_way(outside)).dot(travel) > 0.0
	check(right, "corner arrows point the way the road goes")


func _test_banking() -> void:
	for name: String in ["test_loop", "las_vegas", "eze", "stelvio", "tianmen", "gotthard"]:
		var track := Track.load_file("res://tracks/%s.json" % name)
		var steepest := 0.0
		var right_way := true
		for i in range(2, track.size() - 2) if track.open else range(track.size()):
			var bank := track.banks[i]
			steepest = maxf(steepest, absf(bank))
			var turn := track.rights[posmod(i - 2, track.size())].signed_angle_to(track.rights[(i + 2) % track.size()], Vector3.UP)
			if absf(turn) > 0.25:
				# Real streets stay level where others meet them, and change over in the middle of an S.
				right_way = right_way and (bank * turn > 0.0 or not track.real.is_empty() and absf(bank) < 0.035)
		check(right_way and steepest > 0.05 and steepest < Track.MAX_BANK + 0.0001, "%s: corners bank inward, gently (%.1f degrees)" % [name, rad_to_deg(atan(steepest))])
