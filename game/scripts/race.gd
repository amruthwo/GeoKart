class_name Race
extends RefCounted
## Runs every kart, item and bump on a fixed tick. Feed it one KartInput per kart and it does the
## rest, so CPU racers, local players and network players all go through the same door.

enum Item { NONE, CONE, OIL, BUBBLE, FUEL, HONK, HOOK, RED, DRONE, RC }

const ITEM_NAMES: Array[String] = ["", "TRAFFIC CONE", "OIL CHANGE", "BUBBLE WRAP", "PREMIUM FUEL", "ROAD RAGE", "TOW HOOK", "RED LIGHT", "REPO DRONE", "R/C CAR"]
## These can be raised first. Raised, one blocks a hit: [from the front, from behind, seconds it lasts].
## Bubble wrap covers every side but bursts when its time runs out. Whoever drives into a raised item gets
## it too. Everything else works the moment it's pressed.
const GUARDS := {
	Item.CONE: [false, true, INF],
	Item.OIL: [false, true, INF],
	Item.BUBBLE: [true, true, 8.0],
}
const BURST_REACH := 9.0
## Chance of each item by position, in the order of Item: the leader defends, the middle of the pack fights
## at close quarters, and the back catches up. Everyone else is in between.
const ODDS_FIRST: Array[float] = [0, 3.5, 3.5, 3.5, 0.5, 1.0, 0.7, 0.0, 0.0, 0.7]
const ODDS_MIDDLE: Array[float] = [0, 1.8, 1.5, 2.0, 1.6, 3.0, 1.5, 0.7, 0.3, 2.4]
const ODDS_LAST: Array[float] = [0, 0.6, 0.2, 0.8, 4.5, 1.2, 3.2, 1.6, 0.9, 1.6]
## No use to a leader, who has nobody in front.
const NEEDS_SOMEONE_AHEAD: Array[Item] = [Item.RED, Item.DRONE]
const BOX_REACH := 1.7
const BOX_RESPAWN := 2.5
const BOX_AHEAD := 60.0    ## a lone player this close to an empty box gets it back at once
const SHUFFLE_TIME := 1.1
const HONK_REACH := 17.0
const HOOK_REACH := 110.0
const HOOK_TIME := 4.0
const HOOK_PAST := 4.5     ## the cable lets go this far in front of whoever it grabbed
const HOOK_ASIDE := 2.6
const CUT_WINDOW := 0.5    ## a cone or oil dropped behind this many seconds before a hook arrives cuts its cable
const CUT_SPEED := 20.0    ## a kart whose cable is cut is slowed to its target's speed, but not below this
const YANK_REACH := 110.0   ## how far back a hook thrown behind can grab
const YANK_SLOW := 0.3      ## how much speed whoever it grabs keeps
const RED_TIME := 2.6
const RED_TIME_HELPED := 1.9
const RED_REST := 14.0     ## seconds before boxes offer another
const DRONE_REST := 50.0   ## the leader gets at least this long between drones
const SPARE_TIME := 20.0
const RC_LIFE := 60.0       ## it goes any distance, so this only catches one that is somehow lost
const RC_LOCK := 40.0
const RC_LOCK_BACK := 75.0  ## coming the other way it closes in much faster, so the warning starts sooner
const DRONE_LOCK := 48.0   ## it picks its target for good this close, and the target is warned
const DRONE_LIFE := 60.0   ## to find somebody. Once it has, only bubble wrap or the finish line stops it
const BURST_WINDOW := 9.5  ## bursting bubble wrap with a drone this close is the only way to stop it: about half a second
const WIND_UP := 0.9       ## how long CPUs show an item before throwing it at the player
const TRAP_LIFE := 24.0
const MERCY_TIME := 13.0
const LOB_TIME := 0.85
const BOUNCE := 0.45       ## how springy bumps are
const KART_RADIUS := 0.98
# Slipstream: stay close behind another kart for a moment to earn a boost.
const DRAFT_NEAR := 2.5
const DRAFT_FAR := 17.0
const DRAFT_WIDE := 1.9
const DRAFT_TIME := 1.7
const DRAFT_TIME_HELPED := 1.0
const DRAFT_BOOST := 0.9
# Double-tapping drift on each count of the countdown earns a fast start: seconds of boost for one, two or all three.
const LAUNCHES: Array[float] = [0.4, 0.8, 1.5]
const LAUNCH_WINDOW := 1.0   ## late news from a guest still counts


class Trap:
	var id := 0
	var kind := Item.CONE
	var owner := 0
	var dist := 0.0
	var lateral := 0.0
	var height := 0.0
	var speed := 0.0   ## while flying forward
	var age := 0.0
	var life := TRAP_LIFE


## Something on its way along the road to hit someone: a drone after first place, or an R/C car after
## the racer one place ahead, or one place behind when it's sent backward.
class Chaser:
	var id := 0
	var kind := Item.DRONE
	var owner := 0
	var target := -1
	var locked := false
	var back := 0      ## 1 when it drives the wrong way, toward someone behind
	var progress := 0.0
	var lateral := 0.0
	var height := 0.0
	var dist := 0.0
	var age := 0.0


var track: Track
var karts: Array[KartSim] = []
var pickups: Pickups
var laps := 3
var time := 0.0
var boxes := PackedVector3Array()   ## x: distance, y: sideways offset, z: height
var box_waits := PackedFloat32Array()
var traps: Array[Trap] = []
var order: Array[int] = []          ## kart ids, first place first
var events: Array[Array] = []       ## things that just happened, for sounds and effects
var chasers: Array[Chaser] = []
var red_rest := 8.0           ## no red lights or drones in the opening seconds
var drone_rest := 20.0
var spare := 0.0      ## CPUs send no more R/C cars after a lone player until this runs out
var mercy := 0.0      ## counts down after a lone player is hit, while rivals ahead ease off
var helped := false   ## a lone player against CPUs gets the benefit of the doubt
var me := 0           ## the kart driven on this device, for the camera, sounds and warnings
var humans := 1       ## karts 0 to this are people
var follows := false  ## a guest's copy of the race: the host decides what boxes hold
var _rng := RandomNumberGenerator.new()
var _next_trap := 0
var _next_chaser := 0
var _breaks := PackedInt32Array()
var _hits := PackedInt32Array()


## "upgrades" is the first kart's, or with several people, one list for each of them. "lined" is who starts
## where, first to last, for races that follow another.
func _init(source: Track, cars: Array[int], lap_count: int, seed: int, upgrades := [], people := 1, lined := []) -> void:
	track = source
	laps = lap_count
	_rng.seed = seed
	pickups = Pickups.new(track)
	humans = people
	var grid := _lots(people)
	for i in cars.size():
		var kart := KartSim.new()
		kart.id = i
		Garage.tune(kart, cars[i], (upgrades if people == 1 else upgrades[i]) if i < people else [])
		# The player lines up near the back, with a few karts to chase and a couple behind.
		var slot := i
		if people > 1:
			slot = cars.size() - people + grid[i] if i < people else i - people
		elif cars.size() > 1:
			slot = mini(5, cars.size() - 1) if i == 0 else (i - 1 if i - 1 < 5 else i)
		if lined.size() == cars.size():
			slot = lined.find(i)
		var back := 9.0 + slot * 4.4
		kart.place(track, track.grid_at(back), 2.7 if slot % 2 else -2.7)
		kart.progress = -back
		karts.append(kart)
		order.append(i)
	_breaks.resize(cars.size())
	_hits.resize(cars.size())
	if cars.size() > 1:
		_place_boxes()
	_rank()


## With several people, CPU racers line up in front and people draw lots for the rest of the grid.
func _lots(people: int) -> Array[int]:
	var lots: Array[int] = []
	for i in people:
		lots.append(i)
	if people > 1:
		for i in range(people - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var held := lots[i]
			lots[i] = lots[j]
			lots[j] = held
	return lots


## Meters from a kart to the nearest person, who CPU racers try to stay close to. Positive is ahead.
func gap_to_person(kart: KartSim) -> float:
	var gap := karts[0].progress - kart.progress
	for i in range(1, humans):
		var other := karts[i].progress - kart.progress
		if absf(other) < absf(gap):
			gap = other
	return gap


func _place_boxes() -> void:
	var rows := maxi(int(track.lap_length / 380.0), 2)
	for r in rows:
		# Keep rows clear of coins and hazards by sliding forward until there's a gap.
		var at := track.start + (r + 0.45) * track.lap_length / rows
		for attempt in 30:
			if _clear(at):
				break
			at += 4.0
		for k in 4:
			boxes.append(Vector3(at, (k - 1.5) * 3.2, 1.0))
	box_waits.resize(boxes.size())


func _clear(at: float) -> bool:
	for jump in track.jumps:
		var gap := ahead_of(at, jump)
		if gap < 14.0 and gap > -45.0:
			return false
	for list: PackedVector3Array in [pickups.coins, pickups.hazards]:
		for spot in list:
			if absf(ahead_of(at, spot.x)) < 14.0:
				return false
	return true


func ahead_of(from: float, to: float) -> float:
	return track.ahead(from, to)


func step(inputs: Array[KartInput], dt: float) -> void:
	events.clear()
	time += dt
	mercy = maxf(mercy - dt, 0.0)
	spare = maxf(spare - dt, 0.0)
	red_rest = maxf(red_rest - dt, 0.0)
	drone_rest = maxf(drone_rest - dt, 0.0)
	pickups.tick(dt)
	for i in box_waits.size():
		box_waits[i] = maxf(box_waits[i] - dt, 0.0)
		if helped and box_waits[i] > 0.3:
			var gap := ahead_of(karts[0].hit.dist, boxes[i].x)
			if gap > 0.0 and gap < BOX_AHEAD:
				box_waits[i] = 0.3
	for i in karts.size():
		var kart := karts[i]
		if inputs[i].launch > 0 and time < LAUNCH_WINDOW:
			kart.boost_time = maxf(kart.boost_time, LAUNCHES[mini(inputs[i].launch, 3) - 1])
		_update_hook(kart, dt)
		kart.step(inputs[i], track, dt)
		pickups.touch(kart)
		_touch_boxes(kart)
		_update_item(kart, inputs[i], dt)
		if kart.finish_time == 0.0 and kart.lap >= laps:
			kart.finish_time = time
			events.append(["finish", i])
	_bump_karts()
	_update_drafts(dt)
	_update_traps(dt)
	_update_chasers(dt)
	for kart in karts:
		if kart.hits > _hits[kart.id]:
			events.append(["hit", kart.id])
			if helped and kart.id == 0:
				mercy = MERCY_TIME
		_hits[kart.id] = kart.hits
		if kart.guard_breaks > _breaks[kart.id]:
			_breaks[kart.id] = kart.guard_breaks
			events.append(["block", kart.id, kart.guard_broke])
			# These two hit back when something runs into them.
			if kart.guard_broke == Item.OIL:
				_drop(kart, Item.OIL, -3.4)
	_rank()


func _rank() -> void:
	order.sort_custom(func(a: int, b: int) -> bool:
		var x := karts[a]
		var y := karts[b]
		if x.finish_time > 0.0 or y.finish_time > 0.0:
			return x.finish_time > 0.0 and (y.finish_time == 0.0 or x.finish_time < y.finish_time)
		return x.progress > y.progress)
	for i in order.size():
		karts[order[i]].rank = i + 1


# --- Items

func _touch_boxes(kart: KartSim) -> void:
	for i in boxes.size():
		var gap := absf(kart.hit.dist - boxes[i].x)
		if gap > BOX_REACH and gap < track.length - BOX_REACH:
			continue
		if box_waits[i] <= 0.0 and absf(ahead_of(kart.hit.dist, boxes[i].x)) < BOX_REACH and absf(kart.hit.lateral - boxes[i].y) < BOX_REACH and kart.pos.y - kart.hit.height < 2.2:
			box_waits[i] = BOX_RESPAWN
			events.append(["box", kart.id])
			if kart.has_room() and kart.item_wait <= 0.0:
				kart.item_wait = SHUFFLE_TIME


## Red lights and drones need a rest in between.
func roll_item(rank: int, leading := false) -> Item:
	var back := float(rank - 1) / maxf(karts.size() - 1, 1)
	var odds: Array[float] = []
	var total := 0.0
	for i in ODDS_FIRST.size():
		var share := lerpf(ODDS_FIRST[i], ODDS_MIDDLE[i], back * 2.0) if back < 0.5 else lerpf(ODDS_MIDDLE[i], ODDS_LAST[i], back * 2.0 - 1.0)
		if (leading and i in NEEDS_SOMEONE_AHEAD) or (i == Item.RED and red_rest > 0.0) or (i == Item.DRONE and drone_rest > 0.0):
			share = 0.0
		odds.append(share)
		total += share
	var pick := _rng.randf() * total
	for i in odds.size():
		pick -= odds[i]
		if pick < 0.0 and i > 0:
			return i as Item
	return Item.FUEL


func _update_item(kart: KartSim, input: KartInput, dt: float) -> void:
	if kart.item_wait > 0.0:
		kart.item_wait -= dt
		if kart.item_wait <= 0.0 and follows:
			kart.item_wait = 0.001
		elif kart.item_wait <= 0.0:
			# A little luck for a player who isn't winning: items as if one place further back.
			var lucky := helped and kart.id == 0 and kart.rank > 1
			give(kart, roll_item(mini(kart.rank + 1, karts.size()) if lucky else kart.rank, kart.rank == 1))
	if input.raise and kart.item != Item.NONE and kart.hit_time <= 0.0:
		if not GUARDS.has(kart.item):
			_use(kart, input.aim < 0)
			return
		if kart.guard == Item.NONE:
			kart.guard = kart.item
			kart.guard_count = kart.item_count
			kart.guard_time = 0.0
			kart.drop_item()
			events.append(["guard", kart.id, kart.guard])
	if kart.guard == Item.NONE:
		return
	kart.guard_time += dt
	if kart.hit_time <= 0.0 and (input.fire or kart.guard_time > float(GUARDS[kart.guard][2])):
		_fire(kart, input.aim < 0, input.fire)


func give(kart: KartSim, item: Item) -> void:
	if item == Item.RED:
		red_rest = RED_REST
	elif item == Item.DRONE:
		drone_rest = DRONE_REST
	# The back half of the field gets three small boosts instead of one.
	kart.hold(item, 3 if item == Item.FUEL and kart.rank * 2 > karts.size() else 1)
	events.append(["item", kart.id, item])


## Items that can't be raised.
func _use(kart: KartSim, backward := false) -> void:
	var item := kart.item as Item
	match item:
		Item.FUEL:
			kart.boost_time = maxf(kart.boost_time, 1.0 if kart.rank * 2 > karts.size() else 1.5)
		Item.HONK:
			_honk(kart)
		Item.HOOK:
			var target := hook_candidate(kart)
			var behind := yank_candidate(kart)
			if target >= 0 and not backward:
				kart.hook_target = target
				kart.hook_time = HOOK_TIME
			elif behind >= 0 and (backward or kart.rank == 1):
				_yank(kart, karts[behind])
			elif target >= 0:
				# Aimed behind at nobody, but there's someone ahead to use it on.
				events.append(["miss", kart.id])
				return
			else:
				_trade_in(kart)
		Item.RED:
			_red_light(kart)
		Item.DRONE:
			drone_rest = DRONE_REST
			if _leader_ahead_of(kart.id, kart.progress) < 0:
				# Nobody to chase, so it gives its owner a lift instead.
				kart.boost_time = maxf(kart.boost_time, 1.0)
			else:
				_launch(kart, item, -1)
		Item.RC:
			var back := backward or kart.rank == 1
			var target := rc_target(kart, back)
			if target >= 0:
				_launch(kart, item, target, back)
				if target == 0:
					spare = SPARE_TIME
			else:
				_trade_in(kart)
	events.append(["use", kart.id, item])
	kart.spend_item()


## Meters between a drone and the kart it has locked on to, or INF when it isn't after this one.
func drone_gap(chaser: Chaser, kart: KartSim) -> float:
	return kart.progress - chaser.progress if chaser.kind == Item.DRONE and chaser.locked and chaser.target == kart.id else INF


func _fire(kart: KartSim, backward: bool, on_purpose := true) -> void:
	var item := kart.guard as Item
	if item == Item.BUBBLE:
		kart.boost_time = maxf(kart.boost_time, 0.8)
		_shove_nearby(kart, BURST_REACH, 13.0, 0.6, 0)
		if on_purpose:
			for i in range(chasers.size() - 1, -1, -1):
				if drone_gap(chasers[i], kart) < BURST_WINDOW:
					chasers.remove_at(i)
					events.append(["downed", kart.id])
	else:
		var trap := _drop(kart, item, -3.4)
		if backward:
			_cut_hooks(kart)
		else:
			trap.dist = track.on_road(kart.hit.dist + 2.0)
			trap.speed = maxf(kart.speed, 12.0) + 24.0
	events.append(["use", kart.id, item])
	kart.spend_guard()


func _drop(kart: KartSim, kind: Item, offset: float) -> Trap:
	var trap := Trap.new()
	trap.id = _next_trap
	_next_trap += 1
	trap.kind = kind
	trap.owner = kart.id
	trap.dist = track.on_road(kart.hit.dist + offset)
	trap.lateral = clampf(kart.hit.lateral, -track.half_width, track.half_width)
	traps.append(trap)
	return trap


func _honk(kart: KartSim) -> void:
	_shove_nearby(kart, HONK_REACH, 17.0, 0.4, 1)
	for i in range(chasers.size() - 1, -1, -1):
		if chasers[i].kind != Item.DRONE and chasers[i].owner != kart.id and absf(chasers[i].progress - kart.progress) < HONK_REACH:
			chasers.remove_at(i)
			events.append(["downed", kart.id])



## Everyone else is held to about half speed for a moment. Bubble wrap blocks it, and a boost runs it.
func _red_light(kart: KartSim) -> void:
	for other in karts:
		if other == kart or other.finish_time > 0.0 or other.safe() or other.blocked():
			continue
		other.red_time = RED_TIME_HELPED if helped and other.id == 0 else RED_TIME
		other.boost_time = 0.0


## The front racer still on the road beyond this point, or -1.
func _leader_ahead_of(owner: int, progress: float) -> int:
	for id in order:
		if id != owner and karts[id].finish_time == 0.0 and karts[id].progress > progress:
			return id
	return -1


## With nobody in range, a hook or R/C car is a small boost. Whoever is far behind would otherwise be stuck with
## it for the rest of the race, with no way to use another item.
func _trade_in(kart: KartSim) -> void:
	kart.boost_time = maxf(kart.boost_time, 0.8)


func _launch(kart: KartSim, kind: Item, target: int, back := false) -> void:
	var chaser := Chaser.new()
	chaser.id = _next_chaser
	_next_chaser += 1
	chaser.kind = kind
	chaser.owner = kart.id
	chaser.target = target
	chaser.back = int(back)
	chaser.progress = kart.progress
	chaser.lateral = kart.hit.lateral
	chaser.dist = kart.hit.dist
	chasers.append(chaser)


func _update_chasers(dt: float) -> void:
	for i in range(chasers.size() - 1, -1, -1):
		if not _chase(chasers[i], dt):
			chasers.remove_at(i)


## Moves a chaser along. False once it's done.
func _chase(chaser: Chaser, dt: float) -> bool:
	var flies := chaser.kind == Item.DRONE
	chaser.age += dt
	if flies and not chaser.locked:
		chaser.target = _leader_ahead_of(chaser.owner, chaser.progress)
	if chaser.target < 0 or (chaser.age > (DRONE_LIFE if flies else RC_LIFE) and not (flies and chaser.locked)) or karts[chaser.target].finish_time > 0.0:
		return false
	var target := karts[chaser.target]
	if chaser.back:
		return _chase_back(chaser, target, dt)
	var gap := target.progress - chaser.progress
	if gap < (DRONE_LOCK if flies else RC_LOCK) and not chaser.locked:
		chaser.locked = true
		events.append(["lock", target.id])
	# Fast over long gaps, then slow enough at the end to leave time for a shield.
	var pace := clampf(target.speed + 18.0 + gap * 0.12, 34.0, 130.0) if flies else clampf(target.speed + 13.0 + gap * 0.12, 30.0, 110.0)
	# Nothing shakes off a drone, but it waits for someone who is already spinning.
	var closest := 14.0 if flies and target.hit_time > 0.0 else 0.0
	chaser.progress += minf(pace * dt, maxf(gap - closest, 0.0))
	gap = target.progress - chaser.progress
	chaser.dist = track.on_road(target.hit.dist - gap)
	chaser.lateral = lerpf(chaser.lateral, target.hit.lateral if chaser.locked or not flies else 0.0, 1.0 - exp(-4.0 * dt))
	chaser.height = lerpf(1.1, 3.4, clampf(gap / 30.0, 0.0, 1.0)) if flies else 0.0
	if not flies and _crashed(chaser):
		return false
	if gap < 1.2:
		if flies:
			target.spin_out()
			events.append(["repo", target.id])
		else:
			target.take_hit(true)
		return false
	return true


## An R/C car on its way back down the road.
func _chase_back(chaser: Chaser, target: KartSim, dt: float) -> bool:
	var gap := chaser.progress - target.progress
	if gap < RC_LOCK_BACK and not chaser.locked:
		chaser.locked = true
		events.append(["lock", target.id])
	# The two drive toward each other, so it slows right down for the last stretch.
	chaser.progress -= clampf((gap - 40.0) * 0.6, 10.0, 90.0) * dt
	gap = chaser.progress - target.progress
	chaser.dist = track.on_road(target.hit.dist + gap)
	chaser.lateral = lerpf(chaser.lateral, target.hit.lateral, 1.0 - exp(-(3.0 if chaser.locked else 1.0) * dt))
	if _crashed(chaser):
		return false
	if gap < 1.2:
		target.take_hit()
		return false
	return true


## It drives on the road, so anything lying there stops it.
func _crashed(chaser: Chaser) -> bool:
	for k in range(traps.size() - 1, -1, -1):
		if traps[k].speed <= 0.0 and absf(ahead_of(chaser.dist, traps[k].dist)) < 1.6 and absf(chaser.lateral - traps[k].lateral) < 1.8 and traps[k].owner != chaser.owner:
			if traps[k].kind == Item.CONE:
				traps.remove_at(k)
			return true
	return false


func _shove_nearby(kart: KartSim, reach: float, push: float, slow: float, coins: int) -> void:
	for other in karts:
		if other == kart or other.pos.distance_to(kart.pos) > reach or other.safe():
			continue
		if other.blocked(other.progress > kart.progress):
			continue
		# Sideways, so it knocks karts off their line rather than helping them along.
		var side := signf(other.hit.lateral - kart.hit.lateral)
		if side == 0.0:
			side = 1.0
		other.shove += other.hit.right * side * push / other.weight
		other.speed *= slow
		other.boost_time = 0.0
		other.drift_dir = 0
		other.coins = maxi(other.coins - coins, 0)
		other.shield_time = 1.0
		events.append(["shoved", other.id, kart.id, int(coins > 0)])


## Who an R/C car goes after: one place ahead, or one place behind. -1 when there's nobody still racing.
func rc_target(kart: KartSim, back := false) -> int:
	var place := order.find(kart.id) + (1 if back else -1)
	if place < 0 or place >= order.size() or karts[order[place]].finish_time > 0.0:
		return -1
	return order[place]


## The nearest kart behind that a hook can reach, or -1.
func yank_candidate(kart: KartSim, reach := YANK_REACH) -> int:
	var best := -1
	var closest := reach
	for other in karts:
		var gap := kart.progress - other.progress
		if other != kart and other.finish_time == 0.0 and gap > 1.0 and gap < closest:
			closest = gap
			best = other.id
	return best


## A hook thrown behind: robs whoever it grabs, drags them back, and slings its owner forward.
func _yank(kart: KartSim, target: KartSim) -> void:
	kart.boost_time = maxf(kart.boost_time, 1.4)
	if target.safe() or target.blocked(false):
		return
	_rob(kart, target)
	target.speed *= YANK_SLOW
	target.boost_time = 0.0
	target.drift_dir = 0
	target.shield_time = maxf(target.shield_time, 1.2)
	events.append(["yank", kart.id, target.id])


## The nearest kart ahead that a hook can reach, or -1.
func hook_candidate(kart: KartSim) -> int:
	return next_ahead(kart, HOOK_REACH)


func next_ahead(kart: KartSim, reach: float) -> int:
	var best := -1
	var closest := reach
	for other in karts:
		var gap := other.progress - kart.progress
		if other != kart and other.finish_time == 0.0 and gap > 5.0 and gap < closest:
			closest = gap
			best = other.id
	return best


## Reels a kart in beside its target, robs it on the way by, and lets go once it's past.
func _update_hook(kart: KartSim, dt: float) -> void:
	if kart.hook_target < 0:
		return
	var target := karts[kart.hook_target]
	var gap := target.progress - kart.progress
	kart.hook_time -= dt
	if gap < 2.0 and not kart.hook_robbed:
		kart.hook_robbed = true
		_rob(kart, target)
	if gap < -HOOK_PAST or kart.hook_time <= 0.0:
		if kart.hook_robbed:
			kart.boost_time = maxf(kart.boost_time, 0.7)
		kart.pass_time = 0.6
		kart.hook_target = -1
		kart.hook_robbed = false
		return
	kart.speed = move_toward(kart.speed, clampf(target.speed + 24.0, 34.0, 60.0), 90.0 * dt)
	# Aim beside the target, on whichever side has more road. The cable follows the road too, so it
	# never drags anyone through a wall.
	var side := -1.0 if target.hit.lateral > 0.0 else 1.0
	var beside := clampf(target.hit.lateral + side * HOOK_ASIDE, -track.half_width, track.half_width)
	var to := track.surface_at(kart.hit.dist + 12.0, beside) - kart.pos
	var heading := atan2(-to.x, -to.z)
	kart.yaw = lerp_angle(kart.yaw, heading, 1.0 - exp(-9.0 * dt))
	kart.travel = lerp_angle(kart.travel, heading, 1.0 - exp(-9.0 * dt))


## Seconds until a hooked kart reaches this one, or INF when its hook isn't on this one or has already robbed it.
func hook_left(hooker: KartSim, kart: KartSim) -> float:
	if hooker.hook_target != kart.id or hooker.hook_robbed:
		return INF
	return maxf(kart.progress - hooker.progress - 2.0, 0.0) / maxf(hooker.speed - kart.speed, 4.0)


## Lets go of every hook about to arrive: nothing is stolen, and there's no boost past.
func _cut_hooks(kart: KartSim) -> void:
	for other in karts:
		if hook_left(other, kart) > CUT_WINDOW:
			continue
		other.hook_target = -1
		other.hook_time = 0.0
		other.boost_time = 0.0
		other.speed = minf(other.speed, maxf(kart.speed, CUT_SPEED))
		# Losing the ride is enough, without the cone as well.
		other.pass_time = 0.6
		events.append(["cut", kart.id, other.id])


## Takes the target's raised item, or 2 coins if there isn't one.
func _rob(kart: KartSim, target: KartSim) -> void:
	if target.guard != Item.NONE:
		var item := target.guard as Item
		target.spend_guard()
		if kart.has_room():
			kart.item_wait = 0.0
			kart.hold(item, 1)
		events.append(["snatch", kart.id, item])
	else:
		var stolen := mini(target.coins, 2)
		target.coins -= stolen
		for i in stolen:
			kart.add_coin()
		events.append(["steal", kart.id])
	target.speed *= 0.8


func _update_traps(dt: float) -> void:
	for i in range(traps.size() - 1, -1, -1):
		var trap := traps[i]
		trap.age += dt
		if trap.speed > 0.0:
			trap.dist = track.on_road(trap.dist + trap.speed * dt)
			var t := trap.age / LOB_TIME
			trap.height = maxf(1.0 + 7.0 * t * (1.0 - t) - t, 0.0)
			if t >= 1.0:
				trap.speed = 0.0
				trap.height = 0.0
		if trap.age > trap.life:
			traps.remove_at(i)
			continue
		var reach := 1.3 if trap.kind == Item.CONE else 2.1
		for kart in karts:
			if trap.owner == kart.id and trap.age < 1.2:
				continue
			if absf(ahead_of(kart.hit.dist, trap.dist)) < reach and absf(kart.hit.lateral - trap.lateral) < reach and absf(kart.pos.y - kart.hit.height - trap.height) < 1.4:
				if trap.kind == Item.OIL:
					kart.slip(trap.speed > 0.0)
				else:
					kart.take_hit(trap.speed > 0.0)
					traps.remove_at(i)
					break


## Turns on the single-player kindnesses: better items, faster slipstreams and longer safety after a hit.
func help_player() -> void:
	helped = true
	karts[0].grace = 1.6


func _update_drafts(dt: float) -> void:
	for kart in karts:
		kart.drafting = false
		if kart.speed > 16.0 and kart.boost_time <= 0.0 and kart.hit_time <= 0.0 and kart.finish_time == 0.0:
			for other in karts:
				var gap := track.ahead(kart.hit.dist, other.hit.dist)
				if other != kart and gap > DRAFT_NEAR and gap < DRAFT_FAR and other.speed > 14.0 and absf(other.hit.lateral - kart.hit.lateral) < DRAFT_WIDE:
					kart.drafting = true
					break
		kart.draft_time = maxf(kart.draft_time + (dt if kart.drafting else -2.5 * dt), 0.0)
		if kart.draft_time >= (DRAFT_TIME_HELPED if helped and kart.id == 0 else DRAFT_TIME):
			kart.draft_time = 0.0
			kart.boost_time = maxf(kart.boost_time, DRAFT_BOOST)
			events.append(["draft", kart.id])


## What's coming from behind that a raised item could stop: [item or 0 for a plain kart, meters back,
## sideways offset, urgent]. Urgent means it's already on its way.
func threats(kart: KartSim) -> Array[Array]:
	var found: Array[Array] = []
	for chaser in chasers:
		if chaser.locked and chaser.target == kart.id:
			found.append([chaser.kind, kart.progress - chaser.progress if chaser.back == 0 else chaser.progress - kart.progress, chaser.lateral - kart.hit.lateral, true, chaser.back == 1])
	for trap in traps:
		var back := -track.ahead(kart.hit.dist, trap.dist)
		if trap.speed > kart.speed and trap.owner != kart.id and back > 0.0 and back < 60.0 and absf(trap.lateral - kart.hit.lateral) < 2.6:
			found.append([trap.kind, back, trap.lateral - kart.hit.lateral, true])
	for other in karts:
		if other == kart or other.finish_time > 0.0:
			continue
		var back := -track.ahead(kart.hit.dist, other.hit.dist)
		var aside := other.hit.lateral - kart.hit.lateral
		if other.hook_target == kart.id:
			found.append([Item.HOOK, back, aside, true])
		elif back > 1.0 and back < 38.0 and (other.guard == Item.CONE or other.guard == Item.OIL):
			found.append([other.guard, back, aside, false])
		elif back > 1.0 and back < 22.0 and other.speed > kart.speed + 2.5:
			found.append([Item.NONE, back, aside, false])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1] if a[3] == b[3] else a[3])
	return found


# --- Contact

func _bump_karts() -> void:
	for i in karts.size():
		for j in range(i + 1, karts.size()):
			var a := karts[i]
			var b := karts[j]
			if a.hook_target >= 0 or b.hook_target >= 0 or a.pass_time > 0.0 or b.pass_time > 0.0:
				continue
			var apart := b.pos - a.pos
			if absf(apart.y) > 1.5:
				continue
			apart.y = 0.0
			var gap := apart.length()
			if gap >= KART_RADIUS * 2.0:
				continue
			var n := apart / gap if gap > 0.01 else a.hit.right
			var share := b.weight / (a.weight + b.weight)
			var overlap := KART_RADIUS * 2.0 - gap
			a.pos -= n * overlap * share
			b.pos += n * overlap * (1.0 - share)
			if _touch_guard(a, b) or _touch_guard(b, a):
				continue
			var closing := (a.velocity() + a.shove - b.velocity() - b.shove).dot(n)
			if closing <= 0.0:
				continue
			# The two swap momentum: a heavy kart barely notices, a light one goes flying.
			var punch := closing * (1.0 + BOUNCE) + 2.0
			_knock(a, -n * punch * share * (0.2 if a.guard == Item.BUBBLE else 1.0))
			_knock(b, n * punch * (1.0 - share) * (0.2 if b.guard == Item.BUBBLE else 1.0))
			# Bubble Wrap turns a nudge into a big bounce. A boosting ram shakes a coin loose.
			for pair: Array in [[a, b, 1.0], [b, a, -1.0]]:
				var hitter: KartSim = pair[0]
				var other: KartSim = pair[1]
				if other.guard == Item.BUBBLE or other.shield_time > 0.0:
					continue
				if hitter.guard == Item.BUBBLE:
					other.shove += n * float(pair[2]) * 9.0 / other.weight
					other.speed *= 0.7
					other.shield_time = 0.5
				elif hitter.boost_time > 0.0 and other.boost_time <= 0.0 and closing > 6.0:
					other.coins = maxi(other.coins - 1, 0)
					other.shield_time = 0.8
			events.append(["bump", i, j, closing])


## Changes a kart's motion by this much: along its nose as speed, sideways as a slide.
func _knock(kart: KartSim, change: Vector3) -> void:
	var nose := Vector3(-sin(kart.travel), 0, -cos(kart.travel))
	var along := change.dot(nose)
	var aside := change - nose * along
	kart.speed = clampf(kart.speed + along, -6.0, kart.boost_speed * 1.15)
	kart.shove += aside * 1.3
	# A hard knock to the side breaks a drift and twists the nose.
	if aside.length() > 4.0:
		kart.drift_dir = 0
		kart.drift_time = 0.0
		kart.yaw += clampf(-aside.dot(kart.hit.right) * 0.035, -0.3, 0.3)


## Driving into the back of someone holding a cone or an oil can means getting it in the face.
func _touch_guard(holder: KartSim, other: KartSim) -> bool:
	if holder.guard != Item.CONE and holder.guard != Item.OIL:
		return false
	if track.ahead(other.hit.dist, holder.hit.dist) < KART_RADIUS * 0.8 or other.safe():
		return false
	var item := holder.guard as Item
	holder.guard_broke = item
	holder.guard_breaks += 1
	holder.spend_guard()
	holder.shield_time = maxf(holder.shield_time, 0.4)
	if item == Item.CONE:
		other.take_hit()
	else:
		other.slip()
	return true
