class_name Forest
extends RefCounted
## Thick forest that stays cheap. Three layers, each simpler than the one in front of it:
## slim tall trees along the road, rounded clumps of treetops behind them, and over the hills beyond one bumpy
## surface at the height of the treetops. How thick it is comes from city.forest, a byte per ground cell.

const NEAR := 23.0           ## from the middle of the road: here the clumps begin
const FAR := 62.0            ## and here only the surface is left
const APART := 6.4           ## between clumps
const TALL := 12.0           ## height of the treetops
const BLOCK := 20            ## ground cells along a side of each piece of the surface
const CHANCE: Array[float] = [0.0, 0.2, 0.55, 0.85, 1.0]

var _view: CountryView
var _track: Track
var _land: Dictionary
var _g: Dictionary
var _cover: PackedByteArray
var _away := PackedFloat32Array()
var _cols := 0
var _cell := 1.0
var _rng := RandomNumberGenerator.new()
var _paint := ShaderMaterial.new()
var _kept := {}              ## 3 m squares where nothing may stand


static func grow(view: CountryView) -> void:
	var f := Forest.new()
	f._view = view
	f._track = view.track
	f._land = Lands.of(view.track.city)
	f._g = view.track.city["ground"]
	f._cover = Marshalls.base64_to_raw(view.track.city["forest"])
	f._cols = int(f._g["cols"])
	f._cell = float(f._g["cell"])
	f._rng.seed = 11
	f._paint.shader = load("res://scripts/forest.gdshader")
	f._clear_streets()
	f._measure()
	f._line_road()
	f._clump()
	f._roof()


func _id(x: float, z: float) -> int:
	var c := roundi((x - float(_g["x"])) / _cell)
	var id := roundi((z - float(_g["z"])) / _cell) * _cols + c
	return id if c >= 0 and c < _cols and id >= 0 and id < _cover.size() else -1


func _thick(x: float, z: float) -> int:
	var id := _id(x, z)
	return _cover[id] if id >= 0 else 0


## Side roads run through the woods in a clearing, instead of under the treetops.
func _clear_streets() -> void:
	if _view._side == null:
		return
	for road in _view._side.roads:
		for i in range(1, road.spots.size()):
			var a := road.spots[i - 1]
			var b := road.spots[i]
			var room := road.half[i] + _cell * 0.5 + 2.0
			var steps := maxi(ceili(a.distance_to(b) / (_cell * 0.7)), 1)
			for k in steps + 1:
				var p := a.lerp(b, float(k) / steps)
				for dx: float in [-room, 0.0, room]:
					for dz: float in [-room, 0.0, room]:
						var id := _id(p.x + dx, p.z + dz)
						if id >= 0:
							_cover[id] = 0


## How far every ground cell is from the middle of the road, up to about 80 m.
func _measure() -> void:
	_away.resize(_cover.size())
	_away.fill(999.0)
	var rows := _cover.size() / _cols
	var reach := ceili(80.0 / _cell)
	for i in range(0, _track.size(), 3):
		var c := _track.centers[i]
		var mc := roundi((c.x - float(_g["x"])) / _cell)
		var mr := roundi((c.z - float(_g["z"])) / _cell)
		for r in range(maxi(mr - reach, 0), mini(mr + reach + 1, rows)):
			var dz := float(_g["z"]) + r * _cell - c.z
			for k in range(maxi(mc - reach, 0), mini(mc + reach + 1, _cols)):
				var dx := float(_g["x"]) + k * _cell - c.x
				_away[r * _cols + k] = minf(_away[r * _cols + k], sqrt(dx * dx + dz * dz))
	for p: Array in _track.city.get("props", []):
		for dx in [-3.0, 0.0, 3.0]:
			for dz in [-3.0, 0.0, 3.0]:
				_kept[Vector2i(floori((float(p[1]) + dx) / 3.0), floori((float(p[3]) + dz) / 3.0))] = true


func _free(x: float, z: float) -> bool:
	# Beside one leg of a switchback can be the middle of the next one.
	return not _kept.has(Vector2i(floori(x / 3.0), floori(z / 3.0))) and not _view.hides_sign(x, z) and not _track.passes(Vector2(x, z), _track.half_width + _track.verge + 1.6)


func _tint() -> Color:
	var greens: Array = _land["greens"]
	var c: Color = greens[_rng.randi() % greens.size()]
	return c.darkened(_rng.randf() * 0.16)


## Trees you can see the trunks of, up to the barrier.
func _line_road() -> void:
	var spots := [[], [], []]
	var tones := [PackedColorArray(), PackedColorArray(), PackedColorArray()]
	var x := _track.half_width + _track.verge
	for side: float in [-1.0, 1.0]:
		var dist := 2.0
		while dist < _track.length - 2.0:
			dist += 5.2
			for row: float in [2.8, 7.6]:
				var d := clampf(dist + _rng.randf_range(-1.9, 1.9), 0.0, _track.length - 0.5)
				var i := mini(_track.dists.bsearch(d), _track.size() - 1)
				var out := row + _rng.randf_range(-0.7, 1.6)
				var at := _track.centers[i] + _track.rights[i] * side * (x + out)
				var thick := _thick(at.x, at.z)
				if _rng.randf() > CHANCE[thick] * (0.62 if row < 5.0 else 0.95) or not _free(at.x, at.z):
					continue
				at.y = _view.land_beside(i, side, out)
				if absf(at.y - _track.centers[i].y) > 16.0:
					continue
				var kind := 1 if _rng.randf() < float(_land["firs"]) else 0
				if row < 5.0 and _rng.randf() < 0.3:
					kind = 2
				spots[kind].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.0, 1.0, 1.0) * _rng.randf_range(0.82, 1.22) * float(_land["tall"])), at - Vector3.UP * 0.4))
				tones[kind].append(_tint() if kind != 2 else Color.WHITE.darkened(_rng.randf() * 0.2))
	for kind in 3:
		var list: Array[Transform3D] = []
		list.assign(spots[kind])
		if not list.is_empty():
			if kind == 2:
				_view._spread(_shrub(), list, 90.0, false, tones[kind], PackedColorArray(), _paint)
				continue
			_view._spread([_oak, _fir][kind].call(), list, 260.0, true, tones[kind], PackedColorArray(), _paint, [_far_oak, _far_fir][kind].call())


func _clump() -> void:
	var spots := [[], []]
	var tones := [PackedColorArray(), PackedColorArray()]
	var seen := {}
	var luck := RandomNumberGenerator.new()
	for i in range(0, _track.size(), 2):
		for side: float in [-1.0, 1.0]:
			for out in range(int(NEAR), int(FAR) + 1, 5):
				var p := _track.centers[i] + _track.rights[i] * side * out
				var key := Vector2i(floori(p.x / APART), floori(p.z / APART))
				if seen.has(key):
					continue
				seen[key] = true
				luck.seed = hash(key)
				var at := Vector3((key.x + luck.randf()) * APART, 0.0, (key.y + luck.randf()) * APART)
				var id := _id(at.x, at.z)
				if id < 0 or luck.randf() > CHANCE[_cover[id]] or _away[id] < NEAR - 3.0 or _view.hides_sign(at.x, at.z):
					continue
				at.y = Ground.height(_g, at.x, at.z)
				if at.y == Ground.NOWHERE:
					continue
				var kind := 1 if luck.randf() < float(_land["firs"]) else 0
				var wide := luck.randf_range(0.85, 1.2)
				spots[kind].append(Transform3D(Basis(Vector3.UP, luck.randf() * TAU).scaled(Vector3(wide, luck.randf_range(0.82, 1.18) * float(_land["tall"]), wide)), at - Vector3.UP))
				tones[kind].append(_tint())
	for kind in 2:
		var list: Array[Transform3D] = []
		list.assign(spots[kind])
		if not list.is_empty():
			_view._spread([_dome, _spire][kind].call(), list, 420.0, false, tones[kind], PackedColorArray(), _paint, [_far_dome, _far_spire][kind].call())


## One surface over everything further off.
func _roof() -> void:
	var rows := _cover.size() / _cols
	var h: Array = _g["h"]
	var drawn: Array = _g["g"]
	var noise := FastNoiseLite.new()
	noise.frequency = 0.045
	var tops := PackedVector3Array()
	var tones := PackedColorArray()
	var full := PackedByteArray()
	tops.resize(_cover.size())
	tones.resize(_cover.size())
	full.resize(_cover.size())
	var greens: Array = _land["greens"]
	for id in _cover.size():
		var x := float(_g["x"]) + (id % _cols) * _cell
		var z := float(_g["z"]) + (id / _cols) * _cell
		var here := _cover[id] >= 2 and _away[id] > FAR - 26.0
		full[id] = int(here)
		var bump := absf(noise.get_noise_2d(x * 3.1, z * 3.1)) * 9.0 + (id * 7919 % 13) * 0.18
		var up := (TALL * 0.72 + bump) * smoothstep(FAR - 26.0, FAR - 6.0, _away[id]) if here else 0.0
		tops[id] = Vector3(x + (id * 31 % 7 - 3) * 0.6, float(h[id]) + up - 1.5, z + (id * 17 % 7 - 3) * 0.6)
		var c: Color = greens[(id * 2654435 >> 5) % greens.size()]
		tones[id] = Color(0.48, 0.66, 0.35) * c * (0.6 + bump * 0.06)
	for r0 in range(0, rows - 1, BLOCK):
		for c0 in range(0, _cols - 1, BLOCK):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var any := false
			for r in range(r0, mini(r0 + BLOCK, rows - 1)):
				for c in range(c0, mini(c0 + BLOCK, _cols - 1)):
					var a := r * _cols + c
					if full[a] + full[a + 1] + full[a + _cols] + full[a + _cols + 1] == 0 or 3 in [int(drawn[a]), int(drawn[a + 1]), int(drawn[a + _cols]), int(drawn[a + _cols + 1])]:
						continue
					any = true
					for v: int in [a, a + 1, a + _cols, a + 1, a + _cols + 1, a + _cols]:
						st.set_color(tones[v])
						st.add_vertex(tops[v])
			if not any:
				continue
			st.index()
			st.generate_normals()
			var node := MeshInstance3D.new()
			node.mesh = st.commit()
			node.material_override = _paint
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_view.add_child(node)


# --- Shapes. Colors are multiplied by each one's tint, and get darker toward the ground.
class Shape:
	var st := SurfaceTool.new()

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func ball(at: Vector3, size: Vector3, dark: Color, light: Color, around := 7, rings := 4, from := 0.0) -> void:
		var spots := []
		for r in rings + 1:
			var a := lerpf(from, PI, float(r) / rings)      # 0 is the bottom
			var line := []
			for k in around + 1:
				var b := TAU * (k % around + 0.5 * (r % 2)) / around
				line.append(Vector3(sin(a) * cos(b), -cos(a), sin(a) * sin(b)))
			spots.append(line)
		for r in rings:
			for k in around:
				for v: Vector3 in [spots[r][k], spots[r][k + 1], spots[r + 1][k], spots[r][k + 1], spots[r + 1][k + 1], spots[r + 1][k]]:
					st.set_color(dark.lerp(light, clampf(v.y * 0.5 + 0.5, 0.0, 1.0)))
					st.set_normal((v / size).normalized())
					st.add_vertex(at + v * size)

	func cone(low: float, high: float, y: float, tall: float, dark: Color, light: Color, around := 6) -> void:
		for k in around:
			var a := Vector3(cos(TAU * k / around), 0, sin(TAU * k / around))
			var b := Vector3(cos(TAU * (k + 1) / around), 0, sin(TAU * (k + 1) / around))
			var up := (low - high) / tall
			for v: Array in [[a, 0], [b, 0], [a, 1], [b, 0], [b, 1], [a, 1]]:
				st.set_color(light if v[1] else dark)
				st.set_normal(((v[0] as Vector3) + Vector3.UP * up).normalized())
				st.add_vertex((v[0] as Vector3) * (high if v[1] else low) + Vector3.UP * (y + tall * v[1]))

	func done() -> ArrayMesh:
		st.index()
		return st.commit()


const BARK := Color(0.42, 0.32, 0.27)
const SHADE := Color(0.2, 0.36, 0.17)
const LEAF := Color(0.56, 0.76, 0.4)


func _oak() -> ArrayMesh:
	var s := Shape.new()
	s.cone(0.34, 0.2, 0.0, 7.0, BARK * 0.75, BARK, 5)
	s.ball(Vector3(0, 9.0, 0), Vector3(3.3, 3.3, 3.3), SHADE, LEAF * 0.92, 9, 5)
	s.ball(Vector3(1.7, 7.4, 0.8), Vector3(2.2, 1.9, 2.2), SHADE, LEAF * 0.85, 8, 4)
	s.ball(Vector3(-1.5, 7.8, -1.2), Vector3(2.3, 2.0, 2.3), SHADE, LEAF * 0.8, 8, 4)
	s.ball(Vector3(-0.5, 11.2, 0.6), Vector3(2.2, 1.9, 2.2), SHADE * 1.3, LEAF, 8, 4)
	return s.done()


func _fir() -> ArrayMesh:
	var s := Shape.new()
	s.cone(0.3, 0.2, 0.0, 3.0, BARK * 0.7, BARK, 5)
	for k in 4:
		s.cone(2.7 - k * 0.55, 0.35 - k * 0.1, 2.4 + k * 2.6, 3.9, Color(0.13, 0.28, 0.19), Color(0.32, 0.56, 0.36), 7)
	return s.done()


func _dome() -> ArrayMesh:
	var s := Shape.new()
	s.ball(Vector3(0, TALL * 0.5, 0), Vector3(4.4, TALL * 0.5, 4.4), SHADE * 0.5, LEAF * 0.95, 7, 5, 0.9)
	s.ball(Vector3(2.2, TALL * 0.72, 1.4), Vector3(2.6, 2.7, 2.6), SHADE, LEAF, 6, 3, 0.6)
	return s.done()


func _spire() -> ArrayMesh:
	var s := Shape.new()
	s.cone(3.0, 1.3, 1.0, 6.0, Color(0.08, 0.18, 0.12), Color(0.24, 0.44, 0.28), 6)
	s.cone(2.2, 0.0, 6.0, TALL - 4.0, Color(0.15, 0.31, 0.21), Color(0.34, 0.58, 0.38), 6)
	return s.done()


func _far_oak() -> ArrayMesh:
	var s := Shape.new()
	s.cone(0.32, 0.25, 0.0, 6.5, BARK * 0.75, BARK, 3)
	s.ball(Vector3(0, 9.3, 0), Vector3(3.5, 3.8, 3.5), SHADE, LEAF, 6, 4)
	return s.done()


func _far_fir() -> ArrayMesh:
	var s := Shape.new()
	s.cone(2.7, 1.0, 2.0, 5.5, Color(0.13, 0.28, 0.19), Color(0.28, 0.5, 0.32), 5)
	s.cone(1.7, 0.0, 7.0, 7.2, Color(0.16, 0.32, 0.22), Color(0.32, 0.56, 0.36), 5)
	return s.done()


func _far_dome() -> ArrayMesh:
	var s := Shape.new()
	s.ball(Vector3(0.4, TALL * 0.5, 0.3), Vector3(4.6, TALL * 0.5, 4.6), SHADE * 0.5, LEAF * 0.95, 6, 3, 0.9)
	return s.done()


func _far_spire() -> ArrayMesh:
	var s := Shape.new()
	s.cone(2.9, 0.0, 1.0, TALL + 1.0, Color(0.08, 0.18, 0.12), Color(0.32, 0.55, 0.36), 5)
	return s.done()


## Rhododendrons, in bloom.
func _shrub() -> ArrayMesh:
	var s := Shape.new()
	s.ball(Vector3(0, 0.9, 0), Vector3(1.7, 1.25, 1.5), Color(0.1, 0.22, 0.11), Color(0.28, 0.5, 0.24), 7, 3, 0.7)
	var bloom: Color = _land["bloom"]
	for k in 7:
		var a := k * 2.4
		var r := 0.45 + 0.13 * k
		s.ball(Vector3(cos(a) * r * 1.2, 2.1 - r * 0.72, sin(a) * r), Vector3.ONE * 0.36, bloom.darkened(0.25), bloom.lightened(0.15), 5, 2)
	return s.done()
