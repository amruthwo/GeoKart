class_name Assist
extends RefCounted
## Steering help: follows the bends and keeps karts off the edges, while the player still picks the line.


## What to steer, given what the player asked for. Letting go follows the road in the current lane.
static func steer(kart: KartSim, track: Track, wanted: float) -> float:
	if kart.hit_time > 0.0 or not kart.grounded:
		return wanted
	var edge := track.half_width - 1.4
	var lane := clampf(kart.hit.lateral + wanted * 5.0, -edge, edge)
	var ahead := kart.hit.dist + 7.0 + maxf(kart.speed, 0.0) * 0.3
	var to := track.point_at(ahead) + track.right_at(ahead) * lane - kart.pos
	var error := wrapf(atan2(-to.x, -to.z) - kart.travel, -PI, PI)
	var guide := clampf(-error * 3.0, -1.0, 1.0)
	if kart.drift_dir != 0:
		# Drifts keep their own feel. This only opens one up before it runs off the inside, or tightens it before the outside.
		var room := edge - absf(kart.hit.lateral)
		return lerpf(guide, wanted, clampf(room / 3.0, 0.35, 0.8))
	return clampf(guide + wanted * 0.35, -1.0, 1.0)
