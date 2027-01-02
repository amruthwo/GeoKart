class_name RealView
extends CustomView
## A race on real streets: open crossings, ramps and sidewalks instead of a racetrack with walls. For now only the test town.

const ASPHALT := Color(0.115, 0.115, 0.13)
const CONCRETE := Color(0.42, 0.41, 0.4)
const WALK := Color(0.36, 0.345, 0.325)
const CURB := Color(0.52, 0.51, 0.49)
const GRASS := Color(0.13, 0.25, 0.07)
const EARTH := Color(0.16, 0.24, 0.08)
const PAINT_WHITE := Color(0.82, 0.82, 0.8)
const PAINT_YELLOW := Color(0.9, 0.58, 0.05)
const PAINT_BLUE := Color(0.12, 0.33, 0.68)
const RAIL := 0.95
const GRAVEL := Color(0.25, 0.2, 0.14)
const SHOULDER := Color(0.15, 0.15, 0.16)
const DIRT := Color(0.3, 0.2, 0.125)
const DIRT_SIDE := Color(0.23, 0.18, 0.09)

const RAILS := Color(0.3, 0.31, 0.33)

var _traffic: Array[Node3D] = []


func build(source: Track) -> void:
	# Cities whose buildings came without colors get those of their region.
	var paint: Array = Region.kit(source.city.get("region", "europe"))["paint"]
	for b: Dictionary in source.city["buildings"]:
		if not b.has("t"):
			var tone: Color = paint[int(float(b["s"]) * 997.0) % paint.size()]
			b["t"] = [tone.r, tone.g, tone.b]
	super(source)


## Height of the town's hills. tools/make_test_town.py has the same rule.
func _land(x: float, z: float) -> float:
	if not track.real.has("hills"):
		return 0.0     # everything comes with its height
	var h: Dictionary = track.real["hills"]
	var a := _share(x, h["x"], h["hx"])
	var b := _share(z, h["z"], h["hz"])
	var i := int(a.x)
	var k := int(b.x)
	return lerpf(lerpf(h["h"][k][i], h["h"][k][i + 1], a.y), lerpf(h["h"][k + 1][i], h["h"][k + 1][i + 1], a.y), b.y)


## Which two crossings a spot is between, and how far up the slope from one to the other.
func _share(v: float, stops: Array, halves: Array) -> Vector2:
	var level: float = track.real["hills"]["level"]
	var soft: float = track.real["hills"]["round"]
	if v <= stops[0]:
		return Vector2.ZERO
	for i in stops.size() - 1:
		if v <= stops[i + 1]:
			var a: float = stops[i] + halves[i] + level
			var run: float = stops[i + 1] - halves[i + 1] - level - a
			var d := clampf(v - a, 0.0, run)
			var pace := 1.0 / (run - soft)
			if d < soft:
				return Vector2(i, pace * d * d / (2.0 * soft))
			if d > run - soft:
				return Vector2(i, 1.0 - pace * (run - d) * (run - d) / (2.0 * soft))
			return Vector2(i, pace * (d - soft / 2.0))
	return Vector2(stops.size() - 2, 1.0)


## Where flat pieces have to be cut to lie on the hills: often where slopes begin and end, never in between.
var _cuts := {}


func _splits(axis: String, from: float, to: float) -> PackedFloat32Array:
	if not track.real.has("hills"):
		return PackedFloat32Array([from, to])
	if not _cuts.has(axis):
		var h: Dictionary = track.real["hills"]
		var all := PackedFloat32Array()
		for i in h[axis].size() - 1:
			var a: float = h[axis][i] + h["h" + axis][i] + h["level"]
			var b: float = h[axis][i + 1] - h["h" + axis][i + 1] - h["level"]
			for k in 5:
				all.append(a + h["round"] * k / 4.0)
			for k in 5:
				all.append(b - h["round"] * (4 - k) / 4.0)
		_cuts[axis] = all
	var out := PackedFloat32Array([from])
	for v: float in _cuts[axis]:
		if v > from + 0.05 and v < to - 0.05:
			out.append(v)
	out.append(to)
	return out


## A line on the ground, cut where the ground bends.
func _bends(a: Vector3, c: Vector3) -> Array[Vector3]:
	var shares := PackedFloat32Array([0.0, 1.0])
	if absf(c.x - a.x) > 1.0:
		for v in _splits("x", minf(a.x, c.x), maxf(a.x, c.x)):
			shares.append((v - a.x) / (c.x - a.x))
	if absf(c.z - a.z) > 1.0:
		for v in _splits("z", minf(a.z, c.z), maxf(a.z, c.z)):
			shares.append((v - a.z) / (c.z - a.z))
	shares.sort()
	var out: Array[Vector3] = []
	var last := -1.0
	for t in shares:
		if t - last > 0.0001:
			var p := a.lerp(c, t)
			out.append(p + UP * _land(p.x, p.z))
			last = t
	return out


## A flat piece laid over the hills.
func _drape(x0: float, z0: float, x1: float, z1: float, lift: float, tone: Color) -> void:
	var xs := _splits("x", x0, x1)
	var zs := _splits("z", z0, z1)
	for i in xs.size() - 1:
		for k in zs.size() - 1:
			var p: Array[Vector3] = []
			for v: Vector2 in [Vector2(xs[i], zs[k]), Vector2(xs[i + 1], zs[k]), Vector2(xs[i + 1], zs[k + 1]), Vector2(xs[i], zs[k + 1])]:
				p.append(Vector3(v.x, _land(v.x, v.y) + lift, v.y))
			var up := (p[2] - p[0]).cross(p[1] - p[3]).normalized()
			_face(p, up * signf(up.y), tone)


func _flat_box(r: Array, y: float, tone: Color, by := 60.0) -> void:
	var x: float = r[0]
	while x < r[2]:
		var next := minf(x + by, r[2])
		_face([Vector3(x, y, r[1]), Vector3(next, y, r[1]), Vector3(next, y, r[3]), Vector3(x, y, r[3])], UP, tone)
		x = next


func _build_ground() -> void:
	if track.real.has("mesh") or track.real.has("ground"):
		super()
		return
	_dirty()
	_flat_box([-1500, -1500, 1500, 1500], -0.35, GRASS, 300.0)
	_drape(track.real["town"][0], 40.0, track.real["town"][2], track.real["town"][1], -0.1, GRASS)
	for s: Array in track.real["slopes"]:
		var p := _spots(s)
		_face(p, (p[1] - p[0]).cross(p[3] - p[0]).normalized() * signf((p[1] - p[0]).cross(p[3] - p[0]).y), EARTH)
	_finish()


static func _spots(flat: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(0, flat.size(), 3):
		out.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	return out


func _build_road() -> void:
	if track.real.has("ground"):
		_grow_streets()
	elif track.real.has("mesh"):
		_lay_mesh()
	else:
		_lay_town()
	_paint_lines()


var _streets: CityGround


## A real neighbourhood: streets built here from their middle lines and widths, or taken as they were built last time.
func _grow_streets() -> void:
	var region: String = track.city.get("region", "america")
	var store := StreetStore.new(track.real, region)
	_streets = store.take_over()
	var parts := store.recall()
	if parts.is_empty():
		if _streets == null:
			_streets = CityGround.unpack(track.real["ground"])
			_streets.begin(true)
		_streets.work_all()
		parts = StreetStore.cut(_streets, StreetStore.shapes(track.real, region), true, Region.nature(region)[9])
		store.keep_later(get_tree(), parts, _streets.spots[CityGround.WATER])
	# A fresh one just for heights: all that building leaves behind takes up a lot of memory.
	_streets = CityGround.unpack(track.real["ground"])
	var paint := _street_paint()
	for part: Array in parts:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part[1])
		mesh.surface_set_material(0, paint)
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_lay_surface(CityGround.WATER, store.water)


func _headroom(a: Vector3, b: Vector3) -> bool:
	return _streets == null or minf(a.y - _streets.ground(Vector2(a.x, a.z)), b.y - _streets.ground(Vector2(b.x, b.z))) > 1.75


## The same as triangles made by tools/make_real_city.py.
func _lay_mesh() -> void:
	for part: Array in track.real["mesh"]:
		_lay_surface(part[0], PackedVector3Array(_spots(part.slice(1))))


func _lay_surface(kind: int, spots: PackedVector3Array) -> void:
	if kind == CityGround.WATER:
		if not spots.is_empty():
			var all := []
			all.resize(Mesh.ARRAY_MAX)
			all[Mesh.ARRAY_VERTEX] = spots
			var water := ArrayMesh.new()
			water.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
			var wet := ShaderMaterial.new()
			wet.shader = load("res://scripts/water.gdshader")
			water.surface_set_material(0, wet)
			SetPieces.add(self, water, Vector3.ZERO)
		return
	for from in range(0, spots.size(), 24000):
		_dirty()
		_add_surface(kind, spots.slice(from, from + 24000))
		_finish()


func _add_surface(kind: int, spots: PackedVector3Array, ups := PackedVector3Array()) -> void:
	const TONES := [ASPHALT, WALK, CURB, GRASS, Color(0.3, 0.29, 0.27)]
	_tool.set_color(TONES[kind])
	_tool.set_uv(Vector2(0, 1))
	for i in range(0, spots.size(), 3):
		var up := (spots[i + 1] - spots[i]).cross(spots[i + 2] - spots[i]).normalized()
		if up == Vector3.ZERO:
			continue     # no area: it faces nowhere, which some graphics chips show as black boxes
		_tool.set_normal(up if up.y >= 0.0 else -up)
		for k in 3:
			if not ups.is_empty() and ups[i + k] != Vector3.ZERO:
				_tool.set_normal(ups[i + k])
			_tool.add_vertex(spots[i + k])


func _lay_town() -> void:
	_dirty()
	var t: Array = track.real["town"]
	_drape(t[0], t[1], t[2], t[3], 0.0, ASPHALT)
	for r: Array in track.real["avenues"]:
		_drape(r[0], r[1], r[2], r[3], 0.0, ASPHALT)
	for strip: Array in track.real["strips"]:
		var p := _spots(strip.slice(1))
		var last := []
		for i in p.size():
			var way := p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]
			var out := Vector3(-way.z, 0, way.x).normalized() * float(strip[0])
			var now := [p[i] - out, p[i] + out]
			if i:
				_face([last[0], last[1], now[1], now[0]], UP, ASPHALT)
				if absf(absf(p[i].x) - 450.0) < 16.5 and p[i].y > 3.0:
					# The underside, where an avenue passes below.
					var low := UP * 1.1
					_face([last[0] - low, last[1] - low, now[1] - low, now[0] - low], Vector3.DOWN, CONCRETE * 0.6)
					for s in 2:
						_face([last[s] - low, last[s], now[s], now[s] - low], out.normalized() * (s * 2 - 1), CONCRETE)
			last = now
	_flat_box([-900, -16.6, 900, -11.4], 6.96, EARTH)
	for x: float in track.real["bridges"]:
		for s: float in [-1.0, 1.0]:
			# The walls that hold up the ends of the bridge.
			var w := x + s * 13.5
			_face([Vector3(w, -0.4, -52.5), Vector3(w, 6.9, -40.8), Vector3(w, 6.9, 12.8), Vector3(w, -0.4, 24.5)], Vector3(-s, 0, 0), CONCRETE * 0.85)
	for b: Array in track.real["blocks"]:
		var ring: Array[Vector3] = []
		for i in range(1, b.size(), 2):
			ring.append(Vector3(b[i], 0.1, b[i + 1]))
		var low := Vector3(INF, 0, INF)
		var high := -low
		for p in ring:
			low = low.min(p)
			high = high.max(p)
		var r := ring[0].distance_to(ring[4]) / sqrt(2.0)
		_drape(low.x + r, low.z, high.x - r, high.z, 0.1, WALK)
		_drape(low.x, low.z + r, low.x + r, high.z - r, 0.1, WALK)
		_drape(high.x - r, low.z + r, high.x, high.z - r, 0.1, WALK)
		var center := (low + high) / 2.0
		for corner in 4:
			# The rounded corners.
			var fan: Array = ring.slice(corner * 5, corner * 5 + 5)
			var middle := Vector3(high.x - r if corner in [0, 3] else low.x + r, 0.1, high.z - r if corner < 2 else low.z + r)
			_face(([middle] + fan).map(func(p: Vector3) -> Vector3: return p + UP * _land(p.x, p.z)), UP, WALK)
		if b[0] == 0 and high.x - low.x > 8.0 and high.z - low.z > 8.0:
			_drape(low.x + 3.1, low.z + 3.1, high.x - 3.1, high.z - 3.1, 0.13, GRASS)
		for i in ring.size():
			var line := _bends(ring[i], ring[(i + 1) % ring.size()])
			for k in line.size() - 1:
				var a := line[k]
				var c := line[k + 1]
				var out := Vector3(c.z - a.z, 0, a.x - c.x).normalized()
				if out.dot(a - center) < 0.0:
					out = -out
				_face([a, c, c - UP * 0.12, a - UP * 0.12], out, CURB)
				_face([a, c, c - out * 0.22, a - out * 0.22], UP, CURB, 1.0)
	_finish()


func _paint_lines() -> void:
	_dirty()
	var yellow := Region.yellow_lines(track.city.get("region", "america"))
	var many := 0
	var own := not track.real.has("ground")      # grown streets come with their paint
	for l: Array in track.real["lines"] if own else []:
		var a := Vector3(l[2], l[3] + 0.03, l[4])
		var c := Vector3(l[5], l[6] + 0.03, l[7])
		var side := Vector3(-(c.z - a.z), 0, c.x - a.x).normalized() * float(l[1]) / 2.0
		var line := _bends(a, c)
		for k in line.size() - 1:
			_face([line[k] - side, line[k + 1] - side, line[k + 1] + side, line[k] + side], UP, [PAINT_WHITE, PAINT_YELLOW if yellow else PAINT_WHITE, RAILS, PAINT_BLUE, PAINT_YELLOW][int(l[0])], 1.0, 0.0)
		many += 1
		if many % 700 == 0:
			_finish()
			_dirty()
	for f: Array in track.real["faces"] if own else []:
		var p := _spots(f.slice(1))
		_face(p.map(func(v: Vector3) -> Vector3: return v + UP * (0.03 + _land(v.x, v.z))), UP, PAINT_WHITE, 1.0, 0.0)
	# The start line, right across the freeway.
	var start := track.start + 1.2
	for k in 28:
		for row in 2:
			var a := track.point_at(start) + track.right_at(start) * (k - 14) * 0.8 + UP * 0.04
			var ahead := Vector3(0.8, 0, 0)
			var p := a + ahead * (row - 1)
			_face([p, p + ahead, p + ahead + track.right_at(start) * 0.8, p + track.right_at(start) * 0.8], UP, Color(0.9, 0.9, 0.9) if (k + row) % 2 else Color(0.03, 0.03, 0.03), 1.0, 0.0)
	_finish()


## Concrete along the freeway and its ramps, and low fences between buildings in town.
func _build_walls() -> void:
	_dirty()
	for flat: Array in track.real.get("rails", []):
		var p := _spots(flat)
		for i in p.size() - 1:
			var out := Vector3(-(p[i + 1].z - p[i].z), 0, p[i + 1].x - p[i].x).normalized() * 0.16
			var top := UP * RAIL
			for s: float in [-1.0, 1.0]:
				_face([p[i] + out * s * 1.7, p[i + 1] + out * s * 1.7, p[i + 1] + out * s + top, p[i] + out * s + top], out.normalized() * s, CONCRETE)
			_face([p[i] - out + top, p[i + 1] - out + top, p[i + 1] + out + top, p[i] + out + top], UP, CONCRETE * 1.15)
	for f: Array in track.real.get("walls", []):
		var a := Vector3(f[0], f[1], f[2])
		var c := Vector3(f[3], f[4], f[5])
		var out := Vector3(-(c.z - a.z), 0, c.x - a.x).normalized() * 0.14
		for s: float in [-1.0, 1.0]:
			_face([a + out * s - UP * 0.3, c + out * s - UP * 0.3, c + out * s + UP, a + out * s + UP], out.normalized() * s, Color(0.55, 0.5, 0.43))
		_face([a - out + UP, c - out + UP, c + out + UP, a + out + UP], UP, CURB)
	_build_guards()
	_build_woods()
	_build_stones()
	_build_rocks()
	for f: Array in track.real.get("fences", []):
		var line := _bends(Vector3(f[0], 0.1, f[1]), Vector3(f[2], 0.1, f[3]))
		for k in line.size() - 1:
			var a := line[k]
			var c := line[k + 1]
			var out := Vector3(-(c.z - a.z), 0, c.x - a.x).normalized() * 0.12
			for s: float in [-1.0, 1.0]:
				_face([a + out * s, c + out * s, c + out * s + UP * 0.9, a + out * s + UP * 0.9], out.normalized() * s, Color(0.4, 0.2, 0.14))
			_face([a - out + UP * 0.9, c - out + UP * 0.9, c + out + UP * 0.9, a + out + UP * 0.9], UP, CURB)
	_finish(true)


## Wooden fences along country roads.
func _build_woods() -> void:
	var wood: Color = Lands.of(track.city).get("wood", CountryView.WOOD)
	var posts: Array[Transform3D] = []
	var many := 0
	for f: Array in track.real.get("woods", []):
		var a := Vector3(f[0], f[1], f[2])
		var c := Vector3(f[3], f[4], f[5])
		var ahead := Vector3(c.x - a.x, 0, c.z - a.z).normalized()
		var out := Vector3(ahead.z, 0, -ahead.x)
		for low: float in [0.42, 0.86]:
			for s: float in [0.0, 1.0]:
				var off := out * (0.08 * s)
				_face([a + off + UP * low, c + off + UP * low, c + off + UP * (low + 0.17), a + off + UP * (low + 0.17)], out if s else -out, wood, 0.0, 0.6)
			_face([a + UP * (low + 0.17), c + UP * (low + 0.17), c + out * 0.08 + UP * (low + 0.17), a + out * 0.08 + UP * (low + 0.17)], UP, wood * 1.4, 0.0, 0.6)
		var gaps := maxi(roundi(a.distance_to(c) / 2.6), 1)
		for k in gaps:
			posts.append(Transform3D(Basis(out, UP, -ahead), a.lerp(c, (k + 0.5) / gaps) + out * 0.14 + UP * 0.35))
		many += 1
		if many % 400 == 0:
			_finish(true)
			_dirty()
	if not posts.is_empty():
		var box := BoxMesh.new()
		box.size = Vector3(0.16, 1.5, 0.16)
		box.material = _flat_material(wood * 1.2)
		_multimesh(box, posts, Vector3.ZERO)


## Rows of rough rocks below hillsides, and the dry stone walls of old countries.
func _build_stones() -> void:
	var tone: Color = Lands.of(track.city)["rock"] * 0.85
	# The same spot looks the same from both pieces that meet there.
	var cut := func(p: Vector3, out: Vector3) -> Array:
		var seed := hash(Vector2i(roundi(p.x * 4.0), roundi(p.z * 4.0)))
		var high := 0.55 + 0.6 * _luck(seed, 1)
		var back := (_luck(seed, 2) - 0.5) * 0.3
		return [p + out * (back - 0.35) - UP * 0.3, p + out * (back - 0.22) + UP * high * 0.8, p + out * (back + 0.2) + UP * high, p + out * (back + 0.6) - UP * 0.3]
	var many := 0
	for f: Array in track.real.get("stones", []):
		var a := Vector3(f[0], f[1], f[2])
		var c := Vector3(f[3], f[4], f[5])
		var out := Vector3(c.z - a.z, 0, -(c.x - a.x)).normalized()
		var parts := maxi(roundi(a.distance_to(c) / 1.3), 1)
		var last: Array = cut.call(a, out)
		for k in parts:
			var next: Array = cut.call(a.lerp(c, (k + 1.0) / parts), out)
			for s in 3:
				for three: Array in [[last[s], next[s], next[s + 1]], [last[s], next[s + 1], last[s + 1]]]:
					var up: Vector3 = (three[1] - three[0]).cross(three[2] - three[0]).normalized()
					if up.dot([-out, UP, out][s] + UP * 0.2) < 0.0:
						up = -up
					_face(three, up, tone * (0.75 + 0.45 * _luck(hash(three[0]), s)), 0.0, 1.0)
			last = next
		many += 1
		if many % 400 == 0:
			_finish(true)
			_dirty()


## Steel guard rails beside drops and along freeways.
func _build_guards() -> void:
	var posts: Array[Transform3D] = []
	for f: Array in track.real.get("guards", []):
		var a := Vector3(f[0], f[1], f[2])
		var c := Vector3(f[3], f[4], f[5])
		var ahead := Vector3(c.x - a.x, 0, c.z - a.z).normalized()
		var out := Vector3(ahead.z, 0, -ahead.x)      # away from the road
		for part: Array in [[0.38, 0.1, 0.54, 0.0], [0.54, 0.0, 0.66, 0.1], [0.66, 0.1, 0.82, 0.0]]:
			for s: float in [-1.0, 1.0]:
				var thick := out * (0.05 if s > 0.0 else 0.0)
				_face([a + out * part[1] + thick + UP * part[0], c + out * part[1] + thick + UP * part[0], c + out * part[3] + thick + UP * part[2], a + out * part[3] + thick + UP * part[2]], (out * s + UP * (0.5 if part[1] < part[3] else -0.5) * -s).normalized(), CountryView.STEEL, 0.0, 0.3)
		_face([a + UP * 0.82, c + UP * 0.82, c + out * 0.14 + UP * 0.82, a + out * 0.14 + UP * 0.82], UP, CountryView.STEEL * 1.2, 0.0, 0.3)
		# The side of the road, for whoever sees it from further down.
		_face([a + out * 0.3 + UP * 0.02, c + out * 0.3 + UP * 0.02, c + out * 0.5 - UP * 1.6, a + out * 0.5 - UP * 1.6], out, EARTH)
		var long := a.distance_to(c)
		for k in maxi(roundi(long / 2.5), 1):
			posts.append(Transform3D(Basis(out, UP, -ahead), a.lerp(c, (k + 0.5) / maxi(roundi(long / 2.5), 1)) + out * 0.16 + UP * 0.25))
	if not posts.is_empty():
		var box := BoxMesh.new()
		box.size = Vector3(0.12, 1.1, 0.14)
		box.material = _flat_material(CountryView.STEEL * 0.8)
		_multimesh(box, posts, Vector3.ZERO)


## Rock where the road cuts into a hillside: steep and uneven, with grass from its top edge on up the hill.
func _build_rocks() -> void:
	const WIDE := 12      # numbers for each spot along a face
	const STEPS: Array[float] = [0.35, 1.0, 1.9, 3.0]
	var tone: Color = Lands.of(track.city)["rock"] * 0.72
	var turf: Color = GRASS if not track.real["ground"].get("dressed", 0) else Region.nature(track.city.get("region", ""))[9]
	for f: Array in track.real.get("rocks", []):
		# Twice as many spots as the builder knows, so the face can be rough.
		var spots: Array = []
		for k in f.size() / WIDE:
			var n: Array = f.slice(k * WIDE, k * WIDE + WIDE)
			if k:
				var l: Array = spots[-1]
				spots.append(range(WIDE).map(func(m: int) -> float: return (float(l[m]) + float(n[m])) / 2.0))
			spots.append(n)
		var rows: Array = []
		for n: Array in spots:
			var foot := Vector3(n[0], n[1], n[2])
			var out := Vector3(n[3], 0, n[4]).normalized()
			var seed := hash(Vector2i(roundi(foot.x * 3.0), roundi(foot.z * 3.0)))
			var high: float = n[5]
			var rough := minf(high * 0.16, 0.75)
			var line: Array = [foot + out * 0.3 - UP * 0.4]
			# Ledges, each a bit farther back than the one below, some of them leaning out.
			for s in 6:
				var share := s / 5.0
				var back := lerpf(0.4, 2.9, pow(share, 1.4)) + ((_luck(seed, s) - 0.35) * rough * 1.5 if s else 0.0)
				var up := high * sin(share * PI / 2.0) + ((_luck(seed, s + 9) - 0.5) * rough if s else 0.0)
				var land := 0.0
				for m in 3:
					if back >= STEPS[m]:
						land = lerpf(n[8 + m], n[9 + m], clampf((back - STEPS[m]) / (STEPS[m + 1] - STEPS[m]), 0.0, 1.0))
				line.append(foot + out * back + UP * maxf(up, land + 0.16))
			line.append(foot + out * float(n[6]) + UP * (float(n[7]) + 0.1 - (1.0 - clampf(high, 0.0, 1.0)) * 0.3))
			rows.append(line)
		for k in rows.size() - 1:
			var toward := -Vector3(spots[k][3], 0, spots[k][4])
			for s in 7:
				# The long way across goes either way, or the face would look woven.
				var turned := _luck(k, s) < 0.5
				var threes: Array = [[rows[k][s], rows[k + 1][s], rows[k + 1][s + 1]], [rows[k][s], rows[k + 1][s + 1], rows[k][s + 1]]] if turned else [[rows[k][s], rows[k + 1][s], rows[k][s + 1]], [rows[k + 1][s], rows[k + 1][s + 1], rows[k][s + 1]]]
				for m in 2:
					var three: Array = threes[m]
					var up: Vector3 = (three[1] - three[0]).cross(three[2] - three[0]).normalized()
					if up.dot(UP * 0.3 + toward) < 0.0 if s < 6 else up.y < 0.0:
						up = -up
					_face(three, up, tone * (0.72 + 0.5 * _luck(hash(three[0]), s * 2 + m)) if s < 6 else turf, 0.0, 1.0)
			if k % 40 == 39:
				_finish()
				_dirty()


func _build_banks() -> void:
	pass


func _build_ends() -> void:
	pass


func _arch_reach() -> float:
	return track.real.get("arch", 13.0)


func _build_arrows() -> void:
	pass


func _build_extras() -> void:
	var trees := []
	for t: Array in track.city["trees"]:
		trees.append([t[0], t[1], 0.5 + float(t[2]) + _land(t[0], t[1]), t[3]])
	track.city["trees"] = trees
	_build_trees()
	_close_streets()
	_build_signals()
	_build_signs()
	for g: Array in track.real.get("gantries", []):
		var node := Node3D.new()
		node.basis = _facing(Vector3(-g[3], 0, -g[4]))
		node.position = Vector3(g[0], g[1], g[2])
		add_child(node)
		RoadSign.gantry(node, g[6], track.city.get("region", "america"), g[5])
	var cars: Array[Transform3D] = []
	var paints := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	const PAINTS: Array[Color] = [Color(0.92, 0.92, 0.94), Color(0.2, 0.22, 0.28), Color(0.75, 0.16, 0.16), Color(0.2, 0.4, 0.75), Color(0.68, 0.7, 0.74), Color(0.95, 0.75, 0.15)]
	for c: Array in track.real["parked"]:
		if c.size() > 5:
			var way := Vector3(c[2], c[5], c[3]).normalized()
			var over := UP.cross(way).normalized()
			cars.append(Transform3D(Basis(over, way.cross(over), way), Vector3(c[0], c[4], c[1])))
			paints.append(PAINTS[rng.randi() % 6])
			continue
		var ahead := Vector3(c[2], _land(c[0] + c[2], c[1] + c[3]) - _land(c[0] - c[2], c[1] - c[3]), c[3])
		ahead = Vector3(c[2], ahead.y / 2.0, c[3]).normalized()
		var beside := UP.cross(ahead).normalized()
		cars.append(Transform3D(Basis(beside, ahead.cross(beside), ahead), Vector3(c[0], _land(c[0], c[1]), c[1])))
		paints.append(PAINTS[rng.randi() % 6])
	_build_parked(cars, paints)
	_build_crowd(_turned(track.real["crowds"]))
	_stamp(Roadside.make("lamp", _dark()), _turned(track.real["lamps"]), false, 220.0)
	var spots := {}
	for p: Array in track.real["props"]:
		if not spots.has(p[0]):
			spots[p[0]] = [] as Array[Transform3D]
		spots[p[0]].append(Transform3D(Basis(UP, p[3]), Vector3(p[1], 0.1 + (p[4] if p.size() > 4 else _land(p[1], p[2])), p[2])))
	for kind: String in spots:
		_stamp(Roadside.make(kind, _dark()), spots[kind], false, 160.0)
	_build_country()
	var stand := {}
	for m: Array in track.real.get("monuments", []):
		if not stand.has(m[0]):
			stand[m[0]] = [] as Array[Transform3D]
		stand[m[0]].append(Transform3D(Basis(UP, m[4]).scaled(Vector3.ONE * float(m[5])), Vector3(m[1], m[3], m[2])))
	for kind: String in stand:
		_stamp(Roadside.make(kind, _dark()), stand[kind])
	# Life goes on over on the other side of the freeway.
	for k in 14 if track.real.has("strips") else 0:
		var car := Node3D.new()
		add_child(car)
		var before := get_child_count()
		_build_parked([Transform3D(Basis(UP, -PI / 2.0), Vector3.ZERO)], PackedColorArray([PAINTS[k % 6]]))
		for node in get_children().slice(before):
			node.reparent(car, false)
		car.position = Vector3(-850.0 + k * 122.0 + rng.randf_range(-30.0, 30.0), 7.02, -28.0 + (k % 4 - 1.5) * 4.8)
		car.set_meta("pace", 24.0 + (k % 4) * 1.5)
		_traffic.append(car)
	if track.city.has("sea"):
		var water := PlaneMesh.new()
		water.size = Vector2(5000, 5000)
		var wet := ShaderMaterial.new()
		wet.shader = load("res://scripts/water.gdshader")
		water.material = wet
		SetPieces.add(self, water, Vector3(track.centers[0].x, track.city["sea"], track.centers[0].z))
	_build_horizon()
	_build_birds()
	_build_tunnels()
	_build_great()


## Farms, plants and power lines out of town.
func _build_country() -> void:
	var region: String = track.city.get("region", "")
	if Region.kit(region).has("wild") and Region.root(region) in ["anatolia", "savanna", "southwest"]:
		_fly_balloons(18 if region == "cappadocia" else 5)
	var spots := {}
	for p: Array in track.real.get("country", []):
		if not spots.has(p[0]):
			spots[p[0]] = [] as Array[Transform3D]
		spots[p[0]].append(Transform3D(Basis(UP, p[3]).scaled(Vector3.ONE * float(p[5])), Vector3(p[1], p[4], p[2])))
	var poles: Array[Transform3D] = []
	var wires: Array[Transform3D] = []
	for p: Array in track.real.get("poles", []):
		poles.append(Transform3D(Basis(UP, p[3]), Vector3(p[0], p[1], p[2])))
		if poles.size() > 1 and poles[-2].origin.distance_to(poles[-1].origin) < 60.0:
			wires.append_array(Details.sagging(poles[-2], poles[-1]))
	if not poles.is_empty():
		spots["pole"] = poles
	var nature := Region.nature(track.city.get("region", ""))
	for kind: String in spots:
		_strew(kind, spots[kind], nature)
	_string_wires(wires)


## The famous bridges the race crosses: [from, to, color, how tall, whether it's an arch].
func _build_great() -> void:
	for g: Array in track.real.get("great", []):
		var paint := Color(g[2][0], g[2][1], g[2][2])
		if int(g[4]):
			_build_steel_arch(g[0], g[1], paint)
		else:
			_suspend(g[0], g[1], paint, float(g[3]) * 1.25)


## An arch of steel lattice on both sides, the road hanging from it, between four stone towers. Like Sydney's.
func _build_steel_arch(from: float, to: float, paint: Color) -> void:
	const PANELS := 28
	var x := track.half_width + track.verge + 2.2
	var bars: Array[Transform3D] = []
	var bar := func(a: Vector3, b: Vector3, thick: float) -> void:
		var way := (b - a).normalized()
		bars.append(Transform3D(Basis.looking_at(b - a, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT).scaled_local(Vector3(thick, thick, a.distance_to(b))), (a + b) / 2.0))
	var low := func(u: float) -> float: return lerpf(64.0, -38.0, u * u)     # u is -1 at one end and 1 at the other
	var high := func(u: float) -> float: return lerpf(82.0, 18.0, u * u)
	var rows := []
	# The steel is straight and level where the road beneath isn't quite.
	var a := track.point_at(from)
	var b := track.point_at(to)
	for i in PANELS + 1:
		var u := 2.0 * i / PANELS - 1.0
		var d := lerpf(from, to, float(i) / PANELS)
		var road := track.point_at(d)
		var right := track.right_at(d)
		right.y = 0.0
		right = right.normalized()
		var level := lerpf(a.y, b.y, float(i) / PANELS)
		var row := []
		for side: float in [-1.0, 1.0]:
			var p := road + right * side * x
			row.append([Vector3(p.x, level + low.call(u), p.z), Vector3(p.x, level + high.call(u), p.z), Vector3(p.x, road.y - 0.5, p.z)])
		rows.append(row)
	for i in PANELS + 1:
		for side in 2:
			var here: Array = rows[i][side]
			bar.call(here[0], here[1], 0.9)
			if here[0].y > here[2].y + 1.0:
				bar.call(here[2], here[0], 0.35)
			if i < PANELS:
				var next: Array = rows[i + 1][side]
				bar.call(here[0], next[0], 1.7)
				bar.call(here[1], next[1], 1.5)
				bar.call(here[0 if i < PANELS / 2 else 1], next[1 if i < PANELS / 2 else 0], 0.7)
		for k in 2:
			if rows[i][0][k].y > rows[i][0][2].y + 9.0:
				bar.call(rows[i][0][k], rows[i][1][k], 0.8)
				if i < PANELS and rows[i + 1][0][k].y > rows[i + 1][0][2].y + 9.0:
					bar.call(rows[i][0][k], rows[i + 1][1][k], 0.5)
	var steel := BoxMesh.new()
	steel.material = _flat_material(paint, 0.1)
	_multimesh(steel, bars, Vector3.ZERO)
	var stone := _flat_material(Color(0.72, 0.66, 0.56), 0.1)
	for d: float in [from - 7.0, to + 7.0]:
		var node := Node3D.new()
		node.transform = Transform3D(_facing(track.right_at(d).cross(Vector3.UP) * Vector3(1, 0, 1)), track.point_at(d))
		add_child(node)
		for side: float in [-1.0, 1.0]:
			_box(node, Vector3(8.0, 60.0, 12.0), Vector3(side * (x + 4.5), -22.0, 0), stone)
			_box(node, Vector3(6.6, 30.0, 10.0), Vector3(side * (x + 4.5), 21.0, 0), stone)
			_box(node, Vector3(7.4, 1.6, 10.8), Vector3(side * (x + 4.5), 34.0, 0), stone)
			_box(node, Vector3(5.0, 3.0, 8.0), Vector3(side * (x + 4.5), 36.0, 0), stone)


## Walls, roof and lamps where the race runs through tunnels. The city's streets bring everything else.
func _build_tunnels() -> void:
	for t: Array in track.city.get("spans", []):
		if int(t[2]) > RoadNet.TUNNEL:
			_build_tunnel(t[0] * track.length, t[1] * track.length)


func _process(dt: float) -> void:
	super(dt)
	for car in _traffic:
		car.position.x -= dt * float(car.get_meta("pace"))
		if car.position.x < -860.0:
			car.position.x += 1720.0


## Standing here, facing the other way from this direction: toward the race.
func _turned(list: Array) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for p: Array in list:
		out.append(Transform3D(_facing(Vector3(-p[2], 0, -p[3])), Vector3(p[0], p[4] if p.size() > 4 else _land(p[0], p[1]), p[1])))
	return out


## Striped barricades across the streets the race doesn't take, with arrows where it turns.
func _close_streets() -> void:
	var boards: Array[Transform3D] = []
	var colors := PackedColorArray()
	var arrows := {1.0: [] as Array[Transform3D], -1.0: [] as Array[Transform3D]}
	for c: Array in track.real["closures"]:
		var at := Transform3D(_facing(Vector3(-c[3], 0, -c[4])), Vector3(c[0], c[1], c[2]))
		var wide: float = c[5]
		# The boards lean with the street, so those side by side meet. The posts stay upright.
		var rise := UP * _slope_across(at, wide)
		at.basis.x += rise
		var count := roundi(wide / 0.62)
		for row in 2:
			for k in count:
				boards.append(at.translated_local(Vector3((k + 0.5) / count * wide - wide / 2.0, 0.5 + row * 0.5, 0)).scaled_local(Vector3(wide / count, 0.32, 0.1)))
				colors.append(Color(0.95, 0.35, 0.1) if (k + row) % 2 else Color(0.95, 0.95, 0.92))
		var gaps := maxi(roundi(wide / 3.0), 1)
		for k in gaps + 1 if wide > 0.0 else 0:
			boards.append(at.translated_local(Vector3(k * wide / gaps - wide / 2.0, 0.6, -0.1)).scaled_local(Vector3(0.12, 1.2, 0.12)))
			colors.append(Color(0.85, 0.85, 0.85))
		if c[6] != 0:
			arrows[float(c[6])].append(at.translated_local(UP * 2.2))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_colored(BoxMesh.new(), boards, colors, paint)
	for way: float in arrows:
		var quad := QuadMesh.new()
		quad.size = Vector2(6.2, 1.8)
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/chevron.gdshader")
		m.set_shader_parameter("way", way)
		quad.material = m
		_multimesh(quad, arrows[way], Vector3.ZERO)


## How much the street climbs along a barricade, for each meter.
func _slope_across(at: Transform3D, wide: float) -> float:
	if _streets == null or wide < 1.0:
		return 0.0
	var half := Vector2(at.basis.x.x, at.basis.x.z) * (wide / 2.0 - 0.3)
	var middle := Vector2(at.origin.x, at.origin.z)
	return clampf((_streets.ground(middle + half) - _streets.ground(middle - half)) / half.length() / 2.0, -0.35, 0.35)


## Traffic lights at the crossings, with the name of the street that crosses, the way that part of the world has them.
func _build_signals() -> void:
	var region: String = track.city.get("region", "america")
	var family := Region.root(region)
	var america := family in ["america", "mountainwest", "southwest", "pacificcoast"]
	var arms := america or family in ["latin", "eastasia", "oceania"]
	var hand := -1.0 if Region.roads(region)["left"] else 1.0     # they stand on the side people drive on
	var steel := SetPieces.paint(Color(0.32, 0.34, 0.36) if arms else Color(0.13, 0.13, 0.15), 0.1)
	var case := SetPieces.paint(Color(0.85, 0.6, 0.08) if america else Color(0.62, 0.65, 0.66) if family == "eastasia" else Color(0.05, 0.05, 0.06), 0.2)
	for s: Array in track.real["signals"]:
		var node := Node3D.new()
		node.transform = Transform3D(_facing(Vector3(-s[2], 0, -s[3])), Vector3(s[0], 0.1 + (s[6] if s.size() > 6 else _land(s[0], s[1])), s[1]))
		add_child(node)
		var reach: float = s[4]
		if not arms:
			# On a post at the curb, as in Europe.
			SetPieces.box(node, Vector3(0.16, 4.3, 0.16), Vector3(0, 2.15, 0), steel)
			_lights(node, Vector3(-0.42 * hand, 3.5, 0.1), false, case)
			_name_plate(node, s[5], Vector3(0.1, 4.75, 0.1), region, family)
			continue
		SetPieces.box(node, Vector3(0.26, 6.6, 0.26), Vector3(0, 3.3, 0), steel)
		SetPieces.box(node, Vector3(reach, 0.18, 0.18), Vector3(-reach / 2.0 * hand, 6.3, 0), steel)
		for x: float in [reach - 0.6, reach * 0.5] if america else [reach - 1.0]:
			_lights(node, Vector3(-x * hand, 5.9, 0.15), family == "eastasia", case)
		if america:
			SetPieces.box(node, Vector3(3.2, 0.72, 0.08), Vector3(-2.1, 5.75, 0.2), SetPieces.paint(RoadSign.color(region, false), 0.4))
			_write(node, s[5], Vector3(-2.1, 5.75, 0.26), 3.0, Color.WHITE)
		else:
			_name_plate(node, s[5], Vector3(-2.3 * hand, 5.72, 0.16), region, family)


## Red, yellow and green, on top of each other or side by side.
func _lights(node: Node3D, at: Vector3, flat: bool, case: Material) -> void:
	SetPieces.box(node, Vector3(1.7, 0.6, 0.4) if flat else Vector3(0.6, 1.7, 0.4), at, case)
	for k in 3:
		var off := Vector3((k - 1) * -0.52, 0, 0.23) if flat else Vector3(0, 0.52 - k * 0.52, 0.23)
		SetPieces.box(node, Vector3(0.38, 0.38, 0.1), at + off, SetPieces.paint(Color(0.1, 1.0, 0.35), 1.6) if k == 2 else SetPieces.paint([Color(0.3, 0.05, 0.04), Color(0.32, 0.22, 0.03)][k], 0.0))


## Plate, letters and rim of street names: by place first, then by family.
const PLATES := {
	"london": [Color(0.93, 0.93, 0.9), Color(0.05, 0.05, 0.06), Color(0.05, 0.05, 0.06)], "britain": [Color(0.93, 0.93, 0.9), Color(0.05, 0.05, 0.06), Color(0.05, 0.05, 0.06)],
	"paris": [Color(0.03, 0.1, 0.42), Color.WHITE, Color(0.02, 0.28, 0.16)], "rome": [Color(0.86, 0.84, 0.78), Color(0.12, 0.11, 0.1), Color(0.55, 0.52, 0.46)],
	"portugal": [Color(0.92, 0.93, 0.95), Color(0.05, 0.14, 0.45), Color(0.05, 0.14, 0.45)], "spain": [Color(0.92, 0.92, 0.9), Color(0.05, 0.14, 0.45), Color(0.05, 0.14, 0.45)],
}


func _name_plate(node: Node3D, said: String, at: Vector3, region: String, family: String) -> void:
	var look: Array = PLATES.get(region, PLATES.get(family, [Color(0.03, 0.12, 0.45), Color.WHITE, Color(0.85, 0.86, 0.88)]))
	var wide := clampf(said.length() * 0.2 + 0.5, 1.7, 3.4)
	SetPieces.box(node, Vector3(wide + 0.12, 0.72, 0.06), at, SetPieces.paint(look[2], 0.2))
	SetPieces.box(node, Vector3(wide, 0.6, 0.08), at + Vector3(0, 0, 0.02), SetPieces.paint(look[0], 0.35))
	_write(node, said, at + Vector3(0, 0, 0.08), wide - 0.2, look[1])


func _write(node: Node3D, said: String, at: Vector3, wide: float, tint: Color) -> void:
	var name := Label3D.new()
	name.text = said
	name.font = RoadSign.font()
	name.font_size = 96
	name.outline_size = 0
	name.modulate = tint
	name.pixel_size = minf(0.0046, wide / maxf(RoadSign.font().get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x, 1.0))
	name.position = at
	node.add_child(name)
