class_name RoadSign
extends RefCounted
## Signs over the road, in the colors that part of the world uses, with the numbers of the roads being driven.

const GREEN := Color(0.0, 0.35, 0.2)
const BLUE := Color(0.0, 0.25, 0.62)
const LOW := 7.4          ## room under the signs
const TALL := 3.6
## Region styles by family: [motorways, other big roads].
const COLORS := {
	"america": [GREEN, GREEN], "pacificcoast": [GREEN, GREEN], "southwest": [GREEN, GREEN], "mountainwest": [GREEN, GREEN], "latin": [GREEN, GREEN],
	"oceania": [GREEN, GREEN], "britain": [BLUE, GREEN], "europe": [BLUE, BLUE], "nordic": [GREEN, BLUE], "mediterranean": [GREEN, BLUE],
	"aegean": [GREEN, BLUE], "anatolia": [GREEN, BLUE], "eastasia": [GREEN, BLUE], "southasia": [BLUE, GREEN], "tropics": [GREEN, GREEN],
	"desert": [BLUE, BLUE], "savanna": [BLUE, GREEN],
	# Countries that differ from their neighbors.
	"spain": [BLUE, BLUE], "barcelona": [BLUE, BLUE], "portugal": [BLUE, BLUE], "provence": [BLUE, GREEN], "paris": [BLUE, GREEN],
	"denmark": [BLUE, BLUE], "russia": [GREEN, BLUE], "siberia": [GREEN, BLUE], "bohemia": [GREEN, BLUE], "poland": [BLUE, GREEN], "hawaii": [GREEN, GREEN], "alaska": [GREEN, GREEN],
}

static var _font: FontVariation


static func font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = load("res://fonts/Overpass.ttf")
		_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
	return _font


static func color(region: String, motorway: bool) -> Color:
	var pair: Array = COLORS.get(region, [])
	if pair.is_empty():
		pair = COLORS.get(Region.root(region), [GREEN, BLUE])
	return pair[0 if motorway else 1]


## A gantry across the whole road. "data" has "text", and maybe "ref", "net", "motorway", "next" and "in" (meters).
static func gantry(p: Node3D, data: Dictionary, region: String, reach: float) -> void:
	var steel := SetPieces.paint(Color(0.55, 0.57, 0.6), 0.15)
	for x: float in [-reach, reach]:
		SetPieces.box(p, Vector3(0.45, LOW + TALL + 2.5, 0.45), Vector3(x, (LOW + TALL) / 2.0 - 1.25, -0.4), steel)
	for y: float in [LOW + 0.7, LOW + TALL - 0.7]:
		SetPieces.box(p, Vector3(reach * 2.0, 0.22, 0.22), Vector3(0, y, -0.4), steel)
	var back := color(region, data.get("motorway", false))
	var next: String = data.get("next", "")
	var room := reach * 2.0 - 1.6
	var wide := room if next == "" else room * 0.52
	wide = minf(wide, 12.0)
	var left := 0.0 if next == "" else -room * 0.25
	_plate(p, Vector2(wide, TALL), Vector3(left, LOW + TALL / 2.0, 0), back)
	var ref: String = data.get("ref", "")
	if ref == "":
		_line(p, data["text"], Vector3(left, LOW + 2.3, 0.1), wide - 0.8, 1.3)
	else:
		_shield(p, ref, data.get("net", ""), region, Vector3(left, LOW + 2.65, 0.1))
		_line(p, data["text"], Vector3(left, LOW + 1.3, 0.1), wide - 0.8, 1.05)
	for x: float in [-0.25, 0.25]:
		_line(p, "↓" if region != "germany" else "↑", Vector3(left + x * wide, LOW + 0.42, 0.1), 1.0, 0.7)
	if next != "":
		var side := room * 0.265
		var small := minf(room * 0.44, 10.0)
		_plate(p, Vector2(small, TALL * 0.8), Vector3(side, LOW + TALL * 0.4 + 0.2, 0), back)
		_line(p, next, Vector3(side, LOW + 2.1, 0.1), small - 0.7, 1.1)
		_line(p, _ahead(data.get("in", 0.0)), Vector3(side, LOW + 0.9, 0.1), small - 0.7, 0.8)


## A real sign on two posts beside a country road: the name of the next side road.
static func roadside(p: Node3D, data: Dictionary, region: String) -> void:
	var wide: float = data["wide"]
	var steel := SetPieces.paint(Color(0.55, 0.57, 0.6), 0.15)
	for x: float in [-0.33, 0.33]:
		SetPieces.box(p, Vector3(0.24, 11.0, 0.24), Vector3(wide * x, 0.4, -0.25), steel)
	_plate(p, Vector2(wide, 2.7), Vector3(0, 4.7, 0), color(region, false))
	var lines := _halves(data["text"]) if (data["text"] as String).length() > 12 else PackedStringArray([data["text"]])
	for k in lines.size():
		_line(p, lines[k], Vector3(0, 4.7 + (0.58 - k * 1.16 if lines.size() > 1 else 0.0), 0.1), wide - 0.8, 1.1 if lines.size() > 1 else 1.6)


## Splits a long name at the space closest to its middle.
static func _halves(text: String) -> PackedStringArray:
	var best := -1
	for i in text.length():
		if text[i] == " " and (best < 0 or absi(i * 2 - text.length()) < absi(best * 2 - text.length())):
			best = i
	return PackedStringArray([text]) if best < 0 else PackedStringArray([text.left(best), text.substr(best + 1)])


static func _ahead(meters: float) -> String:
	if not Units.imperial:
		return "%d m" % maxi(roundi(meters / 100.0) * 100, 100) if meters < 1000.0 else "%.1f km" % (meters / 1000.0)
	var quarters := maxi(roundi(meters / 402.3), 1)
	var words: String = str(quarters / 4) if quarters >= 4 else ""
	words += ["", "¼", "½", "¾"][quarters % 4]
	return words + (" MILE" if quarters <= 4 else " MILES")


static func _plate(p: Node3D, size: Vector2, at: Vector3, tint: Color) -> void:
	SetPieces.box(p, Vector3(size.x, size.y, 0.14), at - Vector3(0, 0, 0.08), SetPieces.paint(Color(0.93, 0.95, 0.95), 0.35))
	SetPieces.box(p, Vector3(size.x - 0.24, size.y - 0.24, 0.14), at, SetPieces.paint(tint, 0.45))


static func _line(p: Node3D, text: String, at: Vector3, wide: float, tall: float, tint := Color.WHITE) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = font()
	label.font_size = 96
	label.outline_size = 0
	label.modulate = tint
	label.pixel_size = minf(wide / maxf(font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x, 1.0), tall / 96.0)
	label.position = at
	p.add_child(label)


## The badge around a road number.
static func _shield(p: Node3D, ref: String, net: String, region: String, at: Vector3) -> void:
	var wide := maxf(ref.length() * 0.62 + 0.7, 1.5)
	if net == "us-interstate" or net == "US:I":
		SetPieces.box(p, Vector3(wide + 0.12, 1.5, 0.05), at, SetPieces.paint(Color.WHITE, 0.4))
		SetPieces.box(p, Vector3(wide, 0.98, 0.06), at - Vector3(0, 0.2, -0.01), SetPieces.paint(Color(0.05, 0.2, 0.6), 0.45))
		SetPieces.box(p, Vector3(wide, 0.34, 0.06), at + Vector3(0, 0.5, 0.01), SetPieces.paint(Color(0.8, 0.08, 0.12), 0.45))
		_line(p, ref, at + Vector3(0, -0.22, 0.1), wide - 0.3, 0.95)
		return
	var paper := Color.WHITE
	var ink := Color(0.04, 0.04, 0.05)
	if net == "e-road":
		paper = GREEN.lightened(0.1)
		ink = Color.WHITE
	elif not net.begins_with("US") and not net.begins_with("us") and net != "":
		if ref.begins_with("A") and region in ["paris", "provence"]:
			paper = Color(0.8, 0.08, 0.12)
			ink = Color.WHITE
	SetPieces.box(p, Vector3(wide + 0.14, 1.34, 0.05), at, SetPieces.paint(Color.WHITE if ink == Color.WHITE else ink, 0.3))
	SetPieces.box(p, Vector3(wide, 1.2, 0.06), at + Vector3(0, 0, 0.01), SetPieces.paint(paper, 0.4))
	_line(p, ref, at + Vector3(0, 0, 0.1), wide - 0.3, 1.0, ink)
