class_name Menu
extends Control
## Every menu page. Works with touch, mouse, keyboard and gamepad.

signal go_pressed
signal restart_pressed
signal quit_pressed
signal make_pressed
signal track_picked(id: String)
signal changed(key: String, by: int)
signal opened(page: Page)
signal dressed(look: Dictionary)
signal multi_opened(page: MultiPage)

enum Page { HOME, SETUP, MAPS, MULTI, GARAGE, SETTINGS, PAUSE, DONE }
const RED := Color(0.95, 0.25, 0.4)
const GREEN := Color(0.15, 0.72, 0.35)
const BLUE := Color(0.1, 0.52, 0.86)
const ORANGE := Color(0.96, 0.52, 0.1)
const PURPLE := Color(0.27, 0.18, 0.52)
const LABELS := {"track": "TRACK", "solo": "MODE", "level": "DIFFICULTY", "car": "CAR", "camera": "CAMERA", "style": "LOOK", "tilt": "STEERING", "smooth": "FRAME RATE", "units": "UNITS", "station": "RADIO", "music": "MUSIC", "sound": "SOUNDS"}
const PER_PAGE := 5

var page := Page.HOME
var values := {}
var track_name := ""
var custom := false                ## racing one of the player's own tracks
var bank := 0
var car := 0
var prize := 0                     ## coins won in the last race
var results: Array[Array] = []     ## [place, name, time, is player]
var net: Net
var player_name := ""
var online := false                ## in a networked race
var unfinished := 0                ## people still racing, who the host waits for
var logo: Texture2D = preload("res://logo.png")
var _rows := {}
var _go: InkButton
var _from := 0                     ## first saved track shown
var _sure := ""                    ## the track whose delete button was pressed once


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(func() -> void: open(page))


func _process(_dt: float) -> void:
	if visible:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		InkButton.show_focus = false
	elif (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		if not InkButton.show_focus:
			InkButton.show_focus = true
			var first := get_viewport().gui_get_focus_owner()
			if first == null and _go:
				_go.grab_focus()
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and _go:
			_go.pressed.emit()
			accept_event()
		elif event.is_action_pressed("ui_cancel"):
			if page == Page.PAUSE:
				go_pressed.emit()
			else:
				back()
			accept_event()


## Up one page. False when already at the top.
func back() -> bool:
	if page == Page.HOME:
		return false
	if page == Page.MULTI and net.role != Net.Role.OFF:
		net.leave()
		return true
	open(Page.MAPS if page == Page.SETUP and custom else Page.HOME)
	return true


func open(value: Page) -> void:
	page = value
	_go = null
	_rows.clear()
	_sure = ""
	for child in get_children():
		child.queue_free()
	match page:
		Page.HOME: _home()
		Page.SETUP: _setup()
		Page.MAPS: _maps()
		Page.MULTI: _multi()
		Page.GARAGE: _garage()
		Page.SETTINGS:
			_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
			_add_rows(["station", "music", "sound", "camera", "style", "tilt", "smooth", "units"], 176)
		Page.PAUSE:
			_add_rows(["station", "music", "sound", "camera", "style", "tilt", "smooth"], 146, 62)
			if not online:
				_add("RESTART", Rect2(74, size.y - 120, 220, 64), ORANGE, restart_pressed.emit, 38)
			_add("LEAVE", Rect2(74 if online else 334, size.y - 120, 220, 64), RED, quit_pressed.emit, 38)
			_add_go("RESUME", 56)
		Page.DONE:
			_add("LEAVE" if online else "MENU", Rect2(74, size.y - 120, 220, 64), PURPLE, quit_pressed.emit, 38)
			if not online:
				_add_go("AGAIN!", 56)
			elif net.role == Net.Role.HOST:
				_add_go("LOBBY", 60)
	opened.emit(page)
	refresh()
	if InkButton.show_focus and get_child_count() > 0:
		for child in get_children():
			if child is InkButton and not child.is_queued_for_deletion():
				(_go if _go else child as InkButton).grab_focus()
				break


func refresh() -> void:
	for key: String in _rows:
		_rows[key].value = values.get(key, "")


func _add(words: String, rect: Rect2, color: Color, action: Callable, letters := 32, look := InkButton.Look.PLATE) -> InkButton:
	var b := InkButton.make(words, rect, color, action, look, letters)
	add_child(b)
	return b


func _add_go(words: String, letters := 74) -> void:
	_go = _add(words, Rect2(size.x - 330, size.y - 310, 276, 276), GREEN, go_pressed.emit, letters, InkButton.Look.BADGE)


func _go_center() -> Vector2:
	return _go.position + _go.size / 2.0 if _go else Vector2.ZERO


func _add_rows(keys: Array, top: float, step := 66) -> void:
	for i in keys.size():
		var row := _add(LABELS[keys[i]], Rect2(74, top + i * step, 560, 48), PURPLE, Callable(), 28, InkButton.Look.ROW)
		row.turned.connect(func(by: int) -> void: changed.emit(keys[i], by))
		_rows[keys[i]] = row


# --- Pages
func _home() -> void:
	var gap := 34.0
	var wide := minf((size.x - 120.0 - gap * 2.0) / 3.0, 430.0)
	var left := (size.x - wide * 3.0 - gap * 2.0) / 2.0
	var tall := 300.0
	var top := size.y - tall - 112.0
	var cards := [["CUPS", "RACE THE CPU KARTS", RED, _trophy, func() -> void:
		if custom:
			track_picked.emit("")
		else:
			open(Page.SETUP)], ["CUSTOM MAPS", "RACE ANYWHERE ON EARTH", BLUE, _globe, open.bind(Page.MAPS)], ["MULTIPLAYER", "SAME WI-FI OR HOTSPOT", ORANGE, _friends, open.bind(Page.MULTI)]]
	for i in 3:
		var card := _add(cards[i][0], Rect2(left + i * (wide + gap), top, wide, tall), cards[i][2], cards[i][4], 52, InkButton.Look.CARD)
		card.value = cards[i][1]
		card.art = cards[i][3]
	_add("GARAGE", Rect2(size.x / 2 - 230, size.y - 84, 210, 58), PURPLE, open.bind(Page.GARAGE), 32)
	_add("SETTINGS", Rect2(size.x / 2 + 20, size.y - 84, 210, 58), PURPLE, open.bind(Page.SETTINGS), 32)


func _setup() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	_add_rows((["solo", "level", "car"] if custom else ["track", "solo", "level", "car"]), 230)
	_add_go("RACE!")


func _garage() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	var here := GaragePage.make(car)
	here.car_turned.connect(func(by: int) -> void:
		changed.emit("car", by)
		here.set_car(car))
	here.dressed.connect(dressed.emit)
	here.bought.connect(func() -> void: bank = Shop.bank)
	add_child(here)
	move_child(here, 0)


func _multi() -> void:
	if net.role == Net.Role.OFF:
		_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	var here := MultiPage.make(net, player_name)
	add_child(here)
	multi_opened.emit(here)


func _maps() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	var tracks := TrackShelf.all()
	_from = clampi(_from, 0, maxi(tracks.size() - 1, 0) / PER_PAGE * PER_PAGE)
	for i in range(_from, mini(_from + PER_PAGE, tracks.size())):
		var t := tracks[i]
		var y := 196.0 + (i - _from) * 78.0
		var pick := _add("%s   %s" % [t["name"], Units.far(t["length"])], Rect2(74, y, 560, 58), PURPLE, func() -> void: track_picked.emit(t["id"]), 30)
		pick.name = "Track%d" % i
		var drop := _add("X", Rect2(664, y, 74, 58), RED, Callable(), 30)
		drop.pressed.connect(func() -> void:
			# Ask once before deleting.
			if _sure == t["id"]:
				TrackShelf.remove(t["id"])
				open(Page.MAPS)
				return
			_sure = t["id"]
			drop.words = "SURE?"
			drop.font_size = 24)
	if tracks.size() > PER_PAGE:
		_add("MORE", Rect2(74, 196 + PER_PAGE * 78, 160, 52), PURPLE, func() -> void:
			_from = _from + PER_PAGE if _from + PER_PAGE < tracks.size() else 0
			open(Page.MAPS), 28)
	_go = _add("NEW MAP", Rect2(size.x - 360, size.y - 340, 306, 306), BLUE, make_pressed.emit, 60, InkButton.Look.BADGE)


# --- Drawing
func _draw() -> void:
	if page == Page.GARAGE:
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(774, 0), Vector2(654, size.y), Vector2(0, size.y)]), Color(0.09, 0.04, 0.25, 0.9))
		draw_line(Vector2(774, 0), Vector2(654, size.y), Color(1.0, 0.3, 0.4), 8, true)
		Ink.text(self, "GARAGE", Vector2(420, 110), 60, Color(1.0, 0.85, 0.25))
	elif page == Page.HOME:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.04, 0.25, 0.5))
		var beat := 1.0 + 0.012 * sin(Time.get_ticks_msec() * 0.004)
		var tall := (size.y - 412.0 - 24.0) * beat
		var wide := tall * logo.get_width() / logo.get_height()
		draw_texture_rect(logo, Rect2(Vector2(size.x / 2, 12 + (size.y - 436.0) / 2.0) - Vector2(wide, tall) / 2.0, Vector2(wide, tall)), false)
	else:
		var edge := 760.0 if page == Page.MAPS else 704.0
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(edge + 70, 0), Vector2(edge - 50, size.y), Vector2(0, size.y)]), Color(0.09, 0.04, 0.25, 0.88))
		draw_line(Vector2(edge + 70, 0), Vector2(edge - 50, size.y), Color(1.0, 0.3, 0.4), 8, true)
		var title: String = {Page.SETUP: track_name if custom else "CUPS", Page.MAPS: "YOUR MAPS", Page.MULTI: "MULTIPLAYER" if net.role in [Net.Role.OFF, Net.Role.JOINING] else "LOBBY", Page.GARAGE: "GARAGE", Page.SETTINGS: "SETTINGS", Page.PAUSE: "PAUSED", Page.DONE: "RESULTS"}[page]
		Ink.text(self, title, Vector2(354, 140 if page != Page.PAUSE and page != Page.DONE else 90), mini(64, int(900.0 / maxf(title.length(), 1.0))), Color(1.0, 0.85, 0.25))
	match page:
		Page.SETUP:
			if not custom:
				_lines(["CUPS ARE BEING BUILT. FOR NOW, RACE ANY FINISHED TRACK"], 530)
		Page.MAPS:
			if TrackShelf.all().is_empty():
				_lines(["NOTHING HERE YET", "TAP NEW MAP, FIND A PLACE YOU LOVE,", "AND RACE THROUGH ITS REAL STREETS"], 260)
	if page == Page.PAUSE and online:
		Ink.text(self, "THE RACE KEEPS GOING", Vector2(470, size.y - 88), 26, Color(1.0, 0.85, 0.25), 8)
	if page == Page.DONE and online and (net.role != Net.Role.HOST or unfinished > 0):
		Ink.text(self, "WAITING FOR THE HOST" if net.role != Net.Role.HOST else "%d STILL RACING" % unfinished, Vector2(size.x - 210, size.y - 350), 30, Color.WHITE, 8)
	if page != Page.PAUSE and page != Page.MULTI:
		Ink.text(self, "%d COINS" % bank, Vector2(size.x - 130, size.y - 55 if page == Page.HOME else 48.0), 34, Color(1.0, 0.85, 0.25))
	for i in results.size():
		var line: Array = results[i]
		var rect := Rect2(74, 142 + i * 54, 560, 42)
		Ink.plate(self, rect, RED if line[3] else Color(0.17, 0.11, 0.36), 8)
		var y := rect.get_center().y + 10
		if line[3] and prize > 0:
			Ink.text(self, "+%d COINS" % prize, Vector2(size.x - 190, 250), 54, Color(1.0, 0.85, 0.25))
		draw_string(Ink.FONT, Vector2(rect.position.x + 16, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1.0, 0.85, 0.25))
		draw_string(Ink.FONT, Vector2(rect.position.x + 100, y), line[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
		draw_string(Ink.FONT, Vector2(rect.position.x, y), line[2], HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 16, 30)


func _lines(words: Array, top: float) -> void:
	for i in words.size():
		Ink.text(self, words[i], Vector2(354, top + i * 44), 27, Color.WHITE, 8)


func _trophy(ci: CanvasItem, at: Vector2) -> void:
	for layer: Array in [[7.0, Ink.DARK], [0.0, Color(1.0, 0.8, 0.2)]]:
		var g: float = layer[0]
		var color: Color = layer[1]
		for side: float in [-1.0, 1.0]:
			ci.draw_arc(at + Vector2(side * 44, -24), 20, 0, TAU, 24, color, 9 + g * 2, true)
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-50 - g, -58 - g), at + Vector2(50 + g, -58 - g), at + Vector2(38 + g, 4), at + Vector2(12 + g, 26 + g), at + Vector2(-12 - g, 26 + g), at + Vector2(-38 - g, 4)]), color)
		ci.draw_rect(Rect2(at + Vector2(-9 - g, 20 - g), Vector2(18 + g * 2, 26 + g * 2)), color)
		ci.draw_rect(Rect2(at + Vector2(-34 - g, 44 - g), Vector2(68 + g * 2, 16 + g * 2)), color)
	Ink.text(ci, "1", at + Vector2(0, -20), 50)


func _globe(ci: CanvasItem, at: Vector2) -> void:
	ci.draw_circle(at, 66, Ink.DARK)
	ci.draw_circle(at, 59, Color(0.5, 0.85, 1.0))
	var land := Color(0.45, 0.8, 0.35)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-46, -30), at + Vector2(-14, -50), at + Vector2(-2, -28), at + Vector2(-20, -8), at + Vector2(-12, 14), at + Vector2(-26, 40), at + Vector2(-42, 6)]), land)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(14, -34), at + Vector2(42, -30), at + Vector2(52, 0), at + Vector2(34, 30), at + Vector2(16, 6)]), land)
	var pin := at + Vector2(20, -52)
	for layer: Array in [[6.0, Ink.DARK], [0.0, RED]]:
		var g: float = layer[0]
		ci.draw_circle(pin, 23 + g, layer[1])
		ci.draw_colored_polygon(PackedVector2Array([pin + Vector2(-20 - g, 10), pin + Vector2(20 + g, 10), pin + Vector2(0, 50 + g * 1.6)]), layer[1])
	ci.draw_circle(pin, 9, Color.WHITE)


func _friends(ci: CanvasItem, at: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		var c := at + Vector2(side * 48, 0)
		var color := Color(0.2, 0.75, 0.95) if side < 0 else Color(0.55, 0.85, 0.3)
		for layer: Array in [[6.0, Ink.DARK], [0.0, color]]:
			var g: float = layer[0]
			ci.draw_circle(c + Vector2(0, -30), 25 + g, layer[1])
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-40 - g, 50 + g), c + Vector2(-30 - g, 6 - g), c + Vector2(30 + g, 6 - g), c + Vector2(40 + g, 50 + g)]), layer[1])
	Ink.text(ci, "VS", at + Vector2(0, 14), 46, Color(1.0, 0.85, 0.25), 16)
