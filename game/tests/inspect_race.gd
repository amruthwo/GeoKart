extends SceneTree
## Computer racers drive every track. Reports the ones who get stuck, places where they keep hitting walls, and who doesn't finish.
## Usage: godot --headless --path . -s res://tests/inspect_race.gd -- [track ids, or files of custom maps]

const LEVEL := 3


func _initialize() -> void:
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = PackedStringArray((load("res://scripts/main.gd") as GDScript).TRACKS)
	for id in ids:
		_drive(id)
	quit()


func _drive(id: String) -> void:
	var track := Track.load_file(id if id.ends_with(".json") else "res://tracks/%s.json" % id)
	var race := Race.new(track, [0, 1, 2, 3, 4, 5] as Array[int], 1, 7)
	var drivers: Array[CpuDriver] = []
	for i in race.karts.size():
		drivers.append(CpuDriver.new(race, LEVEL, 40 + i))
	var most := int(track.length / 9.0 + 60.0) * 60
	var steps := 0
	var still := PackedInt32Array()
	still.resize(race.karts.size())
	var stuck := {}
	var walls := {}
	while race.karts.any(func(k: KartSim) -> bool: return k.lap < 1) and steps < most:
		var inputs: Array[KartInput] = []
		for i in race.karts.size():
			inputs.append(drivers[i].drive(race.karts[i], track))
		var before: Array = race.karts.map(func(k: KartSim) -> int: return k.wall_hits)
		race.step(inputs, 1.0 / 60.0)
		steps += 1
		for i in race.karts.size():
			var k := race.karts[i]
			var spot := int(k.hit.dist / 50.0) * 50
			still[i] = still[i] + 1 if absf(k.speed) < 2.0 and steps > 400 and k.lap < 1 else 0
			if still[i] == 180:
				stuck[spot] = stuck.get(spot, 0) + 1
			if k.wall_hits > before[i]:
				walls[spot] = walls.get(spot, 0) + 1
	var often := {}
	for spot: int in walls:
		if walls[spot] >= 4:
			often[spot] = walls[spot]
	var out := race.karts.filter(func(k: KartSim) -> bool: return k.lap < 1).size()
	id = id.get_file().get_basename() if id.ends_with(".json") else id
	print("RACE %-15s %5.1f s, %3.0f km/h%s%s%s" % [id, steps / 60.0, track.length / steps * 60.0 * 3.6,
		", %d DON'T FINISH" % out if out else "", ", STUCK near %s" % stuck if stuck else "", ", walls near %s" % often if often else ""])
