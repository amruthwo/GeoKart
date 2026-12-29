class_name MapPicture
extends RefCounted
## A picture of the real map with a track's route on it, for cards.

const PATIENCE := 12000      ## milliseconds to wait for the map


## Null when the map can't be reached. The route stays above "below", the part at the bottom that is written over.
static func take(tree: SceneTree, data: Dictionary, size: Vector2i, below: float) -> Texture2D:
	var route := TrackShelf.on_map(data)
	if route.size() < 2:
		return null
	var low := [1.0, 1.0]
	var high := [0.0, 0.0]
	for p in route:
		for k in 2:
			low[k] = minf(low[k], p[k])
			high[k] = maxf(high[k], p[k])
	var view := SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var store := GeoStore.new()
	var canvas := MapCanvas.new()
	canvas.store = store
	canvas.size = size
	canvas.loop = not data["open"]
	canvas.route = route
	canvas.stops.assign([route[0]] if canvas.loop else [route[0], route[-1]])
	view.add_child(store)
	view.add_child(canvas)
	tree.root.add_child(view)
	# As close as fits, with room above for the pins.
	const ABOVE := 84.0
	const ASIDE := 60.0
	var zoom := minf(log((size.x - ASIDE * 2.0) / maxf(high[0] - low[0], 1e-9) / 512.0), log((size.y - ABOVE - below - 24.0) / maxf(high[1] - low[1], 1e-9) / 512.0)) / log(2.0)
	canvas.go((low[0] + high[0]) / 2.0, (low[1] + high[1]) / 2.0, minf(zoom, 16.0))
	canvas.go(canvas.x, canvas.y + (below + 24.0 - ABOVE) / 2.0 / canvas.span(), canvas.zoom)
	var end := Time.get_ticks_msec() + PATIENCE
	var whole := false
	while not whole and Time.get_ticks_msec() < end:
		await tree.process_frame
		whole = store._wanted.size() > 0 and store._wanted.all(func(key: Vector3i) -> bool: return store.tiles.has(key))
	var out: Texture2D = null
	if whole:
		canvas.refresh()
		await tree.process_frame
		await tree.process_frame
		await RenderingServer.frame_post_draw
		out = ImageTexture.create_from_image(view.get_texture().get_image())
	view.queue_free()
	return out
