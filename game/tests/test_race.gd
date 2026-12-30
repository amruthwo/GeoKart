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
	if "beginner" in args:
		_beginner()
	elif "hits" in args:
		_unlucky()
	elif "vegas" in args:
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
		var normal := 0.0
		for level in 4:
			# One race can hang on a lucky item, so each level gets four.
			var sum := 0.0
			for luck in 4:
				var win := _full_race(loop, level, 2, "Test Loop %s %d" % [CpuDriver.LEVELS[level]["name"], luck + 1], luck)
				sum += win
				if level == 1 and luck == 0:
					normal = win
			times.append(sum / 4.0)
		check(times[0] > times[1] and times[1] > times[2] and times[2] > times[3], "harder CPUs are faster (%.1f, %.1f, %.1f, %.1f s)" % times)
		check(is_equal_approx(normal, _full_race(loop, 1, 2, "repeat")), "the same seed gives the same race")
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


## A cone or oil dropped behind just before a hook arrives cuts it. Too early, or forward, doesn't.
func _cut_cables(track: Track) -> void:
	for way: Array in [["cone", Race.Item.CONE, 0.45, -1], ["oil", Race.Item.OIL, 0.3, -1], ["early cone", Race.Item.CONE, 1.2, -1], ["cone thrown forward", Race.Item.CONE, 0.45, 0]]:
		var race := _pair(track, 60.0)
		race.boxes.clear()
		race.box_waits.clear()
		race.pickups.coins.clear()
		race.pickups.hazards.clear()
		race.karts[0].speed = 28.0
		race.karts[1].speed = 28.0
		race.give(race.karts[1], way[1])
		race.give(race.karts[0], Race.Item.HOOK)
		var cut := false
		var dropped := false
		var boosted := false
		var ended := false
		for i in 330:
			var both := _idle(2)
			both[0].raise = i == 0
			both[0].throttle = 1.0
			both[1].throttle = 1.0
			both[1].raise = i == 0
			if not dropped and race.hook_left(race.karts[0], race.karts[1]) < way[2]:
				dropped = true
				both[1].fire = true
				both[1].aim = way[3]
			race.step(both, DT)
			cut = cut or ["cut", 1, 0] in race.events
			ended = ended or (dropped and race.karts[0].hook_target < 0)
			boosted = boosted or (ended and race.karts[0].boost_time > 0.0)
		var works: bool = way[2] < Race.CUT_WINDOW and way[3] < 0
		check(dropped and cut == works and boosted != works, "a last-moment %s behind cuts a tow hook and its boost" % way[0] if works else "an %s doesn't" % way[0] if way[2] > 1.0 else "a %s doesn't" % way[0])
		if works:
			check(race.karts[1].coins == 5 and race.karts[0].coins == 5 and race.karts[0].hits == 0 and race.karts[0].progress < race.karts[1].progress, "and nothing is stolen, nobody spins, and the hooker stays behind")
		else:
			check(race.karts[1].coins == 3, "so 2 coins are gone")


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
	check(race.karts[0].guard == Race.Item.CONE and race.karts[0].item == 0 and race.traps.is_empty(), "raising an item keeps it up")
	race.give(race.karts[0], Race.Item.OIL)
	_send(race, true, false)
	check(race.karts[0].guard == Race.Item.CONE and race.karts[0].item == Race.Item.OIL, "a second item can wait behind a raised one")
	_send(race, false, true)
	check(race.traps.size() == 1 and race.karts[0].guard == 0 and race.karts[0].item == Race.Item.OIL, "firing uses the raised one first")
	_run(race, 90)
	check(race.traps.size() == 1 and race.ahead_of(162.0, race.traps[0].dist) > 20.0, "cones fly forward and land")

	race = _pair(track, 60.0)
	var holder := race.karts[0]
	race.give(holder, Race.Item.HONK)
	check(holder.has_room(), "with one item there's room for another")
	race.give(holder, Race.Item.CONE)
	check(holder.item == Race.Item.HONK and holder.next_item == Race.Item.CONE and not holder.has_room(), "a second item waits its turn, and two are the most")
	_send(race, true, false)
	check(holder.item == Race.Item.CONE and holder.next_item == 0 and holder.has_room(), "first in, first out")
	race.give(holder, Race.Item.FUEL)
	_send(race, true, false)
	check(holder.guard == Race.Item.CONE and holder.item == Race.Item.FUEL and not holder.has_room(), "a raised item counts as one of the two")

	race = _pair(track, -20.0)
	_fire(race, Race.Item.CONE, true)
	race.karts[1].speed = 30.0
	_run(race, 60)
	check(race.karts[1].hits == 1 and race.karts[1].coins == 3, "a cone dropped behind spins out a chaser for 2 coins")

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
	race.give(race.karts[0], Race.Item.CONE)
	_send(race, true, false)
	race.give(race.karts[0], Race.Item.FUEL)
	_send(race, true, false)
	check(race.karts[0].boost_time > 0.5 and race.karts[0].item_count == 2 and race.karts[0].guard == Race.Item.CONE, "fuel works on one press with a cone still raised, three times for the back half")

	race = _pair(track, 8.0)
	race.karts[1].speed = 20.0
	_fire(race, Race.Item.HONK)
	check(race.karts[1].speed < 14.0 and race.karts[1].shove.length() > 5.0 and race.karts[1].coins == 4, "road rage shoves and slows a neighbor")
	check(race.karts[0].shove.length() < 0.1, "but not the honker")
	check(["shoved", 1, 0, 1] in race.events, "and the neighbor is told who it was")

	for guard: Race.Item in [Race.Item.NONE, Race.Item.CONE]:
		race = _pair(track, 60.0)
		race.karts[1].speed = 28.0
		race.boxes.clear()
		race.box_waits.clear()
		race.pickups.coins.clear()
		race.pickups.hazards.clear()
		if guard != Race.Item.NONE:
			race.give(race.karts[1], guard)
			var other := _idle(2)
			other[1].raise = true
			race.step(other, DT)
		_fire(race, Race.Item.HOOK)
		for i in 330:
			var both := _idle(2)
			both[1].throttle = 1.0
			race.step(both, DT)
			if race.karts[0].hook_target < 0:
				break
		check(race.karts[0].progress > race.karts[1].progress + 3.0 and race.karts[0].hits == 0 and race.karts[1].hits == 0, "the tow hook pulls you past, not into them")
		if guard == Race.Item.NONE:
			check(race.karts[0].coins == 7 and race.karts[1].coins == 3, "and steals 2 coins")
		else:
			check(race.karts[0].item == guard and race.karts[1].guard == 0, "or whatever they had raised")
	_cut_cables(track)
	_in_weather(track)
	_far_reaching(track)
	race = _pair(track, 160.0)
	race._rank()
	_fire(race, Race.Item.HOOK)
	check(race.karts[0].rank == 2 and race.karts[0].item == 0 and race.karts[0].boost_time > 0.5, "a hook with nobody in range becomes a boost, so nobody far behind is stuck with it")
	race = _pair(track, 60.0)
	race._rank()
	race.give(race.karts[0], Race.Item.HOOK)
	var back := _idle(2)
	back[0].raise = true
	back[0].aim = -1
	race.step(back, DT)
	check(race.karts[0].item == Race.Item.HOOK and race.karts[0].hook_target < 0, "aimed behind at nobody, it's kept for whoever is ahead")
	race = _pair(track, -160.0)
	race._rank()
	_fire(race, Race.Item.HOOK)
	check(race.karts[0].item == 0 and race.karts[0].boost_time > 0.5, "and the same for whoever has taken the lead")
	race = _pair(track, -25.0)
	race.karts[1].speed = 25.0
	race._rank()
	_fire(race, Race.Item.HOOK)
	check(race.karts[0].boost_time > 1.0 and race.karts[0].coins == 7 and race.karts[1].coins == 3 and race.karts[1].speed < 13.0, "in the lead it drags back whoever is behind, and robs them")

	for guard: Race.Item in [Race.Item.CONE, Race.Item.OIL]:
		race = _pair(track, -8.0)
		race.give(race.karts[0], guard)
		_send(race, true, false)
		race.karts[1].speed = 26.0
		_run(race, 40)
		var punished := race.karts[1].hits == 1 if guard == Race.Item.CONE else race.karts[1].slick_time > 0.0 or race.karts[1].shield_time > 0.0
		check(punished and race.karts[0].guard == 0 and race.karts[0].hits == 0, "rear-ending a raised %s sets it off" % Race.ITEM_NAMES[guard].to_lower())

	race = Race.new(track, [0, 1] as Array[int], 3, 1)
	race.help_player()
	race.karts[0].place(track, track.on_road(race.boxes[0].x - 50.0))
	race.box_waits.fill(Race.BOX_RESPAWN)
	_run(race, 24)
	check(race.box_waits[0] == 0.0, "taken boxes are back before a lone player arrives")


func _bumps(track: Track) -> void:
	var race := Race.new(track, [0, 2] as Array[int], 3, 1)
	for i in 2:
		race.karts[i].place(track, 160.0, i * 1.2 - 0.6)
	race._bump_karts()
	var heavy := absf(race.karts[0].hit.lateral + 0.0 - (race.karts[0].pos - track.point_at(160.0)).dot(track.right_at(160.0)))
	var light := absf(race.karts[1].hit.lateral + 0.0 - (race.karts[1].pos - track.point_at(160.0)).dot(track.right_at(160.0)))
	check(race.karts[0].pos.distance_to(race.karts[1].pos) > 1.9, "karts can't overlap")
	check(light > heavy * 1.4, "light karts get pushed more than heavy ones")
	race = Race.new(track, [0, 2] as Array[int], 3, 1)
	race.karts[0].place(track, 160.0)
	race.karts[1].place(track, 161.8)
	race.karts[0].speed = 30.0
	race.karts[1].speed = 18.0
	race._bump_karts()
	check(race.karts[1].speed > 26.0 and race.karts[0].speed < 27.0, "a rear-end shunt passes speed on (%.0f and %.0f)" % [race.karts[0].speed, race.karts[1].speed])
	var quick := INF
	var slow := 0.0
	var fair := true
	for c in Garage.CARS.size():
		var sum := Garage.stats(c)
		quick = minf(quick, sum[0] + sum[1] + sum[2])
		slow = maxf(slow, sum[0] + sum[1] + sum[2])
		fair = fair and sum.all(func(v: float) -> bool: return v >= 1.0 and v <= 5.0)
	check(fair and slow - quick <= 2.5, "every car gets about the same number of points")


## A player a little off the pace should stay in touch with the leaders.
func _comeback() -> void:
	var track := Track.load_file("res://tracks/san_francisco.json")
	var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 2, 4)
	race.help_player()
	var me := AutoDriver.new()
	me.drifts = true
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(race, 2, i))
	var far := 0.0
	while race.karts[0].finish_time == 0.0 and race.time < 200.0 and not race.karts.any(func(k: KartSim) -> bool: return k.finish_time > 0.0):
		race.karts[0].pace = 0.95
		var inputs: Array[KartInput] = [me.drive(race.karts[0], track)]
		for i in range(1, 8):
			inputs.append(drivers[i].drive(race.karts[i], track))
		race.step(inputs, DT)
		far = maxf(far, race.karts[race.order[0]].progress - race.karts[0].progress)
	check(far < 190.0, "HARD leaders wait for a player 5%% off the pace (%d m at most)" % int(far))


## Being hit again and again should hurt without ending the race. Single races vary a lot, so this averages
## eighteen, six at a time.
func _unlucky() -> void:
	var args := OS.get_cmdline_user_args()
	for level: int in [int(args[1])] if args.size() > 1 else [0, 1, 2, 3]:
		var places: Array[int] = []
		places.resize(18)
		var job := WorkerThreadPool.add_group_task(_unlucky_race.bind(level, places), 18, 6)
		WorkerThreadPool.wait_for_group_task_completion(job)
		var mean := float(places.reduce(func(sum: int, place: int) -> int: return sum + place, 0)) / 18.0
		check(mean <= [2.0, 3.5, 5.0, 6.0][level], "%s: a decent driver hit every 24 seconds still finishes %s" % [CpuDriver.LEVELS[level]["name"], places])
	if args.size() < 2:
		_beginner()


func _beginner() -> void:
	var beginner: Array[int] = []
	beginner.resize(6)
	var job := WorkerThreadPool.add_group_task(_first_race.bind(beginner), 6, 6)
	WorkerThreadPool.wait_for_group_task_completion(job)
	check(float(beginner.reduce(func(sum: int, place: int) -> int: return sum + place, 0)) / 18.0 <= 3.0, "EASY: someone who never drifts, uses items or boosts still finishes %s" % [beginner])


## Slow to react, wandering across the road, and hit now and then.
func _first_race(seed: int, places: Array[int]) -> void:
	var race := Race.new(Track.load_file("res://tracks/las_vegas.json"), [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 2, seed)
	race.help_player()
	var me := AutoDriver.new()
	me.drifts = false
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(race, 0, seed * 10 + i))
	var next := 20.0
	while race.karts[0].finish_time == 0.0 and race.time < 400.0:
		var inputs: Array[KartInput] = [me.drive(race.karts[0], race.track)]
		inputs[0].steer = clampf(inputs[0].steer + 0.3 * sin(race.time * 1.3 + seed), -1.0, 1.0)
		inputs[0].throttle = 0.93
		for i in range(1, 8):
			inputs.append(drivers[i].drive(race.karts[i], race.track))
		if race.time > next:
			next += 30.0
			race.karts[0].take_hit()
		race.step(inputs, DT)
	places[seed] = race.karts[0].rank


func _unlucky_race(seed: int, level: int, places: Array[int]) -> void:
	var race := Race.new(Track.load_file("res://tracks/las_vegas.json"), [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 2, seed)
	race.help_player()
	var me := CpuDriver.new(race, 2, 900 + seed)
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(race, level, seed * 10 + i))
	var next := 14.0
	while race.karts[0].finish_time == 0.0 and race.time < 260.0:
		var inputs: Array[KartInput] = [me.drive(race.karts[0], race.track)]
		race.karts[0].pace = 1.0 if level < 3 else float(CpuDriver.LEVELS[3]["pace"])
		for i in range(1, 8):
			inputs.append(drivers[i].drive(race.karts[i], race.track))
		if race.time > next:
			next += 24.0
			race.karts[0].shield_time = 0.0
			race.karts[0].guard = 0
			race.karts[0].take_hit()
		race.step(inputs, DT)
	places[seed] = race.karts[0].rank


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


## The red light and the drone.
func _far_reaching(track: Track) -> void:
	var race := _pair(track, 40.0)
	race.karts[0].speed = 30.0
	race.karts[1].speed = 30.0
	_fire(race, Race.Item.RED)
	check(race.karts[1].red_time > 0.0 and race.karts[0].red_time == 0.0, "a red light holds up everyone but its owner")
	var both := _idle(2)
	both[0].throttle = 1.0
	both[1].throttle = 1.0
	for i in 60:
		race.step(both, DT)
	check(race.karts[1].speed < 20.0 and race.karts[0].speed > 25.0, "to about half speed (%.0f against %.0f m/s)" % [race.karts[1].speed, race.karts[0].speed])
	race.karts[1].boost_time = 1.0
	for i in 20:
		race.step(both, DT)
	check(race.karts[1].speed > 24.0, "a boost runs the light")
	race = _pair(track, 40.0)
	race.karts[1].guard = Race.Item.BUBBLE
	race.karts[1].guard_count = 1
	_fire(race, Race.Item.RED)
	check(race.karts[1].red_time == 0.0 and race.karts[1].guard == 0, "bubble wrap blocks it")

	# Nothing stops a drone but bubble wrap burst at the last moment.
	for way: String in ["nothing", "a cone", "road rage", "a recent hit", "idle wrap", "an early burst", "a late burst"]:
		race = Race.new(track, [0, 1, 2] as Array[int], 3, 5)
		race.boxes.clear()
		race.box_waits.clear()
		race.pickups.coins.clear()
		race.pickups.hazards.clear()
		for i in 3:
			race.karts[i].place(track, track.start + 20.0 + i * 70.0)
			race.karts[i].progress = 20.0 + i * 70.0
		race._rank()
		var leader := race.karts[2]
		if way != "nothing" and way != "road rage" and way != "a recent hit":
			leader.guard = Race.Item.CONE if way == "a cone" else Race.Item.BUBBLE
			leader.guard_count = 1
		race.give(race.karts[0], Race.Item.DRONE)
		var warned := -1.0
		var ended := -1.0
		for i in 600:
			var inputs := _idle(3)
			inputs[0].raise = i == 0
			var gap := race.drone_gap(race.chasers[0], leader) if not race.chasers.is_empty() else INF
			if warned < 0.0 and gap < INF:
				warned = race.time
			if way == "road rage" and gap < 8.0:
				race._honk(leader)
			elif way == "a recent hit" and gap < 8.0:
				leader.shield_time = 1.0
			inputs[2].fire = (way == "an early burst" and gap < 30.0) or (way == "a late burst" and gap < 7.0)
			race.step(inputs, DT)
			if race.chasers.is_empty():
				ended = race.time
				break
		if way == "nothing":
			check(leader.hits == 1 and race.karts[1].hits == 0, "a drone passes second place and gets the leader")
			check(ended - warned > 1.0, "with a warning first (%.1f s)" % (ended - warned))
		else:
			check(ended > 0.0 and leader.hits == int(way != "a late burst"), "%s %s a drone" % [way, "stops" if way == "a late burst" else "doesn't stop"])
	race = _pair(track, -40.0)
	race._rank()
	_fire(race, Race.Item.DRONE)
	check(race.chasers.is_empty() and race.karts[0].boost_time > 0.5 and race.karts[0].item == 0, "a leader's drone becomes a boost instead of getting stuck")
	for shield: Race.Item in [Race.Item.NONE, Race.Item.OIL, Race.Item.CONE]:
		race = _pair(track, 60.0)
		race.karts[1].speed = 20.0
		if shield == Race.Item.OIL:
			race.karts[1].guard = shield
			race.karts[1].guard_count = 1
		elif shield == Race.Item.CONE:
			race._drop(race.karts[1], shield, -20.0)
		var drops := race.traps.size()
		_fire(race, Race.Item.RC)
		var launched := race.chasers.size() == 1
		for i in 400:
			race.step(_idle(2), DT)
			if race.chasers.is_empty():
				break
		if shield == Race.Item.NONE:
			check(launched and race.karts[1].hits == 1 and race.karts[0].hits == 0, "an R/C car gets the racer ahead")
		elif shield == Race.Item.OIL:
			check(race.karts[1].hits == 0 and race.karts[1].guard == 0, "a raised oil can stops it")
		else:
			check(race.karts[1].hits == 0 and race.traps.size() == drops - 1, "so does a cone left on the road")
	race = _pair(track, 160.0)
	race._rank()
	race.karts[1].finish_time = 9.0
	race._rank()
	_fire(race, Race.Item.RC)
	check(race.chasers.is_empty() and race.karts[0].item == 0 and race.karts[0].boost_time > 0.5, "with nobody left to chase it becomes a boost")
	race = _pair(track, 700.0)
	race.boxes.clear()
	race.box_waits.clear()
	race.karts[1].speed = 0.0
	race._rank()
	_fire(race, Race.Item.RC)
	for i in 1500:
		race.step(_idle(2), DT)
		if race.chasers.is_empty():
			break
	check(race.karts[1].hits == 1, "distance doesn't matter to an R/C car")
	for back: Array in [["in first place", -300.0, 0], ["aimed behind", -300.0, -1]]:
		race = Race.new(track, [0, 1, 2] as Array[int], 3, 1)
		race.boxes.clear()
		race.box_waits.clear()
		race.pickups.hazards.clear()
		for id in 3:
			race.karts[id].place(track, 900.0 + [0.0, -300.0, 200.0 if back[2] < 0 else -500.0][id], 0.0)
			race.karts[id].progress = [900.0, 600.0, 1100.0 if back[2] < 0 else 400.0][id]
		race._rank()
		race.karts[0].item = Race.Item.RC
		race.karts[0].item_count = 1
		var send: Array[KartInput] = _idle(3)
		send[0].raise = true
		send[0].aim = back[2]
		race.step(send, DT)
		var warned := 0
		for i in 1500:
			race.step(_idle(3), DT)
			warned += int(not race.threats(race.karts[1]).filter(func(t: Array) -> bool: return t[0] == Race.Item.RC and t[1] > 0.0).is_empty())
			if race.chasers.is_empty():
				break
		check(race.karts[1].hits == 1 and race.karts[0].hits == 0 and race.karts[2].hits == 0 and warned > 40, "%s it goes back for the racer one place behind, who gets a warning" % back[0])

	race = Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 3, 5)
	var early := 0
	var late := 0
	var leader := 0
	for i in 2000:
		early += int(race.roll_item(8) in [Race.Item.RED, Race.Item.DRONE])
	race.red_rest = 0.0
	race.drone_rest = 0.0
	for i in 2000:
		late += int(race.roll_item(8) in [Race.Item.RED, Race.Item.DRONE])
		leader += int(race.roll_item(3, true) in [Race.Item.RED, Race.Item.DRONE])
	check(early == 0 and leader == 0 and late > 150 and late < 500, "neither turns up early or for the leader (%d in 2000 for last place)" % late)


func _drive_all(race: Race, track: Track, label: String) -> void:
	_drivers.clear()
	for i in race.karts.size():
		_drivers.append(CpuDriver.new(race, 1, 50 + i))
	while race.time < 200.0 and race.karts.any(func(k: KartSim) -> bool: return k.finish_time == 0.0):
		race.step(_inputs(race, track), DT)
	check(race.karts.all(func(k: KartSim) -> bool: return k.finish_time > 0.0), label + ": everyone finishes")


func _units() -> void:
	var was := Units.imperial
	Units.imperial = true
	check(roundi(Units.speed(31.0)) == 69 and Units.far(9000.0) == "5.6 MI" and Units.near(30.0) == "98 FT" and Units.left(500.0) == "1640 FT", "imperial units")
	Units.imperial = false
	check(roundi(Units.speed(31.0)) == 112 and Units.far(9000.0) == "9.0 KM" and Units.near(30.0) == "30 M" and Units.left(500.0) == "500 M", "metric units")
	Units.imperial = was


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
	var middle := {}
	race.helped = true
	race.red_rest = 0.0
	race.drone_rest = 0.0
	var stuck := 0
	for i in 2000:
		var c := race.roll_item(4)
		middle[c] = middle.get(c, 0) + 1
		race.karts[0].rank = 1
		race.karts[0].item_wait = 0.001
		race.karts[0].item = 0
		race.red_rest = 0.0
		race.drone_rest = 0.0
		race._update_item(race.karts[0], KartInput.new(), DT)
		stuck += int(race.karts[0].item in Race.NEEDS_SOMEONE_AHEAD)
	check(stuck == 0, "a leading player never gets an item that needs someone ahead")
	var brawl := func(from: Dictionary) -> int: return from.get(Race.Item.HONK, 0) + from.get(Race.Item.RC, 0)
	var shields := func(from: Dictionary) -> int: return from.get(Race.Item.CONE, 0) + from.get(Race.Item.OIL, 0) + from.get(Race.Item.BUBBLE, 0)
	check(brawl.call(middle) > brawl.call(first) * 2 and brawl.call(middle) > brawl.call(last), "the middle of the pack gets the most to fight with")
	check(shields.call(first) > 1500 and shields.call(first) > shields.call(middle) * 1.5 and shields.call(middle) > shields.call(last) * 1.5, "and the leader the most to defend with")
	check(first.get(Race.Item.HOOK, 0) < 200 and last[Race.Item.FUEL] > first[Race.Item.FUEL] * 3, "last place gets more help than first")


func _layout(track: Track) -> void:
	var fair := true
	for t: Track in [track, Track.load_file("res://tracks/las_vegas.json")]:
		var race := Race.new(t, [0, 1] as Array[int], 1, 1)
		for i in range(0, race.boxes.size(), 4):
			fair = fair and race._clear(race.boxes[i].x)
	check(fair, "item boxes never sit on coins or hazards")


func _full_race(track: Track, level: int, laps: int, label: String, luck := 0) -> float:
	var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], laps, 11 + luck)
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(race, level, 100 + i + luck * 10))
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


## Rain and snow make karts slide more, and rivals still get round.
func _in_weather(track: Track) -> void:
	var slid := []
	for kind in 3:
		track.weather = kind
		var race := Race.new(track, [0] as Array[int], 1, 1)
		var most := 0.0
		for i in 214:
			var input := KartInput.new()
			input.throttle = 1.0
			input.steer = 1.0 if i > 200 else 0.0
			race.step([input] as Array[KartInput], DT)
			most = maxf(most, absf(angle_difference(race.karts[0].yaw, race.karts[0].travel)))
		slid.append(most)
	check(slid[1] > slid[0] * 1.2 and slid[2] > slid[1] * 1.1, "tires slide more in rain, and most in snow (%.2f, %.2f, %.2f)" % slid)
	for kind: int in [1, 2]:
		track.weather = kind
		var race := Race.new(track, [0, 1, 2, 3, 4, 5, 6, 7] as Array[int], 1, 5)
		var drivers: Array[CpuDriver] = []
		for i in 8:
			drivers.append(CpuDriver.new(race, 2, 50 + i))
		while race.time < 240.0 and race.karts.any(func(k: KartSim) -> bool: return k.finish_time == 0.0):
			var inputs: Array[KartInput] = []
			for i in 8:
				inputs.append(drivers[i].drive(race.karts[i], track))
			race.step(inputs, DT)
		check(race.karts.all(func(k: KartSim) -> bool: return k.finish_time > 0.0), "every rival finishes in the %s, the last in %.0f s" % [Weather.NAMES[kind].to_lower(), race.time])
	# Real places, some snowy and some not.
	for place: Array in [["Ankara", 39.93, 32.86, 900, true], ["Istanbul", 41.0, 28.97, 30, true], ["Denver", 39.74, -104.99, 1600, true], ["New York", 40.7, -74.0, 10, true], ["Oslo", 59.9, 10.7, 20, true], ["Sapporo", 43.06, 141.35, 20, true], ["Queenstown", -45.03, 168.66, 330, true], ["Izmir", 38.42, 27.14, 10, false], ["Kauai", 22.1, -159.5, 20, false], ["Miami", 25.8, -80.2, 2, false], ["Los Angeles", 34.05, -118.24, 90, false], ["San Francisco", 37.77, -122.42, 20, false], ["Rome", 41.9, 12.5, 20, false], ["Nice", 43.7, 7.27, 10, false], ["Sydney", -33.87, 151.2, 20, false], ["Singapore", 1.3, 103.8, 10, false], ["Phoenix", 33.45, -112.07, 330, false], ["Mexico City", 19.43, -99.13, 2240, false]]:
		if Weather.snows(place[1], place[2], place[3]) != place[4]:
			check(false, "it %s in %s" % ["snows" if place[4] else "doesn't snow", place[0]])
	check(Weather.settle(Weather.SNOW, false) == Weather.RAIN and Weather.settle(Weather.SNOW, true) == Weather.SNOW, "it only snows where it really does")
	track.weather = 0
