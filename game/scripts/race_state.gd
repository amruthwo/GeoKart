class_name RaceState
extends RefCounted
## Packs everything that decides what happens next in a race into a list of numbers, and puts it back.
## The host sends these so that guests can correct their own copy.

const FLOATS: Array[StringName] = [&"yaw", &"travel", &"speed", &"vertical", &"steer", &"drift_time", &"boost_time", &"stunt_time", &"hit_time", &"shield_time", &"pace", &"item_wait", &"guard_time", &"slick_time", &"red_time", &"hook_time", &"draft_time", &"pass_time", &"finish_time", &"lap_time", &"last_lap", &"progress", &"_ground", &"_tilt", &"_air", &"_pad_window", &"_press_window"]
const INTS: Array[StringName] = [&"drift_dir", &"wall_hits", &"stunt_kind", &"stunt_dir", &"coins", &"collected", &"hits", &"item", &"item_count", &"next_item", &"next_count", &"guard", &"guard_count", &"guard_breaks", &"guard_broke", &"hook_target", &"rank", &"stunts", &"lap"]
const BOOLS: Array[StringName] = [&"grounded", &"on_grass", &"on_dirt", &"braking", &"hook_robbed", &"drafting", &"_drift_held", &"_hopping", &"_stunt_pending"]
const TRAP: Array[StringName] = [&"id", &"kind", &"owner", &"dist", &"lateral", &"height", &"speed", &"age", &"life"]
const CHASER: Array[StringName] = [&"id", &"kind", &"owner", &"target", &"locked", &"back", &"progress", &"lateral", &"height", &"dist", &"age"]
const MOST := 400   ## more traps or chasers than this can't be real


static func write(race: Race) -> PackedFloat32Array:
	var out := PackedFloat32Array([race.time, race.red_rest, race.drone_rest, race._next_trap, race._next_chaser])
	for kart in race.karts:
		for at: Vector3 in [kart.pos, kart.shove]:
			out.append_array([at.x, at.y, at.z])
		out.append(kart.hit.index)
		for key in FLOATS:
			out.append(kart.get(key))
		for key in INTS:
			out.append(kart.get(key))
		var flags := 0
		for i in BOOLS.size():
			flags |= int(kart.get(BOOLS[i])) << i
		out.append(flags)
	# Most coins and boxes are in place, so only the missing ones are listed.
	for waits: PackedFloat32Array in [race.box_waits, race.pickups.waits]:
		var gone := PackedFloat32Array()
		for i in waits.size():
			if waits[i] > 0.0:
				gone.append(i)
				gone.append(waits[i])
		out.append(gone.size() / 2)
		out.append_array(gone)
	out.append(race.traps.size())
	for trap in race.traps:
		for key in TRAP:
			out.append(trap.get(key))
	out.append(race.chasers.size())
	for chaser in race.chasers:
		for key in CHASER:
			out.append(float(chaser.get(key)))
	return out


## False, with the race untouched, when the numbers don't fit this race.
static func read(race: Race, from: PackedFloat32Array) -> bool:
	if not _fits(race, from):
		return false
	var at := 5
	race.time = from[0]
	race.red_rest = from[1]
	race.drone_rest = from[2]
	race._next_trap = int(from[3])
	race._next_chaser = int(from[4])
	for kart in race.karts:
		kart.pos = Vector3(from[at], from[at + 1], from[at + 2])
		kart.shove = Vector3(from[at + 3], from[at + 4], from[at + 5])
		kart.hit = race.track.locate(kart.pos, clampi(int(from[at + 6]), 0, race.track.size() - 1))
		at += 7
		for key in FLOATS:
			kart.set(key, from[at])
			at += 1
		for key in INTS:
			kart.set(key, int(from[at]))
			at += 1
		kart.item = clampi(kart.item, 0, Race.Item.size() - 1)
		kart.next_item = clampi(kart.next_item, 0, Race.Item.size() - 1)
		if not Race.GUARDS.has(kart.guard):
			kart.guard = 0
		kart.hook_target = clampi(kart.hook_target, -1, race.karts.size() - 1)
		kart.rank = clampi(kart.rank, 1, race.karts.size())
		var flags := int(from[at])
		at += 1
		for i in BOOLS.size():
			kart.set(BOOLS[i], bool(flags >> i & 1))
		race._hits[kart.id] = kart.hits
		race._breaks[kart.id] = kart.guard_breaks
	for waits: PackedFloat32Array in [race.box_waits, race.pickups.waits]:
		waits.fill(0.0)
		for i in int(from[at]):
			waits[clampi(int(from[at + 1 + i * 2]), 0, waits.size() - 1)] = from[at + 2 + i * 2]
		at += 1 + int(from[at]) * 2
	race.traps.clear()
	at += 1
	for i in int(from[at - 1]):
		var trap := Race.Trap.new()
		for key in TRAP:
			trap.set(key, int(from[at]) if key in [&"id", &"kind", &"owner"] else from[at])
			at += 1
		trap.kind = clampi(trap.kind, 1, Race.Item.size() - 1) as Race.Item
		race.traps.append(trap)
	race.chasers.clear()
	at += 1
	for i in int(from[at - 1]):
		var chaser := Race.Chaser.new()
		for key in CHASER:
			chaser.set(key, from[at] > 0.0 if key == &"locked" else int(from[at]) if key in [&"id", &"kind", &"owner", &"target", &"back"] else from[at])
			at += 1
		chaser.kind = clampi(chaser.kind, 1, Race.Item.size() - 1) as Race.Item
		chaser.target = clampi(chaser.target, -1, race.karts.size() - 1)
		race.chasers.append(chaser)
	race._rank()
	return true


## Checks that every list is as long as it claims, so a damaged message can't cause trouble.
static func _fits(race: Race, from: PackedFloat32Array) -> bool:
	for value in from:
		if not is_finite(value):
			return false
	var at := 5 + race.karts.size() * (8 + FLOATS.size() + INTS.size())
	for group: Array in [[race.box_waits.size(), 2], [race.pickups.waits.size(), 2], [MOST, TRAP.size()], [MOST, CHASER.size()]]:
		if at >= from.size() or from[at] < 0.0 or from[at] > group[0]:
			return false
		at += 1 + int(from[at]) * int(group[1])
	return at == from.size()
