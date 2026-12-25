class_name Curtain
extends CanvasLayer
## Covers the screen with a picture of the next track while it loads. A phone's graphics chip prepares
## things the first time it draws them, so the curtain stays up until frames come smoothly.

const LEAST := 0.8          ## seconds, so it never just flashes
const MOST := 9.0
const SMOOTH := 0.045       ## a frame this quick means the chip has caught up
const FADE := 0.25

static var _shared: Curtain
static var up := false      ## the race behind isn't ready to be seen

var _page := Control.new()
var _title := ""
var _where := ""
var _photo: Texture2D
var _logo: Texture2D = preload("res://logo.png")
var _age := 0.0
var _good := 0
var _usual := 0.1        ## how long frames have been taking
var _fade := 0.0
var _ready_to_look := false


static func raise(tree: SceneTree, title := "", where := "", photo: Texture2D = null) -> void:
	if _shared == null:
		_shared = Curtain.new()
		tree.root.add_child.call_deferred(_shared)
	up = true
	_shared._title = title
	_shared._where = where
	_shared._photo = photo
	_shared._fade = 1.0
	_shared._ready_to_look = false
	_shared.visible = true
	_shared._page.queue_redraw()


## The new track is built. From here on it only needs to be drawn a few times.
static func built() -> void:
	_shared._age = 0.0
	_shared._good = 0
	_shared._ready_to_look = true


func _init() -> void:
	layer = 50
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_STOP
	_page.draw.connect(_draw_page)
	add_child(_page)


func _process(dt: float) -> void:
	if not visible:
		return
	_page.queue_redraw()
	_page.mouse_filter = Control.MOUSE_FILTER_STOP if up else Control.MOUSE_FILTER_IGNORE
	if not up:
		_fade -= dt / FADE
		_page.modulate.a = clampf(_fade, 0.0, 1.0)
		visible = _fade > 0.0
		return
	_page.modulate.a = 1.0
	if not _ready_to_look:
		return
	_age += dt
	# Slow devices never get as quick as that, so steady counts too.
	_good = _good + 1 if dt < maxf(SMOOTH, _usual * 1.4) else 0
	_usual = lerpf(_usual, minf(dt, 0.15), 0.15)
	var quick := DisplayServer.get_name() == "headless"
	if (_good >= 12 and (_age > LEAST or quick)) or _age > MOST:
		up = false


func _draw_page() -> void:
	var size := _page.size
	_page.draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.07, 0.2))
	var middle := size / 2.0
	if _photo:
		# Fill the screen, cutting off whatever doesn't fit, with a slow push in.
		var from := _photo.get_size()
		var part := size * minf(from.x / size.x, from.y / size.y) * (1.0 - 0.02 * minf(_age, 4.0))
		_page.draw_texture_rect_region(_photo, Rect2(Vector2.ZERO, size), Rect2((from - part) / 2.0, part))
		_page.draw_rect(Rect2(Vector2.ZERO, size), Color(0.09, 0.04, 0.25, 0.45))
	var wide := size.x * (0.3 if _title != "" else 0.5)
	var tall := wide * _logo.get_height() / _logo.get_width()
	_page.draw_texture_rect(_logo, Rect2(Vector2(middle.x - wide / 2.0, 40.0 if _title != "" else middle.y - tall / 2.0 - 40.0), Vector2(wide, tall)), false)
	if _title != "":
		Ink.text(_page, _title, middle, mini(110, int(size.x * 1.5 / _title.length())), Color.WHITE, 24)
		Ink.text(_page, _where, middle + Vector2(0, 84), 40, Color(1.0, 0.85, 0.25), 12)
	for i in 3:
		var hop := maxf(sin(Time.get_ticks_msec() * 0.006 - i * 0.7), 0.0) * 14.0
		var dot := Vector2(middle.x + (i - 1) * 40, size.y - 70 - hop)
		_page.draw_circle(dot, 13, Ink.DARK)
		_page.draw_circle(dot, 9, Color(1.0, 0.85, 0.25))
