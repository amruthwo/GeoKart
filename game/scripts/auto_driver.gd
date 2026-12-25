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
		input.drift = absf(error) > (0.06 if kart.drift_dir != 0 else 0.2)
		if kart.drift_dir != 0 and signf(-error) != kart.drift_dir:
			input.drift = false
	return input
