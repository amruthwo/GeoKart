class_name GhostCard
extends Control
## Pictures to send to friends: a lap, one of the player's own maps, or both at once. The code on them holds all of
## it, and is big and plain enough to survive what chat apps do to pictures.

const WIDE := 1080
const TALL := 1520
const GOLD := Color(1.0, 0.85, 0.25)
const NIGHT := Color(0.13, 0.07, 0.34)
const CODE := Rect2(150, 664, 780, 780)
const PHOTO := Rect2(50, 44, 980, 400)
const FINEST := 90             ## squares across a code that still fit the small spot on a map's card
const MAP_CODE := Rect2(60, 846, 560, 560)
const MAP_PHOTO := Rect2(50, 44, 980, 640)

var _ghost: Ghost              ## null on a card with only a map
var _title := ""
var _from := ""                ## who shared the map
var _map := {}                 ## the player's own track, or {} for one that comes with the game
var _photo: Texture2D
var _sketch := PackedVector2Array()
var _code: ImageTexture
var _roomy := false            ## a map with a code that needs more room


## The finished picture, or null when the lap is too long for one or can't be sent at all.
static func make(tree: SceneTree, id: String, weather: int) -> Image:
	var card := GhostCard.new()
	card._ghost = Records.ghost(id, weather)
	if not Track.comes_with(id):
		card._map = JSON.parse_string(FileAccess.get_file_as_string(TrackShelf.path(id)))
	return await card._finish(tree, id, Records.link(id, weather))


## Only the map.
static func make_map(tree: SceneTree, id: String, from: String) -> Image:
	var card := GhostCard.new()
	card._from = from
	card._map = JSON.parse_string(FileAccess.get_file_as_string(TrackShelf.path(id)))
	return await card._finish(tree, id, TrackShelf.link(id))


func _finish(tree: SceneTree, id: String, link: String) -> Image:
	var grid := QrCode.make(link.get_slice("#", 0) + "#", GhostCode.digits(link)) if link != "" else [] as Array[PackedByteArray]
	if grid.is_empty():
		queue_free()
		return null
	_title = Cups.row(id)[1]
	_roomy = _ghost != null or grid.size() > FINEST
	if _map.is_empty():
		_photo = Cups.picture(id)
	else:
		_photo = await MapPicture.take(tree, _map, PHOTO.size if _roomy else MAP_PHOTO.size, 62.0 if _roomy else 48.0)
		if _photo == null:
			_sketch = TrackShelf.shape(id)
	var code := QrCode.picture(grid)
	code.resize(int(CODE.size.x if _roomy else MAP_CODE.size.x), int(CODE.size.y if _roomy else MAP_CODE.size.y), Image.INTERPOLATE_NEAREST)
	_code = ImageTexture.create_from_image(code)
	size = Vector2(WIDE, TALL)
	var view := SubViewport.new()
	view.size = Vector2i(WIDE, TALL)
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(self)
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


static func map_file(id: String) -> String:
	return (String(Cups.row(id)[1]).left(40) + "_MAP").validate_filename().replace(" ", "-") + ".png"


func _draw() -> void:
	draw_rect(Rect2(0, 0, WIDE, TALL), NIGHT)
	if _ghost:
		_draw_lap()
	elif _roomy:
		_draw_fine_map()
	else:
		_draw_map()


func _draw_lap() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(0, 560), Vector2(WIDE, 400), Vector2(WIDE, TALL), Vector2(0, TALL)]), Color(0.95, 0.25, 0.4))
	_draw_photo(PHOTO)
	Ink.text(self, _title, Vector2(WIDE / 2.0, 446), mini(110, int(1900.0 / maxf(_title.length(), 1.0))), GOLD, 26)
	var time := Main.clock(_ghost.time)
	Ink.text(self, time, Vector2(WIDE / 2.0, 550), 118, Color.WHITE, 26)
	var about: String = "%s IN A %s%s" % [_ghost.name if _ghost.name != "" else "A FRIEND", Garage.CARS[_ghost.car]["name"], ["", ", IN RAIN", ", IN SNOW"][_ghost.weather]]
	if not _map.is_empty():
		about += "   %s   %s" % ["A TO B" if _map["open"] else "LOOP", Units.far(_map["length"])]
		var wide := Ink.FONT.get_string_size(time, HORIZONTAL_ALIGNMENT_LEFT, -1, 118).x
		draw_texture_rect(GhostView._picture(), Rect2(WIDE / 2.0 - wide / 2.0 - 136, 494, 104, 104), false)
	Ink.text(self, about, Vector2(WIDE / 2.0, 628), mini(40, int(1750.0 / maxf(about.length(), 1.0))), Color.WHITE, 12)
	draw_rect(CODE.grow(10), Ink.DARK)
	draw_texture_rect(_code, CODE, false)
	Ink.text(self, "BEAT MY GHOST! SCAN THIS, OR ADD THE PICTURE IN GEOKART" if _map.is_empty() else "MY MAP, MY GHOST. SCAN THIS, OR ADD THE PICTURE IN GEOKART", Vector2(WIDE / 2.0, 1484), 38, Color.WHITE, 12)


func _draw_map() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(0, 780), Vector2(WIDE, 620), Vector2(WIDE, TALL), Vector2(0, TALL)]), Color(0.1, 0.52, 0.86))
	_draw_photo(MAP_PHOTO)
	Ink.text(self, _title, Vector2(WIDE / 2.0, 700), mini(116, int(1900.0 / maxf(_title.length(), 1.0))), GOLD, 26)
	draw_rect(MAP_CODE.grow(10), Ink.DARK)
	draw_texture_rect(_code, MAP_CODE, false)
	Ink.text(self, "A TO B" if _map["open"] else "LOOP", Vector2(850, 900), 64, Color.WHITE, 16)
	Ink.text(self, Units.far(_map["length"]), Vector2(850, 996), 92, GOLD, 16)
	Ink.text(self, "%s OF HILLS" % Units.near(_map["climb"]), Vector2(850, 1082), 46, Color.WHITE, 16)
	# The hills from the side.
	var box := Rect2(670, 1150, 360, 200)
	Ink.plate(self, box, Color(0.17, 0.11, 0.36), 10)
	var tall: Array = _map["points"].map(func(p: Array) -> float: return p[1])
	var bottom: float = tall.min()
	var most := maxf(tall.max() - bottom, 25.0)   # flat ones look flat
	var line := PackedVector2Array()
	for i in 160:
		line.append(Vector2(box.position.x + 20 + i * 2.0, box.end.y - 45 - (tall[i * (tall.size() - 1) / 159] - bottom) / most * 120.0))
	draw_colored_polygon(PackedVector2Array([Vector2(line[0].x, box.end.y - 20)]) + line + PackedVector2Array([Vector2(line[-1].x, box.end.y - 20)]), Color(0.3, 0.8, 0.45))
	draw_polyline(line, Color.WHITE, 5.0, true)
	if _from != "":
		Ink.text(self, "SHARED BY " + _from, Vector2(850, 1394), mini(36, int(620.0 / (_from.length() + 10.0))), Color.WHITE, 12)
	Ink.text(self, "RACE MY ROADS! SCAN THIS, OR ADD THE PICTURE IN GEOKART", Vector2(WIDE / 2.0, 1476), 38, Color.WHITE, 12)


func _draw_fine_map() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(0, 560), Vector2(WIDE, 400), Vector2(WIDE, TALL), Vector2(0, TALL)]), Color(0.1, 0.52, 0.86))
	_draw_photo(PHOTO)
	Ink.text(self, _title, Vector2(WIDE / 2.0, 446), mini(110, int(1900.0 / maxf(_title.length(), 1.0))), GOLD, 26)
	Ink.text(self, "%s   %s" % ["A TO B" if _map["open"] else "LOOP", Units.far(_map["length"])], Vector2(WIDE / 2.0, 550), 92, Color.WHITE, 24)
	var about := "%s OF HILLS" % Units.near(_map["climb"]) + ("   SHARED BY " + _from if _from != "" else "")
	Ink.text(self, about, Vector2(WIDE / 2.0, 628), 40, Color.WHITE, 12)
	draw_rect(CODE.grow(10), Ink.DARK)
	draw_texture_rect(_code, CODE, false)
	Ink.text(self, "RACE MY ROADS! SCAN THIS, OR ADD THE PICTURE IN GEOKART", Vector2(WIDE / 2.0, 1484), 38, Color.WHITE, 12)


func _draw_photo(frame: Rect2) -> void:
	draw_rect(frame.grow(12), Ink.DARK)
	if _photo:
		var from := _photo.get_size()
		var part := frame.size * minf(from.x / frame.size.x, from.y / frame.size.y)
		draw_texture_rect_region(_photo, frame, Rect2((from - part) / 2.0, part))
	else:
		draw_rect(frame, Color(0.86, 0.9, 0.8))
		if _sketch.size() > 1:
			var way := Transform2D(0.0, Vector2.ONE * (frame.size.y / 2.0 - 40.0), 0.0, frame.get_center() - Vector2(0, 12)) * _sketch
			draw_polyline(way, Ink.DARK, 22.0, true)
			draw_polyline(way, Color(1.0, 0.25, 0.45), 12.0, true)
	if not _map.is_empty() and _photo:
		var words := "© OPENSTREETMAP  © OPENMAPTILES  OPENFREEMAP"
		var wide := Ink.FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 20
		draw_rect(Rect2(frame.end.x - wide, frame.position.y, wide, 27), Color(1, 1, 1, 0.85))
		draw_string(Ink.FONT, Vector2(frame.end.x - wide + 10, frame.position.y + 20), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Ink.DARK)
