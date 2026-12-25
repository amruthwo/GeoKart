extends SceneTree
## godot --headless --path game -s res://tests/balance.gd -- <track> <seed>
## Races mixed grids of CPU drivers and reports how each car does: average place, and lap time alone.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var track := Track.load_file("res://tracks/%s.json" % args[0])
	CpuDriver.banding = false
	var places := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args[1])
	for g in (int(args[2]) if args.size() > 2 else 6):
		var cars: Array[int] = []
		var pool := range(Garage.CARS.size())
		while cars.size() < 8:
			cars.append(pool.pop_at(rng.randi() % pool.size()))
		var race := Race.new(track, cars, 2, rng.randi())
		var drivers: Array[CpuDriver] = []
		for i in 8:
			drivers.append(CpuDriver.new(race, 2, rng.randi()))
		while race.time < 260.0 and race.karts.any(func(k: KartSim) -> bool: return k.finish_time == 0.0):
			var inputs: Array[KartInput] = []
			for i in 8:
				inputs.append(drivers[i].drive(race.karts[i], track))
			race.step(inputs, 1.0 / 60)
		for i in 8:
			places[cars[i]] = places.get(cars[i], []) + [race.karts[i].rank]
	for c in Garage.CARS.size():
		var race := Race.new(track, [c] as Array[int], 2, 1)
		var driver := AutoDriver.new()
		driver.drifts = true
		race.karts[0].coins = 5
		while race.karts[0].finish_time == 0.0 and race.time < 260.0:
			race.step([driver.drive(race.karts[0], track)] as Array[KartInput], 1.0 / 60)
		print("BAL ", c, " ", race.time, " ", places.get(c, []))
	quit()
