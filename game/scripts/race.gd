class_name Race
extends RefCounted
## Runs every kart, item and bump on a fixed tick. Feed it one KartInput per kart and it does the
## rest, so CPU racers, local players and network players all go through the same door.

enum Item { NONE, CONE, OIL, BUBBLE, FUEL, HONK, HOOK }

const ITEM_NAMES: Array[String] = ["", "TRAFFIC CONE", "OIL CHANGE", "BUBBLE WRAP", "PREMIUM FUEL", "ROAD RAGE", "TOW HOOK"]
## Every item can guard or attack. Raised, it blocks one hit: [from the front, from behind, seconds it lasts].
## The two that cover every side go off by themselves when their time runs out.
const GUARDS := {
	Item.CONE: [false, true, INF],
	Item.OIL: [false, true, INF],
	Item.BUBBLE: [true, true, 8.0],
	Item.FUEL: [false, true, INF],
	Item.HONK: [true, true, 5.0],
	Item.HOOK: [true, false, INF],
}
## Letting go sooner than this leaves the guard up, so touch players can get their thumb back.
const TAP_TIME := 0.22
const BURST_REACH := 9.0
## Chance of each item for the leader and for last place. Everyone else is in between.
const ODDS_FIRST: Array[float] = [0, 3.0, 3.0, 3.0, 0.6, 1.2, 0.0]
const ODDS_LAST: Array[float] = [0, 1.0, 0.4, 1.0, 4.0, 2.0, 3.5]
const BOX_REACH := 1.7
const BOX_RESPAWN := 5.0
const SHUFFLE_TIME := 1.1
const HONK_REACH := 17.0
const HOOK_REACH := 110.0
const HOOK_TIME := 3.6
const TRAP_LIFE := 24.0
const LOB_TIME := 0.85
const KART_RADIUS := 0.98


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
var _rng := RandomNumberGenerator.new()
var _next_trap := 0
var _breaks := PackedInt32Array()
var _hits := PackedInt32Array()


func _init(source: Track, cars: Array[int], lap_count: int, seed: int) -> void:
	track = source
	laps = lap_count
	_rng.seed = seed
	pickups = Pickups.new(track)
	for i in cars.size():
		var kart := KartSim.new()
		kart.id = i
		Garage.tune(kart, cars[i])
		# The player lines up near the back, with a few karts to chase and a couple behind.
		var slot := i
		if cars.size() > 1:
			slot = mini(5, cars.size() - 1) if i == 0 else (i - 1 if i - 1 < 5 else i)
		var back := 9.0 + slot * 4.4
		kart.place(track, track.length - back, 2.7 if slot % 2 else -2.7)
		kart.progress = -back
		karts.append(kart)
		order.append(i)
	_breaks.resize(cars.size())
	_hits.resize(cars.size())
	if cars.size() > 1:
		_place_boxes()
	_rank()


func _place_boxes() -> void:
	var rows := maxi(int(track.length / 380.0), 3)
	for r in rows:
		# Keep rows clear of coins and hazards by sliding forward until there's a gap.
		var at := (r + 0.45) * track.length / rows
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


## Signed distance along the lap from one place to another, taking the short way round.
func ahead_of(from: float, to: float) -> float:
	return fposmod(to - from + track.length / 2.0, track.length) - track.length / 2.0


func step(inputs: Array[KartInput], dt: float) -> void:
	events.clear()
	time += dt
	pickups.tick(dt)
	for i in box_waits.size():
		box_waits[i] = maxf(box_waits[i] - dt, 0.0)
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
	_update_traps(dt)
	for kart in karts:
		if kart.hits > _hits[kart.id]:
			events.append(["hit", kart.id])
		_hits[kart.id] = kart.hits
		if kart.guard_breaks > _breaks[kart.id]:
			_breaks[kart.id] = kart.guard_breaks
			events.append(["block", kart.id, kart.guard_broke])
			# These two hit back when something runs into them.
			if kart.guard_broke == Item.OIL:
				_drop(kart, Item.OIL, -3.4)
			elif kart.guard_broke == Item.HONK:
				_honk(kart)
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


func roll_item(rank: int) -> Item:
	var back := float(rank - 1) / maxf(karts.size() - 1, 1)
	var total := 0.0
	for i in ODDS_FIRST.size():
		total += lerpf(ODDS_FIRST[i], ODDS_LAST[i], back)
	var pick := _rng.randf() * total
	for i in ODDS_FIRST.size():
		pick -= lerpf(ODDS_FIRST[i], ODDS_LAST[i], back)
		if pick < 0.0 and i > 0:
			return i as Item
	return Item.FUEL


func _update_item(kart: KartSim, input: KartInput, dt: float) -> void:
	if kart.item_wait > 0.0:
		kart.item_wait -= dt
		if kart.item_wait <= 0.0:
			give(kart, roll_item(kart.rank))
	var down := input.item and not kart.item_held
	var up := kart.item_held and not input.item
	kart.item_held = input.item
	if kart.item == Item.NONE:
		kart.guard = Item.NONE
		kart.item_age = INF   # A button held since before the item arrived does nothing.
		return
	if down:
		kart.item_ready = kart.guard != Item.NONE
		kart.item_age = 0.0
		if kart.guard == Item.NONE:
			kart.guard = kart.item
			kart.guard_time = 0.0
			events.append(["guard", kart.id, kart.item])
	kart.item_age += dt
	if kart.guard == Item.NONE:
		return
	kart.guard_time += dt
	var let_go := up and kart.item_age < INF and (kart.item_ready or kart.item_age > TAP_TIME)
	if kart.hit_time <= 0.0 and (let_go or kart.guard_time > float(GUARDS[kart.guard][2])):
		_fire(kart, input.item_back)


func give(kart: KartSim, item: Item) -> void:
	kart.item = item
	kart.guard = Item.NONE
	# The back half of the field gets three small boosts instead of one.
	kart.item_count = 3 if item == Item.FUEL and kart.rank * 2 > karts.size() else 1
	events.append(["item", kart.id])


func _fire(kart: KartSim, backward: bool) -> void:
	var item := kart.item as Item
	match item:
		Item.CONE, Item.OIL:
			var trap := _drop(kart, item, -3.4)
			if not backward:
				trap.dist = fposmod(kart.hit.dist + 2.0, track.length)
				trap.speed = maxf(kart.speed, 12.0) + 24.0
		Item.BUBBLE:
			kart.boost_time = maxf(kart.boost_time, 0.8)
			_shove_nearby(kart, BURST_REACH, 13.0, 0.8, 0)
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
	events.append(["use", kart.id, item])
	kart.spend_item()


func _drop(kart: KartSim, kind: Item, offset: float) -> Trap:
	var trap := Trap.new()
	trap.id = _next_trap
	_next_trap += 1
	trap.kind = kind
	trap.owner = kart.id
	trap.dist = fposmod(kart.hit.dist + offset, track.length)
	trap.lateral = clampf(kart.hit.lateral, -track.half_width, track.half_width)
	traps.append(trap)
	return trap


func _honk(kart: KartSim) -> void:
	_shove_nearby(kart, HONK_REACH, 17.0, 0.6, 1)
	for i in range(traps.size() - 1, -1, -1):
		if absf(ahead_of(kart.hit.dist, traps[i].dist)) < HONK_REACH and traps[i].owner != kart.id:
			traps.remove_at(i)


func _shove_nearby(kart: KartSim, reach: float, push: float, slow: float, coins: int) -> void:
	for other in karts:
		if other == kart or other.pos.distance_to(kart.pos) > reach or other.shield_time > 0.0:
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


func _update_hook(kart: KartSim, dt: float) -> void:
	if kart.hook_target < 0:
		return
	var target := karts[kart.hook_target]
	var gap := target.progress - kart.progress
	kart.hook_time -= dt
	if gap < 3.2:
		if not target.blocked(true):
			var stolen := mini(target.coins, 2)
			target.coins -= stolen
			for i in stolen:
				kart.add_coin()
			target.speed *= 0.8
			events.append(["steal", kart.id])
		kart.boost_time = maxf(kart.boost_time, 1.1)
		kart.pass_time = 0.7
		# Swing out to the side with more room, to pass instead of ramming.
		kart.shove += kart.hit.right * (-9.0 if target.hit.lateral > 0.0 else 9.0)
		kart.hook_target = -1
	elif kart.hook_time <= 0.0 or kart.hit_time > 0.0:
		kart.hook_target = -1
	else:
		kart.speed = move_toward(kart.speed, clampf(target.speed + 24.0, 34.0, 60.0), 90.0 * dt)
		# The cable steers too, following the road so it never drags anyone through a wall.
		var to := track.surface_at(kart.hit.dist + 12.0, target.hit.lateral) - kart.pos
		var heading := atan2(-to.x, -to.z)
		kart.yaw = lerp_angle(kart.yaw, heading, 1.0 - exp(-9.0 * dt))
		kart.travel = lerp_angle(kart.travel, heading, 1.0 - exp(-9.0 * dt))


func _update_traps(dt: float) -> void:
	for i in range(traps.size() - 1, -1, -1):
		var trap := traps[i]
		trap.age += dt
		if trap.speed > 0.0:
			trap.dist = fposmod(trap.dist + trap.speed * dt, track.length)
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


# --- Contact

func _bump_karts() -> void:
	for i in karts.size():
		for j in range(i + 1, karts.size()):
			var a := karts[i]
			var b := karts[j]
			if a.hook_target == j or b.hook_target == i or a.pass_time > 0.0 or b.pass_time > 0.0:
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
			var closing := (a.velocity() - b.velocity()).dot(n)
			if closing <= 0.0:
				continue
			var push := minf(closing, 12.0) * 0.7 + 1.5
			a.shove -= n * push * share * (0.2 if a.guard == Item.BUBBLE else 1.0)
			b.shove += n * push * (1.0 - share) * (0.2 if b.guard == Item.BUBBLE else 1.0)
			# Bubble Wrap turns a nudge into a big bounce. A boosting ram shakes a coin loose.
			for pair: Array in [[a, b, 1.0], [b, a, -1.0]]:
				var hitter: KartSim = pair[0]
				var other: KartSim = pair[1]
				if other.guard == Item.BUBBLE or other.shield_time > 0.0:
					continue
				if hitter.guard == Item.BUBBLE:
					other.shove += n * float(pair[2]) * 9.0 / other.weight
					other.speed *= 0.85
					other.shield_time = 0.5
				elif hitter.boost_time > 0.0 and other.boost_time <= 0.0 and closing > 6.0:
					other.coins = maxi(other.coins - 1, 0)
					other.shield_time = 0.8
			events.append(["bump", i, j, closing])
