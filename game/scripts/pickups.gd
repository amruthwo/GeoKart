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
			hazards.append(Vector3(spot, off + signf(off) * _spare(spot, signf(off)), 0.0))
		at += GROUP_SPACING
		group += 1
	waits.resize(coins.size())
	for spot in coins:
		coin_dists.append(spot.x)
	for spot in hazards:
		hazard_dists.append(spot.x)


## Real streets can be wider than other tracks. Hazards keep the same distance to the edge there.
func _spare(dist: float, side: float) -> float:
	if track.areas.is_empty():
		return 0.0
	var spare := 0.0
	while spare < 3.0:
		var at := track.surface_at(dist, side * (7.75 + spare))
		if track.off_street(Vector2(at.x, at.z)) > 0.0:
			break
		spare += 0.25
	return spare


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
