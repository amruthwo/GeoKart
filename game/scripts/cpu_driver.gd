class_name CpuDriver
extends AutoDriver
## A computer racer: picks a lane, avoids trouble, grabs items and uses them sensibly.

## Players know the middle two by the feel of the old EASY and NORMAL. Speed, how often it rethinks its lane, seconds before using an item, and how often it guards.
## "launch" is how often it gets a fast start, "wait_up" is how much racers ahead of the player ease off, "mercy" how much more just after the player
## is hit, and "chase" how much those behind push.
const LEVELS: Array[Dictionary] = [
	{"name": "EASY", "launch": 0.0, "pace": 0.86, "think": 0.4, "wait": 4.5, "guards": 0.25, "wait_up": 0.3, "mercy": 0.2, "chase": 0.0, "drifts": true},
	{"name": "NORMAL", "launch": 0.1, "pace": 0.94, "think": 0.3, "wait": 2.4, "guards": 0.5, "wait_up": 0.24, "mercy": 0.16, "chase": 0.03, "drifts": true},
	{"name": "HARD", "launch": 0.3, "pace": 1.0, "think": 0.2, "wait": 1.2, "guards": 0.8, "wait_up": 0.22, "mercy": 0.14, "chase": 0.05, "drifts": true},
	{"name": "EXPERT", "launch": 0.6, "pace": 1.08, "think": 0.12, "wait": 0.5, "guards": 1.0, "wait_up": 0.17, "mercy": 0.09, "chase": 0.05, "drifts": true},
]
static var banding := true   ## tests turn this off to compare raw speed
const LANES: Array[float] = [-4.8, -3.2, -1.6, 0.0, 1.6, 3.2, 4.8]

var race: Race
var level: Dictionary
var _rng := RandomNumberGenerator.new()
var _lane := 0.0
var _aim := 0.0
var _think := 0.0
var _hold := 0.0
var _guards := false
var _habit := 0.0   ## each racer prefers a slightly different line and speed
var _talent := 0.0
var _wedged := 0.0     ## how long it has been pushing against a wall without getting anywhere
var _backing := 0.0    ## seconds left of backing up
var _bumps := 0
var _ease := -1.0      ## how much it holds back on this track


func _init(source: Race, difficulty: int, seed: int) -> void:
	race = source
	level = LEVELS[difficulty]
	drifts = level["drifts"]
	_rng.seed = seed
	_habit = _rng.randf_range(-2.4, 2.4)
	_talent = _rng.randf_range(-0.025, 0.025)
	_think = _rng.randf() * 0.5


func drive(kart: KartSim, track: Track) -> KartInput:
	var dt := 1.0 / 60
	_think -= dt
	if _think <= 0.0:
		_think = level["think"]
		_lane = _best_lane(kart, track)
	_aim = move_toward(_aim, _lane, 5.0 * dt)
	if _ease < 0.0:
		_ease = _straight(track)
	kart.pace = float(level["pace"]) - _ease + _talent + rubber_band(race.gap_to_person(kart))
	if banding and race.mercy > 0.0 and kart.progress > race.karts[0].progress:
		kart.pace -= float(level["mercy"])

	var slip := 1.0 - minf(kart.hold_of(false) / 9.0, 1.0)   # 0 on a dry road
	var ahead := kart.hit.dist + 8.0 + kart.speed * 0.32
	var lane := _aim
	var spot := track.point_at(ahead) + track.right_at(ahead) * lane
	while not track.areas.is_empty() and absf(lane) > 0.3 and track.off_street(Vector2(spot.x, spot.z), spot.y) > -1.3:
		lane *= 0.7       # streets differ in width
		spot = track.point_at(ahead) + track.right_at(ahead) * lane
	var to := spot - kart.pos
	var error := wrapf(atan2(-to.x, -to.z) - soon(kart, 0.06 + 0.3 * slip), -PI, PI)
	var input := KartInput.new()
	input.steer = clampf(-error * 3.0, -1, 1)
	input.throttle = 1.0
	if race.time == 0.0 and _rng.randf() < float(level["launch"]):
		input.launch = _rng.randi_range(1, 2)
	# Ease off before tight corners, and earlier where the road is slippery.
	var bend := track.right_at(kart.hit.dist + 8.0).angle_to(track.right_at(kart.hit.dist + 40.0 + 14.0 * slip))
	if bend > 0.9 - 0.2 * slip and kart.speed > 25.0 - 5.0 * slip:
		input.throttle = 0.0
	if track.open and kart.finish_time > 0.0:
		input.throttle = 0.0
		input.brake = 0.5 if kart.speed > 1.0 else 0.0
		return input
	if absf(error) > 0.75 and kart.speed > 20.0:
		input.brake = 0.6
	if _stuck(kart, dt):
		# Like anyone would: back up, turning the nose the right way, and go again.
		input.throttle = 0.0
		input.brake = 1.0
		input.steer = clampf(error * 3.0, -1, 1)      # in reverse, the nose goes the other way
		_aim = 0.0
		return input
	if drifts:
		input.drift = wants_drift(kart, track, error)
	_use_item(kart, track, input, dt)
	return input


## Players get ahead by drifting. Where a road hardly bends, computer racers hold back a little instead.
static func _straight(track: Track) -> float:
	const EASE := 0.04
	var turned := 0.0
	var many := int(track.length / 10.0)
	for i in many:
		turned += absf(_bend(track, i * 10.0, i * 10.0 + 10.0))
	return EASE * (1.0 - smoothstep(120.0, 330.0, rad_to_deg(turned) / maxf(track.length, 1.0) * 1000.0))


## Whether it's time to back away from a wall. A notch in one can hold a kart that only ever drives forward.
func _stuck(kart: KartSim, dt: float) -> bool:
	if _backing > 0.0:
		_backing -= dt
		return true
	_wedged = _wedged + dt if absf(kart.speed) < 2.0 and kart.wall_hits > _bumps else maxf(_wedged - dt, 0.0)
	_bumps = kart.wall_hits
	if _wedged > 0.7:
		_wedged = 0.0
		_backing = 0.9
	return false


## Keeps races close. Nothing within 12 m, so passing still takes skill. Leaders ease off more and more
## the further ahead they get, while the push from behind stops growing at 130 m.
func rubber_band(gap: float) -> float:
	if not banding:
		return 0.0
	var share := clampf((absf(gap) - 12.0) / 118.0, 0.0, 1.0 if gap > 0.0 else 2.0)
	return share * (float(level["chase"]) if gap > 0.0 else -float(level["wait_up"]))


func _best_lane(kart: KartSim, track: Track) -> float:
	var best := 0.0
	var lowest := INF
	# Only what's just ahead matters, and long roads have hundreds of coins.
	var here := kart.hit.dist
	var coins := track.coming_up(race.pickups.coin_dists, here, 56.0) if kart.coins < KartSim.MAX_COINS else PackedInt32Array()
	var hazards := track.coming_up(race.pickups.hazard_dists, here, 51.0)
	var boxes := PackedInt32Array()
	if kart.has_room() and kart.item_wait <= 0.0:
		for i in race.boxes.size():
			var gap := race.ahead_of(here, race.boxes[i].x)
			if gap > 6.0 and gap < 55.0:
				boxes.append(i)
	for lane in LANES:
		var cost := absf(lane - _aim) * 0.35 + absf(lane - _habit) * 0.22
		for i in hazards:
			var spot := race.pickups.hazards[i]
			cost += _danger(kart, spot.x, spot.y, lane, 2.6)
		for trap in race.traps:
			if trap.speed <= 0.0:
				cost += _danger(kart, trap.dist, trap.lateral, lane, 2.4 if trap.kind == Race.Item.CONE else 3.2)
		for other in race.karts:
			var gap := other.progress - kart.progress
			if other != kart and gap > 0.0 and gap < 14.0 and other.speed < kart.speed + 1.0 and absf(other.hit.lateral - lane) < 1.9:
				# Nobody wants a cone in the face.
				cost += (5.0 if other.guard == Race.Item.CONE or other.guard == Race.Item.OIL else 2.5) * (1.0 - gap / 14.0)
		for i in boxes:
			if race.box_waits[i] <= 0.0:
				cost -= _lure(kart, race.boxes[i].x, race.boxes[i].y, lane, 3.0)
		for i in coins:
			if race.pickups.waits[i] <= 0.0:
				cost -= _lure(kart, race.pickups.coins[i].x, race.pickups.coins[i].y, lane, 0.5)
		for pad in track.pads:
			cost -= _lure(kart, pad, 0.0, lane, 2.0)
		for jump in track.jumps:
			cost -= _lure(kart, jump, 0.0, lane, 1.0)
		if cost < lowest:
			lowest = cost
			best = lane
	return best


func _danger(kart: KartSim, dist: float, lateral: float, lane: float, width: float) -> float:
	var gap := race.ahead_of(kart.hit.dist, dist)
	return 12.0 if gap > 0.0 and gap < 50.0 and absf(lateral - lane) < width else 0.0


func _lure(kart: KartSim, dist: float, lateral: float, lane: float, worth: float) -> float:
	var gap := race.ahead_of(kart.hit.dist, dist)
	return worth if gap > 6.0 and gap < 55.0 and absf(lateral - lane) < 1.5 else 0.0


func _use_item(kart: KartSim, track: Track, input: KartInput, dt: float) -> void:
	# Boosts, honks and hooks can be used while something else is raised.
	var kind := kart.guard if kart.guard != 0 and (kart.item == 0 or Race.GUARDS.has(kart.item)) else kart.item
	if kind == Race.Item.NONE:
		_hold = float(level["wait"]) * _rng.randf_range(0.6, 1.6)
		_guards = _rng.randf() < float(level["guards"])
		return
	_hold -= dt
	var front := INF
	var rear := INF
	for other in race.karts:
		var gap := other.progress - kart.progress
		if other != kart and gap >= 0.0:
			front = minf(front, gap)
		elif other != kart:
			rear = minf(rear, -gap)
	var close := minf(front, rear)
	var player := race.karts[0]
	# After holding something for a while, use it anyway.
	var fire := _hold < -9.0
	match kind:
		Race.Item.CONE, Race.Item.OIL:
			if front > 10.0 and front < 40.0:
				fire = true
			elif rear < 22.0 or fire:
				# Guarding racers keep it on their tail for longer before dropping it.
				fire = not _guards or _hold < -4.0
				input.aim = -1
			for other in race.karts:
				var left := race.hook_left(other, kart)
				# Some notice a hook in time, and drop it at the last moment to cut the cable.
				if left < INF and hash(Vector3i(other.id, kart.id, kart.lap)) % 100 < float(level["guards"]) * 40.0:
					fire = left < Race.CUT_WINDOW * 0.7
					input.aim = -1
					_hold = minf(_hold, 0.0)
		Race.Item.BUBBLE:
			fire = fire or (kart.guard != 0 and close < Race.BURST_REACH * 0.6 and kart.guard_time > 1.0)
			for chaser in race.chasers:
				var gap := race.drone_gap(chaser, kart)
				if gap < INF:
					# Save it for the drone. Better racers get the timing right more often.
					fire = kart.guard != 0 and gap < Race.BURST_WINDOW * 0.7 and hash(Vector2i(chaser.id, kart.id)) % 100 < float(level["guards"]) * 60.0
					if fire:
						_hold = 0.0
		Race.Item.FUEL:
			var bend := track.right_at(kart.hit.dist + 5.0).angle_to(track.right_at(kart.hit.dist + 60.0))
			fire = fire or (bend < 0.35 and kart.boost_time <= 0.0)
		Race.Item.HONK:
			fire = fire or close < Race.HONK_REACH * 0.75
		Race.Item.HOOK:
			# Rarely worth it on someone right in front, and not on a player who was just hit.
			var target := race.hook_candidate(kart) if kart.rank > 1 else race.yank_candidate(kart, 60.0)
			fire = target >= 0 and not (race.helped and target == 0 and player.shield_time > 0.0)
		Race.Item.RED:
			fire = fire or (kart.rank > 2 and not (race.helped and race.mercy > 0.0))
		Race.Item.RC:
			# One at a time on anybody, and none on a player who was just hit.
			var target := race.rc_target(kart, kart.rank == 1)
			fire = target >= 0 and not race.chasers.any(func(c: Race.Chaser) -> bool: return c.target == target)
			if race.helped and target == 0 and (absf(player.progress - kart.progress) > 130.0 or race.spare > 0.0 or race.mercy > 0.0 or player.shield_time > 0.0):
				fire = false
		Race.Item.DRONE:
			fire = kart.rank > 1 and not (race.helped and race.order[0] == 0 and race.mercy > 0.0)
	# Show an item for a moment before using it on the player, so there's time to block.
	var gap_to_player := player.progress - kart.progress
	if race.helped and fire and gap_to_player > 0.0 and gap_to_player < Race.HOOK_REACH and kind in [Race.Item.CONE, Race.Item.OIL] and input.aim >= 0:
		if kart.guard == 0:
			input.raise = _hold <= 0.0
			return
		if kart.guard_time < Race.WIND_UP or player.shield_time > 0.0:
			return
	if not Race.GUARDS.has(kind):
		if _hold <= 0.0 and fire:
			input.raise = true
			_hold = 0.8 if kart.item_count > 1 else float(level["wait"]) * _rng.randf_range(0.6, 1.6)
		return
	if _hold <= 0.0 and fire:
		input.raise = kart.guard == 0
		input.fire = true
		_hold = 0.6 if kart.item_count + kart.guard_count > 1 else float(level["wait"]) * _rng.randf_range(0.6, 1.6)
	elif _guards and kart.guard == 0:
		input.raise = close < 14.0 if kind == Race.Item.BUBBLE else rear < 45.0
