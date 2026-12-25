class_name KartSim
extends RefCounted
## Arcade driving model. Depends only on KartInput, the track and dt.

const GRAVITY := 28.0
const DRIFT_MIN_SPEED := 12.0
const TIER_TIMES: Array[float] = [0.7, 1.5, 2.5]
const TIER_BOOSTS: Array[float] = [0.6, 1.1, 1.8]
const BODY := 1.1

# Tuning. Vehicle classes will override these.
var top_speed := 31.0
var accel := 17.0
var turn_rate := 0.98
var grip := 7.0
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
var wall_hits := 0
var hit: Track.Hit

var lap := 0
var lap_time := 0.0
var last_lap := 0.0
var progress := 0.0
var _drift_held := false
var _ground := 0.0


func place(track: Track, dist: float, lateral := 0.0) -> void:
	pos = track.point_at(dist) + track.right_at(dist) * lateral
	hit = track.locate(pos)
	yaw = atan2(-hit.forward.x, -hit.forward.z)
	travel = yaw
	_ground = hit.height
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
	lap_time += dt
	steer = move_toward(steer, clampf(input.steer, -1, 1), 7.0 * dt)
	_update_drift(input, dt)
	_update_speed(input, dt)

	var rate := -steer * turn_rate
	if drift_dir != 0:
		# Steering into the drift tightens it, steering away widens it. It never flips direction.
		rate = -drift_dir * turn_rate * (1.25 + 0.6 * steer * drift_dir)
	var speed_factor := clampf(absf(speed) / 9.0, 0.0, 1.0) * signf(speed)
	yaw += rate * speed_factor * (1.0 if grounded else 0.35) * dt
	var hold := (drift_grip if drift_dir != 0 else grip) * (1.0 if grounded else 0.1)
	travel = lerp_angle(travel, yaw, 1.0 - exp(-hold * dt))

	pos += Vector3(-sin(travel), 0, -cos(travel)) * speed * dt
	var before := hit.dist
	hit = track.locate(pos, hit.index)
	_collide_walls(track)
	_update_height(dt)
	_update_lap(before, track)

	on_grass = absf(hit.lateral) > track.half_width
	for pad in track.pads:
		if grounded and absf(hit.dist - pad) < 2.5 and absf(hit.lateral) < 3.0:
			boost_time = maxf(boost_time, 1.0)


func _update_drift(input: KartInput, dt: float) -> void:
	var pressed := input.drift and not _drift_held
	_drift_held = input.drift
	if pressed and grounded:
		vertical = 3.2
		pos.y += 0.13
		grounded = false
	if drift_dir == 0:
		if input.drift and absf(steer) > 0.25 and speed > DRIFT_MIN_SPEED:
			drift_dir = 1 if steer > 0 else -1
			drift_time = 0.0
	elif not input.drift or speed < DRIFT_MIN_SPEED * 0.7:
		var tier := drift_tier()
		if tier > 0 and not input.drift:
			boost_time = maxf(boost_time, TIER_BOOSTS[tier - 1])
		drift_dir = 0
		drift_time = 0.0
	elif grounded:
		# Steering into the corner charges faster.
		drift_time += dt * (1.0 + 0.5 * maxf(steer * drift_dir, 0.0))


func _update_speed(input: KartInput, dt: float) -> void:
	boost_time = maxf(boost_time - dt, 0.0)
	if boost_time > 0.0:
		speed = move_toward(speed, boost_speed, 45.0 * dt)
		return
	var limit := top_speed * (0.55 if on_grass else 1.0)
	if speed > limit:
		speed = move_toward(speed, limit, (26.0 if on_grass else 14.0) * dt)
	elif input.throttle > 0.0 and input.brake <= 0.0:
		speed = move_toward(speed, limit * input.throttle, accel * (1.15 - speed / top_speed) * dt)
	if input.brake > 0.0:
		speed = move_toward(speed, -8.0, (38.0 if speed > 0 else 10.0) * input.brake * dt)
	elif input.throttle <= 0.0:
		speed = move_toward(speed, 0.0, 9.0 * dt)
	if grounded:
		speed -= hit.slope * 7.0 * dt * hit.forward.dot(Vector3(-sin(travel), 0, -cos(travel)))


func _collide_walls(track: Track) -> void:
	var limit := track.half_width + track.verge - BODY
	if absf(hit.lateral) <= limit:
		return
	var side := signf(hit.lateral)
	pos -= hit.right * (hit.lateral - side * limit)
	hit.lateral = side * limit
	var dir := Vector3(-sin(travel), 0, -cos(travel)) * signf(speed)
	var into := dir.dot(hit.right) * side
	if into <= 0.0:
		return
	# Glance along the wall, and lose more speed the more head-on the hit is.
	var along := dir - hit.right * side * into * 1.25
	along = along.normalized() * signf(speed)
	travel = atan2(-along.x, -along.z)
	yaw = lerp_angle(yaw, travel, 0.25)
	if into > 0.25:
		wall_hits += 1
		drift_dir = 0
		drift_time = 0.0
	speed *= 1.0 - 0.65 * into


func _update_height(dt: float) -> void:
	vertical -= GRAVITY * dt
	pos.y += vertical * dt
	var gap := pos.y - hit.height
	if gap <= 0.0:
		# Follow the road's rise and fall, so a sharp crest throws the kart into the air.
		vertical = (hit.height - _ground) / dt
		pos.y = hit.height
		grounded = true
	elif gap > 0.12:
		grounded = false
	_ground = hit.height


func _update_lap(before: float, track: Track) -> void:
	var delta := hit.dist - before
	if delta < -track.length / 2.0:
		delta += track.length
	elif delta > track.length / 2.0:
		delta -= track.length
	progress += delta
	if progress >= track.length * (lap + 1):
		lap += 1
		last_lap = lap_time
		lap_time = 0.0
