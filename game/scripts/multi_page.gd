class_name MultiPage
extends Control
## The multiplayer menu: hosting, joining, and the lobby where everyone waits for the race.

signal host_pressed
signal join_pressed(address: String)
signal leave_pressed
signal start_pressed
signal name_picked(name: String)
signal car_turned(by: int)
signal track_wanted         ## the host wants to pick a track or a cup
signal keep_pressed         ## a guest wants the host's map
signal rule_turned(key: String, by: int)

const GOLD := Color(1.0, 0.85, 0.25)
const PLAIN := preload("res://fonts/Overpass.ttf")
const SHOWN := 5           ## nearby games on screen
const STATUS_GO := Color(0.45, 1.0, 0.55)

static var kept := ""      ## the last shared map saved to this phone
static var notice := ""    ## why the last game ended, or what was wrong with a code

var net: Net
var back: InkButton         ## the menu's button above this page
var _start: InkButton       ## where the highlight starts
var player_name := ""
var _name_box: LineEdit
var _code_box: LineEdit
var _nearby: Array[InkButton] = []
var _role := Net.Role.OFF
var _wanted := ""          ## the code of a hotspot's game being looked for
var _wanted_until := 0
var _spot := ""            ## what the hotspot was doing
var _qr: Array[PackedByteArray] = []
var _page_qr: Array[PackedByteArray] = []
var _recent: Array[InkButton] = []
static var invited := ""   ## the code this page was opened with
var _page := ""            ## where browsers find this game
static var _showing := 1   ## host: 0 no QR code, 1 the hotspot's or else the page's, 2 the page's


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
	var box: LineEdit = _name_box if _name_box and _name_box.has_focus() else _code_box if _code_box and _code_box.has_focus() else null
	if OS.has_feature("web"):
		position.y = -WebKeys.lift(box)
	else:
		position.y = -minf(DisplayServer.virtual_keyboard_get_height() * 0.5, 190.0) if box and DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0.0
	queue_redraw()
	if _wanted != "" and _role == Net.Role.OFF:
		_find_wanted()
	if _role == Net.Role.HOST:
		var now := Hotspot.status() + JoinCode.here()
		if now != _spot:
			_spot = now
			_qr.clear()
			_page_qr.clear()
			_page = ""
			if Hotspot.status() == "on":
				_qr = QrCode.make(Hotspot.code())
			if JoinCode.here() != "":
				# The website runs much faster on an iPhone, but opening it takes internet, which our hotspot hasn't got.
				if Hotspot.status() != "on" and RtcDoor.is_open():
					_page = RtcDoor.SITE + "#" + JoinCode.encode(JoinCode.here())
				elif net.door:
					_page = "http://%s:%d" % [JoinCode.here(), GuestDoor.PORT]
				if _page != "":
					_page_qr = QrCode.make(_page)
			_build()


func _find_wanted() -> void:
	for from: String in net.found:
		if net.found[from]["code"] == _wanted:
			_wanted = ""
			notice = ""
			join_pressed.emit(from)
			return
	if Time.get_ticks_msec() > _wanted_until:
		notice = "CAN'T FIND THAT GAME. JOIN ITS HOTSPOT IN WI-FI SETTINGS FIRST"
		_wanted = ""


func _switch_hotspot() -> void:
	if Hotspot.status() in ["on", "starting"]:
		Hotspot.stop()
	else:
		Hotspot.start()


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
		var join: Control = all.filter(func(c: Control) -> bool: return c is InkButton and c.words == "JOIN" and not c in _nearby and not c in _recent)[0]
		InkButton.link([[back], [_name_box, shuffle], [_start], [_code_box, join]] if _start != join else [[back], [_name_box, shuffle], [_code_box, join]])
		# Games nearby are a column of their own on the right.
		var column := _nearby + _recent
		InkButton.link(column.map(func(b: InkButton) -> Array: return [b]))
		for b in column:
			InkButton.lead(b, SIDE_LEFT, _start)
		for c: Control in [shuffle, _start, join]:
			InkButton.lead(c, SIDE_RIGHT, column[0] if not column.is_empty() else c)
		return
	var rows := all.filter(func(c: Control) -> bool: return c.look == InkButton.Look.ROW)
	var leave := all.filter(func(c: Control) -> bool: return c.look == InkButton.Look.PLATE)
	if rows.is_empty():
		InkButton.link([leave])
		return
	var mine: InkButton = rows.pop_front()
	var tiles := all.filter(func(c: Control) -> bool: return c.look == InkButton.Look.PHOTO)
	var choices := all.filter(func(c: Control) -> bool: return c.look == InkButton.Look.PLATE and c.position.y > 100.0)
	leave = leave.filter(func(c: Control) -> bool: return not c in choices)
	var lines := [leave] + rows.map(func(b: InkButton) -> Array: return [b])
	# Buttons among the rows go where they are on screen.
	for b: Control in choices:
		var k := 1
		while k < lines.size() and lines[k][0].position.y < b.position.y:
			k += 1
		lines.insert(k, [b])
	InkButton.link(lines + [tiles.slice(0, 2), tiles.slice(2, 4), [mine, _start if _start != mine and not _start in tiles else null]])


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
	var from := Net.page_host()
	if from != "":
		_start = _add("JOIN THE GAME", Rect2(74, 282, 566, 92), Menu.GREEN, func() -> void:
			_keep_name()
			join_pressed.emit(from), 52)
	elif Net.can_host():
		_start = _add("HOST A GAME", Rect2(74, 282, 566, 92), Menu.GREEN, func() -> void:
			_keep_name()
			host_pressed.emit(), 52)
	_code_box = _box(Rect2(74, 464, 370, 80), invited, "ABC234", 8, 50)
	if invited != "":
		notice = "PRESS JOIN TO RACE WITH YOUR FRIEND"
		invited = ""
	_code_box.text_changed.connect(func(typed: String) -> void:
		notice = ""
		var neat := JoinCode.tidy(typed)
		if neat != typed:
			_code_box.text = neat
			_code_box.caret_column = neat.length())
	_code_box.text_submitted.connect(func(_t: String) -> void: _use_code())
	var join := _add("JOIN", Rect2(470, 464, 170, 80), Menu.BLUE, _use_code, 46)
	if _start == null:
		_start = join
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
	if JoinCode.is_room(_code_box.text) and not Net.can_host():
		notice = "THAT CODE IS FROM AN OLDER GEOKART. SCAN THE HOST'S QR CODES"
		return
	if JoinCode.is_room(_code_box.text):
		# A hotspot's code says which game to look for, not where it is.
		_wanted = JoinCode.tidy(_code_box.text)
		_wanted_until = Time.get_ticks_msec() + 5000
		notice = "LOOKING FOR THAT GAME..."
		return
	var address := JoinCode.decode(_code_box.text)
	if address == "":
		notice = "THAT CODE ISN'T RIGHT. CHECK IT AND TRY AGAIN"
		return
	if Net.must_visit(address):
		notice = "GOING TO YOUR FRIEND'S PHONE..."
		Net.visit(address)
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
	_list_recent()


## Games joined before, in whatever room is left under the others.
func _list_recent() -> void:
	var held := ""
	for b in _recent:
		if b.has_focus():
			held = b.words
		b.queue_free()
	_recent.clear()
	var y := _recent_top() + 24.0
	for one: Array in RecentGames.all():
		if net.found.has(JoinCode.decode(one[0])) or y + 50.0 > size.y - 8.0:
			continue
		var b := _add("%s  %s" % [one[1], one[0]], Rect2(size.x - 440, y, 380, 50), Menu.BLUE, func() -> void:
			_code_box.text = one[0]
			_use_code(), 28)
		_recent.append(b)
		if held == b.words:
			b.grab_focus()
		y += 60.0


func _recent_top() -> float:
	return 516.0 if not Net.can_host() else 88.0 + 96.0 + 106.0 * maxi(_nearby.size(), 1) + 36.0


# --- The lobby

func _build_lobby() -> void:
	var hosting := _role == Net.Role.HOST
	if not hosting and not net.entry_of(1).is_empty():
		RecentGames.add(JoinCode.encode(net.joined), net.entry_of(1)["name"])
	_add("LEAVE", Rect2(40, 28, 130, 58), Menu.RED, leave_pressed.emit)
	_start = _row("CAR", Garage.CARS[net.me["car"]]["name"], Rect2(74, size.y - 98, 530, 54), func(by: int) -> void: car_turned.emit(by))
	var left := size.x - 484.0
	var voting: bool = net.rules["mode"] == Net.Mode.VOTE
	if hosting and Hotspot.possible():
		var words: String = {"on": "STOP HOTSPOT", "starting": "STARTING..."}.get(Hotspot.status(), "START HOTSPOT")
		var there := Rect2(left + 60, 78, 304, 58) if JoinCode.here() == "" else Rect2(360, 28, 220, 58)
		if JoinCode.here() == "" or net.rules["stage"] == "":
			_add(words, there, Menu.RED if Hotspot.status() == "on" else Menu.GREEN, _switch_hotspot, 30 if JoinCode.here() == "" else 26)
	if hosting and not (_qr.is_empty() and _page_qr.is_empty()):
		var shown := _qr_shown()
		_add(["SHOW QR", "HIDE QR", "HIDE QR"][shown] if shown != 1 or _page_qr.is_empty() else "NEXT QR", Rect2(190, 28, 150, 58), Menu.GREEN, func() -> void:
			_showing = 0 if shown == 2 or (shown == 1 and _page_qr.is_empty()) else 1 if shown == 0 and not _qr.is_empty() else 2
			_build(), 28)
	if voting and not net.racing and not net.rules["busy"]:
		_build_ballot(left, 298.0 if hosting else 150.0)
	if not hosting:
		var key: String = net.rules["track"]
		if key.begins_with("shared:") and net.share >= 1.0 and not voting:
			var saved := kept == key
			var keep := _add("SAVED TO YOUR MAPS" if saved else "KEEP THIS MAP", Rect2(size.x - 430, size.y - 196, 316, 58), Menu.GREEN, keep_pressed.emit, 30)
			keep.disabled = saved
		return
	_row("MODE", Net.MODE_NAMES[net.rules["mode"]], Rect2(left, 146, 424, 44), func(by: int) -> void: rule_turned.emit("mode", by))
	_row("TIME", Net.LOOK_NAMES[net.rules["look"]], Rect2(left, 195, 424, 44), func(by: int) -> void: rule_turned.emit("look", by))
	_row("WEATHER", Weather.shown(net.rules["weather"], net.rules["snowy"] or net.rules["mode"] != Net.Mode.SINGLE), Rect2(left, 244, 424, 44), func(by: int) -> void: rule_turned.emit("weather", by))
	if voting:
		var go_now := _add("GO NOW", Rect2(size.x - 372, size.y - 98, 200, 54), Menu.GREEN, func() -> void: net.close_vote(), 32)
		go_now.disabled = net.racing
		_start = go_now
		return
	var in_cup: bool = net.rules["mode"] == Net.Mode.CUP
	var what: String = net.cup.get("name", "PICK A CUP") if in_cup else net.rules["track_name"]
	var pick := _add("%s: %s" % ["CUP" if in_cup else "TRACK", what.left(20)], Rect2(left, 293, 424, 48), Menu.BLUE, track_wanted.emit, 28)
	pick.disabled = net.racing
	_row("LEVEL", CpuDriver.LEVELS[net.rules["level"]]["name"], Rect2(left, 346, 424, 44), func(by: int) -> void: rule_turned.emit("level", by))
	_row("CPU CARS", "ON" if net.rules["rivals"] else "OFF", Rect2(left, 395, 424, 44), func(by: int) -> void: rule_turned.emit("rivals", by))
	_row("UPGRADES", "ON" if net.rules["upgrades"] else "OFF", Rect2(left, 444, 424, 44), func(by: int) -> void: rule_turned.emit("upgrades", by))
	var go := _add("RACE!", Rect2(size.x - 312, size.y - 244, 226, 226), Menu.GREEN, start_pressed.emit, 58, InkButton.Look.BADGE)
	_start = go
	go.disabled = net.racing or not net.all_ready() or (in_cup and net.cup.is_empty())


## The four tracks up for the vote.
func _build_ballot(left: float, top: float) -> void:
	var ballot: Array = net.rules["ballot"]
	for i in ballot.size():
		var b := TrackTiles.tile([ballot[i][0], ballot[i][1]], Rect2(left + i % 2 * 218, top + i / 2 * 150, 206, 140), Menu.PURPLE, net.vote.bind(i), 24)
		var votes: int = net.rules["votes"][i] if i < net.rules["votes"].size() else 0
		b.value = str(votes) if votes > 0 else ""
		b.ring = GOLD if net.my_vote == i else Color.TRANSPARENT
		b.name = "Vote%d" % i
		add_child(b)
		if i == 0 and _role == Net.Role.GUEST:
			_start = b


# --- Drawing

func _draw() -> void:
	match _role:
		Net.Role.OFF: _draw_door()
		Net.Role.JOINING: Ink.text(self, "JOINING...", Vector2(354, 320), 56)
		_: _draw_lobby()


func _draw_clock(at: Vector2) -> void:
	if net.rules["stage"] != "":
		return
	var left := ceili((net.vote_ends - Time.get_ticks_msec()) / 1000.0)
	Ink.text(self, "VOTE, OR WAIT FOR FRIENDS" if net.players.size() < 2 and net.my_vote < 0 else "%d SECONDS LEFT" % maxi(left, 0), at, 28, STATUS_GO, 8)


func _draw_door() -> void:
	Ink.text(self, "NAME", Vector2(130, 208), 32)
	Ink.text(self, "OR JOIN WITH A CODE", Vector2(354, 428), 30, GOLD)
	if notice != "":
		Ink.text(self, notice, Vector2(354, 584), mini(28, int(1150.0 / notice.length())), Color(1.0, 0.55, 0.45), 8)
	else:
		Ink.text(self, "EVERYONE NEEDS THE SAME WI-FI OR HOTSPOT", Vector2(354, 584), 26, Color.WHITE, 8)
	var middle := size.x - 250.0
	if not _recent.is_empty():
		Ink.text(self, "PLAY AGAIN WITH", Vector2(middle, _recent_top() + 4), 26, GOLD, 8)
	if not Net.can_host():
		Ink.plate(self, Rect2(middle - 212, 150, 424, 330), Color(0.12, 0.07, 0.3, 0.92), 10)
		Ink.text(self, "HOW TO JOIN", Vector2(middle, 194), 44, GOLD)
		var steps := ["A FRIEND HOSTS A GAME", "IN THE ANDROID APP", "", "GET ON THE SAME WI-FI OR HOTSPOT,", "THEN TYPE THEIR JOIN CODE", "OR SCAN THEIR QR CODE"]
		for i in steps.size():
			Ink.text(self, steps[i], Vector2(middle, 252 + i * 36), 27, Color.WHITE, 6)
		return
	Ink.plate(self, Rect2(middle - 212, 88, 424, 96 + 106 * maxi(_nearby.size(), 1)), Color(0.12, 0.07, 0.3, 0.92), 10)
	Ink.text(self, "GAMES NEARBY", Vector2(middle, 128), 44, GOLD)
	if net.found.is_empty():
		Ink.text(self, "LOOKING" + ".".repeat(1 + Time.get_ticks_msec() / 400 % 3), Vector2(middle, 210), 34)
	for i in _nearby.size():
		var game: Dictionary = net.found.values()[i] if i < net.found.size() else {}
		if not game.is_empty():
			var full: bool = game["players"] >= Net.SEATS
			Ink.text(self, "FULL" if full else "%d IN THE LOBBY%s" % [game["players"], ", RACING NOW" if game["racing"] else ""], Vector2(middle, 176 + i * 106 + 86), 22, Color.WHITE, 6)


## Which code is on screen. The page's only shows by itself after the hotspot's, since most friends have the app.
func _qr_shown() -> int:
	if _showing == 1 and _qr.is_empty():
		return 0
	return 0 if _showing == 2 and _page_qr.is_empty() else _showing


## For friends without the app, such as on an iPhone: the game itself, from this phone.
func _draw_page() -> void:
	var side := 250.0
	var at := Vector2(354 - side / 2.0, size.y - side - 170.0)
	Ink.plate(self, Rect2(at - Vector2(130, 44), Vector2(side + 260, side + 100)), Color(0.12, 0.07, 0.3, 0.96), 10)
	Ink.text(self, "IPHONE OR LAPTOP ON THIS WI-FI? SCAN TO PLAY", at + Vector2(side / 2.0, -20), 23, GOLD, 6)
	QrCode.draw(self, _page_qr, Rect2(at, Vector2.ONE * side))
	draw_string(PLAIN, at + Vector2(-125, side + 27), _page.trim_prefix("https://"), HORIZONTAL_ALIGNMENT_CENTER, side + 250, 24)
	var words := "GOT GEOKART ON YOUR HOME SCREEN? TYPE THE JOIN CODE THERE"
	if _page.begins_with(RtcDoor.SITE):
		words = "NO INTERNET? OPEN %s:%d IN A BROWSER INSTEAD" % [JoinCode.here(), GuestDoor.PORT]
	elif net.door and net.door.failed:
		words = "THIS PHONE COULDN'T GET THE PAGE READY. IS IT FULL?"
	elif net.door and not net.door.ready:
		words = "GETTING THE PAGE READY..."
	Ink.text(self, words, at + Vector2(side / 2.0, side + 42), 19, Color.WHITE, 5)


## How friends get onto this phone's hotspot. After that the game shows up in their list.
func _draw_hotspot() -> void:
	var side := 250.0
	var at := Vector2(354 - side / 2.0, size.y - side - 170.0)
	Ink.plate(self, Rect2(at - Vector2(130, 44), Vector2(side + 260, side + 100)), Color(0.12, 0.07, 0.3, 0.96), 10)
	Ink.text(self, "SCAN WITH A CAMERA TO JOIN MY HOTSPOT", at + Vector2(side / 2.0, -20), 24, GOLD, 6)
	QrCode.draw(self, _qr, Rect2(at, Vector2.ONE * side))
	# Lettering with small letters, because a password has to be typed exactly.
	draw_string(PLAIN, at + Vector2(-125, side + 27), "%s    %s" % [Hotspot.network(), Hotspot.password()], HORIZONTAL_ALIGNMENT_CENTER, side + 250, 24)
	Ink.text(self, "THEN OPEN GEOKART AND JOIN MY GAME" if Hotspot.password() == Hotspot.PASSWORD else "FOR AN EASIER NAME, TURN ON WI-FI AND START THIS AGAIN", at + Vector2(side / 2.0, side + 42), 19, Color.WHITE, 5)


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
	var table: Array = net.rules["table"]
	if net.players.size() < 2:
		Ink.text(self, "WAITING FOR FRIENDS...", Vector2(340, y + 40), 32)
		Ink.text(self, "OR START NOW AND RACE THE CPU CARS", Vector2(340, y + 84), 24, Color.WHITE, 6)
		y += 100.0
	# How the cup stands, as far as there's room.
	for i in mini(table.size(), maxi(int((size.y - 150.0 - y) / 30.0), 0)):
		draw_string(Ink.FONT, Vector2(100, y + 34 + i * 30), "%d   %s" % [i + 1, table[i][0]], HORIZONTAL_ALIGNMENT_LEFT, 380, 24, GOLD if i == 0 else Color.WHITE)
		draw_string(Ink.FONT, Vector2(480, y + 34 + i * 30), str(table[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, 100, 24, GOLD if i == 0 else Color.WHITE)
	if net.rules["stage"] != "":
		Ink.text(self, net.rules["stage"], Vector2(400, 62), mini(30, int(900.0 / String(net.rules["stage"]).length())), GOLD, 8)
	if _role == Net.Role.HOST:
		match _qr_shown():
			1: _draw_hotspot()
			2: _draw_page()
	var middle := size.x - 272.0
	if _role == Net.Role.HOST:
		# The address says where to find this phone, on Wi-Fi and hotspots alike, which is all a browser has to go by.
		var here := JoinCode.encode(JoinCode.here())
		Ink.text(self, "JOIN CODE" if here != "" else "NO WI-FI", Vector2(middle, 40), 28, GOLD)
		if here != "":
			Ink.text(self, "%s %s" % [here.left(3), here.right(3)], Vector2(middle, 100), 84)
		else:
			var why: String = {"denied": "TURN ON LOCATION, WHICH ANDROID NEEDS FOR THIS", "busy": "TURN OFF YOUR OTHER HOTSPOT FIRST", "failed": "THAT DIDN'T WORK. TURN ON YOUR HOTSPOT IN SETTINGS"}.get(Hotspot.status(), "" if Hotspot.possible() else "JOIN WI-FI OR TURN ON YOUR HOTSPOT")
			Ink.text(self, why, Vector2(middle, 146 if Hotspot.possible() else 100), 22, Color.WHITE, 6)
		if net.rules["mode"] == Net.Mode.VOTE and not net.racing:
			_draw_clock(Vector2(middle, 608))
		return
	if net.rules["mode"] == Net.Mode.VOTE and not net.rules["busy"]:
		Ink.text(self, "VOTE FOR THE NEXT TRACK", Vector2(middle, 110), 36, GOLD)
		if net.share < 1.0:
			Ink.text(self, "GETTING THE MAP: %d%%" % int(net.share * 100.0), Vector2(middle, 480), 30, STATUS_GO)
		else:
			_draw_clock(Vector2(middle, 480))
		return
	Ink.plate(self, Rect2(middle - 226, 96, 452, 342), Color(0.12, 0.07, 0.3, 0.92), 10)
	Ink.text(self, String(net.rules["track_name"]), Vector2(middle, 150), mini(56, int(760.0 / maxf(String(net.rules["track_name"]).length(), 1.0))), GOLD)
	var lines := ["%d %s" % [net.rules["laps"], "LAP" if net.rules["laps"] == 1 else "LAPS"], "CPU CARS: %s" % (CpuDriver.LEVELS[net.rules["level"]]["name"] if net.rules["rivals"] else "OFF"), "UPGRADES: %s" % ("ON" if net.rules["upgrades"] else "OFF"), "TIME: %s" % Net.LOOK_NAMES[net.rules["look"]], "WEATHER: %s" % Weather.shown(net.rules["weather"], net.rules["snowy"])]
	for i in lines.size():
		Ink.text(self, lines[i], Vector2(middle, 200 + i * 37), 28)
	var status := "WAITING FOR THE HOST TO START"
	if net.share < 1.0:
		status = "GETTING THE MAP: %d%%" % int(net.share * 100.0)
	elif net.rules["busy"]:
		status = "THEY'RE RACING. YOU'RE IN THE NEXT ONE"
	Ink.text(self, status, Vector2(middle, 400), 30, STATUS_GO)
