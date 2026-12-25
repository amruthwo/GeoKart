class_name InkButton
extends BaseButton
## A comic-style button. Works with touch, mouse, keyboard and gamepad.

signal turned(by: int)

enum Look { PLATE, ROW, BADGE, CARD, PHOTO }

static var show_focus := false   ## only once keys or a gamepad are used

var look := Look.PLATE
var words := ""
var value := ""                  ## rows show this between arrows; cards show it as a caption
var color := Color(0.27, 0.18, 0.52)
var font_size := 34
var ring := Color.TRANSPARENT     ## marks a choice
var photo: Texture2D             ## photo buttons: the picture
var art := Callable()            ## cards: draws a picture, given (canvas, center)
var _press_x := 0.0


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
		turned.emit(-1 if event.is_action_pressed("ui_left") else 1)
		accept_event()


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	var on := has_focus() and show_focus
	var down := is_pressed() or button_pressed
	var tint := color.darkened(0.2) if down else (color.lerp(Color(1.0, 0.8, 0.2), 0.55) if on else color)
	if disabled:
		tint = tint.lerp(Color(0.35, 0.33, 0.42), 0.75)
	var mid := size / 2.0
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
			Ink.plate(self, Rect2(Vector2.ZERO, size), tint, 14)
			var frame := Rect2(Vector2(8, 8), size - Vector2(16, 58))
			# Fill the frame, cutting off whatever doesn't fit.
			var from := photo.get_size()
			var part := frame.size * minf(from.x / frame.size.x, from.y / frame.size.y)
			draw_texture_rect_region(photo, frame, Rect2((from - part) / 2.0, part))
			draw_rect(frame, Ink.DARK, false, 4)
			Ink.text(self, words, Vector2(mid.x, size.y - 27), mini(font_size, int(size.x * 1.75 / maxf(words.length(), 1.0))), Color.WHITE, 10)
			if art.is_valid():
				art.call(self, Vector2(size.x - 40, 46))
			if value != "":
				Ink.text(self, value, Vector2(34, 36), 34, Color(1.0, 0.85, 0.25), 12)
		Look.CARD:
			Ink.plate(self, Rect2(Vector2.ZERO, size), tint, 22)
			if art.is_valid():
				art.call(self, Vector2(mid.x, size.y * 0.4))
			Ink.text(self, words, Vector2(mid.x, size.y * 0.77), font_size, Color.WHITE, 16)
			Ink.text(self, value, Vector2(mid.x, size.y * 0.91), 24, Color(1, 1, 1), 6, 0.0, 0.85)
