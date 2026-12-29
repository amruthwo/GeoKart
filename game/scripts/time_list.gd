class_name TimeList
extends Control
## Every track in one list with the best laps on it, for time trials.

signal picked(id: String)

const GOLD := Color(1.0, 0.85, 0.25)
const TALL := 64.0
const STEP := 76.0
const JUMP := 4                ## left and right go this many tracks, which is one cup
const TOP := 138.0
const WAIT := 0.35             ## seconds a direction is held before the list runs
const COLUMNS := [["CLEAR", GOLD], ["RAIN", Color(0.6, 0.85, 1.0)], ["SNOW", Color.WHITE]]

static var last := ""          ## the track looked at last; survives racing on it

var note := ""                 ## said instead of the headings
var above: Array[InkButton] = []   ## what's over the list, for the D-pad
var _scroll := ScrollContainer.new()
var _rows: Array[InkButton] = []
var _held := 0.0
var _due := 0.0
var _bare := {}                ## rows still without a picture


## Everything there is to race on, as [track row, color, what it belongs to].
static func tracks() -> Array:
	var out := []
	for cup in Cups.LIST:
		for t: Array in cup["tracks"]:
			out.append([t, cup["color"], cup["name"] + " CUP"])
	for t: Array in Cups.EXTRAS["tracks"]:
		out.append([t, Cups.EXTRAS["color"], t[3]])
	for t in TrackShelf.all():
		out.append([Cups.row(t["id"]), Color(0.16, 0.44, 0.62), "YOUR MAP"])
	return out


## Where a weather's times go across a row this wide.
static func column(wide: float, weather: int) -> float:
	return wide - 480.0 + weather * 175.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_scroll.position = Vector2(30, TOP)
	_scroll.size = size - Vector2(60, TOP)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 14
	add_child(_scroll)
	var all := tracks()
	var sheet := Control.new()
	sheet.mouse_filter = MOUSE_FILTER_PASS
	sheet.custom_minimum_size = Vector2(_scroll.size.x, all.size() * STEP + 44.0)
	_scroll.add_child(sheet)
	for i in all.size():
		var id: String = all[i][0][0]
		var b := InkButton.make(all[i][0][1], Rect2(30, 16 + i * STEP, _scroll.size.x - 60.0, TALL), (all[i][1] as Color).darkened(0.3), _pick.bind(id), InkButton.Look.LINE, 32)
		b.value = all[i][2]
		b.set_meta("id", id)
		b.mouse_filter = MOUSE_FILTER_PASS   # so a finger on a row can also move the list
		b.art = _times.bind(b.size.x, [0, 1, 2].map(func(w: int) -> float: return Records.best(id, w)))
		b.focus_entered.connect(_look_at.bind(i))
		sheet.add_child(b)
		_rows.append(b)
		_bare[b] = id
	InkButton.link([above] + _rows.map(func(b: InkButton) -> Array: return [b]))
	for i in _rows.size():
		InkButton.lead(_rows[i], SIDE_LEFT, _rows[maxi(i - JUMP, 0)])
		InkButton.lead(_rows[i], SIDE_RIGHT, _rows[mini(i + JUMP, _rows.size() - 1)])
	# The list goes round: down from the last is the first. Holding a direction stops at the end, though.
	InkButton.lead(_rows[0], SIDE_TOP, _rows[-1])
	InkButton.lead(_rows[-1], SIDE_BOTTOM, _rows[0])
	_show_last.call_deferred()


func first() -> InkButton:
	for b in _rows:
		if b.get_meta("id") == last:
			return b
	return _rows[0]


## The track to tell more about on a lower screen.
func pointed() -> String:
	return first().get_meta("id")


## The size of the list is only known a frame after it was made.
func _show_last() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		_scroll.scroll_vertical = int(first().position.y - (_scroll.size.y - TALL) / 2.0)


## Keeps the highlighted row and the ones around it in sight.
func _look_at(i: int) -> void:
	last = _rows[i].get_meta("id")
	var y := _rows[i].position.y
	_scroll.scroll_vertical = int(clampf(_scroll.scroll_vertical, y + TALL + STEP - _scroll.size.y, maxf(y - STEP, 0.0)))


func _pick(id: String) -> void:
	last = id
	picked.emit(id)


## Holding up or down runs through the list, faster and faster. Keyboards repeat by themselves.
func _run_on(dt: float) -> void:
	var i := _rows.find(get_viewport().gui_get_focus_owner())
	var way := int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
	if way == 0:
		way = (int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))) * JUMP
	if i < 0 or way == 0 or [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT].any(func(k: Key) -> bool: return Input.is_key_pressed(k)):
		_held = 0.0
		return
	_held += dt
	if _held < WAIT:
		_due = 0.0
		return
	_due += dt * lerpf(10.0, 28.0, clampf((_held - WAIT) / 1.2, 0.0, 1.0)) / (1.0 if absi(way) == 1 else 2.5)
	var steps := int(_due)
	if steps > 0:
		_due -= steps
		_rows[clampi(i + way * steps, 0, _rows.size() - 1)].grab_focus()


func _process(dt: float) -> void:
	_run_on(dt)
	var from := _scroll.scroll_vertical - STEP
	var to := from + _scroll.size.y + STEP * 2.0
	var loaded := 0
	for b in _rows:
		# Only what's in sight is drawn, and pictures come a few at a time, so opening this doesn't take a moment.
		var seen := b.position.y > from and b.position.y < to
		b.set_process(seen)
		if seen and _bare.has(b) and loaded < 2:
			loaded += 1
			var id: String = _bare[b]
			_bare.erase(b)
			if ResourceLoader.exists("res://art/tracks/%s.webp" % id):
				b.photo = Cups.picture(id)
			elif FileAccess.file_exists(TrackShelf.path(id)):
				b.sketch = TrackShelf.shape(id)
			b.queue_redraw()
	queue_redraw()


static func _times(on: CanvasItem, _corner: Vector2, wide: float, best: Array) -> void:
	for w in 3:
		var none: bool = best[w] <= 0.0
		Ink.text(on, "--" if none else Main.clock(best[w]), Vector2(column(wide, w), TALL / 2.0), 34, Color(1, 1, 1, 0.45) if none else COLUMNS[w][1], 10)


func _draw() -> void:
	var wide := _scroll.size.x - 60.0
	if note != "":
		Ink.text(self, note, Vector2(size.x / 2, TOP - 20), 26, Color(1.0, 0.72, 0.45), 8)
	else:
		Ink.text(self, "TRACK", Vector2(202, TOP - 18), 24, Color(1, 1, 1, 0.8), 8)
	for w in 3 if note == "" else 0:
		Ink.text(self, COLUMNS[w][0], Vector2(60 + column(wide, w), TOP - 18), 24, COLUMNS[w][1], 8)
	# How far down the list this is.
	var whole := _rows.size() * STEP + 44.0
	var bar := Rect2(size.x - 24, TOP + 12, 8, _scroll.size.y - 30)
	draw_rect(bar.grow(3), Ink.DARK)
	draw_rect(Rect2(bar.position + Vector2(0, bar.size.y * _scroll.scroll_vertical / whole), Vector2(8, bar.size.y * minf(_scroll.size.y / whole, 1.0))), GOLD)
