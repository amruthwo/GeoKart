class_name TrackTiles
extends Control
## Pictures of tracks or cups to pick from, a screenful at a time.

signal picked(id: String)       ## one track
signal cup_picked(cup: int)
signal four_picked(ids: Array)  ## for a cup of the player's own
signal new_cup

enum Kind { TRACK, CUP, MY_CUPS, FOUR, TIMES }
const COLS := 4
const TABS: Array[String] = ["CUP TRACKS", "MORE TRACKS", "MY MAPS"]
const GOLD := Color(1.0, 0.85, 0.25)

static var tab := 0       ## these survive closing the page
static var from := 0

var kind := Kind.TRACK
var back: InkButton
var _first: InkButton
var _chosen: Array[String] = []
var _empty := ""


static func make(what: Kind) -> TrackTiles:
	var page := TrackTiles.new()
	page.kind = what
	return page


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()


func first() -> InkButton:
	return _first


## A picture button for a track: its photo, or its route for the player's own maps.
static func tile(row: Array, rect: Rect2, color: Color, action: Callable, letters := 26) -> InkButton:
	var b := InkButton.make(row[1] if row[1] != "" else "MISSING", rect, color, action, InkButton.Look.PHOTO, letters)
	if ResourceLoader.exists("res://art/tracks/%s.webp" % row[0]):
		b.photo = Cups.picture(row[0])
	elif row[1] != "" and String(row[0]).is_valid_filename() and FileAccess.file_exists(TrackShelf.path(row[0])):
		b.sketch = TrackShelf.shape(row[0])
	return b


## Everything in this tab, as [track row, color].
func _tracks() -> Array:
	var out := []
	match tab:
		0:
			for cup in Cups.LIST:
				for t: Array in cup["tracks"]:
					out.append([t, cup["color"]])
		1:
			for t: Array in Cups.EXTRAS["tracks"]:
				out.append([t, Cups.EXTRAS["color"]])
		2:
			for t in TrackShelf.all():
				out.append([Cups.row(t["id"]), Color(0.16, 0.44, 0.62)])
	return out


func _build(keep := "") -> void:
	for child in get_children():
		child.queue_free()
	_first = null
	_empty = ""
	var picks_tracks := kind in [Kind.TRACK, Kind.FOUR, Kind.TIMES]
	var tabs: Array[InkButton] = []
	if picks_tracks:
		for i in TABS.size():
			var b := InkButton.make(TABS[i], Rect2(size.x / 2 - 345 + i * 236, 92, 218, 50), Menu.RED if i == tab else Menu.PURPLE, func() -> void:
				tab = i
				from = 0
				_build(TABS[i]), InkButton.Look.PLATE, 26)
			add_child(b)
			tabs.append(b)
	var all: Array = _tracks() if picks_tracks else range(Cups.LIST.size() if kind == Kind.MY_CUPS else 0, Cups.all().size())
	var gap := 16.0
	var top := 160.0 if picks_tracks else 110.0
	var rows := maxi(int((size.y - top - 84.0) / 178.0), 2)
	var wide := (size.x - 120.0 - gap * (COLS - 1)) / COLS
	var tall := (size.y - top - 88.0 - gap * (rows - 1)) / rows
	var many := COLS * rows
	from = clampi(from, 0, maxi(all.size() - 1, 0) / many * many)
	var tiles: Array[InkButton] = []
	for i in range(from, mini(from + many, all.size())):
		var spot := i - from
		var rect := Rect2(60 + spot % COLS * (wide + gap), top + spot / COLS * (tall + gap), wide, tall)
		var b: InkButton
		if picks_tracks:
			var row: Array = all[i][0]
			b = tile(row, rect, all[i][1], _pick.bind(row[0]))
			b.set_meta("id", row[0])
			if kind == Kind.TIMES:
				b.art = _times.bind(rect.size, [0, 1, 2].map(func(w: int) -> float: return Records.best(row[0], w)))
		else:
			var cup: Dictionary = Cups.all()[all[i]]
			b = tile(cup["tracks"][0], rect, cup["color"], func() -> void: cup_picked.emit(all[i]))
			b.words = cup["name"]
		add_child(b)
		tiles.append(b)
	if all.is_empty():
		_empty = "MAPS YOU MAKE UNDER CUSTOM MAPS SHOW UP HERE" if picks_tracks else "PICK ANY FOUR TRACKS, YOUR OWN MAPS INCLUDED, FOR A CUP OF YOUR OWN"
	var low: Array[InkButton] = []
	if all.size() > many:
		for step: Array in [["PREVIOUS", -many, 60.0], ["NEXT", many, 236.0]]:
			var b := InkButton.make(step[0], Rect2(step[2], size.y - 68, 162, 50), Menu.PURPLE, func() -> void:
				from += step[1]
				_build(step[0]), InkButton.Look.PLATE, 26)
			b.disabled = from + step[1] < 0 or from + step[1] >= all.size()
			add_child(b)
			low.append(b)
	if kind == Kind.MY_CUPS:
		var b := InkButton.make("NEW CUP", Rect2(size.x - 300, size.y - 72, 240, 56), Menu.GREEN, new_cup.emit, InkButton.Look.PLATE, 32)
		add_child(b)
		low.append(b)
	elif kind == Kind.FOUR:
		var b := InkButton.make("SAVE CUP", Rect2(size.x - 300, size.y - 72, 240, 56), Menu.GREEN, func() -> void: four_picked.emit(_chosen), InkButton.Look.PLATE, 32)
		b.disabled = _chosen.size() < 4
		add_child(b)
		low.append(b)
	_first = tiles[0] if not tiles.is_empty() else (low[0] if not low.is_empty() else null)
	_mark()
	var lines := [[back], tabs]
	for i in range(0, tiles.size(), COLS):
		lines.append(tiles.slice(i, i + COLS))
	lines.append(low.filter(func(b: InkButton) -> bool: return not b.disabled))
	InkButton.link(lines)
	if keep != "" and InkButton.show_focus:
		var again := _first
		for child in get_children():
			if child is InkButton and not child.is_queued_for_deletion() and not child.disabled and child.words == keep:
				again = child
		if again:
			again.grab_focus()
	queue_redraw()


## The best laps, one line for each kind of weather that has one.
static func _times(on: CanvasItem, _corner: Vector2, whole: Vector2, best: Array) -> void:
	var y := whole.y - 70.0
	if best.max() <= 0.0:
		Ink.text(on, "NO TIME YET", Vector2(whole.x / 2.0, y), 22, Color(1, 1, 1, 0.8), 8)
		return
	for w: int in [2, 1, 0]:
		if best[w] > 0.0:
			Ink.text(on, Main.clock(best[w]) + ["", " RAIN", " SNOW"][w], Vector2(whole.x / 2.0, y), 30 if w == 0 else 22, [GOLD, Color(0.6, 0.85, 1.0), Color.WHITE][w], 10)
			y -= 30.0


func _pick(id: String) -> void:
	if kind == Kind.TRACK or kind == Kind.TIMES:
		picked.emit(id)
		return
	if id in _chosen:
		_chosen.erase(id)
	elif _chosen.size() < 4:
		_chosen.append(id)
	_mark()
	for child in get_children():
		if child is InkButton and child.words == "SAVE CUP" and child.disabled != (_chosen.size() < 4):
			var here := get_viewport().gui_get_focus_owner() as InkButton
			_build.call_deferred(here.words if here else "")
			return
	queue_redraw()


## Numbers on the tracks chosen for a cup.
func _mark() -> void:
	for child in get_children():
		if child is InkButton and child.has_meta("id"):
			var place := _chosen.find(child.get_meta("id"))
			child.value = "" if place < 0 else str(place + 1)
			child.ring = GOLD if place >= 0 else Color.TRANSPARENT


func _draw() -> void:
	var title: String = {Kind.TRACK: "PICK A TRACK", Kind.TIMES: "TIME TRIAL: YOUR BEST LAPS", Kind.CUP: "PICK A CUP", Kind.MY_CUPS: "YOUR CUPS", Kind.FOUR: "PICK FOUR RACES, IN ORDER" if _chosen.size() < 4 else "READY TO SAVE"}[kind]
	Ink.text(self, title, Vector2(size.x / 2, 52), 50, GOLD)
	if _empty != "":
		Ink.text(self, _empty, Vector2(size.x / 2, size.y / 2), 32)
