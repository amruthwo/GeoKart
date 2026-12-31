class_name Landmarks
extends RefCounted
## Well-known buildings. PLACES says where they stand; TYPES of building are drawn by the functions below, so a new
## place is usually a single line. Everything is in real meters and faces +Z.

const WHITE := Color(0.95, 0.94, 0.9)
const STONE := Color(0.86, 0.8, 0.68)
const SAND := Color(0.88, 0.76, 0.56)
const GREY := Color(0.62, 0.6, 0.57)
const DARK := Color(0.24, 0.26, 0.31)
const GLASS := Color(0.3, 0.46, 0.6)
const SLATE := Color(0.34, 0.39, 0.46)
const COPPER := Color(0.42, 0.68, 0.58)
const TILES := Color(0.74, 0.38, 0.25)
const BRICK := Color(0.62, 0.3, 0.23)
const GOLD := Color(1.0, 0.76, 0.22)
const STEEL := Color(0.8, 0.82, 0.86)

## [name, latitude, longitude, half its width, half its depth, height, type, settings]. In the settings, "face" is the compass
## direction the front looks in; without it, the building stands as the one on the map does, or faces the road.
const PLACES: Array[Array] = [
	["izmirclock", 38.41886, 27.12867, 5.1, 5.1, 25.0, "clocktower", {"tall": 25.0, "color": STONE, "style": "ornate", "wide": 4.4}],
	["montecarlocasino", 43.73944, 7.42889, 38.7, 26.0, 40.0, "palace", {"wide": 76.0, "deep": 40.0, "tall": 18.0, "color": Color(0.96, 0.88, 0.7), "roof": COPPER, "domes": 2, "face": 325}],
	["monacopalace", 43.73142, 7.42028, 40.7, 23.7, 25.0, "palace", {"wide": 80.0, "deep": 44.0, "tall": 15.0, "color": Color(0.96, 0.85, 0.72), "roof": TILES, "battlements": true, "face": 60}],
	["monacocathedral", 43.73021, 7.42266, 14.1, 37.9, 36.0, "church", {"long": 64.0, "wide": 22.0, "tall": 20.0, "color": WHITE, "roof": GREY, "towers": 1, "top": "flat"}],
	["yoyogi", 35.6675, 139.7003, 53.0, 50.0, 40.0, "swoop", {}],
	["shibuya109", 35.65954, 139.69901, 10.7, 11.7, 42.0, "drum", {"tall": 42.0, "color": STEEL, "band": Color(0.85, 0.12, 0.2)}],
	["marinabaysands", 1.2825, 103.86, 32.9, 175.0, 203.0, "marina", {"face": 295, "seen": 1100}],
	["durians", 1.28972, 103.85528, 70.0, 47.8, 33.0, "shells", {"face": 160}],
	["singaporeflyer", 1.2894, 103.86323, 79.8, 15.3, 162.0, "bigwheel", {"radius": 75.0, "color": WHITE, "face": 250, "seen": 900}],
	["merlion", 1.28681, 103.8545, 4.3, 8.3, 10.0, "merlion", {"face": 100}],
	["artscience", 1.28611, 103.85917, 31.9, 32.6, 60.0, "lotus", {}],
	["dotonboritower", 34.66935, 135.50289, 10.0, 11.0, 84.0, "ovalwheel", {"face": 180}],
	["tsutenkaku", 34.65222, 135.50611, 12.9, 12.9, 109.0, "lattice", {"tall": 103.0, "wide": 24.0, "color": STEEL, "cabin": 0.86, "seen": 900}],
	["osakacastle", 34.68722, 135.52583, 23.2, 23.2, 63.0, "keep", {"tiers": 5, "wide": 40.0, "color": WHITE, "roof": COPPER, "seen": 900}],
	["arcdetriomphe", 48.87378, 2.29503, 23.4, 12.1, 49.0, "arch", {"wide": 45.0, "deep": 22.0, "tall": 50.0, "color": STONE, "face": 116, "seen": 900}],
	["grandpalais", 48.8661, 2.3125, 46.5, 101.4, 71.0, "glasshall", {"wide": 88.0, "long": 196.0, "tall": 22.0, "color": STONE, "face": 95}],
	["invalides", 48.855, 2.3125, 29.0, 32.1, 92.0, "domehall", {"wide": 56.0, "tall": 30.0, "dome": 27.0, "drum": 26.0, "color": STONE, "roof": GOLD, "face": 180, "seen": 1000}],
	["luxorobelisk", 48.86556, 2.32111, 1.8, 1.8, 27.0, "obelisk", {"tall": 23.0, "color": SAND, "gold": true}],
	["vittoriano", 41.8947, 12.4831, 57.6, 32.2, 62.0, "colonnade", {"wide": 114.0, "deep": 60.0, "tall": 62.0, "color": WHITE, "face": 345, "seen": 900}],
	["constantinearch", 41.88972, 12.49083, 13.4, 4.7, 21.0, "arch", {"wide": 25.7, "deep": 7.4, "tall": 21.0, "color": STONE, "bays": 3, "face": 165}],
	["trajancolumn", 41.89583, 12.48417, 3.8, 3.8, 34.0, "column", {"tall": 35.0, "color": STONE, "spiral": true}],
	["londoneye", 51.5033, -0.1194, 64.8, 15.3, 130.0, "bigwheel", {"radius": 60.0, "color": WHITE, "face": 280, "seen": 900}],
	["nelsoncolumn", 51.50772, -0.12797, 7.8, 7.8, 50.0, "column", {"tall": 52.0, "color": GREY, "lions": true}],
	["stpauls", 51.5138, -0.0983, 24.2, 85.3, 95.0, "church", {"long": 150.0, "wide": 38.0, "tall": 32.0, "color": STONE, "roof": SLATE, "towers": 2, "top": "cupola", "dome": 34.0, "face": 262, "seen": 1000}],
	["holyrood", 55.9525, -3.1725, 33.9, 32.0, 30.0, "palace", {"wide": 60.0, "deep": 56.0, "tall": 16.0, "color": STONE, "roof": SLATE, "turrets": 4, "face": 280}],
	["scottmonument", 55.95242, -3.19328, 8.1, 8.1, 61.0, "gothicspire", {"tall": 61.0, "color": Color(0.36, 0.33, 0.3), "seen": 900}],
	["nelsonmonument", 55.95433, -3.18258, 6.4, 6.4, 39.0, "roundtower", {"tall": 32.0, "wide": 8.0, "color": GREY, "seen": 1100}],
	["edinburghcastle", 55.94861, -3.20083, 64.6, 48.4, 40.0, "fortress", {"wide": 110.0, "deep": 80.0, "color": GREY, "seen": 1000}],
	["dynamicearth", 55.9505, -3.1744, 38.6, 21.1, 21.0, "tent", {"wide": 60.0, "deep": 40.0}],
	["stvitus", 50.09083, 14.40056, 27.6, 69.2, 91.0, "church", {"long": 120.0, "wide": 34.0, "tall": 34.0, "color": GREY, "roof": COPPER, "towers": 2, "top": "spire", "side": 96.0, "face": 265, "seen": 900}],
	["praguegate", 50.08611, 14.41361, 6.6, 6.6, 42.0, "gate", {"tall": 40.0, "wide": 11.0, "color": Color(0.42, 0.37, 0.32), "roof": SLATE, "face": 270}],
	["praguetheatre", 50.08111, 14.41361, 23.7, 38.9, 46.0, "palace", {"wide": 46.0, "deep": 74.0, "tall": 27.0, "color": STONE, "roof": Color(0.42, 0.47, 0.55), "crown": GOLD, "face": 5}],
	["dancinghouse", 50.07556, 14.41417, 15.7, 12.0, 32.0, "dancers", {"face": 260}],
	["hallgrimskirkja", 64.1417, -21.9266, 18.4, 34.4, 76.0, "organ", {"face": 300, "seen": 1200}],
	["harpa", 64.15028, -21.9325, 47.8, 30.3, 43.0, "honeycomb", {"face": 160, "seen": 900}],
	["perlan", 64.1292, -21.9189, 26.1, 28.8, 36.0, "pearl", {"seen": 1200}],
	["swayambhunath", 27.715, 85.29, 28.0, 28.0, 60.0, "bigstupa", {"radius": 20.5, "seen": 900}],
	["dharahara", 27.7007, 85.3119, 7.2, 7.2, 72.0, "minaret", {"tall": 72.0, "wide": 11.0, "color": WHITE, "seen": 1000}],
	["taleju", 27.70487, 85.30801, 12.6, 17.0, 32.0, "pagoda", {"tiers": 3, "wide": 18.0, "base": 9, "color": BRICK, "roof": Color(0.42, 0.26, 0.2)}],
	["kathmandusquare", 27.70415, 85.30647, 11.2, 15.0, 28.0, "pagoda", {"tiers": 3, "wide": 16.0, "base": 7, "color": BRICK, "roof": Color(0.5, 0.3, 0.2)}],
	["saojorge", 38.71389, -9.13361, 57.0, 46.2, 40.0, "fortress", {"wide": 96.0, "deep": 76.0, "color": SAND, "plain": true, "seen": 1000}],
	["augustaarch", 38.7084, -9.1368, 14.6, 7.1, 39.0, "arch", {"wide": 28.0, "deep": 12.0, "tall": 31.0, "color": WHITE, "crown": true, "face": 165}],
	["secathedral", 38.70972, -9.13306, 15.4, 36.5, 35.0, "church", {"long": 60.0, "wide": 24.0, "tall": 20.0, "color": SAND, "roof": TILES, "towers": 2, "top": "battlements", "face": 270}],
	["lisbonpantheon", 38.71499, -9.12474, 22.0, 25.1, 72.0, "domehall", {"wide": 42.0, "tall": 30.0, "dome": 21.0, "drum": 14.0, "color": WHITE, "roof": WHITE, "face": 270, "seen": 1000}],
	["santajusta", 38.71222, -9.13944, 5.5, 5.5, 52.0, "lift", {"tall": 45.0}],
	["coit", 37.8025, -122.40583, 9.0, 9.0, 54.0, "coit", {"seen": 1000}],
	["pyramid", 37.7952, -122.4028, 19.1, 19.1, 166.0, "pyramid", {"seen": 1200}],
	["stspeterpaul", 37.8016, -122.4102, 10.0, 18.8, 46.0, "twospires", {"scale": 1.5, "face": 170, "seen": 700}],
	["alcatraz", 37.82667, -122.42278, 80.8, 39.0, 52.0, "prison", {"scale": 1.0, "face": 180, "seen": 1500}],
	["ferrybuilding", 37.7955, -122.3937, 100.7, 12.7, 73.0, "palace", {"wide": 200.0, "deep": 24.0, "tall": 14.0, "color": WHITE, "roof": GREY, "clock": 74.0, "face": 235}],
	["finearts", 37.80278, -122.44833, 23.1, 23.1, 48.0, "rotunda", {"tall": 49.0, "color": Color(0.85, 0.66, 0.5)}],
	["redeemer", -22.95194, -43.21056, 6.0, 6.0, 36.0, "openarms", {"face": 80, "seen": 1500}],
]

## Everyday buildings any place can have: [half its width, half its depth, type, settings].
const KINDS := {
	"church_stone": [8.4, 22.0, "church", {"long": 36.0, "wide": 15.0, "tall": 11.0, "color": GREY, "roof": SLATE, "towers": 1, "top": "battlements"}],
	"church_white": [6.9, 18.6, "church", {"long": 26.0, "wide": 12.0, "tall": 9.0, "color": WHITE, "roof": DARK, "towers": 1, "top": "spire"}],
	"church_ochre": [10.0, 23.9, "church", {"long": 38.0, "wide": 18.0, "tall": 15.0, "color": SAND, "roof": TILES, "towers": 2, "top": "cupola"}],
	"church_baroque": [9.0, 22.3, "church", {"long": 36.0, "wide": 16.0, "tall": 14.0, "color": Color(0.95, 0.85, 0.6), "roof": COPPER, "towers": 1, "top": "cupola"}],
	"church_brick": [8.4, 21.0, "church", {"long": 34.0, "wide": 15.0, "tall": 12.0, "color": BRICK, "roof": SLATE, "towers": 1, "top": "spire"}],
	"temple_pagoda": [7.7, 10.1, "pagoda", {"tiers": 2, "wide": 11.0, "base": 3, "color": BRICK, "roof": Color(0.45, 0.28, 0.2)}],
}

## The older ones are drawn smaller than life. This is how much larger the real ones are.
const OLDER := {"eiffel": 2.85, "bigben": 1.33, "colosseum": 2.2, "pisa": 1.2, "obelisk": 2.0, "needle": 1.9, "liberty": 1.6, "galata": 1.35, "windmill": 1.3, "anitkabir": 1.0, "maidentower": 1.0, "atakule": 1.45, "castle": 1.3}
const TALL := {"eiffel": 335.0, "bigben": 98.0, "colosseum": 63.0, "pisa": 53.0, "obelisk": 170.0, "needle": 171.0, "liberty": 90.0, "galata": 65.0, "windmill": 14.0, "anitkabir": 23.0, "maidentower": 18.0, "atakule": 119.0, "castle": 40.0}
const SEEN := 420.0        ## how near most of them must be to the race, in meters

static var _all: Array[Array] = []
static var _index := {}


## Every known building: [name, latitude, longitude, half its width, half its depth, how much to enlarge its model, how far it is seen from, front or null, height].
static func all() -> Array[Array]:
	if _all.is_empty():
		for p in PLACES:
			_index[p[0]] = p
			_all.append([p[0], p[1], p[2], p[3], p[4], 1.0, float(p[7].get("seen", SEEN)), p[7].get("face"), p[5]])
		for kind: String in KINDS:
			_index[kind] = [kind, 0.0, 0.0, KINDS[kind][0], KINDS[kind][1], 0.0, KINDS[kind][2], KINDS[kind][3]]
		for m in Region.LANDMARKS:
			if m[0] in Region.LIVE or m[0] == "grandmosque":
				continue
			var more: float = OLDER.get(m[0], 1.0)
			_all.append([m[0], m[1], m[2], m[3] * more, m[3] * more, more, 900.0 if more > 1.4 else SEEN, null, TALL.get(m[0], 40.0)])
	return _all


static func has(name: String) -> bool:
	all()
	return _index.has(name) or OLDER.has(name)


## Whether it is one of the models here, which are as large as life.
static func full_size(name: String) -> bool:
	all()
	return _index.has(name)


static func size(name: String) -> Vector2:
	all()
	return Vector2(_index[name][3], _index[name][4]) if _index.has(name) else Vector2.ONE


## The church of a region's towns.
static func church(region: String) -> String:
	match Region.root(region):
		"britain", "oceania": return "church_stone"
		"nordic", "america", "pacificcoast", "hawaii": return "church_white"
		"mediterranean", "latin", "aegean", "southwest": return "church_ochre"
		"europe": return "church_baroque"
	return "church_brick"


## Whether a flat rectangle around a spot, turned this way, holds a point.
static func inside(p: Vector2, at: Vector2, half: Vector2, turn: float) -> bool:
	var q := (p - at).rotated(turn)
	return absf(q.x) < half.x and absf(q.y) < half.y


## The corners of that rectangle.
static func corners(at: Vector2, half: Vector2, turn: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(at + (c * half).rotated(-turn))
	return out


## Which way a front looks: the turn around the upright axis for a compass direction.
static func turn(face: float) -> float:
	var way := deg_to_rad(face)
	return atan2(sin(way), -cos(way))


## The model of a named place, or an empty one if this version of the game doesn't know it.
static func make(name: String, night: bool) -> Node3D:
	all()
	if not _index.has(name):
		return Node3D.new()
	return build(_index[name][6], _index[name][7], night)


## Any type of building with the settings given.
static func build(type: String, o: Dictionary, night: bool) -> Node3D:
	var k := Bricks.new()
	k.night = night
	match type:
		"coit": BayPieces.coit(k.p)
		"pyramid": BayPieces.pyramid(k.p)
		"twospires": BayPieces.church(k.p)
		"prison": BayPieces.prison(k.p)
		_: k.call("_" + type, o)
	for node in k.p.find_children("*", "Label3D", true, false):
		node.free()
	if o.has("scale"):
		var whole := Node3D.new()
		k.p.scale = Vector3.ONE * float(o["scale"])
		whole.add_child(k.p)
		return whole
	return k.p


## Puts models together from simple shapes.
class Bricks:
	var p := Node3D.new()
	var night := false

	func box(size: Vector3, at: Vector3, c: Color, turn := Vector3.ZERO, glow := 0.12) -> void:
		SetPieces.box(p, size, at, SetPieces.paint(c, glow), turn)

	func tube(low: float, high: float, tall: float, at: Vector3, c: Color, sides := 12, turn := Vector3.ZERO, glow := 0.12) -> void:
		SetPieces.tube(p, low, high, tall, at, SetPieces.paint(c, glow), turn, sides)

	func ball(size: Vector3, at: Vector3, c: Color, turn := Vector3.ZERO, glow := 0.12) -> void:
		SetPieces.ball(p, size, at, SetPieces.paint(c, glow), turn)

	## A roof with its ridge along Z.
	func gable(size: Vector3, at: Vector3, c: Color, turn := Vector3.ZERO) -> void:
		var mesh := PrismMesh.new()
		mesh.size = size
		mesh.material = SetPieces.paint(c, 0.12)
		SetPieces.add(p, mesh, at, turn)

	## A four-sided roof: at is the middle of its foot.
	func tent(wide: float, tall: float, at: Vector3, c: Color, top := 0.02) -> void:
		tube(wide * 0.7071, top, tall, at + Vector3(0, tall / 2.0, 0), c, 4, Vector3(0, PI / 4, 0))

	func beam(a: Vector3, b: Vector3, thick: float, c: Color, sides := 5) -> void:
		var way := (b - a).normalized()
		var basis := Basis(Quaternion(Vector3.UP, way)) if way.y > -0.999 else Basis(Vector3.RIGHT, PI)
		SetPieces.tube(p, thick, thick, a.distance_to(b), (a + b) / 2.0, SetPieces.paint(c, 0.12), basis.get_euler(), sides)

	## A flat strip from one point to another.
	func slab(a: Vector3, b: Vector3, wide: float, thick: float, c: Color) -> void:
		var way := (b - a).normalized()
		var side := Vector3(-way.z, 0, way.x).normalized()
		box(Vector3(wide, thick, a.distance_to(b)), (a + b) / 2.0, c, Basis(side, way.cross(side), way).orthonormalized().get_euler())

	## The upper half of a ball, on a base at this height.
	func dome(wide: float, tall: float, at: Vector3, c: Color) -> void:
		ball(Vector3(wide, tall * 2.0, wide), at, c)

	func lit(c: Color) -> Color:
		return Color(1.0, 0.82, 0.45) if night else c

	func shine() -> float:
		return 1.1 if night else 0.15

	## Windows in rows on the front and back of a block, or on all four sides.
	func windows(wide: float, deep: float, from: float, to: float, floors: int, c := DARK, step := 5.0, sides := true, mid := Vector3.ZERO) -> void:
		var tall := (to - from) / floors
		for f in floors:
			var y := from + (f + 0.5) * tall
			var n := maxi(int(wide / step), 1)
			for i in n:
				var x := (i - (n - 1) / 2.0) * wide / n
				box(Vector3(minf(step * 0.36, 2.2), tall * 0.62, deep + 0.3), mid + Vector3(x, y, 0), lit(c), Vector3.ZERO, shine())
			if sides:
				n = maxi(int(deep / step), 1)
				for i in n:
					box(Vector3(wide + 0.3, tall * 0.62, minf(step * 0.36, 2.2)), mid + Vector3(0, y, (i - (n - 1) / 2.0) * deep / n), lit(c), Vector3.ZERO, shine())

	func columns(wide: float, n: int, tall: float, at: Vector3, thick: float, c: Color) -> void:
		for i in n:
			tube(thick, thick * 0.86, tall, at + Vector3((i - (n - 1) / 2.0) * wide / maxf(n - 1, 1.0), tall / 2.0, 0), c, 8)

	func battlements(wide: float, deep: float, y: float, c: Color, step := 3.0, mid := Vector3.ZERO) -> void:
		for i in int(wide / step):
			for z: float in [-1.0, 1.0]:
				box(Vector3(step * 0.55, 1.6, 0.9), mid + Vector3((i + 0.5) * step - wide / 2.0, y + 0.8, z * (deep / 2.0 - 0.45)), c)
		for i in int(deep / step):
			for x: float in [-1.0, 1.0]:
				box(Vector3(0.9, 1.6, step * 0.55), mid + Vector3(x * (wide / 2.0 - 0.45), y + 0.8, (i + 0.5) * step - deep / 2.0), c)

	func clock(at: Vector3, r: float, turn := 0.0) -> void:
		var way := Vector3(sin(turn), 0, cos(turn))
		beam(at - way * 0.2, at + way * 0.25, r, Color(0.98, 0.96, 0.88), 16)
		box(Vector3(r * 0.14, r * 0.8, 0.2), at + way * 0.35 + Vector3(0, r * 0.35, 0), DARK, Vector3(0, turn, 0))
		box(Vector3(r * 0.6, r * 0.14, 0.2), at + way * 0.35 + Vector3(way.z, 0, -way.x) * r * 0.26, DARK, Vector3(0, turn, 0))


	func _clocktower(o: Dictionary) -> void:
		var tall: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		if o.get("style", "") == "ornate":
			for i in 3:
				tube(w * (1.15 - i * 0.1), w * (1.15 - i * 0.1), 0.5, Vector3(0, 0.25 + i * 0.5, 0), c.darkened(0.1), 8)
			for i in 4:
				var a := i * PI / 2 + PI / 4
				var at := Vector3(sin(a), 0, cos(a)) * w * 0.78
				for j in 4:
					var b := j * PI / 2
					tube(0.14, 0.14, 3.4, at + Vector3(sin(b) * 0.7, 3.1, cos(b) * 0.7), WHITE, 6)
				box(Vector3(2.0, 0.6, 2.0), at + Vector3(0, 5.0, 0), c, Vector3(0, a, 0))
				dome(2.0, 1.7, at + Vector3(0, 5.3, 0), c.darkened(0.12))
				tube(0.1, 0.02, 1.2, at + Vector3(0, 7.4, 0), GOLD, 5)
		box(Vector3(w * 0.72, tall * 0.42, w * 0.72), Vector3(0, tall * 0.21 + 1.0, 0), c)
		box(Vector3(w * 0.9, 0.6, w * 0.9), Vector3(0, tall * 0.44, 0), c.lightened(0.2))
		box(Vector3(w * 0.64, tall * 0.26, w * 0.64), Vector3(0, tall * 0.57, 0), c)
		for i in 4:
			clock(Vector3(sin(i * PI / 2), 0, cos(i * PI / 2)) * w * 0.33 + Vector3(0, tall * 0.62, 0), w * 0.2, i * PI / 2)
			box(Vector3(w * 0.2, tall * 0.2, w * 0.74), Vector3(0, tall * 0.26, 0), DARK, Vector3(0, i * PI / 2, 0))
		box(Vector3(w * 0.84, 0.6, w * 0.84), Vector3(0, tall * 0.71, 0), c.lightened(0.2))
		for i in 8:
			var a := i * TAU / 8
			tube(0.16, 0.16, tall * 0.13, Vector3(sin(a) * w * 0.28, tall * 0.78, cos(a) * w * 0.28), WHITE, 5)
		tube(w * 0.36, w * 0.36, 0.5, Vector3(0, tall * 0.85, 0), c, 10)
		dome(w * 0.62, tall * 0.08, Vector3(0, tall * 0.86, 0), c.darkened(0.15))
		tube(0.16, 0.02, tall * 0.08, Vector3(0, tall * 0.96, 0), GOLD, 5, Vector3.ZERO, 0.5)


	func _palace(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		var roof: Color = o["roof"]
		box(Vector3(w, h + 4.0, d), Vector3(0, h / 2.0 - 2.0, 0), c)
		box(Vector3(w + 1.4, 0.9, d + 1.4), Vector3(0, h, 0), c.lightened(0.2))
		box(Vector3(w + 0.7, 0.6, d + 0.7), Vector3(0, h * 0.36, 0), c.lightened(0.15))
		windows(w * 0.94, d, h * 0.06, h * 0.94, maxi(int(h / 5.5), 2))
		if o.get("battlements", false):
			battlements(w, d, h + 0.4, c)
			for x: float in [-0.5, 0.5]:
				var at := Vector3(x * (w - 8.0), 0, d / 2.0 - 3.0)
				box(Vector3(9.0, h + 11.0, 9.0), at + Vector3(0, (h + 11.0) / 2.0 - 2.0, 0), c.darkened(0.06))
				battlements(9.4, 9.4, h + 8.8, c, 2.4, at)
				windows(9.0, 9.0, h * 0.3, h + 6.0, 3, DARK, 4.5, true, at)
		else:
			for i in 3:
				box(Vector3(w - 1.0 - i * 3.0, 1.8, d - 1.0 - i * 3.0), Vector3(0, h + 1.2 + i * 1.7, 0), roof.darkened(0.04 * i))
		for i in int(o.get("domes", 0)):
			var at := Vector3((i * 2 - 1) * w * 0.4, 0, d * 0.5 - 4.0)
			box(Vector3(9.0, h + 10.0, 9.0), at + Vector3(0, (h + 10.0) / 2.0 - 2.0, 0), c)
			windows(9.0, 9.0, h * 0.5, h + 7.0, 2, DARK, 4.5, true, at)
			box(Vector3(10.0, 0.8, 10.0), at + Vector3(0, h + 8.2, 0), c.lightened(0.2))
			tent(9.0, 6.0, at + Vector3(0, h + 8.4, 0), roof, 2.2)
			dome(4.6, 3.4, at + Vector3(0, h + 14.2, 0), roof)
			tube(0.3, 0.03, 5.0, at + Vector3(0, h + 19.6, 0), GOLD, 5, Vector3.ZERO, 0.5)
		if o.get("domes", 0) > 0:      # an entrance between them
			clock(Vector3(0, h + 3.4, d / 2.0 + 0.4), 1.8)
			box(Vector3(7.0, 6.0, 1.0), Vector3(0, h + 3.2, d / 2.0 - 0.4), c)
			box(Vector3(22.0, 0.5, 6.0), Vector3(0, 5.4, d / 2.0 + 3.0), COPPER)
			for x: float in [-10.0, -4.0, 4.0, 10.0]:
				tube(0.24, 0.24, 6.4, Vector3(x, 2.2, d / 2.0 + 5.6), DARK, 6)
		for i in int(o.get("turrets", 0)):
			var at := Vector3((i % 2 * 2 - 1) * (w / 2.0 - (0.0 if i < 2 else 11.0)), 0, d / 2.0)
			tube(3.6, 3.6, h + 9.0, at + Vector3(0, (h + 5.0) / 2.0, 0), c, 14)
			for y in 3:
				tube(3.7, 3.7, 0.4, at + Vector3(0, h * 0.36 * (y + 1), 0), c.lightened(0.15), 14)
			tube(4.0, 0.05, 7.0, at + Vector3(0, h + 10.4, 0), roof, 14)
		if o.has("crown"):
			tent(minf(w, d) * 0.62, 11.0, Vector3(0, h + 5.0, d * 0.2), roof, 7.0)
			for i in 12:
				var a := i * TAU / 12
				tube(0.35, 0.1, 3.0, Vector3(sin(a) * 6.5, h + 17.2, d * 0.2 + cos(a) * 6.5), o["crown"], 5, Vector3.ZERO, 0.5)
			box(Vector3(w * 0.8, 1.2, 0.5), Vector3(0, h - 1.4, d / 2.0 + 0.5), o["crown"], Vector3.ZERO, 0.4)
			columns(w * 0.7, 6, h * 0.5, Vector3(0, h * 0.38, d / 2.0 + 1.0), 0.9, c.lightened(0.15))
		if o.has("clock"):
			var high: float = o["clock"]
			box(Vector3(9.0, high * 0.62, 9.0), Vector3(0, high * 0.31, 0), c)
			for i in 4:
				clock(Vector3(sin(i * PI / 2), 0, cos(i * PI / 2)) * 4.5 + Vector3(0, high * 0.54, 0), 3.0, i * PI / 2)
			for i in 4:
				var s := 7.6 - i * 1.4
				box(Vector3(s, high * 0.075, s), Vector3(0, high * (0.66 + i * 0.075), 0), c.darkened(0.05 * (i % 2)))
				box(Vector3(s + 1.0, 0.5, s + 1.0), Vector3(0, high * (0.695 + i * 0.075), 0), c.lightened(0.2))
			tent(2.6, high * 0.07, Vector3(0, high * 0.92, 0), roof)


	## A long church: a nave with a gabled roof, and towers at the front.
	func _church(o: Dictionary) -> void:
		var l: float = o["long"]
		var w: float = o["wide"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		var roof: Color = o["roof"]
		var n := int(o.get("towers", 1))
		box(Vector3(w * 0.56, h + 4.0, l), Vector3(0, h / 2.0 - 2.0, 0), c)
		box(Vector3(w, h * 0.55 + 4.0, l * 0.96), Vector3(0, h * 0.275 - 2.0, 0), c.darkened(0.05))
		gable(Vector3(w * 0.62, h * 0.34, l + 0.8), Vector3(0, h * 1.17, 0), roof)
		for s: float in [-1.0, 1.0]:
			box(Vector3(w * 0.25, 0.8, l * 0.98), Vector3(s * w * 0.39, h * 0.6, 0), roof, Vector3(0, 0, -s * 0.32))
			for i in maxi(int(l / 9.0), 3):
				var z := (i + 0.5) * 9.0 - int(l / 9.0) * 4.5
				box(Vector3(0.7, h * 0.3, 2.0), Vector3(s * w * 0.28, h * 0.78, z), lit(DARK), Vector3.ZERO, shine())
				box(Vector3(0.7, h * 0.32, 2.4), Vector3(s * w * 0.495, h * 0.28, z), lit(DARK), Vector3.ZERO, shine())
				box(Vector3(1.6, h * 0.55, 1.2), Vector3(s * w * 0.51, h * 0.25, z + 4.5), c)
		if l > 45.0:      # the arms of the cross
			box(Vector3(w * 1.25, h, w * 0.5), Vector3(0, h / 2.0, -l * 0.18), c)
			gable(Vector3(w * 0.54, h * 0.32, w * 1.27), Vector3(0, h * 1.16, -l * 0.18), roof, Vector3(0, PI / 2, 0))
			for s: float in [-1.0, 1.0]:
				tube(w * 0.13, w * 0.13, 0.5, Vector3(s * w * 0.63, h * 0.66, -l * 0.18), lit(GLASS), 14, Vector3(0, 0, PI / 2), shine())
		tube(w * 0.25, w * 0.25, h * 0.9, Vector3(0, h * 0.4, -l / 2.0), c, 10)
		tube(w * 0.27, 0.1, h * 0.24, Vector3(0, h * 0.97, -l / 2.0), roof, 10)
		# The front
		var front := l / 2.0
		box(Vector3(w * 0.13, h * 0.3, 0.8), Vector3(0, h * 0.15, front + 0.2), Color(0.38, 0.24, 0.16))
		tube(w * 0.12, w * 0.12, 0.8, Vector3(0, h * 0.68, front + 0.2), lit(GLASS), 16, Vector3(PI / 2, 0, 0), shine())
		var t := w * (0.3 if n == 2 else 0.34)
		var high: float = o.get("tower", h * 1.65)
		for i in n:
			var at := Vector3(0 if n == 1 else (i * 2 - 1) * w * 0.36, 0, front - t * 0.4)
			if n == 1:
				at.x = w * 0.45 if l > 45.0 else 0.0
			_belfry(at, t, high, c, roof, o.get("top", "spire"))
		if o.has("side"):
			_belfry(Vector3(w * 0.62, 0, -l * 0.02), w * 0.36, float(o["side"]) * 0.68, c, roof, "cupola")
		if o.has("dome"):
			var r: float = float(o["dome"]) / 2.0
			var z := -l * 0.12
			tube(r * 1.06, r, h * 0.9, Vector3(0, h * 1.35, z), c, 20)
			for i in 20:
				var a := i * TAU / 20
				tube(0.7, 0.6, h * 0.6, Vector3(sin(a) * r * 1.12, h * 1.45, z + cos(a) * r * 1.12), WHITE, 6)
			tube(r * 1.2, r * 1.2, 1.2, Vector3(0, h * 1.78, z), WHITE, 20)
			dome(r * 2.0, r * 1.15, Vector3(0, h * 1.8, z), roof)
			tube(r * 0.18, r * 0.16, r * 0.5, Vector3(0, h * 1.8 + r * 1.35, z), WHITE, 8)
			dome(r * 0.36, r * 0.2, Vector3(0, h * 1.8 + r * 1.6, z), roof)
			tube(0.3, 0.05, r * 0.4, Vector3(0, h * 1.8 + r * 2.0, z), GOLD, 5, Vector3.ZERO, 0.5)

	func _belfry(at: Vector3, w: float, h: float, c: Color, roof: Color, top: String) -> void:
		box(Vector3(w, h + 4.0, w), at + Vector3(0, h / 2.0 - 2.0, 0), c)
		for y: float in [0.45, 0.72, 0.98]:
			box(Vector3(w + 0.8, 0.6, w + 0.8), at + Vector3(0, h * y, 0), c.lightened(0.16))
		for x: float in [-0.2, 0.2]:
			box(Vector3(w * 0.18, h * 0.17, w + 0.3), at + Vector3(x * w, h * 0.85, 0), DARK)
			box(Vector3(w + 0.3, h * 0.17, w * 0.18), at + Vector3(0, h * 0.85, x * w), DARK)
		match top:
			"spire":
				tube(w * 0.62, 0.05, h * 0.55, at + Vector3(0, h * 1.27, 0), roof, 8)
				for x: float in [-0.42, 0.42]:
					for z: float in [-0.42, 0.42]:
						tube(w * 0.1, 0.02, h * 0.16, at + Vector3(x * w, h * 1.08, z * w), c, 5)
			"tent": tent(w * 1.1, w * 0.8, at + Vector3(0, h, 0), roof)
			"cupola":
				tube(w * 0.46, w * 0.42, w * 0.4, at + Vector3(0, h + w * 0.2, 0), c, 8)
				dome(w * 0.92, w * 0.55, at + Vector3(0, h + w * 0.4, 0), roof)
				tube(w * 0.12, w * 0.1, w * 0.4, at + Vector3(0, h + w * 1.1, 0), c, 6)
				dome(w * 0.26, w * 0.2, at + Vector3(0, h + w * 1.28, 0), roof)
			"battlements": battlements(w, w, h, c, maxf(w / 4.0, 1.2), at)
			_: box(Vector3(w * 0.8, 0.6, w * 0.8), at + Vector3(0, h + 0.3, 0), roof)
		if top != "battlements":
			var y := h * (1.6 if top == "spire" else 1.0) + (w * 1.7 if top == "cupola" else w * 0.9 if top == "tent" else 1.4 if top == "flat" else 0.4)
			box(Vector3(0.25, 2.6, 0.25), at + Vector3(0, y, 0), GOLD, Vector3.ZERO, 0.4)
			box(Vector3(1.4, 0.25, 0.25), at + Vector3(0, y + 0.4, 0), GOLD, Vector3.ZERO, 0.4)


	## An arena under two sweeping roofs hung from masts.
	func _swoop(_o: Dictionary) -> void:
		tube(46.0, 50.0, 9.0, Vector3(0, 3.0, 0), Color(0.72, 0.7, 0.66), 28)
		for i in 28:
			var a := i * TAU / 28
			box(Vector3(6.0, 3.0, 0.5), Vector3(sin(a) * 49.6, 5.0, cos(a) * 49.6), GLASS, Vector3(0, a, 0))
		for s: float in [-1.0, 1.0]:
			beam(Vector3(s * 32.0, 0, 0), Vector3(s * 34.0, 40.0, 0), 2.0, GREY, 8)
			for i in 40:
				var a := (i / 39.0 - 0.5) * PI
				var x := sin(a)
				var foot := Vector3(x * 52.0, 8.0, s * (cos(a) * 46.0 + 3.0))
				var ridge := Vector3(x * 34.0, 15.0 + x * x * 23.0, s * 0.6)
				var mid := (foot + ridge) / 2.0 - Vector3(0, 4.0, 0)
				slab(foot, mid, 5.2, 0.8, SLATE.lightened(0.16 + 0.05 * (i % 2)))
				slab(mid, ridge, 3.6, 0.8, SLATE.lightened(0.24 + 0.05 * (i % 2)))
		for i in 12:
			var x := (i - 6) / 6.0
			var y := (i - 5) / 6.0
			beam(Vector3(x * 34.0, 16.0 + x * x * 23.0, 0), Vector3(y * 34.0, 16.0 + y * y * 23.0, 0), 1.0, WHITE)


	## A shop with a tall round tower at its corner.
	func _drum(o: Dictionary) -> void:
		var h: float = o["tall"]
		box(Vector3(19.0, h * 0.62, 17.0), Vector3(-1.0, h * 0.31, -3.0), WHITE)
		windows(17.0, 17.0, h * 0.1, h * 0.58, 5, GLASS, 4.0, true, Vector3(-1.0, 0, -3.0))
		tube(7.4, 7.4, h, Vector3(3.0, h / 2.0, 4.0), o["color"], 24)
		for i in 6:
			tube(7.5, 7.5, 0.5, Vector3(3.0, h * (0.2 + i * 0.1), 4.0), DARK, 24)
		tube(7.7, 7.7, h * 0.13, Vector3(3.0, h * 0.86, 4.0), o["band"], 24, Vector3.ZERO, 0.8)
		tube(7.6, 7.6, 1.0, Vector3(3.0, h, 4.0), WHITE, 24)


	## Three leaning towers with a ship across their tops.
	func _marina(_o: Dictionary) -> void:
		for i in 3:
			var z := (i - 1) * 100.0
			for s: float in [-1.0, 1.0]:
				beam(Vector3(s * 24.0, -2.0, z), Vector3(s * 7.0, 96.0, z), 9.0, STEEL, 4)
			for k in 5:
				var y := 8.0 + k * 9.0
				var x := 23.0 - y * 0.17
				box(Vector3(x * 2.0, 1.0, 34.0 - k), Vector3(0, y, z), WHITE)
			box(Vector3(26.0, 188.0, 38.0), Vector3(0, 94.0, z), GLASS)
			for k in 26:
				box(Vector3(26.8, 1.3, 39.0), Vector3(0, 6.0 + k * 7.0, z), WHITE)
			for s: float in [-1.0, 1.0]:
				box(Vector3(27.5, 188.0, 1.6), Vector3(0, 94.0, z + s * 19.0), STEEL)
		box(Vector3(34.0, 6.0, 300.0), Vector3(0, 193.0, 8.0), STEEL)
		tube(17.0, 17.0, 6.0, Vector3(0, 193.0, 158.0), STEEL, 16)
		tube(17.0, 17.0, 6.0, Vector3(0, 193.0, -142.0), STEEL, 16)
		box(Vector3(12.0, 0.8, 150.0), Vector3(-9.0, 196.4, 0), Color(0.2, 0.7, 0.85), Vector3.ZERO, 0.4)
		for k in 22:
			ball(Vector3(7.0, 8.0, 7.0), Vector3(8.0, 199.0, -130.0 + k * 13.0), Color(0.2, 0.5, 0.24))


	## Two round spiky roofs, like fruit that isn't allowed on trains.
	func _shells(_o: Dictionary) -> void:
		box(Vector3(140.0, 9.0, 44.0), Vector3(0, 2.5, -14.0), STONE)
		for s: float in [-1.0, 1.0]:
			var at := Vector3(s * 36.0, 5.0, 8.0)
			var turn := s * 0.25
			ball(Vector3(56.0, 52.0, 76.0), at, Color(0.66, 0.7, 0.64), Vector3(0, turn, 0))
			for i in 9:
				var up := 0.12 + i * 0.16
				var n := 22 - i * 2
				for k in n:
					var a := (k + 0.5 * (i % 2)) * TAU / n
					var way := Vector3(sin(a) * cos(up) * 28.0, sin(up) * 26.0, cos(a) * cos(up) * 38.0).rotated(Vector3.UP, turn)
					tube(2.5, 0.1, 3.4, at + way * 1.03, Color(0.86, 0.85, 0.74) if i % 2 else Color(0.76, 0.77, 0.66), 4, Basis(Quaternion(Vector3.UP, way.normalized())).get_euler())


	func _bigwheel(o: Dictionary) -> void:
		var r: float = o["radius"]
		var c: Color = o["color"]
		var mid := Vector3(0, r * 1.09, 0)
		for z: float in [-1.6, 1.6]:
			for i in 36:
				var a := i * TAU / 36
				var b := (i + 1) * TAU / 36
				beam(mid + Vector3(sin(a) * r, cos(a) * r, z), mid + Vector3(sin(b) * r, cos(b) * r, z), 0.6, c, 4)
		for i in 18:
			var a := i * TAU / 18
			beam(mid, mid + Vector3(sin(a), cos(a), 0) * r, 0.18, STEEL, 3)
		for i in 28:
			var a := i * TAU / 28
			ball(Vector3(4.6, 4.6, 7.6), mid + Vector3(sin(a) * (r + 2.6), cos(a) * (r + 2.6), 0), lit(Color(0.6, 0.78, 0.88)), Vector3.ZERO, 1.0 if night else 0.25)
		beam(mid - Vector3(0, 0, 7), mid + Vector3(0, 0, 7), 2.2, c, 12)
		for x: float in [-0.36, 0.36]:
			for z: float in [-1.0, 1.0]:
				beam(Vector3(x * r, 0, z * 14.0), mid + Vector3(0, 0, z * 5.0), 1.3, c, 8)
		box(Vector3(r * 0.8, 5.0, 16.0), Vector3(0, 1.5, 0), STEEL)
		box(Vector3(r * 0.82, 1.6, 16.4), Vector3(0, 2.6, 0), GLASS)


	func _ovalwheel(_o: Dictionary) -> void:
		var yellow := Color(0.98, 0.8, 0.12)
		box(Vector3(20.0, 30.0, 14.0), Vector3(0, 14.0, -1.0), WHITE)
		windows(18.0, 14.0, 3.0, 28.0, 6, GLASS, 4.0, true, Vector3(0, 0, -1.0))
		for s: float in [-1.0, 1.0]:
			box(Vector3(3.0, 56.0, 4.0), Vector3(s * 8.0, 48.0, 4.0), yellow, Vector3.ZERO, 0.4)
			box(Vector3(1.0, 56.0, 4.4), Vector3(s * 5.4, 48.0, 4.0), RED_TRIM, Vector3.ZERO, 0.4)
		for i in 10:
			var a := i * PI / 9 - PI / 2
			box(Vector3(3.4, 3.0, 4.0), Vector3(sin(a) * 8.0, 75.0 + cos(a) * 7.0, 4.0), yellow, Vector3(0, 0, -a), 0.4)
		for i in 14:
			box(Vector3(2.2, 2.6, 2.6), Vector3(-3.0 if i % 2 else 3.0, 26.0 + (i / 2) * 7.6, 6.2), [Color(0.9, 0.2, 0.2), Color(0.2, 0.55, 0.9), Color(0.25, 0.75, 0.4)][i % 3], Vector3.ZERO, 0.4)
		ball(Vector3(8.0, 9.0, 4.0), Vector3(0, 40.0, 7.6), Color(0.98, 0.86, 0.74))      # a jolly fisherman
		tube(4.0, 1.4, 5.0, Vector3(0, 46.0, 7.0), DARK, 10)
		for x: float in [-1.6, 1.6]:
			ball(Vector3(1.0, 1.4, 0.8), Vector3(x, 41.0, 9.4), DARK)
		box(Vector3(3.6, 0.6, 0.6), Vector3(0, 38.0, 9.5), RED_TRIM)


	const RED_TRIM := Color(0.86, 0.16, 0.16)


	## Half lion, half fish, on a wave.
	func _merlion(_o: Dictionary) -> void:
		for i in 3:
			tube(4.4 - i * 0.6, 4.0 - i * 0.6, 0.8, Vector3(0, i * 0.8, 0), Color(0.5, 0.72, 0.85), 14)
		for i in 6:
			ball(Vector3(3.0 - i * 0.16, 1.9, 2.8 - i * 0.1), Vector3(0, 2.6 + i * 0.75, -0.9 + absf(i - 2.4) * 0.32), WHITE.darkened(0.06 * (i % 2)))
		beam(Vector3(0, 2.6, -1.4), Vector3(0, 4.6, -3.2), 0.6, WHITE)
		for s: float in [-1.0, 1.0]:
			box(Vector3(1.6, 0.4, 0.9), Vector3(s * 0.7, 5.0, -3.4), WHITE, Vector3(0, 0, s * 0.5))
		var mane := Color(0.8, 0.77, 0.7)
		for r in 2:
			for i in 14:
				var a := i * TAU / 14 + r * 0.2
				var out := Vector3(sin(a), cos(a), 0)
				beam(Vector3(0, 7.5, 0.4 - r * 0.9), Vector3(0, 7.5, -0.2 - r * 1.1) + out * (2.5 - r * 0.2), 0.42, mane.darkened(0.08 * ((i + r) % 2)), 5)
		ball(Vector3(2.7, 2.9, 2.6), Vector3(0, 7.6, 0.8), WHITE)
		ball(Vector3(1.0, 0.7, 1.2), Vector3(0, 8.0, 1.9), WHITE)
		ball(Vector3(0.7, 0.44, 0.5), Vector3(0, 8.1, 2.5), DARK)
		ball(Vector3(1.5, 0.7, 1.3), Vector3(0, 7.5, 1.8), WHITE)
		ball(Vector3(0.9, 0.7, 0.8), Vector3(0, 7.0, 1.9), DARK)
		ball(Vector3(1.2, 0.4, 1.2), Vector3(0, 6.5, 1.7), WHITE)
		for s: float in [-1.0, 1.0]:
			ball(Vector3(0.36, 0.3, 0.3), Vector3(s * 0.7, 8.4, 1.8), DARK)
			beam(Vector3(s * 0.3, 8.7, 1.9), Vector3(s * 1.1, 8.9, 1.6), 0.16, mane, 4)
			ball(Vector3(0.8, 0.8, 0.4), Vector3(s * 1.5, 9.1, 0.7), WHITE)
		for i in 7:
			var u := i / 6.0
			ball(Vector3(0.7, 0.7, 1.4), Vector3(0, 6.9 - u * u * 5.6, 2.8 + u * 5.0), Color(0.75, 0.92, 1.0), Vector3(u * 0.9, 0, 0), 0.5)


	## Petals opening around a bowl.
	func _lotus(_o: Dictionary) -> void:
		tube(9.0, 13.0, 9.0, Vector3(0, 3.0, 0), GLASS, 16)
		for i in 10:
			var a := i * TAU / 10
			var tall: float = [58.0, 42.0, 34.0, 28.0, 25.0, 25.0, 28.0, 34.0, 42.0, 50.0][i]
			var foot := Vector3(sin(a), 0, cos(a))
			var tip := foot * 30.0 + Vector3(0, tall, 0)
			var turn := Basis(Quaternion(Vector3.UP, (tip - foot * 6.0 - Vector3(0, 5, 0)).normalized())).get_euler()
			ball(Vector3(14.0, tip.distance_to(foot * 6.0), 10.0), (tip + foot * 8.0) / 2.0 + Vector3(0, 2, 0), WHITE, turn)
			ball(Vector3(8.0, 1.6, 8.0), tip + foot * -1.0, GLASS, Vector3(cos(a) * 0.5, 0, -sin(a) * 0.5))


	## An iron tower with a cabin near its top.
	func _lattice(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		var cabin: float = h * float(o.get("cabin", 0.6))
		var at := func(i: int, u: float) -> Vector3:
			var a := i * PI / 2 + PI / 4
			return Vector3(sin(a), 0, cos(a)) * lerpf(w * 0.7, w * 0.14, pow(u, 0.62)) + Vector3(0, u * cabin, 0)
		for k in 9:
			for i in 4:
				var a: Vector3 = at.call(i, k / 9.0)
				var b: Vector3 = at.call(i, (k + 1) / 9.0)
				var side: Vector3 = at.call(i + 1, (k + 1) / 9.0)
				beam(a, b, w * 0.045, c, 4)
				beam(a, side, w * 0.022, c, 3)
				beam(b, side, w * 0.022, c, 3)
		tube(w * 0.24, w * 0.3, h * 0.03, Vector3(0, cabin, 0), WHITE, 10)
		tube(w * 0.3, w * 0.3, h * 0.045, Vector3(0, cabin + h * 0.037, 0), lit(GLASS), 10, Vector3.ZERO, shine())
		tube(w * 0.32, w * 0.2, h * 0.02, Vector3(0, cabin + h * 0.07, 0), WHITE, 10)
		tube(w * 0.05, 0.1, h - cabin, Vector3(0, (h + cabin) / 2.0 + h * 0.06, 0), c, 5)


	## A Japanese castle: white walls under curved roofs on a stone base.
	func _keep(o: Dictionary) -> void:
		var w: float = o["wide"]
		var n: int = o["tiers"]
		tube(w * 0.82, w * 0.68, w * 0.36, Vector3(0, w * 0.14, 0), GREY, 4, Vector3(0, PI / 4, 0))
		var y := w * 0.32
		for i in n:
			var s := w * (0.86 - 0.13 * i)
			var h := w * 0.17
			box(Vector3(s, h, s * 0.9), Vector3(0, y + h / 2.0, 0), o["color"])
			windows(s, s * 0.9, y + h * 0.25, y + h * 0.75, 1, DARK, 5.0)
			_eaves(s * 1.18, h * 0.5, Vector3(0, y + h, 0), o["roof"])
			if i % 2 == 0 and i < n - 1:
				for z: float in [-1.0, 1.0]:
					gable(Vector3(s * 0.44, h * 0.6, 3.0), Vector3(0, y + h * 1.2, z * s * 0.44), o["roof"])
			y += h * 1.28
		gable(Vector3(w * 0.34, w * 0.13, w * 0.46), Vector3(0, y + w * 0.05, 0), o["roof"], Vector3(0, PI / 2, 0))
		for x: float in [-1.0, 1.0]:
			beam(Vector3(x * w * 0.21, y + w * 0.1, 0), Vector3(x * w * 0.23, y + w * 0.17, 0), 0.5, GOLD)

	func _eaves(w: float, h: float, at: Vector3, c: Color) -> void:
		tube(w * 0.7071, w * 0.5, h * 0.45, at + Vector3(0, h * 0.2, 0), c, 4, Vector3(0, PI / 4, 0))
		tube(w * 0.5, w * 0.3, h * 0.8, at + Vector3(0, h * 0.8, 0), c.darkened(0.06), 4, Vector3(0, PI / 4, 0))
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				box(Vector3(w * 0.05, h * 0.24, w * 0.05), at + Vector3(x * w, h * 0.2, z * w), c.lightened(0.12))


	func _pagoda(o: Dictionary) -> void:
		var w: float = o["wide"]
		var steps := int(o.get("base", 2))
		var y := 0.0
		for i in steps:
			var s := w * (1.4 - 0.06 * i)
			box(Vector3(s, 1.6, s), Vector3(0, y + 0.1, 0), BRICK.darkened(0.08 * (i % 2)))
			y += 0.85
		box(Vector3(w * 0.24, y, w * 0.6), Vector3(0, y / 2.0, w * 0.6), STONE, Vector3(0.25, 0, 0))
		for i in int(o["tiers"]):
			var s := w * (0.72 - 0.17 * i)
			var h := w * (0.32 - 0.03 * i)
			box(Vector3(s, h, s), Vector3(0, y + h / 2.0, 0), o["color"])
			for k in 4:
				var a := k * PI / 2
				for x: float in [-0.28, 0.0, 0.28]:
					box(Vector3(s * 0.13, h * 0.6, 0.4), Vector3(sin(a), 0, cos(a)) * s * 0.5 + Vector3(cos(a), 0, -sin(a)) * x * s + Vector3(0, y + h * 0.42, 0), lit(Color(0.3, 0.18, 0.12)), Vector3(0, a, 0), shine())
				for x: float in [-0.5, 0.5]:
					beam(Vector3(sin(a), 0, cos(a)) * s * 0.5 + Vector3(cos(a), 0, -sin(a)) * x * s + Vector3(0, y + h * 0.55, 0), Vector3(sin(a), 0, cos(a)) * s * 0.78 + Vector3(cos(a), 0, -sin(a)) * x * s * 1.3 + Vector3(0, y + h * 0.95, 0), 0.2, Color(0.5, 0.3, 0.18), 4)
			tube(s * 1.24, s * 0.4, h * 0.5, Vector3(0, y + h * 1.16, 0), o["roof"], 4, Vector3(0, PI / 4, 0))
			box(Vector3(s * 1.76, 0.25, s * 1.76), Vector3(0, y + h * 0.92, 0), GOLD.darkened(0.2), Vector3.ZERO, 0.3)
			y += h * 1.32
		tube(w * 0.06, 0.04, w * 0.24, Vector3(0, y + w * 0.1, 0), GOLD, 8, Vector3.ZERO, 0.5)


	## A gateway with one opening or three.
	func _arch(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		var three: bool = o.get("bays", 1) == 3
		var gap := w * (0.24 if three else 0.33)
		var high := h * (0.54 if three else 0.56)
		if three:
			for s: float in [-1.0, 1.0]:
				box(Vector3(w * 0.13, h * 0.7 + 2.0, d), Vector3(s * w * 0.435, h * 0.35 - 1.0, 0), c)
				box(Vector3(w * 0.11, h * 0.7 + 2.0, d), Vector3(s * w * 0.175, h * 0.35 - 1.0, 0), c)
				box(Vector3(w * 0.16, h * 0.32, d), Vector3(s * w * 0.3, h * 0.54, 0), c)
				_ring(w * 0.07, h * 0.34, d, c, s * w * 0.3)
		else:
			for s: float in [-1.0, 1.0]:
				box(Vector3((w - gap) / 2.0, h * 0.7 + 2.0, d), Vector3(s * (w + gap) / 4.0, h * 0.35 - 1.0, 0), c)
				box(Vector3(w * 0.18, h * 0.2, 1.2), Vector3(s * (w + gap) / 4.0, h * 0.2, d / 2.0 + 0.4), c.darkened(0.1))
				box(Vector3(w * 0.18, h * 0.2, 1.2), Vector3(s * (w + gap) / 4.0, h * 0.2, -d / 2.0 - 0.4), c.darkened(0.1))
				box(Vector3(1.4, h * 0.36, d * 0.4), Vector3(s * (w / 2.0 - 0.3), h * 0.18, 0), DARK)
		box(Vector3(gap + 0.2, h * 0.7 - high, d), Vector3(0, (h * 0.7 + high) / 2.0, 0), c)
		_ring(gap / 2.0, high, d, c, 0.0)
		box(Vector3(w * 1.04, h * 0.035, d * 1.1), Vector3(0, h * 0.7, 0), c.lightened(0.18))
		box(Vector3(w, h * 0.24, d), Vector3(0, h * 0.84, 0), c)
		box(Vector3(w * 0.9, h * 0.05, d + 0.6), Vector3(0, h * 0.76, 0), c.darkened(0.1))
		box(Vector3(w * 1.04, h * 0.03, d * 1.1), Vector3(0, h * 0.965, 0), c.lightened(0.18))
		if three or o.has("crown"):
			for z: float in [-1.0, 1.0]:
				for x: float in [-0.46, -0.17, 0.17, 0.46]:
					tube(w * 0.02, w * 0.018, h * 0.56, Vector3(x * w, h * 0.4, z * (d / 2.0 + w * 0.02)), c.lightened(0.12), 8)
		if o.has("crown"):
			clock(Vector3(0, h * 0.84, d / 2.0 + 0.3), w * 0.05)
			for x: float in [-0.16, 0.0, 0.16]:
				tube(w * 0.035, w * 0.02, h * (0.24 if x == 0.0 else 0.13), Vector3(x * w, h * (1.1 if x == 0.0 else 1.04), 0), c, 8)
				ball(Vector3.ONE * w * 0.045, Vector3(x * w, h * (1.24 if x == 0.0 else 1.13), 0), c)

	## The round top of an opening.
	func _ring(r: float, y: float, d: float, c: Color, x: float) -> void:
		for i in 7:
			var a := (i / 6.0 - 0.5) * PI
			box(Vector3(r * 0.62, r * 0.34, d + 0.5), Vector3(x + sin(a) * r * 0.98, y - r * 0.9 + cos(a) * r * 0.95, 0), c.lightened(0.1), Vector3(0, 0, -a))


	## A long hall under a glass roof with a dome in the middle.
	func _glasshall(o: Dictionary) -> void:
		var w: float = o["wide"]
		var l: float = o["long"]
		var h: float = o["tall"]
		box(Vector3(w, h + 3.0, l), Vector3(0, h / 2.0 - 1.5, 0), o["color"])
		for s: float in [-1.0, 1.0]:
			for i in int(l / 7.0):
				tube(1.1, 1.0, h * 0.72, Vector3(s * (w / 2.0 + 1.2), h * 0.44, (i + 0.5) * 7.0 - l / 2.0), Color(0.93, 0.89, 0.8), 8)
		box(Vector3(w + 5.0, 1.8, l + 3.0), Vector3(0, h * 0.86, 0), Color(0.93, 0.89, 0.8))
		var glass := Color(0.62, 0.78, 0.8)
		tube(w * 0.3, w * 0.3, l * 0.94, Vector3(0, h * 0.9, 0), glass, 18, Vector3(PI / 2, 0, 0), 0.25)
		for i in 15:
			tube(w * 0.306, w * 0.306, 0.8, Vector3(0, h * 0.9, (i - 7) * l * 0.066), COPPER.darkened(0.2), 18, Vector3(PI / 2, 0, 0))
		tube(w * 0.29, w * 0.29, w * 0.98, Vector3(0, h * 0.9, 0), glass, 18, Vector3(0, 0, PI / 2), 0.25)
		dome(w * 0.62, w * 0.3, Vector3(0, h * 1.5, 0), glass)
		for i in 8:
			beam(Vector3(sin(i * TAU / 8) * w * 0.31, h * 1.5, cos(i * TAU / 8) * w * 0.31), Vector3(0, h * 1.5 + w * 0.31, 0), 0.4, COPPER.darkened(0.2), 4)
		tube(2.0, 0.1, 12.0, Vector3(0, h * 1.5 + w * 0.36, 0), COPPER, 8)
		columns(w * 0.6, 8, h * 0.72, Vector3(0, h * 0.08, l / 2.0 + 2.0), 1.4, Color(0.93, 0.89, 0.8))


	## A square hall with columns at its door and a big dome.
	func _domehall(o: Dictionary) -> void:
		var w: float = o["wide"]
		var h: float = o["tall"]
		var r: float = float(o["dome"]) / 2.0
		var drum: float = o["drum"]
		var c: Color = o["color"]
		box(Vector3(w, h + 4.0, w), Vector3(0, h / 2.0 - 2.0, 0), c)
		windows(w * 0.9, w, h * 0.08, h * 0.92, 2, DARK, 7.0)
		box(Vector3(w + 2.0, 1.2, w + 2.0), Vector3(0, h, 0), c.lightened(0.15))
		box(Vector3(w + 1.2, 1.0, w + 1.2), Vector3(0, h * 0.5, 0), c.lightened(0.15))
		columns(w * 0.4, 6, h * 0.46, Vector3(0, 0, w / 2.0 + 2.6), 1.1, c.lightened(0.15))
		columns(w * 0.34, 4, h * 0.46, Vector3(0, h * 0.52, w / 2.0 + 1.4), 1.0, c.lightened(0.15))
		box(Vector3(w * 0.46, 1.4, 5.0), Vector3(0, h * 0.49, w / 2.0 + 1.6), c.lightened(0.1))
		gable(Vector3(w * 0.44, h * 0.18, 4.0), Vector3(0, h * 1.1, w / 2.0 + 0.4), c)
		tube(r * 1.05, r * 1.0, drum, Vector3(0, h + drum / 2.0, 0), c, 24)
		for i in 16:
			var a := i * TAU / 16
			tube(r * 0.07, r * 0.06, drum * 0.66, Vector3(sin(a) * r * 1.1, h + drum * 0.4, cos(a) * r * 1.1), c.lightened(0.15), 6)
			box(Vector3(r * 0.16, drum * 0.42, 0.6), Vector3(sin(a + 0.2) * r * 1.03, h + drum * 0.42, cos(a + 0.2) * r * 1.03), lit(DARK), Vector3(0, a + 0.2, 0), shine())
		tube(r * 1.18, r * 1.18, 1.2, Vector3(0, h + drum * 0.76, 0), c.lightened(0.15), 24)
		dome(r * 2.06, r * 1.3, Vector3(0, h + drum, 0), o["roof"])
		for i in 12:
			var a := i * TAU / 12
			for k in 3:
				var u := 0.2 + k * 0.4
				var v := u + 0.4
				beam(Vector3(sin(a) * cos(u) * r * 1.05, h + drum + sin(u) * r * 1.32, cos(a) * cos(u) * r * 1.05), Vector3(sin(a) * cos(v) * r * 1.05, h + drum + sin(v) * r * 1.32, cos(a) * cos(v) * r * 1.05), r * 0.03, Color(o["roof"]).darkened(0.16), 3)
		tube(r * 0.2, r * 0.18, r * 0.6, Vector3(0, h + drum + r * 1.5, 0), c, 8)
		dome(r * 0.4, r * 0.24, Vector3(0, h + drum + r * 1.8, 0), o["roof"])
		tube(0.6, 0.05, r * 0.7, Vector3(0, h + drum + r * 2.3, 0), GOLD, 5, Vector3.ZERO, 0.5)


	func _obelisk(o: Dictionary) -> void:
		var h: float = o["tall"]
		box(Vector3(h * 0.16, h * 0.24, h * 0.16), Vector3(0, h * 0.08, 0), GREY)
		tube(h * 0.075, h * 0.05, h * 0.9, Vector3(0, h * 0.64, 0), o["color"], 4, Vector3(0, PI / 4, 0))
		tube(h * 0.05, 0.02, h * 0.08, Vector3(0, h * 1.13, 0), GOLD if o.get("gold", false) else o["color"], 4, Vector3(0, PI / 4, 0), 0.4)


	## A huge curved row of columns above steps, with chariots at both ends.
	func _colonnade(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var h: float = o["tall"]
		var c: Color = o["color"]
		for i in 12:
			box(Vector3(w * (0.36 + (0.1 if i > 5 else 0.0)), h * 0.05, d * 0.075), Vector3(0, h * 0.022 * (i + 1) - h * 0.02, d * (0.5 - i * 0.06)), c.darkened(0.05 * (i % 2)))
		for s: float in [-1.0, 1.0]:
			box(Vector3(w * 0.3, h * 0.3, d * 0.62), Vector3(s * w * 0.35, h * 0.13, 0), c.darkened(0.03))
		box(Vector3(w, h * 0.44, d * 0.46), Vector3(0, h * 0.2, -d * 0.26), c)
		box(Vector3(w * 1.01, h * 0.02, d * 0.48), Vector3(0, h * 0.42, -d * 0.26), c.lightened(0.2))
		for i in 16:
			var x := (i / 15.0 - 0.5) * 2.0
			var z := -d * 0.3 + x * x * d * 0.1
			tube(w * 0.013, w * 0.011, h * 0.27, Vector3(x * w * 0.36, h * 0.56, z), c, 8)
			box(Vector3(w * 0.056, h * 0.1, d * 0.13), Vector3(x * w * 0.36, h * 0.73, z), c, Vector3(0, -x * 0.2, 0))
			box(Vector3(w * 0.05, h * 0.27, 0.8), Vector3(x * w * 0.36, h * 0.56, z - d * 0.07), c.darkened(0.22), Vector3(0, -x * 0.2, 0))
		for s: float in [-1.0, 1.0]:
			var at := Vector3(s * w * 0.44, h * 0.42, -d * 0.2)
			box(Vector3(w * 0.12, h * 0.37, d * 0.26), at + Vector3(0, h * 0.18, 0), c)
			for x: float in [-0.036, 0.0, 0.036]:
				tube(w * 0.012, w * 0.01, h * 0.26, at + Vector3(x * w, h * 0.15, d * 0.15), c.lightened(0.1), 8)
			gable(Vector3(w * 0.13, h * 0.06, d * 0.3), at + Vector3(0, h * 0.4, 0), c)
			for k in 4:
				ball(Vector3(1.6, 3.4, 4.6), at + Vector3((k - 1.5) * 2.0, h * 0.47, 3.0), Color(0.25, 0.32, 0.3))
			beam(at + Vector3(0, h * 0.44, -2.0), at + Vector3(0, h * 0.56, -2.0), 1.0, Color(0.25, 0.32, 0.3))
			for x: float in [-1.0, 1.0]:
				box(Vector3(4.0, 3.0, 0.4), at + Vector3(x * 2.2, h * 0.55, -2.4), Color(0.25, 0.32, 0.3), Vector3(0, 0, x * 0.5))
		box(Vector3(5.0, h * 0.2, 9.0), Vector3(0, h * 0.34, d * 0.02), c)
		ball(Vector3(3.0, 5.0, 9.0), Vector3(0, h * 0.5, d * 0.02), Color(0.3, 0.38, 0.34))      # the king on his horse
		beam(Vector3(0, h * 0.5, 3.5 + d * 0.02), Vector3(0, h * 0.57, 5.4 + d * 0.02), 0.9, Color(0.3, 0.38, 0.34))
		beam(Vector3(0, h * 0.52, d * 0.02 - 0.5), Vector3(0, h * 0.61, d * 0.02 - 0.5), 1.0, Color(0.3, 0.38, 0.34))
		for x: float in [-1.0, 1.0]:
			for z: float in [-3.0, 3.0]:
				beam(Vector3(x, h * 0.43, d * 0.02 + z), Vector3(x, h * 0.49, d * 0.02 + z), 0.45, Color(0.3, 0.38, 0.34))


	func _column(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c: Color = o["color"]
		var r := h * 0.04
		for i in 3:
			box(Vector3(r * (5.4 - i), 0.7, r * (5.4 - i)), Vector3(0, i * 0.7, 0), c.darkened(0.06))
		box(Vector3(r * 3.0, h * 0.13, r * 3.0), Vector3(0, h * 0.1, 0), c)
		tube(r * 1.05, r * 0.92, h * 0.66, Vector3(0, h * 0.49, 0), c, 14)
		if o.get("spiral", false):
			for i in 60:
				var a := i * 0.62
				box(Vector3(r * 0.66, h * 0.012, 0.3), Vector3(sin(a) * r * 1.02, h * (0.17 + i * 0.0106), cos(a) * r * 1.02), c.darkened(0.2), Vector3(0, a, 0.1))
		box(Vector3(r * 2.7, h * 0.03, r * 2.7), Vector3(0, h * 0.83, 0), c.lightened(0.1))
		tube(r * 0.42, r * 0.3, h * 0.1, Vector3(0, h * 0.895, 0), c.darkened(0.2), 8)
		ball(Vector3.ONE * r * 0.44, Vector3(0, h * 0.96, 0), c.darkened(0.2))
		if o.get("lions", false):
			for i in 4:
				var a := i * PI / 2 + PI / 4
				var at := Vector3(sin(a), 0, cos(a)) * r * 3.6
				box(Vector3(2.4, 2.0, 4.6), at + Vector3(0, 1.0, 0), GREY, Vector3(0, a, 0))
				ball(Vector3(1.6, 1.4, 4.2), at + Vector3(0, 2.8, 0), DARK, Vector3(0, a, 0))
				ball(Vector3(1.6, 1.8, 1.6), at + Vector3(sin(a) * 1.7, 3.9, cos(a) * 1.7), DARK)


	func _gothicspire(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c: Color = o["color"]
		for i in 4:
			var a := i * PI / 2 + PI / 4
			var way := Vector3(sin(a), 0, cos(a))
			box(Vector3(3.4, h * 0.3, 3.4), way * 8.0 + Vector3(0, h * 0.14, 0), c, Vector3(0, a, 0))
			tent(3.0, h * 0.14, way * 8.0 + Vector3(0, h * 0.29, 0), c)
			beam(way * 8.0 + Vector3(0, h * 0.24, 0), way * 3.6 + Vector3(0, h * 0.42, 0), 0.9, c)
			box(Vector3(2.2, h * 0.4, 2.2), way * 4.4 + Vector3(0, h * 0.2, 0), c, Vector3(0, a, 0))
			tent(1.8, h * 0.1, way * 4.0 + Vector3(0, h * 0.58, 0), c)
		box(Vector3(8.6, h * 0.08, 8.6), Vector3(0, h * 0.38, 0), c.lightened(0.06))
		box(Vector3(6.4, h * 0.24, 6.4), Vector3(0, h * 0.5, 0), c)
		for i in 4:
			box(Vector3(2.2, h * 0.15, 6.7), Vector3(0, h * 0.5, 0), DARK.darkened(0.4), Vector3(0, i * PI / 2, 0))
		box(Vector3(7.4, 1.0, 7.4), Vector3(0, h * 0.62, 0), c.lightened(0.06))
		box(Vector3(4.0, h * 0.13, 4.0), Vector3(0, h * 0.69, 0), c)
		box(Vector3(5.0, 0.8, 5.0), Vector3(0, h * 0.76, 0), c.lightened(0.06))
		tent(3.6, h * 0.24, Vector3(0, h * 0.76, 0), c)
		box(Vector3(2.4, 2.4, 2.4), Vector3(0, 2.4, 0), WHITE)
		ball(Vector3(2.0, 2.8, 2.2), Vector3(0, 4.6, 0), WHITE)


	func _roundtower(o: Dictionary) -> void:
		var h: float = o["tall"]
		var r: float = float(o["wide"]) / 2.0
		var c: Color = o["color"]
		box(Vector3(r * 3.2, 7.0, r * 3.2), Vector3(0, 1.5, 0), c.darkened(0.08))
		battlements(r * 3.2, r * 3.2, 5.0, c.darkened(0.08), 1.8)
		for i in 3:
			tube(r * (1.0 - i * 0.16), r * (0.96 - i * 0.16), h * 0.34, Vector3(0, h * (0.17 + i * 0.31), 0), c, 14)
			tube(r * (1.14 - i * 0.16), r * (1.14 - i * 0.16), 0.8, Vector3(0, h * (0.34 + i * 0.31), 0), c.lightened(0.1), 14)
			for k in 4:
				box(Vector3(0.8, 2.2, r * (1.98 - i * 0.32)), Vector3(0, h * (0.2 + i * 0.3), 0), DARK, Vector3(0, k * PI / 4, 0))
		tube(0.2, 0.12, h * 0.26, Vector3(0, h * 1.1, 0), WHITE, 5)
		ball(Vector3.ONE * 1.7, Vector3(0, h * 1.16, 0), DARK)


	## Castle walls with towers around a yard.
	func _fortress(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		var c: Color = o["color"]
		var spots := [Vector2(-0.5, -0.5), Vector2(0, -0.54), Vector2(0.5, -0.5), Vector2(0.54, 0), Vector2(0.46, 0.5), Vector2(0.1, 0.52), Vector2(-0.3, 0.5), Vector2(-0.54, 0.1)]
		for i in spots.size():
			var a := Vector3(spots[i].x * w, 0, spots[i].y * d)
			var next: Vector2 = spots[(i + 1) % spots.size()]
			var b := Vector3(next.x * w, 0, next.y * d)
			var tall := 13.0 + 4.0 * (i % 3)
			box(Vector3(10.0, tall + 14.0, 10.0), a + Vector3(0, tall / 2.0 - 7.0, 0), c)
			battlements(10.4, 10.4, tall, c, 2.6, a)
			var turn := atan2(-(b.z - a.z), b.x - a.x)
			var long := a.distance_to(b)
			box(Vector3(long, 24.0, 3.0), (a + b) / 2.0 + Vector3(0, -2.0, 0), c.darkened(0.06), Vector3(0, turn, 0))
			for k in int(long / 3.4):
				box(Vector3(1.8, 1.5, 3.0), a.lerp(b, (k + 0.5) / int(long / 3.4)) + Vector3(0, 10.7, 0), c.darkened(0.06), Vector3(0, turn, 0))
		if o.get("plain", false):
			box(Vector3(w * 0.22, 26.0, d * 0.2), Vector3(-w * 0.12, 11.0, -d * 0.14), c)
			battlements(w * 0.22, d * 0.2, 24.0, c, 2.8, Vector3(-w * 0.12, 0, -d * 0.14))
		else:
			for b: Array in [[-0.2, -0.16, 0.34, 0.2, 21.0], [0.2, -0.2, 0.2, 0.3, 26.0], [0.12, 0.2, 0.36, 0.18, 17.0]]:
				var at := Vector3(b[0] * w, 0, b[1] * d)
				box(Vector3(b[2] * w, b[4], b[3] * d), at + Vector3(0, b[4] / 2.0, 0), c)
				windows(b[2] * w, b[3] * d, 6.0, b[4] - 1.0, 3, DARK, 5.0, true, at)
				gable(Vector3(b[3] * d + 1.0, 7.0, b[2] * w + 1.0), at + Vector3(0, b[4] + 3.5, 0), SLATE, Vector3(0, PI / 2, 0))
			tube(16.0, 16.0, 19.0, Vector3(w * 0.36, 6.0, d * 0.3), c, 18)      # the round battery
		tube(0.25, 0.16, 16.0, Vector3(0, 32.0, -d * 0.16), WHITE, 5)


	## A white roof stretched over masts.
	func _tent(o: Dictionary) -> void:
		var w: float = o["wide"]
		var d: float = o["deep"]
		tube(0.5, 0.5, 6.0, Vector3(0, 2.0, 0), GLASS, 24)
		var base: MeshInstance3D = p.get_child(p.get_child_count() - 1)
		base.scale = Vector3(w * 0.9, 1, d * 0.9)
		for i in 5:
			var x := (i - 2) * w * 0.2
			var s := 1.0 - absf(i - 2) * 0.13
			tube(d * 0.52 * s, d * 0.1, 8.0, Vector3(x, 8.6, 0), WHITE, 10, Vector3.ZERO, 0.25)
			tube(d * 0.1, 0.3, 6.0, Vector3(x, 15.4, 0), WHITE, 10, Vector3.ZERO, 0.25)
			for z: float in [-1.0, 1.0]:
				beam(Vector3(x, 0, z * d * 0.52), Vector3(x, 21.0, z * d * 0.16), 0.35, STEEL)


	func _gate(o: Dictionary) -> void:
		var h: float = o["tall"]
		var w: float = o["wide"]
		var c: Color = o["color"]
		for s: float in [-1.0, 1.0]:
			box(Vector3(w * 0.27, h * 0.3 + 3.0, w), Vector3(s * w * 0.365, h * 0.15 - 1.5, 0), c)
		box(Vector3(w, h * 0.38, w), Vector3(0, h * 0.44, 0), c)
		_ring(w * 0.23, h * 0.27, w, c, 0.0)
		for y: float in [0.3, 0.45, 0.63]:
			box(Vector3(w + 0.8, 0.5, w + 0.8), Vector3(0, h * y, 0), c.lightened(0.2))
		windows(w * 0.9, w, h * 0.32, h * 0.62, 2, SAND, 3.4)
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				box(Vector3(w * 0.18, h * 0.12, w * 0.18), Vector3(x * w, h * 0.66, z * w), c)
				tent(w * 0.2, h * 0.17, Vector3(x * w, h * 0.72, z * w), o["roof"])
		gable(Vector3(w * 0.92, h * 0.34, w * 0.8), Vector3(0, h * 0.8, 0), o["roof"])
		for z: float in [-0.36, 0.36]:
			tube(0.14, 0.03, h * 0.09, Vector3(0, h * 1.0, z * w), GOLD, 5, Vector3.ZERO, 0.5)


	## Two towers that hold on to each other: one of stone, one of glass with a narrow waist.
	func _dancers(_o: Dictionary) -> void:
		box(Vector3(20.0, 25.0, 18.0), Vector3(-4.0, 11.0, -3.0), Color(0.86, 0.82, 0.74))
		for f in 6:
			for i in 5:
				box(Vector3(1.9, 2.2, 0.7), Vector3(-11.6 + i * 3.7, 3.4 + f * 3.8 + sin(i * 1.3 + f) * 0.5, 6.1), lit(DARK), Vector3.ZERO, shine())
		tube(5.0, 6.4, 26.0, Vector3(-9.0, 13.0, 5.0), Color(0.9, 0.86, 0.78), 14)
		for f in 5:
			for i in 7:
				var a := (i - 3) * 0.44
				box(Vector3(1.5, 2.2, 0.8), Vector3(-9.0 + sin(a) * (5.5 + f * 0.2), 5.0 + f * 4.6, 5.0 + cos(a) * (5.4 + f * 0.2)), lit(DARK), Vector3(0, a, 0), shine())
		for i in 11:      # Fred's hair
			var a := i * TAU / 11
			beam(Vector3(-9.0, 27.0, 5.0) + Vector3(sin(a), 0.4, cos(a)) * 4.0, Vector3(-9.0, 30.0, 5.0) + Vector3(sin(a + 0.8), 0.2 * (i % 3), cos(a + 0.8)) * 5.0, 0.3, DARK, 4)
		for f in 8:
			var r := 3.2 + absf(f - 3.4) * 0.72
			var next := 3.2 + absf(f - 2.4) * 0.72
			tube(r, next, 3.2, Vector3(5.0 - f * 0.34, 3.6 + f * 3.2, 5.0), Color(0.5, 0.72, 0.8), 14, Vector3.ZERO, 0.25)
			tube(r + 0.25, r + 0.25, 0.35, Vector3(5.0 - f * 0.34, 2.0 + f * 3.2, 5.0), WHITE, 14)
		for i in 5:
			beam(Vector3(1.0 + i * 2.2, -1.0, 9.0), Vector3(2.8 + i * 1.1, 3.2, 7.0), 0.4, GREY, 6)


	## A church front that climbs in steps like pillars of lava.
	func _organ(_o: Dictionary) -> void:
		var c := Color(0.82, 0.8, 0.75)
		box(Vector3(9.0, 60.0, 9.0), Vector3(0, 28.0, 24.0), c)
		box(Vector3(6.0, 6.0, 6.0), Vector3(0, 61.0, 24.0), c)
		tent(6.0, 8.0, Vector3(0, 64.0, 24.0), c.darkened(0.1))
		box(Vector3(0.4, 5.0, 0.4), Vector3(0, 73.5, 24.0), GOLD, Vector3.ZERO, 0.4)
		box(Vector3(2.4, 0.4, 0.4), Vector3(0, 74.4, 24.0), GOLD, Vector3.ZERO, 0.4)
		for s: float in [-1.0, 1.0]:
			for i in 11:
				var tall := 50.0 * pow(1.0 - i / 12.0, 1.7) + 4.0
				box(Vector3(1.5, tall + 3.0, 3.4), Vector3(s * (4.6 + i * 1.3), tall / 2.0 - 1.5, 27.0 - i * 0.7), c.darkened(0.06 * (i % 2)))
		for x: float in [-2.6, 0.0, 2.6]:
			box(Vector3(1.0, 34.0, 0.4), Vector3(x, 30.0, 28.7), DARK)
		box(Vector3(5.0, 9.0, 0.6), Vector3(0, 4.0, 28.8), Color(0.42, 0.28, 0.18))
		clock(Vector3(0, 53.0, 28.6), 2.4)
		box(Vector3(18.0, 20.0, 46.0), Vector3(0, 9.0, -2.0), c)
		gable(Vector3(19.0, 11.0, 47.0), Vector3(0, 24.5, -2.0), Color(0.5, 0.52, 0.5))
		for s: float in [-1.0, 1.0]:
			for i in 8:
				box(Vector3(0.8, 13.0, 1.8), Vector3(s * 9.0, 11.0, -21.0 + i * 5.4), lit(DARK), Vector3.ZERO, shine())
				box(Vector3(2.0, 17.0, 1.0), Vector3(s * 9.8, 7.0, -18.4 + i * 5.4), c)
		tube(9.4, 9.4, 21.0, Vector3(0, 9.0, -25.0), c, 14)
		dome(18.8, 11.0, Vector3(0, 19.4, -25.0), c.darkened(0.08))


	## Slanted blocks of glass in six-sided pieces.
	func _honeycomb(_o: Dictionary) -> void:
		var dark := Color(0.13, 0.19, 0.26)
		box(Vector3(52.0, 44.0, 50.0), Vector3(-14.0, 19.0, 0), dark, Vector3(0, 0.12, 0.06))
		box(Vector3(46.0, 36.0, 44.0), Vector3(20.0, 15.0, -4.0), dark, Vector3(0, -0.2, -0.05))
		for r in 9:
			for i in 17:
				var x := -38.0 + i * 4.6 + (r % 2) * 2.3
				if x > 10.0 and r > 6:
					continue
				var front := Vector3(x, 3.0 + r * 4.3, 26.6 if x < 11.0 else 20.2)
				var c: Color = [Color(0.35, 0.6, 0.72), Color(0.24, 0.42, 0.56), Color(0.52, 0.76, 0.78), Color(0.86, 0.66, 0.3), Color(0.3, 0.5, 0.66)][(i * 7 + r * 3) % 5]
				tube(2.3, 2.3, 1.2, front, c, 6, Vector3(PI / 2, 0, 0), 1.2 if night else 0.3)


	## A mirrored dome resting on round tanks.
	func _pearl(_o: Dictionary) -> void:
		for i in 6:
			var a := i * TAU / 6
			tube(9.6, 9.6, 18.0, Vector3(sin(a) * 19.0, 7.0, cos(a) * 19.0), Color(0.78, 0.8, 0.8), 18)
			tube(9.8, 9.8, 0.8, Vector3(sin(a) * 19.0, 16.0, cos(a) * 19.0), WHITE, 18)
		tube(20.0, 20.0, 3.0, Vector3(0, 17.4, 0), DARK, 24)
		dome(38.0, 17.0, Vector3(0, 18.6, 0), Color(0.5, 0.68, 0.8))
		for i in 12:
			var a := i * TAU / 12
			for k in 3:
				var u := k * 0.45
				var v := u + 0.45
				beam(Vector3(sin(a) * cos(u) * 19.2, 18.6 + sin(u) * 17.2, cos(a) * cos(u) * 19.2), Vector3(sin(a) * cos(v) * 19.2, 18.6 + sin(v) * 17.2, cos(a) * cos(v) * 19.2), 0.3, WHITE, 3)


	func _bigstupa(o: Dictionary) -> void:
		var r: float = o["radius"]
		for i in 3:
			tube(r * (1.34 - i * 0.12), r * (1.3 - i * 0.12), r * 0.16, Vector3(0, r * (0.02 + i * 0.14), 0), WHITE.darkened(0.05 * (i % 2)), 24)
		dome(r * 2.0, r * 0.78, Vector3(0, r * 0.3, 0), WHITE)
		tube(r * 1.0, r * 0.98, r * 0.06, Vector3(0, r * 0.4, 0), GOLD, 24)
		box(Vector3.ONE * r * 0.46, Vector3(0, r * 1.26, 0), GOLD, Vector3.ZERO, 0.3)
		for k in 4:
			var a := k * PI / 2
			var way := Vector3(sin(a), 0, cos(a))
			var side := Vector3(cos(a), 0, -sin(a))
			for s: float in [-1.0, 1.0]:
				box(Vector3(r * 0.15, r * 0.075, 0.2), way * r * 0.235 + side * s * r * 0.11 + Vector3(0, r * 1.3, 0), WHITE, Vector3(0, a, 0))
				box(Vector3(r * 0.06, r * 0.075, 0.3), way * r * 0.238 + side * s * r * 0.11 + Vector3(0, r * 1.3, 0), Color(0.1, 0.25, 0.6), Vector3(0, a, 0))
				box(Vector3(r * 0.18, r * 0.03, 0.25), way * r * 0.235 + side * s * r * 0.11 + Vector3(0, r * 1.37, 0), DARK, Vector3(0, a, s * 0.15))
			box(Vector3(r * 0.035, r * 0.12, 0.3), way * r * 0.236 + Vector3(0, r * 1.2, 0), Color(0.1, 0.25, 0.6), Vector3(0, a, 0))
			gable(Vector3(r * 0.5, r * 0.3, 0.5), way * r * 0.24 + Vector3(0, r * 1.62, 0), GOLD, Vector3(0, a, 0))
		for k in 13:
			tube(r * (0.26 - k * 0.015), r * (0.24 - k * 0.015), r * 0.06, Vector3(0, r * (1.54 + k * 0.075), 0), GOLD, 14, Vector3.ZERO, 0.35)
		tube(r * 0.14, r * 0.14, r * 0.04, Vector3(0, r * 2.6, 0), GOLD, 14, Vector3.ZERO, 0.5)
		tube(r * 0.04, 0.02, r * 0.24, Vector3(0, r * 2.72, 0), GOLD, 6, Vector3.ZERO, 0.5)
		var flags: Array[Color] = [Color(0.2, 0.4, 0.85), WHITE, Color(0.86, 0.14, 0.14), Color(0.25, 0.65, 0.3), GOLD]
		for i in 8:
			var a := i * TAU / 8 + 0.2
			for k in 16:
				var u := (k + 0.5) / 16.0
				box(Vector3(r * 0.07, r * 0.055, 0.06), Vector3(sin(a) * u * r * 1.35, r * (2.5 - u * 2.3 - sin(u * PI) * 0.14), cos(a) * u * r * 1.35), flags[k % 5], Vector3(0, a + PI / 2, 0), 0.3)


	func _minaret(o: Dictionary) -> void:
		var h: float = o["tall"]
		var r: float = float(o["wide"]) / 2.0
		var c: Color = o["color"]
		tube(r * 1.3, r * 1.2, 3.0, Vector3(0, 0.5, 0), GREY, 12)
		tube(r, r * 0.7, h * 0.8, Vector3(0, h * 0.4, 0), c, 14)
		for i in 9:
			var a := i * 0.9
			box(Vector3(1.0, 2.4, 0.5), Vector3(sin(a), 0, cos(a)) * r * (0.98 - i * 0.032) + Vector3(0, h * (0.06 + i * 0.08), 0), DARK, Vector3(0, a, 0))
		tube(r * 0.95, r * 0.95, 1.2, Vector3(0, h * 0.8, 0), c, 14)
		tube(r * 0.56, r * 0.5, h * 0.08, Vector3(0, h * 0.85, 0), c, 12)
		dome(r * 1.1, r * 0.6, Vector3(0, h * 0.89, 0), COPPER)
		tube(r * 0.12, 0.03, h * 0.09, Vector3(0, h * 0.96, 0), GOLD, 6, Vector3.ZERO, 0.5)


	## An iron lift up to a walkway.
	func _lift(o: Dictionary) -> void:
		var h: float = o["tall"]
		var c := Color(0.4, 0.38, 0.36)
		for x: float in [-3.6, 3.6]:
			for z: float in [-3.6, 3.6]:
				box(Vector3(0.9, h, 0.9), Vector3(x, h / 2.0, z), c)
		for i in 7:
			var y := h * (i + 1) / 7.0
			box(Vector3(8.4, 0.7, 8.4), Vector3(0, y, 0), c.lightened(0.1))
			for k in 4:
				var a := k * PI / 2
				for x: float in [-1.8, 0.0, 1.8]:
					box(Vector3(0.3, h / 7.0, 0.3), Vector3(sin(a), 0, cos(a)) * 3.8 + Vector3(cos(a), 0, -sin(a)) * x + Vector3(0, y - h / 14.0, 0), c)
				tube(1.6, 1.6, 0.3, Vector3(sin(a), 0, cos(a)) * 3.9 + Vector3(0, y - 1.9, 0), c.lightened(0.06), 12, Vector3(PI / 2, a, 0) if k % 2 == 0 else Vector3(PI / 2, 0, PI / 2))
		box(Vector3(5.4, h * 0.96, 5.4), Vector3(0, h * 0.48, 0), Color(0.55, 0.42, 0.3))
		box(Vector3(11.0, 0.8, 11.0), Vector3(0, h, 0), c)
		battlements(11.0, 11.0, h + 0.3, c.lightened(0.1), 1.2)
		tube(3.0, 3.0, 4.0, Vector3(0, h + 2.4, 0), c, 8)
		tube(3.8, 0.4, 2.4, Vector3(0, h + 5.6, 0), COPPER, 8)


	## Eight big arches under a dome.
	func _rotunda(o: Dictionary) -> void:
		var h: float = o["tall"]
		var r := h * 0.36
		var c: Color = o["color"]
		for i in 8:
			var a := i * TAU / 8 + PI / 8
			var way := Vector3(sin(a), 0, cos(a))
			box(Vector3(r * 0.3, h * 0.52, r * 0.3), way * r + Vector3(0, h * 0.25, 0), c, Vector3(0, a, 0))
			for s: float in [-1.0, 1.0]:
				tube(r * 0.07, r * 0.06, h * 0.42, way * r * 1.2 + Vector3(way.z, 0, -way.x) * s * r * 0.13 + Vector3(0, h * 0.23, 0), c.lightened(0.15), 8)
			box(Vector3(r * 0.42, r * 0.1, r * 0.42), way * r * 1.12 + Vector3(0, h * 0.46, 0), c.lightened(0.15), Vector3(0, a, 0))
			var b := i * TAU / 8
			var out := Vector3(sin(b), 0, cos(b)) * r * 0.94
			box(Vector3(r * 0.66, h * 0.1, r * 0.26), out + Vector3(0, h * 0.47, 0), c, Vector3(0, b, 0))
		tube(r * 1.16, r * 1.16, h * 0.04, Vector3(0, h * 0.53, 0), c.lightened(0.15), 8, Vector3(0, PI / 8, 0))
		tube(r * 1.04, r * 1.0, h * 0.13, Vector3(0, h * 0.61, 0), c, 8, Vector3(0, PI / 8, 0))
		tube(r * 1.06, r * 1.06, h * 0.03, Vector3(0, h * 0.68, 0), c.lightened(0.15), 8, Vector3(0, PI / 8, 0))
		dome(r * 1.94, h * 0.28, Vector3(0, h * 0.69, 0), Color(0.86, 0.56, 0.38))


	## A very tall figure with open arms.
	func _openarms(_o: Dictionary) -> void:
		var c := Color(0.86, 0.87, 0.84)
		box(Vector3(11.0, 6.0, 11.0), Vector3(0, 0, 0), GREY)
		box(Vector3(6.4, 8.0, 6.4), Vector3(0, 4.0, 0), DARK)
		tube(4.0, 2.7, 19.0, Vector3(0, 17.5, 0), c, 12)
		for i in 7:
			var a := (i - 3) * 0.42
			beam(Vector3(sin(a) * 3.8, 8.4, cos(a) * 3.8), Vector3(sin(a) * 2.7, 25.0, cos(a) * 2.7), 0.4, c.darkened(0.08), 5)
		ball(Vector3(7.0, 6.4, 5.0), Vector3(0, 27.6, 0), c)
		for s: float in [-1.0, 1.0]:
			beam(Vector3(s * 2.0, 29.6, 0), Vector3(s * 12.4, 29.4, 0), 1.25, c, 8)
			beam(Vector3(s * 2.0, 27.8, 0), Vector3(s * 9.8, 27.9, 0), 1.3, c.darkened(0.04), 8)
			ball(Vector3(2.8, 1.0, 1.5), Vector3(s * 13.8, 29.4, 0), c)
		tube(0.9, 0.9, 2.0, Vector3(0, 31.4, 0), c, 8)
		ball(Vector3(2.8, 3.7, 3.0), Vector3(0, 33.8, 0.3), c)
		ball(Vector3(3.3, 3.8, 2.6), Vector3(0, 33.4, -0.4), c.darkened(0.08))
