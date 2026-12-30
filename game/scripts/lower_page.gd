class_name LowerPage
extends Control
## What the lower screen shows: the whole track and the standings during a race, and in the menus whatever
## goes with the page above it.

const GOLD := Color(1.0, 0.85, 0.25)
const BACK := Color(0.09, 0.04, 0.25)
const PANEL := Color(0.17, 0.11, 0.36)
const PLAIN := preload("res://fonts/Overpass.ttf")

static var _shapes := {}

var game: Node                  ## the running main scene
var garage: GaragePage          ## the garage's buttons, while they're down here
var _under := MapCanvas.new()   ## the map around the one being drawn on above
var _track: Track
var _line := PackedVector2Array()
var _rows := {}                 ## kart id: the height its row is drawn at
var _race: Race
var _pause: InkButton
var _picks: Array[InkButton] = []
var _kind := ""
var _told := []                 ## the times being shown, and what they're for
var _roads := {}                ## finished drawings of routes
var _course: ArrayMesh          ## the track being raced
var _view := Transform2D()      ## from the track to where it's drawn
var _way := PackedVector2Array()
var _logo: Texture2D = preload("res://logo.png")


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_pause = InkButton.make("PAUSE", Rect2(), Menu.PURPLE, _press_pause, InkButton.Look.PLATE, 40)
	_pause.focus_mode = FOCUS_NONE
	_pause.hide()
	add_child(_pause)


## The lower screen was turned on or off, so the garage's buttons have to move.
func shown(_on: bool) -> void:
	if is_instance_valid(game) and game._menu.page == Menu.Page.GARAGE:
		game._menu.open(Menu.Page.GARAGE)


func _what() -> String:
	if not is_instance_valid(game) or game.race == null or Curtain.up:
		return "logo"
	if game._maker_screen:
		return "maker"
	if game.phase != game.Phase.TITLE:
		return "race"
	if is_instance_valid(garage):
		return "garage"
	var page: Menu.Page = game._menu.page
	if page == Menu.Page.MULTI and game._net.role == Net.Role.HOST:
		return "host"
	return "track" if _pointed() != "" else "cup" if page == Menu.Page.CUP else "shelf"


## Called for every new picture.
func look() -> void:
	var kind := _what()
	if kind != _kind:
		_kind = kind
		_told = []
		for b in _picks:
			b.queue_free()
		_picks.clear()
		if _under.get_parent():
			remove_child(_under)
		if kind == "shelf":
			_make_shelf()
		elif kind == "maker":
			_under.store = game._maker_screen.store
			_under.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			add_child(_under)
			move_child(_under, 0)
	_pause.visible = kind == "race" and game.phase != game.Phase.DONE
	if _pause.visible:
		_pause.words = "RESUME" if game.phase == game.Phase.PAUSED else "PAUSE"
		_pause.position = Vector2(size.x - 440, size.y - 104)
		_pause.size = Vector2(400, 76)
	if kind == "maker":
		_follow_maker()
	queue_redraw()


func _press_pause() -> void:
	game._set_phase(game.Phase.RACING if game.phase == game.Phase.PAUSED else game.Phase.PAUSED)


func _draw() -> void:
	if _kind != "maker":
		draw_rect(Rect2(Vector2.ZERO, size), BACK)
	match _kind:
		"race": _draw_race()
		"shelf": _draw_shelf()
		"track": _draw_track(_pointed())
		"cup": _draw_cup()
		"host": _draw_host()
		"garage": Ink.text(self, "GARAGE", Vector2(size.x / 2, 74), 72, GOLD)
		"maker": pass
		_: _draw_logo()


func _draw_logo() -> void:
	var wide := size.x * 0.8
	var tall := wide * _logo.get_height() / _logo.get_width()
	draw_texture_rect(_logo, Rect2((size - Vector2(wide, tall)) / 2.0, Vector2(wide, tall)), false)


# --- Racing
func _draw_race() -> void:
	var race: Race = game.race
	var me: KartSim = game.kart
	if race != _race:
		_race = race
		_rows.clear()
	var known: int = game.TRACKS.find(game._here)
	var title: String = game.TRACK_NAMES[known] if known >= 0 else race.track.name.to_upper()
	var side := 440.0
	var room := Rect2(36, 130, size.x - side - 72, size.y - 170)
	if race.track != _track:
		_track = race.track
		_lay_course(room)
	_draw_map(room, race, me)
	var wide := size.x - side - 40
	Ink.text(self, title, Vector2(36 + wide / 2, 66), mini(64, int(wide * 1.75 / maxf(title.length(), 1.0))), GOLD, 14)
	var x := size.x - side
	if game.solo:
		_facts(x, [["TIME", game.clock(me.lap_time if me.finish_time == 0.0 else me.last_lap)], ["YOUR BEST", game.clock(game.best) if game.best > 0.0 else "-"], ["GHOST" if game._rival == null or game._rival.name == "" else game._rival.name, game.clock(game._rival.time) if game._rival else "-"], ["TO GO", Units.left(maxf(_track.lap_length - me.progress, 0.0)) if me.finish_time == 0.0 else "FINISHED"]])
		return
	var about := "%s TO GO" % Units.left(maxf(_track.lap_length - me.progress, 0.0)) if _track.open else "LAP %d OF %d" % [mini(me.lap + 1, race.laps), race.laps]
	Ink.text(self, "FINISHED" if me.finish_time > 0.0 else about, Vector2(x + 200, 66), 48)
	var step := minf((size.y - 250.0) / maxf(race.order.size(), 1.0), 108.0)
	var ahead: KartSim = race.karts[race.order[0]] if not race.order.is_empty() else null
	for place in race.order.size():
		var id := race.order[place]
		var k := race.karts[id]
		var to := 124.0 + place * step
		# Rows slide past each other when places change.
		_rows[id] = lerpf(_rows.get(id, to), to, 0.3)
		var rect := Rect2(x, _rows[id], 400, step - 14.0)
		var mine := id == race.me
		Ink.plate(self, rect, Menu.RED if mine else PANEL, 10)
		var mid := rect.get_center().y
		var tint: Color = game._map.rival_colors[id] if id < game._map.rival_colors.size() else Color.WHITE
		Ink.text(self, str(place + 1), Vector2(x + 40, mid), 52, GOLD if place == 0 else Color.WHITE)
		draw_circle(Vector2(x + 90, mid), 17, Ink.DARK)
		draw_circle(Vector2(x + 90, mid), 13, tint)
		var name: String = game._name_of(id)
		draw_string(Ink.FONT, Vector2(x + 118, mid - 1), name, HORIZONTAL_ALIGNMENT_LEFT, 268, mini(34, int(268 * 1.8 / maxf(name.length(), 1.0))))
		var gap := "LEADER" if place == 0 else "+" + Units.left(maxf(ahead.progress - k.progress, 0.0))
		if k.finish_time > 0.0:
			gap = game.clock(k.finish_time)
		draw_string(Ink.FONT, Vector2(x + 118, mid + 28), gap, HORIZONTAL_ALIGNMENT_LEFT, 268, 25, Color(1, 1, 1, 0.8) if place > 0 else GOLD)


## Draws the track into a mesh, once per race track.
func _lay_course(room: Rect2) -> void:
	_line.clear()
	var box := Rect2(_track.centers[0].x, _track.centers[0].z, 0, 0)
	for i in range(0, _track.size(), 2):
		_line.append(Vector2(_track.centers[i].x, _track.centers[i].z))
		box = box.expand(_line[-1])
	var inner := room.grow(-34)
	var fit := minf(inner.size.x / maxf(box.size.x, 1.0), inner.size.y / maxf(box.size.y, 1.0))
	_view = Transform2D(0.0, Vector2.ONE * fit, 0.0, inner.get_center() - box.get_center() * fit)
	_way = _view * _line
	if not _track.open:
		_way.append(_way[0])
	var wide := 14.0 if fit > 0.35 else 6.0   # long roads fold up close together
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_road(tool, _way, Ink.DARK, wide + 7.0)
	_road(tool, _way, Color(0.62, 0.58, 0.75), wide)
	# Tight corners stand out.
	for i in _way.size() - 1:
		var tint := MiniMap.color_for(MiniMap.corner_radius(_track, i * 2))
		if tint != MiniMap.EASY:
			_bar(tool, _way[i], _way[i + 1], tint, wide / 2.0)
	_course = tool.commit()


func _draw_map(room: Rect2, race: Race, me: KartSim) -> void:
	Ink.plate(self, room, Color(0.12, 0.08, 0.27), 0)
	draw_mesh(_course, null)
	for at: float in ([_track.start, _track.finish] if _track.open else [0.0]):
		var spot := _way[clampi(int(at / (Track.SPACING * 2)), 0, _way.size() - 1)]
		draw_circle(spot, 15, Ink.DARK)
		draw_circle(spot, 11, Color.WHITE)
		draw_circle(spot, 5, Ink.DARK)
	for place in range(race.order.size() - 1, -1, -1):
		var k := race.karts[race.order[place]]
		if k == me:
			continue
		var spot := _view * Vector2(k.pos.x, k.pos.z)
		draw_circle(spot, 19, Ink.DARK)
		draw_circle(spot, 15, game._map.rival_colors[k.id])
		Ink.text(self, str(place + 1), spot, 20, Color.WHITE, 8)
	draw_set_transform(_view * Vector2(me.pos.x, me.pos.z), -me.travel, Vector2.ONE * 2.6)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(11, 11), Vector2(0, 5), Vector2(-11, 11)]), Color.WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -9), Vector2(7, 7), Vector2(0, 3), Vector2(-7, 7)]), Color(1.0, 0.2, 0.25))
	draw_set_transform(Vector2.ZERO)


func _facts(x: float, list: Array) -> void:
	for i in list.size():
		var rect := Rect2(x, 124 + i * 170, 400, 146)
		Ink.plate(self, rect, PANEL, 10)
		Ink.text(self, list[i][0], rect.position + Vector2(200, 40), 32, GOLD)
		Ink.text(self, list[i][1], rect.position + Vector2(200, 96), 54)


# --- Menus
## The track highlighted above, or the one about to be raced. "" when it isn't about one track.
func _pointed() -> String:
	var menu: Menu = game._menu
	if menu.page == Menu.Page.TRIAL and menu._page is TimeList:
		return menu._page.pointed()
	if menu.page == Menu.Page.SETUP:
		return game.custom_id if game.custom_id != "" else game._here
	var held := game.get_viewport().gui_get_focus_owner() as InkButton
	if held == null or not InkButton.show_focus:
		return ""
	if held.has_meta("id"):
		return held.get_meta("id")
	if menu.page == Menu.Page.CUP and String(held.name).begins_with("Race"):
		return Cups.all()[menu.cup]["tracks"][int(String(held.name).right(1))][0]
	return ""


## {"line", "length", "open"} of any track.
static func facts(id: String) -> Dictionary:
	if _shapes.is_empty():
		var all: Dictionary = (load("res://art/shapes.json") as JSON).data
		for key: String in all:
			var line := PackedVector2Array()
			for p: Array in all[key]["line"]:
				line.append(Vector2(p[0], p[1]))
			_shapes[key] = {"line": line, "length": all[key]["length"], "open": all[key]["open"]}
	if _shapes.has(id):
		return _shapes[id]
	for t in TrackShelf.all():
		if t["id"] == id:
			_shapes[id] = {"line": TrackShelf.shape(id), "length": t["length"], "open": t["open"]}
			return _shapes[id]
	return {}


## Adds a line to a mesh, with round corners, because sharp ones grow spikes in hairpins. One mesh is one thing
## to draw, where thousands of circles would halve the frame rate.
static func _road(tool: SurfaceTool, way: PackedVector2Array, color: Color, thick: float) -> void:
	var half := thick / 2.0
	var last := way[0]
	_dot(tool, last, color, half)
	for i in range(1, way.size()):
		if way[i].distance_squared_to(last) < 9.0 and i < way.size() - 1:
			continue
		_bar(tool, last, way[i], color, half)
		_dot(tool, way[i], color, half)
		last = way[i]


static func _bar(tool: SurfaceTool, from: Vector2, to: Vector2, color: Color, half: float) -> void:
	var side := (to - from).orthogonal().normalized() * half
	_corners(tool, [from + side, from - side, to - side, from + side, to - side, to + side], color)


static func _dot(tool: SurfaceTool, at: Vector2, color: Color, half: float) -> void:
	for k in 10:
		_corners(tool, [at, at + Vector2.from_angle(TAU * k / 10) * half, at + Vector2.from_angle(TAU * (k + 1) / 10) * half], color)


static func _corners(tool: SurfaceTool, list: Array[Vector2], color: Color) -> void:
	for p in list:
		tool.set_color(color)
		tool.add_vertex(Vector3(p.x, p.y, 0))


func _route(id: String, room: Rect2, thick: float) -> void:
	var about := facts(id)
	if about.is_empty() or (about["line"] as PackedVector2Array).size() < 2:
		return
	var line: PackedVector2Array = about["line"]
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line:
		box = box.expand(p)
	var fit := minf(room.size.x / maxf(box.size.x, 0.01), room.size.y / maxf(box.size.y, 0.01))
	var way := Transform2D(0.0, Vector2.ONE * fit, 0.0, room.get_center() - box.get_center() * fit) * line
	if int(about["length"]) > 5000:
		thick *= 0.5   # hairpins lie close together on long roads
	if not about["open"]:
		way.append(way[0])
	var key := "%s %s" % [id, room]
	if not _roads.has(key):
		if _roads.size() > 12:
			_roads.clear()
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_road(tool, way, Ink.DARK, thick * 1.7)
		_road(tool, way, Color(1.0, 0.25, 0.45), thick)
		_roads[key] = tool.commit()
	draw_mesh(_roads[key], null)
	for i: int in ([0, -1] if about["open"] else [0]):
		draw_circle(way[i], maxf(thick * 1.1, 13.0), Ink.DARK)
		draw_circle(way[i], maxf(thick * 0.75, 9.0), Color.WHITE if i == 0 else GOLD)


func _draw_track(id: String) -> void:
	var row := Cups.row(id)
	var about := facts(id)
	var name: String = row[1] if row[1] != "" else game._menu.track_name
	Ink.text(self, name, Vector2(size.x / 2, 76), mini(84, int(size.x * 1.6 / maxf(name.length(), 1.0))), GOLD, 16)
	Ink.text(self, row[3], Vector2(size.x / 2, 146), 38)
	var racing_time: bool = game._menu.page == Menu.Page.TRIAL or (game._menu.page == Menu.Page.SETUP and game.solo)
	var room := Rect2(40, 190, size.x - 80, size.y - (434 if racing_time else 390))
	Ink.plate(self, room, Color(0.12, 0.08, 0.27), 0)
	_route(id, room.grow(-60), 16.0)
	if about.is_empty():
		return
	if racing_time:
		_draw_times(id, about)
		return
	var laps := int(row[2])
	var best := Records.best(id, 0)
	var list := [["LENGTH", Units.far(about["length"])], ["RACE", "A TO B" if about["open"] else "%d LAPS" % laps]]
	if best > 0.0:
		list.append(["BEST LAP", game.clock(best)])
	var wide := (size.x - 80.0 - 24.0 * (list.size() - 1)) / list.size()
	for i in list.size():
		var rect := Rect2(40 + i * (wide + 24), size.y - 176, wide, 136)
		Ink.plate(self, rect, PANEL, 10)
		Ink.text(self, list[i][0], rect.position + Vector2(wide / 2, 38), 30, GOLD)
		Ink.text(self, list[i][1], rect.position + Vector2(wide / 2, 90), 50)


## The best lap in each kind of weather, and the ghosts to beat.
func _draw_times(id: String, about: Dictionary) -> void:
	var key: String = id + game._menu.ghost_note
	if _told.is_empty() or _told[0] != key:
		_told = [key]
		for w in 3:
			var friend := Records.ghost(id, w, true)
			_told.append([Records.best(id, w), "%s: %s" % [friend.name, game.clock(friend.time)] if friend else ""])
	Ink.text(self, Units.far(about["length"]), Vector2(size.x - 130, 226), 34, GOLD)
	var wide := (size.x - 80.0 - 48.0) / 3.0
	for w in 3:
		var rect := Rect2(40 + w * (wide + 24), size.y - 220, wide, 180)
		Ink.plate(self, rect, PANEL, 10)
		var mid := rect.position + Vector2(wide / 2, 0)
		var best: float = _told[w + 1][0]
		var rival: String = _told[w + 1][1]
		Ink.text(self, TimeList.COLUMNS[w][0], mid + Vector2(0, 36), 30, TimeList.COLUMNS[w][1])
		Ink.text(self, game.clock(best) if best > 0.0 else "NO TIME", mid + Vector2(0, 88), 56 if best > 0.0 else 40, Color.WHITE if best > 0.0 else Color(1, 1, 1, 0.5))
		Ink.text(self, rival if rival != "" else "NO FRIEND'S GHOST", mid + Vector2(0, 144), mini(28, int(wide * 1.6 / maxf(rival.length(), 1.0))), Color(1.0, 0.72, 0.45) if rival != "" else Color(1, 1, 1, 0.4), 8)


func _draw_cup() -> void:
	var cup: Dictionary = Cups.all()[clampi(game._menu.cup, 0, Cups.all().size() - 1)]
	Ink.text(self, cup["name"], Vector2(size.x / 2, 76), 84, GOLD, 16)
	var wide := (size.x - 104.0) / 2.0
	var tall := (size.y - 184.0) / 2.0
	for i in 4:
		var t: Array = cup["tracks"][i]
		var rect := Rect2(40 + i % 2 * (wide + 24), 140 + i / 2 * (tall + 24), wide, tall - 10)
		Ink.plate(self, rect, (cup["color"] as Color).darkened(0.45), 10)
		_route(t[0], Rect2(rect.position + Vector2(60, 40), rect.size - Vector2(120, 150)), 11.0)
		Ink.text(self, "%d. %s" % [i + 1, t[1]], Vector2(rect.get_center().x, rect.end.y - 66), 36)
		var about := facts(t[0])
		if not about.is_empty():
			Ink.text(self, "%s, %s" % [Units.far(about["length"]), "A TO B" if about["open"] else "%d LAPS" % t[2]], Vector2(rect.get_center().x, rect.end.y - 26), 26, Color(1, 1, 1, 0.85), 8)


## Every cup and its trophies. Tapping one opens it above.
func _make_shelf() -> void:
	var step := (size.y - 210.0) / Cups.LIST.size()
	for i in Cups.LIST.size():
		var b := InkButton.make(Cups.LIST[i]["name"], Rect2(40, 176 + i * step, size.x - 640, step - 14), Cups.LIST[i]["color"], func() -> void:
			if game._net.role == Net.Role.OFF:
				game._menu.cup = i
				game._menu.open(Menu.Page.CUP), InkButton.Look.PLATE, 40)
		b.focus_mode = FOCUS_NONE
		add_child(b)
		_picks.append(b)


func _draw_shelf() -> void:
	Ink.text(self, "TROPHIES", Vector2(40 + (size.x - 640) / 2, 76), 72, GOLD, 16)
	var gap := 134.0
	var x := size.x - 520.0
	for l in CpuDriver.LEVELS.size():
		Ink.text(self, CpuDriver.LEVELS[l]["name"], Vector2(x + l * gap, 134), 28)
	var step := (size.y - 210.0) / Cups.LIST.size()
	for i in Cups.LIST.size():
		var mid := 176 + i * step + (step - 14) / 2
		for l in CpuDriver.LEVELS.size():
			var won := Cups.trophy(i, l)
			var at := Vector2(x + l * gap, mid)
			draw_circle(at, 35, Ink.DARK)
			draw_circle(at, 30, Cups.MEDALS[won - 1] if won > 0 else PANEL)
			if won > 0:
				Ink.text(self, str(won), at, 38)


## Codes friends can scan off the lower screen while the menu stays usable above.
func _draw_host() -> void:
	var page := game._menu._page as MultiPage
	if page == null:
		return
	Ink.text(self, "JOIN MY GAME", Vector2(size.x / 2, 80), 84, GOLD, 16)
	var codes := []
	if not page._qr.is_empty():
		codes.append([page._qr, "1. JOIN THE HOTSPOT", "%s    %s" % [Hotspot.network(), Hotspot.password()]])
	if not page._page_qr.is_empty():
		codes.append([page._page_qr, "2. PLAY IN A BROWSER" if not codes.is_empty() else "PLAY IN A BROWSER", page._page.trim_prefix("https://")])
	if codes.is_empty():
		Ink.text(self, "GET ON WI-FI OR START A HOTSPOT", size / 2, 44)
		return
	var wide := size.x / codes.size()
	var side := minf(wide - 120.0, size.y - 460.0)
	for i in codes.size():
		var mid := wide * (i + 0.5)
		Ink.text(self, codes[i][1], Vector2(mid, 190), 40)
		QrCode.draw(self, codes[i][0], Rect2(mid - side / 2, 240, side, side))
		draw_string(PLAIN, Vector2(mid - wide / 2 + 10, 300 + side), codes[i][2], HORIZONTAL_ALIGNMENT_CENTER, wide - 20, 32)
	Ink.text(self, "WITH THE GEOKART APP: MULTIPLAYER, THEN GAMES NEARBY", Vector2(size.x / 2, size.y - 60), 34)


# --- Custom maps
## The lower map shows the area around, and dragging either one moves both.
func _follow_maker() -> void:
	var above: MapCanvas = game._maker_screen.canvas
	const OUT := 2.6
	if not _under.tapped.is_connected(_jump):
		_under.tapped.connect(_jump)
		_under.drawn_over.connect(_mark_view)
	if _under._fingers.is_empty():
		var zoom := clampf(above.zoom - OUT, 1.6, 17.0)
		if _under.x != above.x or _under.y != above.y or _under.zoom != zoom or _under.route != above.route or _under.stops != above.stops:
			_under.route = above.route
			_under.stops = above.stops
			_under.loop = above.loop
			_under.go(above.x, above.y, zoom)
	else:
		above.go(_under.x, _under.y, clampf(_under.zoom + OUT, above.zoom - 0.5, above.zoom + 0.5) if _under._many else above.zoom)


func _jump(px: float, py: float) -> void:
	var above: MapCanvas = game._maker_screen.canvas
	above.fly(px, py, above.zoom)


## Outlines the part of the map that's on the top screen.
func _mark_view(on: Control) -> void:
	if _kind != "maker" or not is_instance_valid(game) or game._maker_screen == null:
		return
	var above: MapCanvas = game._maker_screen.canvas
	var half := above.size / 2.0 / above.span()
	var box := Rect2(_under.to_screen(above.x - half.x, above.y - half.y), Vector2.ZERO).expand(_under.to_screen(above.x + half.x, above.y + half.y))
	on.draw_rect(box, Ink.DARK, false, 12)
	on.draw_rect(box, GOLD, false, 6)
	Ink.plate(on, Rect2(24, 24, 560, 60), PANEL, 8)
	Ink.text(on, "TAP TO GO THERE, DRAG TO MOVE", Vector2(304, 54), 34)
	on.draw_rect(Rect2(0, size.y - 38, size.x, 38), Color(1, 1, 1, 0.8))
	on.draw_string(PLAIN, Vector2(20, size.y - 11), "© OpenStreetMap contributors · OpenFreeMap © OpenMapTiles", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Ink.DARK)
