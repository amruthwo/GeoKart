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


## One long drift per corner: start when a real bend arrives, hold it, and let go as the road straightens.
func wants_drift(kart: KartSim, track: Track, error: float) -> bool:
	var bend := track.right_at(kart.hit.dist + 3.0).signed_angle_to(track.right_at(kart.hit.dist + 34.0), Vector3.UP)
	if kart.drift_dir != 0:
		# Left bends are positive and left drifts are -1.
		return -bend * kart.drift_dir > 0.12 and -error * kart.drift_dir > -0.12
	return absf(bend) > 0.55 and absf(error) > 0.16 and signf(bend) == signf(error) and kart.speed > KartSim.DRIFT_MIN_SPEED * 1.1
