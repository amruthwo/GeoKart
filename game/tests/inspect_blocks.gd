extends SceneTree
## Buildings are built on several cores at once. This builds the same ones 25 times from a fresh start and compares:
##   godot --path . --resolution 320x240 -s res://tests/inspect_blocks.gd -- realrio tokyo
func _initialize() -> void:
	for id: String in OS.get_cmdline_user_args():
		var t := Track.load_file("res://tracks/%s.json" % id); var v: Node3D = RealView.new() if t.city.get("theme") == "real" else CustomView.new()
		v.build(t); get_root().add_child(v); var first := 0
		for r in 25:
			t._squares.clear()
			if v is RealView and v._streets: v._streets._known.clear()
			var from := v.get_child_count(); v._build_buildings(); var a := []
			for c in v.get_children().slice(from):
				if c is MeshInstance3D: a.append(hash(c.mesh.surface_get_arrays(0)))
				v.remove_child(c); c.free()
			if r == 0: first = hash(a)
			elif hash(a) != first: print("BLOCKS differ ", id, " ", r)
		print("BLOCKS the same every time ", id); v.free()
	quit()
