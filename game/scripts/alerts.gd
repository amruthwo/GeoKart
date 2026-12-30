class_name Alerts
extends Control
## Warns about what's coming from behind, shows the slipstream, and marks who a tow hook would grab.

const GOLD := Color(1.0, 0.82, 0.2)
const LINES := 34
const RED := Color(1.0, 0.2, 0.25)

var race: Race
var camera: Camera3D
var controls: Controls
var _sound := AudioStreamPlayer.new()
var _quiet_until := 0
var _danger := 0.0
var _pull := 0.0       ## how close the slipstream is to a boost, from 0 to 1
var _burst := 0.0      ## fades after the boost comes
var _rush := 0.0       ## how far the lines have run
var _astray := 0.0     ## how long the player has faced the wrong way


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_sound.stream = load("res://sounds/alert.wav")
	_sound.volume_db = -14.0
	_sound.bus = "Effects"
	add_child(_sound)


func _process(dt: float) -> void:
	if not visible:
		return
	if race:
		var kart := race.karts[race.me]
		var share := clampf(kart.draft_time / (Race.DRAFT_TIME_HELPED if race.helped else Race.DRAFT_TIME), 0.0, 1.0)
		if _pull > 0.8 and share < 0.2 and kart.boost_time > 0.0:
			_burst = 1.0
			_pull = 0.0
		_pull = move_toward(_pull, share, dt * 4.0)
		_burst = move_toward(_burst, 0.0, dt * 2.2)
		_astray = move_toward(_astray, 1.4, dt) if backward(kart) else maxf(minf(_astray, 1.0) - dt * 4.0, 0.0)
		_rush += dt * (0.9 + 2.6 * maxf(_pull, _burst))
	queue_redraw()


func _draw() -> void:
	if race == null or race.karts[race.me].finish_time > 0.0:
		return
	var kart := race.karts[race.me]
	var now := Time.get_ticks_msec()
	var hunted := race.chasers.any(func(c: Race.Chaser) -> bool: return race.drone_gap(c, kart) < INF)
	_draw_slipstream()
	_draw_hook(kart)
	if kart.red_time > 0.0 and not hunted and not race.karts.any(func(k: KartSim) -> bool: return race.hook_left(k, kart) < INF):
		ItemArt.icon(self, Race.Item.RED, Vector2(size.x / 2.0, size.y * 0.25), 62.0)
		Ink.text(self, "RED LIGHT! A BOOST RUNS IT", Vector2(size.x / 2.0, size.y * 0.25 + 92.0), 34, RED)
	if _astray >= 1.0:
		_draw_wrong_way(now)
	if race.karts.size() < 2:
		return
	_draw_drone(kart)
	if not hunted:
		_draw_hooker(kart)
	var seen := race.threats(kart)
	var urgent := not seen.is_empty() and bool(seen[0][3])
	_danger = lerpf(_danger, float(urgent), 0.2)
	if urgent and now > _quiet_until and kart.shield_time <= 0.0:
		_sound.play()
		_quiet_until = now + 900
	if _danger > 0.05:
		# The bottom of the screen glows red while something is on its way.
		var glow := Color(RED, 0.42 * _danger * (0.7 + 0.3 * sin(now * 0.02)))
		var clear := Color(RED, 0.0)
		draw_polygon(PackedVector2Array([Vector2(0, size.y - 130), Vector2(size.x, size.y - 130), size, Vector2(0, size.y)]), PackedColorArray([clear, clear, glow, glow]))
	var used := {}
	for threat in seen:
		var side := 1.0 if threat[2] > 0.0 else -1.0
		if used.has(side):
			side = -side
		if used.has(side):
			break
		used[side] = true
		var front: bool = threat.size() > 4 and threat[4]
		_draw_threat(threat, Vector2(size.x / 2.0 + side * 196.0, 250.0 if front else size.y - 74.0), now)


## A drone closes in: a ring shrinks to a line, and that's the moment to burst bubble wrap.
func _draw_drone(kart: KartSim) -> void:
	for chaser in race.chasers:
		var gap := race.drone_gap(chaser, kart)
		if gap == INF:
			continue
		var ready := gap < Race.BURST_WINDOW
		var wrapped := kart.guard == Race.Item.BUBBLE
		var words := "REPO DRONE!"
		if wrapped or kart.item == Race.Item.BUBBLE:
			words = "BURST IT NOW!" if ready and wrapped else "WAIT FOR IT..." if wrapped else "RAISE YOUR BUBBLE WRAP"
		_draw_ring(Race.Item.DRONE, (gap - Race.BURST_WINDOW) / Race.DRONE_LOCK, ready, words, ready and wrapped)
		return


## Facing back down the track. Spinning out doesn't count, and neither does backing away from a wall.
static func backward(kart: KartSim) -> bool:
	if kart.hit == null or kart.hit_time > 0.0 or not kart.grounded or kart.speed < -1.0:
		return false
	return Vector3(-sin(kart.yaw), 0, -cos(kart.yaw)).dot(kart.hit.forward) < -0.4


func _draw_wrong_way(now: int) -> void:
	var at := Vector2(size.x / 2.0, size.y * 0.4)
	var wide := 250.0 + 8.0 * sin(now * 0.012)
	Ink.plate(self, Rect2(at - Vector2(wide + 8.0, 58), Vector2(wide * 2.0 + 16.0, 116)), Color.WHITE)
	Ink.plate(self, Rect2(at - Vector2(wide, 50), Vector2(wide * 2.0, 100)), RED if now % 700 < 450 else Ink.DARK)
	Ink.text(self, "WRONG WAY!", at, 64)


## A hook reels somebody in: the same ring, and the moment to drop a cone or oil behind.
func _draw_hooker(kart: KartSim) -> void:
	var left := INF
	for other in race.karts:
		left = minf(left, race.hook_left(other, kart))
	if left == INF:
		return
	var ready := left < Race.CUT_WINDOW
	var items := [Race.Item.CONE, Race.Item.OIL]
	var armed := kart.guard in items or (kart.guard == Race.Item.NONE and kart.item in items)
	var words := "TOW HOOK!"
	if armed:
		words = "DROP IT BEHIND NOW!" if ready else "WAIT, THEN DROP IT BEHIND"
	_draw_ring(Race.Item.HOOK, (left - Race.CUT_WINDOW) / 2.0, ready, words, ready and armed)


## A ring that shrinks to a line around an item, as `share` goes from 1 to 0.
func _draw_ring(item: Race.Item, share: float, ready: bool, words: String, go: bool) -> void:
	var at := Vector2(size.x / 2.0, size.y * 0.27)
	var color := Color(0.45, 1.0, 0.55) if go else RED
	var r := 52.0 + 90.0 * clampf(share, 0.0, 1.0)
	ItemArt.icon(self, item, at, 34.0)
	draw_arc(at, 52.0, 0, TAU, 40, Color(1, 1, 1, 0.85), 5, true)
	draw_arc(at, r, 0, TAU, 48, Ink.DARK, 13, true)
	draw_arc(at, r, 0, TAU, 48, color, 7, true)
	Ink.text(self, words, at + Vector2(0, 172), 40 if ready else 32, color)


func _draw_threat(threat: Array, at: Vector2, now: int) -> void:
	var urgent: bool = threat[3]
	var color := RED if urgent else Color(1.0, 0.6, 0.1)
	var pulse := 1.0 + (0.12 * sin(now * 0.025) if urgent else 0.04 * sin(now * 0.008))
	var r := 38.0 * pulse
	# A rounded triangle would hide the art, so: a disc with a pointer toward the player.
	draw_circle(at, r + 6, Ink.DARK)
	draw_circle(at, r, color)
	var tip := at - Vector2(0, r + 20)
	draw_colored_polygon(PackedVector2Array([tip - Vector2(0, 5), tip + Vector2(19, 18), tip + Vector2(-19, 18)]), Ink.DARK)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(14, 15), tip + Vector2(-14, 15)]), color)
	if threat[0] == Race.Item.NONE:
		Ink.text(self, "!", at, 56)
	else:
		ItemArt.icon(self, threat[0], at, 24.0)
	Ink.text(self, Units.near(threat[1]), at + Vector2(0, r + 12), 24)


## Lines of rushing air around the edges. Few and faint at first, then more, longer and faster until the boost.
func _draw_slipstream() -> void:
	var share := maxf(_pull, _burst)
	if share < 0.02:
		return
	var middle := Vector2(size.x / 2.0, size.y * 0.52)
	var strong := share * share
	for i in LINES:
		# Each line joins in at its own moment. The order jumps around the circle, so they fill in evenly.
		var here := clampf(share * 1.5 - 0.6 * float(i * 7 % LINES) / LINES, 0.0, 1.0)
		if here <= 0.0:
			continue
		var angle := TAU * i / LINES + 0.4 * sin(i * 7.3)
		var run := fposmod(_rush + i * 0.37, 1.0)
		var way := Vector2(cos(angle) * 1.7, sin(angle))
		var from := middle + way * size.y * (0.37 - 0.09 * strong + 0.2 * run)
		var to := from + way * size.y * (0.06 + 0.2 * strong + 0.1 * _burst)
		var across := way.orthogonal().normalized() * (1.8 + 5.7 * strong)
		var tone := Color(0.72, 0.93, 1.0).lerp(Color.WHITE, strong)
		var seen := (0.35 + 0.6 * strong) * here * sin(run * PI)
		# Sharp toward the middle, wide and bright at the outside, with an ink edge to show up against the sky.
		var edge := across + across.normalized() * (1.0 + 2.5 * strong)
		draw_polygon(PackedVector2Array([from, to + edge, to - edge]), PackedColorArray([Color(Ink.DARK, 0.0), Color(Ink.DARK, seen * 0.55), Color(Ink.DARK, seen * 0.55)]))
		draw_polygon(PackedVector2Array([from, to + across, to - across]), PackedColorArray([Color(tone, 0.0), Color(tone, minf(seen * 1.4, 1.0)), Color(tone, minf(seen * 1.4, 1.0))]))


func _draw_hook(kart: KartSim) -> void:
	if kart.item != Race.Item.HOOK:
		return
	var label := controls.item_label()
	var target := race.hook_candidate(kart)
	if target < 0 and race.yank_candidate(kart) >= 0 and kart.rank == 1:
		Ink.text(self, "GRABS WHOEVER IS BEHIND", label, 28, Color(0.45, 1.0, 0.55), 8)
		return
	if target < 0 and kart.rank == 1:
		var gap := INF
		for other in race.karts:
			if other != kart and other.finish_time == 0.0:
				gap = minf(gap, kart.progress - other.progress)
		Ink.text(self, "NEAREST BEHIND: %s (MAX %s)" % [Units.near(gap), Units.near(Race.YANK_REACH)] if gap < 600.0 else "NOBODY BEHIND TO GRAB", label, 26, Color(0.85, 0.85, 0.9), 8)
		return
	if target < 0:
		var closest := INF
		for other in race.karts:
			if other != kart and other.finish_time == 0.0:
				var gap := race.track.ahead(kart.hit.dist, other.hit.dist)
				if gap > 0.0:
					closest = minf(closest, gap)
		Ink.text(self, "TOO FAR: %s (MAX %s)" % [Units.near(closest), Units.near(Race.HOOK_REACH)] if closest < 600.0 else "NOBODY AHEAD", label, 26, Color(0.85, 0.85, 0.9), 8)
		return
	var other := race.karts[target]
	Ink.text(self, "IN RANGE", label, 30, Color(0.45, 1.0, 0.55), 8)
	var spot := other.pos + Vector3.UP * 0.8
	if camera.is_position_behind(spot):
		return
	var at := camera.unproject_position(spot)
	var r := clampf(900.0 / maxf(camera.position.distance_to(spot), 1.0), 26.0, 90.0)
	var turn := Time.get_ticks_msec() * 0.002
	for k in 4:
		for layer: Array in [[11.0, Ink.DARK], [5.0, Color(0.45, 1.0, 0.55)]]:
			draw_arc(at, r, turn + k * PI / 2.0, turn + k * PI / 2.0 + 0.95, 10, layer[1], layer[0], true)
	Ink.text(self, Units.near(race.track.ahead(kart.hit.dist, other.hit.dist)), at - Vector2(0, r + 20), 24)
