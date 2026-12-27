extends SceneTree
## godot --headless --path game -s res://tests/test_streets.gd -- [track...]
## Checks the streets around every track: none block the race or reach into its tunnels, and next to none stop in midair.


## How many triangles have a part in the room karts have inside the race's tunnels.
func _inside(track: Track, side: SideRoads) -> int:
	var hidden := Ground.in_tunnel(track)
	if not hidden.has(1):
		return 0
	var wide := track.half_width + track.verge - 0.3
	var near := {}   # 16 m squares around the tunnels, with the samples close to each
	for i in track.size():
		if hidden[i]:
			var c := Vector2i(floori(track.centers[i].x / 16.0), floori(track.centers[i].z / 16.0))
			for x in range(-1, 2):
				for y in range(-1, 2):
					var key := c + Vector2i(x, y)
					if not near.has(key):
						near[key] = PackedInt32Array()
					near[key].append(i)
	var count := 0
	for chunk: SideRoads.Chunk in side.chunks.values():
		for t in range(0, chunk.spots.size(), 3):
			var a := chunk.spots[t]
			var b := chunk.spots[t + 1] - a
			var c := chunk.spots[t + 2] - a
			var n := clampi(ceili(maxf(b.length(), c.length()) / 1.5), 1, 40)
			var hit := false
			for u in n + 1:
				for v in n + 1 - u:
					var p := a + b * u / n + c * v / n
					for i: int in near.get(Vector2i(floori(p.x / 16.0), floori(p.z / 16.0)), PackedInt32Array()):
						var off := p - track.centers[i]
						var across := off.dot(track.rights[i])
						var along := absf(off.x * track.rights[i].z - off.z * track.rights[i].x)
						var up := off.y - track.banks[i] * across
						hit = hit or (along < Track.SPACING * 0.6 and absf(across) < wide and up > 0.4 and up < 5.6)
			count += int(hit)
	return count


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	var failures := 0
	for f in DirAccess.get_files_at("res://tracks"):
		var name := f.trim_suffix(".json")
		if not f.ends_with(".json") or (not only.is_empty() and not name in only):
			continue
		var track := Track.load_file("res://tracks/" + f)
		if track.city.get("streets", []).is_empty():
			continue
		var began := Time.get_ticks_msec()
		var side := SideRoads.make(track)
		var took := Time.get_ticks_msec() - began
		var blocked := 0
		var broken := 0
		var loose := 0
		for road in side.roads:
			for i in road.spots.size():
				broken += int(not road.spots[i].is_finite())
				var last: bool = i >= road.spots.size() - 2 and not road.cut[1].is_empty() or i == 0 and not road.cut[0].is_empty()
				if i < road.spots.size() - 1 and not last and side._blocks_race(road.spots[i], road.spots[i + 1], road.half[i]):
					blocked += 1
			for e in 2:
				var p := road.spots[0 if e == 0 else -1]
				var n: int = road.nodes[e]
				if (n < 0 or side._arms[n].size() == 1) and road.cut[e].is_empty() and not road.joined[e] and p.y - side._land(p) > 1.5:
					loose += 1
		var triangles := 0
		for chunk: SideRoads.Chunk in side.chunks.values():
			triangles += chunk.spots.size() / 3
			for p in chunk.spots:
				broken += int(not p.is_finite())
		var inside := _inside(track, side)
		var ok := inside == 0 and blocked == 0 and broken == 0 and loose <= 4 and side.roads.size() > 0
		failures += int(not ok)
		print("%s %s: %d roads, %d junctions, %d meet the race, %d end in midair, %d block it, %d in its tunnels, %d broken, %d triangles, %d ms" % ["PASS" if ok else "FAIL", name, side.roads.size(), side.pads.size(), side.mouths.size(), loose, blocked, inside, broken, triangles, took])
	print("FAILURES: ", failures)
	quit(int(failures > 0))
