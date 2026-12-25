class_name Roadside
extends RefCounted
## Small models for custom maps. Each faces +Z, toward the road, and is built once and then stamped many times.

const WHITE := Color(0.96, 0.95, 0.9)
const WOOD := Color(0.5, 0.32, 0.2)
const RED := Color(0.86, 0.14, 0.14)
const GOLD := Color(1.0, 0.76, 0.22)


static func _p(color: Color, glow := 0.08) -> StandardMaterial3D:
	return SetPieces.paint(color, glow)


static func make(kind: String, night: bool) -> Node3D:
	var p := Node3D.new()
	var B := func(x: float, y: float, z: float, at: Vector3, c: Color, turn := Vector3.ZERO, glow := 0.08) -> void:
		SetPieces.box(p, Vector3(x, y, z), at, _p(c, glow), turn)
	var T := func(low: float, high: float, tall: float, at: Vector3, c: Color, sides := 10, turn := Vector3.ZERO, glow := 0.08) -> void:
		SetPieces.tube(p, low, high, tall, at, _p(c, glow), turn, sides)
	var O := func(size: Vector3, at: Vector3, c: Color, glow := 0.08) -> void:
		SetPieces.ball(p, size, at, _p(c, glow))
	match kind:
		"lamp":
			T.call(0.12, 0.08, 6.4, Vector3(0, 3.2, 0), Color(0.2, 0.22, 0.3), 6)
			B.call(0.14, 0.14, 1.9, Vector3(0, 6.3, 0.85), Color(0.2, 0.22, 0.3))
			B.call(0.42, 0.16, 0.9, Vector3(0, 6.22, 1.6), Color(1.0, 0.9, 0.6), Vector3.ZERO, 2.4 if night else 0.3)
		"bus":
			B.call(4.2, 0.18, 1.8, Vector3(0, 2.7, 0), Color(0.16, 0.42, 0.72))
			B.call(4.0, 2.0, 0.1, Vector3(0, 1.55, -0.8), Color(0.62, 0.8, 0.9))
			B.call(3.0, 0.14, 0.6, Vector3(0, 0.65, -0.4), WOOD)
			for x: float in [-1.95, 1.95]:
				B.call(0.12, 2.7, 0.12, Vector3(x, 1.35, 0.7), Color(0.25, 0.27, 0.34))
			T.call(0.06, 0.06, 3.2, Vector3(2.7, 1.6, 0.8), Color(0.3, 0.3, 0.36), 6)
			B.call(0.8, 0.8, 0.1, Vector3(2.7, 3.2, 0.8), Color(0.16, 0.42, 0.72))
		"cafe":
			for x: float in [-1.5, 1.5]:
				T.call(0.06, 0.06, 2.6, Vector3(x, 1.3, 0), WHITE, 6)
				T.call(1.5, 0.05, 0.7, Vector3(x, 2.8, 0), RED if x < 0 else Color(0.98, 0.9, 0.7), 8)
				T.call(0.6, 0.6, 0.08, Vector3(x, 0.95, 0), WOOD)
				for s: float in [-0.95, 0.95]:
					B.call(0.5, 0.1, 0.5, Vector3(x + s, 0.6, 0.1), Color(0.2, 0.45, 0.4))
					B.call(0.08, 0.7, 0.5, Vector3(x + s * 1.24, 0.95, 0.1), Color(0.2, 0.45, 0.4))
		"fuel":
			B.call(13.0, 0.9, 8.0, Vector3(0, 6.0, 0), WHITE)
			B.call(13.1, 0.35, 8.1, Vector3(0, 5.8, 0), Color(0.95, 0.45, 0.1), Vector3.ZERO, 0.8)
			for x: float in [-4.0, 4.0]:
				T.call(0.3, 0.3, 5.6, Vector3(x, 2.8, 0), Color(0.8, 0.8, 0.84), 8)
				B.call(1.0, 2.0, 0.8, Vector3(x + 1.4, 1.0, 0), RED)
				B.call(0.7, 0.6, 0.86, Vector3(x + 1.4, 1.5, 0), Color(0.1, 0.12, 0.2))
			B.call(9.0, 3.4, 4.0, Vector3(0, 1.7, -6.5), Color(0.92, 0.9, 0.84))
		"stadium":
			for k in 20:
				var a := TAU * k / 20.0
				B.call(8.4, 9.0, 5.0, Vector3(sin(a) * 24.0, 4.5, cos(a) * 24.0), WHITE if k % 2 else Color(0.8, 0.26, 0.24), Vector3(0, a, 0))
			for k in 4:
				var a := TAU * k / 4.0 + 0.78
				T.call(0.4, 0.3, 20.0, Vector3(sin(a) * 27.0, 10.0, cos(a) * 27.0), Color(0.7, 0.72, 0.78), 6)
				B.call(4.0, 2.4, 0.5, Vector3(sin(a) * 27.0, 21.0, cos(a) * 27.0), Color(1, 1, 0.85), Vector3(0, a, 0), 0.9)
		"muslim":
			var stone := Color(0.9, 0.86, 0.78)
			var lead := Color(0.42, 0.52, 0.6)
			B.call(13.0, 7.0, 13.0, Vector3(0, 3.0, 0), stone)
			T.call(5.6, 5.6, 2.4, Vector3(0, 7.6, 0), stone, 16)
			O.call(Vector3(11.4, 10.0, 11.4), Vector3(0, 8.8, 0), lead)
			for x: float in [-4.6, 4.6]:
				for z: float in [-4.6, 4.6]:
					O.call(Vector3(4.2, 4.0, 4.2), Vector3(x, 6.8, z), lead)
			T.call(0.12, 0.02, 2.0, Vector3(0, 14.6, 0), GOLD, 6, Vector3.ZERO, 0.6)
			for x: float in [-7.6, 7.6]:
				T.call(1.0, 0.85, 19.0, Vector3(x, 9.0, 5.0), stone, 10)
				for y: float in [12.0, 16.0]:
					T.call(1.5, 1.5, 0.5, Vector3(x, y, 5.0), Color(0.98, 0.96, 0.9), 10)
				T.call(0.95, 0.04, 5.0, Vector3(x, 21.0, 5.0), lead, 10)
			for x: float in [-3.6, 0.0, 3.6]:
				B.call(1.9, 3.8, 0.3, Vector3(x, 2.0, 6.5), Color(0.2, 0.4, 0.5))
		"christian":
			var stone := Color(0.93, 0.89, 0.8)
			B.call(9.0, 8.0, 15.0, Vector3(0, 3.5, -2.0), stone)
			for s: float in [-1.0, 1.0]:
				B.call(6.0, 0.4, 15.6, Vector3(s * 2.4, 9.1, -2.0), Color(0.6, 0.3, 0.24), Vector3(0, 0, -s * 0.72))
			B.call(4.6, 15.0, 4.6, Vector3(0, 7.0, 6.6), stone)
			T.call(3.4, 0.1, 8.0, Vector3(0, 18.4, 6.6), Color(0.35, 0.45, 0.46), 4, Vector3(0, PI / 4, 0))
			B.call(0.2, 2.0, 0.2, Vector3(0, 23.2, 6.6), GOLD, Vector3.ZERO, 0.6)
			B.call(1.2, 0.2, 0.2, Vector3(0, 23.4, 6.6), GOLD, Vector3.ZERO, 0.6)
			B.call(1.8, 3.4, 0.3, Vector3(0, 1.7, 9.0), WOOD)
			T.call(0.9, 0.9, 0.3, Vector3(0, 9.0, 9.0), Color(0.3, 0.5, 0.75), 14, Vector3(PI / 2, 0, 0))
		"buddhist", "shinto":
			for k in 4:
				var w := 9.0 - k * 1.7
				B.call(w * 0.7, 3.0, w * 0.7, Vector3(0, 1.6 + k * 4.0, 0), Color(0.8, 0.2, 0.14))
				T.call(w * 0.86, w * 0.42, 1.2, Vector3(0, 3.7 + k * 4.0, 0), Color(0.2, 0.3, 0.34), 4, Vector3(0, PI / 4, 0))
			T.call(0.2, 0.04, 5.0, Vector3(0, 18.5, 0), GOLD, 6, Vector3.ZERO, 0.6)
			for x: float in [-3.4, 3.4]:
				T.call(0.38, 0.32, 6.0, Vector3(x, 3.0, 8.0), RED, 10)
			B.call(9.4, 0.6, 0.8, Vector3(0, 6.3, 8.0), RED)
			B.call(7.6, 0.45, 0.5, Vector3(0, 5.0, 8.0), RED)
		"hindu":
			for k in 7:
				var w := 9.5 - k * 1.15
				B.call(w, 2.0, w, Vector3(0, 1.0 + k * 1.95, 0), [Color(0.98, 0.62, 0.2), Color(0.9, 0.36, 0.5), Color(0.3, 0.68, 0.7), Color(0.98, 0.84, 0.4)][k % 4])
			O.call(Vector3(2.4, 3.0, 2.4), Vector3(0, 15.0, 0), GOLD, 0.5)
			B.call(2.4, 3.4, 0.4, Vector3(0, 1.7, 4.8), WOOD)
		"jewish":
			B.call(11.0, 8.0, 12.0, Vector3(0, 3.5, 0), Color(0.93, 0.86, 0.7))
			O.call(Vector3(8.0, 6.0, 8.0), Vector3(0, 7.6, 0), Color(0.3, 0.5, 0.66))
			T.call(1.5, 1.5, 0.3, Vector3(0, 5.4, 6.0), Color(0.3, 0.5, 0.75), 6, Vector3(PI / 2, 0, 0))
			B.call(2.2, 3.4, 0.3, Vector3(0, 1.7, 6.0), WOOD)
		"simit":   # a bright red cart stacked with sesame rings
			B.call(2.3, 1.0, 1.1, Vector3(0, 1.1, 0), RED)
			B.call(2.2, 0.9, 1.0, Vector3(0, 2.05, 0), Color(0.75, 0.88, 0.94))
			for k in 6:
				T.call(0.3, 0.3, 0.16, Vector3(-0.75 + (k % 3) * 0.75, 1.75 + (k / 3) * 0.3, 0.2), Color(0.76, 0.46, 0.18), 10)
			for x: float in [-1.1, 1.1]:
				B.call(0.08, 1.4, 0.08, Vector3(x, 2.9, 0), GOLD)
				T.call(0.5, 0.5, 0.14, Vector3(x * 0.8, 0.5, 0.62), Color(0.15, 0.13, 0.16), 14, Vector3(PI / 2, 0, 0))
			for k in 4:
				B.call(0.66, 0.12, 1.7, Vector3(-0.99 + k * 0.66, 3.6, 0.1), RED if k % 2 else WHITE)
		"nazar":   # the blue eye that keeps bad luck away
			T.call(0.12, 0.12, 2.2, Vector3(0, 1.1, 0), WOOD, 6)
			for ring: Array in [[1.3, 0.2, Color(0.05, 0.2, 0.75)], [0.92, 0.26, WHITE], [0.62, 0.32, Color(0.35, 0.72, 0.95)], [0.3, 0.38, Color(0.03, 0.04, 0.1)]]:
				T.call(ring[0], ring[0], ring[1], Vector3(0, 3.2, 0), ring[2], 20, Vector3(PI / 2, 0, 0), 0.3)
		"scooter":
			for z: float in [-0.7, 0.7]:
				T.call(0.32, 0.32, 0.16, Vector3(z, 0.32, 0), Color(0.12, 0.12, 0.14), 12, Vector3(PI / 2, 0, 0))
			B.call(1.2, 0.3, 0.42, Vector3(-0.1, 0.55, 0), Color(0.3, 0.75, 0.7))
			B.call(0.7, 0.45, 0.46, Vector3(-0.45, 0.85, 0), Color(0.3, 0.75, 0.7))
			B.call(0.8, 0.12, 0.42, Vector3(-0.4, 1.14, 0), WOOD)
			B.call(0.12, 1.0, 0.44, Vector3(0.62, 0.9, 0), Color(0.3, 0.75, 0.7), Vector3(0, 0, 0.25))
			B.call(0.1, 0.1, 0.9, Vector3(0.5, 1.42, 0), Color(0.2, 0.2, 0.24))
		"boat":
			B.call(3.8, 0.7, 1.3, Vector3(0, 0.6, 0), Color(0.16, 0.45, 0.8))
			B.call(3.9, 0.16, 1.4, Vector3(0, 1.0, 0), WHITE)
			B.call(1.0, 0.9, 0.9, Vector3(-0.8, 1.5, 0), WHITE)
			T.call(0.06, 0.05, 3.4, Vector3(0.5, 2.6, 0), WOOD, 6)
		"phonebox":
			B.call(1.1, 2.7, 1.1, Vector3(0, 1.35, 0), RED)
			B.call(0.8, 1.7, 1.14, Vector3(0, 1.45, 0), Color(0.72, 0.86, 0.92))
			B.call(1.14, 1.7, 0.8, Vector3(0, 1.45, 0), Color(0.72, 0.86, 0.92))
			B.call(1.2, 0.22, 1.2, Vector3(0, 2.7, 0), RED)
			for y: float in [1.0, 1.5, 2.0]:
				B.call(0.84, 0.06, 1.18, Vector3(0, y, 0), RED)
		"barrels":
			for at: Vector3 in [Vector3(-0.65, 0.65, 0), Vector3(0.65, 0.65, 0), Vector3(0, 1.75, 0)]:
				T.call(0.55, 0.55, 1.3, at, Color(0.6, 0.38, 0.2), 12, Vector3(PI / 2, 0, 0))
				T.call(0.58, 0.58, 0.16, at + Vector3(0, 0, 0.4), Color(0.25, 0.25, 0.3), 12, Vector3(PI / 2, 0, 0))
		"logs":
			for k in 6:
				var row := 0 if k < 3 else (1 if k < 5 else 2)
				var x: float = [-0.95, 0.0, 0.95, -0.48, 0.48, 0.0][k]
				T.call(0.46, 0.46, 2.6, Vector3(x, 0.46 + row * 0.82, 0), WOOD, 10, Vector3(PI / 2, 0, 0))
				T.call(0.38, 0.38, 2.64, Vector3(x, 0.46 + row * 0.82, 0), Color(0.86, 0.68, 0.45), 10, Vector3(PI / 2, 0, 0))
		"camel":
			var fur := Color(0.78, 0.56, 0.32)
			O.call(Vector3(2.4, 1.2, 1.0), Vector3(0, 1.9, 0), fur)
			O.call(Vector3(0.9, 1.0, 0.8), Vector3(0, 2.5, 0), fur)
			B.call(1.0, 0.3, 1.1, Vector3(0, 2.35, 0), RED)
			B.call(0.35, 1.5, 0.35, Vector3(1.3, 2.4, 0), fur, Vector3(0, 0, -0.35))
			O.call(Vector3(0.9, 0.5, 0.45), Vector3(1.75, 3.1, 0), fur)
			for x: float in [-0.75, 0.75]:
				for z: float in [-0.3, 0.3]:
					B.call(0.2, 1.5, 0.2, Vector3(x, 0.75, z), fur)
		"pots":
			for k in 3:
				var c: Color = [Color(0.76, 0.4, 0.24), Color(0.2, 0.55, 0.62), Color(0.9, 0.7, 0.35)][k]
				O.call(Vector3(1.0, 1.1, 1.0) * (1.0 + k * 0.12), Vector3(-1.1 + k * 1.1, 0.55, 0), c)
				T.call(0.26, 0.4, 0.4, Vector3(-1.1 + k * 1.1, 1.2, 0), c)
		"drums":
			for k in 3:
				T.call(0.35, 0.55, 1.2 + k * 0.25, Vector3(-1.1 + k * 1.1, 0.6 + k * 0.12, 0), [RED, Color(0.2, 0.6, 0.35), GOLD][k], 10)
				T.call(0.57, 0.57, 0.12, Vector3(-1.1 + k * 1.1, 1.24 + k * 0.25, 0), WHITE, 10)
		"fruit":
			B.call(3.0, 0.9, 1.2, Vector3(0, 0.7, 0), WOOD)
			for k in 10:
				O.call(Vector3.ONE * 0.5, Vector3(-1.2 + (k % 5) * 0.6, 1.3, -0.25 + (k / 5) * 0.5), [Color(1.0, 0.55, 0.1), Color(0.9, 0.15, 0.15), Color(0.4, 0.75, 0.2)][k % 3])
			for x: float in [-1.4, 1.4]:
				B.call(0.1, 2.8, 0.1, Vector3(x, 1.4, -0.5), WOOD)
			for k in 5:
				B.call(0.64, 0.12, 1.9, Vector3(-1.28 + k * 0.64, 2.8, 0.1), Color(0.2, 0.62, 0.4) if k % 2 else WHITE, Vector3(0.2, 0, 0))
		"rickshaw":
			B.call(2.3, 0.9, 1.3, Vector3(0, 0.85, 0), Color(0.15, 0.6, 0.3))
			B.call(1.9, 0.9, 1.25, Vector3(-0.1, 1.75, 0), Color(0.98, 0.8, 0.15))
			B.call(1.2, 0.6, 1.3, Vector3(-0.1, 1.75, 0), Color(0.1, 0.12, 0.18))
			B.call(2.2, 0.14, 1.35, Vector3(-0.1, 2.25, 0), Color(0.98, 0.8, 0.15))
			for at: Vector3 in [Vector3(-0.8, 0.35, 0.6), Vector3(-0.8, 0.35, -0.6), Vector3(0.95, 0.35, 0)]:
				T.call(0.35, 0.35, 0.2, at, Color(0.1, 0.1, 0.12), 12, Vector3(PI / 2, 0, 0))
		"lantern":
			for x: float in [-1.6, 1.6]:
				T.call(0.1, 0.1, 3.6, Vector3(x, 1.8, 0), WOOD, 6)
			B.call(3.8, 0.14, 0.14, Vector3(0, 3.6, 0), WOOD)
			for x: float in [-1.0, 0.0, 1.0]:
				O.call(Vector3(0.8, 1.0, 0.8), Vector3(x, 2.9, 0), Color(0.95, 0.2, 0.14), 1.6 if night else 0.35)
				T.call(0.24, 0.24, 0.12, Vector3(x, 3.4, 0), GOLD, 8)
		"vending":
			for k in 2:
				B.call(1.1, 2.1, 0.9, Vector3(-0.6 + k * 1.2, 1.05, 0), [RED, Color(0.16, 0.4, 0.85)][k])
				B.call(0.9, 1.0, 0.1, Vector3(-0.6 + k * 1.2, 1.4, 0.44), Color(0.92, 0.97, 1.0), Vector3.ZERO, 1.4 if night else 0.3)
				B.call(0.8, 0.24, 0.1, Vector3(-0.6 + k * 1.2, 0.4, 0.44), Color(0.1, 0.1, 0.14))
		"hydrant":
			T.call(0.34, 0.3, 1.0, Vector3(0, 0.5, 0), RED, 10)
			O.call(Vector3(0.66, 0.6, 0.66), Vector3(0, 1.05, 0), RED)
			B.call(1.1, 0.28, 0.28, Vector3(0, 0.72, 0), GOLD)
			T.call(0.42, 0.42, 0.14, Vector3(0, 0.08, 0), RED, 10)
		"mailbox":
			B.call(0.16, 1.2, 0.16, Vector3(0, 0.6, 0), WOOD)
			B.call(0.6, 0.5, 1.1, Vector3(0, 1.4, 0), Color(0.2, 0.4, 0.8))
			B.call(0.06, 0.5, 0.26, Vector3(0.34, 1.75, 0), RED)
		"surfboards":
			B.call(3.0, 0.14, 0.3, Vector3(0, 1.1, -0.25), WOOD)
			for k in 4:
				O.call(Vector3(0.62, 3.2, 0.16), Vector3(-1.1 + k * 0.74, 1.6, 0), [GOLD, Color(0.95, 0.4, 0.45), Color(0.25, 0.75, 0.85), WHITE][k])
	return p
