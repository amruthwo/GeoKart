class_name MiniMap
extends Control
## Round map. Close-up turns with the kart and shows the road ahead, colored by how tight each
## corner is. Tapping it switches to the whole lap.

signal tapped

const RADIUS := 112.0
const AHEAD := 520.0         ## meters of highlighted road
const CLOSE_SCALE := 0.33    ## pixels per meter
const STRIDE := 2
const EASY := Color(0.55, 0.95, 1.0)
const MEDIUM := Color(1.0, 0.82, 0.2)
const TIGHT := Color(1.0, 0.25, 0.3)

var whole := false
var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _track: Track
var _kart: KartSim
var rivals: Array[KartSim] = []
var rival_colors: Array[Color] = []
var _fit := 1.0
var _middle := Vector2.ZERO


func setup(track: Track) -> void:
	_track = track
	var box := Rect2(track.centers[0].x, track.centers[0].z, 0, 0)
	var n := track.size()
	for i in range(0, n, STRIDE):
		var p := Vector2(track.centers[i].x, track.centers[i].z)
		_points.append(p)
		box = box.expand(p)
		_colors.append(color_for(corner_radius(track, i)))
	_middle = box.get_center()
	_fit = (RADIUS - 12.0) * 2.0 / box.size.length()
	size = Vector2.ONE * RADIUS * 2
	mouse_filter = MOUSE_FILTER_IGNORE


## Radius of the road's bend around a sample, in meters.
static func corner_radius(track: Track, i: int) -> float:
	var n := track.size()
	var turn := absf(track.rights[track.step_index(i, -3, n)].signed_angle_to(track.rights[track.step_index(i, 3, n)], Vector3.UP))
	return 6.0 * Track.SPACING / maxf(turn, 0.0001)


static func color_for(radius: float) -> Color:
	return TIGHT if radius < 38.0 else (MEDIUM if radius < 85.0 else EASY)


func follow(kart: KartSim) -> void:
	_kart = kart
	queue_redraw()


func contains(at: Vector2) -> bool:
	return at.distance_to(position + Vector2.ONE * RADIUS) < RADIUS


func _draw() -> void:
	if _kart == null:
		return
	var center := Vector2.ONE * RADIUS
	draw_circle(center + Vector2(0, 5), RADIUS + 5, Color(0.05, 0.03, 0.15, 0.8))
	draw_circle(center, RADIUS, Color(0.12, 0.08, 0.27, 0.9))
	draw_arc(center, RADIUS, 0, TAU, 56, Color.WHITE, 5, true)
	var here := Vector2(_kart.pos.x, _kart.pos.z)
	# Heading up: forward is (-sin, -cos) in the world and (0, -1) on the map.
	var view := Transform2D(0.0, Vector2.ONE * _fit, 0.0, center - _middle * _fit)
	if not whole:
		view = Transform2D(0.0, center + Vector2(0, RADIUS * 0.55)) * Transform2D(_kart.travel, Vector2.ZERO) * Transform2D(0.0, Vector2.ONE * CLOSE_SCALE, 0.0, -here * CLOSE_SCALE)
	var n := _points.size()
	var on_map := PackedVector2Array()
	var visible_points := PackedByteArray()
	for p in _points:
		var q := view * p
		on_map.append(q)
		visible_points.append(1 if q.distance_squared_to(center) < (RADIUS - 7.0) * (RADIUS - 7.0) else 0)
	var wide := 6.0 if not whole else 4.0
	for i in (n - 1 if _track.open else n):
		var j := (i + 1) % n
		if visible_points[i] and visible_points[j]:
			draw_line(on_map[i], on_map[j], Color(0.62, 0.58, 0.75, 0.6), wide)
	var first := _kart.hit.index / STRIDE
	for k in int(AHEAD / (Track.SPACING * STRIDE)):
		if _track.open and first + k >= n - 1:
			break
		var i := (first + k) % n
		var j := (i + 1) % n
		if visible_points[i] and visible_points[j]:
			draw_line(on_map[i], on_map[j], _colors[i], wide)
			draw_circle(on_map[j], wide * 0.5, _colors[i])
	for line: float in ([_track.start, _track.finish] if _track.open else [0.0]):
		var at := clampi(int(line / (Track.SPACING * STRIDE)), 0, n - 1)
		if visible_points[at]:
			draw_circle(on_map[at], 5.0, Color.WHITE)
			draw_circle(on_map[at], 2.5, Color(0.05, 0.03, 0.15))
	for i in rivals.size():
		var dot := view * Vector2(rivals[i].pos.x, rivals[i].pos.z)
		if rivals[i] != _kart and dot.distance_to(center) < RADIUS - 6.0:
			draw_circle(dot, 7.0, Color(0.05, 0.03, 0.15))
			draw_circle(dot, 5.0, rival_colors[i])
	var turn := 0.0 if not whole else -_kart.travel
	draw_set_transform(view * here, turn)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -13), Vector2(10, 10), Vector2(0, 5), Vector2(-10, 10)]), Color(0.05, 0.03, 0.15))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -9), Vector2(7, 7), Vector2(0, 3), Vector2(-7, 7)]), Color(1.0, 0.2, 0.25))
	draw_set_transform(Vector2.ZERO)
