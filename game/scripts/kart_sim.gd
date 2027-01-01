class_name KartSim
extends RefCounted
## Arcade driving model. Depends only on KartInput, the track and dt.

const GRAVITY := 28.0
const CREST := 0.5           ## share of gravity while the road drops away, so fast crests give some air
const HOP := 2.7             ## how fast a drift hop leaves the road, whatever its slope
const RAMP := Vector3(3.4, 1.15, 6.0)   ## half the width of a jump ramp, its height and its length
const DRIFT_MIN_SPEED := 17.0  ## about 38 mph, faster than grass allows
const GRASS_LIMIT := 0.46      ## share of top speed
const DIRT_LIMIT := 0.96       ## dirt roads are a little slower, and tires slide on them
const DIRT_GRIP := 0.45
const DIRT_DRIFT := 1.25      ## drifts charge faster there
## How rain and snow change the road, by Weather kind.
const WEATHER_GRIP: Array[float] = [1.0, 0.68, 0.48]
const WEATHER_LIMIT: Array[float] = [1.0, 1.0, 0.97]
const WEATHER_DRIFT: Array[float] = [1.0, 1.1, 1.2]
const HIGHEST := 17.0       ## m/s upward from any ramp or crest, about 5 m high
const LEAST_GRIP := 0.36      ## however bad it gets
const RED_LIMIT := 0.55        ## share of top speed at a red light
const GRASS_BOOST := 0.62      ## share of boost speed
const BOOST_STEER := 1.25      ## extra steering while boosting, so boosts stay controllable
const TIER_TIMES: Array[float] = [1.1, 2.4, 4.0]
const TIER_BOOSTS: Array[float] = [0.6, 1.2, 2.0]
# How hard a drift turns when steering out of it, neutral, and into it, relative to drift_rate.
const DRIFT_OUT := 0.06
const DRIFT_NEUTRAL := 0.62
const DRIFT_IN := 1.65
const STUNT_LENGTH := 0.62
const MAX_COINS := 10        ## the most that affect performance
const COIN_BONUS := 0.011    ## speed, acceleration and steering per coin
const HIT_COINS := 2
const RECOVERY := 1.8        ## extra acceleration while getting going again
const HIT_TIME := 1.2
const HIT_SHIELD := 2.4
const STUNT_BOOST := 0.7
const SIZE := 0.66           ## kart size compared with the models
const BODY := 1.1 * SIZE     ## half-width for walls

# Tuning. Vehicle classes will override these.
const WALL_TURN := 0.05    ## the most a wall turns the nose in one step

var top_speed := 31.0
var accel := 17.0
var turn_rate := 1.25
var drift_rate := 0.98
var grip := 9.0
var drift_grip := 2.6
var boost_speed := 42.0

var pos := Vector3.ZERO
var yaw := 0.0       ## where the nose points
var travel := 0.0    ## where the kart is actually moving
var speed := 0.0
var vertical := 0.0
var steer := 0.0
var grounded := true
var drift_dir := 0
var drift_time := 0.0
var boost_time := 0.0
var on_grass := false
var on_dirt := false
var _weather := 0
var wall_hits := 0
var braking := false
var stunt_time := 0.0  ## counts down while a stunt plays
var stunt_kind := 0    ## 0 flip, 1 roll, 2 flat spin
var stunt_dir := 1     ## which way rolls and spins go
var coins := 0         ## performance meter: up to MAX_COINS, knocked down by hits
var collected := 0     ## every coin picked up this run, kept for upgrades whatever happens
var hit_time := 0.0    ## counts down while spinning out
var shield_time := 0.0 ## can't be hit again until this runs out
var hits := 0

# Set by Race.
var id := 0
var weight := 1.0
var pace := 1.0        ## CPU difficulty and catch-up
var item := 0          ## Race.Item
var item_count := 0
var item_wait := 0.0   ## item box still shuffling
var next_item := 0     ## waits its turn behind the one above
var next_count := 0
var guard := 0         ## the raised item. It still counts as one of the two a kart can hold
var guard_count := 0
var guard_time := 0.0  ## how long it has been up
var guard_breaks := 0  ## attacks blocked so far
var guard_broke := 0   ## the item that blocked the last one
var slick_time := 0.0
var red_time := 0.0    ## held up by a red light
var shove := Vector3.ZERO
var hook_target := -1
var hook_time := 0.0
var hook_robbed := false
var draft_time := 0.0  ## how long this kart has followed another closely
var drafting := false
var grace := 1.0       ## stretches the safe time after a hit, for players racing CPUs
var pass_time := 0.0   ## slips past other karts after a tow hook
var rank := 1
var finish_time := 0.0
var stunts := 0
var hit: Track.Hit

var lap := 0
var lap_time := 0.0
var last_lap := 0.0
var progress := 0.0
var _drift_held := false
var _ground := 0.0
var _tilt := 0.0
var _air := 0.0
var _hopping := false
var _stunt_pending := false
var _pad_window := 0.0
var _press_window := 0.0


func place(track: Track, dist: float, lateral := 0.0) -> void:
	pos = track.surface_at(dist, lateral)
	hit = track.locate(pos)
	yaw = atan2(-hit.forward.x, -hit.forward.z)
	travel = yaw
	_ground = hit.height
	_tilt = hit.tilt
	speed = 0.0
	vertical = 0.0
	drift_dir = 0
	drift_time = 0.0
	boost_time = 0.0
	grounded = true


func drift_tier() -> int:
	var tier := 0
	for t in TIER_TIMES:
		if drift_time >= t:
			tier += 1
	return tier


func step(input: KartInput, track: Track, dt: float) -> void:
	_weather = track.weather
	lap_time += dt
	shield_time = maxf(shield_time - dt, 0.0)
	slick_time = maxf(slick_time - dt, 0.0)
	red_time = maxf(red_time - dt, 0.0)
	pass_time = maxf(pass_time - dt, 0.0)
	_air = 0.0 if grounded else _air + dt
	if hit_time > 0.0:
		hit_time = maxf(hit_time - dt, 0.0)
		input = KartInput.new()
	steer = move_toward(steer, clampf(input.steer, -1, 1), 9.0 * dt)
	braking = input.brake > 0.0
	_update_drift(input, dt)
	_update_speed(input, dt)

	var rate := -steer * turn_rate * (BOOST_STEER if boost_time > 0.0 else 1.0)
	if drift_dir != 0:
		# Steering out of the drift holds a nearly straight slide; steering in hooks around tight corners.
		rate = -drift_dir * drift_rate * drift_turn()
	if rate * hit.bank > 0.0:
		rate *= 1.0 + absf(hit.bank)   # Banked corners help a little.
	if rate * hit.help > 0.0:
		rate *= 1.0 + absf(hit.help)
	var speed_factor := clampf(absf(speed) / 9.0, 0.0, 1.0) * signf(speed)
	yaw += rate * power() * speed_factor * (1.0 if grounded else 0.35) * dt
	var hold := hold_of(drift_dir != 0, not grounded)
	travel = lerp_angle(travel, yaw, 1.0 - exp(-hold * dt))

	pos += (Vector3(-sin(travel), 0, -cos(travel)) * speed + shove) * dt
	shove *= exp(-5.0 * dt)
	var before := hit.dist
	hit = track.locate(pos, hit.index)
	_collide_walls(track)
	_climb_ramps(track)
	if track.open:
		_collide_ends(track)
	_update_height(track, dt)
	_update_lap(before, track)

	on_grass = absf(hit.lateral) > track.half_width if track.areas.is_empty() else track.off_street(Vector2(pos.x, pos.z), hit.height) > 0.0
	on_dirt = not on_grass and track.unpaved(hit.index)
	for pad in track.pads:
		if pos.y - hit.height < 0.7 and absf(hit.dist - pad) < 2.5 and absf(hit.lateral) < 3.0:
			boost_time = maxf(boost_time, 1.0)
			_pad_window = 0.25
	if _pad_window > 0.0 and _press_window > 0.0 and not _stunt_pending:
		_start_stunt(8.8 + _falling())


## How quickly the kart starts moving the way its nose points, each second. Low when it slides.
func hold_of(drifting: bool, in_air := false) -> float:
	if slick_time > 0.0:
		return 0.25
	return (drift_grip if drifting else grip) * (0.1 if in_air else 1.0) * maxf((DIRT_GRIP if on_dirt else 1.0) * WEATHER_GRIP[_weather], LEAST_GRIP)


func velocity() -> Vector3:
	return Vector3(-sin(travel), 0, -cos(travel)) * speed


## Every coin makes the kart a little better at everything.
func power() -> float:
	return (1.0 + COIN_BONUS * coins) * pace


func add_coin() -> void:
	collected += 1
	coins = mini(coins + 1, MAX_COINS)


## Uses up a raised item to stop one attack, if it covers that side.
func blocked(from_behind := false) -> bool:
	if guard == 0 or not Race.GUARDS[guard][1 if from_behind else 0]:
		return false
	guard_broke = guard
	guard_breaks += 1
	shield_time = maxf(shield_time, 0.6)
	if guard == Race.Item.BUBBLE:
		boost_time = maxf(boost_time, 0.9)
	spend_guard()
	return true


## Two items fit, counting a raised one.
func has_room() -> bool:
	return int(item != 0) + int(next_item != 0) + int(guard != 0) < 2


## First in, first out.
func hold(kind: int, count: int) -> void:
	if item == 0:
		item = kind
		item_count = count
	else:
		next_item = kind
		next_count = count


## One of the item in front is used. The next takes its place after the last.
func spend_item() -> void:
	item_count -= 1
	if item_count <= 0:
		drop_item()


func drop_item() -> void:
	item = next_item
	item_count = next_count
	next_item = 0
	next_count = 0


func spend_guard() -> void:
	guard_count -= 1
	if guard_count <= 0:
		guard = 0
	guard_time = 0.0


## Nothing sticks just after a hit, or while a tow hook pulls.
func safe() -> bool:
	return shield_time > 0.0 or pass_time > 0.0 or hook_target >= 0


## A slippery patch: the kart keeps sliding the way it was going.
func slip(from_behind := false) -> void:
	if safe() or slick_time > 0.0 or blocked(from_behind):
		return
	slick_time = 1.3
	shield_time = 2.0
	drift_dir = 0
	drift_time = 0.0
	boost_time = 0.0
	speed *= 0.55


## Hazards and attacks that spin a kart out.
func take_hit(from_behind := false) -> bool:
	if safe() or blocked(from_behind):
		return false
	spin_out()
	return true


## A hit that nothing stops. Any bubble wrap is popped too.
func spin_out() -> void:
	if guard == Race.Item.BUBBLE:
		guard = 0
		guard_count = 0
	hook_target = -1
	hook_robbed = false
	hits += 1
	coins = maxi(coins - HIT_COINS, 0)
	speed *= 0.12
	hit_time = HIT_TIME
	shield_time = HIT_SHIELD * grace
	boost_time = 0.0
	drift_dir = 0
	drift_time = 0.0


## Turn strength of the current drift, from DRIFT_OUT to DRIFT_IN.
func drift_turn() -> float:
	var into := steer * drift_dir
	return lerpf(DRIFT_NEUTRAL, DRIFT_IN, into) if into > 0.0 else lerpf(DRIFT_NEUTRAL, DRIFT_OUT, -into)


func _start_stunt(launch: float) -> void:
	# Looks random to players but follows from the race itself, so networked games stay in step.
	var roll := hash(Vector3i((pos * 8.0).round()) + Vector3i(stunts, 0, 0))
	stunt_kind = (stunt_kind + 1 + roll % 2) % 3
	stunt_dir = int(signf(steer)) if absf(steer) > 0.3 else (1 if (roll >> 4) % 2 else -1)
	stunt_time = STUNT_LENGTH
	stunts += 1
	_stunt_pending = true
	_hopping = false
	_press_window = 0.0
	vertical = maxf(vertical, launch)
	pos.y = maxf(pos.y, hit.height + 0.13)
	grounded = false
	drift_dir = 0
	drift_time = 0.0


## How fast the road drops away under the kart, as a negative number. Jumps are measured from the road:
## otherwise a small hop going downhill sails off the side.
func _falling() -> float:
	return minf(hit.slope * speed * hit.forward.dot(Vector3(-sin(travel), 0, -cos(travel))), 0.0)


## Ramps are part of the road for whoever drives over them.
func _climb_ramps(track: Track) -> void:
	for at in track.jumps:
		var along := track.ahead(at, hit.dist) + RAMP.z / 2.0
		if along < 0.0 or along > RAMP.z or absf(hit.lateral) > RAMP.x:
			continue
		# The sides slope off, so clipping an edge isn't a wall.
		var share := clampf((RAMP.x - absf(hit.lateral)) / 0.7, 0.0, 1.0)
		hit.height += RAMP.y * along / RAMP.z * share
		hit.slope += RAMP.y / RAMP.z * share
		if pos.y - hit.height < 0.7:
			_pad_window = 0.25


func _update_drift(input: KartInput, dt: float) -> void:
	var pressed := input.drift and not _drift_held
	_drift_held = input.drift
	stunt_time = maxf(stunt_time - dt, 0.0)
	_pad_window = maxf(_pad_window - dt, 0.0)
	_press_window = 0.25 if pressed else maxf(_press_window - dt, 0.0)
	# Small bumps don't count as air, or drifting over them would set off stunts by accident.
	# A hop that runs off a crest or a ramp becomes real air after a moment. Turning hard over a small
	# bump means a drift, not a stunt.
	if _press_window > 0.0 and _air > (0.32 if _hopping or absf(steer) > 0.6 else 0.1) and not _stunt_pending:
		_start_stunt(7.0 + _falling())
	elif pressed and grounded and _pad_window <= 0.0:
		vertical = HOP + _falling()
		pos.y += 0.13
		grounded = false
		_hopping = true
	if _stunt_pending:
		return
	if drift_dir == 0:
		if input.drift and absf(steer) > 0.25 and speed > DRIFT_MIN_SPEED and not on_grass:
			drift_dir = 1 if steer > 0 else -1
			drift_time = 0.0
	elif not input.drift or speed < DRIFT_MIN_SPEED * 0.92:
		var tier := drift_tier()
		if tier > 0 and not input.drift:
			boost_time = maxf(boost_time, TIER_BOOSTS[tier - 1])
		drift_dir = 0
		drift_time = 0.0
	elif grounded:
		# Tighter drifts charge faster. A straight slide still charges, just slowly.
		drift_time += dt * (DIRT_DRIFT if on_dirt else 1.0) * WEATHER_DRIFT[_weather] * lerpf(0.75, 1.5, inverse_lerp(DRIFT_OUT, DRIFT_IN, drift_turn()))


func _update_speed(input: KartInput, dt: float) -> void:
	boost_time = maxf(boost_time - dt, 0.0)
	if boost_time > 0.0:
		speed = move_toward(speed, boost_speed * power() * (GRASS_BOOST if on_grass else 1.0), 45.0 * dt)
		return
	var limit := top_speed * power() * (GRASS_LIMIT if on_grass else (DIRT_LIMIT if on_dirt else 1.0)) * WEATHER_LIMIT[_weather] * (RED_LIMIT if red_time > 0.0 else 1.0)
	if speed > limit:
		speed = move_toward(speed, limit, (26.0 if on_grass or red_time > 0.0 else 14.0) * dt)
	elif input.throttle > 0.0 and input.brake <= 0.0:
		speed = move_toward(speed, limit * input.throttle, accel * (RECOVERY if shield_time > 0.0 and hits > 0 else 1.0) * power() * (1.15 - speed / (top_speed * power())) * dt)
	if input.brake > 0.0:
		speed = move_toward(speed, -8.0, (38.0 if speed > 0 else 10.0) * input.brake * dt)
	elif input.throttle <= 0.0:
		speed = move_toward(speed, 0.0, 9.0 * dt)
	if grounded:
		speed -= hit.slope * 7.0 * dt * hit.forward.dot(Vector3(-sin(travel), 0, -cos(travel)))


func _collide_walls(track: Track) -> void:
	if not track.areas.is_empty():
		var past := track.past_wall(Vector2(pos.x, pos.z), BODY, hit.height)
		if past != Vector2.ZERO:
			pos -= Vector3(past.x, 0, past.y)
			hit = track.locate(pos, hit.index)
			past = past.normalized()
			_glance(Vector3(past.x, 0, past.y))
		return
	var limit := track.half_width + track.verge - BODY
	if absf(hit.lateral) <= limit:
		return
	var side := signf(hit.lateral)
	pos -= hit.right * (hit.lateral - side * limit)
	hit.height += hit.bank * (side * limit - hit.lateral)
	hit.tilt += hit.bank * (side * limit - hit.lateral)
	hit.lateral = side * limit
	_glance(hit.right * side)


## Slides along a wall, given the way that leads out through it.
func _glance(out: Vector3) -> void:
	var dir := Vector3(-sin(travel), 0, -cos(travel)) * signf(speed)
	var into := dir.dot(out)
	if into <= 0.0:
		return
	# Slide along the wall, and lose more speed the more head-on the hit is. Straight into it, go the way of the race.
	var along := dir - out * into
	if along.length() < 0.2:
		along = hit.forward - out * hit.forward.dot(out)
		if along.length() < 0.2:
			along = Vector3(out.z, 0, -out.x)
	# Always a little away from the wall too, or a kart could wedge itself in a notch.
	along = (along.normalized() - out * into * 0.25).normalized() * signf(speed)
	travel = atan2(-along.x, -along.z)
	# The nose comes round bit by bit. A wall never spins anyone around.
	yaw += clampf(angle_difference(yaw, travel) * 0.25, -WALL_TURN, WALL_TURN)
	if into > 0.25:
		wall_hits += 1
		drift_dir = 0
		drift_time = 0.0
	speed *= 1.0 - 0.65 * into - 0.25 * smoothstep(0.6, 1.0, into)


## Open roads stop at each end.
func _collide_ends(track: Track) -> void:
	var edge := clampf(hit.dist, 4.0, track.length - 4.0)
	if edge == hit.dist:
		return
	var heading := Vector3(-sin(travel), 0, -cos(travel)).dot(hit.forward) * speed
	if heading * (hit.dist - edge) > 0.0:
		speed = 0.0
	pos += hit.forward * (edge - hit.dist)
	hit.dist = edge


## Whether the road turns sharply about where a flight would end. Ramps are there to fly from, and on straight road.
func _bend_ahead(track: Track) -> bool:
	for at in track.jumps:
		if track.ahead(at, hit.dist) < 70.0:
			return false
	var from := track.right_at(hit.dist)
	for more: float in [20.0, 40.0, 60.0]:
		if from.angle_to(track.right_at(hit.dist + more)) > 0.5:
			return true
	return false


func _update_height(track: Track, dt: float) -> void:
	# Moving across a banked road follows its tilt. Only rises and dips along the road can launch a kart.
	if grounded or _hopping:
		pos.y += hit.tilt - _tilt
		_ground += hit.tilt - _tilt
	_tilt = hit.tilt
	var crest := drift_dir == 0 and not _hopping and not _stunt_pending and _air < 0.3 and speed > 22.0 and absf(steer) < 0.3
	# Where a hop meets a road that gets steeper, it comes down quicker instead of floating.
	var high := _hopping and pos.y - hit.height > 0.32
	# With a sharp bend coming up, a crest gives no air: nobody can steer a kart that flies.
	if not grounded and not _hopping and not _stunt_pending and _bend_ahead(track):
		crest = false
		high = true
	vertical -= GRAVITY * (CREST if crest else 2.5 if high else 1.0) * dt
	pos.y += vertical * dt
	var gap := pos.y - hit.height
	if gap <= 0.0:
		# Follow the road's rise and fall, so a sharp crest throws the kart into the air.
		# Never faster than the slope itself, though: a jump in height, such as cutting the inside of a
		# hairpin, must not fire the kart into the sky.
		var along := speed * hit.forward.dot(Vector3(-sin(travel), 0, -cos(travel)))
		vertical = minf(minf((hit.height - _ground) / dt, maxf(hit.slope * along, 0.0) + 1.5), HIGHEST)
		pos.y = hit.height
		grounded = true
		_hopping = false
		if _stunt_pending:
			_stunt_pending = false
			boost_time = maxf(boost_time, STUNT_BOOST)
	elif gap > 0.12:
		grounded = false
	_ground = hit.height


func _update_lap(before: float, track: Track) -> void:
	var delta := hit.dist - before
	if not track.open:
		delta = track.ahead(before, hit.dist)
	progress += delta
	if progress >= track.lap_length * (lap + 1):
		lap += 1
		last_lap = lap_time
		lap_time = 0.0
