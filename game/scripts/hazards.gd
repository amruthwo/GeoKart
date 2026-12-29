class_name Hazards
extends RefCounted
## What stands in the road, by region: about as big as a traffic cone everywhere, since they all hit the same.
## Each is baked into one mesh, so it costs a single draw.

const WHITE := Color(0.96, 0.95, 0.9)
const RED := Color(0.9, 0.15, 0.14)
const ORANGE := Color(1.0, 0.45, 0.06)
const GOLD := Color(1.0, 0.76, 0.22)
const WOOD := Color(0.6, 0.36, 0.18)
const BLACK := Color(0.09, 0.08, 0.13)
const SKIN := Color(1.0, 0.8, 0.64)

## A region without a line of its own uses the one it's based on, and a cone when that has none either.
const KINDS := {
	"las_vegas": "dice", "vegas": "dice", "nevada": "dice", "san_francisco": "crab", "bayarea": "crab", "cascadia": "donut",
	"mediterranean": "gelato", "spain": "oranges", "portugal": "oranges", "barcelona": "oranges", "tuscany": "barrel", "provence": "barrel",
	"aegean": "amphora", "anatolia": "tea", "alps": "cheese", "netherlands": "cheese",
	"germany": "gnome", "bohemia": "gnome", "poland": "gnome", "danube": "barrel", "caucasus": "barrel", "paris": "cheese",
	"russia": "doll", "ukraine": "doll", "siberia": "doll",
	"nordic": "helmet", "britain": "teapot", "scotland": "curling", "southafrica": "penguin", "patagonia": "penguin",
	"desert": "amphora", "savanna": "drum", "southasia": "tiffin",
	"eastasia": "dumplings", "japan": "daruma", "korea": "jar", "mongolia": "drum",
	"tropics": "coconuts", "hawaii": "pineapple", "polynesia": "pineapple",
	"latin": "football", "havana": "dominoes", "caribbean": "coconuts", "mexico": "cactus", "yucatan": "cactus", "southwest": "cactus",
	"mountainwest": "campfire", "america": "donut", "pacificcoast": "beachball", "oceania": "beachball",
}

static var _baked := {}


static func kind_for(place: String) -> String:
	while not KINDS.has(place):
		var next: String = Region.PLACES.get(place, {}).get("base", "")
		if next == "" or next == place:
			return "cone"
		place = next
	return KINDS[place]


static func mesh(kind: String) -> Mesh:
	if not _baked.has(kind):
		_baked[kind] = Roadside.bake(make(kind), 0.0, true)
	return _baked[kind]


static func make(kind: String) -> Node3D:
	var p := Node3D.new()
	var B := func(size: Vector3, at: Vector3, c: Color, turn := Vector3.ZERO) -> void:
		SetPieces.box(p, size, at, SetPieces.paint(c, 0.25), turn)
	var T := func(low: float, high: float, tall: float, at: Vector3, c: Color, turn := Vector3.ZERO, sides := 14) -> void:
		SetPieces.tube(p, low, high, tall, at, SetPieces.paint(c, 0.25), turn, sides)
	var O := func(size: Vector3, at: Vector3, c: Color) -> void:
		SetPieces.ball(p, size, at, SetPieces.paint(c, 0.25))
	var flat := Vector3(PI / 2, 0, 0)
	match kind:
		"dice":
			for i in 2:
				var turn := Basis(Vector3.UP, i * 0.8 - 0.2)
				var at := Vector3(i * 0.84 - 0.42, 0.41, i * 0.3)
				B.call(Vector3.ONE * 0.82, at, RED, Vector3(0, i * 0.8 - 0.2, 0))
				for face: Array in [[Vector3.UP, 5], [Vector3.BACK, 3], [Vector3.FORWARD, 4], [Vector3.RIGHT, 6], [Vector3.LEFT, 1]]:
					var out: Vector3 = face[0]
					var a := Vector3.RIGHT if absf(out.x) < 0.5 else Vector3.BACK
					var b := out.cross(a)
					for dot: Vector2 in _dots(face[1]):
						O.call(Vector3.ONE * 0.18, at + turn * (out * 0.37 + a * dot.x * 0.23 + b * dot.y * 0.23), WHITE)
		"crab":
			var shell := Color(0.95, 0.27, 0.12)
			O.call(Vector3(1.25, 0.62, 0.95), Vector3(0, 0.55, 0), shell)
			for side: float in [-1.0, 1.0]:
				T.call(0.05, 0.05, 0.35, Vector3(side * 0.22, 0.95, 0.3), shell)
				O.call(Vector3.ONE * 0.26, Vector3(side * 0.22, 1.16, 0.3), WHITE)
				O.call(Vector3.ONE * 0.14, Vector3(side * 0.22, 1.18, 0.41), BLACK)
				T.call(0.09, 0.09, 0.55, Vector3(side * 0.62, 0.75, 0.32), shell, Vector3(0, 0, -side * 0.5))
				O.call(Vector3(0.42, 0.6, 0.34), Vector3(side * 0.74, 1.15, 0.38), shell)
				O.call(Vector3(0.18, 0.36, 0.36), Vector3(side * 0.65, 1.34, 0.4), Color(1.0, 0.62, 0.4))
				for k in 3:
					T.call(0.06, 0.04, 0.6, Vector3(side * 0.65, 0.26, 0.15 - k * 0.28), shell, Vector3(0, 0, side * 0.7), 6)
		"gelato":   # somebody dropped it
			O.call(Vector3(1.7, 0.16, 1.5), Vector3(0, 0.06, 0), Color(1.0, 0.72, 0.8))
			O.call(Vector3.ONE * 0.85, Vector3(-0.3, 0.38, 0), Color(1.0, 0.55, 0.7))
			O.call(Vector3.ONE * 0.85, Vector3(0.32, 0.38, 0.1), Color(0.6, 0.9, 0.7))
			T.call(0.52, 0.04, 1.15, Vector3(0, 1.15, 0.05), Color(0.88, 0.6, 0.28), Vector3(0.12, 0, 0.16), 10)
			T.call(0.56, 0.54, 0.14, Vector3(0.08, 0.62, 0), Color(0.75, 0.46, 0.18), Vector3(0.12, 0, 0.16), 10)
		"oranges":
			for x: float in [-0.7, 0.7]:
				B.call(Vector3(0.1, 0.62, 1.0), Vector3(x, 0.35, 0), WOOD)
			for z: float in [-0.48, 0.48]:
				for y: float in [0.18, 0.5]:
					B.call(Vector3(1.5, 0.22, 0.08), Vector3(0, y, z), Color(0.8, 0.58, 0.32))
			for k in 6:
				O.call(Vector3.ONE * 0.5, Vector3(-0.44 + (k % 3) * 0.44, 0.68, -0.22 + (k / 3) * 0.44), Color(1.0, 0.52, 0.05))
			for k in 2:
				O.call(Vector3.ONE * 0.5, Vector3(-0.22 + k * 0.44, 1.02, 0), Color(1.0, 0.6, 0.1))
			B.call(Vector3(0.3, 0.05, 0.16), Vector3(0.28, 1.3, 0), Color(0.25, 0.65, 0.25), Vector3(0, 0.5, 0.3))
		"barrel":
			T.call(0.5, 0.62, 0.7, Vector3(0, 0.35, 0), WOOD)
			T.call(0.62, 0.5, 0.7, Vector3(0, 1.05, 0), WOOD)
			for y: float in [0.22, 0.6, 0.82, 1.2]:
				T.call(0.6 if y in [0.22, 1.2] else 0.65, 0.6 if y in [0.22, 1.2] else 0.65, 0.09, Vector3(0, y, 0), Color(0.32, 0.32, 0.4))
			T.call(0.44, 0.44, 0.04, Vector3(0, 1.41, 0), Color(0.45, 0.08, 0.2))
		"amphora":
			var clay := Color(0.86, 0.45, 0.24)
			T.call(0.28, 0.6, 0.6, Vector3(0, 0.3, 0), clay)
			T.call(0.6, 0.24, 0.55, Vector3(0, 0.87, 0), clay)
			T.call(0.61, 0.61, 0.14, Vector3(0, 0.6, 0), BLACK)
			T.call(0.2, 0.2, 0.35, Vector3(0, 1.3, 0), clay)
			T.call(0.3, 0.32, 0.12, Vector3(0, 1.5, 0), BLACK)
			for side: float in [-1.0, 1.0]:
				B.call(Vector3(0.1, 0.55, 0.12), Vector3(side * 0.46, 1.2, 0), clay, Vector3(0, 0, side * 0.25))
				B.call(Vector3(0.3, 0.1, 0.12), Vector3(side * 0.3, 1.44, 0), clay)
		"tea":   # a tulip glass on its saucer
			T.call(0.5, 0.78, 0.12, Vector3(0, 0.06, 0), WHITE, Vector3.ZERO, 20)
			T.call(0.72, 0.72, 0.03, Vector3(0, 0.13, 0), RED, Vector3.ZERO, 20)
			T.call(0.3, 0.46, 0.35, Vector3(0, 0.33, 0), Color(0.78, 0.16, 0.05))
			T.call(0.46, 0.33, 0.35, Vector3(0, 0.67, 0), Color(0.85, 0.22, 0.06))
			T.call(0.33, 0.42, 0.25, Vector3(0, 0.96, 0), Color(0.93, 0.36, 0.1))
			T.call(0.42, 0.48, 0.24, Vector3(0, 1.2, 0), Color(0.82, 0.93, 0.97))
			T.call(0.49, 0.49, 0.05, Vector3(0, 1.33, 0), GOLD)
			for x: float in [-0.52, 0.55]:
				B.call(Vector3.ONE * 0.22, Vector3(x, 0.25, 0.32), WHITE, Vector3(0, x, 0))
		"cheese":
			T.call(0.75, 0.75, 0.55, Vector3(0, 0.28, 0), GOLD, Vector3.ZERO, 22)
			T.call(0.77, 0.77, 0.4, Vector3(0, 0.28, 0), Color(0.85, 0.5, 0.12), Vector3.ZERO, 22)
			T.call(0.56, 0.56, 0.6, Vector3(0.05, 0.85, 0), Color(1.0, 0.85, 0.35), Vector3.ZERO, 3)
			for at: Vector3 in [Vector3(0.05, 1.12, 0.1), Vector3(-0.15, 0.95, 0.24), Vector3(0.3, 0.8, 0.16), Vector3(0.1, 0.9, -0.28)]:
				O.call(Vector3.ONE * 0.2, at, Color(0.8, 0.55, 0.12))
		"gnome":
			T.call(0.5, 0.36, 0.65, Vector3(0, 0.36, 0), Color(0.15, 0.4, 0.8))
			T.call(0.52, 0.52, 0.1, Vector3(0, 0.3, 0), BLACK)
			for x: float in [-0.24, 0.24]:
				O.call(Vector3(0.4, 0.26, 0.55), Vector3(x, 0.12, 0.2), Color(0.35, 0.2, 0.12))
			O.call(Vector3.ONE * 0.62, Vector3(0, 0.86, 0), SKIN)
			O.call(Vector3(0.62, 0.66, 0.4), Vector3(0, 0.68, 0.2), WHITE)
			O.call(Vector3.ONE * 0.17, Vector3(0, 0.92, 0.36), Color(1.0, 0.55, 0.45))
			for x: float in [-0.13, 0.13]:
				O.call(Vector3.ONE * 0.09, Vector3(x, 1.0, 0.27), BLACK)
			T.call(0.38, 0.02, 0.75, Vector3(0, 1.42, 0), RED)
		"doll":
			O.call(Vector3(1.15, 1.15, 1.15), Vector3(0, 0.55, 0), RED)
			T.call(0.44, 0.44, 0.08, Vector3(0, 0.06, 0), GOLD)
			O.call(Vector3(0.82, 0.86, 0.82), Vector3(0, 1.2, 0), RED)
			O.call(Vector3(0.56, 0.6, 0.35), Vector3(0, 1.22, 0.28), SKIN)
			O.call(Vector3(0.6, 0.7, 0.3), Vector3(0, 0.58, 0.46), GOLD)
			O.call(Vector3(0.3, 0.3, 0.15), Vector3(0, 0.6, 0.6), RED)
			for x: float in [-0.11, 0.11]:
				O.call(Vector3.ONE * 0.08, Vector3(x, 1.27, 0.45), BLACK)
		"penguin":
			O.call(Vector3(0.95, 1.2, 0.9), Vector3(0, 0.66, 0), BLACK)
			O.call(Vector3(0.72, 1.0, 0.5), Vector3(0, 0.6, 0.24), WHITE)
			O.call(Vector3.ONE * 0.66, Vector3(0, 1.3, 0), BLACK)
			for x: float in [-1.0, 1.0]:
				O.call(Vector3(0.3, 0.12, 0.45), Vector3(x * 0.22, 0.06, 0.25), ORANGE)
				O.call(Vector3(0.14, 0.75, 0.45), Vector3(x * 0.48, 0.72, 0), BLACK)
				O.call(Vector3(0.3, 0.36, 0.2), Vector3(x * 0.15, 1.33, 0.24), WHITE)
				O.call(Vector3.ONE * 0.1, Vector3(x * 0.15, 1.38, 0.34), BLACK)
			T.call(0.1, 0.01, 0.32, Vector3(0, 1.24, 0.42), GOLD, flat, 6)
		"helmet":
			# A Viking helmet, horns and all. Real ones had none, but nobody would know it.
			var iron := Color(0.62, 0.66, 0.74)
			O.call(Vector3(1.3, 1.5, 1.3), Vector3(0, 0.36, 0), iron)
			T.call(0.7, 0.68, 0.24, Vector3(0, 0.26, 0), GOLD, Vector3.ZERO, 18)
			B.call(Vector3(0.14, 0.1, 1.36), Vector3(0, 1.02, 0), GOLD)
			B.call(Vector3(0.14, 0.75, 0.1), Vector3(0, 0.68, 0.6), GOLD, Vector3(-0.42, 0, 0))
			B.call(Vector3(0.2, 0.42, 0.1), Vector3(0, 0.12, 0.71), GOLD)
			for x: float in [-1.0, 1.0]:
				T.call(0.2, 0.17, 0.34, Vector3(x * 0.74, 0.62, 0), WHITE, Vector3(0, 0, -x * 1.3), 10)
				T.call(0.17, 0.12, 0.36, Vector3(x * 0.98, 0.8, 0), WHITE, Vector3(0, 0, -x * 0.6), 10)
				T.call(0.12, 0.02, 0.44, Vector3(x * 1.05, 1.16, 0), Color(0.85, 0.72, 0.5), Vector3(0, 0, x * 0.12), 10)
		"teapot":
			O.call(Vector3(1.15, 1.0, 1.15), Vector3(0, 0.56, 0), WHITE)
			T.call(0.4, 0.46, 0.12, Vector3(0, 0.06, 0), Color(0.15, 0.3, 0.7))
			T.call(0.585, 0.585, 0.12, Vector3(0, 0.6, 0), Color(0.15, 0.3, 0.7), Vector3.ZERO, 20)
			T.call(0.36, 0.3, 0.1, Vector3(0, 1.05, 0), Color(0.15, 0.3, 0.7))
			O.call(Vector3.ONE * 0.2, Vector3(0, 1.18, 0), GOLD)
			T.call(0.15, 0.09, 0.62, Vector3(0.68, 0.76, 0), WHITE, Vector3(0, 0, -0.65))
			B.call(Vector3(0.3, 0.1, 0.13), Vector3(-0.66, 0.85, 0), WHITE)
			B.call(Vector3(0.1, 0.5, 0.13), Vector3(-0.8, 0.64, 0), WHITE)
			B.call(Vector3(0.3, 0.1, 0.13), Vector3(-0.66, 0.4, 0), WHITE)
		"curling":
			O.call(Vector3(1.5, 0.75, 1.5), Vector3(0, 0.4, 0), Color(0.5, 0.52, 0.58))
			T.call(0.755, 0.755, 0.16, Vector3(0, 0.4, 0), Color(0.72, 0.74, 0.8), Vector3.ZERO, 22)
			T.call(0.42, 0.42, 0.08, Vector3(0, 0.78, 0), RED, Vector3.ZERO, 18)
			T.call(0.1, 0.1, 0.35, Vector3(-0.25, 0.95, 0), RED)
			B.call(Vector3(0.75, 0.15, 0.2), Vector3(0.05, 1.15, 0), RED)
		"drum":
			T.call(0.36, 0.24, 0.55, Vector3(0, 0.27, 0), WOOD)
			T.call(0.24, 0.6, 0.75, Vector3(0, 0.92, 0), WOOD)
			T.call(0.62, 0.62, 0.1, Vector3(0, 1.32, 0), WHITE, Vector3.ZERO, 18)
			T.call(0.6, 0.6, 0.09, Vector3(0, 1.2, 0), RED, Vector3.ZERO, 18)
			T.call(0.3, 0.3, 0.1, Vector3(0, 0.56, 0), GOLD)
			for k in 8:
				var a := TAU * k / 8.0
				B.call(Vector3(0.06, 0.62, 0.06), Vector3(sin(a) * 0.46, 0.88, cos(a) * 0.46), GOLD if k % 2 else Color(0.2, 0.65, 0.4), Vector3(cos(a) * 0.42, 0, -sin(a) * 0.42))
		"tiffin":   # a stacked steel lunchbox
			for k in 3:
				T.call(0.54, 0.54, 0.36, Vector3(0, 0.2 + k * 0.4, 0), [Color(0.95, 0.35, 0.5), GOLD, Color(0.15, 0.68, 0.7)][k], Vector3.ZERO, 18)
				T.call(0.58, 0.58, 0.06, Vector3(0, 0.39 + k * 0.4, 0), Color(0.85, 0.87, 0.93), Vector3.ZERO, 18)
			T.call(0.5, 0.2, 0.14, Vector3(0, 1.29, 0), Color(0.85, 0.87, 0.93))
			for x: float in [-0.62, 0.62]:
				B.call(Vector3(0.07, 1.4, 0.16), Vector3(x, 0.75, 0), Color(0.7, 0.72, 0.8))
			B.call(Vector3(1.3, 0.09, 0.18), Vector3(0, 1.47, 0), Color(0.7, 0.72, 0.8))
		"dumplings":
			for k in 2:
				T.call(0.72, 0.72, 0.36, Vector3(0, 0.2 + k * 0.4, 0), Color(0.88, 0.66, 0.36), Vector3.ZERO, 20)
				T.call(0.76, 0.76, 0.08, Vector3(0, 0.36 + k * 0.4, 0), WOOD, Vector3.ZERO, 20)
			for k in 4:
				var at := Vector3(sin(k * TAU / 4) * 0.34, 0.86, cos(k * TAU / 4) * 0.34)
				O.call(Vector3(0.52, 0.42, 0.52), at, WHITE)
				T.call(0.1, 0.03, 0.12, at + Vector3(0, 0.23, 0), WHITE, Vector3.ZERO, 6)
		"daruma":
			O.call(Vector3(1.35, 1.35, 1.25), Vector3(0, 0.66, 0), RED)
			O.call(Vector3(0.9, 0.62, 0.4), Vector3(0, 0.86, 0.45), SKIN)
			for x: float in [-0.2, 0.2]:
				O.call(Vector3(0.28, 0.28, 0.14), Vector3(x, 0.92, 0.61), WHITE)
				O.call(Vector3.ONE * 0.12, Vector3(x, 0.92, 0.67), BLACK)
				B.call(Vector3(0.32, 0.09, 0.1), Vector3(x * 1.1, 1.12, 0.57), BLACK, Vector3(0, 0, x * 1.2))
			B.call(Vector3(0.36, 0.07, 0.1), Vector3(0, 0.67, 0.63), BLACK)
			for x: float in [-0.3, 0.0, 0.3]:
				B.call(Vector3(0.07, 0.34, 0.06), Vector3(x, 0.36, 0.55), GOLD, Vector3(-0.45, 0, x))
		"jar":   # an onggi, for kimchi
			var glaze := Color(0.45, 0.24, 0.14)
			T.call(0.42, 0.68, 0.55, Vector3(0, 0.28, 0), glaze, Vector3.ZERO, 18)
			T.call(0.68, 0.5, 0.5, Vector3(0, 0.8, 0), glaze, Vector3.ZERO, 18)
			T.call(0.69, 0.69, 0.08, Vector3(0, 0.56, 0), GOLD, Vector3.ZERO, 18)
			T.call(0.62, 0.55, 0.12, Vector3(0, 1.1, 0), Color(0.62, 0.34, 0.2), Vector3.ZERO, 18)
			O.call(Vector3(0.95, 0.32, 0.95), Vector3(0, 1.16, 0), Color(0.62, 0.34, 0.2))
			T.call(0.1, 0.14, 0.14, Vector3(0, 1.36, 0), GOLD)
			for x: float in [-0.25, 0.0, 0.25]:
				O.call(Vector3(0.34, 0.16, 0.4), Vector3(x, 1.03, 0.52), RED if x == 0.0 else Color(0.6, 0.85, 0.4))
		"coconuts":
			for at: Vector3 in [Vector3(-0.42, 0.4, 0.1), Vector3(0.42, 0.4, 0.1), Vector3(0, 0.4, -0.5)]:
				O.call(Vector3.ONE * 0.82, at, Color(0.45, 0.27, 0.14))
			O.call(Vector3.ONE * 0.84, Vector3(0, 1.0, -0.05), Color(0.3, 0.72, 0.25))
			T.call(0.3, 0.3, 0.05, Vector3(0, 1.39, -0.05), WHITE)
			T.call(0.035, 0.035, 0.45, Vector3(0.1, 1.55, -0.05), Color(1.0, 0.3, 0.55), Vector3(0, 0, -0.3), 6)
			for x: float in [-0.12, 0.12]:
				O.call(Vector3.ONE * 0.13, Vector3(-0.42 + x, 0.52, 0.47), BLACK)
		"pineapple":
			O.call(Vector3(1.05, 1.3, 1.05), Vector3(0, 0.64, 0), GOLD)
			for row in 4:
				for k in 8:
					var a := TAU * (k + 0.5 * (row % 2)) / 8.0
					var y := 0.28 + row * 0.24
					var r := 0.525 * sqrt(maxf(1.0 - pow((y - 0.64) / 0.65, 2.0), 0.0))
					O.call(Vector3.ONE * 0.13, Vector3(sin(a) * r, y, cos(a) * r), Color(0.75, 0.42, 0.08))
			for k in 7:
				var a := TAU * k / 7.0
				var lean := 0.0 if k == 0 else 0.5
				T.call(0.13, 0.01, 0.65, Vector3(sin(a) * lean * 0.4, 1.5, cos(a) * lean * 0.4), Color(0.2, 0.62, 0.25), Vector3(cos(a) * lean, 0, -sin(a) * lean), 5)
		"football":
			O.call(Vector3.ONE * 1.4, Vector3(0, 0.7, 0), WHITE)
			for k in 12:   # the corners of an icosahedron
				var way := Vector3.UP if k == 0 else Vector3.DOWN if k == 11 else Vector3(sin(k * TAU / 5 + (0.0 if k < 6 else PI / 5)) * 0.894, 0.447 if k < 6 else -0.447, cos(k * TAU / 5 + (0.0 if k < 6 else PI / 5)) * 0.894)
				var tilt := Basis(Quaternion(Vector3.UP, way)) if k != 11 else Basis(Vector3.RIGHT, PI)
				T.call(0.27, 0.25, 0.06, Vector3(0, 0.7, 0) + way * 0.68, BLACK, tilt.get_euler(), 5)
		"dominoes":
			for i in 3:
				var at := Vector3(-0.5 + i * 0.5, 0.68, i * 0.12 - 0.1)
				var lean := Vector3(0, 0, -0.16 - i * 0.1)
				var turn := Basis.from_euler(lean)
				B.call(Vector3(0.24, 1.36, 0.8), at, WHITE, lean)
				B.call(Vector3(0.26, 0.05, 0.7), at, BLACK, lean)
				for half in 2:
					for dot: Vector2 in _dots([5, 3, 6, 2, 4, 1][i * 2 + half]):
						for side: float in [-0.1, 0.1]:
							O.call(Vector3.ONE * 0.13, at + turn * Vector3(side, (0.35 if half else -0.35) + dot.y * 0.19, dot.x * 0.22), BLACK)
		"cactus":
			var green := Color(0.25, 0.62, 0.3)
			T.call(0.36, 0.52, 0.5, Vector3(0, 0.25, 0), Color(0.86, 0.45, 0.24))
			T.call(0.56, 0.56, 0.12, Vector3(0, 0.5, 0), Color(0.95, 0.6, 0.35))
			T.call(0.28, 0.26, 0.9, Vector3(0, 0.95, 0), green, Vector3.ZERO, 8)
			O.call(Vector3(0.53, 0.45, 0.53), Vector3(0, 1.4, 0), green)
			for side: float in [-1.0, 1.0]:
				var y := 0.95 + side * 0.1
				T.call(0.13, 0.13, 0.4, Vector3(side * 0.38, y, 0), green, Vector3(0, 0, PI / 2), 8)
				T.call(0.14, 0.13, 0.4, Vector3(side * 0.56, y + 0.18, 0), green, Vector3.ZERO, 8)
				O.call(Vector3.ONE * 0.27, Vector3(side * 0.56, y + 0.38, 0), green)
			O.call(Vector3(0.32, 0.22, 0.32), Vector3(0, 1.66, 0), Color(1.0, 0.35, 0.6))
		"campfire":
			# Logs leaning together over a tall flame, and marshmallows on a stick.
			for k in 9:
				var a := TAU * k / 9.0
				O.call(Vector3(0.38, 0.32, 0.38), Vector3(sin(a) * 0.74, 0.13, cos(a) * 0.74), Color(0.62, 0.63, 0.7))
			for flame: Array in [[0.44, 1.5, RED, 0.0], [0.34, 1.15, ORANGE, 0.12], [0.22, 0.75, Color(1.0, 0.9, 0.35), 0.24]]:
				for k in 3:
					var a := TAU * k / 3.0 + 0.5
					var tall: float = flame[1] * [1.0, 0.72, 0.84][k]
					SetPieces.tube(p, flame[0] * 0.7, 0.01, tall, Vector3(sin(a) * (0.14 + flame[3]), 0.2 + tall / 2.0, cos(a) * (0.14 + flame[3])), SetPieces.paint(flame[2], 1.4), Vector3.ZERO, 7)
			for k in 6:
				var a := TAU * k / 6.0
				SetPieces.tube(p, 0.1, 0.08, 1.05, Vector3(sin(a) * 0.36, 0.44, cos(a) * 0.36), SetPieces.paint(Color(0.42, 0.24, 0.12), 0.2), Vector3(-0.6 * cos(a), 0, 0.6 * sin(a)), 7)
			T.call(0.035, 0.035, 1.5, Vector3(0.62, 1.0, 0.3), WOOD, Vector3(0, 0, 0.75), 6)
			for k in 3:
				T.call(0.13, 0.13, 0.17, Vector3(0.28 - k * 0.15, 1.36 + k * 0.16, 0.3), WHITE, Vector3(0, 0, 0.75), 10)
		"donut":
			var dough := Color(0.88, 0.6, 0.3)
			for layer: Array in [[0.0, 0.42, dough], [0.07, 0.4, Color(1.0, 0.5, 0.72)]]:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.7 - float(layer[1])
				ring.outer_radius = 0.7 + 0.02 * float(layer[0] > 0.0)
				ring.rings = 20
				ring.ring_segments = 10
				ring.material = SetPieces.paint(layer[2], 0.25)
				SetPieces.add(p, ring, Vector3(0, 0.7, layer[0]), flat)
			for k in 14:
				var a := k * 2.4
				var r := 0.42 + 0.09 * (k % 3)
				B.call(Vector3(0.16, 0.06, 0.06), Vector3(cos(a) * r, 0.7 + sin(a) * r, 0.27), [WHITE, GOLD, Color(0.3, 0.75, 0.95), Color(0.5, 0.9, 0.4)][k % 4], Vector3(0, 0, k * 1.7))
		"beachball":
			var st := SurfaceTool.new()
			var ball := SphereMesh.new()
			ball.radius = 0.7
			ball.height = 1.4
			ball.radial_segments = 24
			ball.rings = 11
			var at := ball.get_mesh_arrays()
			for wedge in 3:
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var index: PackedInt32Array = at[Mesh.ARRAY_INDEX]
				for i in range(0, index.size(), 3):
					var uv: Vector2 = (at[Mesh.ARRAY_TEX_UV][index[i]] + at[Mesh.ARRAY_TEX_UV][index[i + 1]] + at[Mesh.ARRAY_TEX_UV][index[i + 2]]) / 3.0
					if [0, 1, 0, 2, 0, 1, 0, 2][int(uv.x * 8.0) % 8] == wedge:
						for j in 3:
							st.set_normal(at[Mesh.ARRAY_NORMAL][index[i + j]])
							st.add_vertex(at[Mesh.ARRAY_VERTEX][index[i + j]])
				st.index()
				var part := st.commit()
				part.surface_set_material(0, SetPieces.paint([WHITE, RED, Color(0.1, 0.5, 0.95)][wedge], 0.25))
				SetPieces.add(p, part, Vector3(0, 0.7, 0), Vector3(0.5, 0, 0.35))
			T.call(0.13, 0.13, 0.05, Vector3(0, 0.7, 0) + Basis.from_euler(Vector3(0.5, 0, 0.35)) * Vector3.UP * 0.69, GOLD, Vector3(0.5, 0, 0.35))
		_:
			for i in 3:
				T.call(0.68 - i * 0.06, 0.62 - i * 0.06, 0.5, Vector3(0, 0.25 + i * 0.5, 0), WHITE if i == 1 else ORANGE)
	return p


## Where the dots go on one side of a die, from -1 to 1.
static func _dots(count: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if count % 2:
		out.append(Vector2.ZERO)
	if count > 1:
		out.append_array([Vector2(-1, -1), Vector2(1, 1)])
	if count > 3:
		out.append_array([Vector2(-1, 1), Vector2(1, -1)])
	if count > 5:
		out.append_array([Vector2(-1, 0), Vector2(1, 0)])
	return out
