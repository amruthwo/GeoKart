class_name Roadside
extends RefCounted
## Small models for custom maps. Each faces +Z, toward the road, and is built once and then stamped many times.

const WHITE := Color(0.96, 0.95, 0.9)
const WOOD := Color(0.5, 0.32, 0.2)
const RED := Color(0.86, 0.14, 0.14)
const GOLD := Color(1.0, 0.76, 0.22)


static func _p(color: Color, glow := 0.16) -> StandardMaterial3D:
	return SetPieces.paint(color, glow)


static func make(kind: String, night: bool, wild: Array = Region.NATURE["temperate"]) -> Node3D:
	var p := Node3D.new()
	var B := func(x: float, y: float, z: float, at: Vector3, c: Color, turn := Vector3.ZERO, glow := 0.16) -> void:
		SetPieces.box(p, Vector3(x, y, z), at, _p(c, glow), turn)
	var T := func(low: float, high: float, tall: float, at: Vector3, c: Color, sides := 10, turn := Vector3.ZERO, glow := 0.16) -> void:
		SetPieces.tube(p, low, high, tall, at, _p(c, glow), turn, sides)
	var O := func(size: Vector3, at: Vector3, c: Color, glow := 0.16) -> void:
		SetPieces.ball(p, size, at, _p(c, glow))
	if kind.begins_with("giant_"):   # the town's pride, on a stone
		var model := Hazards.make(kind.trim_prefix("giant_"))
		model.scale = Vector3.ONE * 2.8
		model.position.y = 0.7
		p.add_child(model)
		T.call(2.3, 2.1, 1.4, Vector3(0, 0.0, 0), Color(0.72, 0.7, 0.66), 14)
		return p
	if Landmarks.full_size(kind):
		p.free()
		return Landmarks.make(kind, night)
	match kind:
		"terrace":   # one table of a cafe, small enough for a sidewalk
			T.call(0.05, 0.05, 2.5, Vector3(0, 1.25, 0), WHITE, 6)
			T.call(1.0, 0.05, 0.5, Vector3(0, 2.65, 0), RED, 8)
			T.call(0.42, 0.42, 0.07, Vector3(0, 0.95, 0), WOOD)
			for s: float in [-0.75, 0.75]:
				B.call(0.4, 0.08, 0.4, Vector3(s, 0.6, 0), Color(0.2, 0.45, 0.4))
				B.call(0.07, 0.6, 0.4, Vector3(s * 1.24, 0.9, 0), Color(0.2, 0.45, 0.4))
				for z: float in [-0.15, 0.15]:
					B.call(0.05, 0.6, 0.05, Vector3(s, 0.3, z), Color(0.2, 0.45, 0.4))
		"busstop":
			T.call(0.06, 0.06, 3.0, Vector3(0, 1.5, 0), Color(0.3, 0.3, 0.36), 6)
			B.call(0.7, 0.7, 0.08, Vector3(0, 2.9, 0), Color(0.16, 0.42, 0.72))
			B.call(0.44, 0.3, 0.1, Vector3(0, 2.94, 0), WHITE)
			B.call(0.5, 0.7, 0.07, Vector3(0, 1.6, 0), WHITE)
		"slot", "chips", "cards":
			SetPieces.prop(p, kind, 1)
		"dice":
			var big := Hazards.make("dice")
			big.scale = Vector3.ONE * 2.6
			p.add_child(big)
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
		"barn", "redbarn":
			var c := Color(0.68, 0.13, 0.1)
			B.call(7.0, 4.4, 9.0, Vector3(0, 1.9, 0), c)
			for s: float in [-1.0, 1.0]:
				B.call(3.0, 0.24, 9.8, Vector3(s * 2.9, 4.9, 0), Color(0.4, 0.38, 0.4), Vector3(0, 0, -s * 1.0))
				B.call(2.6, 0.24, 9.8, Vector3(s * 1.1, 6.35, 0), Color(0.4, 0.38, 0.4), Vector3(0, 0, -s * 0.42))
				B.call(0.24, 3.0, 0.1, Vector3(s * 1.5, 1.6, 4.55), WHITE)
				B.call(0.2, 4.0, 0.1, Vector3(0, 1.6, 4.55), WHITE, Vector3(0, 0, s * 0.78))
			B.call(4.6, 2.4, 8.9, Vector3(0, 5.0, 0), c)
			B.call(3.1, 0.24, 0.12, Vector3(0, 3.1, 4.55), WHITE)
			B.call(1.2, 1.2, 0.12, Vector3(0, 4.9, 4.5), WHITE)
		"silo":
			T.call(1.8, 1.8, 9.0, Vector3(0, 4.2, 0), Color(0.78, 0.8, 0.84), 14)
			O.call(Vector3(3.6, 2.8, 3.6), Vector3(0, 8.7, 0), Color(0.62, 0.65, 0.7))
			for y: float in [2.0, 4.5, 7.0]:
				T.call(1.86, 1.86, 0.14, Vector3(0, y, 0), Color(0.55, 0.57, 0.62), 14)
		"tractor":
			B.call(2.3, 0.8, 0.9, Vector3(0.5, 1.3, 0), Color(0.12, 0.5, 0.2))
			B.call(1.2, 1.3, 1.1, Vector3(-0.7, 2.1, 0), Color(0.5, 0.7, 0.78))
			B.call(1.5, 0.14, 1.4, Vector3(-0.7, 2.8, 0), Color(0.12, 0.5, 0.2))
			T.call(0.07, 0.07, 1.0, Vector3(1.1, 2.1, 0.2), Color(0.2, 0.2, 0.24), 6)
			for z: float in [-0.75, 0.75]:
				for w: Array in [[-0.8, 0.95], [1.2, 0.5]]:
					T.call(w[1], w[1], 0.4, Vector3(w[0], w[1] - 0.05, z), Color(0.1, 0.1, 0.12), 14, Vector3(PI / 2, 0, 0))
					T.call(w[1] * 0.55, w[1] * 0.55, 0.44, Vector3(w[0], w[1] - 0.05, z), GOLD, 12, Vector3(PI / 2, 0, 0))
		"windpump":
			for k in 4:
				var a := k * PI / 2 + PI / 4
				T.call(0.17, 0.11, 9.2, Vector3(sin(a) * 0.75, 4.3, cos(a) * 0.75), Color(0.6, 0.62, 0.66), 4, Vector3(-cos(a) * 0.11, 0, sin(a) * 0.11))
			for y: float in [3.0, 6.0]:
				B.call(1.9 - y * 0.17, 0.16, 1.9 - y * 0.17, Vector3(0, y, 0), Color(0.6, 0.62, 0.66))
			for k in 10:
				var a := k * TAU / 10.0
				B.call(0.5, 1.2, 0.06, Vector3(-sin(a) * 1.05, 9.0 + cos(a) * 1.05, 0.5), WHITE if k % 2 else RED, Vector3(0, 0.4, a))
			B.call(0.06, 0.9, 1.6, Vector3(0, 9.0, -1.2), RED)
		"corn", "tea", "lavender", "paddy", "vineyard":
			if kind == "paddy":
				B.call(12.0, 0.4, 9.0, Vector3(0, 0.0, 0), Color(0.5, 0.42, 0.28))
				B.call(11.2, 0.42, 8.2, Vector3(0, 0.03, 0), Color(0.45, 0.68, 0.74), Vector3.ZERO, 0.25)
			for row in 6:
				var z := -3.6 + row * 1.45
				match kind:
					"lavender":
						for k in 9:
							O.call(Vector3(1.4, 1.5, 0.95), Vector3(-5.4 + k * 1.35, 0.55, z), Color(0.5, 0.3, 0.8).lightened(0.12 * (k % 2)), 0.2)
					"tea":
						for k in 6:
							O.call(Vector3(2.4, 1.2, 1.15), Vector3(-5.2 + k * 2.1, 0.4, z), Color(0.2, 0.5, 0.2).lightened(0.05 * (k % 2)))
					"corn":
						for k in 12:
							T.call(0.32, 0.06, 2.2, Vector3(-5.5 + k, 0.95, z), Color(0.35, 0.55, 0.18).lightened(0.08 * ((k + row) % 2)), 4)
							T.call(0.09, 0.03, 0.4, Vector3(-5.5 + k, 2.15, z), GOLD, 4)
					"paddy":
						for k in 14:
							T.call(0.16, 0.05, 0.75, Vector3(-5.2 + k * 0.8, 0.5, z), Color(0.42, 0.72, 0.24), 3)
					"vineyard":
						for k in 6:
							B.call(0.1, 1.6, 0.1, Vector3(-5.4 + k * 2.1, 0.6, z), WOOD)
							O.call(Vector3(2.1, 0.85, 0.6), Vector3(-5.0 + k * 2.1, 1.2, z), Color(0.3, 0.5, 0.16).lightened(0.06 * (k % 2)))
							O.call(Vector3(0.24, 0.42, 0.24), Vector3(-5.0 + k * 2.1, 0.75, z + 0.24), Color(0.4, 0.12, 0.42))
		"olive":
			for x: float in [-3.0, 0.5, 4.0]:
				T.call(0.35, 0.18, 1.8, Vector3(x, 0.8, x * 0.2), Color(0.42, 0.36, 0.3), 6, Vector3(0, 0, 0.12))
				O.call(Vector3(2.7, 1.9, 2.5), Vector3(x, 2.5, x * 0.2), Color(0.5, 0.58, 0.4))
				O.call(Vector3(1.7, 1.4, 1.6), Vector3(x + 0.7, 3.0, x * 0.2), Color(0.58, 0.66, 0.46))
		"farmhouse":
			B.call(8.0, 4.4, 6.0, Vector3(0, 1.9, 0), Color(0.9, 0.78, 0.56))
			for s: float in [-1.0, 1.0]:
				B.call(8.8, 0.26, 3.9, Vector3(0, 4.8, s * 1.65), Color(0.74, 0.4, 0.24), Vector3(s * 0.42, 0, 0))
				B.call(0.8, 1.2, 0.1, Vector3(s * 2.5, 2.2, 3.02), Color(0.2, 0.26, 0.34))
				for t: float in [-0.65, 0.65]:
					B.call(0.45, 1.3, 0.12, Vector3(s * 2.5 + t, 2.2, 3.05), Color(0.35, 0.55, 0.7))
			B.call(1.2, 2.3, 0.12, Vector3(0, 1.0, 3.04), WOOD)
			B.call(0.8, 1.6, 0.8, Vector3(2.4, 5.6, 0), Color(0.8, 0.66, 0.5))
		"fence":
			for k in 5:
				B.call(0.18, 1.5, 0.18, Vector3(-5.0 + k * 2.5, 0.5, 0), WHITE)
			for y: float in [0.5, 1.0]:
				B.call(10.2, 0.14, 0.08, Vector3(0, y, 0.08), WHITE)
		"stonewall":
			for k in 10:
				O.call(Vector3(1.4, 1.1, 0.9), Vector3(-5.4 + k * 1.2, 0.25, 0), Color(0.58, 0.57, 0.54).lightened(0.08 * (k % 3)))
		"scarecrow":
			B.call(0.12, 2.4, 0.12, Vector3(0, 1.1, 0), WOOD)
			B.call(2.0, 0.34, 0.3, Vector3(0, 1.75, 0), Color(0.2, 0.35, 0.6))
			B.call(0.7, 1.0, 0.4, Vector3(0, 1.45, 0), Color(0.2, 0.35, 0.6))
			O.call(Vector3.ONE * 0.6, Vector3(0, 2.4, 0), Color(0.95, 0.85, 0.65))
			T.call(0.75, 0.05, 0.5, Vector3(0, 2.8, 0), Color(0.86, 0.7, 0.35), 10)
		"butte":   # a layered red tower
			var y := -0.5
			for k in 7:
				var w := 6.4 - k * 0.45 + (0.7 if k % 3 == 0 else 0.0)
				T.call(w * 0.62, w * 0.56, 2.0, Vector3(0, y + 1.0, 0), [Color(0.72, 0.34, 0.18), Color(0.86, 0.55, 0.34), Color(0.56, 0.24, 0.14), Color(0.9, 0.7, 0.5)][k % 4], 9, Vector3(0, k * 0.4, 0))
				y += 1.95
			T.call(6.5, 3.6, 2.6, Vector3(0, 0.4, 0), Color(0.78, 0.44, 0.26), 10)
		"arch":
			for k in 11:
				var a := PI * k / 10.0
				O.call(Vector3(2.6, 2.4, 2.4) * (1.35 - 0.45 * sin(a)), Vector3(cos(a) * 4.4, sin(a) * 6.6, 0), Color(0.82, 0.42, 0.22).darkened(0.12 * (k % 2)))
			O.call(Vector3(5.0, 1.8, 4.0), Vector3(-4.4, 0, 0), Color(0.7, 0.36, 0.2))
			O.call(Vector3(5.0, 1.8, 4.0), Vector3(4.4, 0, 0), Color(0.7, 0.36, 0.2))
		"hoodoo", "chimney":   # chimneys wear dark caps, and people carved windows in some
			var tones: Array = [Color(0.9, 0.55, 0.34), Color(0.96, 0.78, 0.6)] if kind == "hoodoo" else [Color(0.86, 0.74, 0.56), Color(0.93, 0.84, 0.68)]
			for k in 3:
				var at := Vector3([-2.4, 0.3, 2.6][k], 0, [0.4, -0.8, 0.5][k])
				var tall: float = [4.6, 7.0, 3.6][k]
				if kind == "chimney":
					T.call(1.5, 0.55, tall, at + Vector3(0, tall / 2.0 - 0.3, 0), tones[k % 2], 10)
					T.call(0.95, 0.1, 1.5, at + Vector3(0, tall + 0.3, 0), Color(0.42, 0.34, 0.3), 9)
					B.call(0.5, 0.8, 0.2, at + Vector3(0, tall * 0.32, 1.0), Color(0.16, 0.11, 0.1))
				else:
					for j in 5:
						T.call(0.85 - j * 0.07, 0.7 - j * 0.05 + 0.2 * (j % 2), tall / 5.0, at + Vector3(0, tall * (j + 0.5) / 5.0 - 0.2, 0), tones[j % 2], 8)
		"sequoia":
			T.call(1.7, 1.1, 5.0, Vector3(0, 2.2, 0), Color(0.6, 0.29, 0.17), 11)
			T.call(1.1, 0.6, 15.0, Vector3(0, 12.0, 0), Color(0.64, 0.32, 0.19), 10)
			for k in 6:
				var a := k * 2.4
				O.call(Vector3(5.2, 2.6, 5.2) * (1.0 - k * 0.09), Vector3(sin(a) * 1.2, 13.5 + k * 1.7, cos(a) * 1.2), Color(0.2, 0.42, 0.2).lightened(0.04 * k))
		"joshua":
			T.call(0.36, 0.28, 2.6, Vector3(0, 1.1, 0), Color(0.5, 0.4, 0.28), 7)
			for k in 4:
				var a := k * 1.57 + 0.4
				var way := Vector3(sin(a), 0, cos(a))
				T.call(0.22, 0.18, 1.7, Vector3(0, 2.9, 0) + way * 0.6, Color(0.5, 0.4, 0.28), 6, Vector3(cos(a) * 0.7, 0, -sin(a) * 0.7))
				for j in 5:
					var b := j * 1.26
					T.call(0.12, 0.0, 1.0, Vector3(sin(b) * 0.3, 3.9 + 0.25 * (k % 2), cos(b) * 0.3) + way * 1.25, Color(0.38, 0.54, 0.26), 4, Vector3(cos(b) * 0.8, 0, -sin(b) * 0.8))
		"geyser":
			T.call(3.4, 2.4, 0.5, Vector3(0, 0.1, 0), Color(0.92, 0.78, 0.55), 14)
			T.call(2.2, 2.2, 0.12, Vector3(0, 0.36, 0), Color(0.95, 0.55, 0.15), 14, Vector3.ZERO, 0.4)
			T.call(1.6, 1.6, 0.16, Vector3(0, 0.38, 0), Color(0.15, 0.7, 0.85), 14, Vector3.ZERO, 0.5)
			T.call(0.35, 0.8, 7.0, Vector3(0, 3.6, 0), Color(0.9, 0.96, 1.0), 8, Vector3.ZERO, 0.5)
			for k in 6:
				O.call(Vector3.ONE * (2.0 + 0.3 * (k % 3)), Vector3(sin(k * 1.3) * 1.0, 7.0 + k * 0.5, cos(k * 1.3) * 1.0), Color(0.96, 0.98, 1.0), 0.4)
		"parksign":   # brown boards on stone legs
			for x: float in [-1.5, 1.5]:
				B.call(0.6, 1.9, 0.6, Vector3(x, 0.7, 0), Color(0.55, 0.53, 0.5))
			B.call(3.8, 1.4, 0.24, Vector3(0, 2.1, 0), Color(0.36, 0.2, 0.12))
			B.call(3.0, 0.22, 0.28, Vector3(0, 2.4, 0), GOLD)
			B.call(2.2, 0.16, 0.28, Vector3(0, 1.95, 0), WHITE)
			T.call(0.36, 0.02, 0.6, Vector3(1.4, 1.95, 0.14), Color(0.25, 0.6, 0.3), 3)
		"tent":
			T.call(1.7, 0.04, 1.8, Vector3(0, 0.8, 0), Color(0.95, 0.5, 0.12), 4, Vector3(0, PI / 4, 0))
			B.call(0.7, 0.95, 0.1, Vector3(0, 0.4, 1.0), Color(0.2, 0.14, 0.12), Vector3(-0.55, 0, 0))
			for k in 6:
				O.call(Vector3.ONE * 0.28, Vector3(2.4 + sin(k * 1.05) * 0.5, 0.1, cos(k * 1.05) * 0.5), Color(0.5, 0.5, 0.52))
			T.call(0.28, 0.02, 0.8, Vector3(2.4, 0.4, 0), Color(1.0, 0.55, 0.1), 6, Vector3.ZERO, 1.6)
		"rv":
			B.call(6.0, 2.3, 2.1, Vector3(-0.3, 1.8, 0), WHITE)
			B.call(1.2, 1.4, 2.0, Vector3(3.1, 1.3, 0), WHITE)
			B.call(0.6, 0.7, 1.8, Vector3(3.5, 1.75, 0), Color(0.12, 0.18, 0.24))
			B.call(6.04, 0.3, 2.14, Vector3(-0.3, 1.4, 0), Color(0.9, 0.42, 0.14))
			for k in 3:
				B.call(0.9, 0.7, 2.14, Vector3(-2.4 + k * 1.7, 2.2, 0), Color(0.12, 0.18, 0.24))
			for x: float in [-2.0, 2.4]:
				T.call(0.44, 0.44, 2.2, Vector3(x, 0.42, 0), Color(0.1, 0.1, 0.12), 12, Vector3(PI / 2, 0, 0))
		"bison":
			for k in 2:
				var at := Vector3(-1.8 + k * 3.8, 0, k * 1.2)
				_beast(p, at, Color(0.42, 0.28, 0.18), Color(0.2, 0.13, 0.1), Vector3(2.2, 1.3, 1.1), 0.85, 0.1, 0.8)
				O.call(Vector3(1.4, 1.6, 1.2), at + Vector3(0.45, 1.75, 0), Color(0.27, 0.17, 0.12))
				for s: float in [-1.0, 1.0]:
					T.call(0.09, 0.02, 0.4, at + Vector3(1.4, 2.1, s * 0.4), WHITE, 5)
		"galata":
			var stone := Color(0.86, 0.76, 0.6)
			T.call(7.0, 6.6, 32.0, Vector3(0, 13.0, 0), stone, 18)
			for y: float in [4.0, 12.0, 20.0]:
				T.call(7.1, 7.1, 0.5, Vector3(0, y, 0), stone.darkened(0.15), 18)
				for k in 8:
					var a := k * TAU / 8.0
					B.call(1.1, 2.4, 0.4, Vector3(sin(a) * 6.75, y + 4.0, cos(a) * 6.75), Color(0.2, 0.17, 0.2), Vector3(0, a, 0))
			T.call(7.6, 7.6, 0.9, Vector3(0, 29.2, 0), stone.lightened(0.1), 18)
			for k in 14:
				var a := k * TAU / 14.0
				B.call(0.6, 3.6, 0.6, Vector3(sin(a) * 6.5, 31.2, cos(a) * 6.5), stone, Vector3(0, a, 0))
			T.call(5.6, 5.6, 4.0, Vector3(0, 31.2, 0), Color(1.0, 0.8, 0.5), 16, Vector3.ZERO, 1.0 if night else 0.2)
			T.call(7.6, 7.6, 0.7, Vector3(0, 33.2, 0), stone, 18)
			T.call(7.4, 0.2, 12.0, Vector3(0, 39.5, 0), Color(0.36, 0.43, 0.5), 18)
			T.call(0.12, 0.02, 3.0, Vector3(0, 46.6, 0), GOLD, 6, Vector3.ZERO, 0.6)
		"mosque":   # one of the many small ones: a dome and one minaret
			var stone := Color(0.86, 0.81, 0.72)
			var lead := Color(0.45, 0.53, 0.6)
			B.call(13.0, 8.4, 13.0, Vector3(0, 3.2, 0), stone)
			T.call(5.9, 5.6, 2.0, Vector3(0, 8.2, 0), stone, 14)
			O.call(Vector3(11.4, 9.0, 11.4), Vector3(0, 9.0, 0), lead)
			T.call(0.12, 0.02, 1.8, Vector3(0, 14.2, 0), GOLD, 6, Vector3.ZERO, 0.6)
			for x in 3:
				O.call(Vector3(3.8, 3.4, 3.8), Vector3((x - 1) * 4.2, 5.2, 8.0), lead)
				B.call(0.5, 5.4, 0.5, Vector3((x - 1.5) * 4.2, 2.6, 9.6), stone.lightened(0.1))
				for side: float in [-1.0, 1.0]:
					B.call(0.3, 3.4, 1.7, Vector3(side * 6.5, 3.6, (x - 1) * 3.8), Color(0.25, 0.35, 0.45))
			B.call(0.5, 5.4, 0.5, Vector3(6.3, 2.6, 9.6), stone.lightened(0.1))
			T.call(0.95, 0.8, 22.0, Vector3(-7.2, 9.0, 5.6), stone, 10)
			T.call(1.0, 1.5, 0.8, Vector3(-7.2, 16.4, 5.6), Color(0.96, 0.93, 0.87), 10)
			T.call(0.9, 0.04, 5.0, Vector3(-7.2, 22.4, 5.6), lead, 10)
		"grandmosque":
			var stone := Color(0.88, 0.85, 0.79)
			var lead := Color(0.45, 0.53, 0.6)
			B.call(30.0, 12.0, 30.0, Vector3(0, 4.0, 0), stone)
			B.call(21.0, 5.0, 21.0, Vector3(0, 12.0, 0), stone)
			T.call(9.4, 9.0, 4.0, Vector3(0, 16.0, 0), stone, 20)
			O.call(Vector3(18.4, 16.0, 18.4), Vector3(0, 17.6, 0), lead)
			T.call(0.2, 0.03, 3.4, Vector3(0, 27.0, 0), GOLD, 6, Vector3.ZERO, 0.6)
			for k in 4:
				var a := k * PI / 2
				O.call(Vector3(14.0, 11.0, 14.0), Vector3(sin(a) * 9.0, 11.5, cos(a) * 9.0), lead)
				var c := Vector3(sin(a + PI / 4), 0, cos(a + PI / 4))
				O.call(Vector3(7.0, 6.4, 7.0), c * 17.0 + Vector3(0, 9.6, 0), lead)
				var m := c * 23.5
				T.call(1.5, 1.2, 34.0, m + Vector3(0, 15.0, 0), stone, 12)
				for y: float in [17.0, 23.0, 29.0]:
					T.call(1.5, 2.2, 1.0, m + Vector3(0, y, 0), Color(0.96, 0.93, 0.87), 12)
				T.call(1.3, 0.05, 8.0, m + Vector3(0, 36.0, 0), lead, 12)
				for j in 5:
					B.call(2.2, 4.4, 0.4, Vector3(sin(a), 0, cos(a)) * 15.0 + Vector3(cos(a), 0, -sin(a)) * (j - 2) * 5.0 + Vector3(0, 4.5, 0), Color(0.25, 0.35, 0.45), Vector3(0, a, 0))
		"maidentower":
			B.call(12.0, 3.0, 9.0, Vector3(0, 0.6, 0), Color(0.7, 0.66, 0.6))
			B.call(7.0, 5.0, 6.0, Vector3(-1.5, 4.0, 0), WHITE)
			B.call(4.0, 11.0, 4.0, Vector3(3.0, 7.0, 0), WHITE)
			T.call(2.2, 0.1, 5.0, Vector3(3.0, 15.0, 0), Color(0.4, 0.46, 0.5), 10)
		"anitkabir":   # a columned hall on a wide flight of steps
			var stone := Color(0.93, 0.83, 0.58)
			for k in 6:
				B.call(46.0 - k * 1.2, 0.9, 34.0 - k * 1.6, Vector3(0, k * 0.85 - 0.6, 0), stone.darkened(0.06 * (k % 2)))
			B.call(30.0, 13.5, 18.0, Vector3(0, 10.0, 0), stone)
			B.call(38.0, 3.0, 27.0, Vector3(0, 18.4, 0), stone)
			B.call(27.0, 4.0, 16.0, Vector3(0, 21.4, 0), stone.darkened(0.05))
			for x in 9:
				for z: float in [-12.4, 12.4]:
					B.call(1.7, 13.0, 1.7, Vector3(-17.6 + x * 4.4, 10.6, z), stone.lightened(0.12))
			for z in 4:
				for x: float in [-17.6, 17.6]:
					B.call(1.7, 13.0, 1.7, Vector3(x, 10.6, -8.0 + z * 5.3), stone.lightened(0.12))
			T.call(0.25, 0.2, 18.0, Vector3(22.0, 9.0, 17.0), WHITE, 6)
			B.call(5.0, 3.2, 0.12, Vector3(24.6, 16.0, 17.0), Color(0.89, 0.04, 0.09), Vector3.ZERO, 0.4)
			T.call(0.8, 0.8, 0.2, Vector3(24.0, 16.0, 17.0), WHITE, 14, Vector3(PI / 2, 0, 0), 0.4)
			T.call(0.64, 0.64, 0.24, Vector3(24.2, 16.0, 17.0), Color(0.89, 0.04, 0.09), 14, Vector3(PI / 2, 0, 0), 0.4)
		"atakule", "needle":
			var tall := 62.0 if kind == "atakule" else 70.0
			T.call(4.0, 1.8, tall, Vector3(0, tall / 2.0 - 1.0, 0), Color(0.86, 0.86, 0.88), 12)
			if kind == "needle":
				for k in 3:
					var a := k * TAU / 3.0
					T.call(0.9, 0.6, tall, Vector3(sin(a) * 5.0, tall / 2.0 - 1.0, cos(a) * 5.0), WHITE, 6, Vector3(-cos(a) * 0.1, 0, sin(a) * 0.1))
			T.call(3.0, 9.0, 4.0, Vector3(0, tall, 0), WHITE if kind == "needle" else Color(0.55, 0.62, 0.7), 20)
			T.call(9.2, 8.6, 2.4, Vector3(0, tall + 3.0, 0), Color(0.25, 0.45, 0.6), 20, Vector3.ZERO, 1.0 if night else 0.2)
			T.call(9.0, 2.0, 2.6, Vector3(0, tall + 5.4, 0), Color(0.95, 0.6, 0.2) if kind == "needle" else WHITE, 20)
			T.call(0.7, 0.08, 14.0, Vector3(0, tall + 13.0, 0), WHITE, 6)
		"castle":   # walls round a hilltop, with a flag
			var stone := Color(0.76, 0.56, 0.4)
			for k in 10:
				var a := k * TAU / 10.0
				var at := Vector3(sin(a) * 22.0, 0, cos(a) * 17.0)
				B.call(5.4, 15.0 + 3.0 * (k % 2), 5.4, at + Vector3(0, 5.0, 0), stone, Vector3(0, a, 0))
				for j in 3:
					B.call(1.2, 1.4, 5.6, at + Vector3(cos(a) * (j - 1) * 2.0, 13.0 + 1.5 * (k % 2), -sin(a) * (j - 1) * 2.0), stone.lightened(0.1), Vector3(0, a, 0))
				var b := (k + 0.5) * TAU / 10.0
				B.call(13.0, 11.0, 2.0, Vector3(sin(b) * 21.0, 4.0, cos(b) * 16.2), stone.darkened(0.08), Vector3(0, b, 0))
			B.call(12.0, 20.0, 10.0, Vector3(0, 8.0, 0), stone.lightened(0.06))
			T.call(0.2, 0.14, 14.0, Vector3(0, 24.0, 0), WHITE, 6)
			B.call(6.0, 4.0, 0.14, Vector3(3.1, 28.5, 0), Color(0.89, 0.04, 0.09), Vector3.ZERO, 0.4)
			T.call(1.0, 1.0, 0.24, Vector3(2.4, 28.5, 0), WHITE, 14, Vector3(PI / 2, 0, 0), 0.4)
			T.call(0.8, 0.8, 0.28, Vector3(2.7, 28.5, 0), Color(0.89, 0.04, 0.09), 14, Vector3(PI / 2, 0, 0), 0.4)
		"eiffel":
			var iron := Color(0.5, 0.36, 0.26)
			for level: Array in [[0.0, 20.0, 24.0, 12.0], [24.0, 12.0, 26.0, 5.5], [50.0, 5.5, 60.0, 0.8]]:
				for k in 4:
					var a := k * PI / 2 + PI / 4
					var way := Vector3(sin(a), 0, cos(a))
					var from: Vector3 = way * float(level[1]) + Vector3(0, level[0], 0)
					var to: Vector3 = way * float(level[3]) + Vector3(0, level[0] + level[2], 0)
					var lean := atan2(float(level[1]) - float(level[3]), float(level[2]))
					T.call(1.7 - level[0] * 0.016, 1.3 - level[0] * 0.012, from.distance_to(to), (from + to) / 2.0, iron, 5, Vector3(-cos(a) * lean, 0, sin(a) * lean))
				B.call(level[3] * 1.75, 2.0, level[3] * 1.75, Vector3(0, level[0] + level[2], 0), iron.lightened(0.12))
			T.call(1.6, 0.9, 52.0, Vector3(0, 78.0, 0), iron, 4)
			T.call(0.3, 0.05, 9.0, Vector3(0, 113.0, 0), iron, 5)
		"bigben":
			var stone := Color(0.8, 0.66, 0.42)
			B.call(9.0, 46.0, 9.0, Vector3(0, 21.0, 0), stone)
			B.call(10.4, 10.0, 10.4, Vector3(0, 48.0, 0), stone.lightened(0.08))
			for k in 4:
				var a := k * PI / 2
				T.call(3.7, 3.7, 0.4, Vector3(sin(a) * 5.2, 48.0, cos(a) * 5.2), WHITE, 18, Vector3(PI / 2, 0, 0) if k % 2 == 0 else Vector3(PI / 2, PI / 2, 0), 1.2 if night else 0.3)
				B.call(0.4 if k % 2 == 0 else 0.7, 3.0, 0.7 if k % 2 == 0 else 0.4, Vector3(sin(a) * 5.4, 49.2, cos(a) * 5.4), Color(0.1, 0.1, 0.12))
				for x: float in [-2.6, 0.0, 2.6]:
					B.call(0.8, 40.0, 0.8, Vector3(sin(a) * 4.5 + cos(a) * x, 21.0, cos(a) * 4.5 - sin(a) * x), stone.darkened(0.14))
			T.call(7.2, 0.2, 18.0, Vector3(0, 62.0, 0), Color(0.3, 0.38, 0.38), 4, Vector3(0, PI / 4, 0))
			T.call(0.2, 0.05, 4.0, Vector3(0, 72.0, 0), GOLD, 5, Vector3.ZERO, 0.5)
		"colosseum":
			for level in 4:
				for k in 28:
					var a := k * TAU / 28.0
					if level == 3 and k > 9 and k < 23:
						continue   # the missing side
					var at := Vector3(sin(a) * 32.0, 3.6 + level * 7.2, cos(a) * 26.0)
					B.call(3.0, 7.2, 4.0, at, Color(0.85, 0.73, 0.55).darkened(0.05 * (k % 2)), Vector3(0, a, 0))
					var b := (k + 0.5) * TAU / 28.0
					B.call(4.8, 1.9, 3.6, Vector3(sin(b) * 32.0, 6.2 + level * 7.2, cos(b) * 26.0), Color(0.9, 0.79, 0.62), Vector3(0, b, 0))
		"pisa":
			var lean := Vector3(0, 0, -0.075)
			for k in 8:
				var y := 3.0 + k * 5.4
				var x := y * 0.075
				T.call(4.4, 4.4, 5.0, Vector3(x, y, 0), Color(0.82, 0.8, 0.76), 14, lean)
				T.call(5.8, 5.8, 0.7, Vector3(x + 0.2, y + 2.6, 0), WHITE, 16, lean)
				for j in 10:
					var a := j * TAU / 10.0
					T.call(0.3, 0.3, 4.8, Vector3(x + sin(a) * 5.4, y - sin(a) * 0.4, cos(a) * 5.4), WHITE, 5, lean)
		"obelisk":
			B.call(8.0, 78.0, 8.0, Vector3(0, 38.0, 0), Color(0.93, 0.91, 0.86))
			T.call(5.6, 0.1, 8.0, Vector3(0, 81.0, 0), Color(0.93, 0.91, 0.86), 4, Vector3(0, PI / 4, 0))
		"liberty":
			var copper := Color(0.4, 0.72, 0.62)
			B.call(20.0, 6.0, 20.0, Vector3(0, 2.0, 0), Color(0.7, 0.66, 0.58))
			B.call(10.0, 18.0, 10.0, Vector3(0, 13.0, 0), Color(0.8, 0.75, 0.66))
			T.call(4.6, 2.6, 20.0, Vector3(0, 32.0, 0), copper, 10)
			O.call(Vector3(4.2, 5.0, 4.2), Vector3(0, 44.6, 0), copper)
			for k in 7:
				var a := (k - 3) * 0.42
				T.call(0.3, 0.02, 3.6, Vector3(sin(a) * 3.4, 47.0 + cos(a) * 2.0, 0), copper, 4, Vector3(0, 0, -a))
			T.call(1.1, 0.8, 13.0, Vector3(-3.6, 46.0, 0), copper, 8, Vector3(0, 0, 0.22))
			T.call(0.8, 1.6, 1.6, Vector3(-5.0, 53.0, 0), copper, 8)
			O.call(Vector3(2.0, 3.0, 2.0), Vector3(-5.0, 55.0, 0), GOLD, 1.4)
			B.call(2.6, 4.4, 0.8, Vector3(3.0, 36.0, 1.8), copper.lightened(0.1), Vector3(0.2, 0, 0.2))
		"solar":   # a panel and tank that heat water on sunny roofs
			B.call(1.7, 0.1, 2.0, Vector3(0, 0.75, 0.2), Color(0.08, 0.14, 0.3), Vector3(0.6, 0, 0))
			B.call(1.8, 0.06, 2.1, Vector3(0, 0.7, 0.2), Color(0.8, 0.82, 0.86), Vector3(0.6, 0, 0))
			T.call(0.32, 0.32, 1.9, Vector3(0, 1.5, -0.8), WHITE, 10, Vector3(0, 0, PI / 2))
			for x: float in [-0.7, 0.7]:
				B.call(0.08, 1.4, 0.08, Vector3(x, 0.7, -0.8), Color(0.5, 0.52, 0.56))
		"dish":
			T.call(0.05, 0.05, 1.1, Vector3(0, 0.5, 0), Color(0.5, 0.52, 0.56), 5)
			T.call(0.12, 0.62, 0.28, Vector3(0, 1.15, 0.12), WHITE, 12, Vector3(1.0, 0, 0))
			B.call(0.05, 0.05, 0.7, Vector3(0, 1.3, 0.45), Color(0.3, 0.3, 0.34), Vector3(-0.5, 0, 0))
		"tank":
			for x: float in [-0.7, 0.7]:
				for z: float in [-0.7, 0.7]:
					B.call(0.14, 1.6, 0.14, Vector3(x, 0.7, z), Color(0.3, 0.26, 0.26))
			T.call(1.1, 1.1, 1.8, Vector3(0, 2.4, 0), Color(0.5, 0.34, 0.24), 12)
			T.call(1.25, 0.05, 0.8, Vector3(0, 3.7, 0), Color(0.34, 0.26, 0.24), 12)
		"ac":
			for x: float in [-1.0, 1.0]:
				B.call(1.5, 1.1, 1.2, Vector3(x, 0.55, 0), Color(0.78, 0.8, 0.82))
				T.call(0.42, 0.42, 0.1, Vector3(x, 1.12, 0), Color(0.2, 0.22, 0.26), 10)
		"pigeons":
			B.call(2.2, 1.8, 1.8, Vector3(0, 0.9, 0), Color(0.72, 0.5, 0.32))
			for k in 6:
				B.call(0.36, 0.36, 0.1, Vector3(-0.65 + (k % 3) * 0.65, 0.7 + (k / 3) * 0.6, 0.9), Color(0.12, 0.1, 0.1))
			for k in 4:
				O.call(Vector3(0.22, 0.24, 0.42), Vector3(-0.8 + k * 0.5, 1.95, 0.3 - (k % 2) * 0.6), Color(0.62, 0.64, 0.72))
		"bench":
			for y: float in [0.5, 0.85, 1.1]:
				B.call(2.0, 0.1 if y < 0.6 else 0.18, 0.55 if y < 0.6 else 0.08, Vector3(0, y, 0.0 if y < 0.6 else -0.3), WOOD)
			for x: float in [-0.8, 0.8]:
				B.call(0.1, 1.2, 0.5, Vector3(x, 0.3, -0.05), Color(0.16, 0.18, 0.22))
		"bin":
			T.call(0.3, 0.36, 1.2, Vector3(0, 0.4, 0), Color(0.12, 0.42, 0.3), 9)
			T.call(0.4, 0.3, 0.16, Vector3(0, 1.05, 0), Color(0.1, 0.14, 0.16), 9)
		"bollards":
			for x: float in [-1.4, 0.0, 1.4]:
				T.call(0.14, 0.12, 1.5, Vector3(x, 0.35, 0), Color(0.2, 0.22, 0.28), 8)
				T.call(0.15, 0.15, 0.14, Vector3(x, 0.85, 0), WHITE, 8)
				O.call(Vector3.ONE * 0.28, Vector3(x, 1.12, 0), Color(0.2, 0.22, 0.28))
		"planter":
			B.call(2.4, 1.0, 0.9, Vector3(0, 0.2, 0), Color(0.72, 0.66, 0.6))
			for k in 5:
				O.call(Vector3(0.62, 0.6, 0.7), Vector3(-0.96 + k * 0.48, 0.85, 0), Color(0.2, 0.46, 0.2))
				O.call(Vector3.ONE * 0.24, Vector3(-0.96 + k * 0.48, 1.16, 0.12 - (k % 2) * 0.24), [RED, GOLD, Color(0.95, 0.45, 0.75)][k % 3], 0.3)
		"hedge":
			B.call(4.1, 1.7, 0.9, Vector3(0, 0.3, 0), Color(0.16, 0.4, 0.18))
			for k in 5:
				O.call(Vector3(1.1, 0.7, 1.1), Vector3(-1.6 + k * 0.8, 1.05 + 0.08 * (k % 2), 0), Color(0.2, 0.47, 0.21))
		"bush":
			O.call(Vector3(1.9, 1.5, 1.7), Vector3(0, 0.45, 0), wild[0])
			O.call(Vector3(1.3, 1.1, 1.2), Vector3(0.8, 0.35, 0.3), wild[1])
			O.call(Vector3(1.1, 1.0, 1.1), Vector3(-0.75, 0.3, 0.35), (wild[0] as Color).lerp(wild[1], 0.5))
		"rock":
			T.call(1.0, 0.5, 1.3, Vector3(0, 0.15, 0), wild[4], 6)
			T.call(0.6, 0.25, 0.8, Vector3(1.0, 0.05, 0.4), wild[5], 5, Vector3(0.1, 0.6, 0))
		"tuft":
			for k in 5:
				var a := k * 1.26
				T.call(0.1, 0.0, 0.7, Vector3(sin(a) * 0.17, 0.25, cos(a) * 0.17), wild[2 + k % 2], 3, Vector3(cos(a) * 0.35, 0, -sin(a) * 0.35))
		"wildflowers":
			for k in 6:
				var a := k * 1.05
				var out := 0.25 + 0.3 * (k % 2)
				T.call(0.05, 0.02, 0.7, Vector3(sin(a) * out, 0.2, cos(a) * out), wild[3], 3)
				T.call(0.03, 0.16, 0.12, Vector3(sin(a) * out, 0.58, cos(a) * out), wild[6 + k % 3], 5, Vector3.ZERO, 0.3)
		"tires":
			for x: float in [-1.2, 0.0, 1.2]:
				for k in 3:
					T.call(0.6, 0.6, 0.34, Vector3(x, 0.0 + k * 0.36, 0), [RED, WHITE, Color(0.12, 0.12, 0.15)][(k + int(x + 1.2)) % 3], 10)
		"pole":
			T.call(0.2, 0.14, 9.6, Vector3(0, 4.2, 0), Color(0.42, 0.32, 0.25), 7)
			B.call(2.6, 0.16, 0.16, Vector3(0, 8.4, 0), Color(0.36, 0.27, 0.21))
			T.call(0.28, 0.28, 0.8, Vector3(0.45, 7.3, 0), Color(0.6, 0.62, 0.66), 8)
			for x: float in [-1.15, 0.0, 1.15]:
				T.call(0.07, 0.07, 0.3, Vector3(x, 8.6, 0), WHITE, 6)
		"traffic":
			T.call(0.12, 0.1, 5.4, Vector3(0, 2.4, 0), Color(0.16, 0.18, 0.22), 7)
			B.call(0.6, 1.6, 0.4, Vector3(0, 4.7, 0.1), Color(0.1, 0.11, 0.14))
			for k in 3:
				O.call(Vector3(0.38, 0.38, 0.24), Vector3(0, 5.2 - k * 0.5, 0.3), [Color(0.4, 0.06, 0.05), Color(0.45, 0.3, 0.04), Color(0.1, 1.0, 0.4)][k], 1.4 if k == 2 else 0.1)
		"streetsign":
			T.call(0.06, 0.06, 3.4, Vector3(0, 1.4, 0), Color(0.55, 0.57, 0.62), 6)
			B.call(1.5, 0.36, 0.06, Vector3(0.1, 2.9, 0), Color(0.08, 0.36, 0.66))
			B.call(1.3, 0.1, 0.08, Vector3(0.1, 2.9, 0), WHITE)
			T.call(0.36, 0.36, 0.06, Vector3(0, 2.3, 0), RED, 12, Vector3(PI / 2, 0, 0))
			B.call(0.5, 0.12, 0.09, Vector3(0, 2.3, 0), WHITE)
		"flock":   # pigeons on the pavement
			for k in 7:
				var a := k * 2.4
				var at := Vector3(sin(a), 0, cos(a)) * (0.3 + k * 0.2)
				O.call(Vector3(0.22, 0.24, 0.4), at + Vector3(0, 0.22, 0), Color(0.55, 0.57, 0.66))
				O.call(Vector3.ONE * 0.15, at + Vector3(0, 0.38, 0.17), Color(0.3, 0.42, 0.45))
		"teagarden":   # low stools and tulip glasses
			for x: float in [-1.2, 1.2]:
				T.call(0.5, 0.5, 0.1, Vector3(x, 0.75, 0), WOOD, 10)
				T.call(0.08, 0.08, 0.8, Vector3(x, 0.35, 0), WOOD, 5)
				for s: float in [-0.75, 0.75]:
					T.call(0.24, 0.28, 0.5, Vector3(x + s, 0.25, 0.1), RED, 8)
				for s: float in [-0.2, 0.2]:
					T.call(0.06, 0.1, 0.24, Vector3(x + s, 0.92, 0), Color(0.8, 0.25, 0.06), 7, Vector3.ZERO, 0.4)
			T.call(0.07, 0.07, 3.0, Vector3(0, 1.5, -0.6), WOOD, 6)
			T.call(2.4, 0.1, 0.8, Vector3(0, 3.1, -0.6), Color(0.1, 0.45, 0.4), 8)
		"cat":
			B.call(1.5, 0.9, 0.7, Vector3(0, 0.35, 0), Color(0.72, 0.66, 0.6))
			for k in 2:
				var c: Color = [Color(0.95, 0.6, 0.25), Color(0.25, 0.25, 0.3)][k]
				var x := -0.4 + k * 0.85
				O.call(Vector3(0.42, 0.62, 0.5), Vector3(x, 1.08, 0), c)
				O.call(Vector3.ONE * 0.38, Vector3(x, 1.5, 0.1), c)
				for s: float in [-0.11, 0.11]:
					T.call(0.08, 0.0, 0.17, Vector3(x + s, 1.72, 0.08), c, 4)
				T.call(0.05, 0.04, 0.6, Vector3(x + 0.24, 1.05, -0.2), c, 5, Vector3(0, 0, -0.5))
		"chestnut", "hotdog", "coffee", "gelato":
			var tone: Color = {"chestnut": Color(0.75, 0.16, 0.12), "hotdog": GOLD, "coffee": Color(0.12, 0.4, 0.32), "gelato": Color(0.98, 0.62, 0.75)}[kind]
			B.call(2.3, 1.1, 1.2, Vector3(0, 0.95, 0), tone)
			B.call(2.4, 0.12, 1.3, Vector3(0, 1.55, 0), Color(0.82, 0.84, 0.88))
			for x: float in [-0.85, 0.85]:
				T.call(0.42, 0.42, 0.14, Vector3(x, 0.4, 0.62), Color(0.12, 0.12, 0.15), 12, Vector3(PI / 2, 0, 0))
			T.call(0.05, 0.05, 1.7, Vector3(0, 2.3, 0), WHITE, 5)
			for k in 6:
				T.call(0.8, 0.02, 0.6, Vector3(sin(k * 1.047) * 0.45, 3.1, cos(k * 1.047) * 0.45), tone if k % 2 else WHITE, 6)
			for k in 3:
				var x := -0.7 + k * 0.7
				if kind == "chestnut":
					O.call(Vector3(0.5, 0.3, 0.5), Vector3(x, 1.7, 0.2), Color(0.35, 0.18, 0.1))
				elif kind == "hotdog":
					O.call(Vector3(0.6, 0.26, 0.28), Vector3(x, 1.72, 0.3), Color(0.85, 0.55, 0.25))
					O.call(Vector3(0.7, 0.18, 0.16), Vector3(x, 1.82, 0.3), Color(0.75, 0.2, 0.12))
				elif kind == "coffee":
					T.call(0.14, 0.2, 0.46, Vector3(x, 1.85, 0.3), WHITE, 8)
				else:
					T.call(0.03, 0.18, 0.46, Vector3(x, 1.85, 0.3), Color(0.86, 0.62, 0.35), 8)
					O.call(Vector3.ONE * 0.4, Vector3(x, 2.15, 0.3), [WHITE, Color(0.5, 0.85, 0.7), Color(0.95, 0.4, 0.5)][k])
		"kiosk", "newsbox":
			if kind == "kiosk":
				T.call(1.3, 1.3, 2.6, Vector3(0, 1.2, 0), Color(0.1, 0.36, 0.3), 8)
				T.call(1.75, 0.2, 0.9, Vector3(0, 2.95, 0), Color(0.08, 0.28, 0.26), 8)
				O.call(Vector3.ONE * 0.4, Vector3(0, 3.5, 0), GOLD)
				B.call(1.5, 1.0, 0.3, Vector3(0, 1.6, 1.12), Color(1.0, 0.9, 0.62), Vector3.ZERO, 1.0 if night else 0.3)
				for k in 4:
					B.call(0.34, 0.44, 0.06, Vector3(-0.57 + k * 0.38, 0.8, 1.26), [RED, WHITE, GOLD, Color(0.2, 0.5, 0.85)][k])
			else:
				for k in 3:
					B.call(0.7, 1.1, 0.6, Vector3(-0.85 + k * 0.85, 0.65, 0), [RED, Color(0.15, 0.4, 0.8), GOLD][k])
					B.call(0.5, 0.45, 0.08, Vector3(-0.85 + k * 0.85, 0.9, 0.29), WHITE)
		"bikes":
			for k in 3:
				var x := -0.9 + k * 0.9
				var c: Color = [RED, Color(0.15, 0.5, 0.75), Color(0.2, 0.6, 0.35)][k]
				for z: float in [-0.55, 0.55]:
					T.call(0.38, 0.38, 0.06, Vector3(x, 0.4, z), Color(0.1, 0.1, 0.13), 12, Vector3(0, 0, PI / 2))
					T.call(0.28, 0.28, 0.08, Vector3(x, 0.4, z), Color(0.7, 0.72, 0.76), 12, Vector3(0, 0, PI / 2))
				B.call(0.07, 0.07, 1.0, Vector3(x, 0.75, 0), c)
				B.call(0.07, 0.6, 0.07, Vector3(x, 0.7, -0.35), c, Vector3(0.25, 0, 0))
				B.call(0.07, 0.75, 0.07, Vector3(x, 0.75, 0.45), c, Vector3(-0.25, 0, 0))
				B.call(0.5, 0.06, 0.06, Vector3(x, 1.12, 0.38), Color(0.15, 0.15, 0.18))
				B.call(0.16, 0.08, 0.3, Vector3(x, 1.02, -0.42), Color(0.2, 0.12, 0.08))
		"flowerpot", "flowers", "sunflowers":
			var tall := 1.7 if kind == "sunflowers" else 0.7
			for k in 9:
				var at := Vector3(-1.2 + (k % 5) * 0.6, 0.35, -0.25 + (k / 5) * 0.5)
				if kind != "sunflowers":
					T.call(0.2, 0.27, 0.5, Vector3(at.x, 0.2, at.z), Color(0.76, 0.42, 0.26), 8)
				T.call(0.05, 0.04, tall, Vector3(at.x, tall / 2.0 + 0.2, at.z), Color(0.25, 0.5, 0.2), 4)
				if kind == "sunflowers":
					T.call(0.36, 0.36, 0.08, Vector3(at.x, tall + 0.25, at.z + 0.06), GOLD, 9, Vector3(PI / 2, 0, 0), 0.3)
					T.call(0.17, 0.17, 0.14, Vector3(at.x, tall + 0.25, at.z + 0.06), Color(0.3, 0.18, 0.1), 8, Vector3(PI / 2, 0, 0))
				else:
					O.call(Vector3(0.44, 0.4, 0.44), Vector3(at.x, tall + 0.2, at.z), [RED, GOLD, Color(0.95, 0.45, 0.75), WHITE, Color(0.6, 0.35, 0.85)][k % 5], 0.25)
		"fountain":
			T.call(2.0, 2.1, 0.9, Vector3(0, 0.25, 0), Color(0.82, 0.78, 0.7), 14)
			T.call(1.8, 1.8, 0.1, Vector3(0, 0.68, 0), Color(0.35, 0.72, 0.9), 14, Vector3.ZERO, 0.3)
			T.call(0.3, 0.22, 1.5, Vector3(0, 1.3, 0), Color(0.82, 0.78, 0.7), 8)
			T.call(0.3, 0.95, 0.35, Vector3(0, 2.1, 0), Color(0.88, 0.84, 0.76), 12)
			T.call(0.1, 0.35, 0.9, Vector3(0, 2.6, 0), Color(0.75, 0.92, 1.0), 7, Vector3.ZERO, 0.5)
		"postbox":
			T.call(0.46, 0.46, 1.9, Vector3(0, 0.8, 0), RED, 12)
			T.call(0.54, 0.4, 0.26, Vector3(0, 1.85, 0), RED, 12)
			B.call(0.5, 0.1, 0.1, Vector3(0, 1.45, 0.44), Color(0.08, 0.08, 0.1))
			B.call(0.4, 0.3, 0.08, Vector3(0, 1.1, 0.45), WHITE)
		"windmill":
			T.call(2.0, 1.2, 6.5, Vector3(0, 3.0, 0), Color(0.55, 0.32, 0.24), 8)
			T.call(1.5, 0.4, 1.5, Vector3(0, 6.9, 0), Color(0.25, 0.25, 0.28), 8)
			for k in 4:
				var a := k * PI / 2 + 0.4
				B.call(0.8, 4.4, 0.08, Vector3(-sin(a) * 2.4, 6.4 + cos(a) * 2.4, 1.6), WHITE, Vector3(0, 0, a))
			O.call(Vector3.ONE * 0.6, Vector3(0, 6.4, 1.6), RED)
			B.call(0.9, 1.7, 0.2, Vector3(0, 0.8, 1.85), WOOD)
		"rugs", "fabrics":
			B.call(3.8, 0.12, 0.12, Vector3(0, 2.6, 0), WOOD)
			for x: float in [-1.85, 1.85]:
				B.call(0.12, 2.9, 0.12, Vector3(x, 1.2, 0), WOOD)
			for k in 3:
				var c: Color = [Color(0.72, 0.12, 0.14), Color(0.1, 0.3, 0.5), Color(0.85, 0.5, 0.12)][k] if kind == "rugs" else [Color(0.95, 0.3, 0.6), GOLD, Color(0.15, 0.65, 0.6)][k]
				var x := -1.2 + k * 1.2
				B.call(1.05, 2.1, 0.06, Vector3(x, 1.5, 0.05), c)
				B.call(0.75, 1.7, 0.08, Vector3(x, 1.5, 0.06), c.lightened(0.35))
				B.call(0.42, 0.42, 0.1, Vector3(x, 1.5, 0.07), c.darkened(0.3), Vector3(0, 0, PI / 4))
		"prayerflags":
			for x: float in [-3.0, 3.0]:
				T.call(0.08, 0.06, 5.0, Vector3(x, 2.3, 0), WOOD, 5)
			for k in 12:
				var u := k / 11.0 * 2.0 - 1.0
				B.call(0.44, 0.5, 0.04, Vector3(u * 2.8, 3.5 + u * u * 1.1, 0), [Color(0.15, 0.4, 0.9), WHITE, RED, Color(0.2, 0.65, 0.3), GOLD][k % 5], Vector3(0, 0, u * 0.6), 0.2)
		"ger":
			T.call(3.0, 3.0, 2.0, Vector3(0, 0.8, 0), WHITE, 14)
			T.call(3.2, 0.5, 1.4, Vector3(0, 2.4, 0), Color(0.9, 0.87, 0.8), 14)
			T.call(3.05, 3.05, 0.2, Vector3(0, 1.3, 0), Color(0.15, 0.4, 0.75), 14)
			B.call(1.0, 1.7, 0.2, Vector3(0, 0.8, 3.0), Color(0.9, 0.4, 0.12))
		"oranges":
			for x: float in [-1.0, 1.0]:
				T.call(0.42, 0.55, 0.9, Vector3(x, 0.3, 0), Color(0.76, 0.42, 0.26), 9)
				T.call(0.08, 0.07, 1.2, Vector3(x, 1.2, 0), WOOD, 5)
				O.call(Vector3.ONE * 1.5, Vector3(x, 2.2, 0), Color(0.16, 0.42, 0.18))
				for k in 7:
					var a := k * 2.4
					O.call(Vector3.ONE * 0.24, Vector3(x + sin(a) * 0.68, 1.85 + k * 0.12, cos(a) * 0.68), Color(1.0, 0.55, 0.06), 0.3)
		"matryoshka":
			for k in 3:
				var s := 1.0 - k * 0.25
				var x: float = [-1.0, 0.35, 1.35][k]
				var c: Color = [RED, Color(0.15, 0.45, 0.75), GOLD][k]
				O.call(Vector3(1.3, 1.6, 1.3) * s, Vector3(x, 0.7 * s, 0), c)
				O.call(Vector3(0.95, 1.0, 0.95) * s, Vector3(x, 1.65 * s, 0), c)
				O.call(Vector3(0.62, 0.66, 0.4) * s, Vector3(x, 1.65 * s, 0.32 * s), Color(1.0, 0.85, 0.72))
				O.call(Vector3(0.6, 0.7, 0.3) * s, Vector3(x, 0.7 * s, 0.56 * s), WHITE)
		"pinata":
			T.call(0.08, 0.08, 4.0, Vector3(-1.3, 1.9, 0), WOOD, 5)
			B.call(2.2, 0.1, 0.1, Vector3(-0.3, 3.8, 0), WOOD)
			for k in 4:
				B.call(0.3 if k < 2 else 1.3, 0.24, 0.42, Vector3([0.9, 0.1, 0.45, 0.45][k], [2.75, 2.75, 2.4, 2.15][k], 0), [Color(0.95, 0.3, 0.6), GOLD, Color(0.2, 0.7, 0.8), Color(0.95, 0.45, 0.1)][k], Vector3.ZERO, 0.25)
			for x: float in [-0.1, 1.0]:
				B.call(0.24, 0.7, 0.4, Vector3(x, 1.7, 0), Color(0.55, 0.3, 0.8), Vector3.ZERO, 0.25)
			B.call(0.03, 0.9, 0.03, Vector3(0.5, 3.3, 0), WHITE)
		"tiki", "statue":
			var c := WOOD if kind == "tiki" else Color(0.58, 0.58, 0.55)
			T.call(0.7, 0.62, 3.0, Vector3(0, 1.4, 0), c, 8)
			for s: float in [-0.27, 0.27]:
				O.call(Vector3(0.36, 0.42, 0.24), Vector3(s, 2.2, 0.6), WHITE)
				O.call(Vector3.ONE * 0.17, Vector3(s, 2.2, 0.72), Color(0.08, 0.08, 0.1))
			B.call(0.24, 0.6, 0.3, Vector3(0, 1.85, 0.66), c.darkened(0.25))
			B.call(0.9, 0.42, 0.2, Vector3(0, 1.25, 0.6), Color(0.1, 0.06, 0.06))
			B.call(0.8, 0.16, 0.24, Vector3(0, 1.32, 0.62), WHITE)
			for k in 5:
				B.call(0.24, 0.9, 0.12, Vector3(-0.5 + k * 0.25, 3.15, 0), [Color(0.2, 0.6, 0.3), GOLD, RED][k % 3], Vector3(0, 0, 0.4 - k * 0.2))
		"torii":
			for x: float in [-1.7, 1.7]:
				T.call(0.24, 0.2, 4.4, Vector3(x, 2.0, 0), Color(0.9, 0.24, 0.12), 9)
				T.call(0.3, 0.3, 0.5, Vector3(x, 0.1, 0), Color(0.12, 0.12, 0.14), 9)
			B.call(5.0, 0.36, 0.5, Vector3(0, 4.3, 0), Color(0.9, 0.24, 0.12))
			B.call(5.4, 0.2, 0.6, Vector3(0, 4.58, 0), Color(0.12, 0.12, 0.14))
			B.call(4.0, 0.26, 0.3, Vector3(0, 3.5, 0), Color(0.9, 0.24, 0.12))
		"koi":
			T.call(0.09, 0.06, 6.5, Vector3(0, 3.1, 0), Color(0.7, 0.72, 0.76), 6)
			for k in 3:
				var c: Color = [Color(0.12, 0.16, 0.3), RED, Color(0.2, 0.55, 0.85)][k]
				T.call(0.14, 0.38, 2.2 - k * 0.3, Vector3(1.15 - k * 0.12, 6.0 - k * 1.1, 0), c, 8, Vector3(0, 0, PI / 2), 0.2)
				O.call(Vector3(0.24, 0.24, 0.8), Vector3(0.45, 6.05 - k * 1.1, 0), WHITE)
		"liondog":
			B.call(1.4, 1.2, 1.4, Vector3(0, 0.4, 0), Color(0.62, 0.6, 0.57))
			O.call(Vector3(0.9, 1.2, 1.0), Vector3(0, 1.5, -0.1), Color(0.78, 0.74, 0.66))
			O.call(Vector3.ONE * 1.1, Vector3(0, 2.3, 0.1), Color(0.78, 0.74, 0.66))
			for k in 7:
				O.call(Vector3.ONE * 0.4, Vector3(sin(k * 0.9) * 0.52, 2.3 + cos(k * 0.9) * 0.52, -0.05), Color(0.66, 0.62, 0.54))
			B.call(0.5, 0.2, 0.3, Vector3(0, 2.1, 0.58), Color(0.5, 0.12, 0.1))
		"flamingo":
			for k in 3:
				var x := -1.0 + k * 1.0
				var c := Color(1.0, 0.42, 0.6)
				T.call(0.04, 0.04, 1.4, Vector3(x, 0.6, 0), Color(0.9, 0.35, 0.4), 4)
				O.call(Vector3(0.75, 0.5, 0.42), Vector3(x, 1.45, 0), c, 0.25)
				T.call(0.08, 0.07, 0.8, Vector3(x + 0.34, 1.9, 0), c, 6, Vector3(0, 0, -0.15), 0.25)
				O.call(Vector3(0.28, 0.24, 0.22), Vector3(x + 0.45, 2.3, 0), c, 0.25)
				T.call(0.07, 0.01, 0.26, Vector3(x + 0.64, 2.24, 0), Color(0.1, 0.1, 0.12), 5, Vector3(0, 0, -1.9))
		"penguin":
			for k in 4:
				var x := -1.2 + k * 0.8
				O.call(Vector3(0.6, 1.0, 0.55), Vector3(x, 0.5, 0), Color(0.12, 0.13, 0.18))
				O.call(Vector3(0.44, 0.8, 0.3), Vector3(x, 0.46, 0.18), WHITE)
				O.call(Vector3.ONE * 0.42, Vector3(x, 1.1, 0), Color(0.12, 0.13, 0.18))
				T.call(0.07, 0.01, 0.22, Vector3(x, 1.08, 0.28), Color(1.0, 0.6, 0.1), 5, Vector3(PI / 2, 0, 0))
		"roosign", "jazz":
			if kind == "roosign":
				T.call(0.07, 0.07, 3.0, Vector3(0, 1.3, 0), Color(0.55, 0.57, 0.62), 6)
				B.call(1.3, 1.3, 0.08, Vector3(0, 3.0, 0), GOLD, Vector3(0, 0, PI / 4), 0.3)
				O.call(Vector3(0.5, 0.42, 0.14), Vector3(-0.05, 2.95, 0.05), Color(0.08, 0.08, 0.1))
				O.call(Vector3(0.2, 0.3, 0.14), Vector3(0.25, 3.28, 0.05), Color(0.08, 0.08, 0.1))
				B.call(0.5, 0.08, 0.1, Vector3(-0.35, 2.75, 0.05), Color(0.08, 0.08, 0.1), Vector3(0, 0, 0.5))
			else:
				T.call(0.6, 0.6, 0.8, Vector3(0, 0.8, 0), RED, 14, Vector3(PI / 2, 0, 0))
				T.call(0.54, 0.54, 0.84, Vector3(0, 0.8, 0), WHITE, 14, Vector3(PI / 2, 0, 0))
				for x: float in [-0.9, 0.9]:
					T.call(0.32, 0.32, 0.4, Vector3(x, 1.2, 0.1), Color(0.15, 0.4, 0.8), 10)
					T.call(0.42, 0.42, 0.04, Vector3(x * 1.3, 2.0, -0.2), GOLD, 12, Vector3(0.2, 0, 0), 0.4)
				T.call(0.06, 0.4, 0.6, Vector3(1.9, 1.7, 0.2), GOLD, 10, Vector3(1.2, 0, 0), 0.4)
				T.call(0.05, 0.05, 1.4, Vector3(1.9, 1.4, -0.4), GOLD, 6, Vector3(1.2, 0, 0), 0.4)
		"foodtruck", "jeepney", "chickenbus", "oldcar":
			var look: Array = {"foodtruck": [Color(0.2, 0.7, 0.68), 4.6, 2.2], "jeepney": [Color(0.8, 0.82, 0.86), 5.0, 1.7], "chickenbus": [RED, 6.4, 2.1], "oldcar": [Color(0.3, 0.75, 0.78), 4.4, 0.7]}[kind]
			var long: float = look[1]
			B.call(long, look[2], 1.9, Vector3(0, 0.55 + look[2] / 2.0, 0), look[0])
			B.call(long + 0.06, 0.24, 1.94, Vector3(0, 0.95, 0), WHITE if kind != "jeepney" else RED)
			for x: float in [-long * 0.32, long * 0.32]:
				T.call(0.44, 0.44, 2.0, Vector3(x, 0.42, 0), Color(0.1, 0.1, 0.12), 12, Vector3(PI / 2, 0, 0))
				T.call(0.24, 0.24, 2.06, Vector3(x, 0.42, 0), Color(0.8, 0.82, 0.86), 10, Vector3(PI / 2, 0, 0))
			if kind == "foodtruck":
				B.call(2.4, 0.9, 0.1, Vector3(-0.4, 1.9, 0.95), Color(1.0, 0.9, 0.6), Vector3.ZERO, 1.2 if night else 0.35)
				for k in 5:
					B.call(0.5, 0.08, 1.0, Vector3(-1.4 + k * 0.5, 2.6, 1.35), RED if k % 2 else WHITE, Vector3(0.3, 0, 0))
				T.call(0.05, 0.5, 0.9, Vector3(0.6, 3.2, 0), Color(0.86, 0.62, 0.35), 9)
				O.call(Vector3.ONE * 1.0, Vector3(0.6, 3.8, 0), Color(1.0, 0.6, 0.75))
			elif kind == "oldcar":
				B.call(2.0, 0.7, 1.6, Vector3(-0.2, 1.55, 0), Color(0.12, 0.18, 0.24))
				B.call(2.1, 0.14, 1.7, Vector3(-0.2, 1.95, 0), WHITE)
				for z: float in [-0.8, 0.8]:
					T.call(0.02, 0.3, 0.7, Vector3(-2.0, 1.4, z), look[0], 4, Vector3(0, 0, 0.9))
			else:
				B.call(long * 0.7, 0.6, 1.98, Vector3(-0.3, 1.75, 0), Color(0.12, 0.18, 0.24))
				B.call(long, 0.2, 2.0, Vector3(0, 0.7 + look[2], 0), [Color(0.2, 0.6, 0.3), GOLD][int(kind == "jeepney")])
				for k in 4:
					B.call(0.7, 0.4, 0.9, Vector3(-long * 0.3 + k * 0.9, 1.0 + look[2], 0), [GOLD, Color(0.2, 0.4, 0.8), WOOD, Color(0.3, 0.65, 0.3)][k])
		"hay":
			for at: Vector3 in [Vector3(-0.85, 0.7, 0), Vector3(0.85, 0.7, 0)]:
				T.call(0.8, 0.8, 1.4, at, Color(0.88, 0.7, 0.3), 14, Vector3(PI / 2, 0, 0))
				T.call(0.45, 0.45, 1.44, at, Color(0.76, 0.58, 0.22), 12, Vector3(PI / 2, 0, 0))
		"sheep":
			for k in 3:
				_beast(p, Vector3([-1.6, 0.2, 1.7][k], 0, [0.0, 0.7, -0.2][k]), WHITE, Color(0.2, 0.18, 0.2), Vector3(1.2, 0.95, 0.85), 0.55, 0.15, 0.42)
		"cotton", "wheat", "agave", "pumpkins", "hops", "barley", "rapeseed", "orchard":
			for row in 5:
				var z := -3.4 + row * 1.7
				for k in 8:
					var at := Vector3(-5.4 + k * 1.5 + 0.3 * (row % 2), 0, z)
					match kind:
						"cotton":
							O.call(Vector3(1.2, 1.0, 1.0), at + Vector3(0, 0.5, 0), Color(0.36, 0.42, 0.2))
							for j in 3:
								O.call(Vector3.ONE * 0.42, at + Vector3(-0.3 + j * 0.3, 0.95 - 0.12 * (j % 2), 0.2), WHITE, 0.35)
						"wheat", "barley", "rapeseed":
							var c: Color = {"wheat": Color(0.9, 0.7, 0.28), "barley": Color(0.72, 0.76, 0.4), "rapeseed": Color(1.0, 0.86, 0.1)}[kind]
							B.call(1.6, 0.9, 1.75, at + Vector3(0, 0.4, 0), c.darkened(0.12 * ((k + row) % 2)))
							for j in 3:
								T.call(0.22, 0.03, 0.5, at + Vector3(-0.45 + j * 0.45, 1.05, 0.4 * (j % 2)), c.lightened(0.15), 4)
						"agave":
							for j in 6:
								T.call(0.17, 0.01, 1.5, at + Vector3(sin(j * 1.05) * 0.36, 0.6, cos(j * 1.05) * 0.36), Color(0.36, 0.6, 0.62), 4, Vector3(cos(j * 1.05) * 0.6, 0, -sin(j * 1.05) * 0.6))
						"pumpkins":
							O.call(Vector3(1.4, 0.5, 1.2), at + Vector3(0, 0.15, 0), Color(0.3, 0.5, 0.2))
							if (k + row) % 2:
								O.call(Vector3(1.0, 0.8, 1.0), at + Vector3(0, 0.42, 0), Color(1.0, 0.45, 0.06))
						"hops":
							T.call(0.5, 0.2, 4.4, at + Vector3(0, 2.1, 0), Color(0.36, 0.6, 0.22).lightened(0.08 * (k % 2)), 6)
						"orchard":
							if k % 2 == 0 and row % 2 == 0:
								T.call(0.2, 0.15, 1.3, at + Vector3(0, 0.6, 0), WOOD, 6)
								O.call(Vector3(2.5, 2.2, 2.5), at + Vector3(0, 2.1, 0), Color(0.26, 0.5, 0.2))
								for j in 7:
									O.call(Vector3.ONE * 0.36, at + Vector3(sin(j * 2.4) * 1.15, 1.6 + (j % 4) * 0.36, cos(j * 2.4) * 1.15), Color(0.95, 0.2, 0.12))
		"lighthouse":
			for k in 5:
				T.call(1.9 - k * 0.2, 1.7 - k * 0.2, 2.6, Vector3(0, 1.0 + k * 2.6, 0), WHITE if k % 2 else RED, 14)
			T.call(1.35, 1.35, 0.25, Vector3(0, 12.8, 0), Color(0.2, 0.22, 0.28), 14)
			T.call(0.7, 0.7, 1.5, Vector3(0, 13.6, 0), Color(1.0, 0.95, 0.6), 10, Vector3.ZERO, 1.8 if night else 0.5)
			T.call(1.0, 0.1, 0.9, Vector3(0, 14.8, 0), RED, 12)
			B.call(4.4, 2.8, 3.6, Vector3(3.2, 1.2, 0), WHITE)
			T.call(3.2, 0.2, 1.7, Vector3(3.2, 3.4, 0), RED, 4, Vector3(0, PI / 4, 0))
		"lobstertraps":
			for k in 5:
				var at := Vector3([-1.0, 0.25, 1.5, -0.4, 0.8][k], 0.36 + (0.75 if k > 2 else 0.0), 0)
				B.call(1.15, 0.62, 0.8, at, Color(0.66, 0.46, 0.26))
				B.call(1.0, 0.45, 0.84, at, Color(0.22, 0.28, 0.24))
			for k in 4:
				O.call(Vector3(0.36, 0.6, 0.36), Vector3(-1.2 + k * 0.9, 0.35, 0.75), [RED, GOLD, Color(0.2, 0.5, 0.85), WHITE][k])
		"watertower":
			for k in 4:
				T.call(0.14, 0.14, 9.0, Vector3(sin(k * TAU / 4 + 0.78) * 1.7, 4.3, cos(k * TAU / 4 + 0.78) * 1.7), Color(0.6, 0.64, 0.7), 5)
			T.call(0.36, 0.36, 9.0, Vector3(0, 4.3, 0), Color(0.6, 0.64, 0.7), 8)
			O.call(Vector3(6.2, 4.6, 6.2), Vector3(0, 10.6, 0), Color(0.75, 0.88, 0.92))
			T.call(3.12, 3.12, 0.8, Vector3(0, 10.6, 0), RED, 18)
			T.call(0.9, 0.1, 0.7, Vector3(0, 13.1, 0), Color(0.6, 0.64, 0.7), 8)
		"elevator":
			B.call(5.0, 11.0, 5.0, Vector3(0, 5.2, 0), Color(0.72, 0.2, 0.14))
			B.call(3.0, 3.4, 5.0, Vector3(0, 12.0, 0), Color(0.72, 0.2, 0.14))
			for s: float in [-1.0, 1.0]:
				B.call(1.8, 0.25, 5.4, Vector3(s * 2.0, 10.9, 0), Color(0.35, 0.34, 0.36), Vector3(0, 0, -s * 0.8))
				B.call(2.1, 0.25, 5.4, Vector3(s * 0.85, 14.1, 0), Color(0.35, 0.34, 0.36), Vector3(0, 0, -s * 0.6))
			B.call(4.2, 1.5, 0.1, Vector3(0, 7.8, 2.56), WHITE)
			B.call(4.0, 3.4, 5.0, Vector3(4.4, 1.5, 0), Color(0.8, 0.3, 0.2))
			B.call(4.4, 0.25, 5.4, Vector3(4.4, 3.4, 0), Color(0.35, 0.34, 0.36))
		"oilpump":
			for s: float in [-1.0, 1.0]:
				B.call(0.24, 3.4, 0.24, Vector3(s * 0.55, 1.6, 0), Color(0.25, 0.27, 0.32), Vector3(0, 0, s * 0.32))
			B.call(5.4, 0.42, 0.42, Vector3(0, 3.4, 0), RED, Vector3(0, 0, 0.2))
			B.call(0.6, 1.9, 0.6, Vector3(2.7, 3.7, 0), RED, Vector3(0, 0, 0.2))
			B.call(0.06, 3.0, 0.06, Vector3(2.9, 1.6, 0), Color(0.7, 0.72, 0.78))
			B.call(1.2, 1.4, 0.7, Vector3(-2.3, 1.6, 0), Color(0.25, 0.27, 0.32))
			B.call(6.4, 0.3, 1.8, Vector3(0, 0.1, 0), Color(0.6, 0.58, 0.55))
			T.call(0.4, 0.4, 0.8, Vector3(2.9, 0.4, 0), Color(0.25, 0.27, 0.32), 10)
		"totem":
			for k in 4:
				var c: Color = [Color(0.15, 0.42, 0.45), RED, Color(0.2, 0.22, 0.28), Color(0.6, 0.36, 0.2)][k]
				T.call(0.72 - k * 0.05, 0.68 - k * 0.05, 1.6, Vector3(0, 0.7 + k * 1.6, 0), c, 10)
				for s: float in [-0.26, 0.26]:
					O.call(Vector3(0.4, 0.34, 0.2), Vector3(s, 1.05 + k * 1.6, 0.62 - k * 0.04), WHITE)
					O.call(Vector3.ONE * 0.17, Vector3(s, 1.05 + k * 1.6, 0.72 - k * 0.04), Color(0.08, 0.08, 0.1))
				B.call(0.75, 0.17, 0.2, Vector3(0, 0.4 + k * 1.6, 0.66 - k * 0.04), [RED, WHITE, GOLD, RED][k])
			for s: float in [-1.0, 1.0]:
				B.call(2.0, 0.75, 0.2, Vector3(s * 1.3, 5.5, 0), Color(0.15, 0.42, 0.45), Vector3(0, 0, s * 0.2))
				B.call(1.3, 0.26, 0.24, Vector3(s * 1.4, 5.4, 0), WHITE, Vector3(0, 0, s * 0.2))
			T.call(0.24, 0.02, 0.9, Vector3(0, 5.7, 0.9), GOLD, 6, Vector3(PI / 2, 0, 0))
		"alien":
			O.call(Vector3(0.7, 1.1, 0.5), Vector3(0, 0.95, 0), Color(0.45, 0.85, 0.45), 0.4)
			O.call(Vector3(1.2, 1.15, 1.0), Vector3(0, 2.05, 0), Color(0.45, 0.85, 0.45), 0.4)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.42, 0.55, 0.2), Vector3(s * 0.28, 2.05, 0.44), Color(0.05, 0.05, 0.08))
				T.call(0.1, 0.08, 0.7, Vector3(s * 0.2, 0.3, 0), Color(0.45, 0.85, 0.45), 6)
				T.call(0.07, 0.07, 1.0, Vector3(s * 0.55, 1.3 + (0.3 if s > 0 else -0.2), 0), Color(0.45, 0.85, 0.45), 6, Vector3(0, 0, -s * (0.7 if s > 0 else 2.6)))
			B.call(1.9, 0.9, 0.1, Vector3(1.9, 1.7, 0), Color(0.2, 0.2, 0.32))
			O.call(Vector3(1.1, 0.3, 0.1), Vector3(1.9, 1.7, 0.06), GOLD, 0.6)
			T.call(0.07, 0.07, 1.6, Vector3(1.9, 0.7, 0), WOOD, 5)
		"adirondack", "rocker":
			for k in 2:
				var x := -1.1 + k * 2.2
				var c: Color = [RED, Color(0.2, 0.5, 0.6)][k] if kind == "adirondack" else WHITE
				B.call(1.2, 0.12, 1.1, Vector3(x, 0.62, 0.1), c, Vector3(-0.15, 0, 0))
				for j in 5:
					B.call(0.2, 1.5 - absf(j - 2) * 0.14, 0.1, Vector3(x - 0.48 + j * 0.24, 1.3, -0.55), c, Vector3(-0.32, 0, 0))
				for s: float in [-0.68, 0.68]:
					B.call(0.24, 0.1, 1.3, Vector3(x + s, 1.0, 0.05), c)
					B.call(0.12, 1.0, 0.12, Vector3(x + s, 0.5, 0.55), c)
					if kind == "rocker":
						B.call(0.1, 0.1, 1.7, Vector3(x + s, 0.08, 0), WOOD)
			T.call(0.36, 0.36, 0.7, Vector3(0, 0.35, 0.2), WOOD, 8)
		"windturbine":
			T.call(0.6, 0.3, 19.0, Vector3(0, 9.2, 0), WHITE, 10)
			B.call(0.9, 0.9, 2.2, Vector3(0, 19.0, 0.2), WHITE)
			for k in 3:
				var a := TAU * k / 3.0 + 0.4
				B.call(0.7, 8.0, 0.16, Vector3(sin(a) * 4.0, 19.0 + cos(a) * 4.0, 1.4), WHITE, Vector3(0, 0, -a))
		"cabin", "chalet":
			var log := Color(0.5, 0.32, 0.18) if kind == "cabin" else Color(0.66, 0.4, 0.2)
			for k in 7:
				B.call(6.4, 0.46, 5.4 if k % 2 else 5.2, Vector3(0, 0.1 + k * 0.48, 0), log.darkened(0.14 * (k % 2)))
			for k in 4:
				B.call(6.0 - k * 1.5, 0.5, 5.0, Vector3(0, 3.5 + k * 0.48, 0), log)
			for s: float in [-1.0, 1.0]:
				B.call(4.6, 0.3, 7.4, Vector3(s * 1.95, 4.2, 0.4), Color(0.26, 0.36, 0.3) if kind == "cabin" else Color(0.42, 0.24, 0.16), Vector3(0, 0, -s * 0.52))
				B.call(1.1, 1.1, 0.14, Vector3(s * 1.9, 1.9, 2.75), Color(1.0, 0.85, 0.5), Vector3.ZERO, 1.4 if night else 0.35)
			B.call(1.2, 2.3, 0.16, Vector3(0, 1.1, 2.75), WOOD.darkened(0.3))
			if kind == "cabin":
				B.call(1.1, 6.4, 1.3, Vector3(3.5, 2.9, 0), Color(0.55, 0.54, 0.52))
				for x: float in [-2.8, 2.8]:
					T.call(0.13, 0.13, 3.0, Vector3(x, 1.4, 3.7), log, 6)
			else:
				B.call(6.8, 0.2, 1.3, Vector3(0, 2.75, 3.2), log)
				B.call(6.8, 0.6, 0.14, Vector3(0, 3.1, 3.8), log.darkened(0.2))
				for k in 9:
					O.call(Vector3(0.7, 0.5, 0.4), Vector3(-2.9 + k * 0.72, 3.45, 3.86), RED if k % 2 else Color(1.0, 0.5, 0.7))
		"beehives":
			for k in 4:
				var x := -2.1 + k * 1.4
				var c: Color = [WHITE, GOLD, Color(0.55, 0.78, 0.9), Color(0.7, 0.85, 0.55)][k]
				for j in 3 - k % 2:
					B.call(1.0, 0.55, 0.9, Vector3(x, 0.55 + j * 0.57, 0), c.darkened(0.08 * (j % 2)))
				B.call(1.16, 0.14, 1.06, Vector3(x, 0.9 + (2 - k % 2) * 0.57, 0), Color(0.62, 0.65, 0.7))
				B.call(0.6, 0.1, 0.1, Vector3(x, 0.4, 0.46), Color(0.12, 0.1, 0.1))
		"onionchurch":
			B.call(5.2, 6.0, 5.2, Vector3(0, 2.8, 0), WHITE)
			for k in 5:
				var at := Vector3([0.0, -1.8, 1.8, -1.8, 1.8][k], 6.0, [0.0, -1.8, -1.8, 1.8, 1.8][k])
				var big := 1.5 if k == 0 else 0.9
				var c: Color = [GOLD, Color(0.2, 0.5, 0.75), Color(0.25, 0.62, 0.4), Color(0.25, 0.62, 0.4), Color(0.2, 0.5, 0.75)][k]
				T.call(0.6 * big, 0.6 * big, 2.0 * big, at + Vector3(0, 0.8 * big, 0), WHITE, 10)
				O.call(Vector3(1.8, 1.7, 1.8) * big, at + Vector3(0, 2.4 * big, 0), c, 0.3)
				T.call(0.42 * big, 0.02, 1.1 * big, at + Vector3(0, 3.5 * big, 0), c, 8, Vector3.ZERO, 0.3)
				B.call(0.1, 0.9 * big, 0.1, at + Vector3(0, 4.3 * big, 0), GOLD)
				B.call(0.5 * big, 0.1, 0.1, at + Vector3(0, 4.4 * big, 0), GOLD)
			B.call(1.4, 2.6, 0.2, Vector3(0, 1.3, 2.65), WOOD)
		"stavechurch":
			var tar := Color(0.27, 0.17, 0.11)
			for k in 4:
				var w := 6.4 - k * 1.6
				B.call(w * 0.8, 2.0, w, Vector3(0, 0.9 + k * 2.5, 0), tar.lightened(0.08))
				for s: float in [-1.0, 1.0]:
					B.call(w * 0.62, 0.22, w * 1.16, Vector3(s * w * 0.25, 2.4 + k * 2.5, 0), tar, Vector3(0, 0, -s * 0.85))
					if k > 0:
						B.call(0.12, 1.1, 0.4, Vector3(0, 3.2 + k * 2.5, s * w * 0.6), GOLD.darkened(0.3), Vector3(s * 0.5, 0, 0))
			T.call(0.5, 0.02, 3.4, Vector3(0, 12.6, 0), tar, 4)
			B.call(1.3, 2.0, 0.2, Vector3(0, 1.0, 3.25), Color(0.6, 0.3, 0.15))
		"rorbu", "stilthouse":
			var c := RED.darkened(0.15) if kind == "rorbu" else Color(0.62, 0.45, 0.28)
			for x: float in [-2.4, 0.0, 2.4]:
				for z: float in [-1.8, 1.8]:
					T.call(0.14, 0.14, 2.6, Vector3(x, 0.8, z), WOOD, 6)
			B.call(6.4, 0.25, 5.8, Vector3(0, 2.0, 0.5), WOOD.lightened(0.15))
			B.call(5.4, 2.5, 4.0, Vector3(0, 3.3, 0), c)
			for s: float in [-1.0, 1.0]:
				B.call(3.7, 0.3, 5.0, Vector3(s * 1.5, 5.3, 0), Color(0.36, 0.42, 0.36) if kind == "rorbu" else Color(0.72, 0.58, 0.32), Vector3(0, 0, -s * 0.68))
				B.call(1.0, 1.0, 0.14, Vector3(s * 1.7, 3.5, 2.05), WHITE)
				B.call(0.7, 0.7, 0.17, Vector3(s * 1.7, 3.5, 2.06), Color(1.0, 0.85, 0.5) if night else Color(0.45, 0.62, 0.72), Vector3.ZERO, 1.4 if night else 0.2)
			B.call(1.0, 1.9, 0.14, Vector3(0, 3.0, 2.05), WHITE if kind == "rorbu" else WOOD)
			B.call(0.9, 0.16, 2.6, Vector3(0, 1.1, 4.3), WOOD, Vector3(0.75, 0, 0))
		"stupa", "goldstupa":
			var c := WHITE if kind == "stupa" else GOLD
			for k in 3:
				B.call(7.0 - k * 1.3, 0.8, 7.0 - k * 1.3, Vector3(0, 0.3 + k * 0.8, 0), WHITE if k % 2 == 0 else c)
			O.call(Vector3(5.0, 4.8, 5.0), Vector3(0, 3.3, 0), c, 0.3)
			B.call(1.5, 1.1, 1.5, Vector3(0, 6.0, 0), GOLD, Vector3.ZERO, 0.3)
			if kind == "stupa":
				for s: float in [-0.36, 0.36]:
					O.call(Vector3(0.5, 0.28, 0.1), Vector3(s, 6.1, 0.78), Color(0.1, 0.2, 0.5))
			for k in 7:
				T.call(0.68 - k * 0.08, 0.6 - k * 0.08, 0.4, Vector3(0, 6.8 + k * 0.42, 0), GOLD, 10, Vector3.ZERO, 0.4)
			T.call(0.12, 0.01, 1.3, Vector3(0, 10.2, 0), GOLD, 6, Vector3.ZERO, 0.6)
			if kind == "stupa":
				for k in 14:
					for s: float in [-1.0, 1.0]:
						B.call(0.42, 0.4, 0.04, Vector3(s * (0.5 + k * 0.32), 8.8 - k * 0.58, 0.4), [Color(0.2, 0.4, 0.85), WHITE, RED, Color(0.25, 0.65, 0.3), GOLD][k % 5])
		"pyramid", "maya":
			var c := Color(0.88, 0.74, 0.48) if kind == "pyramid" else Color(0.7, 0.67, 0.58)
			var steps := 9 if kind == "pyramid" else 6
			for k in steps:
				var w := 11.5 - k * (11.0 / steps if kind == "pyramid" else 1.35)
				B.call(w, 1.02 if kind == "pyramid" else 1.3, w, Vector3(0, 0.3 + k * (1.0 if kind == "pyramid" else 1.28), 0), c.darkened(0.07 * (k % 2)))
			if kind == "maya":
				B.call(2.2, 9.6, 0.5, Vector3(0, 3.6, 3.7), c.lightened(0.12), Vector3(-0.49, 0, 0))
				B.call(3.4, 2.0, 3.0, Vector3(0, 8.6, 0), c)
				B.call(3.8, 0.4, 3.4, Vector3(0, 9.7, 0), c.darkened(0.15))
				B.call(0.9, 1.4, 0.1, Vector3(0, 8.4, 1.52), Color(0.15, 0.13, 0.12))
		"rondavel":
			for k in 2:
				var at := Vector3(-2.6 + k * 5.2, 0, -k * 1.6)
				T.call(1.9, 1.9, 2.4, at + Vector3(0, 1.0, 0), Color(0.85, 0.58, 0.38), 14)
				for j in 7:
					B.call(0.5, 0.5, 0.1, at + Vector3(sin((j - 3) * 0.36) * 1.92, 1.1 + 0.3 * (j % 2), cos((j - 3) * 0.36) * 1.92), [RED, WHITE, Color(0.15, 0.4, 0.75)][j % 3], Vector3(0, (j - 3) * 0.36, PI / 4))
				T.call(2.6, 0.12, 2.4, at + Vector3(0, 3.3, 0), Color(0.72, 0.58, 0.34), 14)
				B.call(0.9, 1.7, 0.2, at + Vector3(0, 0.8, 1.86), WOOD.darkened(0.3))
		"terracotta":
			var clay := Color(0.62, 0.47, 0.36)
			for k in 3:
				var at := Vector3(-1.4 + k * 1.4, 0, -0.3 * (k % 2))
				T.call(0.42, 0.34, 1.2, at + Vector3(0, 0.6, 0), clay.darkened(0.06 * k), 8)
				O.call(Vector3(0.9, 0.95, 0.6), at + Vector3(0, 1.45, 0), clay)
				O.call(Vector3(0.46, 0.55, 0.48), at + Vector3(0, 2.1, 0), clay.lightened(0.1))
				O.call(Vector3(0.3, 0.3, 0.3), at + Vector3(0.08, 2.45, 0), clay.darkened(0.2))
				B.call(0.75, 0.6, 0.06, at + Vector3(0, 1.4, 0.3), clay.darkened(0.15))
		"panda":
			for k in 2:
				var at := Vector3(-0.8 + k * 1.7, 0, 0.3 * k)
				var model := Hazards.make("panda")
				model.scale = Vector3.ONE * (1.3 if k == 0 else 0.85)
				model.position = at
				p.add_child(model)
		"kangaroo":
			for k in 2:
				var at := Vector3(-0.9 + k * 2.1, 0, 0)
				var big := 1.0 if k == 0 else 0.7
				var fur := Color(0.72, 0.44, 0.26)
				O.call(Vector3(0.9, 1.4, 0.8) * big, at + Vector3(0, 1.1, 0) * big, fur)
				O.call(Vector3(0.6, 0.75, 0.55) * big, at + Vector3(0.1, 1.95, 0) * big, fur)
				O.call(Vector3(0.62, 0.42, 0.4) * big, at + Vector3(0.28, 2.5, 0) * big, fur)
				T.call(0.2 * big, 0.05 * big, 1.6 * big, at + Vector3(-0.85, 0.35, 0) * big, fur, 7, Vector3(0, 0, 1.15))
				for s: float in [-1.0, 1.0]:
					O.call(Vector3(0.14, 0.5, 0.17) * big, at + Vector3(0.1, 2.85, s * 0.14) * big, fur)
					B.call(0.85 * big, 0.16 * big, 0.2 * big, at + Vector3(0.24, 0.1, s * 0.3) * big, fur)
					O.call(Vector3(0.75, 0.6, 0.3) * big, at + Vector3(0, 0.6, s * 0.36) * big, fur)
		"zebra":
			for k in 2:
				var at := Vector3(-0.6 + k * 2.4, 0, -k * 1.3)
				_beast(p, at, WHITE, WHITE, Vector3(2.0, 1.1, 0.85), 1.1, 0.7, 0.5)
				for j in 6:
					T.call(0.44, 0.44, 0.13, at + Vector3(-0.7 + j * 0.28, 1.56, 0), Color(0.1, 0.09, 0.12), 12, Vector3(0, 0, PI / 2))
				B.call(0.4, 0.95, 0.12, at + Vector3(0.72, 2.45, 0), Color(0.1, 0.09, 0.12), Vector3(0, 0, -0.4))
		"lion":
			_beast(p, Vector3.ZERO, Color(0.86, 0.62, 0.3), Color(0.86, 0.62, 0.3), Vector3(2.2, 1.1, 0.95), 0.75, 0.3, 0.72)
			for k in 10:
				O.call(Vector3.ONE * 0.62, Vector3(0.95, 1.85 + cos(k * TAU / 10) * 0.5, sin(k * TAU / 10) * 0.5), Color(0.55, 0.28, 0.1))
			T.call(0.06, 0.06, 1.2, Vector3(-1.4, 1.2, 0), Color(0.86, 0.62, 0.3), 5, Vector3(0, 0, 0.8))
			O.call(Vector3.ONE * 0.3, Vector3(-1.8, 0.8, 0), Color(0.55, 0.28, 0.1))
		"ostrich", "emu":
			for k in 2:
				var at := Vector3(-0.9 + k * 1.9, 0, 0.4 * k)
				var c: Color = Color(0.14, 0.13, 0.16) if kind == "ostrich" else Color(0.45, 0.35, 0.26)
				O.call(Vector3(1.5, 1.1, 1.1), at + Vector3(0, 1.75, 0), c)
				O.call(Vector3(0.6, 0.6, 0.7), at + Vector3(-0.75, 1.9, 0), WHITE if kind == "ostrich" else c)
				T.call(0.13, 0.09, 1.6, at + Vector3(0.72, 2.7, 0), Color(0.95, 0.68, 0.6) if kind == "ostrich" else Color(0.4, 0.5, 0.62), 6, Vector3(0, 0, -0.15))
				O.call(Vector3(0.5, 0.3, 0.3), at + Vector3(0.95, 3.5, 0), Color(0.95, 0.68, 0.6) if kind == "ostrich" else c)
				for s: float in [-0.2, 0.2]:
					T.call(0.09, 0.07, 1.4, at + Vector3(0, 0.6, s), Color(0.95, 0.68, 0.6), 5)
		"yak", "buffalo", "highlander":
			var fur: Color = {"yak": Color(0.24, 0.17, 0.14), "buffalo": Color(0.32, 0.3, 0.34), "highlander": Color(0.8, 0.42, 0.16)}[kind]
			_beast(p, Vector3.ZERO, fur, fur, Vector3(2.5, 1.4, 1.2), 0.9, 0.2, 0.75)
			if kind != "buffalo":
				B.call(2.1, 1.0, 1.25, Vector3(-0.05, 1.05, 0), fur.darkened(0.12))
				O.call(Vector3(0.5, 0.6, 0.7), Vector3(1.7, 2.1, 0), fur.lightened(0.15))
			for s: float in [-1.0, 1.0]:
				T.call(0.13, 0.03, 1.1, Vector3(1.35, 2.35, s * 0.72), WHITE if kind != "buffalo" else Color(0.18, 0.16, 0.18), 6, Vector3(s * 0.95, 0, 0))
			if kind == "yak":
				B.call(1.0, 0.16, 1.3, Vector3(-0.1, 2.1, 0), RED)
		"goat":
			for k in 3:
				var at := Vector3(-1.6 + k * 1.6, 0, 0.5 * (k % 2))
				var fur: Color = [WHITE, Color(0.45, 0.3, 0.2), Color(0.25, 0.22, 0.22)][k]
				_beast(p, at, fur, fur, Vector3(1.2, 0.7, 0.55), 0.7, 0.36, 0.38)
				for s: float in [-1.0, 1.0]:
					T.call(0.06, 0.01, 0.5, at + Vector3(0.6, 2.0, s * 0.1), Color(0.6, 0.52, 0.42), 5, Vector3(0, 0, 0.5))
		"donkey":
			_beast(p, Vector3.ZERO, Color(0.55, 0.52, 0.52), Color(0.55, 0.52, 0.52), Vector3(1.8, 1.05, 0.85), 0.95, 0.6, 0.5)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.14, 0.7, 0.2), Vector3(0.95, 2.95, s * 0.18), Color(0.55, 0.52, 0.52))
				T.call(0.42, 0.5, 0.75, Vector3(0, 1.4, s * 0.62), Color(0.75, 0.52, 0.28), 10)
				for k in 3:
					O.call(Vector3.ONE * 0.36, Vector3(-0.25 + k * 0.25, 1.85, s * 0.62), Color(1.0, 0.6, 0.1) if s > 0 else Color(0.4, 0.68, 0.25))
		"sealion":
			B.call(3.8, 0.5, 2.4, Vector3(0, 0.1, 0), WOOD)
			for k in 3:
				var at := Vector3(-1.2 + k * 1.2, 0.35, 0.3 * (k % 2))
				var skin := Color(0.4, 0.27, 0.2).lightened(0.08 * k)
				O.call(Vector3(0.9, 0.7, 1.9), at + Vector3(0, 0.35, -0.2), skin)
				O.call(Vector3(0.65, 1.1, 0.65), at + Vector3(0, 0.85, 0.55), skin)
				O.call(Vector3(0.46, 0.42, 0.62), at + Vector3(0, 1.45, 0.72), skin)
				for s: float in [-1.0, 1.0]:
					O.call(Vector3(0.7, 0.1, 0.36), at + Vector3(s * 0.5, 0.12, 0.42), skin.darkened(0.2))
		"trullo":
			for k in 2:
				var at := Vector3(-2.2 + k * 4.4, 0, -0.8 * k)
				T.call(2.2, 2.1, 2.4, at + Vector3(0, 1.0, 0), WHITE, 14)
				for j in 5:
					T.call(2.4 - j * 0.46, 2.0 - j * 0.46, 0.75, at + Vector3(0, 2.5 + j * 0.72, 0), Color(0.55, 0.53, 0.52).darkened(0.1 * (j % 2)), 14)
				O.call(Vector3.ONE * 0.5, at + Vector3(0, 6.2, 0), WHITE)
				B.call(1.0, 1.8, 0.2, at + Vector3(0, 0.9, 2.1), WOOD)
		"maypole":
			T.call(0.17, 0.12, 11.0, Vector3(0, 5.3, 0), WHITE, 8)
			for k in 11:
				B.call(0.36, 0.2, 0.36, Vector3(0, 0.6 + k * 0.95, 0), Color(0.15, 0.45, 0.85), Vector3(0, k * 0.5, 0.4))
			for y: float in [7.0, 9.0]:
				for k in 12:
					O.call(Vector3.ONE * 0.36, Vector3(sin(k * TAU / 12) * (y - 5.6) * 0.45, y + 1.0, cos(k * TAU / 12) * (y - 5.6) * 0.45), Color(0.25, 0.55, 0.22))
			for k in 3:
				B.call(2.6 - k * 0.5, 0.1, 0.1, Vector3(0, 3.6 + k * 1.3, 0.2), WOOD)
				for s: float in [-1.0, 1.0]:
					B.call(0.6, 0.6, 0.1, Vector3(s * (1.0 - k * 0.2), 3.95 + k * 1.3, 0.2), [RED, GOLD, Color(0.25, 0.65, 0.3)][k])
		"stones":
			for k in 5:
				var a := (k - 2) * 0.62
				B.call(1.1, [3.4, 4.2, 4.6, 3.9, 3.0][k], 0.8, Vector3(sin(a) * 4.0, 1.7, 1.6 - cos(a) * 3.0), Color(0.55, 0.55, 0.52).darkened(0.06 * (k % 3)), Vector3(0.04 * k, a * 0.8, 0.05 * (k - 2)))
			B.call(3.6, 0.7, 0.9, Vector3(0.9, 4.2, -1.3), Color(0.5, 0.5, 0.48), Vector3(0, 0.2, -0.05))
		"beachhut":
			for k in 4:
				var x := -3.3 + k * 2.2
				var c: Color = [RED, Color(0.25, 0.6, 0.85), GOLD, Color(0.4, 0.75, 0.6)][k]
				B.call(1.9, 2.2, 1.9, Vector3(x, 1.2, 0), WHITE)
				for j in 4:
					B.call(0.24, 2.2, 1.96, Vector3(x - 0.72 + j * 0.48, 1.2, 0), c)
				for s: float in [-1.0, 1.0]:
					B.call(1.3, 0.14, 2.3, Vector3(x + s * 0.5, 2.7, 0), c.darkened(0.2), Vector3(0, 0, -s * 0.6))
				B.call(0.8, 1.6, 0.1, Vector3(x, 0.95, 1.0), WHITE)
		"mudmosque":
			var mud := Color(0.78, 0.55, 0.34)
			B.call(10.0, 5.0, 5.0, Vector3(0, 2.2, 0), mud)
			for x: float in [-3.6, 0.0, 3.6]:
				T.call(1.3, 0.55, 8.4 if x == 0.0 else 7.0, Vector3(x, 4.0, 2.2), mud.lightened(0.06), 8)
				O.call(Vector3(0.36, 0.6, 0.36), Vector3(x, 8.4 if x == 0.0 else 7.7, 2.2), WHITE)
				for y in 4:
					for s: float in [-0.45, 0.0, 0.45]:
						B.call(0.11, 0.11, 0.9, Vector3(x + s, 2.6 + y * 1.1, 3.1 - y * 0.17), WOOD)
			for k in 10:
				T.call(0.36, 0.04, 1.1, Vector3(-4.6 + k * 1.02, 5.1, 2.2), mud, 6)
			B.call(1.2, 2.0, 0.2, Vector3(-1.8, 1.0, 2.55), WOOD.darkened(0.3))
		"reedboat", "dhow", "junk":
			var reed: Color = Color(0.88, 0.7, 0.34) if kind == "reedboat" else Color(0.45, 0.28, 0.16)
			B.call(4.0, 0.8, 1.4, Vector3(0, 0.6, 0), reed)
			for s: float in [-1.0, 1.0]:
				B.call(1.5, 0.6, 1.0, Vector3(s * 2.4, 1.05, 0), reed, Vector3(0, 0, s * 0.62))
			T.call(0.09, 0.07, 5.0, Vector3(0, 3.0, 0), WOOD, 6)
			if kind == "junk":
				for k in 5:
					B.call(3.0 - absf(k - 1.5) * 0.3, 0.72, 0.08, Vector3(0.1, 2.0 + k * 0.75, 0.12), RED.darkened(0.1 * (k % 2)), Vector3(0, 0, 0.05 * k))
			elif kind == "dhow":
				T.call(1.9, 0.02, 4.2, Vector3(0.2, 3.3, 0.1), WHITE, 3, Vector3(0, 0.5, 0.2))
			else:
				O.call(Vector3(0.9, 0.9, 1.0), Vector3(2.9, 1.8, 0), GOLD)
				for k in 4:
					B.call(2.0, 0.5, 0.06, Vector3(0, 2.2 + k * 0.55, 0.1), reed.lightened(0.1 * (k % 2)))
		"airstream":
			var tin := Color(0.82, 0.85, 0.9)
			for k in 5:
				O.call(Vector3(2.4, 2.3, 2.2), Vector3(-1.6 + k * 0.8, 1.6, 0), tin, 0.3)
			B.call(3.4, 0.28, 2.26, Vector3(0, 1.1, 0), RED)
			for x: float in [-1.3, 1.4]:
				B.call(0.9, 0.6, 0.1, Vector3(x, 1.95, 1.08), Color(0.2, 0.3, 0.4))
			B.call(0.8, 1.6, 0.1, Vector3(0.1, 1.4, 1.1), WHITE)
			for x: float in [-0.5, 0.5]:
				T.call(0.42, 0.42, 0.3, Vector3(x, 0.4, 0.9), Color(0.1, 0.1, 0.13), 10, Vector3(PI / 2, 0, 0))
		"bigfoot":
			var fur := Color(0.36, 0.23, 0.15)
			O.call(Vector3(1.4, 1.9, 1.0), Vector3(0, 2.2, 0), fur)
			O.call(Vector3(0.85, 1.0, 0.85), Vector3(0, 3.4, 0.1), fur)
			O.call(Vector3(0.55, 0.55, 0.3), Vector3(0, 3.4, 0.42), Color(0.75, 0.55, 0.4))
			for s: float in [-1.0, 1.0]:
				T.call(0.32, 0.26, 1.6, Vector3(s * 0.36, 0.7, s * 0.3), fur, 8, Vector3(-s * 0.24, 0, 0))
				B.call(0.45, 0.24, 0.9, Vector3(s * 0.36, 0.08, 0.2 + s * 0.42), fur.darkened(0.2))
				T.call(0.24, 0.2, 1.9, Vector3(s * 0.85, 2.0, -s * 0.36), fur, 8, Vector3(s * 0.4, 0, s * 0.15))
				O.call(Vector3.ONE * 0.12, Vector3(s * 0.13, 3.5, 0.56), Color(0.08, 0.08, 0.1))
		"hoop":
			T.call(0.12, 0.1, 5.0, Vector3(0, 2.4, 0), Color(0.3, 0.32, 0.4), 7)
			B.call(2.2, 1.5, 0.12, Vector3(0, 4.9, 0.4), WHITE)
			B.call(0.8, 0.6, 0.05, Vector3(0, 4.7, 0.48), RED)
			for k in 10:
				var a := TAU * k / 10.0
				B.call(0.3, 0.08, 0.08, Vector3(sin(a) * 0.42, 4.4, 0.9 + cos(a) * 0.42), Color(1.0, 0.45, 0.06), Vector3(0, a, 0))
				B.call(0.04, 0.6, 0.04, Vector3(sin(a) * 0.36, 4.1, 0.9 + cos(a) * 0.36), WHITE)
			O.call(Vector3.ONE * 0.6, Vector3(1.0, 0.3, 0.6), Color(1.0, 0.45, 0.1))
		"dinosaur":
			var skin := Color(0.4, 0.66, 0.35)
			O.call(Vector3(4.2, 2.2, 1.9), Vector3(0, 2.6, 0), skin)
			for k in 7:
				O.call(Vector3.ONE * (1.2 - k * 0.1), Vector3(1.8 + k * 0.36, 3.2 + k * 0.62, 0), skin)
				O.call(Vector3.ONE * (1.2 - k * 0.15), Vector3(-1.9 - k * 0.55, 2.3 - k * 0.26, 0), skin)
			O.call(Vector3(1.3, 0.75, 0.75), Vector3(4.4, 7.3, 0), skin)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.24, Vector3(4.4, 7.55, s * 0.32), Color(0.08, 0.08, 0.1))
				for x: float in [-1.1, 1.1]:
					T.call(0.5, 0.42, 2.2, Vector3(x, 0.9, s * 0.6), skin.darkened(0.12), 8)
		"sleddog":
			B.call(2.0, 0.12, 0.7, Vector3(-1.6, 0.6, 0), WOOD)
			for z: float in [-0.32, 0.32]:
				B.call(2.8, 0.1, 0.1, Vector3(-1.5, 0.1, z), WOOD.darkened(0.2))
				B.call(0.1, 1.4, 0.1, Vector3(-2.6, 0.9, z), WOOD)
			O.call(Vector3(1.4, 0.7, 0.62), Vector3(-1.5, 0.95, 0), RED)
			for k in 2:
				var at := Vector3(0.6 + k * 1.7, 0, 0.3 * (k * 2 - 1))
				_beast(p, at, Color(0.45, 0.48, 0.55), WHITE, Vector3(1.2, 0.65, 0.5), 0.55, 0.24, 0.4)
				O.call(Vector3(0.7, 0.24, 0.24), at + Vector3(-0.65, 1.2, 0), WHITE)
		"canoe":
			for s: float in [-1.0, 1.0]:
				B.call(0.14, 1.0, 1.2, Vector3(s * 1.2, 0.5, 0), WOOD)
			for k in 7:
				O.call(Vector3(1.0, 0.75 - absf(k - 3) * 0.08, 1.1 - absf(k - 3) * 0.24), Vector3((k - 3) * 0.62, 1.3 + absf(k - 3) * 0.06, 0), Color(0.8, 0.24, 0.12))
			B.call(0.1, 2.2, 0.1, Vector3(1.9, 1.0, 0.5), Color(0.86, 0.66, 0.4), Vector3(0, 0, 0.2))
			B.call(0.36, 0.7, 0.08, Vector3(1.7, 2.1, 0.5), GOLD, Vector3(0, 0, 0.2))
		"snowmaker":   # a big snowman, with nothing to make it with
			var man := Hazards.make("snowman")
			man.scale = Vector3.ONE * 1.6
			p.add_child(man)
		"parrots":
			T.call(0.1, 0.1, 2.6, Vector3(0, 1.3, 0), WOOD, 6)
			T.call(0.08, 0.08, 3.0, Vector3(0, 2.6, 0), WOOD, 6, Vector3(0, 0, PI / 2))
			for k in 3:
				var at := Vector3(-1.0 + k, 3.0, 0)
				var c: Color = [RED, Color(0.15, 0.45, 0.9), Color(0.3, 0.75, 0.3)][k]
				O.call(Vector3(0.45, 0.85, 0.45), at, c)
				O.call(Vector3.ONE * 0.42, at + Vector3(0, 0.5, 0.05), c)
				O.call(Vector3(0.17, 0.24, 0.24), at + Vector3(0, 0.46, 0.26), Color(0.95, 0.9, 0.7))
				B.call(0.2, 1.0, 0.1, at + Vector3(0, -0.75, -0.1), GOLD if k != 2 else RED)
		"samovarstall", "teastall", "tacostand", "lemonade", "peachstand", "crabshack", "syrupstand", "potatostand", "melonstand", "honeystand":
			# A little stand with a striped roof, selling whatever this place is known for.
			var sells: String = {"samovarstall": "samovar", "teastall": "teapot", "tacostand": "taco", "lemonade": "lemons", "peachstand": "peach", "crabshack": "bluecrab", "syrupstand": "syrup", "potatostand": "potato", "melonstand": "watermelon", "honeystand": "honeypot"}[kind]
			var c: Color = {"lemonade": GOLD, "tacostand": Color(0.95, 0.4, 0.2), "peachstand": Color(1.0, 0.6, 0.4), "crabshack": Color(0.2, 0.5, 0.8), "teastall": Color(0.3, 0.6, 0.35), "honeystand": GOLD, "melonstand": Color(0.25, 0.6, 0.3)}.get(kind, RED)
			B.call(3.4, 1.0, 1.0, Vector3(0, 0.5, 0.3), WOOD.lightened(0.2))
			B.call(3.7, 0.14, 1.3, Vector3(0, 1.05, 0.3), WHITE)
			for x: float in [-1.6, 1.6]:
				T.call(0.07, 0.07, 3.0, Vector3(x, 1.5, 0.75), WHITE, 6)
				T.call(0.07, 0.07, 3.0, Vector3(x, 1.5, -0.6), WHITE, 6)
			for k in 7:
				B.call(0.54, 0.12, 2.2, Vector3(-1.62 + k * 0.54, 3.1, 0.15), c if k % 2 == 0 else WHITE, Vector3(0.2, 0, 0))
			for k in 3:
				var model := Hazards.make(sells)
				model.scale = Vector3.ONE * 0.5
				model.position = Vector3(-1.1 + k * 1.1, 1.12, 0.3)
				p.add_child(model)
		"cow", "longhorn":
			var fur := WHITE if kind == "cow" else Color(0.66, 0.36, 0.18)
			_beast(p, Vector3.ZERO, fur, fur, Vector3(2.4, 1.3, 1.1), 1.0, 0.4, 0.65)
			for k in 3:
				O.call(Vector3(0.7, 0.6, 1.14), Vector3(-0.7 + k * 0.65, 1.75 - 0.2 * (k % 2), 0), Color(0.14, 0.12, 0.13) if kind == "cow" else WHITE)
			var reach := 0.4 if kind == "cow" else 1.2
			for s: float in [-1.0, 1.0]:
				T.call(0.1, 0.02, reach, Vector3(1.55, 2.6, s * (0.2 + reach * 0.45)), WHITE, 6, Vector3(s * 1.2, 0, 0))
		"horse":
			_beast(p, Vector3.ZERO, Color(0.55, 0.32, 0.18), Color(0.55, 0.32, 0.18), Vector3(2.2, 1.1, 0.9), 1.3, 0.9, 0.55)
			B.call(0.5, 1.1, 0.16, Vector3(1.0, 2.95, 0), Color(0.16, 0.1, 0.08), Vector3(0, 0, -0.5))
		"reindeer", "moose":
			var fur := Color(0.5, 0.36, 0.26) if kind == "reindeer" else Color(0.32, 0.22, 0.17)
			_beast(p, Vector3.ZERO, fur, fur, Vector3(2.1, 1.15, 0.9), 1.4, 0.6, 0.6)
			for s: float in [-1.0, 1.0]:
				for k in 3:
					B.call(0.09 if kind == "reindeer" else 0.4, 0.9, 0.09, Vector3(1.25 - k * 0.12, 3.6 - k * 0.12, s * (0.35 + k * 0.24)), Color(0.86, 0.76, 0.6), Vector3(s * (0.4 + k * 0.3), 0, 0))
			if kind == "reindeer":
				O.call(Vector3.ONE * 0.2, Vector3(1.9, 2.85, 0), RED, 0.8)
		"llama":
			for k in 2:
				var at := Vector3(-0.9 + k * 2.0, 0, 0.5 - k)
				_beast(p, at, [WHITE, Color(0.62, 0.42, 0.28)][k], [WHITE, Color(0.62, 0.42, 0.28)][k], Vector3(1.4, 0.95, 0.8), 0.9, 1.1, 0.42)
				B.call(0.8, 0.14, 0.9, at + Vector3(-0.05, 1.75, 0), Color(0.95, 0.3, 0.5))
				B.call(0.2, 0.15, 0.92, at + Vector3(-0.05, 1.77, 0), GOLD)
		"giraffe":
			_beast(p, Vector3.ZERO, Color(0.95, 0.74, 0.36), Color(0.95, 0.74, 0.36), Vector3(2.0, 1.2, 0.95), 2.4, 3.2, 0.6)
			for k in 9:
				O.call(Vector3(0.42, 0.42, 1.0) if k < 4 else Vector3(0.32, 0.34, 0.46), Vector3(-0.7 + k * 0.45, 3.0 + 0.2 * (k % 2), 0) if k < 4 else Vector3(1.05 + (k - 4) * 0.09, 3.8 + (k - 4) * 0.55, 0), Color(0.6, 0.32, 0.12))
		"elephant":
			var hide := Color(0.56, 0.57, 0.63)
			O.call(Vector3(2.9, 2.2, 2.0), Vector3(0, 2.2, 0), hide)
			O.call(Vector3(1.4, 1.5, 1.3), Vector3(1.6, 2.7, 0), hide)
			for x: float in [-0.8, 0.8]:
				for z: float in [-0.55, 0.55]:
					T.call(0.34, 0.36, 1.6, Vector3(x, 0.7, z), hide, 8)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.3, 1.3, 1.1), Vector3(1.3, 2.75, s * 0.95), hide.lightened(0.1))
				T.call(0.1, 0.03, 0.8, Vector3(2.25, 2.1, s * 0.35), WHITE, 6, Vector3(0, 0, -1.2))
			for k in 4:
				O.call(Vector3.ONE * (0.55 - k * 0.07), Vector3(2.3 + k * 0.1, 2.4 - k * 0.42, 0), hide)
			B.call(1.6, 0.2, 2.06, Vector3(-0.1, 3.1, 0), RED)
			B.call(1.7, 0.12, 2.1, Vector3(-0.1, 3.0, 0), GOLD, Vector3.ZERO, 0.4)
		"bear":
			var fur := Color(0.34, 0.22, 0.15)
			O.call(Vector3(1.4, 1.9, 1.2), Vector3(0, 1.2, 0), fur)
			O.call(Vector3.ONE * 1.0, Vector3(0, 2.4, 0.1), fur)
			O.call(Vector3(0.5, 0.4, 0.5), Vector3(0, 2.25, 0.55), Color(0.62, 0.46, 0.32))
			O.call(Vector3.ONE * 0.16, Vector3(0, 2.35, 0.8), Color(0.08, 0.07, 0.08))
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.34, Vector3(s * 0.4, 2.85, 0), fur)
				O.call(Vector3(0.45, 1.1, 0.45), Vector3(s * 0.8, 1.75, 0.25), fur)
				O.call(Vector3(0.6, 0.5, 0.9), Vector3(s * 0.45, 0.25, 0.4), fur)
	return p


## A four-legged animal, looking along +X.
static func _beast(p: Node3D, at: Vector3, fur: Color, face: Color, body: Vector3, legs: float, neck: float, head: float) -> void:
	SetPieces.ball(p, body, at + Vector3(0, legs + body.y * 0.42, 0), _p(fur))
	for x: float in [-0.3, 0.3]:
		for z: float in [-0.27, 0.27]:
			SetPieces.box(p, Vector3(0.18, legs + 0.3, 0.18), at + Vector3(x * body.x, (legs + 0.3) / 2.0, z * body.z), _p(face))
	var from := at + Vector3(body.x * 0.42, legs + body.y * 0.6, 0)
	var to := from + Vector3(0.12 + neck * 0.2, neck, 0)
	if neck > 0.3:
		SetPieces.box(p, Vector3(head * 0.6, from.distance_to(to) + 0.3, head * 0.55), (from + to) / 2.0, _p(fur), Vector3(0, 0, -0.2))
	SetPieces.ball(p, Vector3(head * 1.35, head * 0.85, head * 0.8), to + Vector3(head * 0.4, head * 0.2, 0), _p(face))
	for s: float in [-1.0, 1.0]:
		SetPieces.ball(p, Vector3(0.12, 0.3, 0.16) * (0.6 + head * 0.7), to + Vector3(0, head * 0.62, s * head * 0.36), _p(face))


## Trees, by the numbers in Region. The trunk starts a little below the ground.
static func tree(kind: int) -> Node3D:
	var p := Node3D.new()
	var bark := Color(0.36, 0.25, 0.18)
	var T := func(low: float, high: float, tall: float, at: Vector3, c: Color, turn := Vector3.ZERO) -> void:
		SetPieces.tube(p, low, high, tall, at, _p(c, 0.42), turn, 8 if kind < 11 else 5)
	var O := func(size: Vector3, at: Vector3, c: Color) -> void:
		SetPieces.ball(p, size, at, _p(c, 0.42))
	match kind:
		1:
			T.call(0.25, 0.2, 2.0, Vector3(0, 1.0, 0), bark)
			for k in 4:
				T.call(2.05 - k * 0.42, 0.5 - k * 0.16, 1.9, Vector3(0, 2.3 + k * 1.35, 0), Color(0.13, 0.35, 0.2).lightened(k * 0.05))
		2:
			T.call(0.18, 0.15, 1.2, Vector3(0, 0.6, 0), bark)
			T.call(0.7, 0.95, 1.0, Vector3(0, 1.4, 0), Color(0.12, 0.31, 0.16))
			T.call(0.95, 0.7, 3.0, Vector3(0, 3.4, 0), Color(0.13, 0.33, 0.17))
			T.call(0.7, 0.0, 3.4, Vector3(0, 6.6, 0), Color(0.15, 0.38, 0.19))
		3:
			for k in 4:
				T.call(0.28 - k * 0.03, 0.24 - k * 0.03, 1.85, Vector3(0.05 * k * k, 0.85 + k * 1.75, 0), Color(0.52, 0.4, 0.28).darkened(0.08 * (k % 2)), Vector3(0, 0, -0.05 * k))
			for k in 9:
				var a := TAU * k / 9.0
				var way := Vector3(sin(a), 0, cos(a))
				for j in 3:
					var node := SetPieces.box(p, Vector3(0.62 - j * 0.12, 0.07, 1.15), Vector3(0.45, 7.35, 0) + way * (0.55 + j * 0.95) + Vector3(0, [0.12, 0.0, -0.55][j], 0), _p(Color(0.2, 0.5, 0.2).lightened(0.06 * (k % 3)), 0.05))
					node.rotation = Vector3([-0.15, 0.32, 0.8][j], a, 0)
			for k in 3:
				O.call(Vector3.ONE * 0.4, Vector3(0.45 + sin(k * 2.1) * 0.35, 7.0, cos(k * 2.1) * 0.35), Color(0.42, 0.26, 0.14))
		4:
			T.call(0.42, 0.36, 4.2, Vector3(0, 2.1, 0), Color(0.25, 0.5, 0.26))
			O.call(Vector3(0.74, 0.6, 0.74), Vector3(0, 4.2, 0), Color(0.25, 0.5, 0.26))
			for s: float in [-1.0, 1.0]:
				T.call(0.22, 0.22, 0.8, Vector3(s * 0.55, 2.2 + s * 0.4, 0), Color(0.28, 0.54, 0.28), Vector3(0, 0, PI / 2))
				T.call(0.24, 0.2, 1.5, Vector3(s * 0.9, 2.9 + s * 0.4, 0), Color(0.28, 0.54, 0.28))
				O.call(Vector3.ONE * 0.42, Vector3(s * 0.9, 3.65 + s * 0.4, 0), Color(0.95, 0.4, 0.6))
		6:
			T.call(0.26, 0.17, 3.6, Vector3(0, 1.8, 0), bark)
			for s: float in [-1.0, 1.0]:
				T.call(0.14, 0.08, 2.2, Vector3(s * 0.75, 3.9, 0), bark, Vector3(0, 0, -s * 0.75))
				O.call(Vector3(4.0, 1.2, 3.8), Vector3(s * 1.5, 4.9 + s * 0.25, s * 0.4), Color(0.42, 0.52, 0.2))
			O.call(Vector3(3.6, 1.1, 3.6), Vector3(0, 5.5, -0.4), Color(0.48, 0.58, 0.24))
		7:
			T.call(0.16, 0.1, 5.4, Vector3(0, 2.7, 0), Color(0.92, 0.9, 0.86))
			for k in 4:
				T.call(0.165 - k * 0.01, 0.16 - k * 0.01, 0.14, Vector3(0, 0.8 + k * 0.75, 0), Color(0.2, 0.18, 0.18))
				O.call(Vector3(2.3, 1.7, 2.3) * (1.0 - k * 0.13), Vector3(sin(k * 2.2) * 0.45, 4.1 + k * 0.95, cos(k * 2.2) * 0.45), Color(0.5, 0.66, 0.26).lightened(k * 0.05))
		9:
			T.call(1.5, 1.0, 5.0, Vector3(0, 2.5, 0), Color(0.55, 0.42, 0.34))
			for k in 6:
				var a := k * 1.05
				T.call(0.34, 0.1, 2.4, Vector3(sin(a) * 1.3, 5.7, cos(a) * 1.3), Color(0.55, 0.42, 0.34), Vector3(cos(a) * 0.9, 0, -sin(a) * 0.9))
				O.call(Vector3(2.0, 1.0, 2.0), Vector3(sin(a) * 2.4, 6.6, cos(a) * 2.4), Color(0.36, 0.52, 0.22))
		10:
			for k in 20:
				var at := Vector3(-1.5 + (k % 5) * 0.75, 0.75, -1.1 + (k / 5) * 0.75)
				T.call(0.05, 0.04, 0.7, at, Color(0.25, 0.5, 0.2))
				T.call(0.12, 0.17, 0.32, at + Vector3(0, 0.45, 0), [RED, GOLD, Color(0.95, 0.4, 0.7), Color(0.55, 0.25, 0.75)][k / 5])
		11:   # bamboo
			for k in 6:
				var at := Vector3(sin(k * 2.4) * 0.36 * sqrt(k), 0, cos(k * 2.4) * 0.36 * sqrt(k))
				var tall := 7.0 - (k % 3) * 0.8
				SetPieces.tube(p, 0.12, 0.08, tall, at + Vector3(0, tall / 2.0 - 0.2, 0), _p(Color(0.5, 0.68, 0.24), 0.42), Vector3(at.z * 0.08, 0, -at.x * 0.08), 5)
				for j in 2:
					SetPieces.tube(p, 0.95 - j * 0.3, 0.05, 2.0, at * 1.5 + Vector3(0, tall - 1.4 + j * 1.1, 0), _p(Color(0.42, 0.68, 0.24).lightened(0.05 * ((k + j) % 3)), 0.42), Vector3(at.z * 0.2, 0, -at.x * 0.2), 6)
		12:   # olive
			T.call(0.42, 0.22, 1.7, Vector3(0, 0.7, 0), Color(0.45, 0.4, 0.34), Vector3(0, 0, 0.14))
			for k in 5:
				O.call(Vector3(2.0, 1.5, 2.0), Vector3(sin(k * 1.3) * 0.85, 2.3 + 0.3 * (k % 3), cos(k * 1.3) * 0.85), Color(0.5, 0.58, 0.42).lightened(0.05 * (k % 3)))
		13:   # eucalyptus
			T.call(0.26, 0.14, 6.4, Vector3(0, 3.1, 0), Color(0.86, 0.78, 0.7), Vector3(0, 0, 0.06))
			for k in 5:
				var a := k * 1.4
				T.call(0.09, 0.05, 2.2, Vector3(sin(a) * 0.7, 5.3 + k * 0.36, cos(a) * 0.7), Color(0.86, 0.78, 0.7), Vector3(cos(a) * 0.8, 0, -sin(a) * 0.8))
				O.call(Vector3(2.1, 1.2, 2.1), Vector3(sin(a) * 1.4, 6.2 + k * 0.45, cos(a) * 1.4), Color(0.42, 0.55, 0.4).lightened(0.05 * (k % 3)))
		14:   # live oak, hung with moss
			T.call(0.55, 0.4, 2.2, Vector3(0, 1.0, 0), bark)
			for k in 6:
				var a := k * TAU / 6.0
				T.call(0.24, 0.12, 3.0, Vector3(sin(a) * 1.2, 2.7, cos(a) * 1.2), bark, Vector3(cos(a) * 1.05, 0, -sin(a) * 1.05))
				O.call(Vector3(3.0, 1.7, 3.0), Vector3(sin(a) * 2.1, 3.9, cos(a) * 2.1), Color(0.26, 0.42, 0.2).lightened(0.05 * (k % 3)))
				for j in 1 + k % 2:
					T.call(0.3, 0.05, 1.7, Vector3(sin(a + 0.4 * j) * (2.4 - j * 0.7), 2.6, cos(a + 0.4 * j) * (2.4 - j * 0.7)), Color(0.62, 0.67, 0.56), Vector3(PI, 0, 0))
			O.call(Vector3(3.6, 1.9, 3.6), Vector3(0, 4.7, 0), Color(0.3, 0.47, 0.22))
		15:   # banana
			T.call(0.26, 0.17, 2.6, Vector3(0, 1.2, 0), Color(0.52, 0.62, 0.3))
			for k in 8:
				var a := TAU * k / 8.0
				var node := SetPieces.box(p, Vector3(0.75, 0.07, 2.6), Vector3(sin(a) * 1.05, 3.1 + 0.3 * (k % 2), cos(a) * 1.05), _p(Color(0.36, 0.66, 0.22).lightened(0.07 * (k % 2)), 0.42))
				node.rotation = Vector3(-0.35 + 0.5 * (k % 2), a, 0)
			for k in 5:
				O.call(Vector3(0.24, 0.5, 0.24), Vector3(0.42 + 0.1 * (k % 2), 1.7 + k * 0.17, 0.2 - k * 0.1), GOLD)
		16:   # aspen in fall
			T.call(0.15, 0.09, 5.2, Vector3(0, 2.6, 0), Color(0.92, 0.9, 0.86))
			for k in 5:
				O.call(Vector3(1.9, 1.5, 1.9) * (1.0 - k * 0.12), Vector3(sin(k * 2.2) * 0.4, 3.1 + k * 0.85, cos(k * 2.2) * 0.4), Color(1.0, 0.76, 0.14).lightened(0.06 * (k % 3)))
		17:   # thin northern spruce
			T.call(0.16, 0.12, 1.4, Vector3(0, 0.6, 0), bark)
			for k in 6:
				T.call(1.0 - k * 0.13, 0.3 - k * 0.05, 1.5, Vector3(0, 1.6 + k * 1.15, 0), Color(0.12, 0.29, 0.22).lightened(k * 0.03))
		18:   # Joshua tree
			T.call(0.34, 0.26, 2.2, Vector3(0, 1.0, 0), Color(0.5, 0.4, 0.28))
			for k in 4:
				var a := k * TAU / 4.0 + 0.3
				T.call(0.2, 0.17, 1.7, Vector3(sin(a) * 0.65, 2.6 + 0.3 * (k % 2), cos(a) * 0.65), Color(0.5, 0.4, 0.28), Vector3(cos(a) * 0.8, 0, -sin(a) * 0.8))
				for j in 6:
					var b := j * TAU / 6.0
					T.call(0.24, 0.0, 1.5, Vector3(sin(a) * 1.25 + sin(b) * 0.4, 3.4 + 0.3 * (k % 2), cos(a) * 1.25 + cos(b) * 0.4), Color(0.42, 0.56, 0.3), Vector3(cos(b) * 0.7, 0, -sin(b) * 0.7))
		19:   # monkey puzzle
			T.call(0.3, 0.17, 6.4, Vector3(0, 3.1, 0), Color(0.42, 0.34, 0.28))
			for k in 4:
				for j in 6:
					var a := j * TAU / 6.0 + k * 0.5
					var out := 1.5 - k * 0.24
					T.call(0.3, 0.12, out * 1.5, Vector3(sin(a) * out * 0.6, 4.3 + k * 0.85, cos(a) * out * 0.6), Color(0.16, 0.38, 0.22).lightened(0.05 * (j % 2)), Vector3(cos(a) * 1.2, 0, -sin(a) * 1.2))
			O.call(Vector3(1.1, 0.9, 1.1), Vector3(0, 7.4, 0), Color(0.18, 0.42, 0.24))
		20:   # umbrella pine
			T.call(0.3, 0.2, 5.4, Vector3(0, 2.6, 0), Color(0.5, 0.34, 0.24))
			for k in 6:
				var a := k * TAU / 6.0
				T.call(0.11, 0.07, 2.0, Vector3(sin(a) * 0.7, 5.6, cos(a) * 0.7), Color(0.5, 0.34, 0.24), Vector3(cos(a) * 0.8, 0, -sin(a) * 0.8))
				O.call(Vector3(2.7, 1.3, 2.7), Vector3(sin(a) * 1.5, 6.4, cos(a) * 1.5), Color(0.2, 0.42, 0.2).lightened(0.05 * (k % 2)))
			O.call(Vector3(3.2, 1.5, 3.2), Vector3(0, 6.8, 0), Color(0.24, 0.46, 0.22))
		21:   # dragon tree
			T.call(0.45, 0.36, 3.0, Vector3(0, 1.4, 0), Color(0.6, 0.55, 0.5))
			for k in 7:
				var a := k * TAU / 7.0
				T.call(0.2, 0.12, 2.0, Vector3(sin(a) * 0.7, 3.5, cos(a) * 0.7), Color(0.6, 0.55, 0.5), Vector3(cos(a) * 0.75, 0, -sin(a) * 0.75))
				T.call(0.5, 1.1, 0.9, Vector3(sin(a) * 1.5, 4.5, cos(a) * 1.5), Color(0.3, 0.5, 0.36).lightened(0.06 * (k % 2)))
			T.call(0.6, 1.3, 1.0, Vector3(0, 4.8, 0), Color(0.34, 0.55, 0.4))
		22:   # poplar
			T.call(0.2, 0.14, 1.6, Vector3(0, 0.7, 0), bark)
			for k in 5:
				O.call(Vector3(1.6 - absf(k - 1.5) * 0.18, 2.6, 1.6 - absf(k - 1.5) * 0.18), Vector3(0.1 * (k % 2), 2.2 + k * 1.45, 0), Color(0.36, 0.58, 0.22).lightened(0.05 * (k % 2)))
		23, 25:   # flame tree, and jacaranda
			var bloom := Color(0.96, 0.24, 0.1) if kind == 23 else Color(0.62, 0.42, 0.9)
			T.call(0.3, 0.2, 2.8, Vector3(0, 1.3, 0), bark)
			for k in 5:
				var a := k * TAU / 5.0
				T.call(0.13, 0.07, 2.4, Vector3(sin(a) * 0.9, 3.2, cos(a) * 0.9), bark, Vector3(cos(a) * 0.9, 0, -sin(a) * 0.9))
				O.call(Vector3(2.6, 1.2, 2.6), Vector3(sin(a) * 1.6, 4.1, cos(a) * 1.6), bloom.lightened(0.08 * (k % 3)))
			O.call(Vector3(2.8, 1.3, 2.8), Vector3(0, 4.7, 0), bloom)
			O.call(Vector3(2.8, 0.7, 2.8), Vector3(0, 3.7, 0), Color(0.34, 0.56, 0.24))
		24:   # agave with its tall flower
			for k in 11:
				var a := k * 2.4
				var lean := 0.25 + 0.09 * k
				T.call(0.24, 0.01, 2.0, Vector3(sin(a) * lean * 0.8, 0.85 - lean * 0.24, cos(a) * lean * 0.8), Color(0.4, 0.6, 0.56).lightened(0.05 * (k % 3)), Vector3(cos(a) * lean, 0, -sin(a) * lean))
			T.call(0.1, 0.06, 4.6, Vector3(0, 2.5, 0), Color(0.55, 0.62, 0.3))
			for k in 5:
				O.call(Vector3(1.0 - k * 0.13, 0.3, 1.0 - k * 0.13), Vector3(0, 3.3 + k * 0.42, 0), GOLD)
		_:
			var leaf: Color = {5: Color(1.0, 0.66, 0.78), 8: Color(0.92, 0.4, 0.12)}.get(kind, Color(0.24, 0.46, 0.2))
			T.call(0.26, 0.16, 3.4, Vector3(0, 1.7, 0), bark)
			for s: float in [-1.0, 1.0]:
				T.call(0.1, 0.06, 1.6, Vector3(s * 0.5, 3.1, s * 0.2), bark, Vector3(0, 0, -s * 0.8))
			O.call(Vector3(3.3, 2.9, 3.3), Vector3(0, 4.3, 0), leaf)
			O.call(Vector3(2.4, 2.1, 2.4), Vector3(1.05, 5.1, 0.5), leaf.lightened(0.14))
			O.call(Vector3(2.1, 1.9, 2.1), Vector3(-0.95, 5.0, -0.6), leaf.lightened(0.07))
			O.call(Vector3(1.9, 1.7, 1.9), Vector3(-0.3, 5.6, 0.75), leaf.lightened(0.2))
			O.call(Vector3(1.8, 1.5, 1.8), Vector3(-1.1, 3.8, 0.9), leaf.darkened(0.1))
	return p


## Melts a model down to one mesh, so any number of parts costs one draw. Colors go in the vertices, glow in
## UV2.x, and how far it sways in the wind in UV2.y.
static func bake(model: Node3D, sway := 0.0, fine := false, far := false) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var extra := PackedVector2Array()
	var index := PackedInt32Array()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		var place := part.transform
		var up := part.get_parent()
		while up != model and up is Node3D:
			place = (up as Node3D).transform * place
			up = up.get_parent()
		var shape: Mesh = part.mesh.duplicate()
		var big := maxf(place.basis.x.length(), place.basis.y.length())
		if shape is SphereMesh and (not fine or big < 0.22):
			shape.radial_segments = 14 if big > 3.5 else (9 if big > 0.5 else 6)
			shape.rings = 6 if big > 3.5 else (4 if big > 0.5 else 2)
		if far and shape is SphereMesh:
			shape.radial_segments = 5
			shape.rings = 2
		elif far and shape is CylinderMesh:
			shape.radial_segments = mini(shape.radial_segments, 6 if shape.top_radius < 0.05 else 3)
			shape.rings = 0
		var paint: StandardMaterial3D = part.material_override if part.material_override else shape.surface_get_material(0)
		var arrays := shape.surface_get_arrays(0)
		var first := points.size()
		var turn := place.basis.inverse().transposed()
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			var at := place * v
			points.append(at)
			colors.append(paint.albedo_color)
			extra.append(Vector2(paint.emission_energy_multiplier if paint.emission_enabled else 0.0, maxf(at.y, 0.0) * sway))
		for v: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((turn * v).normalized())
		# Without the pieces at the poles of balls that have no width.
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for t in range(0, order.size(), 3):
			var a := corners[order[t]]
			var b := corners[order[t + 1]]
			var c := corners[order[t + 2]]
			if not (a.is_equal_approx(b) or b.is_equal_approx(c) or c.is_equal_approx(a)):
				index.append_array([first + order[t], first + order[t + 1], first + order[t + 2]])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV2] = extra
	out[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	model.free()
	return mesh
