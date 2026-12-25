class_name Ink
extends RefCounted
## Comic-book drawing for the HUD: thick outlines, drop shadows and Bangers lettering.

const DARK := Color(0.07, 0.04, 0.18)
const FONT: Font = preload("res://fonts/Bangers-Regular.ttf")


## Text centered on a point.
static func text(ci: CanvasItem, words: String, at: Vector2, size: int, color := Color.WHITE, outline := 0, turn := 0.0, clear := 1.0) -> void:
	var wide := FONT.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := Vector2(-wide / 2.0, (FONT.get_ascent(size) - FONT.get_descent(size)) / 2.0)
	var edge := outline if outline > 0 else maxi(size / 4, 6)
	ci.draw_set_transform(at, turn)
	ci.draw_string_outline(FONT, from + Vector2(0, edge * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, Color(DARK, clear * clear))
	ci.draw_string(FONT, from, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(color, color.a * clear))
	ci.draw_set_transform(Vector2.ZERO)


static func polygon(sides: int, at: Vector2, radius: float, turn := 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		points.append(at + Vector2.from_angle(turn + TAU * i / sides) * radius)
	return points


## A chunky button: shadow, outline, white rim and a face that's lighter on top.
static func badge(ci: CanvasItem, sides: int, at: Vector2, radius: float, color: Color, down := false, clear := 1.0) -> Vector2:
	var turn := PI / sides
	ci.draw_colored_polygon(polygon(sides, at + Vector2(0, 9), radius + 4, turn), Color(DARK, 0.75 * clear))
	if down:
		at += Vector2(0, 7)
	ci.draw_colored_polygon(polygon(sides, at, radius + 4, turn), Color(DARK, clear))
	ci.draw_colored_polygon(polygon(sides, at, radius, turn), Color(1, 1, 1, clear))
	ci.draw_colored_polygon(polygon(sides, at, radius * 0.92, turn), Color(color.darkened(0.25), clear))
	ci.draw_colored_polygon(polygon(sides, at - Vector2(0, radius * 0.05), radius * 0.86, turn), Color(color.lightened(0.25) if down else color, clear))
	return at


## A see-through white button for touch controls. The faint dark edge keeps it readable on bright tracks.
static func glass(ci: CanvasItem, sides: int, at: Vector2, radius: float, down := false) -> void:
	var turn := PI / sides
	ci.draw_colored_polygon(polygon(sides, at, radius, turn), Color(1, 1, 1, 0.34 if down else 0.09))
	var ring := polygon(sides, at, radius, turn)
	ring.append(ring[0])
	ring.append(ring[1])
	ci.draw_polyline(ring, Color(DARK, 0.28), 10, true)
	ci.draw_polyline(ring, Color(1, 1, 1, 0.95 if down else 0.6), 4, true)


## A slanted plate, for menu rows and labels.
static func plate(ci: CanvasItem, rect: Rect2, color: Color, slant := 14.0) -> void:
	for layer: Array in [[Vector2(0, 6), 4.0, Color(DARK, 0.7)], [Vector2.ZERO, 4.0, DARK], [Vector2.ZERO, 0.0, color]]:
		var r := rect.grow(layer[1])
		r.position += layer[0]
		ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(slant, 0), Vector2(r.end.x + slant, r.position.y), r.end - Vector2(slant, 0) + Vector2(slant * 0.0, 0), Vector2(r.position.x - slant, r.end.y)]), layer[2])
