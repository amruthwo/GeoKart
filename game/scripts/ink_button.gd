class_name InkButton
extends BaseButton
## A comic-style button. Works with touch, mouse, keyboard and gamepad.

signal turned(by: int)

enum Look { PLATE, ROW, BADGE, CARD, PHOTO, LINE }

static var show_focus := false   ## only once keys or a gamepad are used

var look := Look.PLATE
var words := ""
var value := ""                  ## rows show this between arrows; cards show it as a caption
var color := Color(0.27, 0.18, 0.52)
var font_size := 34
var ring := Color.TRANSPARENT     ## marks a choice
var photo: Texture2D             ## photo buttons: the picture
var sketch := PackedVector2Array() ## photo buttons without a picture: a route, from -1 to 1
var art := Callable()            ## cards: draws a picture, given (canvas, center)
var _press_x := 0.0
var _stepped := -1


static func make(title: String, rect: Rect2, tint: Color, action := Callable(), kind := Look.PLATE, letters := 34) -> InkButton:
	var b := InkButton.new()
	b.words = title
	b.position = rect.position
	b.size = rect.size
	b.color = tint
	b.look = kind
	b.font_size = letters
	if action.is_valid():
		b.pressed.connect(action)
	return b


func _ready() -> void:
	pressed.connect(func() -> void:
		if look == Look.ROW:
			turned.emit(-1 if _press_x > size.x * 0.34 and _press_x < size.x * 0.55 else 1)
			_press_x = 0.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_press_x = event.position.x
	elif look == Look.ROW and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		# A stick sends events the whole time it moves, but one push is one step.
		var left := event.is_action_pressed("ui_left")
		if not event is InputEventJoypadMotion or (Input.is_action_just_pressed("ui_left" if left else "ui_right") and _stepped != Engine.get_process_frames()):
			_stepped = Engine.get_process_frames()
			turned.emit(-1 if left else 1)
		accept_event()


## Says where up, down, left and right go, line by line from the top. Pressing toward nothing stays put.
static func link(lines: Array) -> void:
	var rows := []
	for line: Array in lines:
		var row := line.filter(func(c: Variant) -> bool: return is_instance_valid(c) and c.visible and not c.is_queued_for_deletion())
		if not row.is_empty():
			rows.append(row)
	for r in rows.size():
		for i in rows[r].size():
			var c: Control = rows[r][i]
			lead(c, SIDE_LEFT, rows[r][maxi(i - 1, 0)])
			lead(c, SIDE_RIGHT, rows[r][mini(i + 1, rows[r].size() - 1)])
			lead(c, SIDE_TOP, _nearest(c, rows[r - 1]) if r > 0 else c)
			lead(c, SIDE_BOTTOM, _nearest(c, rows[r + 1]) if r < rows.size() - 1 else c)


static func lead(from: Control, side: Side, to: Control) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))


static func _nearest(from: Control, row: Array) -> Control:
	var x := from.position.x + from.size.x / 2.0
	var best: Control = row[0]
	for c: Control in row:
		if absf(c.position.x + c.size.x / 2.0 - x) < absf(best.position.x + best.size.x / 2.0 - x) - 1.0:
			best = c
	return best


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var on := has_focus() and show_focus
	var down := is_pressed() or button_pressed
	var tint := color.darkened(0.2) if down else (color.lightened(0.16) if on else color)
	if disabled:
		tint = tint.lerp(Color(0.35, 0.33, 0.42), 0.75)
	var mid := size / 2.0
	z_index = int(on)   # the glow lies over its neighbors
	if on:
		_draw_glow(mid)
	match look:
		Look.PLATE:
			if ring.a > 0.0:
				Ink.plate(self, Rect2(Vector2.ZERO, size).grow(6), ring, 10)
			Ink.plate(self, Rect2(Vector2.ZERO, size), tint, 10)
			Ink.text(self, words, mid, font_size, Color.WHITE, 10, 0.0, 0.5 if disabled else 1.0)
		Look.ROW:
			Ink.plate(self, Rect2(Vector2.ZERO, size), tint)
			draw_string(Ink.FONT, Vector2(22, mid.y + 10), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.8))
			Ink.text(self, value, Vector2(size.x * 0.67, mid.y), 32)
			for side: float in [-1.0, 1.0]:
				var tip := Vector2(size.x * 0.67 + side * size.x * 0.29, mid.y)
				draw_colored_polygon(PackedVector2Array([tip + Vector2(side * 9, 0), tip + Vector2(-side * 6, -11), tip + Vector2(-side * 6, 11)]), Color(1.0, 0.85, 0.2))
		Look.BADGE:
			var beat := 1.0 + 0.012 * sin(Time.get_ticks_msec() * 0.004)
			var at := Ink.badge(self, 40, mid, size.x * 0.44 * beat, tint, down)
			Ink.text(self, words, at, font_size, Color.WHITE, 20, -0.08, 0.6 if disabled else 1.0)
		Look.PHOTO:
			if ring.a > 0.0:
				Ink.plate(self, Rect2(Vector2.ZERO, size).grow(7), ring, 14)
			Ink.plate(self, Rect2(Vector2.ZERO, size), tint, 14)
			var frame := Rect2(Vector2(8, 8), size - Vector2(16, 58))
			# Fill the frame, cutting off whatever doesn't fit.
			if photo:
				var from := photo.get_size()
				var part := frame.size * minf(from.x / frame.size.x, from.y / frame.size.y)
				draw_texture_rect_region(photo, frame, Rect2((from - part) / 2.0, part))
			else:
				draw_rect(frame, Color(0.86, 0.9, 0.8))
				if sketch.size() > 1:
					var way := PackedVector2Array()
					for p in sketch:
						way.append(frame.get_center() + p * (minf(frame.size.x, frame.size.y) / 2.0 - 16.0))
					draw_polyline(way, Ink.DARK, 13.0, true)
					draw_polyline(way, Color(1.0, 0.25, 0.45), 7.0, true)
			draw_rect(frame, Ink.DARK, false, 4)
			Ink.text(self, words, Vector2(mid.x, size.y - 27), mini(font_size, int(size.x * 1.75 / maxf(words.length(), 1.0))), Color.WHITE, 10)
			if art.is_valid():
				art.call(self, Vector2(size.x - 40, 46))
			if value != "":
				Ink.text(self, value, Vector2(34, 36), 34, Color(1.0, 0.85, 0.25), 12)
		Look.LINE:
			Ink.plate(self, Rect2(Vector2.ZERO, size), tint, 12)
			var frame := Rect2(16, 7, (size.y - 14.0) * 1.7, size.y - 14.0)
			if photo:
				draw_texture_rect(photo, frame, false)
			else:
				draw_rect(frame, Color(0.86, 0.9, 0.8))
				if sketch.size() > 1:
					draw_polyline(Transform2D(0.0, Vector2.ONE * (frame.size.y / 2.0 - 5.0), 0.0, frame.get_center()) * sketch, Color(1.0, 0.25, 0.45), 4.0, true)
			draw_rect(frame, Ink.DARK, false, 3)
			var left := frame.end.x + 22.0
			var room := size.x - 590.0 - left
			draw_string(Ink.FONT, Vector2(left, mid.y + (3 if value != "" else 12)), words, HORIZONTAL_ALIGNMENT_LEFT, room, mini(font_size, int(room * 1.75 / maxf(words.length(), 1.0))))
			draw_string(Ink.FONT, Vector2(left, mid.y + 25), value, HORIZONTAL_ALIGNMENT_LEFT, room, 18, Color(1, 1, 1, 0.75))
			if art.is_valid():
				art.call(self, Vector2.ZERO)
		Look.CARD:
			Ink.plate(self, Rect2(Vector2.ZERO, size), tint, 22)
			if art.is_valid():
				art.call(self, Vector2(mid.x, size.y * 0.4))
			Ink.text(self, words, Vector2(mid.x, size.y * 0.77), font_size, Color.WHITE, 16)
			Ink.text(self, value, Vector2(mid.x, size.y * 0.91), 24, Color(1, 1, 1), 6, 0.0, 0.85)


## Light spilling from behind the button, breathing slowly, with a bright edge.
func _draw_glow(mid: Vector2) -> void:
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
	for i in range(6, 0, -1):
		var out := 5.0 + i * (4.0 + 1.6 * beat)
		var light := Color(1.0, 0.82, 0.25, 0.13 + 0.05 * beat)
		if look == Look.BADGE:
			draw_circle(mid, size.x * 0.46 + out, light)
		else:
			_slab(out, light)
	var edge := Color(1.0, 0.95, 0.6)
	if look == Look.BADGE:
		draw_circle(mid, size.x * 0.46 + 8.0, edge)
	else:
		_slab(8.0, edge)


func _slab(out: float, light: Color) -> void:
	var slant: float = {Look.PLATE: 10.0, Look.ROW: 14.0, Look.PHOTO: 14.0, Look.CARD: 22.0, Look.LINE: 12.0}[look]
	var r := Rect2(Vector2.ZERO, size).grow(out)
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + slant, r.position.y), Vector2(r.end.x + slant, r.position.y), Vector2(r.end.x - slant, r.end.y), Vector2(r.position.x - slant, r.end.y)]), light)
