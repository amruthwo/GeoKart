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


func _init(source: Track) -> void:
	track = source
	var group := 0
	var at := 70.0
	while at < track.length - 40.0:
		# Rows weave from side to side, or cut across the road.
		var side := 1.0 if group % 2 else -1.0
		for i in GROUP_SIZE:
			var across: float = [side * 3.6, side * (i - 1.5) * 2.0, side * 3.2 * cos(i * 0.8)][group % 3]
			coins.append(Vector3(at + i * 5.0, across, 0.75))
		if group % 3 != 0 and at + 100.0 < track.length - 40.0:
			hazards.append(Vector3(at + 95.0, -side * (2.6 + 1.6 * (group % 3)), 0.0))
		at += GROUP_SPACING
		group += 1
	waits.resize(coins.size())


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
	for i in coins.size():
		if waits[i] <= 0.0 and _touches(kart, coins[i], COIN_REACH):
			kart.add_coin()
			waits[i] = COIN_RESPAWN
			changed.append(i)
	for spot in hazards:
		if _touches(kart, spot, HAZARD_REACH):
			kart.take_hit()


func _touches(kart: KartSim, spot: Vector3, reach: float) -> bool:
	var ahead := absf(kart.hit.dist - spot.x)
	ahead = minf(ahead, track.length - ahead)
	return ahead < reach and absf(kart.hit.lateral - spot.y) < reach and kart.pos.y - kart.hit.height < 1.6
