class_name TitleCard
extends Control
## Says where the race is while the countdown runs, then slides away.

const STAYS := 3.2

var _title := ""
var _where := ""
var _about := ""
var _age := STAYS + 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func announce(title: String, where: String, about: String) -> void:
	_title = title
	_where = where
	_about = about
	_age = 0.0


## Waits while the race is paused or still loading.
func pass_time(dt: float) -> void:
	_age += minf(dt, 0.05)
	visible = _age < STAYS
	queue_redraw()


func _draw() -> void:
	var slide := ease(clampf(_age / 0.35, 0.0, 1.0), 0.3) - ease(clampf((_age - STAYS + 0.35) / 0.35, 0.0, 1.0), 3.0)
	var letters := mini(76, int(size.x * 0.95 / maxf(_title.length(), 1.0)))
	var wide := maxf(Ink.FONT.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + 110.0, 440.0)
	var from_right := _age > STAYS / 2.0
	var at := Vector2(size.x / 2.0 + (1.0 - slide) * size.x * (1.0 if from_right else -1.0), size.y * 0.5)
	Ink.plate(self, Rect2(at - Vector2(wide / 2.0, 62), Vector2(wide, 124)), Color(0.95, 0.25, 0.4), 26)
	Ink.text(self, _title, at + Vector2(0, -14 if _where != "" else 0), letters, Color.WHITE)
	if _where != "":
		Ink.text(self, _where, at + Vector2(0, 38), 30, Color(1.0, 0.85, 0.25))
	Ink.text(self, _about, at + Vector2(0, 92), 27, Color.WHITE, 9)
