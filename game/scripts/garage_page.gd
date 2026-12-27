class_name GaragePage
extends Control
## The garage menu: stats and upgrades, paint, rims and graphics. Tapping anything shows it on the car
## before it's bought.

signal car_turned(by: int)
signal dressed(look: Dictionary)   ## what the car should wear right now, bought or not
signal bought

const TABS := {"stats": "STATS", "paint": "PAINT", "rims": "RIMS", "graphic": "GRAPHICS"}
const GOLD := Color(1.0, 0.85, 0.25)

var car := 0
var below := false          ## on the lower screen, with nothing beside it
var back: InkButton         ## the menu's button above this page
static var tab := "stats"
var _pick := -1            ## what's being tried on
var _row: InkButton
var _deal: InkButton
var _choices: Array[InkButton] = []
var _tabs: Array[InkButton] = []
var _ups: Array[InkButton] = []
var _note := ""
var _note_until := 0


static func make(which: int) -> GaragePage:
	var page := GaragePage.new()
	page.car = which
	return page


func _ready() -> void:
	if not below:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()


func set_car(which: int) -> void:
	car = which
	_pick = -1
	_build()


func _process(_dt: float) -> void:
	queue_redraw()


func _add(words: String, rect: Rect2, color: Color, action: Callable, letters := 28, look := InkButton.Look.PLATE) -> InkButton:
	var b := InkButton.make(words, rect, color, action, look, letters)
	add_child(b)
	return b


## Where the highlight starts.
func first() -> InkButton:
	return _row


func _build() -> void:
	# The buttons are made afresh, so note which one was highlighted.
	var held := ""
	for child in get_children():
		if child is Control and child.has_focus():
			held = child.get_meta("spot", "")
		child.queue_free()
	_tabs.clear()
	_ups.clear()
	_deal = null
	_choices.clear()
	_row = _add("CAR", Rect2(60, 172, 590, 50), Menu.PURPLE, Callable(), 28, InkButton.Look.ROW)
	_row.set_meta("spot", "car")
	_row.value = Garage.CARS[car]["name"]
	_row.turned.connect(func(by: int) -> void: car_turned.emit(by))
	var x := 54.0
	for key: String in TABS:
		_tabs.append(_add(TABS[key], Rect2(x, 246, 138, 50), Menu.RED if key == tab else Menu.PURPLE, func() -> void:
			tab = key
			_pick = -1
			_build(), 26))
		_tabs[-1].set_meta("spot", key)
		x += 152.0
	if tab == "stats":
		for i in 3:
			var price := Shop.upgrade_price(car, i)
			var b := _add("+ %d" % price if price > 0 else "MAX", Rect2(500, 330 + i * 78, 138, 52), Menu.GREEN, func() -> void:
				if Shop.upgrade(car, i):
					_say("UPGRADED!")
					bought.emit()
					_build()
				else:
					_say("NOT ENOUGH COINS"), 28)
			b.set_meta("spot", "up%d" % i)
			_ups.append(b)
			b.disabled = price < 0 or price > Shop.bank
	else:
		var list := Shop.list(tab)
		var wide := 4 if tab == "paint" else 2
		var step := Vector2(608.0 / wide, 74.0 if tab == "paint" else 70.0)
		for i in list.size():
			var spot := Rect2(Vector2(54 + (i % wide) * step.x, 318 + (i / wide) * step.y), step - Vector2(16, 16))
			var color: Color = list[i].get("color", Garage.CARS[car]["color"] if tab == "paint" else Menu.PURPLE)
			if tab == "rims" and i == 0:
				color = Color(0.5, 0.52, 0.56)
			_choices.append(_add(list[i]["name"], spot, color.lerp(Color(0.2, 0.2, 0.24), 0.12), _try.bind(i), 20 if tab == "paint" else 26))
		_deal = _add("", Rect2(60, size.y - 90, 590, 62), Menu.GREEN, _close_deal, 34)
	_refresh()
	for child in get_children():
		if held != "" and child is InkButton and not child.is_queued_for_deletion() and child.get_meta("spot", "") == held:
			child.grab_focus()


## Lines up what the D-pad does. BUY comes and goes, so this follows along.
func _link() -> void:
	var lines := [[back], [_row], _tabs]
	for b in _ups:
		lines.append([b])
	var wide := 4 if tab == "paint" else 2
	for i in range(0, _choices.size(), wide):
		lines.append(_choices.slice(i, i + wide))
	lines.append([_deal])
	InkButton.link(lines)
	# Up and down come back to the open tab, not whichever is closest.
	var here := _tabs[TABS.keys().find(tab)]
	InkButton.lead(_row, SIDE_BOTTOM, here)
	for b: InkButton in (_ups.slice(0, 1) if tab == "stats" else _choices.slice(0, wide)):
		InkButton.lead(b, SIDE_TOP, here)


func _worn() -> int:
	return int(Shop.outfit(car)[tab]) if tab != "stats" else 0


func _try(id: int) -> void:
	# Picking the same thing again goes to the BUY button.
	if id == _pick and _deal and _deal.visible and InkButton.show_focus:
		_deal.grab_focus()
		return
	_pick = id
	# Things already owned go straight on.
	if Shop.has(tab, id):
		Shop.wear(car, tab, id)
		bought.emit()
	_refresh()


func _close_deal() -> void:
	if _pick < 0 or _pick == _worn():
		return
	if Shop.buy(car, tab, _pick):
		_say("IT'S YOURS!")
		if _deal.has_focus():
			_choices[_pick].grab_focus()
		bought.emit()
	else:
		_say("NOT ENOUGH COINS")
	_refresh()


func _refresh() -> void:
	var look := Shop.outfit(car)
	if _pick >= 0:
		look[tab] = _pick
	dressed.emit(look)
	if _deal:
		var trying := _pick >= 0 and _pick != _worn()
		_deal.visible = trying
		if trying:
			var thing: Dictionary = Shop.list(tab)[_pick]
			_deal.words = "BUY %s FOR %d" % [thing["name"], thing["price"]]
			_deal.color = Menu.GREEN if Shop.bank >= int(thing["price"]) else Color(0.4, 0.38, 0.48)
	_link()


func _say(words: String) -> void:
	_note = words
	_note_until = Time.get_ticks_msec() + 1600


func _draw() -> void:
	if tab == "stats":
		var ups: Array = Shop.outfit(car)["ups"]
		var base := Garage.stats(car)
		var now := Garage.stats(car, ups)
		for i in 4:
			_bar(Garage.STATS[i], Vector2(66, 332 + i * 78), base[i], now[i], i < 3 and Shop.upgrade_price(car, i) > 0)
		draw_string(Ink.FONT, Vector2(66, 662), "UPGRADES STAY WITH THIS CAR. HEAVY CARS SHOVE HARDER.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.75))
	else:
		var worn := _worn()
		for i in _choices.size():
			_choices[i].ring = GOLD if i == worn else (Color.WHITE if i == _pick else Color.TRANSPARENT)
		if _deal and not _deal.visible:
			Ink.text(self, "TAP TO TRY SOMETHING ON", Vector2(354, size.y - 58), 26, Color(1, 1, 1, 0.8), 6)
	if Time.get_ticks_msec() < _note_until:
		Ink.text(self, _note, Vector2((size.x + 704) / 2.0, 150) if not below else Vector2(354, 128), 60 if not below else 40, GOLD)
	if not below:
		Ink.text(self, "DRAG TO SPIN, PINCH TO ZOOM", Vector2((size.x + 704) / 2.0, size.y - 40), 24, Color(1, 1, 1, 0.8), 6)


## Ten half-point blocks: gold for the car, green for upgrades, and an outline for the next one.
func _bar(words: String, at: Vector2, base: float, now: float, more: bool) -> void:
	draw_string(Ink.FONT, at + Vector2(0, 14), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	draw_string(Ink.FONT, at + Vector2(0, 14), "%.1f" % now, HORIZONTAL_ALIGNMENT_RIGHT, 408, 26, GOLD)
	for k in 10:
		var spot := Rect2(at + Vector2(k * 41, 22), Vector2(36, 22))
		draw_rect(spot.grow(3), Ink.DARK)
		var filled := (k + 1) * 0.5 <= now + 0.01
		var color := Color(0.25, 0.2, 0.42)
		if filled:
			color = GOLD if (k + 1) * 0.5 <= base + 0.01 else Color(0.35, 0.9, 0.45)
		draw_rect(spot, color)
		if more and not filled and k * 0.5 <= now + 0.01:
			draw_rect(spot, Color(0.35, 0.9, 0.45, 0.4 + 0.3 * sin(Time.get_ticks_msec() * 0.006)), false, 3)
