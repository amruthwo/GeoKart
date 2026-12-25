class_name Menu
extends Control
## Title, pause and results screen. Works with touch, mouse, keyboard and gamepad.

signal go_pressed
signal restart_pressed
signal changed(key: String, by: int)

const ROW := 54.0
const TOP := 226.0
const LEFT := 74.0
const WIDE := 540.0

var logo: Texture2D = preload("res://logo.png")
var rows: Array[Array] = []        ## [key, label, value]
var go_text := "RACE!"
var can_restart := false
var bank := 0
var results: Array[Array] = []     ## [place, name, time, is player]
var _focus := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	if visible:
		queue_redraw()


func _row_rect(i: int) -> Rect2:
	return Rect2(LEFT, TOP + i * ROW, WIDE, ROW - 13)


func _go_center() -> Vector2:
	return Vector2(size.x - 190, size.y - 170)


func _restart_rect() -> Rect2:
	return Rect2(size.x - 545, size.y - 150, 185, 62)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var view := get_viewport()   # Changing tracks reloads the scene, so hold on to this.
	if event is InputEventScreenTouch and event.pressed:
		var at := get_global_transform_with_canvas().affine_inverse() * (event as InputEventScreenTouch).position
		if at.distance_to(_go_center()) < 130:
			go_pressed.emit()
		elif can_restart and _restart_rect().grow(12).has_point(at):
			restart_pressed.emit()
		else:
			for i in rows.size():
				if _row_rect(i).grow(6).has_point(at):
					_focus = i
					changed.emit(rows[i][0], -1 if at.x < LEFT + WIDE * 0.52 and at.x > LEFT + WIDE * 0.34 else 1)
					break
		view.set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton:
		if not event.is_pressed() or event.is_echo():
			return
		if event.is_action("ui_up"):
			_focus = posmod(_focus - 1, rows.size())
		elif event.is_action("ui_down"):
			_focus = posmod(_focus + 1, rows.size())
		elif event.is_action("ui_left"):
			changed.emit(rows[_focus][0], -1)
		elif event.is_action("ui_right"):
			changed.emit(rows[_focus][0], 1)
		elif event.is_action("ui_accept") or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START):
			go_pressed.emit()
		elif can_restart and event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y:
			restart_pressed.emit()
		else:
			return
		view.set_input_as_handled()


func _draw() -> void:
	var edge := LEFT + WIDE + 90
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(edge + 70, 0), Vector2(edge - 50, size.y), Vector2(0, size.y)]), Color(0.09, 0.04, 0.25, 0.86))
	draw_line(Vector2(edge + 70, 0), Vector2(edge - 50, size.y), Color(1.0, 0.3, 0.4), 8, true)
	var beat := 1.0 + 0.012 * sin(Time.get_ticks_msec() * 0.004)
	var wide := 590.0 * beat
	draw_texture_rect(logo, Rect2(Vector2(LEFT + WIDE / 2 - 8, 118) - Vector2(wide, wide * logo.get_height() / logo.get_width()) / 2, Vector2(wide, wide * logo.get_height() / logo.get_width())), false)
	for i in rows.size():
		var rect := _row_rect(i)
		var on := i == _focus
		Ink.plate(self, rect, Color(0.95, 0.25, 0.4) if on else Color(0.27, 0.18, 0.52))
		var mid := rect.get_center().y
		draw_string(Ink.FONT, Vector2(LEFT + 22, mid + 10), rows[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.8))
		Ink.text(self, rows[i][2], Vector2(LEFT + WIDE * 0.67, mid), 32)
		for side: float in [-1.0, 1.0]:
			var tip := Vector2(LEFT + WIDE * 0.67 + side * WIDE * 0.29, mid)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(side * 9, 0), tip + Vector2(-side * 6, -11), tip + Vector2(-side * 6, 11)]), Color(1.0, 0.85, 0.2))
	var at := Ink.badge(self, 40, _go_center(), 118 * beat, Color(0.15, 0.72, 0.35))
	Ink.text(self, go_text, at, 74 if go_text.length() < 6 else 56, Color.WHITE, 20, -0.08)
	if can_restart:
		Ink.plate(self, _restart_rect(), Color(0.95, 0.5, 0.1))
		Ink.text(self, "RESTART", _restart_rect().get_center(), 38)
	Ink.text(self, "%d COINS BANKED" % bank, Vector2(size.x - 190, 48), 34, Color(1.0, 0.85, 0.25))
	for i in results.size():
		var line: Array = results[i]
		var rect := Rect2(size.x - 540, 82 + i * 43, 480, 34)
		Ink.plate(self, rect, Color(0.95, 0.25, 0.4) if line[3] else Color(0.17, 0.11, 0.36), 8)
		var y := rect.get_center().y + 9
		draw_string(Ink.FONT, Vector2(rect.position.x + 14, y), line[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(1.0, 0.85, 0.25))
		draw_string(Ink.FONT, Vector2(rect.position.x + 84, y), line[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 27)
		draw_string(Ink.FONT, Vector2(rect.position.x, y), line[2], HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 14, 27)
