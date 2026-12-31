extends Control
## The first thing drawn: the logo, while the game itself loads. Knows nothing of the rest of the game, because
## naming any of it here would load it before this is on the screen.

const BACK := Color(0.09, 0.07, 0.2)

var _logo: Texture2D = preload("res://logo.png")
var _font: Font = preload("res://fonts/Bangers-Regular.ttf")


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The second frame begins once the first has been handed to the screen.
	for i in 3:
		await get_tree().process_frame
	get_tree().change_scene_to_file("res://main.tscn")


## The same picture as the Curtain that takes over from here.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var wide := size.x * 0.5
	var tall := wide * _logo.get_height() / _logo.get_width()
	draw_texture_rect(_logo, Rect2(Vector2(size.x / 2.0 - wide / 2.0, size.y / 2.0 - tall / 2.0 - 40.0), Vector2(wide, tall)), false)
	draw_string(_font, Vector2(0, size.y - 56), "LOADING...", HORIZONTAL_ALIGNMENT_CENTER, size.x, 36, Color(1.0, 0.85, 0.25))
