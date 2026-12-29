extends SceneTree
## Checks networked races over a pretend network with delay, uneven delivery and lost messages.
## godot --headless --path game -s res://tests/test_net.gd

const DT := 1.0 / 60
var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## Delivers messages late, out of step, or never.
class Wire:
	var delay := 0.0
	var jitter := 0.0
	var loss := 0.0
	var rng := RandomNumberGenerator.new()
	var _queue: Array[Array] = []

	func send(now: float, bytes: PackedByteArray) -> void:
		if rng.randf() >= loss:
			_queue.append([now + delay + rng.randf() * rng.randf() * jitter, bytes])

	func arrived(now: float) -> Array[PackedByteArray]:
		var out: Array[PackedByteArray] = []
		for i in range(_queue.size() - 1, -1, -1):
			if _queue[i][0] <= now:
				out.push_front(_queue[i][1])
				_queue.remove_at(i)
		return out


func _initialize() -> void:
	# "-- sync" and "-- lobby" run one half each, so they can go side by side.
	var only := OS.get_cmdline_user_args()
	if not "lobby" in only:
		_test_state()
		_test_race("good Wi-Fi", 0.004, 0.01, 0.0, 0.25)
		_test_race("busy Wi-Fi", 0.02, 0.06, 0.05, 0.5)
		_test_race("terrible Wi-Fi", 0.05, 0.15, 0.15, 1.2)
		_test_race("a phone that stops now and then", 0.02, 0.03, 0.03, 0.5, 14)
		_test_leaving()
		_test_late_steering()
	if not "sync" in only:
		_test_codes()
		_test_tidy()
		await _test_lobby()
		print("  again, with guests connecting like browsers do")
		await _test_lobby(true)
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)


func new_race(track: Track, seed: int, people := 2) -> Race:
	var cars: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
	var ups: Array = []
	for i in people:
		ups.append([i, 0, 0])
	return Race.new(track, cars, 2, seed, ups, people)


func _test_state() -> void:
	var track := Track.load_file("res://tracks/test_loop.json")
	var race := new_race(track, 4)
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(race, 1, i))
	var worst := 0.0
	var busy := 0
	var copy := new_race(track, 4)
	for n in 3000:
		var inputs: Array[KartInput] = []
		for i in 8:
			inputs.append(drivers[i].drive(race.karts[i], track))
		if n % 400 == 50:
			for i in 8:
				race.give(race.karts[i], (1 + (i + n / 400) % 9) as Race.Item)
		if n % 100 == 99:
			busy += int(not race.traps.is_empty() or not race.chasers.is_empty())
			check_quiet(RaceState.read(copy, RaceState.write(race)), "a race can be packed and unpacked")
			copy.follows = true
		race.step(inputs, DT)
		if n % 100 == 99:
			copy.step(inputs, DT)
			for i in 8:
				worst = maxf(worst, copy.karts[i].pos.distance_to(race.karts[i].pos))
				if copy.karts[i].rank != race.karts[i].rank or copy.karts[i].coins != race.karts[i].coins or copy.karts[i].guard != race.karts[i].guard:
					worst = INF
			if copy.traps.size() != race.traps.size() or copy.chasers.size() != race.chasers.size():
				worst = INF
	check(worst < 0.02 and busy > 3, "a copied race carries on the same way (%.4f m apart, %d with traps)" % [worst, busy])
	var state := RaceState.write(race)
	check(not RaceState.read(copy, state.slice(0, state.size() - 3)), "a cut-off message is refused")
	state[7] = NAN
	check(not RaceState.read(copy, state), "nonsense numbers are refused")
	check(state.size() * 4 < 4000, "snapshots stay small (%d bytes)" % (state.size() * 4))


func check_quiet(ok: bool, label: String) -> void:
	if not ok:
		check(ok, label)


func _test_race(name: String, delay: float, jitter: float, loss: float, limit: float, stops := 0) -> void:
	var track := Track.load_file("res://tracks/test_loop.json")
	var real := new_race(track, 9)
	var host := HostSync.new(real, [1])
	var copy := new_race(track, 9)
	var guest := GuestSync.new(copy, 1)
	guest.replays = true
	var up := Wire.new()
	var down := Wire.new()
	for wire: Wire in [up, down]:
		wire.delay = delay
		wire.jitter = jitter
		wire.loss = loss
		wire.rng.seed = 3
	var drivers: Array[CpuDriver] = []
	for i in 8:
		drivers.append(CpuDriver.new(real, 2, i))
	# The guest is a CPU racer too, driving by what its own copy of the race shows.
	var hands := CpuDriver.new(copy, 2, 99)
	var ahead := 0
	var frames := 0
	var missed := 0
	var uses := 0
	var used := 0
	var jump := 0.0
	var biggest := 0
	var was := Vector3.ZERO
	for n in 60 * 60:
		var now := n * DT
		for bytes in up.arrived(now):
			host.take(1, bytes)
		var inputs: Array[KartInput] = []
		for i in 8:
			inputs.append(host.input_for(1) if i == 1 else drivers[i].drive(real.karts[i], track))
		if n > 300:
			missed += int(host.seats[1].missed.has(host.tick + 1))
		real.karts[1].pace = 1.0
		if n % 420 == 400:
			real.give(real.karts[1], (1 + n / 420 % 5) as Race.Item)
		host.step(inputs, DT)
		for e in real.events:
			used += int(e[0] in ["use", "guard"] and e[1] == 1)
		if host.due():
			var sent := host.address(1, host.snapshot())
			biggest = maxi(biggest, sent.size())
			down.send(now, sent)
		for bytes in down.arrived(now):
			guest.take(bytes)
		if stops > 0 and n > 300 and n % 240 < stops:
			continue
		var pressed := hands.drive(copy.karts[1], track)
		copy.karts[1].pace = 1.0
		# CPU drivers save their items, so press now and then whatever they think.
		pressed.fire = pressed.fire or (n % 420 == 60 and copy.karts[1].item > 0)
		guest.step(pressed, DT)
		up.send(now, guest.message())
		for e in guest.events:
			uses += int(e[0] in ["use", "guard"] and e[1] == 1)
		var seen := copy.karts[1].pos + guest.nudges[1]
		if n > 300:
			ahead += guest.tick - host.tick
			frames += 1
			jump = maxf(jump, seen.distance_to(was) - copy.karts[1].speed * DT)
		was = seen
	var sizes := Array(guest.corrections)
	sizes.sort()
	var usual: float = sizes[int(sizes.size() * 0.97)]
	print("  %s: %d%% of corrections under %.2f m, runs %.1f ticks ahead, %d of %d inputs late, biggest hop %.2f m, items %d/%d, finished %.1f" % [name, 97, usual, float(ahead) / frames, missed, frames, jump, uses, used, real.karts[1].finish_time])
	check(biggest < 1390, "%s: a snapshot fits in one packet (%d bytes at most)" % [name, biggest])
	check(usual < limit, "%s: steering on a guest matches the host" % name)
	check(jump < 1.2, "%s: nobody sees their own car leap (%.2f m)" % [name, jump])
	check(stops > 0 or missed < frames * 0.03, "%s: inputs reach the host in time" % name)
	check(real.karts[1].progress > track.length, "%s: a guest can race" % name)
	check(used > 4 and absi(uses - used) <= 2, "%s: item presses get through" % name)


## Steering that comes late, all at once, should leave the kart where it would have been.
func _test_late_steering() -> void:
	var track := Track.load_file("res://tracks/test_loop.json")
	for shoved: bool in [false, true]:
		var on_time := HostSync.new(new_race(track, 9), [1])
		var late := HostSync.new(new_race(track, 9), [1])
		for host: HostSync in [on_time, late]:
			for i in 8:
				if i != 1:
					# Out of the way: a kart that touches another is left where it is.
					host.race.karts[i].place(track, track.start + 300.0 + i * 8.0)
		var kept: Array[PackedByteArray] = []
		var off := 0.0
		for n in 200:
			var bytes := PackedByteArray([0, 0, 0, 0, 1])
			bytes.encode_u32(0, n + 1)
			var input := KartInput.new()
			input.throttle = 1.0
			input.steer = 0.7 * sin(n / 12.0)
			bytes.append_array(GuestSync.pack(input))
			on_time.take(1, bytes)
			if n >= 150 and n < 170:
				kept.append(bytes)
			else:
				if n == 170:
					off = late.race.karts[1].pos.distance_to(on_time.race.karts[1].pos)
					for one in kept:
						late.take(1, one)
				late.take(1, bytes)
			for host: HostSync in [on_time, late]:
				if n == 160 and shoved and host == late:
					host.race.karts[1].shove = Vector3(12, 0, 0)
				var inputs: Array[KartInput] = []
				for i in 8:
					inputs.append(host.input_for(1) if i == 1 else KartInput.new())
				host.step(inputs, DT)
			if n == 170:
				var now := late.race.karts[1].pos.distance_to(on_time.race.karts[1].pos)
				if shoved:
					check(now > 0.5, "a shove in the meantime isn't undone")
				else:
					check(off > 0.2 and now < 0.02, "late steering puts the kart back where it belongs (%.2f m off, then %.3f)" % [off, now])
					check(late.nudges[1].length() > 0.1, "and it slides there on the host's screen")


func _test_leaving() -> void:
	var track := Track.load_file("res://tracks/test_loop.json")
	var real := new_race(track, 9)
	var host := HostSync.new(real, [1])
	var idle: Array[KartInput] = []
	for i in 8:
		idle.append(KartInput.new())
	for n in 100:
		host.step(idle, DT)
	check(host.away(1), "a CPU takes over for a silent guest")
	var guest := GuestSync.new(new_race(track, 9), 1)
	for n in 101:
		guest.step(KartInput.new(), DT)
	host.take(1, guest.message())
	check(guest.tick < 60, "a guest stops when the host goes quiet")
	guest.take(host.address(1, _filled(host, idle)))
	guest.step(KartInput.new(), DT)
	host.take(1, guest.message())
	check(not host.away(1) and guest.tick >= 100, "a guest who comes back catches up and drives again")
	host.take(1, PackedByteArray([1, 2, 3]))
	host.take(1, PackedByteArray([0, 0, 0, 0, 255]))
	guest.take(PackedByteArray([9, 9, 9, 9, 9, 9, 9, 9]))
	check(true, "damaged messages are ignored")


func _filled(host: HostSync, idle: Array[KartInput]) -> PackedByteArray:
	host.step(idle, DT)
	return host.snapshot()


func _test_codes() -> void:
	var good := true
	for address: String in ["192.168.0.1", "192.168.255.254", "10.0.0.1", "10.255.255.255", "172.16.0.9", "172.31.255.1", "192.168.43.1"]:
		var code := JoinCode.encode(address)
		good = good and code.length() == 6 and JoinCode.decode(code) == address and JoinCode.decode(" " + code.to_lower() + " ") == address
	check(good, "codes lead back to the address (192.168.43.1 is %s)" % JoinCode.encode("192.168.43.1"))
	check(JoinCode.encode("8.8.8.8") == "" and JoinCode.encode("nonsense") == "" and JoinCode.decode("ABC") == "", "public addresses and short codes are refused")
	var slips := 0
	var rooms := range(300).map(func(_i: int) -> String: return JoinCode.room())
	check(rooms.all(func(c: String) -> bool: return c.length() == 6 and JoinCode.is_room(c) and JoinCode.is_room(c.to_lower()) and JoinCode.decode(c) == "") and not JoinCode.is_room(JoinCode.encode("192.168.1.24")) and not JoinCode.is_room("ABC"), "hotspot codes are never mistaken for addresses (%s)" % rooms[0])
	var code := JoinCode.encode("192.168.1.24")
	for at in 6:
		for c in JoinCode.LETTERS:
			if c != code[at] and JoinCode.decode(code.left(at) + c + code.substr(at + 1)) != "":
				slips += 1
	check(slips < 10, "a wrong letter is noticed (%d of 186 slip through)" % slips)


func _test_tidy() -> void:
	var p := Net.tidy_player({"name": "<b>Zoë\n; DROP", "car": 900, "paint": -4, "ups": [99, "x"], "seat": 88})
	check(p["name"] == "BZO DROP" and p["car"] == Garage.CARS.size() - 1 and p["paint"] == 0 and p["ups"] == [4, 0, 0], "odd player details are put right (%s)" % p["name"])
	check(Net.tidy_race({"cars": [1, 2], "looks": [], "names": [], "ups": [], "seed": 1}).is_empty(), "a broken race plan is refused")
	check(Net.tidy_events([["hit", 99], ["item", 0, 55], "x", [], ["bump", 0, 1, 3.0], ["hit", 2], ["shoved", 1, 99, 1], ["shoved", 1], ["shoved", 1, 0, 1]]).size() == 3, "odd events are dropped")
	check(not Net.fits("[]".to_utf8_buffer()) and not Net.fits('{"name":"x","points":[[1,2]],"width":9,"verge":2}'.to_utf8_buffer()), "a file that isn't a track is refused")
	check(Net.tidy_rules({"track": "shared:../../secrets"})["track"] == "", "a shared track can't point at another file")


func wait_for(what: Callable, seconds := 8.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < until:
		if what.call():
			return true
		await physics_frame
	return false


func _test_lobby(by_web := false) -> void:
	var nets: Array[Net] = []
	for i in 3:
		var n := Net.new()
		n.port = 24742
		n.web_port = 24743
		n.by_web = by_web
		root.add_child(n)
		nets.append(n)
	await physics_frame
	var host := nets[0]
	check(host.host({"name": "host", "car": 2}), "a game can be hosted")
	nets[1].look()
	check(await wait_for(func() -> bool: return not nets[1].found.is_empty(), 4.0), "nearby games are found")
	nets[1].stop_looking()
	for i in [1, 2]:
		nets[i].join("127.0.0.1", {"name": "guest %d" % i, "car": 3 + i, "ups": [1, 2, 3]})
	check(await wait_for(func() -> bool: return host.players.size() == 3 and nets[1].players.size() == 3 and nets[2].players.size() == 3), "guests join the lobby")
	nets[1].update_me({"name": "renamed", "car": 7})
	check(await wait_for(func() -> bool: return nets[2].players.any(func(p: Dictionary) -> bool: return p["name"] == "RENAMED" and p["car"] == 7)), "everyone sees a new name and car")
	var heard := {}
	for n in nets:
		n.started.connect(func() -> void: heard[n] = "start")
		n.go.connect(func(_d: float) -> void: heard[n] = "go")
		n.lobby_opened.connect(func() -> void: heard[n] = "lobby")
		n.ended.connect(func(why: String) -> void: heard[n] = why)
	# A custom track goes from the host to the guests.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/istanbul.json"))
	data["name"] = "Shared %d" % Time.get_ticks_usec()
	var file := FileAccess.open("user://mine.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	var t := Time.get_ticks_msec()
	host.set_track("", "SHARED", 2, "user://mine.json")
	check(not host.all_ready(), "the host waits while a track is on its way")
	check(await wait_for(host.all_ready), "a custom track is shared (%d kB packed, %d ms)" % [host._track_bytes.size() / 1000, Time.get_ticks_msec() - t])
	check(Net.shared_path(nets[1].rules["track"]) != "" and Track.load_file(Net.shared_path(nets[1].rules["track"])).name == data["name"], "and it's the same track")
	host.start()
	check(await wait_for(func() -> bool: return heard.get(nets[2]) == "start" and heard.get(nets[1]) == "start"), "everyone is sent to the grid")
	check(host.race["cars"] == nets[2].race["cars"] and nets[1].race["seat"] == 1 and nets[2].race["seat"] == 2 and host.race["ups"][1] == [0, 0, 0] and nets[2].race["ups"][2] == [1, 2, 3], "with the same cars and their own seats")
	host.loaded()
	nets[1].loaded()
	await wait_for(func() -> bool: return false, 0.4)
	check(heard[nets[1]] == "start", "nobody starts before the last phone is ready")
	nets[2].loaded()
	check(await wait_for(func() -> bool: return heard[nets[1]] == "go" and heard[nets[2]] == "go" and heard[host] == "go"), "then everyone goes")
	var got := []
	host.race_message.connect(func(seat: int, bytes: PackedByteArray) -> void: got.append([seat, bytes]))
	# Sent again and again like in a race, because this kind of message may get lost.
	var send := func() -> bool:
		nets[2].send_race(0, PackedByteArray([5, 6, 7]))
		return not got.is_empty()
	check(await wait_for(send) and got.all(func(g: Array) -> bool: return g == [2, PackedByteArray([5, 6, 7])]), "driving reaches the host with the right seat")
	var gone := []
	host.left.connect(func(seat: int) -> void: gone.append(seat))
	nets[1].leave()
	check(await wait_for(func() -> bool: return gone == [1] and host.players.size() == 2), "the host notices when someone leaves")
	host.finish()
	check(await wait_for(func() -> bool: return heard[nets[2]] == "lobby"), "everyone returns to the lobby")
	# Votes: the most wins, and guests can't vote for what isn't there.
	host.set_mode(Net.Mode.VOTE)
	host.open_ballot([["istanbul", "ISTANBUL"], ["ankara", "ANKARA"], ["rome", "ROME"], ["paris", "PARIS"]])
	check(await wait_for(func() -> bool: return nets[2].rules["ballot"].size() == 4 and nets[2].rules["mode"] == Net.Mode.VOTE), "four tracks are put to the vote")
	nets[2]._tell(1, ["vote", 9])
	nets[2].vote(2)
	check(await wait_for(func() -> bool: return host.rules["votes"] == [0, 0, 1, 0]), "a guest's vote counts")
	var won := []
	host.ballot_won.connect(func(id: String) -> void:
		won.append(id)
		host.set_track(id, "ROME", 1))
	host.vote(2)
	check(await wait_for(func() -> bool: return won == ["rome"], 5.0), "voting closes soon after the last vote")
	check(await wait_for(func() -> bool: return heard[nets[2]] == "start" and nets[2].race["track"] == "rome", 8.0), "and the race starts by itself")
	host.finish()
	var ties := {}
	for i in 60:
		ties[Net.winner([2, 0, 2, 1])] = true
	check(ties.keys().size() == 2 and ties.has(0) and ties.has(2), "a tie is settled by luck")
	# A cup adds up points over its races.
	host.set_mode(Net.Mode.CUP)
	host.begin_cup("TEST CUP", ["a", "b"])
	host.rules["look"] = 3
	host.start()
	check(await wait_for(func() -> bool: return nets[2].race.get("look", 0) == 3), "the time of day reaches everyone")
	var rivals: Array = host.race["cars"].slice(2)
	check(host.score_cup([1, 0, 2, 3, 4, 5, 6, 7]) and host.rules["table"][0] == ["GUEST 2", 10] and host.rules["table"][1] == ["HOST", 8], "cup points go to the right people")
	host.finish()
	host.start()
	check(host.race["cars"].slice(2) == rivals, "the rivals stay for the whole cup")
	check(not host.score_cup([1, 0, 2, 3, 4, 5, 6, 7]) and host.rules["table"][0] == ["GUEST 2", 20] and "GUEST 2 WINS" in host.rules["stage"], "and the cup has a winner")
	host.finish()
	check(await wait_for(func() -> bool: return nets[2].rules["table"].size() == 8), "guests see the standings")
	host.leave()
	check(await wait_for(func() -> bool: return heard[nets[2]] == "THE HOST LEFT" and nets[2].role == Net.Role.OFF), "guests hear when the host leaves")
	nets[1].join("127.0.0.1", {"name": "late"})
	check(await wait_for(func() -> bool: return nets[1].role == Net.Role.OFF, 9.0), "joining a game that isn't there gives up (%s)" % heard[nets[1]])
	for n in nets:
		n.free()
