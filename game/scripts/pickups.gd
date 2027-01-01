class_name Pickups
extends RefCounted
## Coins and hazards on a track. Positions come from the track alone, so every device agrees on them.

const COIN_RESPAWN := 8.0
const COIN_REACH := 1.5
const HAZARD_REACH := 1.6
const GROUP_SPACING := 175.0
const GROUP_SIZE := 4

var track: Track
var coins := PackedVector3Array()    ## x: distance along the lap, y: sideways offset, z: height
var hazards := PackedVector3Array()
var waits := PackedFloat32Array()    ## seconds until each coin returns, 0 when it's there
var changed: Array[int] = []         ## coins taken or returned in the last step
var coin_dists := PackedFloat32Array()
var hazard_dists := PackedFloat32Array()


func _init(source: Track) -> void:
	track = source
	var group := 0
	var at := track.start + 70.0
	var last := (track.finish if track.open else track.length) - 40.0
	while at < last:
		# On a straight, rows weave from side to side or cut across the road. Around corners they show the best line.
		var side := 1.0 if group % 2 else -1.0
		var bend := track.right_at(at - 25.0).angle_to(track.right_at(at + 40.0))
		for i in GROUP_SIZE:
			var across: float = [side * 3.6, side * (i - 1.5) * 2.0, side * 3.2 * cos(i * 0.8)][group % 3]
			var best := track.line_at(at + i * 5.0)
			coins.append(Vector3(at + i * 5.0, snappedf(lerpf(across, best, clampf(bend * 2.5 - 0.5, 0.0, 1.0)), 0.1), 0.75))
		if group % 3 != 0 and at + 100.0 < last:
			# Where a good driver is on one side of the road, the hazard waits on the other.
			var spot := at + 95.0
			for ahead in range(80, 131, 10):
				if at + ahead < last and absf(track.line_at(at + ahead)) > absf(track.line_at(spot)) + 0.3:
					spot = at + ahead
			var best := track.line_at(spot)
			var off := -signf(best) * 4.0 if absf(best) > 1.5 else -side * (2.6 + 1.6 * (group % 3))
			_warn(spot, signf(off), at + 30.0, minf(at + 160.0, last))
		at += GROUP_SPACING
		group += 1
	waits.resize(coins.size())
	for spot in coins:
		coin_dists.append(spot.x)
	for spot in hazards:
		hazard_dists.append(spot.x)


const SIGHT := 70.0    ## hazards are in view from this far away

## Roads have blind corners and hilltops, and all kinds of widths. A hazard goes to the nearest spot that can
## be seen in time, close to the curb. Without one, there's no hazard.
func _warn(want: float, side: float, from: float, to: float) -> void:
	for k in 27:
		var spot := want + ceilf(k / 2.0) * 5.0 * (1.0 if k % 2 else -1.0)
		if spot < from or spot > to:
			continue
		# Nobody can dodge something and take a corner at the same time.
		if track.right_at(spot - 10.0).angle_to(track.right_at(spot + 40.0)) > 0.45:
			continue
		var here := _edge(spot, side)
		var there := _edge(spot, -side)
		if here + there < 13.0:
			continue
		for s: float in [side, -side]:
			var edge := here if s == side else there
			# Room to pass, and not in the middle of a crossing.
			if edge < 5.0 or edge > 11.0:
				continue
			var off := s * (edge - HAZARD_REACH - 0.8)
			if _in_sight(spot, off):
				hazards.append(Vector3(spot, off, 0.0))
				return


func _edge(dist: float, side: float) -> float:
	if track.areas.is_empty():
		return track.half_width
	var wide := 0.0
	var middle := track.point_at(dist)
	var way := track.right_at(dist)
	while wide < 14.0:
		var at := middle + way * (side * wide)
		if track.is_off_street(Vector2(at.x, at.z), at.y):
			break
		wide += 0.25
	return wide


func _in_sight(dist: float, off: float) -> bool:
	var top := track.surface_at(dist, off) + Vector3.UP * 0.5
	for back in range(20, int(SIGHT) + 1, 5):
		var eye := track.point_at(dist - back) + Vector3.UP * 2.2
		for k in range(1, 12):
			var line := eye.lerp(top, k / 12.0)
			var along := dist - back * (1.0 - k / 12.0)
			var middle := track.point_at(along)
			if middle.y > line.y:
				return false
			if track.areas.is_empty():
				if absf((line - middle).dot(track.right_at(along))) > track.half_width + track.verge:
					return false
			elif track.is_off_street(Vector2(line.x, line.z), line.y - 2.0, 0.5):
				return false
	return true


func place(spot: Vector3) -> Vector3:
	return track.surface_at(spot.x, spot.y) + Vector3.UP * spot.z


func step(kart: KartSim, dt: float) -> void:
	tick(dt)
	touch(kart)


## Brings coins back. Run once per step, before checking each kart.
func tick(dt: float) -> void:
	changed.clear()
	for i in coins.size():
		if waits[i] > 0.0:
			waits[i] -= dt
			if waits[i] <= 0.0:
				waits[i] = 0.0
				changed.append(i)


func touch(kart: KartSim) -> void:
	# Both lists run in order along the road, so only the few right here need a look.
	for i in range(coin_dists.bsearch(kart.hit.dist - COIN_REACH), coins.size()):
		if coin_dists[i] > kart.hit.dist + COIN_REACH:
			break
		if waits[i] <= 0.0 and _touches(kart, coins[i], COIN_REACH):
			kart.add_coin()
			waits[i] = COIN_RESPAWN
			changed.append(i)
	for i in range(hazard_dists.bsearch(kart.hit.dist - HAZARD_REACH), hazards.size()):
		if hazard_dists[i] > kart.hit.dist + HAZARD_REACH:
			break
		if _touches(kart, hazards[i], HAZARD_REACH):
			kart.take_hit()


func _touches(kart: KartSim, spot: Vector3, reach: float) -> bool:
	return absf(track.ahead(kart.hit.dist, spot.x)) < reach and absf(kart.hit.lateral - spot.y) < reach and kart.pos.y - kart.hit.height < 1.6
