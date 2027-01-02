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
signal cup_pressed(cup: int, fresh: bool)   ## fresh starts over instead of going on
signal race_picked(track: String)            ## a single race on a cup track
signal multi_opened(page: MultiPage)
signal host_track(id: String)               ## the host picked a track or a cup for everyone
signal host_cup(cup: int)
signal exit_pressed
signal trial_picked(id: String)             ## a time trial on any track
signal normal_picked                        ## a race instead
signal ghost_pasted(ghost: Ghost)
signal code_pasted(map: Dictionary)          ## a friend's map

enum Page { HOME, CUPS, CUP, SETUP, MAPS, MULTI, GARAGE, SETTINGS, PAUSE, DONE, TRACKS, MY_CUPS, NEW_CUP, HOST_TRACK, HOST_CUP, TRIAL }
const TILES := {Page.TRACKS: TrackTiles.Kind.TRACK, Page.MY_CUPS: TrackTiles.Kind.MY_CUPS, Page.NEW_CUP: TrackTiles.Kind.FOUR, Page.HOST_TRACK: TrackTiles.Kind.TRACK, Page.HOST_CUP: TrackTiles.Kind.CUP}
const RED := Color(0.95, 0.25, 0.4)
const GREEN := Color(0.15, 0.72, 0.35)
const BLUE := Color(0.1, 0.52, 0.86)
const ORANGE := Color(0.96, 0.52, 0.1)
const PURPLE := Color(0.27, 0.18, 0.52)
const LABELS := {"track": "TRACK", "solo": "MODE", "level": "DIFFICULTY", "look": "TIME OF DAY", "weather": "WEATHER", "car": "CAR", "camera": "CAMERA", "style": "ART STYLE", "tilt": "STEERING", "assist": "STEERING HELP", "smooth": "FRAME RATE", "detail": "DETAIL", "units": "UNITS", "lower": "LOWER SCREEN", "station": "RADIO", "music": "MUSIC", "sound": "SOUNDS"}
const PER_PAGE := 5

static var from_tiles := false     ## this single race was picked from all the tracks
static var from_trial := false
var _making := false        ## a card is being drawn
static var _last_words := ""       ## the message a ghost was last taken from
static var arrived := ""           ## said on the next page about ghosts
static var cup := 0                ## the cup being looked at; survives loading a track

var page := Page.HOME
var values := {}
var track_id := ""
var solo := false
var next_weather := 0              ## what the next race here would have
var ghost_note := ""
var track_name := ""
var custom := false                ## racing one of the player's own tracks
var bank := 0
var car := 0
var prize := 0                     ## coins won in the last race
var record := false               ## a time trial's best lap yet
var results: Array[Array] = []     ## [place, name, time or points, is player]
var in_cup := false                ## this race counts toward a cup
var medal := 0                     ## 1 to 3 when the final standings show a trophy
var cup_bonus := 0
var net: Net
var player_name := ""
var online := false                ## in a networked race
var unfinished := 0                ## people still racing, who the host waits for
var logo: Texture2D = preload("res://logo.png")
var _rows := {}
var _friend_for := []
var _friend_said := ""
var _go: InkButton
var _from := 0                     ## first saved track shown
var _update: InkButton             ## on the settings page, and on the first one when there's a new version
var _news := ""                    ## the newer version the main menu knows about
var _note := ""                    ## under the list of maps
var _sure := ""                    ## the track whose delete button was pressed once


var _page: Control          ## a page with its own buttons: garage or multiplayer
var _left := {}             ## page: the button that was highlighted on it
var _returning := false
var _garage_below: GaragePage
var _squeezed := {}             ## triggers held down
var _laid_out := Vector2.ZERO   ## the size the page was made for


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _exit_tree() -> void:
	_clear_below()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_inside_tree():
		Updates.look(get_tree())


## The garage's buttons, while they're on the lower screen.
func _below() -> GaragePage:
	var lower := LowerScreen.now()
	return lower.page.garage if lower and page == Page.GARAGE and is_instance_valid(lower.page.garage) else null


func _clear_below() -> void:
	if _garage_below and is_instance_valid(_garage_below):
		_garage_below.queue_free()
		_garage_below.get_parent().remove_child(_garage_below)
	_garage_below = null


func _process(_dt: float) -> void:
	# A browser's window shrinks for the keyboard. Starting over then would take the text box away.
	if size != _laid_out and not get_viewport().gui_get_focus_owner() is LineEdit:
		open(page)
	if visible and page == Page.HOME and _news != Updates.newer:
		open(page)
	if _update:
		_update.words = Updates.words() if Updates.newer != "" else "CHECK FOR UPDATES"
		_update.color = GREEN if Updates.newer != "" else PURPLE
	# The player has been waiting for this. Anywhere else, the button on the first page waits for them.
	if visible and page in [Page.HOME, Page.SETTINGS] and Updates.arrived():
		Updates.install()
	if page == Page.TRIAL and _page:
		_page.note = ghost_note
	if visible:
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		InkButton.show_focus = false
	elif _flips(event):
		InkButton.show_focus = true
		open(Page.TRIAL if page == Page.CUPS else Page.CUPS)
		accept_event()
	elif (event is InputEventKey or event is InputEventJoypadButton) and not event.is_pressed() and _below():
		# Buttons work on the way up, so the garage below needs to hear that too.
		_below().get_viewport().push_input(event)
		accept_event()
	elif (event is InputEventKey or event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6)) and event.is_pressed():
		var below := _below()
		var lost := (below.get_viewport() if below else get_viewport()).gui_get_focus_owner() == null
		InkButton.show_focus = true
		if lost:
			# The first press only shows where you are. Start and back go straight through.
			_focus_first()
			if not (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START) and not event.is_action_pressed("ui_cancel"):
				accept_event()
				return
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and _go:
			_go.pressed.emit()
			accept_event()
		elif event.is_action_pressed("ui_cancel"):
			if page == Page.PAUSE:
				go_pressed.emit()
			elif page == Page.DONE:
				quit_pressed.emit()   # the race has to end too, not just its page
			else:
				back()
			accept_event()
		elif below:
			below.get_viewport().push_input(event)
			accept_event()


## Whether this is a shoulder button or trigger going down on the cups or time trials, which switches between them.
func _flips(event: InputEvent) -> bool:
	var pressed := false
	if event is InputEventJoypadButton:
		pressed = event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		# One squeeze is one switch, however many events it sends.
		var held: bool = _squeezed.get(event.axis, false)
		_squeezed[event.axis] = event.axis_value > (0.3 if held else 0.6)
		pressed = _squeezed[event.axis] and not held
	return pressed and page in [Page.CUPS, Page.TRIAL]


## Up one page. False when already at the top.
func back() -> bool:
	if page == Page.HOME:
		return false
	if page == Page.MULTI and net.role != Net.Role.OFF:
		net.leave()
		return true
	_returning = true
	open({Page.SETUP: Page.TRIAL if from_trial else Page.TRACKS if from_tiles else Page.MAPS if custom else Page.CUP, Page.CUP: Page.CUPS if cup < Cups.LIST.size() else Page.MY_CUPS, Page.TRACKS: Page.CUPS, Page.MY_CUPS: Page.CUPS, Page.NEW_CUP: Page.MY_CUPS, Page.HOST_TRACK: Page.MULTI, Page.HOST_CUP: Page.MULTI}.get(page, Page.HOME))
	_returning = false
	return true


func open(value: Page) -> void:
	# Going back, or reopening the same page, puts the highlight where it was.
	var held := get_viewport().gui_get_focus_owner() as InkButton if is_inside_tree() else null
	if held and held.get_parent() == self:
		_left[page] = held.words
	var again := _returning or value == page
	page = value
	_laid_out = size
	# It stays on between games, so friends only join it once. A menu that was just made lays out its home page even
	# when it's hidden behind a race, and that must not cut everyone off.
	if page == Page.HOME and net and net.role == Net.Role.OFF:
		Hotspot.stop()
	_go = null
	_page = null
	_update = null
	_news = Updates.newer
	_rows.clear()
	_sure = ""
	_note = ""
	ghost_note = ""
	if arrived != "" and page in [Page.SETUP, Page.TRIAL]:
		ghost_note = arrived
		arrived = ""
	for child in get_children():
		child.queue_free()
	_clear_below()
	match page:
		Page.HOME: _home()
		Page.CUPS: _cups()
		Page.CUP: _cup()
		Page.SETUP: _setup()
		Page.MAPS: _maps()
		Page.MULTI: _multi()
		Page.TRACKS, Page.MY_CUPS, Page.NEW_CUP, Page.HOST_TRACK, Page.HOST_CUP: _tiles()
		Page.TRIAL: _trial()
		Page.GARAGE: _garage()
		Page.SETTINGS:
			_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
			var rows := ["station", "music", "sound", "camera", "style", "detail", "smooth", "tilt", "assist", "units"]
			if LowerScreen.possible():
				rows.append("lower")
			_add_rows(rows, 168, 54 if rows.size() < 11 else 50)
			if Updates.possible():
				_update = _add("CHECK FOR UPDATES", Rect2(size.x - 400, size.y - 104, 340, 62), PURPLE, func() -> void:
					if Updates.newer != "":
						Updates.get_it(get_tree())
					else:
						Updates.check(get_tree()), 30)
		Page.PAUSE:
			_add_rows(["assist", "tilt", "camera", "station", "music", "sound", "style", "smooth"], 138, 56)
			if not online:
				_add("RESTART", Rect2(74, size.y - 120, 220, 64), ORANGE, restart_pressed.emit, 38)
			_add("LEAVE", Rect2(74 if online else 334, size.y - 120, 220, 64), RED, quit_pressed.emit, 38)
			_add_go("RESUME", 56)
		Page.DONE:
			_add("LEAVE" if online else "RETURN" if solo else "MENU", Rect2(74, size.y - 120, 220, 64), PURPLE, quit_pressed.emit, 38)
			if not online:
				_add_go("AGAIN!" if not in_cup else "FINISH" if Cups.last_race() else "NEXT", 56)
			elif net.role == Net.Role.HOST:
				_add_go("LOBBY", 60)
	opened.emit(page)
	refresh()
	_link()
	if InkButton.show_focus:
		_focus_first(_left.get(page, "") if again else "")


## Lays out where the D-pad goes on each page.
func _link() -> void:
	var all := get_children().filter(func(c: Node) -> bool: return c is InkButton and not c.is_queued_for_deletion())
	var top := all.filter(func(b: InkButton) -> bool: return b.words in ["BACK", "DELETE CUP", "SURE?", "CUPS", "TIME TRIAL"] and b.position.y < 60.0)
	var rows := all.filter(func(b: InkButton) -> bool: return b.look == InkButton.Look.ROW)
	var lines := [top]
	var rest := all.filter(func(b: InkButton) -> bool: return b != _go and not b in top and not b in rows)
	match page:
		Page.GARAGE, Page.MULTI, Page.TRACKS, Page.MY_CUPS, Page.NEW_CUP, Page.HOST_TRACK, Page.HOST_CUP, Page.TRIAL: return   # these pages do their own
		Page.HOME: lines += [rest.slice(0, 3), rest.slice(3)]
		Page.CUPS: lines += [rest.slice(0, 5), rest.slice(5, 10), rest.slice(10)]
		Page.CUP: lines += [rest.slice(0, 4)] + rows.map(func(r: InkButton) -> Array: return [r]) + [rest.slice(4) + [_go]]
		Page.MAPS:
			for i in range(0, rest.size(), 3):
				lines.append(rest.slice(i, i + 3))
			lines.append([_go])
		_: lines += rows.map(func(r: InkButton) -> Array: return [r]) + [rest + [_go]]
	InkButton.link(lines)
	if page == Page.CUP:
		# START sits beside the rows, right under the pictures.
		InkButton.lead(_go, SIDE_TOP, rest[3])
		if rest.size() == 4:
			InkButton.lead(_go, SIDE_LEFT, rows[-1])
	elif page == Page.MAPS:
		for i in range(2, rest.size(), 3):
			InkButton.lead(rest[i], SIDE_RIGHT, _go)
		if not rest.is_empty():
			InkButton.lead(rest[-1], SIDE_RIGHT, _go)
			InkButton.lead(_go, SIDE_LEFT, rest[mini(2, rest.size() - 1)])


func _focus_first(words := "") -> void:
	if _page and _page.first():
		_page.first().grab_focus()
		return
	for child in get_children():
		if words != "" and child is InkButton and not child.is_queued_for_deletion() and child.words == words:
			child.grab_focus()
			return
	var first: InkButton = _go
	for child in get_children():
		if first == null and child is InkButton and not child.is_queued_for_deletion() and child.words != "BACK" and not (page == Page.CUPS and child.position.y < 60.0):
			first = child
	for child in get_children():
		if first == null and child is InkButton and not child.is_queued_for_deletion():
			first = child
	if first:
		first.grab_focus()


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
	if OS.has_feature("web"):
		keys = keys.filter(func(key: String) -> bool: return key != "tilt")   # browsers don't say how a phone is held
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
	var cards := [["CUPS", "57 REAL ROADS, 10 TROPHIES", RED, _trophy.bind(1.0, Color(1.0, 0.8, 0.2)), open.bind(Page.CUPS)], ["CUSTOM MAPS", "RACE ANYWHERE ON EARTH", BLUE, _globe, open.bind(Page.MAPS)], ["MULTIPLAYER", "SAME WI-FI OR HOTSPOT" if Net.can_host() else "JOIN A FRIEND'S GAME", ORANGE, _friends, open.bind(Page.MULTI)]]
	for i in 3:
		var card := _add(cards[i][0], Rect2(left + i * (wide + gap), top, wide, tall), cards[i][2], cards[i][4], 52, InkButton.Look.CARD)
		card.value = cards[i][1]
		card.art = cards[i][3]
	_add("GARAGE", Rect2(size.x / 2 - 345, size.y - 84, 210, 58), PURPLE, open.bind(Page.GARAGE), 32)
	_add("SETTINGS", Rect2(size.x / 2 - 105, size.y - 84, 210, 58), PURPLE, open.bind(Page.SETTINGS), 32)
	if Updates.newer != "":
		_update = _add(Updates.words(), Rect2(40, 28, 300, 58), GREEN, Updates.get_it.bind(get_tree()), 28)
	if not OS.has_feature("web"):
		_add("EXIT", Rect2(size.x / 2 + 135, size.y - 84, 210, 58), PURPLE, exit_pressed.emit, 32)


func _cups() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	_tabs()
	var gap := 20.0
	var wide := (size.x - 120.0 - gap * 4.0) / 5.0
	var tall := (size.y - 150.0 - gap - 104.0) / 2.0
	for i in Cups.LIST.size():
		var c := Cups.LIST[i]
		var card := _add(c["name"], Rect2(60 + (i % 5) * (wide + gap), 150 + (i / 5) * (tall + gap), wide, tall), c["color"], func() -> void:
			cup = i
			open(Page.CUP), 38, InkButton.Look.PHOTO)
		card.name = "Cup%d" % i
		card.photo = Cups.picture(c["tracks"][0][0])
		var won := Cups.trophy(i)
		if won > 0:
			card.art = _trophy.bind(0.42, Cups.MEDALS[won - 1])
		if Cups.run.get("cup", -1) == i:
			card.value = "%d/4" % (int(Cups.run["race"]) + 1)
	_add("ALL TRACKS", Rect2(size.x / 2 - 270, size.y - 80, 250, 58), BLUE, open.bind(Page.TRACKS), 32)
	_add("MY CUPS", Rect2(size.x / 2 + 20, size.y - 80, 250, 58), GREEN, open.bind(Page.MY_CUPS), 32)


## Cups or time trials. L and R switch, too.
func _tabs() -> Array[InkButton]:
	var out: Array[InkButton] = []
	for tab: Array in [["CUPS", Page.CUPS, -270.0], ["TIME TRIAL", Page.TRIAL, 10.0]]:
		var b := _add(tab[0], Rect2(size.x / 2 + tab[2], 26, 260, 62), RED if tab[1] == page else PURPLE, func() -> void:
			if tab[1] != page:
				open(tab[1]), 40)
		out.append(b)
	return out


func _trial() -> void:
	var back_button := _add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	var list := TimeList.new()
	list.above = [back_button] as Array[InkButton]
	list.above.append_array(_tabs())
	list.above.append(_add("ADD GHOST", Rect2(size.x - 262, 28, 214, 58), BLUE, _add_ghost, 30))
	list.picked.connect(func(id: String) -> void:
		from_trial = true
		trial_picked.emit(id))
	add_child(list)
	_page = list


func _cup() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	cup = clampi(cup, 0, Cups.all().size() - 1)
	if not Cups.playing:
		StreetStore.prepare(get_tree(), Cups.coming(cup))
	var c := Cups.all()[cup]
	if c.has("mine"):
		var drop := _add("DELETE CUP", Rect2(194, 28, 190, 58), RED, Callable(), 28)
		drop.pressed.connect(func() -> void:
			if drop.words == "SURE?":
				Cups.drop_cup(cup)
				open(Page.MY_CUPS)
			drop.words = "SURE?")
	var gap := 20.0
	var wide := (size.x - 120.0 - gap * 3.0) / 4.0
	for i in 4:
		var t: Array = c["tracks"][i]
		var card := TrackTiles.tile(t, Rect2(60 + i * (wide + gap), 176, wide, wide * 0.56 + 50.0), c["color"], func() -> void:
			from_tiles = false
			_one_race(t[0]), 34)
		add_child(card)
		card.disabled = t[1] == ""
		card.name = "Race%d" % i
		card.value = str(i + 1)
	if Cups.run.get("cup", -1) == cup:
		_add("START OVER", Rect2(74, size.y - 100, 240, 60), ORANGE, func() -> void: cup_pressed.emit(cup, true), 32)
		_add_rows(["weather", "car"], size.y - 218, 56)
		_go = _add("RACE %d" % (int(Cups.run["race"]) + 1), _badge_spot(), GREEN, func() -> void: cup_pressed.emit(cup, false), 50, InkButton.Look.BADGE)
	else:
		_add_rows(["level", "weather", "car"], size.y - 218, 56)
		_go = _add("START", _badge_spot(), GREEN, func() -> void: cup_pressed.emit(cup, true), 56, InkButton.Look.BADGE)
	_go.disabled = not Cups.whole(cup)


## A single race, on a built-in track or one of the player's own.
func _one_race(id: String) -> void:
	from_trial = false
	normal_picked.emit()
	if Track.comes_with(id):
		race_picked.emit(id)
	else:
		track_picked.emit(id)


func _tiles() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	var here := TrackTiles.make(TILES[page])
	here.back = get_child(get_child_count() - 1)
	here.picked.connect(func(id: String) -> void:
		if page == Page.HOST_TRACK:
			host_track.emit(id)
			return
		from_tiles = true
		_one_race(id))
	here.cup_picked.connect(func(which: int) -> void:
		if page == Page.HOST_CUP:
			host_cup.emit(which)
			return
		cup = which
		open(Page.CUP))
	here.new_cup.connect(open.bind(Page.NEW_CUP))
	here.four_picked.connect(func(ids: Array) -> void:
		cup = Cups.add_cup(Cups.free_name(), ids)
		open(Page.CUP))
	add_child(here)
	_page = here


## Browsers can't reach other devices, so this leads to the app that can.
func _badge_spot() -> Rect2:
	return Rect2(size.x - 290, size.y - 256, 240, 240)


func _setup() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	_add_rows(["solo", "level", "look", "weather", "car"], 210)
	_add_go("RACE!")
	if solo:
		_ghost_buttons()


## Sending and getting ghosts, on a time trial's page.
func _ghost_buttons() -> void:
	var left := size.x - 460.0
	var own := Records.ghost(track_id, next_weather) != null
	var send := _add("SHARE LINK", Rect2(left, 262, 194, 50), GREEN, _share_ghost.bind(false), 26)
	var card := _add("SHARE CARD", Rect2(left + 210, 262, 194, 50), GREEN, _share_ghost.bind(true), 26)
	send.disabled = not own
	card.disabled = not own
	var friend := Records.ghost(track_id, next_weather, true)
	_add("ADD A FRIEND'S GHOST" if friend == null else "ADD GHOST", Rect2(left, 324, 404 if friend == null else 194, 50), BLUE, _add_ghost, 26)
	if friend:
		var drop := _add("REMOVE GHOST", Rect2(left + 210, 324, 194, 50), RED, Callable(), 26)
		drop.pressed.connect(func() -> void:
			if drop.words == "SURE?":
				Records.drop_friend(track_id, next_weather)
				open(Page.SETUP)
				ghost_note = "%s'S GHOST IS GONE" % (friend.name if friend.name != "" else "YOUR FRIEND")
				return
			drop.words = "SURE?")


func _share_ghost(as_card: bool) -> void:
	var link := Records.link(track_id, next_weather)
	if link == "":
		ghost_note = "THIS ONE CAN'T BE SENT"
		return
	var words := "Beat my ghost on %s in GeoKart: %s!" % [track_name, Main.clock(Records.best(track_id, next_weather))]
	if not as_card:
		Links.share(words + " " + link)
		ghost_note = "" if Links.sheets() else "COPIED. PASTE IT INTO A MESSAGE TO A FRIEND"
		return
	if _making:
		return
	_making = true
	ghost_note = "DRAWING THE CARD..."
	var card: Image = await GhostCard.make(get_tree(), track_id, next_weather)
	_making = false
	ghost_note = Links.share_picture(card, words, GhostCard.file_name(track_id, next_weather)) if card else "THIS LAP IS TOO LONG FOR A CARD. SHARE THE LINK"


## From a copied message, or else from a picture. Browsers ask which.
func _add_ghost() -> void:
	if OS.has_feature("web"):
		Links.paste(_take, true)
		return
	var words := DisplayServer.clipboard_get()
	if words != _last_words and (GhostCode.read(words) or MapCode.read(words).has("ghost") or GhostCode.old_news(words) != ""):
		_last_words = words
		_take(words)
	else:
		Links.pick_picture(_take)


func _draw_times() -> void:
	var left := size.x - 460.0
	Ink.plate(self, Rect2(left, 92, 404, 158), Color(0.12, 0.07, 0.3, 0.92), 12)
	for w in 3:
		var y := 122.0 + w * 34.0
		var best := Records.best(track_id, w)
		draw_string(Ink.FONT, Vector2(left + 26, y + 10), "BEST IN " + ["CLEAR WEATHER", "RAIN", "SNOW"][w], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE if w == next_weather else Color(1, 1, 1, 0.55))
		draw_string(Ink.FONT, Vector2(left, y + 10), Main.clock(best), HORIZONTAL_ALIGNMENT_RIGHT, 380, 28, Color(1.0, 0.85, 0.25) if w == next_weather else Color(1, 1, 1, 0.55))
	if _friend_for != [track_id, next_weather, ghost_note]:
		_friend_for = [track_id, next_weather, ghost_note]
		var friend := Records.ghost(track_id, next_weather, true)
		_friend_said = "%s'S GHOST: %s" % [friend.name, Main.clock(friend.time)] if friend else "NO FRIEND'S GHOST HERE YET"
	Ink.text(self, _friend_said, Vector2(left + 202, 228), 22, Color(1.0, 0.72, 0.45), 8)
	if ghost_note != "":
		Ink.text(self, ghost_note, Vector2(left + 202, 398), mini(22, int(760.0 / maxf(ghost_note.length(), 1.0))), Color.WHITE, 8)


func _garage() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	var here := GaragePage.make(car)
	var lower := LowerScreen.now()
	here.car_turned.connect(func(by: int) -> void:
		changed.emit("car", by)
		here.set_car(car))
	here.dressed.connect(dressed.emit)
	here.bought.connect(func() -> void: bank = Shop.bank)
	if lower:
		# The car gets the whole top screen.
		var room := Vector2(lower.view.size_2d_override)
		here.below = true
		here.scale = Vector2.ONE * room.y / 720.0
		here.size = room / here.scale
		here.position.x = (room.x - 704.0 * here.scale.x) / 2.0
		_garage_below = here
		lower.page.garage = here
		lower.page.add_child(here)
	else:
		here.back = get_child(get_child_count() - 1)
		add_child(here)
		move_child(here, 0)
	_page = here


func _multi() -> void:
	if net.role == Net.Role.OFF:
		_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	var here := MultiPage.make(net, player_name)
	here.back = get_child(get_child_count() - 1) as InkButton if net.role == Net.Role.OFF else null
	add_child(here)
	_page = here
	multi_opened.emit(here)


func _maps() -> void:
	_add("BACK", Rect2(40, 28, 130, 58), PURPLE, back)
	var tracks := TrackShelf.all()
	_from = clampi(_from, 0, maxi(tracks.size() - 1, 0) / PER_PAGE * PER_PAGE)
	for i in range(_from, mini(_from + PER_PAGE, tracks.size())):
		var t := tracks[i]
		var y := 196.0 + (i - _from) * 78.0
		var words := "%s   %s" % [t["name"], Units.far(t["length"])]
		var pick := _add(words, Rect2(74, y, 368, 58), PURPLE, func() -> void:
			from_tiles = false
			_one_race(t["id"]), mini(30, int(640.0 / words.length())))
		pick.name = "Track%d" % i
		_add("LINK", Rect2(460, y, 88, 58), GREEN, _share_map.bind(t, false), 26)
		_add("CARD", Rect2(562, y, 88, 58), GREEN, _share_map.bind(t, true), 26)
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
	if OS.has_feature("web"):
		_add("ADD A MAP", Rect2(size.x - 356, 100, 286, 58), GREEN, func() -> void: Links.paste(_take, true), 30)
	else:
		_add("PASTE LINK", Rect2(size.x - 410, 100, 180, 58), GREEN, func() -> void: Links.paste(_take), 28)
		_add("ADD CARD", Rect2(size.x - 210, 100, 170, 58), GREEN, func() -> void: Links.pick_picture(_take), 28)
	_go = _add("NEW MAP", Rect2(size.x - 360, size.y - 340, 306, 306), BLUE, make_pressed.emit, 60, InkButton.Look.BADGE)


## Sends one of the player's maps, as a link or a card.
func _share_map(t: Dictionary, as_card: bool) -> void:
	var link := TrackShelf.link(t["id"])
	if link == "":
		_note = "THIS ONE IS TOO OLD TO SEND. BUILD IT AGAIN FIRST"
		return
	var words := "Race my map %s in GeoKart!" % t["name"]
	if not as_card:
		Links.share(words + " " + link)
		_note = "" if Links.sheets() else "COPIED. PASTE IT INTO A MESSAGE TO A FRIEND"
		return
	if _making:
		return
	_making = true
	_note = "DRAWING THE CARD..."
	var card: Image = await GhostCard.make_map(get_tree(), t["id"], player_name)
	_making = false
	_note = Links.share_picture(card, words, GhostCard.map_file(t["id"])) if card else "THIS ROUTE IS TOO LONG FOR A CARD. SEND THE LINK"


## A map, a ghost, or both, from a message or a card. Any page takes any of them.
func _take(words: String) -> void:
	var map := MapCode.read(words)
	if not map.is_empty():
		code_pasted.emit(map)
		return
	var ghost := GhostCode.read(words)
	if ghost:
		ghost_pasted.emit(ghost)
		return
	var why := GhostCode.old_news(words)
	if page == Page.MAPS:
		_note = why if why != "" else "NO MAP IN THAT MESSAGE OR PICTURE"
	else:
		ghost_note = why if why != "" else "NO GHOST IN THAT. ASK FOR IT AGAIN"


# --- Drawing
func _draw() -> void:
	if _below():
		Ink.text(self, Garage.CARS[car]["name"], Vector2(size.x / 2, 60), 64, Color(1.0, 0.85, 0.25))
		Ink.text(self, "DRAG TO SPIN, PINCH TO ZOOM", Vector2(size.x / 2, size.y - 40), 24, Color(1, 1, 1, 0.8), 6)
	elif page == Page.GARAGE:
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(774, 0), Vector2(654, size.y), Vector2(0, size.y)]), Color(0.09, 0.04, 0.25, 0.9))
		draw_line(Vector2(774, 0), Vector2(654, size.y), Color(1.0, 0.3, 0.4), 8, true)
		Ink.text(self, "GARAGE", Vector2(420, 110), 60, Color(1.0, 0.85, 0.25))
	elif TILES.has(page) or page == Page.TRIAL:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.04, 0.25, 0.85))
	elif page == Page.CUPS or page == Page.CUP:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.04, 0.25, 0.72))
		if page == Page.CUP:
			Ink.text(self, ("%s" if Cups.all()[cup].has("mine") else "%s CUP") % Cups.all()[cup]["name"], Vector2(size.x / 2, 74), 64, Color(1.0, 0.85, 0.25))
		if page == Page.CUP:
			var going: bool = Cups.run.get("cup", -1) == cup
			Ink.text(self, "%s, %d POINTS SO FAR" % [CpuDriver.LEVELS[Cups.run["level"]]["name"], Cups.run["points"][0]] if going else "FOUR RACES FOR THE TROPHY, OR TAP ONE TO RACE JUST THAT" if Cups.whole(cup) else "ONE OF THESE MAPS WAS DELETED, SO THIS CUP CAN'T BE RACED", Vector2(size.x / 2, 134), 28, Color.WHITE, 8)
			for i in CpuDriver.LEVELS.size():
				var won := Cups.trophy(cup, i)
				var at := Vector2(size.x * 0.5 + 40 + i * 88, size.y - 130)
				_trophy(self, at, 0.55, Cups.MEDALS[won - 1] if won > 0 else Color(0.3, 0.26, 0.45), "" if won == 0 else str(won))
				Ink.text(self, CpuDriver.LEVELS[i]["name"], at + Vector2(0, 58), 22, Color.WHITE, 8)
	elif page == Page.HOME:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.04, 0.25, 0.5))
		var beat := 1.0 + 0.012 * sin(Time.get_ticks_msec() * 0.004)
		var tall := minf(size.y - 412.0 - 24.0, (size.x - 90.0) * logo.get_height() / logo.get_width()) * beat
		var wide := tall * logo.get_width() / logo.get_height()
		draw_texture_rect(logo, Rect2(Vector2(size.x / 2, 12 + (size.y - 436.0) / 2.0) - Vector2(wide, tall) / 2.0, Vector2(wide, tall)), false)
	else:
		var edge := 760.0 if page == Page.MAPS else 704.0
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(edge + 70, 0), Vector2(edge - 50, size.y), Vector2(0, size.y)]), Color(0.09, 0.04, 0.25, 0.88))
		draw_line(Vector2(edge + 70, 0), Vector2(edge - 50, size.y), Color(1.0, 0.3, 0.4), 8, true)
		var title: String = {Page.SETUP: track_name, Page.MAPS: "YOUR MAPS", Page.MULTI: "MULTIPLAYER" if net.role in [Net.Role.OFF, Net.Role.JOINING] else "LOBBY", Page.GARAGE: "GARAGE", Page.SETTINGS: "SETTINGS", Page.PAUSE: "PAUSED", Page.DONE: ("FINAL STANDINGS" if Cups.last_race() else "AFTER RACE %d" % (int(Cups.run["race"]) + 1)) if in_cup and not Cups.run.is_empty() else "RESULTS"}[page]
		Ink.text(self, title, Vector2(354, 140 if page != Page.PAUSE and page != Page.DONE else 90), mini(64, int(900.0 / maxf(title.length(), 1.0))), Color(1.0, 0.85, 0.25))
	if page in [Page.CUPS, Page.TRIAL] and not Input.get_connected_joypads().is_empty():
		for side: Array in [["L", -308.0], ["R", 308.0]]:
			var at := Vector2(size.x / 2 + side[1], 57)
			draw_circle(at, 25, Ink.DARK)
			draw_circle(at, 21, PURPLE)
			Ink.text(self, side[0], at, 30, Color(1.0, 0.85, 0.25), 10)
	match page:
		Page.SETTINGS:
			var middle := Vector2(size.x - 230, size.y - 178 if Updates.possible() else size.y - 60)
			var tall := 100.0 if Updates.possible() and Updates.said != "" else 60.0
			Ink.plate(self, Rect2(middle - Vector2(190, 30), Vector2(380, tall)), Color(0.12, 0.07, 0.3, 0.92), 10)
			Ink.text(self, "GEOKART " + Updates.version(), middle, 36, Color(1.0, 0.85, 0.25), 8)
			if Updates.possible():
				Ink.text(self, Updates.said, middle + Vector2(0, 42), 24, Color.WHITE, 8)
			_draw_diary(middle.y - 50.0)
		Page.SETUP:
			if solo:
				_draw_times()
			elif ghost_note != "":
				Ink.text(self, ghost_note, Vector2(size.x - 258, 120), mini(26, int(760.0 / ghost_note.length())), Color.WHITE, 8)
		Page.MAPS:
			if TrackShelf.all().is_empty():
				_lines(["NOTHING HERE YET", "TAP NEW MAP, FIND A PLACE YOU LOVE,", "AND RACE THROUGH ITS REAL STREETS"], 260)
			if _note != "":
				Ink.text(self, _note, Vector2(size.x - 226, 190), mini(22, int(780.0 / _note.length())), Color.WHITE, 8)
	if page == Page.PAUSE and online:
		Ink.text(self, "THE RACE KEEPS GOING", Vector2(470, size.y - 88), 26, Color(1.0, 0.85, 0.25), 8)
	if page == Page.DONE and online and (net.role != Net.Role.HOST or unfinished > 0):
		Ink.text(self, "WAITING FOR THE HOST" if net.role != Net.Role.HOST else "%d STILL RACING" % unfinished, Vector2(size.x - 210, size.y - 350), 30, Color.WHITE, 8)
	if page != Page.PAUSE and page != Page.MULTI and page != Page.TRIAL and not TILES.has(page):
		Ink.text(self, "%d COINS" % bank, Vector2(size.x - 130, size.y - 55 if page == Page.HOME else 48.0), 34, Color(1.0, 0.85, 0.25))
	if page == Page.DONE and solo and record and not online:
		Ink.text(self, "NEW RECORD!", Vector2(size.x - 300, 250), 72, Color(1.0, 0.85, 0.25))
	if page == Page.DONE and medal > 0:
		_trophy(self, Vector2(size.x - 470, 300), 1.9, Cups.MEDALS[medal - 1], str(medal))
		Ink.text(self, "%s! +%d COINS" % [Cups.MEDAL_NAMES[medal - 1], cup_bonus], Vector2(size.x - 470, 450), 44, Cups.MEDALS[medal - 1])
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


## In a browser: how the last visits ended, for a screenshot when a phone keeps reloading the page.
func _draw_diary(bottom: float) -> void:
	var visits := Diary.told()
	if visits.is_empty():
		return
	var left := 800.0
	var y := 124.0
	Ink.text(self, "LAST VISITS: GAME + GRAPHICS + SOUND", Vector2(left + 215, y - 26), 24, Color(1.0, 0.85, 0.25), 8)
	for visit: Array in visits:
		var tall := visit.size() * 28.0 + 14.0
		if y + tall > bottom:
			break
		Ink.plate(self, Rect2(left, y, size.x - left - 40, tall), Color(0.12, 0.07, 0.3, 0.92), 8)
		for i in visit.size():
			draw_string(Ink.FONT, Vector2(left + 24, y + 29 + i * 28), str(visit[i]), HORIZONTAL_ALIGNMENT_LEFT, size.x - left - 88, 22, Color(1.0, 0.85, 0.25) if i == 0 else Color.WHITE)
		y += tall + 12.0


func _lines(words: Array, top: float) -> void:
	for i in words.size():
		Ink.text(self, words[i], Vector2(354, top + i * 44), 27, Color.WHITE, 8)


func _trophy(ci: CanvasItem, spot: Vector2, scale_by: float, metal: Color, number := "1") -> void:
	ci.draw_set_transform(spot, 0.0, Vector2.ONE * scale_by)
	var at := Vector2.ZERO
	for layer: Array in [[7.0, Ink.DARK], [0.0, metal]]:
		var g: float = layer[0]
		var color: Color = layer[1]
		for side: float in [-1.0, 1.0]:
			ci.draw_arc(at + Vector2(side * 44, -24), 20, 0, TAU, 24, color, 9 + g * 2, true)
		ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-50 - g, -58 - g), at + Vector2(50 + g, -58 - g), at + Vector2(38 + g, 4), at + Vector2(12 + g, 26 + g), at + Vector2(-12 - g, 26 + g), at + Vector2(-38 - g, 4)]), color)
		ci.draw_rect(Rect2(at + Vector2(-9 - g, 20 - g), Vector2(18 + g * 2, 26 + g * 2)), color)
		ci.draw_rect(Rect2(at + Vector2(-34 - g, 44 - g), Vector2(68 + g * 2, 16 + g * 2)), color)
	ci.draw_set_transform(Vector2.ZERO)
	if number != "":
		Ink.text(ci, number, spot + Vector2(0, -20) * scale_by, int(50 * scale_by))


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
