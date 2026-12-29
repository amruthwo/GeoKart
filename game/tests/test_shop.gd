extends SceneTree
## godot --headless --path game -s res://tests/test_shop.gd

var _failed := 0


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed += int(not ok)


func _initialize() -> void:
	Shop.path = "user://test_shop.cfg"
	DirAccess.remove_absolute(Shop.path)
	# Coins saved by earlier versions carry over, and records stay put.
	var old := ConfigFile.new()
	old.set_value("coins", "bank", 700)
	old.set_value("best_lap", "Somewhere", 12.5)
	old.save(Shop.path)
	check(Updates.later("v0.10.0", "0.9.2") and Updates.later("v1.0", "0.99.99") and not Updates.later("v0.1.0", "0.1.0") and not Updates.later("0.1.9", "v0.2"), "newer versions are recognized")
	Shop.restore()
	check(Shop.bank == 700, "coins from before the shop are kept")
	check(Shop.buy(0, "graphic", 1) and Shop.bank == 450, "stripes cost 250")
	check(not Shop.buy(0, "graphic", 7) and Shop.bank == 450 and Shop.outfit(0)["graphic"] == 1, "things you can't afford change nothing")
	check(Shop.buy(3, "graphic", 1) and Shop.bank == 450, "graphics are bought once for every car")
	check(Shop.upgrade(0, 0) and Shop.bank == 300 and Shop.upgrade_price(0, 0) == 400, "upgrades get dearer")
	check(not Shop.upgrade(0, 0) and Shop.bank == 300, "and need enough coins")
	check(Shop.outfit(1)["ups"] == [0, 0, 0], "upgrades stay with one car")
	Shop.bank = 0
	Shop.owned = {}
	Shop.cars = {}
	Shop.restore()
	check(Shop.bank == 300 and Shop.has("graphic", 1) and Shop.outfit(0)["ups"][0] == 1, "everything is still there after a restart")
	old.load(Shop.path)
	check(old.get_value("best_lap", "Somewhere") == 12.5, "and so are lap records")
	Shop.bank = 99999
	for i in 9:
		Shop.upgrade(0, 0)
	check(Shop.upgrade_price(0, 0) == -1 and Garage.stats(0, Shop.outfit(0)["ups"])[0] <= 5.0, "stats top out at 5")
	var plain := KartSim.new()
	var tuned := KartSim.new()
	Garage.tune(plain, 0)
	Garage.tune(tuned, 0, [4, 4, 4])
	var edge := tuned.top_speed / plain.top_speed - 1.0
	check(edge > 0.04 and edge < 0.055, "a full speed upgrade is an edge, not a win (%.1f%%)" % (edge * 100.0))
	check(Shop.prize(1, 2) > Shop.prize(1, 0) and Shop.prize(1, 0) > Shop.prize(8, 0), "better places and harder rivals pay more")
	for car in Garage.CARS.size():
		var model: Node3D = (load("res://cars/%s.glb" % Garage.CARS[car]["body"]) as PackedScene).instantiate()
		Shop.dress(model, car, {"paint": 5, "rims": 6, "graphic": 7})
		var body := model.find_child("Body", true, false) as MeshInstance3D
		var wrapped := false
		for i in body.mesh.get_surface_count():
			wrapped = wrapped or body.get_surface_override_material(i) is ShaderMaterial
		if not wrapped:
			check(false, Garage.CARS[car]["name"] + " takes graphics")
		model.free()
	DirAccess.remove_absolute(Shop.path)
	quit(1 if _failed else 0)
