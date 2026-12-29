class_name GhostCard
extends Control
## A picture of a lap to send to friends: the track, the time, and a code with the whole ghost in it. The code is
## big and plain enough to survive what chat apps do to pictures.

const WIDE := 1080
const TALL := 1520
const GOLD := Color(1.0, 0.85, 0.25)
const CODE := Rect2(150, 664, 780, 780)

var _ghost: Ghost
var _title := ""
var _where := ""
var _photo: Texture2D
var _sketch := PackedVector2Array()
var _code: ImageTexture


## The finished picture, or null when the lap is too long for one or can't be sent at all.
static func make(tree: SceneTree, id: String, weather: int) -> Image:
	var link := Records.link(id, weather)
	var ghost := Records.ghost(id, weather)
	if link == "":
		return null
	var grid := QrCode.make(GhostCode.PAGE, GhostCode.digits(link))
	if grid.is_empty():
		return null
	var card := GhostCard.new()
	card._ghost = ghost
	card._title = Cups.row(id)[1]
	card._where = Cups.row(id)[3]
	if ResourceLoader.exists("res://art/tracks/%s.webp" % id):
		card._photo = Cups.picture(id)
	else:
		card._sketch = TrackShelf.shape(id)
	var code := QrCode.picture(grid)
	code.resize(int(CODE.size.x), int(CODE.size.y), Image.INTERPOLATE_NEAREST)
	card._code = ImageTexture.create_from_image(code)
	card.size = Vector2(WIDE, TALL)
	var view := SubViewport.new()
	view.size = Vector2i(WIDE, TALL)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(card)
	tree.root.add_child(view)
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	view.queue_free()
	if picture:
		picture.convert(Image.FORMAT_RGB8)
	return picture


## Such as INK_MONACO_1-22.07.png, so it can be found again among other pictures.
static func file_name(id: String, weather: int) -> String:
	var ghost := Records.ghost(id, weather)
	var parts := [ghost.name if ghost.name != "" else "GHOST", String(Cups.row(id)[1]).left(40), Main.clock(ghost.time).replace(":", "-")]
	return "_".join(parts).validate_filename().replace(" ", "-") + ".png"


func _draw() -> void:
	draw_rect(Rect2(0, 0, WIDE, TALL), Color(0.13, 0.07, 0.34))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 560), Vector2(WIDE, 400), Vector2(WIDE, TALL), Vector2(0, TALL)]), Color(0.95, 0.25, 0.4))
	var frame := Rect2(50, 44, 980, 400)
	draw_rect(frame.grow(12), Ink.DARK)
	if _photo:
		var from := _photo.get_size()
		var part := frame.size * minf(from.x / frame.size.x, from.y / frame.size.y)
		draw_texture_rect_region(_photo, frame, Rect2((from - part) / 2.0, part))
	else:
		draw_rect(frame, Color(0.86, 0.9, 0.8))
		if _sketch.size() > 1:
			var way := Transform2D(0.0, Vector2.ONE * 170.0, 0.0, frame.get_center()) * _sketch
			draw_polyline(way, Ink.DARK, 22.0, true)
			draw_polyline(way, Color(1.0, 0.25, 0.45), 12.0, true)
	Ink.text(self, _title, Vector2(WIDE / 2.0, 446), mini(110, int(1900.0 / maxf(_title.length(), 1.0))), GOLD, 26)
	Ink.text(self, Main.clock(_ghost.time), Vector2(WIDE / 2.0, 550), 118, Color.WHITE, 26)
	var about: String = "%s IN A %s%s" % [_ghost.name if _ghost.name != "" else "A FRIEND", Garage.CARS[_ghost.car]["name"], ["", ", IN RAIN", ", IN SNOW"][_ghost.weather]]
	Ink.text(self, about, Vector2(WIDE / 2.0, 628), mini(40, int(1750.0 / maxf(about.length(), 1.0))), Color.WHITE, 12)
	draw_rect(CODE.grow(10), Ink.DARK)
	draw_texture_rect(_code, CODE, false)
	Ink.text(self, "BEAT MY GHOST! SCAN THIS, OR ADD THE PICTURE IN GEOKART", Vector2(WIDE / 2.0, 1484), 38, Color.WHITE, 12)
