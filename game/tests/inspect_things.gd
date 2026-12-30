extends SceneTree
## Looks for trees and other things that stand on the road, in the scenery as it is drawn, and for copies with a
## broken position: a single one makes the whole batch around it vanish at some angles.
## Needs a screen: without one, Godot forgets where copies stand.
## Usage: godot --path . -s res://tests/inspect_things.gd -- [track ids, or files of custom maps]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = PackedStringArray((load("res://scripts/main.gd") as GDScript).TRACKS)
	for id in ids:
		var track := Track.load_file(id if id.ends_with(".json") else "res://tracks/%s.json" % id)
		var view: TrackView
		match track.city.get("theme", ""):
			"custom": view = CustomView.new()
			"country": view = CountryView.new()
			"real": view = RealView.new()
			_: continue
		root.add_child(view)
		view.build(track)
		var said := {}
		var broken := 0
		for node: MultiMeshInstance3D in view.find_children("*", "MultiMeshInstance3D", true, false):
			var mm := node.multimesh
			for k in mm.instance_count:
				broken += int(not mm.get_instance_transform(k).is_finite())
			var box := mm.mesh.get_aabb()
			if box.size.y < 0.9:
				continue
			for k in mm.instance_count:
				var at := node.global_transform * mm.get_instance_transform(k)
				var spot := _on(track, at, at * box)
				if spot != "":
					said["%s, %.0f m tall" % [spot, (at * box).size.y]] = true
		print("THINGS %-16s %d on the road%s%s" % [id.get_file().get_basename(), said.size(), ": " if said else "", "; ".join(said.keys().slice(0, 8))])
		if broken > 0:
			print("THINGS %-16s %d BROKEN POSITIONS" % [id.get_file().get_basename(), broken])
		view.free()
	quit()


## Where on the road something stands, or nothing.
func _on(track: Track, at: Transform3D, box: AABB) -> String:
	var p := Vector2(at.origin.x, at.origin.z)
	if not track.areas.is_empty() and track.past_wall(p, 0.7) != Vector2.ZERO:
		return ""     # at the edge of a real street or beyond it, where no kart gets to
	for i in track._in_square(p):
		var c := track.centers[i]
		var way := p - Vector2(c.x, c.z)
		var right := Vector2(track.rights[i].x, track.rights[i].z)
		var out := way.dot(right)
		if absf(way.cross(right)) > 1.6 or absf(out) > track.half_width + track.verge - 0.6:
			continue
		var road := c.y + track.banks[i] * out
		# Pillars end below the road, and things over tunnels and on bridges above it are fine.
		if box.position.y < road + 3.5 and box.end.y > road + 0.6 and box.size.y > 0.9:
			return "%d m, %.1f m to the side, %.1f m up" % [track.dists[i], out, box.position.y - road]
	return ""
