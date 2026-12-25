extends SceneTree
## godot --headless --path game -s res://tests/test_race.gd

const DT := 1.0 / 60
var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _initialize() -> void:
	var loop := Track.load_file("res://tracks/test_loop.json")
	var args := OS.get_cmdline_user_args()
	if "vegas" in args:
		_full_race(Track.load_file("res://tracks/las_vegas.json"), 1, 1, "Las Vegas normal")
	elif "sf" in args:
		_full_race(Track.load_file("res://tracks/san_francisco.json"), 0, 1, "San Francisco easy")
		_full_race(Track.load_file("res://tracks/san_francisco.json"), 2, 1, "San Francisco hard")
	else:
		_items(loop)
		_bumps(loop)
		_odds(loop)
		_layout(loop)
		_drafts(loop)
		_warnings(loop)
		_open_road()
		_comeback()
		CpuDriver.banding = false
		var times: Array[float] = []
		for level in 3:
			times.append(_full_race(loop, level, 2, "Test Loop " + CpuDriver.LEVELS[level]["name"]))
		check(times[0] > times[1] and times[1] > times[2], "harder CPUs are faster (%.1f, %.1f, %.1f s)" % times)
		check(is_equal_approx(times[1], _full_race(loop, 1, 2, "repeat")), "the same seed gives the same race")
	quit(1 if failures else 0)


func _idle(count: int) -> Array[KartInput]:
	var list: Array[KartInput] = []
	for i in count:
		list.append(KartInput.new())
	return list


func _pair(track: Track, gap: float) -> Race:
	var race := Race.new(track, [0, 1] as Array[int], 3, 1)
	for i in 2:
		var kart := race.karts[i]
		kart.place(track, 160.0 + gap * i)
		kart.progress = 160.0 + gap * i
		kart.coins = 5
	race._rank()
	return race


## Raises an item and fires it.
func _fire(race: Race, item: Race.Item, back := false) -> void:
	race.give(race.karts[0], item)
	_send(race, true, true, back)


func _send(race: Race, raise: bool, fire: bool, back := false) -> void:
	var inputs := _idle(2)
	inputs[0].raise = raise
	inputs[0].fire = fire
	inputs[0].aim = -1 if back else 0
	race.step(inputs, DT)


func _run(race: Race, ticks: int) -> void:
	for i in ticks:
		race.step(_idle(2), DT)


func _items(track: Track) -> void:
	var race := _pair(track, 36.0)
	race.give(race.karts[0], Race.Item.CONE)
	_send(race, true, false)
	_run(race, 30)
	check(race.karts[0].guard == Race.Item.CONE and race.karts[0].item == 0 and race.traps.is_empty(), "raising an item keeps it up and frees the slot")
	race.give(race.karts[0], Race.Item.OIL)
	_send(race, true, false)
	check(race.karts[0].guard == Race.Item.CONE and race.karts[0].item == Race.Item.OIL, "a second item can wait behind a raised one")
	_send(race, false, true)
	check(race.traps.size() == 1 and race.karts[0].guard == 0 and race.karts[0].item == Race.Item.OIL, "firing uses the raised one first")
	_run(race, 90)
	check(race.traps.size() == 1 and race.ahead_of(162.0, race.traps[0].dist) > 20.0, "cones fly forward and land")

	race = _pair(track, -20.0)
	_fire(race, Race.Item.CONE, true)
	race.karts[1].speed = 30.0
	_run(race, 60)
	check(race.karts[1].hits == 1 and race.karts[1].coins == 2, "a cone dropped behind spins out a chaser for 3 coins")

	race = _pair(track, -20.0)
	_fire(race, Race.Item.OIL, true)
	race.karts[1].speed = 30.0
	var slipped := false
	for i in 60:
		_run(race, 1)
		slipped = slipped or race.karts[1].slick_time > 0.0
	check(slipped and race.karts[1].hits == 0, "oil makes karts slide without a full spin-out")

	var sides := true
	for item: Race.Item in Race.GUARDS:
		for behind: bool in [false, true]:
			race = _pair(track, 60.0)
			var kart := race.karts[0]
			race.give(kart, item)
			var count := kart.item_count
			_send(race, true, false)
			var got_hit := kart.take_hit(behind)
			var covered: bool = Race.GUARDS[item][1 if behind else 0]
			sides = sides and got_hit != covered and kart.guard_count == count - int(covered)
	check(sides, "each guard blocks the sides it should, and is used up")
	race = _pair(track, 60.0)
	race.give(race.karts[0], Race.Item.BUBBLE)
	check(race.karts[0].take_hit(true), "an item that isn't raised doesn't block")
	race = _pair(track, 60.0)
	race.give(race.karts[0], Race.Item.OIL)
	_send(race, true, false)
	race.karts[0].take_hit(true)
	_run(race, 1)
	check(race.traps.size() == 1, "blocking with oil spills it")
	race = _pair(track, 60.0)
	race.give(race.karts[0], Race.Item.BUBBLE)
	_send(race, true, false)
	_run(race, 490)
	check(race.karts[0].guard == 0, "bubble wrap bursts by itself after 8 seconds")

	race = _pair(track, 30.0)
	_fire(race, Race.Item.FUEL)
	check(race.karts[0].boost_time > 0.5 and race.karts[0].guard_count == 2, "fuel boosts, with three charges for the back half")
	_send(race, false, true)
	check(race.karts[0].guard_count == 1, "each extra press uses another charge")

	race = _pair(track, 8.0)
	race.karts[1].speed = 20.0
	_fire(race, Race.Item.HONK)
	check(race.karts[1].speed < 14.0 and race.karts[1].shove.length() > 5.0 and race.karts[1].coins == 4, "road rage shoves and slows a neighbor")
	check(race.karts[0].shove.length() < 0.1, "but not the honker")

	race = _pair(track, 60.0)
	_fire(race, Race.Item.HOOK)
	for i in 215:
		_run(race, 1)
		if race.events.any(func(e: Array) -> bool: return e[0] == "steal"):
			break
	check(race.karts[0].coins == 7 and race.karts[1].coins == 3, "the tow hook steals 2 coins")
	check(race.karts[0].progress > race.karts[1].progress - 12.0, "and pulls you up to the kart ahead")
	race = _pair(track, -60.0)
	_fire(race, Race.Item.HOOK)
	check(race.karts[0].guard == Race.Item.HOOK, "a hook with no target isn't wasted")


func _bumps(track: Track) -> void:
	var race := Race.new(track, [0, 2] as Array[int], 3, 1)
	for i in 2:
		race.karts[i].place(track, 160.0, i * 1.2 - 0.6)
	race._bump_karts()
	var heavy := absf(race.karts[0].hit.lateral + 0.0 - (race.karts[0].pos - track.point_at(160.0)).dot(track.right_at(160.0)))
	var light := absf(race.karts[1].hit.lateral + 0.0 - (race.karts[1].pos - track.point_at(160.0)).dot(track.right_at(160.0)))
	check(race.karts[0].pos.distance_to(race.karts[1].pos) > 1.9, "karts can't overlap")
	check(light > heavy * 1.5, "light karts get pushed more than heavy ones")


## A player a little off the pace should stay in touch with the leaders.
func _comeback() -> void:
	var track := Track.load_file("res://tracks/san_francisco.json")
	var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 2, 4)
	race.help_player()
	var me := AutoDriver.new()
	me.drifts = true
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(race, 1, i))
	var far := 0.0
	while race.karts[0].finish_time == 0.0 and race.time < 200.0 and not race.karts.any(func(k: KartSim) -> bool: return k.finish_time > 0.0):
		race.karts[0].pace = 0.95
		var inputs: Array[KartInput] = [me.drive(race.karts[0], track)]
		for i in range(1, 8):
			inputs.append(drivers[i].drive(race.karts[i], track))
		race.step(inputs, DT)
		far = maxf(far, race.karts[race.order[0]].progress - race.karts[0].progress)
	check(far < 190.0, "NORMAL leaders wait for a player 5%% off the pace (%d m at most)" % int(far))


func _drafts(track: Track) -> void:
	for lined_up: bool in [true, false]:
		var race := _pair(track, 9.0)
		race.karts[1].place(track, 169.0, 0.0 if lined_up else 5.0)
		var boosted := false
		for i in 150:
			for kart in race.karts:
				kart.speed = 25.0
				kart.boost_time = 0.0
			race.step(_idle(2), DT)
			boosted = boosted or race.events.any(func(e: Array) -> bool: return e[0] == "draft" and e[1] == 0)
		check(boosted == lined_up, "following closely earns a slipstream boost" if lined_up else "driving alongside doesn't")


func _warnings(track: Track) -> void:
	var race := _pair(track, -20.0)
	check(race.threats(race.karts[0]).is_empty(), "no warning for a harmless kart behind")
	race.give(race.karts[1], Race.Item.CONE)
	var inputs := _idle(2)
	inputs[1].raise = true
	race.step(inputs, DT)
	var seen := race.threats(race.karts[0])
	check(seen.size() == 1 and seen[0][0] == Race.Item.CONE and not seen[0][3], "a raised cone behind gives an early warning")
	inputs[1].fire = true
	race.step(inputs, DT)
	seen = race.threats(race.karts[0])
	check(not seen.is_empty() and seen[0][3], "a thrown one gives an urgent warning")


## A gentle S of road from A to B.
func _open_road() -> void:
	var points := []
	for i in 80:
		points.append([sin(i * 0.12) * 60.0, 4.0 + 4.0 * sin(i * 0.2), i * -14.0])
	var track := Track.from_data({"name": "A to B", "open": true, "width": 16, "verge": 3, "points": points, "boost_pads": [0.5]})
	var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 1, 3)
	var behind := race.karts.all(func(k: KartSim) -> bool: return k.hit.dist < track.start and k.hit.dist > 4.0)
	check(behind, "an open road has room for the grid behind the start line")
	_drive_all(race, track, "Open road")
	for i in 600:
		race.step(_inputs(race, track), DT)
	check(race.karts.all(func(k: KartSim) -> bool: return k.hit.dist < track.length - 3.0 and absf(k.speed) < 2.0), "and everyone stops before the end")


var _drivers: Array[CpuDriver] = []


func _inputs(race: Race, track: Track) -> Array[KartInput]:
	var list: Array[KartInput] = []
	for i in race.karts.size():
		list.append(_drivers[i].drive(race.karts[i], track))
	return list


func _drive_all(race: Race, track: Track, label: String) -> void:
	_drivers.clear()
	for i in race.karts.size():
		_drivers.append(CpuDriver.new(race, 1, 50 + i))
	while race.time < 200.0 and race.karts.any(func(k: KartSim) -> bool: return k.finish_time == 0.0):
		race.step(_inputs(race, track), DT)
	check(race.karts.all(func(k: KartSim) -> bool: return k.finish_time > 0.0), label + ": everyone finishes")


func _odds(track: Track) -> void:
	var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 3, 5)
	var first := {}
	var last := {}
	for i in 2000:
		var a := race.roll_item(1)
		var b := race.roll_item(8)
		first[a] = first.get(a, 0) + 1
		last[b] = last.get(b, 0) + 1
	check(not first.has(Race.Item.NONE) and not last.has(Race.Item.NONE), "boxes always give something")
	check(not first.has(Race.Item.HOOK) and last[Race.Item.FUEL] > first[Race.Item.FUEL] * 3, "last place gets more help than first")


func _layout(track: Track) -> void:
	var fair := true
	for t: Track in [track, Track.load_file("res://tracks/las_vegas.json")]:
		var race := Race.new(t, [0, 1] as Array[int], 1, 1)
		for i in range(0, race.boxes.size(), 4):
			fair = fair and race._clear(race.boxes[i].x)
	check(fair, "item boxes never sit on coins or hazards")


func _full_race(track: Track, level: int, laps: int, label: String) -> float:
	var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], laps, 11)
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(race, level, 100 + i))
	var used := {}
	var hits := 0
	var blocks := 0
	var changes := 0
	var leader := race.order[0]
	var done := 0
	var began := Time.get_ticks_usec()
	while done < 8 and race.time < 400.0:
		var inputs: Array[KartInput] = []
		for i in 8:
			inputs.append(drivers[i].drive(race.karts[i], track))
		race.step(inputs, DT)
		for e in race.events:
			if e[0] == "use":
				used[e[2]] = used.get(e[2], 0) + 1
			elif e[0] == "hit":
				hits += 1
			elif e[0] == "block":
				blocks += 1
			elif e[0] == "finish":
				done += 1
		if race.order[0] != leader:
			leader = race.order[0]
			changes += 1
	var cost := (Time.get_ticks_usec() - began) / (race.time * 60.0) / 1000.0
	var walls := 0
	var best := INF
	var worst := 0.0
	for kart in race.karts:
		walls += kart.wall_hits
		best = minf(best, kart.finish_time)
		worst = maxf(worst, kart.finish_time)
	print("%s: win %.1f s, last %.1f s, lead changes %d, items %s, hits %d, blocks %d, wall hits %d, %.2f ms per tick" % [label, best, worst, changes, used, hits, blocks, walls, cost])
	if label != "repeat":
		check(done == 8, label + ": everyone finishes")
		check(used.size() >= 5 and hits + blocks > 0, label + ": items get used and land")
		check(worst - best < 30.0, label + ": the pack stays close (%.1f s spread)" % (worst - best))
	return best
