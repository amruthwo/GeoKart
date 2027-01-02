extends SceneTree
## Looks for street surfaces that float over the race or lie under it, anywhere a kart can get to, on tracks made by CityMaker.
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
		var near := {}
		for cell: Vector2i in dots:
			for x in range(-5, 6):
				for y in range(-5, 6):
					near[cell + Vector2i(x, y)] = true
		var reach: float = track.real["arch"] + 6.0
		var found := {}
		var closest := {}
		var decks := ground.streets.filter(func(one: CityGround.Street) -> bool: return one.race and one.deck)
		for kind in 3:
			var v := ground.spots[kind]
			for i in range(0, v.size(), 3):
				# Upright faces, such as quay walls going down to the water, aren't driven on.
				if absf((v[i + 1] - v[i]).cross(v[i + 2] - v[i]).normalized().y) < 0.02:
					continue
				for u in 5:
					for w in 5 - u:
						var p := v[i] + (v[i + 1] - v[i]) * u / 4.0 + (v[i + 2] - v[i]) * w / 4.0
						if not near.has(Vector2i(floori(p.x / 4.0), floori(p.z / 4.0))) or track.past_wall(Vector2(p.x, p.z), 0.0) != Vector2.ZERO:
							continue
						var best := reach * reach
						var hit: Array = []
						var cell := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0))
						if not closest.has(cell):
							closest[cell] = _closest(dots, cell)
						for d: Array in closest[cell]:
							var far := Vector2(d[0].x - p.x, d[0].z - p.z).length_squared()
							if far < best:
								best = far
								hit = d
						if hit.is_empty():
							continue
						# The outside of a banked bend is higher than its middle, and that's how it should be.
						var race: float = hit[0].y + track.bank_at(hit[1]) * (p - hit[0]).dot(track.right_at(hit[1]))
						# Overpasses may cross above it, with room for a truck.
						if absf(p.y - race) > 0.45 and p.y < race + 5.5 and not _of_bridge(decks, p, race) and not (p.y < race and _below_tunnel(ground, p)):
							var at := int(hit[1] / 10.0) * 10
							if absf(p.y - race) > absf(found.get(at, 0.0)):
								found[at] = snappedf(p.y - race, 0.01)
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
		var loose := {}
		for l: Array in track.real["lines"]:
			for k in 5:
				var p := Vector3(l[2], l[3], l[4]).lerp(Vector3(l[5], l[6], l[7]), k / 4.0)
				var flat := Vector2(p.x, p.z)
				if track.past_wall(flat, 0.0) != Vector2.ZERO:
					continue
				var at := ground.ground(flat)
				if absf(p.y - at) > 0.25:
					for street in ground.streets:
						# Streets can lie above each other. Paint belongs to any one of them.
						var s := street.project(flat)
						if street.at(s).distance_to(flat) < street.half and s > street.level.x and s < street.long - street.level.y and absf(street.rise(s) - p.y) < absf(at - p.y):
							at = street.rise(s)
				if absf(p.y - at) > 0.25:
					var where := int(track.locate(p).dist / 20.0) * 20
					if absf(p.y - at) > absf(loose.get(where, 0.0)):
						loose[where] = snappedf(p.y - at, 0.01)
		# A street that joins the race shouldn't rise or drop steeply right at its edge. Behind a wall it may.
		var steps := {}
		var gates: Array = track.real["closures"].map(func(c: Array) -> Vector2: return Vector2(c[0], c[2]))
		for street in ground.streets:
			if street.race:
				continue
			for k in int(street.long / 3.0):
				var p := street.at(k * 3.0)
				var y := street.rise(k * 3.0)
				var hit := track.locate(Vector3(p.x, y, p.y))
				var c := track.point_at(hit.dist)
				var apart := Vector2(c.x, c.z).distance_to(p)
				if apart < street.row + 10.0 and gates.any(func(g: Vector2) -> bool: return g.distance_to(p) < 12.0) and absf(y - c.y) > 1.5 and absf(y - c.y) < 7.0 and not _of_bridge(decks, Vector3(p.x, y, p.y), c.y, 10.0):
					var where := int(hit.dist / 20.0) * 20
					if absf(y - c.y) > absf(steps.get(where, 0.0)):
						steps[where] = snappedf(y - c.y, 0.1)
		# A bridge over the race comes down to the ground, or goes on out of sight.
		var stubs := {}
		for street in ground.streets:
			if street.race or not street.deck:
				continue
			for s: float in [0.0, street.long]:
				var p := street.at(s)
				var up := street.rise(s) - ground.land_at(p)
				var hit := track.locate(Vector3(p.x, street.rise(s), p.y))
				var c := track.point_at(hit.dist)
				if up > 2.0 and Vector2(c.x, c.z).distance_to(p) < 60.0:
					stubs[int(hit.dist / 20.0) * 20] = snappedf(up, 0.1)
		if not stubs.is_empty():
			print("STUBS   %-14s bridges that end in the air: %s" % [id.get_file().get_basename(), stubs])
		if not steps.is_empty():
			print("STEPS   %-14s streets beside the race but off its height: %s" % [id.get_file().get_basename(), steps])
		if not loose.is_empty():
			print("PAINT   %-14s floats or lies buried at %s" % [id.get_file().get_basename(), loose])
		if not folds.is_empty():
			print("FOLDS   %-14s sidewalks fold at %s" % [id.get_file().get_basename(), folds.keys()])
		print("STREETS %-14s %d places off the race's height: %s" % [id.get_file().get_basename(), found.size(), found])
	quit()


## The dots that can be the nearest to a spot in this square.
func _closest(dots: Dictionary, cell: Vector2i) -> Array:
	var mid := (Vector2(cell) + Vector2(0.5, 0.5)) * 4.0
	var all := []
	var least := INF
	for x in range(-5, 6):
		for y in range(-5, 6):
			for d: Array in dots.get(cell + Vector2i(x, y), []):
				var far := Vector2(d[0].x, d[0].z).distance_to(mid)
				all.append([far, d])
				least = minf(least, far)
	return all.filter(func(a: Array) -> bool: return a[0] <= least + 5.7).map(func(a: Array) -> Array: return a[1])


## Whether a spot is the railing of one of the race's bridges, its underside, or something that passes below it.
## Only where the bridge itself is as high as the race: one at the wrong height still counts.
func _of_bridge(decks: Array, p: Vector3, race: float, beside := 1.0) -> bool:
	var flat := Vector2(p.x, p.z)
	for street: CityGround.Street in decks:
		var s := street.project(flat)
		var off := street.at(s).distance_to(flat)
		if off < street.row + beside and absf(street.rise(s) - race) < 0.45:
			if p.y < race - 0.9 or off > street.half and p.y < race + 1.3:
				return true
	return false


## Whether a spot is hillside under a tunnel's floor, which nobody sees or drives on.
func _below_tunnel(ground: CityGround, p: Vector3) -> bool:
	var flat := Vector2(p.x, p.z)
	for street in ground.streets:
		if street.tunnel:
			var s := street.project(flat)
			if s > 0.5 and s < street.long - 0.5 and street.at(s).distance_to(flat) < street.row + 3.0:
				return true
	return false
