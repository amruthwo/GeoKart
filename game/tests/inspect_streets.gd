extends SceneTree
## Looks for street surfaces that float over the race or lie under it, on tracks made by CityMaker.
## Usage: godot --headless --path . -s res://tests/inspect_streets.gd -- [track ids, or files]


func _initialize() -> void:
	for id in OS.get_cmdline_user_args():
		var track := Track.load_file(id if id.ends_with(".json") else "res://tracks/%s.json" % id)
		if not track.real.has("ground"):
			continue
		var ground := CityGround.unpack(track.real["ground"])
		ground.begin()
		ground.work(INF)
		# Dots along the lap every half meter, by square.
		var dots := {}
		for i in track.centers.size() - 1:
			for k in 4:
				var p := track.centers[i].lerp(track.centers[i + 1], k / 4.0)
				CityGround._into(dots, Rect2(p.x, p.z, 0, 0), 4.0, [p, track.dists[i]])
		var reach: float = track.real["arch"] - 0.9
		var found := {}
		for kind in 3:
			var v := ground.spots[kind]
			for i in range(0, v.size(), 3):
				for u in 5:
					for w in 5 - u:
						var p := v[i] + (v[i + 1] - v[i]) * u / 4.0 + (v[i + 2] - v[i]) * w / 4.0
						var best := reach * reach
						var hit: Array = []
						var cell := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0))
						for x in range(-3, 4):
							for y in range(-3, 4):
								for d: Array in dots.get(cell + Vector2i(x, y), []):
									var far := Vector2(d[0].x - p.x, d[0].z - p.z).length_squared()
									if far < best:
										best = far
										hit = d
						if not hit.is_empty() and absf(p.y - hit[0].y) > 0.45:
							var at := int(hit[1] / 10.0) * 10
							if absf(p.y - hit[0].y) > absf(found.get(at, 0.0)):
								found[at] = snappedf(p.y - hit[0].y, 0.01)
		# On the inside of a bend tighter than the street is wide, the sidewalk folds over itself.
		var folds := {}
		for street in ground.streets:
			if not street.race:
				continue
			for k in maxi(int((street.long - 12.0) / 3.0), 0):
				var one := street.at(k * 3.0 + 6.0) - street.at(k * 3.0)
				var two := street.at(k * 3.0 + 12.0) - street.at(k * 3.0 + 6.0)
				if 6.0 / maxf(absf(one.angle_to(two)), 0.001) < street.row + 1.0:
					var hit := track.locate(Vector3(street.at(k * 3.0 + 6.0).x, street.rise(k * 3.0 + 6.0), street.at(k * 3.0 + 6.0).y))
					folds[int(hit.dist / 20.0) * 20] = true
		if not folds.is_empty():
			print("FOLDS   %-14s sidewalks fold at %s" % [id.get_file().get_basename(), folds.keys()])
		print("STREETS %-14s %d places off the race's height: %s" % [id.get_file().get_basename(), found.size(), found])
	quit()
