class_name MapMaker
extends Control
## The screen for making a track anywhere in the world: tap a start and finish, tap stops, or draw.

signal closed
signal race_pressed(id: String)

enum Way { A_TO_B, STOPS, DRAW }
const WAY_NAMES: Array[String] = ["A TO B", "STOPS", "DRAW"]
const HINTS: Array[String] = ["TAP A START, THEN A FINISH. TAP AGAIN TO STEER THE ROUTE", "TAP PLACES TO DRIVE THROUGH. WE'LL FIND THE WAY ROUND", "DRAG A FINGER ALONG THE STREETS. END WHERE YOU STARTED FOR A LOOP"]
const PAD_HINTS: Array[String] = ["A: MARK THE START, THEN THE FINISH", "A: ADD A STOP. WE'LL FIND THE WAY ROUND", "HOLD A AND MOVE ALONG THE STREETS. END WHERE YOU STARTED FOR A LOOP"]
const LOOKS: Array[String] = ["day", "sunset", "night"]
const RED := Color(0.95, 0.25, 0.4)
const GREEN := Color(0.15, 0.72, 0.35)
const PURPLE := Color(0.27, 0.18, 0.52)
const MAX_TILES := 44
const MOST_TILES := 72       ## when the road takes a long way round
const REACHES: Array[float] = [1.25, 2.3, 3.6]     ## how far to both sides of the straight line streets are loaded, in tiles. The next one when there's no way.
const L2 := 15 as JoyButton     ## how Android reports triggers that are only buttons
const R2 := 16 as JoyButton

var way := Way.STOPS
var store := GeoStore.new()
var canvas := MapCanvas.new()
var _tabs: Array[InkButton] = []
var _build: InkButton
var _undo: InkButton
var _clear: InkButton
var _search := LineEdit.new()
var _hint := ""
var _hint_until := 0
var _place := ""
var _stops: Array[Array] = []
var _past: Array = []       ## the stops before each tap, for undo
var _line: Array = []          ## what was drawn, thinned out
var _net: RoadNet
const SCENERY := 400.0      ## meters around a city race that need a map
var _net_keys: Array[Vector2i] = []
var _route := {}
var _busy := ""                ## what is being worked on
var _maker: TrackMaker
var _city: CityMaker             ## builds instead of _maker where the lap runs through a city
var _task := -1
var _ticket := 0               ## so late answers to old questions are ignored
var _card: Control
var _title: LineEdit
var _made := {}
var _made_id := ""
var _held := 0.0              ## how long the D-pad has been down
var _pad := false              ## a gamepad is being used
var _redo := {}                ## an older track being rebuilt: {"id", "name", "look"}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	add_child(store)
	store.trouble.connect(_say)
	canvas.store = store
	canvas.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(canvas)
	canvas.tapped.connect(_tap)
	canvas.drawn.connect(_draw_done)
	var spot := ConfigFile.new()
	spot.load("user://settings.cfg")
	var last: Array = spot.get_value("maps", "spot", [0.1597, 0.3866, 3.4])
	canvas.go.call_deferred(last[0], last[1], last[2])

	add_child(InkButton.make("BACK", Rect2(28, 24, 120, 58), PURPLE, close))
	_search.position = Vector2(176, 24)
	_search.size = Vector2(330, 58)
	_search.placeholder_text = "FIND A PLACE"
	_search.add_theme_font_size_override("font_size", 28)
	for state: String in ["normal", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color.WHITE
		box.border_color = Ink.DARK if state == "normal" else RED
		box.set_border_width_all(4)
		box.set_corner_radius_all(10)
		box.content_margin_left = 16
		_search.add_theme_stylebox_override(state, box)
	_search.add_theme_color_override("font_color", Ink.DARK)
	_search.add_theme_color_override("caret_color", Ink.DARK)
	_search.add_theme_color_override("font_placeholder_color", Color(Ink.DARK, 0.5))
	_search.text_submitted.connect(_find)
	add_child(_search)
	for i in 3:
		var tab := InkButton.make(WAY_NAMES[i], Rect2(0, 24, 136, 58), PURPLE, set_way.bind(i as Way), InkButton.Look.PLATE, 30)
		_tabs.append(tab)
		add_child(tab)
	_undo = InkButton.make("UNDO", Rect2(0, 0, 118, 56), PURPLE, undo, InkButton.Look.PLATE, 28)
	_clear = InkButton.make("CLEAR", Rect2(0, 0, 118, 56), PURPLE, clear, InkButton.Look.PLATE, 28)
	_build = InkButton.make("BUILD!", Rect2(0, 0, 210, 210), GREEN, build, InkButton.Look.BADGE, 54)
	for b: InkButton in [_undo, _clear, _build]:
		add_child(b)
	var top := Control.new()
	top.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.draw.connect(_draw_top.bind(top))
	add_child(top)
	resized.connect(_arrange)
	_arrange()
	set_way(way)
	set_process(true)


func _arrange() -> void:
	for i in 3:
		_tabs[i].position.x = size.x - 480 + i * 154
	_build.position = size - Vector2(236, 244)
	_undo.position = Vector2(size.x - 380, size.y - 170)
	_clear.position = Vector2(size.x - 380, size.y - 98)


## Gamepads get a crosshair that works like a finger, on the map and on the buttons.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		_set_pad(false)
		return
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		_set_pad(true)
	if not event is InputEventJoypadButton:
		if _pad and event is InputEventJoypadMotion and _card == null:
			accept_event()   # so the stick doesn't also walk through the buttons
		return
	_set_pad(true)
	if _card:
		if event.pressed and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_BACK]:
			for b in _card.get_children():
				if b is InkButton and b.words == "CHANGE IT":
					b.pressed.emit()
			accept_event()
		return
	accept_event()
	if event.button_index == JOY_BUTTON_A:
		if _search.has_focus():
			if event.pressed:
				_find(_search.text)
		else:
			var over := _under_aim()
			if over and event.pressed and canvas.trace.is_empty():
				if over is LineEdit:
					_type()
				elif not (over as InkButton).disabled:
					(over as InkButton).pressed.emit()
			elif not over or not canvas.trace.is_empty():
				canvas.press_aim(event.pressed)
		return
	if not event.pressed:
		return
	match event.button_index:
		JOY_BUTTON_B, JOY_BUTTON_BACK:
			if _search.has_focus():
				_search.release_focus()
			elif canvas.trace.is_empty():
				close()
		JOY_BUTTON_X: undo()
		JOY_BUTTON_LEFT_STICK: clear()
		JOY_BUTTON_Y:
			_type()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if _busy != "build":
				set_way(posmod(way + (1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), 3) as Way)
		JOY_BUTTON_START:
			if not _build.disabled:
				build()


func _type() -> void:
	_search.grab_focus()
	_search.select_all()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show(_search.text)


## The button under the crosshair.
func _under_aim() -> Control:
	for c in get_children():
		if (c is InkButton or c is LineEdit) and c.visible and Rect2(c.position, c.size).has_point(canvas.aim):
			return c
	return null


func _set_pad(on: bool) -> void:
	if on != _pad:
		_pad = on
		canvas.crosshair = on
		if on and canvas.aim == Vector2.ZERO:
			canvas.aim = size / 2.0
		canvas.refresh()


func _steer_pad(dt: float) -> void:
	if not _pad or _card or _busy == "build" or Input.get_connected_joypads().is_empty():
		return
	var id: int = Input.get_connected_joypads()[0]
	var by := _stick(id, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	# The D-pad starts slowly, for placing things exactly, and speeds up while it's held.
	var pad := Vector2(int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT)), int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_UP)))
	_held = _held + dt if pad != Vector2.ZERO else 0.0
	by += pad.normalized() * pad_pace(_held)
	canvas.move_aim(by * size.y * 0.9 * dt)
	canvas.slide(_stick(id, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y) * size.y * 1.1 * dt)
	# Some devices send L2 and R2 as plain buttons.
	var closer := maxf(Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT), float(Input.is_joy_button_pressed(id, R2))) - maxf(Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT), float(Input.is_joy_button_pressed(id, L2)))
	canvas.zoom_aim(closer * 1.8 * dt if absf(closer) > 0.1 else 0.0)


static func pad_pace(held: float) -> float:
	return lerpf(0.14, 0.9, smoothstep(0.15, 1.1, held))


## A light push is slow enough to follow a street.
static func _stick(id: int, across: JoyAxis, down: JoyAxis) -> Vector2:
	var by := Vector2(Input.get_joy_axis(id, across), Input.get_joy_axis(id, down))
	return by.normalized() * pow(clampf((by.length() - 0.16) / 0.84, 0.0, 1.0), 1.7)


func _process(dt: float) -> void:
	if _city and _city.work(30.0):
		_city_done()
	_steer_pad(dt)
	if OS.has_feature("web"):
		if _card:
			_card.position.y = -WebKeys.lift(_title if _title.has_focus() else null)
		elif _search.has_focus():
			WebKeys.lift(_search)
	for i in 3:
		_tabs[i].color = RED if i == way else PURPLE
	_undo.disabled = _stops.is_empty() and _line.is_empty()
	_clear.disabled = _undo.disabled
	_build.disabled = _route.is_empty() or _busy != "" or _card != null
	(get_child(get_child_count() - 1) as CanvasItem).queue_redraw()


func _draw_top(top: Control) -> void:
	var words := _hint if Time.get_ticks_msec() < _hint_until else PAD_HINTS[way] if _pad else HINTS[way]
	if _busy == "map":
		words = "LOADING STREETS %d%%" % int(store.ready_share() * 100.0)
	elif _busy == "route":
		words = "FINDING THE WAY..."
	elif _busy == "build":
		words = "%s %d%%" % ["BUILDING YOUR TRACK" if _redo.is_empty() else "BUILDING THE MAP" if _redo["id"] == "" else "UPDATING YOUR TRACK", int((_city.share() if _city else _maker.progress) * 100.0)]
	elif not _route.is_empty() and Time.get_ticks_msec() >= _hint_until:
		var meters: float = _route["length"] * (1.0 if _route["city"] else TrackMaker.SCALE)
		words = "%s, ABOUT %s" % ["LOOP" if _route["loop"] else "A TO B", Units.far(meters)]
	var wide := Ink.FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 44
	if _card == null:
		Ink.plate(top, Rect2(34, size.y - 104, wide, 46), Color(0.17, 0.11, 0.36), 8)
		Ink.text(top, words, Vector2(34 + wide / 2, size.y - 81), 28)
	if _pad and _card == null:
		var keys := "L1 R1: %s    L2 R2: ZOOM    X: UNDO    Y: SEARCH    L3: CLEAR    START: BUILD" % " / ".join(WAY_NAMES)
		var long := Ink.FONT.get_string_size(keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 40
		Ink.plate(top, Rect2(34, size.y - 150, long, 38), Color(0.17, 0.11, 0.36), 8)
		Ink.text(top, keys, Vector2(34 + long / 2, size.y - 131), 22, Color(1.0, 0.85, 0.25), 6)
	if _pad and _card == null and _busy != "build":
		for layer: Array in [[9.0, Ink.DARK], [4.0, Color(1.0, 0.85, 0.25)]]:
			top.draw_arc(canvas.aim, 24, 0, TAU, 32, layer[1], layer[0], true)
			for arm: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				top.draw_line(canvas.aim + arm * 14, canvas.aim + arm * 40, layer[1], layer[0], true)
	top.draw_rect(Rect2(0, size.y - 38, 960, 38), Color(1, 1, 1, 0.8))
	top.draw_string(ThemeDB.fallback_font, Vector2(36, size.y - 18), "© OpenStreetMap contributors · OpenFreeMap © OpenMapTiles · Sentinel-2 cloudless by EOX (Copernicus data 2016 & 2017)", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ink.DARK)


func _say(words: String) -> void:
	_hint = words
	_hint_until = Time.get_ticks_msec() + 4500


func _find(words: String) -> void:
	_search.release_focus()
	if words.strip_edges() == "":
		return
	_say("LOOKING FOR %s" % words.to_upper())
	store.find(words.strip_edges(), func(found: Array) -> void:
		if found.is_empty():
			_say("COULDN'T FIND THAT PLACE")
			return
		_hint_until = 0
		_place = found[3]
		canvas.fly(found[0], found[1], found[2]))


## Builds a saved track again from its recipe, to bring it up to date.
func rebuild(id: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TrackShelf.path(id)))
	remake({"id": id, "name": data["name"], "look": data["city"].get("look", "day"), "recipe": data["recipe"]})


## Builds from a recipe: an older track's, or one from a friend, which gets a new "id" when that is "".
func remake(map: Dictionary) -> void:
	var recipe: Dictionary = map["recipe"]
	set_way(int(recipe["way"]) as Way)
	_redo = {"id": map["id"], "name": map["name"], "look": map["look"]}
	_stops.assign(recipe["stops"])
	_line = recipe["line"]
	_forget()
	var first: Array = (_stops if way != Way.DRAW else _line)[0]
	canvas.go.call_deferred(first[0], first[1], 13.0)
	_plan()


# --- Choosing the way
func set_way(value: Way) -> void:
	# Places already marked still count when going between A to B and stops.
	var keep: Array[Array] = []
	if value != Way.DRAW and way != Way.DRAW:
		keep.assign(_stops)
	way = value
	canvas.drawing = way == Way.DRAW
	clear()
	if not keep.is_empty():
		_stops = keep
		_forget()
		_plan()


func clear() -> void:
	_stops.clear()
	_past.clear()
	_line.clear()
	_forget()


func undo() -> void:
	if way == Way.DRAW:
		_line.clear()
	else:
		if _past.is_empty():
			_stops.pop_back()
		else:
			_stops.assign(_past.pop_back())
	_forget()
	_plan()


func _forget() -> void:
	_ticket += 1
	_route = {}
	_busy = ""
	canvas.route = []
	canvas.trace = []
	canvas.stops = _stops
	canvas.loop = way != Way.A_TO_B
	canvas.refresh()


func _tap(px: float, py: float) -> void:
	if _busy == "build" or _card:
		return
	_search.release_focus()
	if canvas.zoom < 11.5:
		canvas.fly(px, py, 13.5)
		_say("ZOOM IN TO PICK A STREET")
		return
	var pin := canvas.pin_at(px, py)
	if pin < 0 and _stops.size() >= 12:
		_say("THAT'S PLENTY OF STOPS")
		return
	_past.append(_stops.duplicate())
	if pin >= 0:
		_stops.remove_at(pin)
	else:
		_stops.insert(_place_for([px, py], _stops) if way == Way.A_TO_B else _stops.size(), [px, py])
	_forget()
	_plan()


## Where a new stop belongs on the way from A to B: between the two it's the smallest detour for, or past either end.
static func _place_for(at: Array, stops: Array) -> int:
	if stops.size() < 2:
		return stops.size()
	var p := Vector2(at[0], at[1])
	var spots := stops.map(func(s: Array) -> Vector2: return Vector2(s[0], s[1]))
	var place := stops.size()
	var least: float = p.distance_to(spots[-1])
	if p.distance_to(spots[0]) < least:
		place = 0
		least = p.distance_to(spots[0])
	for i in range(1, stops.size()):
		var detour: float = spots[i - 1].distance_to(p) + p.distance_to(spots[i]) - spots[i - 1].distance_to(spots[i])
		if detour < least:
			place = i
			least = detour
	return place


func _draw_done(line: Array) -> void:
	if _busy == "build" or _card:
		return
	if canvas.zoom < 11.5:
		_say("ZOOM IN CLOSER TO DRAW")
		return
	_line = line
	_forget()
	_plan()


static func tile_of(p: Array) -> Vector2i:
	return Vector2i(int(p[0] * (1 << RoadNet.ZOOM)), int(p[1] * (1 << RoadNet.ZOOM)))


## Whether this spot on the map is within about a tile of the line through the stops.
static func _on_the_way(places: Array, at: Vector2, reach := 1.25) -> bool:
	var near := reach / (1 << RoadNet.ZOOM)
	for i in places.size() - 1:
		var a := Vector2(places[i][0], places[i][1])
		var b := Vector2(places[i + 1][0], places[i + 1][1])
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < near:
			return true
	return false


## The pieces of map around the stops, with room on every side for the way round and the scenery.
func _pieces(places: Array, low: Vector2, high: Vector2, reach: float) -> Array[Vector2i]:
	var room := Vector2.ONE * (0.4 if reach <= REACHES[0] else maxf(reach - 1.1, 0.4))
	var keys: Array[Vector2i] = []
	for tx in range(int(low.x - room.x), int(high.x + room.x) + 1):
		for ty in range(int(low.y - room.y), int(high.y + room.y) + 1):
			if way != Way.A_TO_B or _on_the_way(places, Vector2(tx + 0.5, ty + 0.5) / (1 << RoadNet.ZOOM), reach):
				keys.append(Vector2i(tx, ty))
	return keys


## Loads the streets around the stops, then looks for a way through them.
func _plan(turn := 0) -> void:
	var places: Array = _line if way == Way.DRAW else _stops
	if places.size() < 2:
		return
	var low := Vector2(INF, INF)
	var high := -low
	var n := float(1 << RoadNet.ZOOM)
	for p: Array in places:
		low = low.min(Vector2(p[0] * n, p[1] * n))
		high = high.max(Vector2(p[0] * n, p[1] * n))
	var keys: Array[Vector2i] = []
	var reach := REACHES[turn]
	while true:
		keys = _pieces(places, low, high, reach)
		if turn == 0 or keys.size() <= MOST_TILES or reach <= REACHES[0]:
			break
		reach -= 0.15      # as wide as fits
	if turn > 0 and (keys.size() > MOST_TILES or keys == _net_keys):
		return
	if turn == 0 and keys.size() > MAX_TILES:
		_say("THAT'S TOO FAR FOR ONE TRACK. KEEP %s UNDER %s" % ["A TO B" if way == Way.A_TO_B else "LOOPS", Units.far(TrackMaker.LONGEST_OPEN if way == Way.A_TO_B else TrackMaker.LONGEST)])
		return
	_busy = "map"
	var ticket := _ticket
	store.need(keys, func() -> void:
		if ticket == _ticket:
			_find_way(keys, turn))


func _find_way(keys: Array[Vector2i], turn := REACHES.size() - 1, grown := false) -> void:
	_busy = "route"
	if keys != _net_keys or _net == null:
		var parts := {}
		for key in keys:
			parts[key] = store.tiles[Vector3i(key.x, key.y, RoadNet.ZOOM)]["net"]
		_net = RoadNet.join(parts)
		_net_keys = keys
	var stops := PackedVector2Array()
	var trace := PackedVector2Array()
	var loop := way != Way.A_TO_B
	if way == Way.DRAW:
		for p: Array in _line:
			var at := _to_net(p)
			if trace.is_empty() or trace[-1].distance_to(at) > 8.0:
				trace.append(at)
		var long := 0.0
		for i in trace.size() - 1:
			long += trace[i].distance_to(trace[i + 1])
		loop = trace[0].distance_to(trace[-1]) < maxf(long * 0.2, 150.0)
		# Checkpoints along the line keep the route honest, and the line itself does the rest.
		var since := INF
		for i in trace.size():
			since += trace[i].distance_to(trace[i - 1]) if i > 0 else 0.0
			if since > 260.0 or (i == trace.size() - 1 and not loop):
				stops.append(trace[i])
				since = 0.0
		if loop and stops.size() > 2 and stops[-1].distance_to(stops[0]) < 130.0:
			stops.remove_at(stops.size() - 1)
	else:
		for p in _stops:
			stops.append(_to_net(p))
	_route = {}
	if stops.size() < 2:
		_busy = ""
		_say("DRAW A LONGER LINE")
		return
	var found := _net.route(stops, loop, trace)
	_busy = ""
	if found.has("error"):
		_say(found["error"])
		if turn < REACHES.size() - 1:
			_plan(turn + 1)   # Mountain roads wander a long way off the straight line.
		return
	found["city"] = false
	# City streets are as large as life, and keep away from tunnels and corners that turn back on themselves.
	var streets := _net.route(stops, loop, trace, true)
	if (streets.has("error") or (streets["missed"] as Array).size() > (found["missed"] as Array).size() or not CityTiles.suits(streets, _net, _tiles_here())) and (not loop or RoadNet._awkward(found).size() < 3):
		# That can be a very long way round, or a long tunnel under a pass. The plain way does as well when almost nothing
		# is wrong with it. From A to B hairpins are welcome, too.
		streets = found.duplicate()
	if not streets.has("error") and (streets["missed"] as Array).size() <= (found["missed"] as Array).size() and CityTiles.suits(streets, _net, _tiles_here()):
		# Where it runs close to the edge of the map that's here, the next piece is needed, too: its streets, houses and hills.
		var more := keys.duplicate()
		for p: Vector2 in streets["line"]:
			for x: float in [-SCENERY, SCENERY]:
				for y: float in [-SCENERY, SCENERY]:
					var key := Vector2i(((p + Vector2(x, y)) / _net.tile_size).floor()) + _net.origin
					if not more.has(key):
						more.append(key)
		if not grown and more.size() > keys.size():
			_busy = "map"
			var ticket := _ticket
			store.need(more, func() -> void:
				if ticket == _ticket:
					_find_way(more, turn, true))
			return
		streets["city"] = true
		streets["plain"] = found
		found = streets
	var most := TrackMaker.LONGEST if loop else TrackMaker.LONGEST_OPEN
	if not found["city"] and found["length"] * TrackMaker.SCALE > most:
		_say("THAT'S %s. KEEP %s UNDER %s" % [Units.far(found["length"] * TrackMaker.SCALE), "LOOPS" if loop else "A TO B", Units.far(most)])
		return
	_route = found
	if way != Way.DRAW and not found["missed"].is_empty():
		_say("STOP %d IS LEFT OUT, BECAUSE THE WAY BACK FROM IT IS THE SAME ROAD" % found["missed"][0])
	canvas.loop = loop
	var shown: Array[Array] = []
	var n := float(1 << RoadNet.ZOOM)
	for p: Vector2 in found["line"]:
		shown.append([(_net.origin.x + p.x / _net.tile_size) / n, (_net.origin.y + p.y / _net.tile_size) / n])
	canvas.route = shown
	canvas.refresh()
	if not _redo.is_empty():
		build()


func _to_net(p: Array) -> Vector2:
	var n := float(1 << RoadNet.ZOOM)
	return Vector2((p[0] * n - _net.origin.x) * _net.tile_size, (p[1] * n - _net.origin.y) * _net.tile_size)


# --- Building
func build() -> void:
	if _route.is_empty() or _busy != "":
		return
	_busy = "build"
	if _route["city"]:
		_begin_city()
	else:
		_build_plain(_route)


func _begin_city() -> void:
	var first: Array = canvas.route[0]
	var heights := {}
	for key in _net_keys:
		heights[key] = store.heights[key]
	_city = CityTiles.ready(_redo.get("name", "") if not _redo.is_empty() else _name(), _route, _net, _tiles_here(), heights,
		Region.at(rad_to_deg(atan(sinh(PI * (1.0 - 2.0 * first[1])))), first[0] * 360.0 - 180.0))


func _tiles_here() -> Dictionary:
	var tiles := {}
	for key in _net_keys:
		tiles[key] = store.tiles[Vector3i(key.x, key.y, RoadNet.ZOOM)]["tile"]
	return tiles


## A city that can't be raced on becomes a plain track instead. If it has hairpins, they get a second try in a slightly
## different shape: it only takes one bad spot.
func _city_done() -> void:
	var city := _city
	_city = null
	if city.problem != "" or CityTiles.broken(city.out["points"], city.out["open"]):
		if city.hairpins and not city.place.has("calm"):
			_begin_city()
			_city.place["calm"] = Switchbacks.CALM * 2.0
			return
		_build_plain(_route["plain"])
		return
	var made := CityTiles.as_map(city, _route["line"], _net)
	made["city"]["look"] = _redo.get("look", "day")
	_built(made)


func _build_plain(route: Dictionary) -> void:
	_maker = TrackMaker.new()
	var tiles := _tiles_here()
	var heights := {}
	for key in _net_keys:
		heights[key] = store.heights[key]
	var title: String = _redo.get("name", "") if not _redo.is_empty() else _name()
	var look: String = _redo.get("look", "day")
	var photos := store.photos.duplicate()
	var horizon := store.horizon.duplicate()
	_task = WorkerThreadPool.add_task(func() -> void:
		var made := _maker.make(title, route, _net, tiles, heights, look, photos, horizon)
		_built.call_deferred(made))


## A name from the place that was searched for, or the nearest one on the map.
func _name() -> String:
	var base := _place
	if base == "":
		var best := INF
		var first: Vector2 = _route["line"][0]
		for key in _net_keys:
			for f: Array in (store.tiles[Vector3i(key.x, key.y, RoadNet.ZOOM)]["tile"] as GeoTile).layers.get("place", []):
				if f[0] != 1 or GeoTile.name_of(f[1]) == "":
					continue
				var at: Vector2 = (Vector2(key - _net.origin) + f[2][0][0] / GeoTile.EXTENT) * _net.tile_size
				var d := at.distance_to(first) * (0.6 if f[1].get("class", "") in ["city", "town", "village"] else 1.0)
				if d < best:
					best = d
					base = GeoTile.name_of(f[1])
	return GeoTile.loud(base if base != "" else "MY TRACK", canvas.x, canvas.y).left(24)


func _built(made: Dictionary) -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_busy = ""
	if made.has("error"):
		_say(made["error"])
		return
	made["recipe"] = {"way": way, "stops": _stops.duplicate(true), "line": _line.duplicate(true)}
	if _redo.is_empty() and made["city"]["region"] == "vegas":
		made["city"]["look"] = "night"   # nobody goes there for the daylight
	_made = made
	if not _redo.is_empty():
		var id := TrackShelf.save(made, _redo["id"])
		race_pressed.emit(id)
		return
	_made_id = TrackShelf.save(made)
	if _made_id == "":
		_say("COULDN'T SAVE THE TRACK")
		return
	_show_card()


func _show_card() -> void:
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_card.mouse_filter = MOUSE_FILTER_STOP
	add_child(_card)
	move_child(_card, get_child_count() - 2)
	var box := Rect2(size / 2.0 - Vector2(330, 262), Vector2(660, 524))
	_card.draw.connect(func() -> void:
		_card.draw_rect(Rect2(Vector2.ZERO, size), Color(Ink.DARK, 0.55))
		Ink.plate(_card, box, Color(0.17, 0.11, 0.36), 18)
		Ink.text(_card, "YOUR TRACK IS READY!", box.position + Vector2(330, 48), 44, Color(1.0, 0.85, 0.25))
		Ink.text(_card, "%s   %s   %s OF HILLS%s" % ["A TO B" if _made["open"] else "LOOP", Units.far(_made["length"]), Units.near(_made["climb"]), "   FLYOVER!" if _made["city"]["flyovers"] else ""], box.position + Vector2(330, 178), 28)
		for line: Array in [["TIME OF DAY", 222.0], ["WEATHER", 314.0]]:
			Ink.text(_card, line[0], box.position + Vector2(330, line[1]), 24, Color(1.0, 0.85, 0.25), 8))
	var title := _search.duplicate() as LineEdit
	title.placeholder_text = "NAME"
	title.text = _made["name"]
	title.max_length = 24
	title.position = box.position + Vector2(90, 88)
	title.size = Vector2(480, 58)
	title.alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_submitted.connect(func(_t: String) -> void: title.release_focus())
	_title = title
	_card.add_child(title)
	_choices(LOOKS.map(func(l: String) -> String: return l.to_upper()), LOOKS.find(_made["city"]["look"]), box.position + Vector2(330, 240), func(i: int) -> void: _made["city"]["look"] = LOOKS[i])
	# The same weather setting as everywhere else.
	var settings := ConfigFile.new()
	settings.load("user://settings.cfg")
	var kinds: Array = [Weather.CLEAR, Weather.RAIN, Weather.SNOW, Weather.SURPRISE] if Weather.snows_on(_made) else [Weather.CLEAR, Weather.RAIN, Weather.SURPRISE]
	_choices(kinds.map(func(w: int) -> String: return Weather.NAMES[w]), kinds.find(int(settings.get_value("race", "weather", 0))), box.position + Vector2(330, 332), func(i: int) -> void:
		var now := ConfigFile.new()
		now.load("user://settings.cfg")
		now.set_value("race", "weather", kinds[i])
		now.save("user://settings.cfg"))
	var keep := func() -> void:
		if title.text.strip_edges() != "":
			_made["name"] = title.text.strip_edges().to_upper() if title.text != _made["name"] else _made["name"]
		TrackShelf.save(_made, _made_id)
	_card.add_child(InkButton.make("CHANGE IT", Rect2(box.position + Vector2(50, 418), Vector2(170, 64)), PURPLE, func() -> void:
		# Going back to the map drops this version, so the shelf doesn't fill with drafts.
		TrackShelf.remove(_made_id)
		_close_card()))
	_card.add_child(InkButton.make("SAVE", Rect2(box.position + Vector2(246, 418), Vector2(150, 64)), Color(0.95, 0.5, 0.1), func() -> void:
		keep.call()
		_close_card()
		close()))
	_card.add_child(InkButton.make("RACE!", Rect2(box.position + Vector2(422, 408), Vector2(190, 84)), GREEN, func() -> void:
		keep.call()
		_remember()
		race_pressed.emit(_made_id), InkButton.Look.PLATE, 50))
	if _pad:
		InkButton.show_focus = true
		(_card.get_child(_card.get_child_count() - 1) as InkButton).grab_focus()


## A row of buttons on the card where one is chosen.
func _choices(names: Array, chosen: int, middle: Vector2, picked: Callable) -> void:
	var wide := minf(146.0, 590.0 / names.size() - 14.0)
	var row: Array[InkButton] = []
	for i in names.size():
		var b := InkButton.make(names[i], Rect2(middle.x + (i - names.size() / 2.0) * (wide + 14.0) + 7.0, middle.y, wide, 54), RED if i == maxi(chosen, 0) else PURPLE, Callable(), InkButton.Look.PLATE, 28)
		row.append(b)
		_card.add_child(b)
	for i in row.size():
		row[i].pressed.connect(func() -> void:
			picked.call(i)
			for other in row:
				other.color = RED if other == row[i] else PURPLE)


func _close_card() -> void:
	_card.queue_free()
	_card = null


## Opens at the same spot next time.
func _remember() -> void:
	var settings := ConfigFile.new()
	settings.load("user://settings.cfg")
	settings.set_value("maps", "spot", [canvas.x, canvas.y, canvas.zoom])
	settings.save("user://settings.cfg")


func close() -> void:
	if _busy == "build":
		return
	_remember()
	closed.emit()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
