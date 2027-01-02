class_name CustomView
extends SanFranciscoView
## Tracks made on the phone. Everything comes from the track file, dressed for its part of the world.

const UP := Vector3.UP
const LAMP_GAP := 9.0      ## meters from one lamp in a tunnel to the next

const SIMPLER := 100.0    ## from here to the middle of their square, trees have fewer sides but the same outline
const DISTANT := 230.0    ## and from here, hardly any
const SHADOWS := 200.0    ## how far away shadows are drawn
const SHADED := 110.0     ## trees this far past the last visible shadow still cast one: half a square, and a long evening shadow
var _hidden := PackedByteArray()   ## which samples of the race are in a tunnel
var _kit := {}
var _tool: SurfaceTool
var _far := Node3D.new()       ## hills and clouds, which stay as far away as the horizon
var _sky := Node3D.new()
var _birds: Array[Node3D] = []
var _side: SideRoads         ## the streets around the race
var _details: Details
var _prop_paint: ShaderMaterial
var _facade := "parts"        ## "parts" builds walls from Walls. Others have a shader to themselves
var _walls := {}


func build(source: Track) -> void:
	_kit = Region.kit(source.city.get("region", "europe"))
	_kit.merge(Lands.of(source.city).get("kit", {}), true)
	var region: String = source.city.get("region", "europe")
	_facade = _kit.get("facade", "parts")
	if _facade == "facade" and source.city.get("look", "") != "night":
		_facade = "parts"   # casino lights are for the night
	_walls = Walls.of(region)
	bays = _walls["bays"] or _facade == "victorian"
	cornices = _walls["cornices"] or _facade == "victorian"
	bay = {"provence": 2.9, "japan": 2.6, "parts": _walls["bay"]}.get(_facade, 0.0)
	super.build(source)


# --- Drawing with real.gdshader
var _paved: ShaderMaterial


func _dirty() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _street_paint() -> ShaderMaterial:
	if _paved == null:
		_paved = _shader("res://scripts/real.gdshader")
		_paved.shader = Shaders.streets(track.weather == Weather.RAIN)
	return _paved


func _finish(shadows := false) -> void:
	_tool.set_material(_street_paint())
	var node := MeshInstance3D.new()
	node.mesh = _tool.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _face(points: Array, up: Vector3, tone: Color, paint := 0.0, rough := 1.0) -> void:
	# Always seen from the side its light comes from.
	if (points[1] - points[0]).cross(points[2] - points[0]).dot(up) > 0.0:
		points = points.duplicate()
		points.reverse()
	_tool.set_color(tone)
	_tool.set_normal(up)
	_tool.set_uv(Vector2(paint, rough))
	for i in range(1, points.size() - 1):
		for p: Vector3 in [points[0], points[i], points[i + 1]]:
			_tool.add_vertex(p)


func _building_material() -> ShaderMaterial:
	if _facade == "victorian":
		return super._building_material()
	var m := ShaderMaterial.new()
	m.shader = Walls.shader(_walls) if _facade == "parts" else load("res://scripts/%s.gdshader" % _facade)
	m.set_shader_parameter("night", 1.0 if _dark() else 0.0)
	return m


func _build_extras() -> void:
	super._build_extras()
	_build_streets()
	_details = Details.make(track, _kit, _side)
	_build_props()
	_build_details()
	_build_spans()
	_build_horizon()
	_build_birds()


func _dark() -> bool:
	return track.city.get("look", "") == "night"


func _process(dt: float) -> void:
	super._process(dt)
	var camera := get_viewport().get_camera_3d()
	if camera:
		_far.position = Vector3(camera.global_position.x, 0, camera.global_position.z)
	_sky.rotation.y += dt * 0.004
	for i in _birds.size():
		_birds[i].rotation.y += dt * (0.22 + 0.05 * i)


## Height of the drawn ground.
func _ground_at(x: float, z: float) -> float:
	var g: Dictionary = track.city["ground"]
	var cols := int(g["cols"])
	var h: Array = g["h"]
	var c := clampi(roundi((x - g["x"]) / g["cell"]), 0, cols - 1)
	var r := clampi(roundi((z - g["z"]) / g["cell"]), 0, h.size() / cols - 1)
	return h[r * cols + c]


## Whether something standing here would reach into one of the race's tunnels.
func _in_tunnel(at: Vector3) -> bool:
	if _hidden.is_empty():
		_hidden = Ground.in_tunnel(track)
	var flat := Vector2(at.x, at.z)
	var room := track.half_width + track.verge + 2.0
	for i in track._in_square(flat):
		var c := track.centers[i]
		if _hidden[i] and at.y > c.y - 8.0 and at.y < c.y + Ground.TALL and Vector2(c.x, c.z).distance_squared_to(flat) < room * room:
			return true
	return false


## Whether the racing road passes through here at about this height.
func _on_track(at: Vector2, reach: float, low := -INF, high := INF) -> bool:
	return track.passes(at, reach, low, high)


# --- Buildings
func _add_building(st: Surfaces, b: Dictionary) -> void:
	st.home = 1000.0 if _facade == "parts" and b.has("q") else 0.0
	super._add_building(st, b)
	var points := PackedVector2Array()
	for i in range(0, b["p"].size(), 2):
		points.append(Vector2(b["p"][i], b["p"][i + 1]))
	var tall: float = b["h"]
	var top: float = b["y"] + tall
	# The snuggest box along the longest wall.
	var along := Vector2.RIGHT
	var longest := 0.0
	for i in points.size():
		var d := points[(i + 1) % points.size()] - points[i]
		if d.length() > longest:
			longest = d.length()
			along = d.normalized()
	var across := Vector2(-along.y, along.x)
	var low := Vector2(INF, INF)
	var high := -low
	var area := 0.0
	for i in points.size():
		var p := Vector2(points[i].dot(along), points[i].dot(across))
		low = low.min(p)
		high = high.max(p)
		area += points[i].cross(points[(i + 1) % points.size()]) / 2.0
	var size := high - low
	var dark := 0.4 if _dark() else 1.0
	var boxy := absf(area) > size.x * size.y * 0.8
	var style: String = _kit["roof"]
	if _facade == "japan" and _japan_kind(b) > 1 or b.has("w"):
		style = "flat"
	elif b.has("r") and style == "flat":
		style = "gable"
	var pitch: float = _kit.get("pitch", 0.42 if style == "gable" else 0.28)
	if boxy and style != "flat" and tall - float(b["b"]) < 21.0 and maxf(size.x, size.y) < 34.0:
		var tone: Color = _kit["tiles"]
		tone = tone.lerp(Color(tone.g, tone.g, tone.b), float(b["s"]) * 0.25) * (0.85 + 0.3 * fmod(b["s"] * 13.0, 1.0)) * dark
		var over := 1.0 if style == "eaves" else 0.5
		var rise := minf(minf(size.x, size.y) * pitch, 4.5)
		var ends := Color(0.86, 0.8, 0.7) * tone.v
		if _facade != "victorian":
			ends = Color(b["t"][0], b["t"][1], b["t"][2]) * dark
		st.mark = 4.0
		if _fits(points, along, across, low, high):
			_roof(st, along, across, low - Vector2.ONE * over, high + Vector2.ONE * over, top - 0.1, rise, style != "gable", tone, ends)
		else:
			_cut_roof(st, points, along, across, low - Vector2.ONE * over, high + Vector2.ONE * over, over, top - 0.1, rise, style != "gable", tone, ends)
		st.mark = 2.0
	elif boxy and minf(size.x, size.y) > 7.0:
		# Flat roofs get a stair house, and in the city a water tank.
		var c := (low + high) / 2.0 + size * 0.18
		_block(st, along, across, c, Vector2(3.0, 2.6), top, 2.3, Color(0.75, 0.72, 0.68) * dark)
		_block(st, along, across, c - size * 0.36, Vector2(1.7, 1.7), top, 1.5, (_kit["tiles"] as Color).lerp(Color(0.7, 0.75, 0.8), 0.5) * dark)
	if b.has("n"):
		match _facade:
			"provence":
				_dress_provence(st, points, signf(area), b, dark)
			"japan":
				_dress_japan(st, points, signf(area), b, dark)
			"parts":
				_dress_parts(st, points, signf(area), b, dark)
			_:
				if _kit["balcony"]:
					_balconies(st, points, signf(area), b, dark)
				_dress_front(st, points, signf(area), b, dark)
	var roofs: Array = _kit.get("roofs", [])
	if not roofs.is_empty() and boxy and minf(size.x, size.y) > 6.0 and fmod(float(b["s"]) * 7.0, 1.0) < 0.7:
		var tiled := style != "flat" and tall - float(b["b"]) < 21.0 and maxf(size.x, size.y) < 34.0
		var spot := (low + high) / 2.0 + (Vector2.ZERO if tiled else Vector2(-size.x * 0.22, size.y * 0.2))
		var p := along * spot.x + across * spot.y
		var kind: String = roofs[int(float(b["s"]) * 991.0) % roofs.size()]
		if not tiled or kind in ["solar", "dish"]:
			var up := minf(minf(size.x, size.y) * pitch, 4.5) - 0.4 if tiled else 0.0
			if not st.roof_spots.has(kind):
				st.roof_spots[kind] = [] as Array[Transform3D]
			st.roof_spots[kind].append(Transform3D(Basis(Vector3.UP, atan2(along.x, along.y)), Vector3(p.x, top + up, p.y)))


func _tri(st: Surfaces, a: Vector3, b: Vector3, c: Vector3, up: Vector3, tone: Color, uv_a := Vector2.ZERO, uv_b := Vector2.ZERO, uv_c := Vector2.ZERO) -> void:
	st.set_color(Color(tone.r, tone.g, tone.b, 0.5))
	st.set_normal(up)
	st.set_uv2(Vector2(10, st.mark))
	st.tri(a, b, c, uv_a, uv_b, uv_c)


func _quad(st: Surfaces, a: Vector3, b: Vector3, c: Vector3, d: Vector3, up: Vector3, tone: Color) -> void:
	var wide := a.distance_to(b)
	# Measured square to the bottom edge, so tiles run straight up slanted roofs too.
	var x := (b - a) / maxf(wide, 0.001)
	var uv_c := Vector2((c - a).dot(x), ((c - a) - x * (c - a).dot(x)).length())
	var uv_d := Vector2((d - a).dot(x), ((d - a) - x * (d - a).dot(x)).length())
	st.set_color(Color(tone.r, tone.g, tone.b, 0.5))
	st.set_normal(up)
	st.set_uv2(Vector2(10, st.mark))
	st.quad(a, b, c, d, Vector2.ZERO, Vector2(wide, 0), uv_c, uv_d)


func _roof(st: Surfaces, u: Vector2, v: Vector2, low: Vector2, high: Vector2, y: float, rise: float, hip: bool, tone: Color, ends: Color) -> void:
	if high.x - low.x < high.y - low.y:
		# Run the ridge along the longer side.
		var t := u
		u = v
		v = -t
		var l := Vector2(low.y, -high.x)
		high = Vector2(high.y, -low.x)
		low = l
	var at := func(a: float, b: float, h: float) -> Vector3:
		var p := u * a + v * b
		return Vector3(p.x, y + h, p.y)
	var mid := (low.y + high.y) / 2.0
	var half := (high.y - low.y) / 2.0
	var inset := minf(half, (high.x - low.x) * 0.45) if hip else 0.0
	var r0: Vector3 = at.call(low.x + inset, mid, rise)
	var r1: Vector3 = at.call(high.x - inset, mid, rise)
	var c0: Vector3 = at.call(low.x, low.y, 0.0)
	var c1: Vector3 = at.call(high.x, low.y, 0.0)
	var c2: Vector3 = at.call(high.x, high.y, 0.0)
	var c3: Vector3 = at.call(low.x, high.y, 0.0)
	var lean := Vector3(v.x, 0, v.y) * (rise / half)
	var side := Vector3(u.x, 0, u.y)
	_quad(st, c0, c1, r1, r0, (Vector3.UP - lean).normalized(), tone)
	_quad(st, c2, c3, r0, r1, (Vector3.UP + lean).normalized(), tone)
	var wide := high.y - low.y
	var tip := Vector2(wide / 2.0, Vector2(inset, rise).length())
	if not hip:
		st.mark = 2.0
	_tri(st, c1, c2, r1, (Vector3.UP * 0.6 + side).normalized(), tone if hip else ends, Vector2.ZERO, Vector2(wide, 0), tip)
	_tri(st, c3, c0, r0, (Vector3.UP * 0.6 - side).normalized(), tone if hip else ends, Vector2.ZERO, Vector2(wide, 0), tip)


## Whether a building fills its box right into the corners.
static func _fits(points: PackedVector2Array, u: Vector2, v: Vector2, low: Vector2, high: Vector2) -> bool:
	for corner: Vector2 in [low, Vector2(high.x, low.y), high, Vector2(low.x, high.y)]:
		var at := u * corner.x + v * corner.y
		var gap := INF
		for i in points.size():
			gap = minf(gap, Geometry2D.get_closest_point_to_segment(at, points[i], points[(i + 1) % points.size()]).distance_to(at))
		if gap > 0.5:
			return false
	return true


## The same roof cut to the shape of the building, with the walls carried up to meet it.
func _cut_roof(st: Surfaces, points: PackedVector2Array, u: Vector2, v: Vector2, low: Vector2, high: Vector2, over: float, y: float, rise: float, hip: bool, tone: Color, ends: Color) -> void:
	if high.x - low.x < high.y - low.y:
		var t := u
		u = v
		v = -t
		var l := Vector2(low.y, -high.x)
		high = Vector2(high.y, -low.x)
		low = l
	var flat := PackedVector2Array()
	for p in points:
		flat.append(Vector2(p.dot(u), p.dot(v)))
	if Geometry2D.is_polygon_clockwise(flat):
		flat.reverse()
	var edge := PackedVector2Array()
	for part in Geometry2D.offset_polygon(flat, over, Geometry2D.JOIN_MITER):
		if part.size() > edge.size():
			edge = part
	var mid := (low.y + high.y) / 2.0
	var half := (high.y - low.y) / 2.0
	var inset := minf(half, (high.x - low.x) * 0.45) if hip else 0.0
	var r0 := Vector2(low.x + inset, mid)
	var r1 := Vector2(high.x - inset, mid)
	# Each side of the roof: its outline, a point on its low edge, the way it climbs, and how far.
	var sides: Array[Array] = [
		[PackedVector2Array([low, Vector2(high.x, low.y), r1, r0]), low, Vector2.DOWN, half],
		[PackedVector2Array([high, Vector2(low.x, high.y), r0, r1]), high, Vector2.UP, half]]
	if hip:
		sides.append([PackedVector2Array([Vector2(high.x, low.y), high, r1]), high, Vector2.LEFT, inset])
		sides.append([PackedVector2Array([Vector2(low.x, high.y), low, r0]), low, Vector2.RIGHT, inset])
	for side in sides:
		var climb: Vector2 = side[2]
		var run: float = side[3]
		var foot: Vector2 = side[1]
		var up := Vector3(-climb.x * u.x - climb.y * v.x, run / rise, -climb.x * u.y - climb.y * v.y).normalized()
		var slope := Vector2(run, rise).length() / run
		var place := func(p: Vector2) -> Vector3:
			var at := u * p.x + v * p.y
			return Vector3(at.x, y + clampf((p - foot).dot(climb) / run, 0.0, 1.0) * rise, at.y)
		for piece in Geometry2D.intersect_polygons(side[0], edge):
			var uv := func(p: Vector2) -> Vector2:
				return Vector2(absf((p - foot).dot(Vector2(climb.y, climb.x))), (p - foot).dot(climb) * slope)
			st.mark = 4.0
			var order := Geometry2D.triangulate_polygon(piece)
			for i in range(0, order.size(), 3):
				var a := piece[order[i]]
				var b := piece[order[i + 1]]
				var c := piece[order[i + 2]]
				_tri(st, place.call(a), place.call(b), place.call(c), up, tone, uv.call(a), uv.call(b), uv.call(c))
			st.mark = 2.0
			for i in piece.size():
				var a := piece[i]
				var b := piece[(i + 1) % piece.size()]
				if a.distance_to(b) < 0.05 or not _on_edge((a + b) / 2.0, edge):
					continue
				var top_a: Vector3 = place.call(a)
				var top_b: Vector3 = place.call(b)
				if maxf(top_a.y, top_b.y) < y + 0.05:
					continue
				var out := (b - a).normalized()
				out = Vector2(out.y, -out.x) * (-1.0 if Geometry2D.is_polygon_clockwise(piece) else 1.0)
				if Geometry2D.is_point_in_polygon((a + b) / 2.0 + out * 0.1, edge):
					out = -out
				var way := u * out.x + v * out.y
				_quad(st, Vector3(top_a.x, y, top_a.z), Vector3(top_b.x, y, top_b.z), top_b, top_a, Vector3(way.x, 0, way.y), ends)


static func _on_edge(at: Vector2, edge: PackedVector2Array) -> bool:
	for i in edge.size():
		if Geometry2D.get_closest_point_to_segment(at, edge[i], edge[(i + 1) % edge.size()]).distance_to(at) < 0.02:
			return true
	return false


func _block(st: Surfaces, u: Vector2, v: Vector2, c: Vector2, size: Vector2, y: float, tall: float, tone: Color) -> void:
	var p := PackedVector3Array()
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var q := u * (c.x + k.x * size.x / 2.0) + v * (c.y + k.y * size.y / 2.0)
		p.append(Vector3(q.x, y, q.y))
	var up := Vector3.UP * tall
	for k in 4:
		var a := p[k]
		var b := p[(k + 1) % 4]
		_quad(st, a, b, b + up, a + up, (b - a).normalized().cross(Vector3.UP), tone)
	_quad(st, p[0] + up, p[1] + up, p[2] + up, p[3] + up, Vector3.UP, tone)


## A balcony on every floor above the shops, on walls that face the road.
func _balconies(st: Surfaces, points: PackedVector2Array, way: float, b: Dictionary, dark: float) -> void:
	var tone := Color(b["t"][0], b["t"][1], b["t"][2]).lightened(0.35) * dark
	var middle := Vector2.ZERO
	for p in points:
		middle += p
	middle /= points.size()
	var road := track.closest(middle)
	for i in points.size():
		var a := points[i]
		var c := points[(i + 1) % points.size()]
		var run := a.distance_to(c)
		var dir := (c - a) / maxf(run, 0.001)
		var out := Vector2(dir.y, -dir.x) * way
		if run < 6.0 or (road - (a + c) / 2.0).normalized().dot(out) < 0.6:
			continue
		var o := Vector3(out.x, 0, out.y) * 1.15
		var y: float = b["b"] + 2.85
		while y < float(b["h"]) - 2.4:
			for k in int(run / 5.2):
				var m := a.lerp(c, (k + 0.5) / int(run / 5.2))
				var l := Vector3(m.x - dir.x * 1.5, b["y"] + y, m.y - dir.y * 1.5)
				var r := Vector3(m.x + dir.x * 1.5, b["y"] + y, m.y + dir.y * 1.5)
				var rail := Vector3.UP * 0.85
				_quad(st, l, r, r + o, l + o, Vector3.UP, tone)
				_quad(st, l + o, r + o, r + o + rail, l + o + rail, o.normalized(), tone)
				_quad(st, l, l + o, l + o + rail, l + rail, Vector3(-dir.x, 0, -dir.y), tone)
				_quad(st, r, r + o, r + o + rail, r + rail, Vector3(dir.x, 0, dir.y), tone)
			y += 2.8


## Walls that face the road, each with a way to place things on it: [meters long, windows across, meters per
## window, outward, along, a function from (along, up, out) to a point, the wall's lower corner].
func _fronts(points: PackedVector2Array, way: float, b: Dictionary) -> Array[Array]:
	var middle := Vector2.ZERO
	for p in points:
		middle += p
	middle /= points.size()
	var road := track.closest(middle)
	var ground: float = float(b["y"]) + float(b["b"])
	var found: Array[Array] = []
	for i in points.size():
		var a := points[i]
		var c := points[(i + 1) % points.size()]
		var run := a.distance_to(c)
		var dir := (c - a) / maxf(run, 0.001)
		var out := Vector2(dir.y, -dir.x) * way
		if run < 3.5 or (road - (a + c) / 2.0).normalized().dot(out) < 0.5:
			continue
		var o := Vector3(out.x, 0, out.y)
		var d := Vector3(dir.x, 0, dir.y)
		var count := roundi(run / bay)
		found.append([run, count, run / count, o, d, func(along: float, up: float, far: float) -> Vector3:
			return Vector3(a.x, ground + up, a.y) + d * along + o * far, Vector3(a.x, ground, a.y)])
	return found


## The front, top, bottom and sides of a box standing out from a wall.
func _ledge(st: Surfaces, wall: Array, x: float, wide: float, y: float, tall: float, from: float, to: float, tone: Color) -> void:
	var o: Vector3 = wall[3]
	var d: Vector3 = wall[4]
	# There are tens of thousands of these in a city, so the corners are worked out right here.
	var left: Vector3 = wall[6] + d * x
	var right := left + d * wide
	var low := Vector3(0, y, 0)
	var high := Vector3(0, y + tall, 0)
	var back := o * from
	var front := o * to
	var deep := to - from
	var flat := Vector2(wide, 0)
	var side := Vector2(deep, 0)
	st.set_uv2(Vector2(10, st.mark))
	st.set_color(Color(tone.r, tone.g, tone.b, 0.5))
	st.set_normal(o)
	st.quad(left + low + front, right + low + front, right + high + front, left + high + front, Vector2.ZERO, flat, Vector2(wide, tall), Vector2(0, tall))
	st.set_normal(Vector3.UP)
	st.quad(left + high + back, right + high + back, right + high + front, left + high + front, Vector2.ZERO, flat, Vector2(wide, deep), Vector2(0, deep))
	var under := tone.darkened(0.25)
	st.set_color(Color(under.r, under.g, under.b, 0.5))
	st.set_normal(Vector3.DOWN)
	st.quad(left + low + back, right + low + back, right + low + front, left + low + front, Vector2.ZERO, flat, Vector2(wide, deep), Vector2(0, deep))
	var shade := tone.darkened(0.12)
	st.set_color(Color(shade.r, shade.g, shade.b, 0.5))
	st.set_normal(-d)
	st.quad(left + low + back, left + low + front, left + high + front, left + high + back, Vector2.ZERO, side, Vector2(deep, tall), Vector2(0, tall))
	st.set_normal(d)
	st.quad(right + low + back, right + low + front, right + high + front, right + high + back, Vector2.ZERO, side, Vector2(deep, tall), Vector2(0, tall))


## Iron balconies on a few windows, flower boxes, and plain canvas awnings.
func _dress_provence(st: Surfaces, points: PackedVector2Array, way: float, b: Dictionary, dark: float) -> void:
	var seed := int(float(b["s"]) * 997.0)
	var tall := float(b["h"]) - float(b["b"])
	var canvas: Color = ([Color(0.93, 0.88, 0.76), Color(0.62, 0.24, 0.22), Color(0.86, 0.68, 0.36), Color(0.36, 0.48, 0.42)][seed % 4] as Color) * dark
	var iron := Color(0.2, 0.2, 0.22) * dark
	for wall in _fronts(points, way, b):
		var each: float = wall[2]
		var at: Callable = wall[5]
		var o: Vector3 = wall[3]
		for k: int in wall[1]:
			var mid := (k + 0.5) * each
			var roll := (seed + k * 5) % 7
			if roll < 2 and tall > 5.0:
				_quad(st, at.call(mid - 1.3, 2.72, 0.03), at.call(mid + 1.3, 2.72, 0.03), at.call(mid + 1.3, 2.25, 1.25), at.call(mid - 1.3, 2.25, 1.25), (Vector3.UP + o * 0.4).normalized(), canvas)
				_quad(st, at.call(mid - 1.3, 2.25, 1.25), at.call(mid + 1.3, 2.25, 1.25), at.call(mid + 1.3, 2.05, 1.25), at.call(mid - 1.3, 2.05, 1.25), o, canvas.darkened(0.12))
			for level in range(1, int(tall / 2.8)):
				var y := level * 2.8
				var luck := (seed + k * 7 + level * 11) % 9
				if luck == 0 and level < 3:
					_ledge(st, wall, mid - 0.85, 1.7, y + 0.3, 0.1, 0.0, 0.6, Color(0.8, 0.73, 0.62) * dark)
					_ledge(st, wall, mid - 0.85, 1.7, y + 1.2, 0.06, 0.54, 0.6, iron)
					for j in 9:
						var x := mid - 0.83 + j * 0.2
						_quad(st, at.call(x, y + 0.4, 0.58), at.call(x + 0.05, y + 0.4, 0.58), at.call(x + 0.05, y + 1.2, 0.58), at.call(x, y + 1.2, 0.58), o, iron)
				elif luck < 4:
					_ledge(st, wall, mid - 0.45, 0.9, y + 0.38, 0.2, 0.0, 0.26, Color(0.66, 0.38, 0.26) * dark)
					for j in 4:
						var bloom: Color = [Color(0.86, 0.2, 0.26), Color(0.32, 0.5, 0.24), Color(0.93, 0.45, 0.62)][(j + luck) % 3]
						_ledge(st, wall, mid - 0.44 + j * 0.22, 0.21, y + 0.56, 0.16 + 0.07 * (j % 2), 0.02, 0.24, bloom * dark)


## 0 wooden townhouse, 1 modern house, 2 apartments, 3 tiled shops, 4 offices. japan.gdshader picks the same
## way, from a seed that has been rounded to fit in a vertex color.
func _japan_kind(b: Dictionary) -> int:
	var seed := floorf(float(b["s"]) * 255.0) / 255.0
	if float(b["h"]) - float(b["b"]) < 9.6:
		return 0 if seed < 0.5 else 1
	return 2 if seed < 0.45 else (3 if seed < 0.8 else 4)


## Tiled eaves and door curtains on wooden houses, long balconies on apartments, air conditioners on
## everything, and upright signs over the shops.
func _dress_japan(st: Surfaces, points: PackedVector2Array, way: float, b: Dictionary, dark: float) -> void:
	var seed := int(float(b["s"]) * 997.0)
	var kind := _japan_kind(b)
	var tall := float(b["h"]) - float(b["b"])
	var paint := Color(b["t"][0], b["t"][1], b["t"][2])
	var grey := paint.lerp(Color(paint.v, paint.v, paint.v), 0.5)
	var white := Color(0.9, 0.91, 0.9) * dark
	var bright: Array[Color] = [Color(0.8, 0.16, 0.14), Color(0.14, 0.32, 0.62), Color(0.96, 0.94, 0.9), Color(0.93, 0.7, 0.14), Color(0.12, 0.46, 0.36)]
	for wall in _fronts(points, way, b):
		var run: float = wall[0]
		var each: float = wall[2]
		var o: Vector3 = wall[3]
		var at: Callable = wall[5]
		if kind == 0:
			# A narrow tiled roof between the floors.
			var tiles := (_kit["tiles"] as Color) * dark
			st.mark = 4.0
			_quad(st, at.call(-0.2, 2.55, 1.05), at.call(run + 0.2, 2.55, 1.05), at.call(run + 0.2, 3.05, 0.0), at.call(-0.2, 3.05, 0.0), (Vector3.UP + o * 0.45).normalized(), tiles)
			st.mark = 2.0
			_quad(st, at.call(-0.2, 2.42, 1.05), at.call(run + 0.2, 2.42, 1.05), at.call(run + 0.2, 2.55, 1.05), at.call(-0.2, 2.55, 1.05), o, tiles.darkened(0.3))
			# A split curtain over one door.
			var cloth: Color = ([Color(0.16, 0.22, 0.42), Color(0.62, 0.16, 0.14), Color(0.2, 0.34, 0.28)][seed % 3] as Color) * dark
			var from := (seed % int(wall[1]) + 0.5) * each - 1.0
			for j in 4:
				_ledge(st, wall, from + j * 0.51, 0.47, 1.5, 0.75, 0.1, 0.16, cloth)
				_ledge(st, wall, from + j * 0.51 + 0.12, 0.23, 1.76, 0.23, 0.16, 0.18, Color(0.94, 0.92, 0.86) * dark)
		for level in range(1, int(tall / 2.8 + 0.05)):
			var y := level * 2.8
			if kind == 2:
				var front := grey.lightened(0.45) * dark if seed % 2 else grey.darkened(0.12) * dark
				_ledge(st, wall, 0.15, run - 0.3, y - 0.12, 0.16, 0.0, 1.2, white)
				_ledge(st, wall, 0.15, run - 0.3, y + 0.12, 0.92, 1.1, 1.2, front)
				_ledge(st, wall, 0.15, run - 0.3, y + 1.08, 0.06, 1.08, 1.22, Color(0.66, 0.69, 0.72) * dark)
				for k in int(wall[1]) + 1:
					var x := clampf(k * each, 0.2, run - 0.2)
					if k % 2 == 0 or k == wall[1]:
						_quad(st, at.call(x, y, 0.0), at.call(x, y, 1.1), at.call(x, y + 2.6, 1.1), at.call(x, y + 2.6, 0.0), wall[4], white.darkened(0.06))
			for k: int in wall[1]:
				var mid := (k + 0.5) * each
				var luck := (seed + k * 7 + level * 5) % 8
				if kind == 2 and luck < 2:
					# Bedding airing over the rail.
					var quilt: Color = ([Color(0.96, 0.95, 0.93), Color(0.66, 0.78, 0.88), Color(0.95, 0.76, 0.76)][(seed + k + level) % 3] as Color) * dark
					_ledge(st, wall, mid - 0.6, 1.1, y + 0.36, 0.83, 1.06, 1.27, quilt)
				elif kind in [1, 3] and luck < 3:
					_ledge(st, wall, mid + 0.32, 0.82, y + 0.12, 0.56, 0.04, 0.38, white)
					_ledge(st, wall, mid + 0.4, 0.44, y + 0.19, 0.42, 0.38, 0.39, Color(0.42, 0.45, 0.48) * dark)
		if kind < 3:
			continue
		st.mark = 3.0
		# One long board above the shops, and upright signs at one end.
		var board: Color = bright[seed % 5]
		_ledge(st, wall, 0.2, run - 0.4, 2.42, 0.62, 0.0, 0.2, board * maxf(dark, 0.8))
		var ink: Color = Color(0.2, 0.22, 0.3) if seed % 5 == 2 or seed % 5 == 3 else Color(0.97, 0.96, 0.92)
		for j in mini(int(run / 0.8) - 1, 7):
			_glyph(st, wall, 0.7 + j * 0.62, 2.53, 0.4, 0.21, seed + j * 3, ink)
		_upright(st, wall, 0.35 if seed % 2 else run - 0.6, mini(int((tall - 3.6) / 1.5), 5), seed, bright, dark)
		st.mark = 2.0


## Signs stacked up at right angles to the wall, with the writing on the sides where drivers can see it.
func _upright(st: Surfaces, wall: Array, x: float, signs: int, seed: int, bright: Array[Color], dark: float) -> void:
	var at: Callable = wall[5]
	for j in signs:
		var tone: Color = bright[(seed + j * 2 + 1) % bright.size()]
		var ink := Color(0.2, 0.22, 0.3) if tone.get_luminance() > 0.6 else Color(0.97, 0.96, 0.92)
		var low := 3.4 + j * 1.5
		_ledge(st, wall, x, 0.2, low, 1.4, 0.1, 1.0, tone * maxf(dark, 0.85))
		for s: float in [-0.01, 0.21]:
			for n in 2:
				var side: Vector3 = wall[4] * signf(s)
				var y := low + 0.16 + n * 0.58
				for stroke: Array in [[0.32, 0.78, 0.0, 0.09], [0.32, 0.78, 0.2, 0.29], [0.5, 0.6, 0.0, 0.44]]:
					_quad(st, at.call(x + s, y + stroke[2], stroke[0]), at.call(x + s, y + stroke[2], stroke[1]), at.call(x + s, y + stroke[3], stroke[1]), at.call(x + s, y + stroke[3], stroke[0]), side, ink)


## A steady roll of the dice for one spot on one building.
static func _luck(seed: int, spot: int) -> float:
	return (hash(seed * 7919 + spot * 104729) & 0xffff) / 65536.0


## A railing: a top rail with bars under it.
func _rail(st: Surfaces, wall: Array, x: float, wide: float, y: float, far: float, tone: Color, gap := 0.24) -> void:
	_ledge(st, wall, x, wide, y + 0.85, 0.06, far - 0.06, far, tone)
	var bars := maxi(int(wide / gap), 2)
	var d: Vector3 = wall[4]
	var foot: Vector3 = wall[6] + wall[3] * (far - 0.03) + Vector3(0, y, 0)
	var thick := d * 0.05
	var up := Vector3(0, 0.85, 0)
	st.set_color(Color(tone.r, tone.g, tone.b, 0.5))
	st.set_normal(wall[3])
	st.set_uv2(Vector2(10, st.mark))
	for j in bars + 1:
		var a := foot + d * (x + (wide - 0.05) * j / bars)
		st.quad(a, a + thick, a + thick + up, a + up, Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.85), Vector2(0, 0.85))


## Everything that sticks out of a wall, as listed for this region in Walls.PARTS.
func _dress_parts(st: Surfaces, points: PackedVector2Array, way: float, b: Dictionary, dark: float) -> void:
	var w := _walls
	var seed := int(float(b["s"]) * 9973.0)
	var tall := float(b["h"]) - float(b["b"])
	var levels := mini(int(tall / 2.8 + 0.05), 9)
	var tone := Color(b["t"][0], b["t"][1], b["t"][2]) * dark
	var trim: Color = w["trim"] * dark
	var paint: Color = (w["paint"] as Array)[seed % 4]
	var wood: Color = w["box_color"] * dark
	var iron := Color(0.17, 0.18, 0.2) * dark
	var bright: Array[Color] = [Color(0.8, 0.18, 0.15), Color(0.14, 0.34, 0.6), Color(0.95, 0.93, 0.86), Color(0.92, 0.68, 0.16), Color(0.14, 0.46, 0.36)]
	var kind: String = w["balcony"]
	var whole := kind in ["wood", "lace"]   # these run along the whole front
	var railed: bool = whole and _luck(seed, 1) < w["balconies"]
	var porch: bool = _luck(seed, 2) < w["porches"] and not (railed and kind == "lace")
	var gable: bool = tall < 19.0 and _luck(seed, 3) < w["gables"]
	var escape: bool = tall > 8.0 and _luck(seed, 4) < w["escapes"]
	var upright: bool = tall > 6.0 and _luck(seed, 5) < w["upright"]
	# Homes have front doors and porches instead of shops.
	var home := b.has("q")
	if home:
		porch = porch or (w["porches"] > 0.0 and _luck(seed, 2) < 0.5)
		upright = false
	var beams: bool = _luck(seed, 6) < w["beams"]
	var front: bool = tall < 10.0 and _luck(seed, 7) < w["ends"]
	for wall in _fronts(points, way, b):
		var run: float = wall[0]
		var count: int = wall[1]
		var each: float = wall[2]
		var o: Vector3 = wall[3]
		var at: Callable = wall[5]
		if gable and run > 4.0 and run < 16.0:
			_gable(st, wall, b, tall, trim, w["curved"])
			gable = false
		elif front:
			_rise(st, wall, b, 0.0, run, tall - 0.1, 1.3)
			_ledge(st, wall, -0.1, run + 0.2, tall + 1.2, 0.18, 0.0, 0.3, trim)
		if beams:
			for k in int(run / 0.95):
				_ledge(st, wall, 0.35 + k * 0.95, 0.17, tall - 0.62, 0.17, 0.0, 0.42, Color(0.4, 0.27, 0.18) * dark)
		if porch:
			var roof: Color = (_kit["tiles"] as Color) * dark
			st.mark = 4.0
			_quad(st, at.call(-0.1, 2.5, 1.7), at.call(run + 0.1, 2.5, 1.7), at.call(run + 0.1, 2.95, 0.0), at.call(-0.1, 2.95, 0.0), (Vector3.UP + o * 0.25).normalized(), roof)
			st.mark = 2.0
			_ledge(st, wall, -0.1, run + 0.2, 2.36, 0.15, 1.6, 1.7, trim)
			for k in count + 1:
				_ledge(st, wall, clampf(k * each, 0.0, run - 0.14), 0.14, 0.0, 2.4, 1.52, 1.66, trim)
		if railed:
			var deep := 1.0 if kind == "wood" else 1.5
			var iron_or_wood := wood if kind == "wood" else (iron if _luck(seed, 8) < 0.6 else trim)
			for level in range(1, mini(levels, 5)):
				var y := level * 2.8
				_ledge(st, wall, 0.0, run, y - 0.12, 0.14, 0.0, deep, wood if kind == "wood" else trim * 0.9)
				_rail(st, wall, 0.0, run, y + 0.02, deep, iron_or_wood, 0.3 if kind == "wood" else 0.36)
				if kind == "lace":
					# Ironwork hangs from the edge above.
					_ledge(st, wall, 0.0, run, y - 0.36, 0.05, deep - 0.05, deep, iron_or_wood)
					for k in int(run / 0.45):
						var x := 0.1 + k * 0.45
						_quad(st, at.call(x, y - 0.12, deep - 0.02), at.call(x + 0.3, y - 0.12, deep - 0.02), at.call(x + 0.15, y - 0.4, deep - 0.02), at.call(x + 0.15, y - 0.4, deep - 0.02), o, iron_or_wood)
				if kind == "lace" or level > 1:
					var from := 0.0 if kind == "lace" and level == 1 else y - 2.8
					for k in range(0, count + 1, 2 if kind == "lace" else 1):
						_ledge(st, wall, clampf(k * each, 0.0, run - 0.09), 0.09, from, y - from, deep - 0.1, deep - 0.01, iron_or_wood)
		if escape:
			escape = false
			var mid := (count / 2 + 0.5) * each
			var rust := Color(0.24, 0.2, 0.2) * dark
			for level in range(1, levels):
				var y := level * 2.8 + 0.3
				_ledge(st, wall, mid - 1.5, 3.0, y - 0.07, 0.07, 0.0, 1.0, rust)
				_rail(st, wall, mid - 1.5, 3.0, y, 1.0, rust, 0.3)
				if level < levels - 1:
					var turn := 1.0 if level % 2 else -1.0
					for s: float in [0.45, 0.85]:
						_quad(st, at.call(mid - turn * 0.9, y, s), at.call(mid - turn * 0.72, y, s), at.call(mid + turn * 0.9, y + 2.8, s), at.call(mid + turn * 0.72, y + 2.8, s), o, rust)
		if upright:
			_upright(st, wall, 0.35 if seed % 2 else run - 0.6, clampi(int((tall - 3.6) / 1.5), 1, 4), seed, bright, dark)
			upright = false
		for k in count:
			var mid := (k + 0.5) * each
			var spot := k * 13 + int(run * 10.0)
			if home:
				pass
			elif not porch and _luck(seed, spot + 20) < w["awnings"] and _headroom(at.call(mid - 1.15, 1.98, 1.2), at.call(mid + 1.15, 1.98, 1.2)):
				var canvas: Color = ([paint, Color(0.93, 0.88, 0.76), bright[seed % 5]][(seed + k) % 3] as Color) * dark
				var stripes := 5 if (seed + k) % 2 else 1
				for j in stripes:
					var cloth := canvas if j % 2 == 0 else Color(0.95, 0.93, 0.88) * dark
					var x := mid - 1.15 + 2.3 * j / stripes
					var to := x + 2.3 / stripes
					_quad(st, at.call(x, 2.72, 0.03), at.call(to, 2.72, 0.03), at.call(to, 2.2, 1.2), at.call(x, 2.2, 1.2), (Vector3.UP + o * 0.4).normalized(), cloth)
					_quad(st, at.call(x, 2.2, 1.2), at.call(to, 2.2, 1.2), at.call(to, 1.98, 1.2), at.call(x, 1.98, 1.2), o, cloth.darkened(0.1))
			elif _luck(seed, spot + 21) < w["boards"] and _headroom(at.call(mid - 1.15, 2.36, 0.2), at.call(mid + 1.15, 2.36, 0.2)):
				var board: Color = bright[(seed + k * 3) % 5].lerp(paint, 0.35)
				var ink := Color(0.2, 0.2, 0.26) if board.get_luminance() > 0.55 else Color(0.97, 0.95, 0.88)
				st.mark = 3.0
				_ledge(st, wall, mid - 1.15, 2.3, 2.36, 0.46, 0.0, 0.16, board * maxf(dark, 0.7))
				for j in 5:
					var wide := 0.18 + 0.16 * _luck(seed, spot + j + 30)
					_quad(st, at.call(mid - 0.95 + j * 0.39, 2.48, 0.17), at.call(mid - 0.95 + j * 0.39 + wide, 2.48, 0.17), at.call(mid - 0.95 + j * 0.39 + wide, 2.68, 0.17), at.call(mid - 0.95 + j * 0.39, 2.68, 0.17), o, ink)
				st.mark = 2.0
			for level in range(1, levels):
				var y := level * 2.8
				var here := spot + level * 101
				if _luck(seed, here + 40) < w["boxes"]:
					_ledge(st, wall, mid - 0.95, 1.9, y + 0.25, 2.1, 0.0, 0.75, wood)
					_ledge(st, wall, mid - 1.05, 2.1, y + 2.35, 0.12, 0.0, 0.87, wood.darkened(0.3))
					for j in 3:
						for h in 2:
							_quad(st, at.call(mid - 0.82 + j * 0.57, y + 0.42 + h * 0.98, 0.76), at.call(mid - 0.33 + j * 0.57, y + 0.42 + h * 0.98, 0.76), at.call(mid - 0.33 + j * 0.57, y + 1.24 + h * 0.98, 0.76), at.call(mid - 0.82 + j * 0.57, y + 1.24 + h * 0.98, 0.76), o, wood.darkened(0.45))
					continue
				if not whole and kind != "" and not escape and _luck(seed, here + 41) < w["balconies"]:
					if kind == "iron":
						_ledge(st, wall, mid - 0.9, 1.8, y + 0.02, 0.11, 0.0, 0.62, trim * 0.92)
						_rail(st, wall, mid - 0.88, 1.76, y + 0.13, 0.62, iron)
					else:
						_ledge(st, wall, mid - 1.2, 2.4, y - 0.1, 0.16, 0.0, 1.05, tone.lightened(0.25))
						_ledge(st, wall, mid - 1.2, 2.4, y + 0.06, 0.88, 0.96, 1.05, tone.lightened(0.12) if seed % 3 else paint * dark)
					if _luck(seed, here + 42) < w["laundry"] * 2.5:
						_wash(st, wall, mid, y + 0.35, 1.1 if kind == "slab" else 0.66, seed + here, bright, dark)
				elif _luck(seed, here + 43) < w["laundry"]:
					_wash(st, wall, mid, y + 0.1, 0.55, seed + here, bright, dark)
				elif _luck(seed, here + 44) < w["ac"]:
					_ledge(st, wall, mid + 0.3, 0.8, y + 0.1, 0.55, 0.04, 0.38, Color(0.88, 0.89, 0.87) * dark)
					_ledge(st, wall, mid + 0.38, 0.42, y + 0.17, 0.41, 0.38, 0.39, Color(0.42, 0.45, 0.48) * dark)
				if _luck(seed, here + 45) < w["flowers"]:
					var far := 1.0 if railed and kind == "wood" else 0.0
					var up := y + (0.62 if far > 0.0 else float(w["low"]) - 0.34)
					_ledge(st, wall, mid - 0.55, 1.1, up, 0.2, far, far + 0.26, Color(0.5, 0.32, 0.22) * dark)
					for j in 5:
						var bloom: Color = [Color(0.88, 0.18, 0.24), Color(0.3, 0.5, 0.22), Color(0.95, 0.5, 0.66), Color(0.96, 0.8, 0.3)][(j + here) % 4]
						_ledge(st, wall, mid - 0.54 + j * 0.22, 0.2, up + 0.18, 0.15 + 0.08 * (j % 2), far + 0.02, far + 0.24, bloom * dark)


## Washing on a line.
func _wash(st: Surfaces, wall: Array, mid: float, y: float, far: float, pick: int, bright: Array[Color], dark: float) -> void:
	var at: Callable = wall[5]
	_ledge(st, wall, mid - 1.05, 2.1, y + 0.66, 0.03, far, far + 0.03, Color(0.3, 0.3, 0.32) * dark)
	for j in 4:
		var x := mid - 0.98 + j * 0.5
		var long := 0.5 + 0.14 * ((pick + j) % 3)
		var cloth: Color = [Color(0.96, 0.96, 0.97), bright[pick % 5], Color(0.6, 0.76, 0.9), Color(0.95, 0.9, 0.78)][(j + pick) % 4]
		_quad(st, at.call(x, y + 0.67 - long, far + 0.05), at.call(x + 0.42, y + 0.67 - long, far + 0.05), at.call(x + 0.42, y + 0.67, far + 0.05), at.call(x, y + 0.67, far + 0.05), wall[3], cloth * dark)


## A stretch of the building's own wall carried on above the roof line.
func _rise(st: Surfaces, wall: Array, b: Dictionary, x: float, wide: float, low: float, high: float) -> void:
	var at: Callable = wall[5]
	var l: Vector3 = at.call(x, 0.0, 0.06)
	var r: Vector3 = at.call(x + wide, 0.0, 0.06)
	st.set_color(Color(b["t"][0], b["t"][1], b["t"][2], b["s"]))
	_wall(st, Vector2(l.x, l.z), Vector2(r.x, r.z), b["y"], low + float(b["b"]), low + high + float(b["b"]), x, x + wide, b["h"], b["b"])


## A stepped or curved gable standing in front of the roof, with a hoist window in it.
func _gable(st: Surfaces, wall: Array, b: Dictionary, tall: float, trim: Color, curved: bool) -> void:
	# Curved ones are a centerpiece, stepped ones fill the whole front.
	var run := minf(wall[0], 6.4 if curved else 16.0)
	var from: float = (wall[0] - run) / 2.0
	var steps := 7 if curved else 4
	var rise := clampf(run * 0.5, 2.4, 4.6)
	for k in steps:
		var t := float(k) / steps
		var inset := run * 0.5 * (t * 0.86 if not curved else 1.0 - sqrt(1.0 - t * t * 0.94))
		_rise(st, wall, b, from + inset, run - inset * 2.0, tall - 0.1 + rise * t, rise / steps + 0.1)
		var next := run * 0.5 * ((t + 1.0 / steps) * 0.86 if not curved else 1.0 - sqrt(maxf(1.0 - (t + 1.0 / steps) * (t + 1.0 / steps) * 0.94, 0.0)))
		if k == steps - 1:
			next = run / 2.0
		for x: float in [inset - 0.05, run - next]:
			_ledge(st, wall, from + x, next - inset + 0.05, tall + rise * (t + 1.0 / steps), 0.13, 0.0, 0.22, trim)
	_ledge(st, wall, from + run / 2.0 - 0.45, 0.9, tall + 0.35, 1.15, 0.05, 0.1, trim)
	_ledge(st, wall, from + run / 2.0 - 0.35, 0.7, tall + 0.45, 0.95, 0.1, 0.11, Color(0.16, 0.2, 0.28))


## A few brush strokes that pass for writing at speed.
func _glyph(st: Surfaces, wall: Array, x: float, y: float, size: float, far: float, pick: int, tone: Color) -> void:
	var at: Callable = wall[5]
	var strokes: Array = [[[0.0, 0.8, 1.0, 0.16], [0.42, 0.0, 0.16, 1.0], [0.1, 0.36, 0.8, 0.16]], [[0.0, 0.0, 0.16, 0.9], [0.0, 0.8, 0.95, 0.16], [0.8, 0.0, 0.16, 0.9], [0.0, 0.4, 0.95, 0.14]], [[0.0, 0.0, 1.0, 0.16], [0.42, 0.0, 0.16, 0.95], [0.5, 0.5, 0.45, 0.15]]][pick % 3]
	for s: Array in strokes:
		var l: float = x + s[0] * size
		var b: float = y + s[1] * size
		var r: float = l + s[2] * size
		var t: float = b + s[3] * size
		_quad(st, at.call(l, b, far), at.call(r, b, far), at.call(r, t, far), at.call(l, t, far), wall[3], tone)


## Whether there's room to walk under something. On a steep street the sidewalk climbs past a building's awnings.
func _headroom(_a: Vector3, _b: Vector3) -> bool:
	return true


## Awnings and shop signs at street level, and whatever people here hang on their walls.
func _dress_front(st: Surfaces, points: PackedVector2Array, way: float, b: Dictionary, dark: float) -> void:
	var middle := Vector2.ZERO
	for p in points:
		middle += p
	middle /= points.size()
	var road := track.closest(middle)
	var seed := int(float(b["s"]) * 997.0)
	var bright: Array[Color] = [Color(0.85, 0.16, 0.14), Color(0.1, 0.5, 0.42), Color(0.95, 0.65, 0.12), Color(0.15, 0.35, 0.7), Color(0.7, 0.2, 0.5)]
	var wall: String = _kit.get("wall", "")
	var ground: float = float(b["y"]) + float(b["b"])
	for i in points.size():
		var a := points[i]
		var c := points[(i + 1) % points.size()]
		var run := a.distance_to(c)
		var dir := (c - a) / maxf(run, 0.001)
		var out := Vector2(dir.y, -dir.x) * way
		if run < 5.0 or (road - (a + c) / 2.0).normalized().dot(out) < 0.6:
			continue
		var o := Vector3(out.x, 0, out.y)
		var d := Vector3(dir.x, 0, dir.y)
		var at := func(along: float, up: float, far: float) -> Vector3:
			return Vector3(a.x, ground + up, a.y) + d * along + o * far
		var plate := func(x: float, y: float, wide: float, tall: float, far: float, tone: Color) -> void:
			_quad(st, at.call(x, y, far), at.call(x + wide, y, far), at.call(x + wide, y + tall, far), at.call(x, y + tall, far), o, tone)
		var shops := int(run / 5.0)
		for k in shops:
			var pick := (seed + k * 3 + i) % 5
			var x := (k + 0.5) * run / shops - 1.9
			if pick < 3 and _headroom(at.call(x, 1.95, 1.3), at.call(x + 3.8, 1.95, 1.3)):
				var tone: Color = bright[(seed + k) % 5] * dark
				for j in 6:
					var stripe: Color = tone if j % 2 else Color(0.96, 0.94, 0.9) * dark
					_quad(st, at.call(x + j * 0.63, 2.7, 0.05), at.call(x + j * 0.63 + 0.63, 2.7, 0.05), at.call(x + j * 0.63 + 0.63, 2.2, 1.3), at.call(x + j * 0.63, 2.2, 1.3), (Vector3.UP + o * 0.4).normalized(), stripe)
					_quad(st, at.call(x + j * 0.63, 2.2, 1.3), at.call(x + j * 0.63 + 0.63, 2.2, 1.3), at.call(x + j * 0.63 + 0.63, 1.95, 1.3), at.call(x + j * 0.63, 1.95, 1.3), o, stripe)
			if pick != 1 and _headroom(at.call(x + 0.2, 2.78, 0.2), at.call(x + 3.6, 2.78, 0.2)):
				var sign: Color = bright[(seed + k + 2) % 5] * maxf(dark, 0.8)
				plate.call(x + 0.2, 2.78, 3.4, 0.55, 0.12, sign)
				for j in 4:
					plate.call(x + 0.55 + j * 0.72, 2.93, 0.5 - 0.12 * ((seed + j) % 3), 0.24, 0.16, Color(0.98, 0.96, 0.9))
		var level := 5.4
		while wall != "" and level < float(b["h"]) - float(b["b"]) - 1.8:
			for k in int(run / 3.6):
				var x := (k + 0.5) * run / int(run / 3.6) - 0.9
				var roll := (seed + k * 7 + int(level * 3.0) + i) % 6
				match wall:
					"laundry":
						if roll < 2:
							plate.call(x - 0.2, level + 0.62, 2.3, 0.04, 0.7, Color(0.3, 0.3, 0.32))
							for j in 4:
								plate.call(x + j * 0.52, level - 0.1 - 0.14 * (j % 2), 0.42, 0.72 + 0.14 * (j % 2), 0.7, ([Color(0.96, 0.96, 0.98), bright[0], Color(0.55, 0.75, 0.92), bright[2]][(j + roll) % 4] as Color) * dark)
					"flowers":
						if roll < 4:
							plate.call(x, level - 0.75, 1.8, 0.3, 0.42, Color(0.5, 0.32, 0.2) * dark)
							for j in 5:
								plate.call(x + j * 0.36, level - 0.5, 0.34, 0.3 + 0.1 * (j % 2), 0.4, ([Color(0.92, 0.2, 0.25), Color(0.24, 0.52, 0.2), Color(0.98, 0.5, 0.72)][(j + roll) % 3] as Color) * dark)
					"shutters":
						for s: float in [-0.35, 1.65]:
							plate.call(x + s, level - 0.7, 0.5, 1.5, 0.08, ([Color(0.2, 0.42, 0.36), Color(0.3, 0.5, 0.68), Color(0.45, 0.28, 0.2)][seed % 3] as Color) * dark)
					"timber":
						plate.call(x - 0.8, level - 1.05, 3.4, 0.2, 0.06, Color(0.28, 0.17, 0.12) * dark)
						plate.call(x - 0.8, level - 1.05, 0.2, 2.6, 0.06, Color(0.28, 0.17, 0.12) * dark)
					"neon":
						if roll == 0:
							var tone: Color = bright[(seed + k) % 5].lightened(0.15)
							var from: Vector3 = at.call(x, level - 1.0, 0.1)
							var to: Vector3 = at.call(x, level - 1.0, 1.2)
							for s: float in [-1.0, 1.0]:
								_quad(st, from + d * s * 0.1, to + d * s * 0.1, to + d * s * 0.1 + Vector3.UP * 3.0, from + d * s * 0.1 + Vector3.UP * 3.0, d * s, tone)
								for j in 3:
									_quad(st, from.lerp(to, 0.25) + d * s * 0.14 + Vector3.UP * (0.3 + j * 0.9), from.lerp(to, 0.75) + d * s * 0.14 + Vector3.UP * (0.3 + j * 0.9), from.lerp(to, 0.75) + d * s * 0.14 + Vector3.UP * (0.8 + j * 0.9), from.lerp(to, 0.25) + d * s * 0.14 + Vector3.UP * (0.8 + j * 0.9), d * s, Color(0.98, 0.97, 0.92))
							_quad(st, to - d * 0.1, to + d * 0.1, to + d * 0.1 + Vector3.UP * 3.0, to - d * 0.1 + Vector3.UP * 3.0, o, tone)
			level += 2.8


# --- Trees
func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var kinds := {}
	for p: Array in track.city["trees"]:
		if track.passes(Vector2(p[0], p[1]), track.half_width + track.verge + 2.0, p[2] - 3.0, p[2] + 17.0):
			continue   # under a bridge too low for it, it would come up through the road
		var kind := int(p[3]) if p.size() > 3 else 0
		if not kinds.has(kind):
			kinds[kind] = [] as Array[Transform3D]
		kinds[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.3)), Vector3(p[0], p[2] - 0.5, p[1])))
	for kind: int in kinds:
		var sway := 0.0 if kind in [4, 9] else 0.012
		_spread(Roadside.bake(Roadside.tree(kind), sway), kinds[kind], 420.0, true, PackedColorArray(), PackedColorArray(), null, Roadside.bake(Roadside.tree(kind), sway, false, true), Roadside.bake(Roadside.tree(kind), 0.0, false, true, true))


func _cone(low: float, high: float, tall: float, color: Color) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = low
	m.top_radius = high
	m.height = tall
	m.radial_segments = 8
	m.rings = 1
	m.material = _flat_material(color)
	return m


# --- Things beside the road
## Draws every copy of a model with one call for each part of the map, and none for the parts far away.
func _stamp(model: Node3D, spots: Array[Transform3D], shadows := true, reach := 0.0) -> void:
	_spread(Roadside.bake(model), spots, reach, shadows)


## Copies of one thing, in squares that can be left out when they aren't in view. With a simpler mesh, that one is
## what's drawn far away and what casts the shadows.
func _spread(mesh: Mesh, spots: Array[Transform3D], reach: float, shadows: bool, colors := PackedColorArray(), custom := PackedColorArray(), material: Material = null, simple: Mesh = null, distant: Mesh = null) -> void:
	if _prop_paint == null:
		_prop_paint = ShaderMaterial.new()
		_prop_paint.shader = load("res://scripts/prop.gdshader")
	var side := 160.0 if simple == null else 70.0
	var cells := {}
	for i in spots.size():
		if _in_tunnel(spots[i].origin):
			continue
		var key := Vector2i((Vector2(spots[i].origin.x, spots[i].origin.z) / side).floor()) if reach > 0.0 else Vector2i.ZERO
		if not cells.has(key):
			cells[key] = PackedInt32Array()
		cells[key].append(i)
	for ids: PackedInt32Array in cells.values():
		var near := _copies(mesh, ids, spots, colors, custom)
		var last := reach + 110.0 if reach > 0.0 else 0.0
		if simple == null:
			_place(near, material, 0.0, last, GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			continue
		var far: MultiMesh = near.duplicate()   # much quicker than placing them all again
		far.mesh = simple
		_place(near, material, 0.0, SIMPLER, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_place(far, material, SIMPLER, DISTANT if distant else last, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if distant:
			var tiny: MultiMesh = near.duplicate()
			tiny.mesh = distant
			_place(tiny, material, DISTANT, last, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		if shadows:
			_place(far, material, 0.0, SHADOWS + SHADED, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func _copies(mesh: Mesh, ids: PackedInt32Array, spots: Array[Transform3D], colors: PackedColorArray, custom: PackedColorArray) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.use_custom_data = not custom.is_empty()
	mm.mesh = mesh
	mm.instance_count = ids.size()
	for k in ids.size():
		mm.set_instance_transform(k, spots[ids[k]])
		if mm.use_colors:
			mm.set_instance_color(k, colors[ids[k]])
		if mm.use_custom_data:
			mm.set_instance_custom_data(k, custom[ids[k]])
	return mm


func _place(what: MultiMesh, material: Material, from: float, to: float, shadows: GeometryInstance3D.ShadowCastingSetting) -> Node3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = what
	node.material_override = material if material else _prop_paint
	node.visibility_range_begin = from
	node.visibility_range_end = to
	node.cast_shadow = shadows
	add_child(node)
	return node


## Rock in bands of color where the kit has them, flat ground as it is.
func _build_ground() -> void:
	super._build_ground()
	if not _kit.has("strata"):
		return
	var bands: Array = _kit["strata"].duplicate()
	while bands.size() < 6:
		bands.append(bands[bands.size() % _kit["strata"].size()])
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/strata.gdshader")
	m.set_shader_parameter("bands", PackedColorArray(bands))
	m.set_shader_parameter("night", 0.35 if _dark() else 1.0)
	(get_child(get_child_count() - 1) as MeshInstance3D).material_override = m


func _build_details() -> void:
	var details := _details
	var nature := Region.nature(track.city.get("region", ""))
	for kind: String in details.spots:
		_strew(kind, details.spots[kind], nature)
	_string_wires(details.wires)
	for kind: String in _roof_spots:
		_stamp(Roadside.make(kind, _dark()), _roof_spots[kind], false, 220.0)
	_people(details.walkers, false)


## Every copy of one of the small things, out to where it's too small to see.
func _strew(kind: String, spots: Array[Transform3D], nature: Array) -> void:
	var small := kind in ["tuft", "wildflowers", "flock", "bin", "bollards", "rock", "bush", "streetsign"]
	var large := kind in ["barn", "redbarn", "silo", "windpump", "farmhouse", "windmill", "pole", "butte", "arch", "sequoia", "chimney", "geyser", "hoodoo"] or kind in Details.BIG or kind.begins_with("tree")
	var model := Roadside.bake(Roadside.tree(int(kind.trim_prefix("tree"))), 0.012) if kind.begins_with("tree") else Roadside.bake(Roadside.make(kind, _dark(), nature), 0.05 if kind in ["tuft", "wildflowers", "corn"] else 0.0)
	var simple := Roadside.bake(Roadside.tree(int(kind.trim_prefix("tree"))), 0.012, false, true) if kind.begins_with("tree") else null
	var distant: ArrayMesh = null
	if kind in CityCountry.CROPS:
		# A field is hundreds of plants. Far away, each of them needs hardly any sides.
		simple = Roadside.bake(Roadside.make(kind, _dark(), nature), 0.0, false, true)
		distant = Roadside.bake(Roadside.make(kind, _dark(), nature), 0.0, false, true, true)
	_spread(model, spots, 90.0 if small else (420.0 if large else 190.0), large, PackedColorArray(), PackedColorArray(), null, simple, distant)


func _string_wires(wires: Array[Transform3D]) -> void:
	var wire := BoxMesh.new()
	wire.size = Vector3.ONE
	if not wires.is_empty():
		_spread(wire, wires, 150.0, false, PackedColorArray(), PackedColorArray(), _flat_material(Color(0.08, 0.08, 0.1)))


func _build_props() -> void:
	var spots := {}
	for p: Array in _details.props:
		if not spots.has(p[0]):
			spots[p[0]] = [] as Array[Transform3D]
		spots[p[0]].append(Transform3D(Basis(Vector3.UP, p[4]).scaled(Vector3.ONE * (TrackMaker.SCALE if Landmarks.full_size(p[0]) else 1.0)), Vector3(p[1], p[2], p[3])))
	for kind: String in spots:
		match kind:
			"crowd": _build_crowd(spots[kind])
			"bunting": _build_bunting(spots[kind])
			_: _stamp(Roadside.make(kind, _dark()), spots[kind], kind != "lamp", 0.0 if Landmarks.has(kind) or kind in ["grandmosque", "stadium", "muslim", "christian"] else 300.0)
	if Region.root(track.city.get("region", "")) in ["anatolia", "savanna", "southwest"]:
		_fly_balloons()


func _fly_balloons(many := 5) -> void:
	var high: Array[Transform3D] = []
	for k in many:
		var c := track.point_at(track.length * (0.4 + k) / many)
		high.append(Transform3D(Basis(Vector3.UP, k * 1.3), c + Vector3(sin(k * 2.4) * 120.0, 48.0 + k % 5 * 13.0, cos(k * 2.4) * 120.0)))
	var balloon := Node3D.new()
	SetPieces.balloon(balloon)
	_stamp(balloon, high, false)


func _colored(mesh: Mesh, spots: Array[Transform3D], colors: PackedColorArray, material: Material) -> void:
	if spots.is_empty():
		return
	for ids: PackedInt32Array in _patches(spots):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for k in ids.size():
			mm.set_instance_transform(k, spots[ids[k]])
			mm.set_instance_color(k, colors[ids[k]])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _build_crowd(groups: Array[Transform3D]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var all: Array[Transform3D] = []
	for g in groups:
		for k in 6:
			all.append(g.translated_local(Vector3(-2.6 + k * 1.05 + rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.9, 0.5))))
	_people(all, true)


func _people(at: Array[Transform3D], cheering: bool) -> void:
	if at.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for flags in 2:
		var spots: Array[Transform3D] = []
		var shirts := PackedColorArray()
		var looks := PackedColorArray()
		for i in at.size():
			if int(cheering and i % 5 == 2) != flags:
				continue
			spots.append(at[i].scaled_local(Vector3(1, 1, 1) * rng.randf_range(0.82, 1.14)))
			shirts.append(Color.from_hsv(rng.randf(), rng.randf_range(0.45, 0.9), rng.randf_range(0.75, 1.0)))
			looks.append(Color(rng.randf(), rng.randf(), rng.randf(), rng.randf_range(0.2, 1.0) if cheering else rng.randf() * 0.24))
		if spots.is_empty():
			continue
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/crowd.gdshader")
		_spread(_person(flags == 1), spots, 130.0, false, shirts, looks, m)


## One spectator. The shader tells the parts apart by UV2.
func _person(flag: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var part := func(shape: PrimitiveMesh, place: Transform3D, kind: float, arm := 0.0) -> void:
		var arrays := shape.get_mesh_arrays()
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			st.set_uv2(Vector2(kind, arm))
			st.set_normal((place.basis.inverse().transposed() * arrays[Mesh.ARRAY_NORMAL][i]).normalized())
			st.add_vertex(place * arrays[Mesh.ARRAY_VERTEX][i])
	var box := func(size: Vector3, at: Vector3, kind: float, arm := 0.0) -> void:
		var shape := BoxMesh.new()
		shape.size = size
		part.call(shape, Transform3D(Basis.IDENTITY, at), kind, arm)
	var ball := func(size: Vector3, at: Vector3, kind: float) -> void:
		var shape := SphereMesh.new()
		shape.radius = 0.5
		shape.height = 1.0
		shape.radial_segments = 8
		shape.rings = 4
		part.call(shape, Transform3D(Basis.IDENTITY.scaled(size), at), kind)
	for s: float in [-1.0, 1.0]:
		box.call(Vector3(0.18, 0.72, 0.2), Vector3(s * 0.12, 0.4, 0), 2.0)
		box.call(Vector3(0.19, 0.12, 0.32), Vector3(s * 0.12, 0.06, 0.05), 5.0)
		box.call(Vector3(0.15, 0.34, 0.16), Vector3(s * 0.29, 1.22, 0), 0.0, s)
		box.call(Vector3(0.12, 0.38, 0.13), Vector3(s * 0.29, 0.9, 0), 1.0, s)
		ball.call(Vector3(0.07, 0.1, 0.05), Vector3(s * 0.1, 1.72, 0.235), 5.0)
	var body := CylinderMesh.new()
	body.bottom_radius = 0.2
	body.top_radius = 0.25
	body.height = 0.68
	body.radial_segments = 8
	body.rings = 1
	part.call(body, Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, 0.75)), Vector3(0, 1.08, 0)), 0.0)
	ball.call(Vector3(0.46, 0.5, 0.46), Vector3(0, 1.68, 0), 1.0)
	ball.call(Vector3(0.52, 0.42, 0.5), Vector3(0, 1.8, -0.05), 3.0)
	if flag:
		box.call(Vector3(0.04, 1.3, 0.04), Vector3(0.29, 0.35, 0.05), 2.0, 1.0)
		box.call(Vector3(0.03, 0.5, 0.75), Vector3(0.29, -0.1, 0.42), 4.0, 1.0)
	return st.commit()


## Strings of little flags across the road.
func _build_bunting(spans: Array[Transform3D]) -> void:
	var flags: Array[Transform3D] = []
	var colors := PackedColorArray()
	var posts: Array[Transform3D] = []
	var paint: Array = _kit["paint"]
	var wide := (track.half_width + track.verge) * 2.0 + 1.6
	for g in spans:
		for side: float in [-1.0, 1.0]:
			posts.append(g.translated_local(Vector3(side * wide / 2.0, 3.6, 0)))
		for k in 22:
			var t := (k + 0.5) / 22.0 * 2.0 - 1.0
			flags.append(g.translated_local(Vector3(t * wide / 2.0, 6.0 + t * t * 1.0, 0)).rotated_local(Vector3.FORWARD, PI))
			colors.append((paint[k % paint.size()] as Color).lerp(Color.from_hsv(k * 0.27, 0.85, 1.0), 0.65))
	var flag := PrismMesh.new()
	flag.size = Vector3(0.72, 0.9, 0.05)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	_colored(flag, flags, colors, m)
	_multimesh(_cone(0.12, 0.1, 7.4, Color(0.92, 0.9, 0.86)), posts, Vector3.ZERO)


# --- Streets, bridges and tunnels
func _build_streets() -> void:
	_side = SideRoads.make(track)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/street.gdshader")
	m.set_shader_parameter("night", float(_dark()))
	m.set_shader_parameter("noise_tex", _noise)
	for parts: SideRoads.Chunk in _side.chunks.values():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = parts.spots
		arrays[Mesh.ARRAY_NORMAL] = parts.ups
		arrays[Mesh.ARRAY_TEX_UV] = parts.uv
		arrays[Mesh.ARRAY_TEX_UV2] = parts.uv2
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = m
		add_child(node)
	var concrete := Color(0.55, 0.54, 0.55)
	if not _side.pillars.is_empty():
		_multimesh(_cone(0.8, 0.8, 1.0, concrete), _side.pillars, Vector3.ZERO)
	if not _side.beams.is_empty():
		var beam := BoxMesh.new()
		beam.material = _flat_material(concrete)
		_multimesh(beam, _side.beams, Vector3.ZERO)
	_build_barriers()
	_park_cars()


## Striped boards across the ends of roads that are closed.
func _build_barriers() -> void:
	if _side.barriers.is_empty():
		return
	var boards: Array[Transform3D] = []
	var colors := PackedColorArray()
	for t in _side.barriers:
		for row in 2:
			for k in 6:
				boards.append(t.translated_local(Vector3((k - 2.5) / 6.0, 0.55 + row * 0.55, 0)).scaled_local(Vector3(1.0 / 6.0, 0.36, 0.12)))
				colors.append(Color(0.95, 0.35, 0.1) if (k + row) % 2 else Color(0.95, 0.95, 0.92))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_colored(BoxMesh.new(), boards, colors, paint)


func _park_cars() -> void:
	var cars: Array[Transform3D] = []
	var paints := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for road in _side.roads:
		for i in range(2, road.spots.size() - 2, 2):
			var c := road.spots[i]
			if road.half[i] < 2.5 or road.deck[i] or road.deck[i - 1] or c.y - _ground_at(c.x, c.z) > 1.0 or rng.randf() > 0.3 or cars.size() >= 260:
				continue
			var way := (road.spots[i + 1] - c).normalized()
			var side := (1.0 if rng.randf() < 0.5 else -1.0) * (road.half[i] - 1.4)
			if _in_tunnel(c):
				continue
			cars.append(Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), c + Vector3(-way.z, 0, way.x) * side))
			paints.append([Color(0.92, 0.92, 0.94), Color(0.2, 0.22, 0.28), Color(0.75, 0.16, 0.16), Color(0.2, 0.4, 0.75), Color(0.68, 0.7, 0.74), Color(0.95, 0.75, 0.15)][rng.randi() % 6])
	_build_parked(cars, paints)


func _build_parked(spots: Array[Transform3D], colors: PackedColorArray) -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.4
	var body := BoxMesh.new()
	body.size = Vector3(1.5, 0.62, 3.6)
	var cabin := PrismMesh.new()
	cabin.size = Vector3(1.3, 0.62, 2.1)
	var low: Array[Transform3D] = []
	var high: Array[Transform3D] = []
	for t in spots:
		low.append(t.translated_local(Vector3(0, 0.62, 0)))
		high.append(t.translated_local(Vector3(0, 1.18, -0.15)))
	if spots.size() > 20:
		# A city has thousands. Only those nearby are drawn, and their wheels only from close up.
		var windows := BoxMesh.new()
		windows.size = Vector3(1.32, 0.52, 1.9)
		_spread(body, low, 260.0, true, colors, PackedColorArray(), paint)
		_spread(windows, high, 200.0, false, PackedColorArray(), PackedColorArray(), _flat_material(Color(0.12, 0.17, 0.24)))
		var round: Array[Transform3D] = []
		for t in spots:
			for x: float in [-0.7, 0.7]:
				for z: float in [-1.15, 1.15]:
					round.append(t.translated_local(Vector3(x, 0.32, z)).rotated_local(Vector3.FORWARD, PI / 2.0))
		_spread(_cone(0.32, 0.32, 0.22, Color(0.08, 0.08, 0.1)), round, 60.0, false, PackedColorArray(), PackedColorArray(), _flat_material(Color(0.08, 0.08, 0.1)))
		return
	_colored(body, low, colors, paint)
	var glass := BoxMesh.new()
	glass.size = Vector3(1.32, 0.52, 1.9)
	glass.material = _flat_material(Color(0.12, 0.17, 0.24))
	if not high.is_empty():
		_multimesh(glass, high, Vector3.ZERO)
		var wheels: Array[Transform3D] = []
		for t in spots:
			for x: float in [-0.7, 0.7]:
				for z: float in [-1.15, 1.15]:
					wheels.append(t.translated_local(Vector3(x, 0.32, z)).rotated_local(Vector3.FORWARD, PI / 2.0))
		_multimesh(_cone(0.32, 0.32, 0.22, Color(0.08, 0.08, 0.1)), wheels, Vector3.ZERO)


## Pillars and towers under the race's own bridges, and walls, roofs and lights in its tunnels.
func _build_spans() -> void:
	var pillars: Array[Transform3D] = []
	for s: Array in track.city.get("spans", []):
		var from: float = s[0] * track.length
		var to: float = s[1] * track.length
		if int(s[2]) > RoadNet.TUNNEL:
			_build_tunnel(from, to)
			continue
		var dist := from + 6.0
		while dist < to - 3.0:
			var c := track.point_at(dist)
			var right := track.right_at(dist)
			for side: float in [-1.0, 1.0]:
				var p := c + right * side * track.half_width * 0.75
				var low := _ground_at(p.x, p.z) - 1.0
				if c.y - low > 3.0 and not _on_track(Vector2(p.x, p.z), track.half_width + track.verge + 1.5, -INF, c.y - 3.5):
					pillars.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.3, c.y - 0.4 - low, 1.3)), Vector3(p.x, (c.y - 0.4 + low) / 2.0, p.z)))
			dist += 22.0
		if to - from > 170.0 and int(s[3]) > 0:
			_build_suspension(from, to)
	if not pillars.is_empty():
		_multimesh(_cone(0.8, 0.8, 1.0, Color(0.6, 0.59, 0.6)), pillars, Vector3.ZERO)


func _build_suspension(from: float, to: float) -> void:
	# Where on Earth the middle of the bridge is.
	var place: Array = track.city.get("place", [0.0, 0.0])
	var off := (track.point_at((from + to) / 2.0) - track.centers[0]) / TrackMaker.SCALE / 111320.0
	var famous := Region.bridge(place[0] - off.z, place[1] + off.x / cos(deg_to_rad(place[0])))
	if famous[1] >= 1.0:
		_suspend(from, to, famous[0], famous[1])


## Towers and cables along this piece of road.
func _suspend(from: float, to: float, paint: Color, tall: float) -> void:
	var steel := _flat_material(paint, 0.1)
	var x := track.half_width + track.verge + 0.9
	var towers := [lerpf(from, to, 0.22), lerpf(from, to, 0.78)]
	for dist: float in towers:
		var t := _on_road(dist)
		var node := Node3D.new()
		node.transform = t
		add_child(node)
		for side: float in [-1.0, 1.0]:
			_box(node, Vector3(1.4, tall + 24.0, 1.8), Vector3(side * x, tall / 2.0 - 12.0, 0), steel)
			# Stepped legs, slimmer toward the top.
			_box(node, Vector3(2.3, tall * 0.35 + 24.0, 2.8), Vector3(side * x, tall * 0.175 - 12.0, 0), steel)
			_box(node, Vector3(1.8, tall * 0.68 + 24.0, 2.3), Vector3(side * x, tall * 0.34 - 12.0, 0), steel)
		for k in 4:
			var y := lerpf(9.5, tall - 1.6, k / 3.0)
			_box(node, Vector3(x * 2.0, 2.4 - k * 0.3, 1.3), Vector3(0, y, 0), steel)
			for side: float in [-1.0, 1.0]:
				_box(node, Vector3(2.6, 0.7, 1.3), Vector3(side * (x - 1.6), y - 1.6 + k * 0.15, 0), steel)
	var high := func(d: float) -> float:
		var mid: float = (towers[0] + towers[1]) / 2.0
		var half: float = (towers[1] - towers[0]) / 2.0
		var u := absf(d - mid) / half
		if u <= 1.0:
			return 3.0 + (tall - 3.0) * u * u
		return maxf(tall * (1.0 - (absf(d - mid) - half) / (from + (to - from) * 0.22 - from)), 0.5)
	var ropes: Array[Transform3D] = []
	var dist := from
	while dist < to - 8.0:
		for side: float in [-1.0, 1.0]:
			var a := track.point_at(dist) + track.right_at(dist) * side * x + Vector3.UP * float(high.call(dist))
			var b := track.point_at(dist + 8.0) + track.right_at(dist + 8.0) * side * x + Vector3.UP * float(high.call(dist + 8.0))
			ropes.append(Transform3D(Basis.looking_at(b - a, Vector3.UP).scaled_local(Vector3(0.4, 0.4, a.distance_to(b))), (a + b) / 2.0))
			var foot := track.point_at(dist) + track.right_at(dist) * side * x
			ropes.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.14, maxf(a.y - foot.y, 0.1), 0.14)), (a + foot) / 2.0))
		dist += 8.0
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	bar.material = steel
	_multimesh(bar, ropes, Vector3.ZERO)


## Lamps come one by one, so they tell how fast the car goes. Their light is painted on the walls: the sun
## has no business in here, and its shadows don't reach far enough to keep it out.
func _build_tunnel(from: float, to: float) -> void:
	var x := track.half_width + track.verge + 0.35
	const TALL := Ground.TALL
	var concrete := _flat_material(Color(0.52, 0.5, 0.52), 0.12)
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	var painted := StandardMaterial3D.new()
	painted.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	painted.cull_mode = BaseMaterial3D.CULL_DISABLED
	painted.vertex_color_use_as_albedo = true
	painted.vertex_color_is_srgb = true
	var long := to - from
	var lamps := maxi(roundi(long / LAMP_GAP), 1)
	var gap := long / lamps
	const EACH := 6   # rings for each lamp
	var shape: Array[Vector2] = [Vector2(-x, -0.5), Vector2(-x, 1.6), Vector2(-x, 3.15), Vector2(-x, TALL * 0.7), Vector2(-x * 0.72, TALL), Vector2(0, TALL), Vector2(x * 0.72, TALL), Vector2(x, TALL * 0.7), Vector2(x, 3.15), Vector2(x, 1.6), Vector2(x, -0.5)]
	var glow: Array[float] = [0.12, 0.45, 1.0, 0.7, 0.32, 0.12, 0.32, 0.7, 1.0, 0.45, 0.12]
	var wide := shape.size()
	# Long tunnels come in pieces, so the parts out of view cost nothing.
	const PIECE := 12
	for first in range(0, lamps, PIECE):
		var last := mini(first + PIECE, lamps)
		var walls := SurfaceTool.new()
		walls.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(first * EACH, last * EACH + 1):
			var t := _on_road(from + gap * i / EACH)
			var near := 0.5 - 0.5 * cos(TAU * i / EACH)
			for k in wide:
				var lit := near * glow[k]
				walls.set_color(Color(0.29, 0.28, 0.33).lerp(Color(0.8, 0.68, 0.5), lit * 0.75))
				walls.add_vertex(t * Vector3(shape[k].x, shape[k].y, 0))
		for i in (last - first) * EACH:
			for k in wide - 1:
				var a := i * wide + k
				for v: int in [a, a + wide, a + 1, a + 1, a + wide, a + wide + 1]:
					walls.add_index(v)
		walls.set_material(painted)
		var bulbs := SurfaceTool.new()
		bulbs.begin(Mesh.PRIMITIVE_TRIANGLES)
		bulbs.set_color(Color(1.0, 0.95, 0.76))
		for n in range(first, last):
			for side: float in [-1.0, 1.0]:
				var ends: Array[Vector3] = []
				for part: float in [0.32, 0.68]:
					var t := _on_road(from + gap * (n + part))
					ends.append(t * Vector3(side * (x - 0.08), 2.95, 0))
					ends.append(t * Vector3(side * (x - 0.08), 3.35, 0))
				for v: int in [0, 1, 2, 2, 1, 3]:
					bulbs.add_vertex(ends[v])
		bulbs.set_material(painted)
		var node := MeshInstance3D.new()
		node.mesh = bulbs.commit(walls.commit())
		add_child(node)
	for dist: float in [from, to]:
		var gate := Node3D.new()
		gate.transform = _on_road(dist)
		add_child(gate)
		_box(gate, Vector3(x * 2.0 + 4.0, 2.2, 1.2), Vector3(0, TALL + 0.9, 0), concrete)
		for side: float in [-1.0, 1.0]:
			_box(gate, Vector3(2.0, TALL + 3.0, 1.2), Vector3(side * (x + 1.0), TALL / 2.0 - 1.0, 0), concrete)
			# The corner between the straight frame and the slanting walls.
			var fill := SurfaceTool.new()
			fill.begin(Mesh.PRIMITIVE_TRIANGLES)
			fill.set_normal(Vector3.BACK)
			for z: float in [-0.55, 0.55]:
				for p: Vector2 in [Vector2(x, TALL * 0.7), Vector2(x * 0.72, TALL), Vector2(x, TALL)]:
					fill.add_vertex(Vector3(side * p.x, p.y, z))
			fill.set_material(concrete)
			var corner := MeshInstance3D.new()
			corner.mesh = fill.commit()
			gate.add_child(corner)


# --- Far away
func _build_horizon() -> void:
	add_child(_far)
	_far.add_child(_sky)
	var look: String = track.city.get("look", "day")
	var haze: Color = {"night": Color(0.2, 0.08, 0.26), "sunset": Color(0.86, 0.58, 0.5)}.get(look, Color(0.6, 0.74, 0.84))
	var hills: Array = track.city.get("horizon", [])
	if hills.size() > 8:
		var step := TAU / (hills.size() * 4)
		for layer in 2:
			var radius := 840.0 - layer * 60.0
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var last := []
			for i in hills.size() * 4 + 1:
				var f := i / 4.0
				var a: float = hills[int(f) % hills.size()]
				var b: float = hills[(int(f) + 1) % hills.size()]
				var rise := lerpf(a, b, smoothstep(0.0, 1.0, fmod(f, 1.0))) * 1.5
				# A little ruggedness, and lower foothills in front.
				var h := rise * radius * (1.0 if layer == 0 else 0.55) + 4.0 + 5.0 * absf(sin(i * 0.9 + layer * 2.0)) * clampf(rise * 12.0, 0.15, 1.0)
				var way := Vector3(cos(step * i), 0, sin(step * i)) * radius
				var now := [way - Vector3.UP * 160.0, way + Vector3.UP * h]
				if i > 0:
					for v: Vector3 in [last[0], last[1], now[1], last[0], now[1], now[0]]:
						st.add_vertex(v)
				last = now
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.disable_fog = true
			m.albedo_color = haze.lerp(Color(0.2, 0.42, 0.44) if look != "night" else Color(0.05, 0.03, 0.12), 0.25 + 0.22 * layer)
			var node := MeshInstance3D.new()
			node.mesh = st.commit()
			node.material_override = m
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_far.add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var puffs: Array[Transform3D] = []
	for k in 15:
		var angle := TAU * k / 15.0 + rng.randf() * 0.3
		var at := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(560.0, 740.0) + Vector3.UP * rng.randf_range(130.0, 290.0)
		var size := rng.randf_range(20.0, 42.0)
		var side := Vector3(-sin(angle), 0, cos(angle))
		for j in 4:
			puffs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.55, 1.0) * size * [1.0, 0.75, 0.7, 0.5][j]), at + side * size * [0.0, 0.95, -0.9, 1.7][j] + Vector3.UP * size * [0.12, 0.0, -0.04, -0.1][j]))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.disable_fog = true
	white.albedo_color = {"night": Color(0.2, 0.13, 0.34), "sunset": Color(1.0, 0.8, 0.7)}.get(look, Color(1, 1, 1))
	ball.material = white
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = puffs.size()
	for i in puffs.size():
		mm.set_instance_transform(i, puffs[i])
	var clouds := MultiMeshInstance3D.new()
	clouds.multimesh = mm
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.add_child(clouds)


func _build_birds() -> void:
	if _dark():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in [Vector3(0, 0, -0.5), Vector3(1.5, 0, 0.1), Vector3(0, 0, 0.4), Vector3(0, 0, -0.5), Vector3(-1.5, 0, 0.1), Vector3(0, 0, 0.4)]:
		st.add_vertex(v)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/bird.gdshader")
	st.set_material(m)
	var bird := st.commit()
	for k in 5:
		var pivot := Node3D.new()
		pivot.position = track.point_at(track.length * (0.1 + 0.2 * k)) + Vector3.UP * (22.0 + 5.0 * (k % 3))
		add_child(pivot)
		_birds.append(pivot)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bird
		mm.instance_count = 7
		for i in 7:
			var row := (i + 1) / 2
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(42.0 + (row * 2.4 if i % 2 else -row * 2.4), row * 0.3, row * 2.6)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		pivot.add_child(node)
