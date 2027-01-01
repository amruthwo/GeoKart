extends SceneTree
## Looks for ledges across the race: places where the road's height jumps from one step to the next.
## Usage: godot --headless --path . -s res://tests/inspect_ledges.gd -- [track ids, or files]

const STEP := 0.25
const MOST := 0.12       ## more than any slope climbs in a step


func _initialize() -> void:
	for id in OS.get_cmdline_user_args():
		var d: Variant = JSON.parse_string(Track.read(id if id.ends_with(".json") else "res://tracks/%s.json" % id))
		var name := id.get_file().get_basename()
		if not d is Dictionary or not d.get("real", {}).has("ground"):
			continue
		var ground := CityGround.unpack(d["real"]["ground"])
		ground.begin()
		var at := PackedVector2Array()
		for p: Array in d["points"]:
			at.append(Vector2(p[0], p[2]))
		var ledges := {}
		for street in ground.streets:
			if not street.race or street.apart:
				continue
			# Strips are smooth by themselves. It's the crossings between them that can go wrong.
			for part: Vector2 in [Vector2(0.0, street.level.x + 1.0), Vector2(street.long - street.level.y - 1.0, street.long)]:
				for m in range(-4, 5):
					var off := (street.half - 0.3) * m / 4.0
					var last := NAN
					var s := maxf(part.x, 0.0)
					while s <= minf(part.y, street.long):
						var p := street.at(s) + street.side(s) * off
						var y := ground.ground(p)
						if not is_nan(last) and absf(y - last) > MOST:
							_note(ledges, at, p, y - last)
						last = y
						s += STEP
		if not ledges.is_empty():
			print("LEDGES  %-14s %d across the road: %s" % [name, ledges.size(), ledges])
		else:
			print("LEDGES  %-14s 0" % name)
	quit()


func _note(ledges: Dictionary, at: PackedVector2Array, p: Vector2, jump: float) -> void:
	var best := 0
	for i in at.size():
		if at[i].distance_squared_to(p) < at[best].distance_squared_to(p):
			best = i
	var run := 0.0
	for i in best:
		run += at[i].distance_to(at[i + 1])
	var where := int(run / 10.0) * 10
	if absf(jump) > absf(ledges.get(where, 0.0)):
		ledges[where] = snappedf(jump, 0.01)
