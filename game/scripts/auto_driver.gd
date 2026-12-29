class_name AutoDriver
extends RefCounted
## Follows the centerline. Used by tests and the demo mode; CPU racers will grow from this.

var drifts := true


func drive(kart: KartSim, track: Track) -> KartInput:
	var input := KartInput.new()
	var target := track.point_at(kart.hit.dist + 9.0 + kart.speed * 0.35)
	var to := target - kart.pos
	var error := wrapf(atan2(-to.x, -to.z) - kart.travel, -PI, PI)
	input.steer = clampf(-error * 3.0, -1, 1)
	input.throttle = 1.0
	if drifts:
		input.drift = wants_drift(kart, track, error)
	return input


## Where the kart will be heading in this many seconds if the nose stays put. In a slide, and on wet or snowy
## roads, that's well past where it's heading now.
static func soon(kart: KartSim, seconds: float) -> float:
	var hold := kart.hold_of(kart.drift_dir != 0)
	return lerp_angle(kart.travel, kart.yaw, 1.0 - exp(-hold * seconds))


static func _bend(track: Track, from: float, to: float) -> float:
	return track.right_at(from).signed_angle_to(track.right_at(to), Vector3.UP)


## One long drift per corner: start when a real bend arrives, hold it, and let go as the road straightens.
## Tires take a moment to bite again after a slide, so on slippery roads all of that happens earlier.
func wants_drift(kart: KartSim, track: Track, error: float) -> bool:
	var here := kart.hit.dist
	var slide := kart.speed / kart.hold_of(false)   # meters until the kart follows its nose again
	var slip := 1.0 - minf(kart.hold_of(false) / 9.0, 1.0)   # 0 on a dry road
	var early := maxf(slide - kart.speed / 9.0, 0.0) * 0.7
	var bend := _bend(track, here + 3.0 + early, here + 34.0 + early)
	if kart.drift_dir != 0:
		# Left bends are positive and left drifts are -1. The nose shows where the kart ends up after letting go.
		var to := track.right_at(here + 6.0 + slide * 1.5)
		var over := wrapf(kart.yaw - atan2(-to.z, to.x), -PI, PI) * -kart.drift_dir
		return -bend * kart.drift_dir > 0.12 and -error * kart.drift_dir > -0.12 and over < lerpf(0.6, 0.35, slip)
	return absf(bend) > 0.55 and absf(error) > 0.16 and signf(bend) == signf(error) and kart.speed > KartSim.DRIFT_MIN_SPEED * 1.1
