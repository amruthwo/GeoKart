class_name CpuDriver
extends AutoDriver
## A computer racer: picks a lane, avoids trouble, grabs items and uses them sensibly.

## Speed, how often it rethinks its lane, seconds before using an item, how often it guards, and
## catch-up strength.
const LEVELS: Array[Dictionary] = [
	{"name": "EASY", "pace": 0.86, "think": 0.55, "wait": 3.6, "guards": 0.3, "catch_up": 0.10, "drifts": false},
	{"name": "NORMAL", "pace": 0.95, "think": 0.3, "wait": 2.0, "guards": 0.7, "catch_up": 0.06, "drifts": true},
	{"name": "HARD", "pace": 1.02, "think": 0.18, "wait": 0.9, "guards": 1.0, "catch_up": 0.03, "drifts": true},
]
const LANES: Array[float] = [-4.8, -3.2, -1.6, 0.0, 1.6, 3.2, 4.8]

var race: Race
var level: Dictionary
var _rng := RandomNumberGenerator.new()
var _lane := 0.0
var _aim := 0.0
var _think := 0.0
var _hold := 0.0
var _guards := false
var _back := false
var _habit := 0.0   ## each racer prefers a slightly different line and speed
var _talent := 0.0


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
	# Gentle catch-up keeps the pack around the player without obvious cheating.
	var gap := race.karts[0].progress - kart.progress
	var pace: float = level["pace"]
	kart.pace = pace + _talent + float(level["catch_up"]) * clampf(gap / 120.0, -1.0, 1.0)

	var ahead := kart.hit.dist + 8.0 + kart.speed * 0.32
	var to := track.point_at(ahead) + track.right_at(ahead) * _aim - kart.pos
	var error := wrapf(atan2(-to.x, -to.z) - kart.travel, -PI, PI)
	var input := KartInput.new()
	input.steer = clampf(-error * 3.0, -1, 1)
	input.throttle = 1.0
	# Ease off before tight corners.
	var bend := track.right_at(kart.hit.dist + 8.0).angle_to(track.right_at(kart.hit.dist + 40.0))
	if bend > 0.9 and kart.speed > 25.0:
		input.throttle = 0.0
	if absf(error) > 0.75 and kart.speed > 20.0:
		input.brake = 0.6
	if drifts:
		input.drift = wants_drift(kart, track, error)
	_use_item(kart, track, input, dt)
	return input


func _best_lane(kart: KartSim, track: Track) -> float:
	var best := 0.0
	var lowest := INF
	for lane in LANES:
		var cost := absf(lane - _aim) * 0.35 + absf(lane - _habit) * 0.22
		for spot in race.pickups.hazards:
			cost += _danger(kart, spot.x, spot.y, lane, 2.6)
		for trap in race.traps:
			if trap.speed <= 0.0:
				cost += _danger(kart, trap.dist, trap.lateral, lane, 2.4 if trap.kind == Race.Item.CONE else 3.2)
		for other in race.karts:
			var gap := other.progress - kart.progress
			if other != kart and gap > 0.0 and gap < 14.0 and other.speed < kart.speed + 1.0 and absf(other.hit.lateral - lane) < 1.9:
				cost += 2.5 * (1.0 - gap / 14.0)
		if kart.item == Race.Item.NONE and kart.item_wait <= 0.0:
			for i in race.boxes.size():
				if race.box_waits[i] <= 0.0:
					cost -= _lure(kart, race.boxes[i].x, race.boxes[i].y, lane, 3.0)
		if kart.coins < KartSim.MAX_COINS:
			for i in race.pickups.coins.size():
				if race.pickups.waits[i] <= 0.0:
					cost -= _lure(kart, race.pickups.coins[i].x, race.pickups.coins[i].y, lane, 0.5)
		for pad in track.pads:
			cost -= _lure(kart, pad, 0.0, lane, 2.0)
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


## CPUs press the same button players do: one tap raises an item, another fires it.
func _use_item(kart: KartSim, track: Track, input: KartInput, dt: float) -> void:
	input.item_back = _back
	if kart.item == Race.Item.NONE:
		_hold = float(level["wait"]) * _rng.randf_range(0.6, 1.6)
		_guards = _rng.randf() < float(level["guards"])
		return
	_hold -= dt
	if kart.item_held:
		return   # Let go this tick.
	var front := INF
	var rear := INF
	for other in race.karts:
		var gap := other.progress - kart.progress
		if other != kart and gap >= 0.0:
			front = minf(front, gap)
		elif other != kart:
			rear = minf(rear, -gap)
	var close := minf(front, rear)
	# After holding something for a while, use it anyway.
	var fire := _hold < -9.0
	_back = false
	match kart.item:
		Race.Item.CONE, Race.Item.OIL:
			if front > 10.0 and front < 40.0:
				fire = true
			elif rear < 22.0 or fire:
				# Guarding racers keep it on their tail for longer before dropping it.
				fire = not _guards or _hold < -4.0
				_back = true
		Race.Item.BUBBLE:
			fire = fire or (kart.guard != 0 and close < Race.BURST_REACH * 0.6 and kart.guard_time > 1.0)
		Race.Item.FUEL:
			var bend := track.right_at(kart.hit.dist + 5.0).angle_to(track.right_at(kart.hit.dist + 60.0))
			fire = fire or (bend < 0.35 and kart.boost_time <= 0.0)
		Race.Item.HONK:
			fire = fire or close < Race.HONK_REACH * 0.75
		Race.Item.HOOK:
			fire = race.hook_candidate(kart) >= 0
	input.item_back = _back
	if _hold <= 0.0 and fire:
		input.item = true
		if kart.item_count > 1 and kart.guard != 0:
			_hold = 0.6
	elif _guards and kart.guard == 0:
		var all_round: bool = kart.item == Race.Item.BUBBLE or kart.item == Race.Item.HONK
		input.item = close < 14.0 if all_round else rear < 45.0
