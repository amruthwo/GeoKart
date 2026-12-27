class_name LowerScreen
extends Node
## The lower screen of handhelds with two, such as the Ayn Thor. The page is drawn into a viewport of its own,
## and the Java in android/src copies that onto the screen. Touches come back the same way.

const TALL := 1080.0          ## pages are laid out for this height, whatever the screen really has
const RACE_PACE := 33         ## milliseconds between pictures: the top screen gets the speed

static var on := true         ## the player's choice
static var pretend := Vector2i.ZERO   ## for tests: a screen this size that nobody sees
static var _shared: LowerScreen
static var _java: Variant = null
static var _looked := false

var view := SubViewport.new()
var page := LowerPage.new()
var showing := false
var _size := Vector2i.ZERO
var _look_wait := 0.0
var _last := 0
var _fresh := false
var _away := false
var _at := Vector2.ZERO


static func shared(tree: SceneTree) -> LowerScreen:
	if _shared == null:
		_shared = LowerScreen.new()
		tree.root.add_child.call_deferred(_shared)
	return _shared


## Whether this device has a lower screen at all. TVs and other wide screens don't count.
static func possible() -> bool:
	var size := _find()
	return size.x > 0 and float(maxi(size.x, size.y)) / mini(size.x, size.y) < 1.7


## The lower screen when it's in use, or null.
static func now() -> LowerScreen:
	return _shared if _shared and _shared.showing else null


static func _helper() -> Variant:
	if not _looked:
		_looked = true
		if OS.get_name() == "Android" and Engine.has_singleton("JavaClassWrapper"):
			_java = Engine.get_singleton("JavaClassWrapper").wrap("io.github.amruthwo.geokart.SecondScreen")
	return _java


static func _find() -> Vector2i:
	if pretend != Vector2i.ZERO:
		return pretend
	if _helper() == null:
		return Vector2i.ZERO
	var said := str(_helper().size(_activity())).split(" ")
	return Vector2i(int(said[0]), int(said[1])) if said.size() == 2 else Vector2i.ZERO


static func _activity() -> Variant:
	return Engine.get_singleton("AndroidRuntime").getActivity()


func _init() -> void:
	process_mode = PROCESS_MODE_ALWAYS


func _ready() -> void:
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.gui_embed_subwindows = true
	add_child(view)
	view.add_child(page)
	RenderingServer.frame_post_draw.connect(_send)
	_check()


func _process(dt: float) -> void:
	_look_wait -= dt
	if _look_wait <= 0.0:
		_look_wait = 2.0
		_check()
	if not showing:
		return
	_take_touches()
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last >= RACE_PACE - 4:
		_last = now_ms
		_fresh = true
		page.look()
		view.render_target_update_mode = SubViewport.UPDATE_ONCE


## Opens or closes the screen when the setting or the device changes.
func _check() -> void:
	var want := on and not _away and possible()
	if want and _find() != _size:
		_size = _find()
		view.size = _size
		view.size_2d_override = Vector2i(roundi(TALL * _size.x / _size.y), int(TALL))
		view.size_2d_override_stretch = true
	if want == showing:
		return
	showing = want
	if _helper() != null:
		if want:
			_helper().open(_activity())
		else:
			_helper().close()
	page.shown(want)


func set_on(value: bool) -> void:
	on = value
	_check()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		_away = what == NOTIFICATION_APPLICATION_PAUSED
		if is_inside_tree():
			_check()


func _send() -> void:
	if not _fresh or not showing or _helper() == null:
		return
	_fresh = false
	_helper().show(RenderingServer.texture_get_native_handle(RenderingServer.viewport_get_texture(view.get_viewport_rid())), view.size.x, view.size.y)


func _take_touches() -> void:
	if _helper() == null:
		return
	var said := str(_helper().takeTouches())
	if said == "":
		return
	for line in said.split("\n", false):
		var part := line.split(" ")
		touch(int(part[0]), int(part[1]), Vector2(float(part[2]), float(part[3])) * Vector2(view.size_2d_override))


## Passes a finger on to the page: 0 down, 1 up, 2 moved. Buttons only know mice, so the first finger is one too.
func touch(finger: int, did: int, at: Vector2) -> void:
	InkButton.show_focus = false
	if did == 2:
		var drag := InputEventScreenDrag.new()
		drag.index = finger
		drag.position = at
		view.push_input(drag, true)
	else:
		var tap := InputEventScreenTouch.new()
		tap.index = finger
		tap.position = at
		tap.pressed = did == 0
		view.push_input(tap, true)
	if finger != 0:
		return
	var move := InputEventMouseMotion.new()
	move.device = InputEvent.DEVICE_ID_EMULATION
	move.position = at
	move.global_position = at
	move.relative = at - _at
	move.button_mask = MOUSE_BUTTON_MASK_LEFT if did == 2 else 0 as MouseButtonMask
	_at = at
	view.push_input(move, true)
	if did != 2:
		var click := InputEventMouseButton.new()
		click.device = InputEvent.DEVICE_ID_EMULATION
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = did == 0
		view.push_input(click, true)
