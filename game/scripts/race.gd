class_name Race
extends RefCounted
## Runs every kart, item and bump on a fixed tick. Feed it one KartInput per kart and it does the
## rest, so CPU racers, local players and network players all go through the same door.

enum Item { NONE, CONE, OIL, BUBBLE, FUEL, HONK, HOOK, RED, DRONE }

const ITEM_NAMES: Array[String] = ["", "TRAFFIC CONE", "OIL CHANGE", "BUBBLE WRAP", "PREMIUM FUEL", "ROAD RAGE", "TOW HOOK", "RED LIGHT", "REPO DRONE"]
## These can be raised first. Raised, one blocks a hit: [from the front, from behind, seconds it lasts].
## Bubble wrap covers every side but bursts when its time runs out. Whoever drives into a raised item gets
## it too. Everything else works the moment it's pressed.
const GUARDS := {
	Item.CONE: [false, true, INF],
	Item.OIL: [false, true, INF],
	Item.BUBBLE: [true, true, 8.0],
}
const BURST_REACH := 9.0
## Chance of each item for the leader and for last place. Everyone else is in between.
const ODDS_FIRST: Array[float] = [0, 3.0, 3.0, 3.0, 0.6, 1.2, 0.0, 0.0, 0.0]
const ODDS_LAST: Array[float] = [0, 1.0, 0.4, 1.0, 4.0, 2.0, 3.5, 1.3, 1.1]
const BOX_REACH := 1.7
const BOX_RESPAWN := 2.5
const BOX_AHEAD := 60.0    ## a lone player this close to an empty box gets it back at once
const SHUFFLE_TIME := 1.1
const HONK_REACH := 17.0
const HOOK_REACH := 110.0
const HOOK_TIME := 4.0
const HOOK_PAST := 4.5     ## the cable lets go this far in front of whoever it grabbed
const HOOK_ASIDE := 2.6
const RED_TIME := 2.6
const RED_TIME_HELPED := 1.9
const RED_REST := 14.0     ## seconds before boxes offer another
const DRONE_REST := 22.0
const DRONE_LOCK := 48.0   ## it picks its target for good this close, and the target is warned
const DRONE_LIFE := 25.0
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


## Flies up the road to whoever is in first place.
class Drone:
	var owner := 0
	var target := -1
	var locked := false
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
var drone: Drone              ## one at a time
var red_rest := 8.0           ## no red lights or drones in the opening seconds
var drone_rest := 20.0
var mercy := 0.0      ## counts down after a lone player is hit, while rivals ahead ease off
var helped := false   ## a lone player against CPUs gets the benefit of the doubt
var _rng := RandomNumberGenerator.new()
var _next_trap := 0
var _breaks := PackedInt32Array()
var _hits := PackedInt32Array()


func _init(source: Track, cars: Array[int], lap_count: int, seed: int, upgrades := []) -> void:
	track = source
	laps = lap_count
	_rng.seed = seed
	pickups = Pickups.new(track)
	for i in cars.size():
		var kart := KartSim.new()
		kart.id = i
		Garage.tune(kart, cars[i], upgrades if i == 0 else [])
		# The player lines up near the back, with a few karts to chase and a couple behind.
		var slot := i
		if cars.size() > 1:
			slot = mini(5, cars.size() - 1) if i == 0 else (i - 1 if i - 1 < 5 else i)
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
	_update_drone(dt)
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
		if box_waits[i] <= 0.0 and absf(ahead_of(kart.hit.dist, boxes[i].x)) < BOX_REACH and absf(kart.hit.lateral - boxes[i].y) < BOX_REACH and kart.pos.y - kart.hit.height < 2.2:
			box_waits[i] = BOX_RESPAWN
			events.append(["box", kart.id])
			if kart.item == Item.NONE and kart.item_wait <= 0.0:
				kart.item_wait = SHUFFLE_TIME


## The two that reach the whole field are never for the leader, and need a rest in between.
func roll_item(rank: int, leading := false) -> Item:
	var back := float(rank - 1) / maxf(karts.size() - 1, 1)
	var odds: Array[float] = []
	var total := 0.0
	for i in ODDS_FIRST.size():
		var share := lerpf(ODDS_FIRST[i], ODDS_LAST[i], back)
		if (i == Item.RED and (leading or red_rest > 0.0)) or (i == Item.DRONE and (leading or drone_rest > 0.0 or drone)):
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
		if kart.item_wait <= 0.0:
			# A little luck for the player: items as if one or two places further back.
			give(kart, roll_item(mini(kart.rank + 2, karts.size()) if helped and kart.id == 0 else kart.rank, kart.rank == 1))
	if input.raise and kart.item != Item.NONE and kart.hit_time <= 0.0:
		if not GUARDS.has(kart.item):
			_use(kart)
			return
		if kart.guard == Item.NONE:
			kart.guard = kart.item
			kart.guard_count = kart.item_count
			kart.guard_time = 0.0
			kart.item = Item.NONE
			kart.item_count = 0
			events.append(["guard", kart.id, kart.guard])
	if kart.guard == Item.NONE:
		return
	kart.guard_time += dt
	if kart.hit_time <= 0.0 and (input.fire or kart.guard_time > float(GUARDS[kart.guard][2])):
		_fire(kart, input.aim < 0)


func give(kart: KartSim, item: Item) -> void:
	kart.item = item
	if item == Item.RED:
		red_rest = RED_REST
	elif item == Item.DRONE:
		drone_rest = DRONE_REST
	# The back half of the field gets three small boosts instead of one.
	kart.item_count = 3 if item == Item.FUEL and kart.rank * 2 > karts.size() else 1
	events.append(["item", kart.id, item])


## Items that can't be raised.
func _use(kart: KartSim) -> void:
	var item := kart.item as Item
	match item:
		Item.FUEL:
			kart.boost_time = maxf(kart.boost_time, 1.0 if kart.rank * 2 > karts.size() else 1.5)
		Item.HONK:
			_honk(kart)
		Item.HOOK:
			var target := hook_candidate(kart)
			if target < 0:
				events.append(["miss", kart.id])
				return   # Nobody in range, so keep the hook.
			kart.hook_target = target
			kart.hook_time = HOOK_TIME
		Item.RED:
			_red_light(kart)
		Item.DRONE:
			if drone or _leader_ahead_of(kart.id, kart.progress) < 0:
				# Nobody to chase, so it gives its owner a lift instead.
				kart.boost_time = maxf(kart.boost_time, 1.0)
			else:
				drone = Drone.new()
				drone.owner = kart.id
				drone.progress = kart.progress
				drone.lateral = kart.hit.lateral
				drone.dist = kart.hit.dist
	events.append(["use", kart.id, item])
	kart.item_count -= 1
	if kart.item_count <= 0:
		kart.item = Item.NONE


func _fire(kart: KartSim, backward: bool) -> void:
	var item := kart.guard as Item
	if item == Item.BUBBLE:
		kart.boost_time = maxf(kart.boost_time, 0.8)
		_shove_nearby(kart, BURST_REACH, 13.0, 0.6, 0)
	else:
		var trap := _drop(kart, item, -3.4)
		if not backward:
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
	if drone and drone.owner != kart.id and absf(drone.progress - kart.progress) < HONK_REACH:
		drone = null
		events.append(["downed", kart.id])
	for i in range(traps.size() - 1, -1, -1):
		if absf(ahead_of(kart.hit.dist, traps[i].dist)) < HONK_REACH and traps[i].owner != kart.id:
			traps.remove_at(i)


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


func _update_drone(dt: float) -> void:
	if drone == null:
		return
	drone.age += dt
	if not drone.locked:
		drone.target = _leader_ahead_of(drone.owner, drone.progress)
	if drone.target < 0 or drone.age > DRONE_LIFE or karts[drone.target].finish_time > 0.0:
		drone = null
		return
	var target := karts[drone.target]
	var gap := target.progress - drone.progress
	if gap < DRONE_LOCK and not drone.locked:
		drone.locked = true
		events.append(["lock", target.id])
	# Fast over long gaps, then slow enough at the end to leave time for a shield.
	drone.progress += minf(clampf(target.speed + 18.0 + gap * 0.12, 34.0, 85.0) * dt, maxf(gap, 0.0))
	gap = target.progress - drone.progress
	drone.dist = track.on_road(target.hit.dist - gap)
	drone.lateral = lerpf(drone.lateral, target.hit.lateral if drone.locked else 0.0, 1.0 - exp(-4.0 * dt))
	drone.height = lerpf(1.1, 3.4, clampf(gap / 30.0, 0.0, 1.0))
	if gap < 1.2:
		target.take_hit(true)
		events.append(["repo", target.id])
		drone = null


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


## The nearest kart ahead that a hook can reach, or -1.
func hook_candidate(kart: KartSim) -> int:
	var best := -1
	var closest := HOOK_REACH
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


## Takes the target's raised item, or 2 coins if there isn't one.
func _rob(kart: KartSim, target: KartSim) -> void:
	if target.guard != Item.NONE:
		var item := target.guard as Item
		target.spend_guard()
		if kart.item == Item.NONE:
			kart.item_wait = 0.0
			kart.item = item
			kart.item_count = 1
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
	if drone and drone.locked and drone.target == kart.id:
		found.append([Item.DRONE, kart.progress - drone.progress, drone.lateral - kart.hit.lateral, true])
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
