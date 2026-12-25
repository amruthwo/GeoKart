class_name BayPieces
extends RefCounted
## San Francisco landmarks and props.

const RED := Color(0.86, 0.24, 0.13)
const CREAM := Color(0.93, 0.9, 0.82)


static func coit(p: Node3D) -> void:
	var stone := SetPieces.paint(CREAM, 0.05)
	SetPieces.box(p, Vector3(18, 8, 18), Vector3(0, 2, 0), stone)
	SetPieces.tube(p, 6.2, 5.6, 46, Vector3(0, 27, 0), stone, Vector3.ZERO, 20)
	for k in 10:
		var a := TAU * k / 10
		SetPieces.box(p, Vector3(1.5, 5.0, 0.6), Vector3(sin(a) * 5.6, 45, cos(a) * 5.6), SetPieces.paint(Color(0.25, 0.3, 0.4), 0.0), Vector3(0, a, 0))
	SetPieces.tube(p, 5.0, 4.8, 4, Vector3(0, 52, 0), stone, Vector3.ZERO, 20)


static func pyramid(p: Node3D) -> void:
	var light := SetPieces.paint(Color(0.92, 0.92, 0.9), 0.1)
	var dark := SetPieces.paint(Color(0.5, 0.56, 0.64), 0.05)
	var tiers := 26
	for k in tiers:
		var low := 26.0 * (1.0 - float(k) / tiers) + 1.0
		var high := 26.0 * (1.0 - float(k + 1) / tiers) + 1.0
		SetPieces.tube(p, low, high, 5.6, Vector3(0, 2.8 + k * 5.6, 0), dark if k % 2 and k < 21 else light, Vector3(0, PI / 4, 0), 4)
	SetPieces.tube(p, 1.0, 0.1, 20, Vector3(0, tiers * 5.6 + 10, 0), light, Vector3.ZERO, 6)


static func church(p: Node3D) -> void:
	var stone := SetPieces.paint(Color(0.95, 0.93, 0.88), 0.08)
	var shade := SetPieces.paint(Color(0.45, 0.5, 0.6), 0.0)
	SetPieces.box(p, Vector3(12, 14, 15), Vector3(0, 6, -5), stone)
	SetPieces.tube(p, 1.6, 1.6, 0.4, Vector3(0, 9, 2.6), shade, Vector3(PI / 2, 0, 0), 16)
	for x: float in [-4.6, 4.6]:
		SetPieces.box(p, Vector3(4.2, 20, 4.2), Vector3(x, 9, 1.5), stone)
		SetPieces.box(p, Vector3(1.4, 4, 0.3), Vector3(x, 15, 3.7), shade)
		SetPieces.tube(p, 2.7, 0.15, 12, Vector3(x, 25, 1.5), stone, Vector3(0, PI / 4, 0), 4)
	SetPieces.box(p, Vector3(2.2, 4, 0.3), Vector3(0, 2, 2.65), shade)


## The Golden Grate Bridge, seen across the water.
static func bridge(p: Node3D) -> void:
	var steel := SetPieces.paint(RED, 0.25)
	var gap := 150.0
	for x: float in [-gap, gap]:
		for z: float in [-6.0, 6.0]:
			SetPieces.box(p, Vector3(6, 64, 4), Vector3(x, 32, z), steel)
			SetPieces.box(p, Vector3(4.6, 44, 3), Vector3(x, 86, z), steel)
		for y: float in [30.0, 58.0, 74.0, 90.0, 105.0]:
			SetPieces.box(p, Vector3(4, 4.5, 12), Vector3(x, y, 0), steel)
	SetPieces.box(p, Vector3(gap * 4.2, 3.4, 13), Vector3(0, 30, 0), steel)
	var rope := func(x: float) -> float:
		var u := x / gap
		return 34.0 + 73.0 * u * u if absf(u) <= 1.0 else maxf(107.0 - (absf(u) - 1.0) * 76.0, 32.0)
	for z: float in [-6.0, 6.0]:
		var x := -gap * 2.0
		while x < gap * 2.0:
			var a := Vector3(x, rope.call(x), z)
			var b := Vector3(x + 15.0, rope.call(x + 15.0), z)
			SetPieces.box(p, Vector3(a.distance_to(b) + 0.4, 1.7, 1.7), (a + b) / 2.0, steel, Vector3(0, 0, atan2(b.y - a.y, b.x - a.x)))
			SetPieces.box(p, Vector3(0.6, a.y - 30.0, 0.6), Vector3(x, (a.y + 30.0) / 2.0, z), steel)
			x += 15.0


static func prison(p: Node3D) -> void:
	var rock := SetPieces.paint(Color(0.5, 0.45, 0.38), 0.0)
	var wall := SetPieces.paint(Color(0.86, 0.82, 0.74), 0.08)
	SetPieces.ball(p, Vector3(170, 34, 80), Vector3(0, 0, 0), rock)
	SetPieces.ball(p, Vector3(110, 38, 60), Vector3(20, 4, 4), SetPieces.paint(Color(0.4, 0.5, 0.3), 0.0))
	SetPieces.box(p, Vector3(80, 16, 22), Vector3(10, 28, 0), wall)
	for k in 12:
		SetPieces.box(p, Vector3(2.4, 9, 0.6), Vector3(-25 + k * 6.4, 28, 11.2), SetPieces.paint(Color(0.3, 0.34, 0.4), 0.0))
	SetPieces.tube(p, 3, 2.2, 32, Vector3(-44, 32, 4), wall)
	SetPieces.ball(p, Vector3(5, 5, 5), Vector3(-44, 49, 4), SetPieces.paint(Color(1.0, 0.85, 0.4), 1.5))
	SetPieces.words(p, "ALCATRAZZMATAZZ", Vector3(10, 44, 11), 78, 11, Color(1.0, 0.95, 0.8))


static func crab() -> Node3D:
	var p := Node3D.new()
	var shell := SetPieces.paint(Color(0.95, 0.27, 0.12), 0.25)
	var pale := SetPieces.paint(Color(1.0, 0.62, 0.4), 0.25)
	SetPieces.ball(p, Vector3(2.0, 0.95, 1.4), Vector3(0, 0.75, 0), shell)
	for side: float in [-1.0, 1.0]:
		SetPieces.tube(p, 0.07, 0.07, 0.5, Vector3(side * 0.32, 1.35, 0.45), shell)
		SetPieces.ball(p, Vector3.ONE * 0.34, Vector3(side * 0.32, 1.65, 0.45), SetPieces.paint(Color.WHITE, 0.4))
		SetPieces.ball(p, Vector3.ONE * 0.17, Vector3(side * 0.32, 1.67, 0.6), SetPieces.paint(Color(0.05, 0.03, 0.1), 0.0))
		SetPieces.tube(p, 0.14, 0.14, 0.9, Vector3(side * 1.15, 1.0, 0.5), shell, Vector3(0, 0, -side * 0.9))
		SetPieces.ball(p, Vector3(0.75, 0.95, 0.5), Vector3(side * 1.55, 1.55, 0.6), shell)
		SetPieces.ball(p, Vector3(0.36, 0.6, 0.52), Vector3(side * 1.4, 1.85, 0.62), pale)
		for k in 3:
			SetPieces.tube(p, 0.08, 0.05, 0.95, Vector3(side * 1.1, 0.4, 0.2 - k * 0.42), shell, Vector3(0, 0, side * 0.9))
	return p


## A ship's wheel with a crab in the middle.
static func wharf_sign(p: Node3D) -> void:
	var wood := SetPieces.paint(Color(0.56, 0.32, 0.16), 0.1)
	var blue := SetPieces.paint(Color(0.12, 0.32, 0.6), 0.2)
	SetPieces.tube(p, 0.4, 0.4, 9, Vector3(0, 3.5, -0.3), wood)
	SetPieces.tube(p, 3.7, 3.7, 0.4, Vector3(0, 10.5, 0), blue, Vector3(PI / 2, 0, 0), 24)
	for k in 8:
		var a := TAU * k / 8
		SetPieces.box(p, Vector3(1.5, 0.55, 0.5), Vector3(cos(a) * 4.3, 10.5 + sin(a) * 4.3, 0), wood, Vector3(0, 0, a))
	var ring := TorusMesh.new()
	ring.inner_radius = 3.4
	ring.outer_radius = 4.0
	ring.rings = 32
	ring.ring_segments = 8
	ring.material = wood
	SetPieces.add(p, ring, Vector3(0, 10.5, 0.1), Vector3(PI / 2, 0, 0))
	var pet := crab()
	pet.position = Vector3(0, 9.2, 0.6)
	pet.scale = Vector3.ONE * 1.35
	p.add_child(pet)
	SetPieces.box(p, Vector3(10.5, 1.9, 0.4), Vector3(0, 5.2, 0.2), blue)
	SetPieces.words(p, "FISHY MAN'S DWARF", Vector3(0, 5.2, 0.5), 9.8, 1.4, Color(1.0, 0.95, 0.8))


static func cable_car(p: Node3D) -> void:
	# Built along X, side-on to the road.
	var body := SetPieces.paint(Color(0.62, 0.1, 0.12), 0.15)
	var gold := SetPieces.paint(Color(0.95, 0.75, 0.3), 0.3)
	var glass := SetPieces.paint(Color(0.16, 0.24, 0.32), 0.1)
	SetPieces.box(p, Vector3(8.6, 0.5, 2.5), Vector3(0, 0.7, 0), SetPieces.paint(Color(0.12, 0.1, 0.1), 0.0))
	SetPieces.box(p, Vector3(4.2, 1.5, 2.5), Vector3(-1.9, 1.7, 0), body)
	SetPieces.box(p, Vector3(4.0, 1.1, 2.4), Vector3(-1.9, 3.0, 0), glass)
	SetPieces.box(p, Vector3(3.9, 0.8, 1.3), Vector3(2.1, 1.35, 0), body)
	SetPieces.box(p, Vector3(4.3, 0.14, 2.56), Vector3(-1.9, 2.42, 0), gold)
	for x: float in [-3.9, 0.15, 1.4, 2.8, 4.1]:
		for z: float in [-1.15, 1.15]:
			SetPieces.box(p, Vector3(0.14, 2.8, 0.14), Vector3(x, 2.3, z), gold)
	SetPieces.box(p, Vector3(9.0, 0.3, 2.9), Vector3(0, 3.75, 0), SetPieces.paint(Color(0.93, 0.9, 0.8), 0.1))
	SetPieces.box(p, Vector3(7.0, 0.45, 1.5), Vector3(0, 4.1, 0), body)
	SetPieces.words(p, "POWELL-ISH & HYDE", Vector3(-1.9, 1.7, 1.3), 3.9, 0.75, Color(1.0, 0.9, 0.55))
