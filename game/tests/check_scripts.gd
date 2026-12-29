extends SceneTree
## Loads every script of an exported game, because some mistakes only stop those:
## godot --headless --main-pack build/check.pck -s game/tests/check_scripts.gd


func _initialize() -> void:
	var bad := 0
	var many := 0
	for folder: String in ["res://scripts", "res://scripts/maps"]:
		for file in ResourceLoader.list_directory(folder):
			if file.get_extension() == "gd":
				many += 1
				var script := load(folder.path_join(file)) as GDScript
				if script == null or not script.can_instantiate():
					bad += 1
					print("FAIL ", folder.path_join(file))
	print("%d scripts, %d don't load" % [many, bad])
	quit(int(bad > 0 or many < 50))
