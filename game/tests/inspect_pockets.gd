extends SceneTree
## Looks for places off to the side that a car can drive into on real streets, like a mouth between two barricades.
## Usage: godot --headless --path . -s res://tests/inspect_pockets.gd -- [track ids, or files]


func _initialize() -> void:
	for id in OS.get_cmdline_user_args():
		var track := Track.load_file(id if id.ends_with(".json") else "res://tracks/%s.json" % id)
		if track.areas.is_empty():
			continue
		var most := 0.0
		for a in track.areas:
			most = maxf(most, a.half + a.verge)
		# Everything near the middle of the road is fine.
		var fine := {}
		var reach := int(most + 1.5)
		for i in track.centers.size():
			var next := track.centers[track.step_index(i, 1, track.centers.size())]
			for k in 3:
				var c := track.centers[i].lerp(next, k / 3.0)
				for x in range(-reach, reach + 1):
					for y in range(-reach, reach + 1):
						if x * x + y * y <= reach * reach:
							fine[Vector2i(roundi(c.x) + x, roundi(c.z) + y)] = true
		var found := {}
		for i in range(0, track.centers.size(), 2):
			var c := track.centers[i]
			for x in range(-36, 37):
				for y in range(-36, 37):
					var p := Vector2i(roundi(c.x) + x, roundi(c.z) + y)
					if not fine.has(p):
						fine[p] = true
						if track.past_wall(Vector2(p), 0.8) == Vector2.ZERO:
							var spot := int(track.locate(Vector3(p.x, c.y, p.y)).dist / 20.0) * 20
							found[spot] = found.get(spot, 0) + 1
		var big := {}
		for spot: int in found:
			if found[spot] >= 12:
				big[spot] = found[spot]
		print("POCKETS %-14s %d%s" % [id.get_file().get_basename(), big.size(), "  square meters by distance: %s" % big if big else ""])
	quit()
