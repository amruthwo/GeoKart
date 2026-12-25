class_name MultiPage
extends Control
## The multiplayer menu: hosting, joining, and the lobby where everyone waits for the race.

signal host_pressed
signal join_pressed(address: String)
signal leave_pressed
signal start_pressed
signal name_picked(name: String)
signal car_turned(by: int)
signal track_turned(by: int)
signal rule_turned(key: String, by: int)

const GOLD := Color(1.0, 0.85, 0.25)
const SHOWN := 5           ## nearby games on screen
const STATUS_GO := Color(0.45, 1.0, 0.55)

static var notice := ""    ## why the last game ended, or what was wrong with a code

var net: Net
var back: InkButton         ## the menu's button above this page
var _start: InkButton       ## where the highlight starts
var player_name := ""
var _name_box: LineEdit
var _code_box: LineEdit
var _nearby: Array[InkButton] = []
var _role := Net.Role.OFF


static func make(from: Net, name: String) -> MultiPage:
	var page := MultiPage.new()
	page.net = from
	page.player_name = name
	return page


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	net.changed.connect(_refresh)
	_build()


func _exit_tree() -> void:
	net.stop_looking()


func _process(_dt: float) -> void:
	# Lift the page out from behind an on-screen keyboard.
	var typing := (_name_box and _name_box.has_focus()) or (_code_box and _code_box.has_focus())
	position.y = -minf(DisplayServer.virtual_keyboard_get_height() * 0.5, 190.0) if typing and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0.0
	queue_redraw()


func _add(words: String, rect: Rect2, color: Color, action: Callable, letters := 30, look := InkButton.Look.PLATE) -> InkButton:
	var b := InkButton.make(words, rect, color, action, look, letters)
	add_child(b)
	return b


func _row(words: String, value: String, rect: Rect2, turned: Callable) -> InkButton:
	var b := _add(words, rect, Menu.PURPLE, Callable(), 26, InkButton.Look.ROW)
	b.value = value
	b.turned.connect(turned)
	return b


func _box(rect: Rect2, words: String, hint: String, most: int, letters: int) -> LineEdit:
	var box := LineEdit.new()
	box.position = rect.position
	box.size = rect.size
	box.text = words
	box.placeholder_text = hint
	box.max_length = most
	box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_theme_font_size_override("font_size", letters)
	box.add_theme_color_override("font_color", Ink.DARK)
	box.add_theme_color_override("caret_color", Ink.DARK)
	box.add_theme_color_override("font_placeholder_color", Color(Ink.DARK, 0.45))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.97, 0.96, 1.0)
	plate.border_color = Ink.DARK
	plate.set_border_width_all(4)
	plate.set_corner_radius_all(8)
	box.add_theme_stylebox_override("normal", plate)
	var lit := plate.duplicate() as StyleBoxFlat
	lit.border_color = GOLD
	box.add_theme_stylebox_override("focus", lit)
	add_child(box)
	return box


func first() -> InkButton:
	return _start


## Lines up what the D-pad does.
func _link() -> void:
	var all := get_children().filter(func(c: Node) -> bool: return (c is InkButton or c is LineEdit) and not c.is_queued_for_deletion())
	if _role == Net.Role.OFF:
		var shuffle: Control = all.filter(func(c: Control) -> bool: return c is InkButton and c.words == "SHUFFLE")[0]
		var join: Control = all.filter(func(c: Control) -> bool: return c is InkButton and c.words == "JOIN" and not c in _nearby)[0]
		InkButton.link([[back], [_name_box, shuffle], [_start], [_code_box, join]])
		# Games nearby are a column of their own on the right.
		InkButton.link(_nearby.map(func(b: InkButton) -> Array: return [b]))
		for b in _nearby:
			InkButton.lead(b, SIDE_LEFT, _start)
		for c: Control in [shuffle, _start, join]:
			InkButton.lead(c, SIDE_RIGHT, _nearby[0] if not _nearby.is_empty() else c)
		return
	var rows := all.filter(func(c: Control) -> bool: return c.look == InkButton.Look.ROW)
	var leave := all.filter(func(c: Control) -> bool: return c.look == InkButton.Look.PLATE)
	if rows.is_empty():
		InkButton.link([leave])
		return
	var mine: InkButton = rows.pop_front()
	InkButton.link([leave] + rows.map(func(b: InkButton) -> Array: return [b]) + [[mine, _start if _start != mine else null]])


## Typing would be lost if the whole page were rebuilt each time a nearby game appears.
func _refresh() -> void:
	if net.role == _role and _role == Net.Role.OFF:
		_list_games()
		_link()
	else:
		_build()


func _build() -> void:
	var held := ""
	for child in get_children():
		if child is InkButton and child.has_focus():
			held = child.words
		child.queue_free()
	_nearby.clear()
	_name_box = null
	_code_box = null
	_role = net.role
	_start = null
	match _role:
		Net.Role.OFF: _build_door()
		Net.Role.JOINING: _start = _add("CANCEL", Rect2(244, 400, 220, 64), Menu.RED, leave_pressed.emit, 36)
		_: _build_lobby()
	_link()
	if held != "" and InkButton.show_focus:
		var again := _start
		for child in get_children():
			if child is InkButton and child.words == held and not child.is_queued_for_deletion():
				again = child
		again.grab_focus()


# --- Before joining

func _build_door() -> void:
	net.look()
	_name_box = _box(Rect2(200, 178, 290, 58), player_name, "YOUR NAME", 16, 30)
	_name_box.text_submitted.connect(func(_t: String) -> void: _name_box.release_focus())
	_name_box.focus_exited.connect(_keep_name)
	_add("SHUFFLE", Rect2(512, 178, 130, 58), Menu.PURPLE, func() -> void:
		_name_box.text = Net.random_name()
		_keep_name(), 26)
	_start = _add("HOST A GAME", Rect2(74, 282, 566, 92), Menu.GREEN, func() -> void:
		_keep_name()
		host_pressed.emit(), 52)
	_code_box = _box(Rect2(74, 464, 370, 80), "", "ABC234", 8, 50)
	_code_box.text_changed.connect(func(typed: String) -> void:
		notice = ""
		var neat := JoinCode.tidy(typed)
		if neat != typed:
			_code_box.text = neat
			_code_box.caret_column = neat.length())
	_code_box.text_submitted.connect(func(_t: String) -> void: _use_code())
	_add("JOIN", Rect2(470, 464, 170, 80), Menu.BLUE, _use_code, 46)
	_list_games()


func _keep_name() -> void:
	var neat := Net.clean_name(_name_box.text)
	if neat == "":
		neat = player_name
	_name_box.text = neat
	if neat != player_name:
		player_name = neat
		name_picked.emit(neat)


func _use_code() -> void:
	_keep_name()
	_code_box.release_focus()
	var address := JoinCode.decode(_code_box.text)
	if address == "":
		notice = "THAT CODE ISN'T RIGHT. CHECK IT AND TRY AGAIN"
		return
	join_pressed.emit(address)


func _list_games() -> void:
	var held := ""
	for b in _nearby:
		if b.has_focus():
			held = b.words
		b.queue_free()
	_nearby.clear()
	for from: String in net.found.keys().slice(0, SHOWN):
		var game: Dictionary = net.found[from]
		var b := _add(game["name"], Rect2(size.x - 440, 176 + _nearby.size() * 106, 380, 66), Menu.ORANGE, func() -> void:
			_keep_name()
			join_pressed.emit(from), 36)
		b.disabled = game["players"] >= Net.SEATS
		_nearby.append(b)
		if held == b.words:
			b.grab_focus()


# --- The lobby

func _build_lobby() -> void:
	var hosting := _role == Net.Role.HOST
	_add("LEAVE", Rect2(40, 28, 130, 58), Menu.RED, leave_pressed.emit)
	_start = _row("CAR", Garage.CARS[net.me["car"]]["name"], Rect2(74, size.y - 98, 530, 54), func(by: int) -> void: car_turned.emit(by))
	if not hosting:
		return
	var left := size.x - 484.0
	_row("TRACK", String(net.rules["track_name"]).left(18), Rect2(left, 200, 424, 50), func(by: int) -> void: track_turned.emit(by))
	_row("LEVEL", CpuDriver.LEVELS[net.rules["level"]]["name"], Rect2(left, 262, 424, 50), func(by: int) -> void: rule_turned.emit("level", by))
	_row("CPU CARS", "ON" if net.rules["rivals"] else "OFF", Rect2(left, 324, 424, 50), func(by: int) -> void: rule_turned.emit("rivals", by))
	_row("UPGRADES", "ON" if net.rules["upgrades"] else "OFF", Rect2(left, 386, 424, 50), func(by: int) -> void: rule_turned.emit("upgrades", by))
	var go := _add("RACE!", Rect2(size.x - 312, size.y - 262, 240, 240), Menu.GREEN, start_pressed.emit, 62, InkButton.Look.BADGE)
	_start = go
	go.disabled = net.racing or not net.all_ready()


# --- Drawing

func _draw() -> void:
	match _role:
		Net.Role.OFF: _draw_door()
		Net.Role.JOINING: Ink.text(self, "JOINING...", Vector2(354, 320), 56)
		_: _draw_lobby()


func _draw_door() -> void:
	Ink.text(self, "NAME", Vector2(130, 208), 32)
	Ink.text(self, "OR JOIN WITH A CODE", Vector2(354, 428), 30, GOLD)
	if notice != "":
		Ink.text(self, notice, Vector2(354, 584), mini(28, int(1150.0 / notice.length())), Color(1.0, 0.55, 0.45), 8)
	else:
		Ink.text(self, "EVERYONE NEEDS THE SAME WI-FI OR HOTSPOT", Vector2(354, 584), 26, Color.WHITE, 8)
	var middle := size.x - 250.0
	Ink.plate(self, Rect2(middle - 212, 88, 424, 96 + 106 * maxi(_nearby.size(), 1)), Color(0.12, 0.07, 0.3, 0.92), 10)
	Ink.text(self, "GAMES NEARBY", Vector2(middle, 128), 44, GOLD)
	if net.found.is_empty():
		Ink.text(self, "LOOKING" + ".".repeat(1 + Time.get_ticks_msec() / 400 % 3), Vector2(middle, 210), 34)
	for i in _nearby.size():
		var game: Dictionary = net.found.values()[i] if i < net.found.size() else {}
		if not game.is_empty():
			var full: bool = game["players"] >= Net.SEATS
			Ink.text(self, "FULL" if full else "%d IN THE LOBBY%s" % [game["players"], ", RACING NOW" if game["racing"] else ""], Vector2(middle, 176 + i * 106 + 86), 22, Color.WHITE, 6)


func _draw_lobby() -> void:
	var y := 176.0
	for p in net.players:
		var mine: bool = p["id"] == net.me["id"]
		Ink.plate(self, Rect2(74, y, 530, 42), Menu.RED if mine else Color(0.17, 0.11, 0.36), 8)
		draw_string(Ink.FONT, Vector2(92, y + 31), p["name"], HORIZONTAL_ALIGNMENT_LEFT, 200, 28)
		draw_string(Ink.FONT, Vector2(300, y + 31), Garage.CARS[p["car"]]["name"], HORIZONTAL_ALIGNMENT_LEFT, 170, 24, Color(1, 1, 1, 0.75))
		var ready := net.ready(p)
		draw_string(Ink.FONT, Vector2(470, y + 31), "HOST" if p["id"] == 1 else "READY" if ready else "GETTING MAP", HORIZONTAL_ALIGNMENT_RIGHT, 122, 24, GOLD if p["id"] == 1 else STATUS_GO if ready else Color(1.0, 0.75, 0.4))
		y += 52.0
	if net.players.size() < 2:
		Ink.text(self, "WAITING FOR FRIENDS...", Vector2(340, y + 40), 32)
		Ink.text(self, "OR START NOW AND RACE THE CPU CARS", Vector2(340, y + 84), 24, Color.WHITE, 6)
	var middle := size.x - 272.0
	if _role == Net.Role.HOST:
		var here := JoinCode.encode(JoinCode.here())
		Ink.text(self, "JOIN CODE" if here != "" else "NO WI-FI", Vector2(middle, 40), 28, GOLD)
		if here != "":
			Ink.text(self, "%s %s" % [here.left(3), here.right(3)], Vector2(middle, 108), 92)
		else:
			Ink.text(self, "JOIN WI-FI OR TURN ON YOUR HOTSPOT", Vector2(middle, 100), 26, Color.WHITE, 6)
		return
	Ink.plate(self, Rect2(middle - 226, 96, 452, 342), Color(0.12, 0.07, 0.3, 0.92), 10)
	Ink.text(self, String(net.rules["track_name"]), Vector2(middle, 150), mini(56, int(760.0 / maxf(String(net.rules["track_name"]).length(), 1.0))), GOLD)
	var lines := ["%d %s" % [net.rules["laps"], "LAP" if net.rules["laps"] == 1 else "LAPS"], "CPU CARS: %s" % (CpuDriver.LEVELS[net.rules["level"]]["name"] if net.rules["rivals"] else "OFF"), "UPGRADES: %s" % ("ON" if net.rules["upgrades"] else "OFF")]
	for i in lines.size():
		Ink.text(self, lines[i], Vector2(middle, 214 + i * 46), 32)
	var status := "WAITING FOR THE HOST TO START"
	if net.share < 1.0:
		status = "GETTING THE MAP: %d%%" % int(net.share * 100.0)
	elif net.rules["busy"]:
		status = "THEY'RE RACING. YOU'RE IN THE NEXT ONE"
	Ink.text(self, status, Vector2(middle, 400), 30, STATUS_GO)
