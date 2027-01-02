class_name MapCanvas
extends Control
## A map to pan and zoom with fingers. Reports taps and, in drawing mode, the line a finger traces.
## Places are 0..1 across the whole world map, kept as plain floats because Vector2 is too coarse.

signal tapped(x: float, y: float)
signal drawn(line: Array)
signal drawn_over(on: Control)   ## for adding to the top layer

var store: GeoStore
var x := 0.5
var y := 0.36
var zoom := 2.0
var crosshair := false       ## a gamepad is in use
var aim := Vector2.ZERO      ## where on the screen its crosshair is
var drawing := false         ## one finger draws instead of moving the map
var stops: Array[Array] = []    ## [x, y]
var loop := true
var route: Array[Array] = []    ## [x, y] along the found way
var trace: Array[Array] = []
var _shown := {}
var _under := Node2D.new()
var _over := Control.new()
var _fingers := {}
var _moved := 0.0
var _pressed_at := 0
var _many := false           ## a second finger joined, so lifting isn't a tap
var _fly := []


func _ready() -> void:
	clip_contents = true
	add_child(_under)
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	resized.connect(refresh)


func _enter_tree() -> void:
	store.loaded.connect(_on_tile)


func _exit_tree() -> void:
	if is_instance_valid(store):
		store.loaded.disconnect(_on_tile)
		store.forget_viewer(get_instance_id())
	# The next map may have other tiles.
	for key: Vector3i in _shown:
		_shown[key].queue_free()
	_shown.clear()
	_fingers.clear()


func _on_tile(_key: Vector3i) -> void:
	refresh()


func span() -> float:
	return 512.0 * pow(2.0, zoom)


func to_screen(px: float, py: float) -> Vector2:
	return Vector2((px - x) * span(), (py - y) * span()) + size / 2.0


func go(px: float, py: float, z: float) -> void:
	_fly = []
	x = px
	y = clampf(py, 0.02, 0.98)
	zoom = clampf(z, 1.6, 17.0)
	refresh()


## Moves there smoothly when close, or at once when far.
func fly(px: float, py: float, z: float) -> void:
	if Vector2(px - x, py - y).length() * span() > 6000.0:
		go(px, py, z - 1.0)
	_fly = [px, py, z]


func _process(dt: float) -> void:
	if _fly.is_empty():
		return
	var k := 1.0 - exp(-7.0 * dt)
	var target := _fly
	go(lerpf(x, target[0], k), lerpf(y, target[1], k), lerpf(zoom, target[2], k))
	if absf(zoom - target[2]) > 0.01 or Vector2(target[0] - x, target[1] - y).length() * span() > 1.0:
		_fly = target


func refresh() -> void:
	var z := clampi(int(floorf(zoom + 0.25)), 0, GeoStore.DEEPEST)
	var n := 1 << z
	var half := size / 2.0 / span()
	var wanted: Array[Vector3i] = []
	for ty in range(maxi(int((y - half.y) * n), 0), mini(int((y + half.y) * n), n - 1) + 1):
		for tx in range(maxi(int((x - half.x) * n), 0), mini(int((x + half.x) * n), n - 1) + 1):
			wanted.append(Vector3i(tx, ty, z))
	wanted.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		return Vector2((a.x + 0.5) / n - x, (a.y + 0.5) / n - y).length_squared() < Vector2((b.x + 0.5) / n - x, (b.y + 0.5) / n - y).length_squared())
	store.look_at_tiles(wanted, get_instance_id())
	# Show what's there: the right tiles, with blurrier ones underneath until they arrive.
	var show := {}
	for key in wanted:
		var at := key
		while not store.tiles.has(at) and at.z > 0:
			at = Vector3i(at.x >> 1, at.y >> 1, at.z - 1)
		if store.tiles.has(at):
			show[at] = true
	for key: Vector3i in _shown.keys():
		if not show.has(key):
			_shown[key].queue_free()
			_shown.erase(key)
	for key: Vector3i in show:
		if not _shown.has(key):
			var node := MeshInstance2D.new()
			node.mesh = store.tiles[key]["mesh"]
			node.set_meta("zoom", key.z)
			_under.add_child(node)
			# Sharper tiles go on top of blurrier ones.
			for i in _under.get_child_count():
				if int(_under.get_child(i).get_meta("zoom")) > key.z:
					_under.move_child(node, i)
					break
			_shown[key] = node
		var node: MeshInstance2D = _shown[key]
		var m := float(1 << key.z)
		node.position = to_screen(key.x / m, key.y / m)
		node.scale = Vector2.ONE * span() / m / MapArt.SIZE
	_over.queue_redraw()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), MapArt.LAND)


func _screen_line(places: Array[Array]) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in places:
		var at := to_screen(p[0], p[1])
		if out.is_empty() or out[-1].distance_squared_to(at) > 4.0:
			out.append(at)
	return out


## The stop whose pin is at this place on the map, or -1.
func pin_at(x: float, y: float) -> int:
	var at := to_screen(x, y)
	for i in range(stops.size() - 1, -1, -1):
		if (to_screen(stops[i][0], stops[i][1]) - Vector2(0, 40)).distance_to(at) < 30.0:
			return i
	return -1


func _draw_over() -> void:
	_draw_names()
	var line := _screen_line(route)
	if line.size() > 1:
		if loop:
			line.append(line[0])
		_over.draw_polyline(line, Ink.DARK, 17.0, true)
		_over.draw_polyline(line, Color(1.0, 0.25, 0.45), 10.0, true)
	var ink := _screen_line(trace)
	if ink.size() > 1:
		_over.draw_polyline(ink, Color(0.35, 0.2, 0.95, 0.75), 9.0, true)
	for i in stops.size():
		var at := to_screen(stops[i][0], stops[i][1])
		var last := not loop and i == stops.size() - 1 and i > 0
		var color := Color(0.15, 0.72, 0.35) if i == 0 else (Color(0.95, 0.25, 0.4) if last else Color(1.0, 0.68, 0.1))
		var head := at - Vector2(0, 40)
		_over.draw_colored_polygon(PackedVector2Array([at, head + Vector2(-19, 13), head + Vector2(19, 13)]), Ink.DARK)
		_over.draw_circle(head, 25, Ink.DARK)
		_over.draw_circle(head, 20, color)
		Ink.text(_over, "GO" if i == 0 else ("END" if last else str(i + 1)), head, 20 if i == 0 or last else 26)
	drawn_over.emit(_over)


func _draw_names() -> void:
	var taken: Array[Rect2] = []
	var found := []
	var rank := ["continent", "country", "city", "state", "town", "suburb", "quarter", "village", "neighbourhood"]
	for key: Vector3i in _shown:
		var m := float(1 << key.z)
		for f: Array in (store.tiles[key]["tile"] as GeoTile).layers.get("place", []) if store.tiles.has(key) else []:
			var r := rank.find(f[1].get("class", ""))
			if f[0] != 1 or r < 0 or (r > 4 and zoom < 12.0) or (r < 2 and zoom > 6.0):
				continue
			var p: Vector2 = f[2][0][0] / GeoTile.EXTENT
			found.append([r, to_screen((key.x + p.x) / m, (key.y + p.y) / m), GeoTile.loud(GeoTile.name_of(f[1]), x, y), 30 if r < 3 else 22, Color(0.32, 0.16, 0.45)])
		if zoom > 14.9 and store.tiles.has(key):
			for f: Array in (store.tiles[key]["tile"] as GeoTile).layers.get("transportation_name", []):
				var line: PackedVector2Array = f[2][0]
				var p := line[line.size() / 2] / GeoTile.EXTENT
				found.append([10, to_screen((key.x + p.x) / m, (key.y + p.y) / m), GeoTile.loud(GeoTile.name_of(f[1]), x, y), 18, Color(0.4, 0.34, 0.4)])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var count := 0
	for n: Array in found:
		var at: Vector2 = n[1]
		if n[2] == "" or not Rect2(Vector2.ZERO, size).grow(-10).has_point(at):
			continue
		var wide := Ink.FONT.get_string_size(n[2], HORIZONTAL_ALIGNMENT_LEFT, -1, n[3]).x
		var box := Rect2(at - Vector2(wide / 2 + 8, 20), Vector2(wide + 16, 40))
		if taken.any(func(o: Rect2) -> bool: return o.intersects(box)):
			continue
		taken.append(box)
		_over.draw_string_outline(Ink.FONT, at + Vector2(-wide / 2, 9), n[2], HORIZONTAL_ALIGNMENT_LEFT, -1, n[3], 9, Color(1, 1, 1, 0.9))
		_over.draw_string(Ink.FONT, at + Vector2(-wide / 2, 9), n[2], HORIZONTAL_ALIGNMENT_LEFT, -1, n[3], n[4])
		count += 1
		if count > 34:
			break


## Moves the crosshair, dragging the map along when it reaches the edge. In pixels.
func move_aim(by: Vector2) -> void:
	if by == Vector2.ZERO:
		return
	var room := Rect2(Vector2.ZERO, size).grow(-24.0)
	var to := aim + by
	aim = to.clamp(room.position, room.end)
	if to != aim:
		slide(to - aim)
	_stretch()


## Moves the map under the crosshair.
func slide(by: Vector2) -> void:
	if by != Vector2.ZERO:
		go(x + by.x / span(), y + by.y / span(), zoom)
		_stretch()


func zoom_aim(closer: float) -> void:
	if closer != 0.0:
		_fly = []
		_pinch(aim, aim, pow(2.0, closer))


## Keeps a line being drawn up with the crosshair.
func _stretch() -> void:
	if crosshair and not trace.is_empty():
		trace.append(_place(aim))
		_over.queue_redraw()


## Presses the spot under the crosshair, or starts and ends a drawn line there.
func press_aim(down: bool) -> void:
	var p := _place(aim)
	if not drawing:
		if down:
			tapped.emit(p[0], p[1])
		return
	if down:
		trace = [p]
	elif not trace.is_empty():
		var line := trace
		trace = []
		if line.size() > 5:
			drawn.emit(line)
	_over.queue_redraw()


func _place(at: Vector2) -> Array:
	var p := (at - size / 2.0)
	return [x + p.x / span(), y + p.y / span()]


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_fly = []
			_fingers[event.index] = event.position
			if _fingers.size() == 1:
				_moved = 0.0
				_many = false
				_pressed_at = Time.get_ticks_msec()
				if drawing:
					trace = [_place(event.position)]
			else:
				_many = true
				trace = []
		elif _fingers.has(event.index):
			_fingers.erase(event.index)
			if _fingers.is_empty() and not _many:
				var line := trace
				trace = []
				if drawing and _moved > 60.0:
					drawn.emit(line)
				elif not drawing and _moved < 16.0 and Time.get_ticks_msec() - _pressed_at < 600:
					var p := _place(event.position)
					tapped.emit(p[0], p[1])
				_over.queue_redraw()
		accept_event()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var old: Vector2 = _fingers[event.index]
		_fingers[event.index] = event.position
		_moved += old.distance_to(event.position)
		if _fingers.size() == 1:
			if drawing and not _many:
				trace.append(_place(event.position))
				_over.queue_redraw()
			elif not drawing:
				go(x - (event.position.x - old.x) / span(), y - (event.position.y - old.y) / span(), zoom)
		elif _fingers.size() == 2:
			var other := Vector2.ZERO
			for id: int in _fingers:
				if id != event.index:
					other = _fingers[id]
			_pinch((old + other) / 2.0, (event.position + other) / 2.0, event.position.distance_to(other) / maxf(old.distance_to(other), 1.0))
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_pinch(event.position, event.position, 1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2)
		accept_event()


## Keeps the place that was under the fingers under the fingers.
func _pinch(from: Vector2, to: Vector2, by: float) -> void:
	var p := _place(from)
	zoom = clampf(zoom + log(by) / log(2.0), 1.6, 17.0)
	go(p[0] - (to.x - size.x / 2.0) / span(), p[1] - (to.y - size.y / 2.0) / span(), zoom)
