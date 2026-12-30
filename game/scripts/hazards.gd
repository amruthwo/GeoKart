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
	"ireland": "goldpot", "las_vegas": "dice", "vegas": "dice", "nevada": "ufo", "san_francisco": "crab", "bayarea": "crab", "cascadia": "latte", "mediterranean": "gelato",
	"spain": "tomato", "portugal": "rooster", "barcelona": "oranges", "tuscany": "barrel", "provence": "barrel", "aegean": "amphora", "anatolia": "tea", "alps": "cowbell",
	"netherlands": "clog", "germany": "frank", "bohemia": "stein", "poland": "gnome", "danube": "barrel", "caucasus": "pomegranate", "paris": "croissant", "russia": "doll",
	"ukraine": "egg", "siberia": "snowman", "nordic": "helmet", "britain": "teapot", "scotland": "curling", "southafrica": "penguin", "patagonia": "penguin",
	"desert": "amphora", "savanna": "drum", "southasia": "tiffin", "eastasia": "dumplings", "japan": "sushi", "korea": "jar", "mongolia": "drum", "tropics": "coconuts",
	"hawaii": "pineapple", "polynesia": "coconuts", "latin": "football", "havana": "dominoes", "caribbean": "coconuts", "mexico": "chili", "yucatan": "taco",
	"southwest": "cactus", "mountainwest": "campfire", "america": "donut", "pacificcoast": "beachball", "oceania": "beachball", "santorini": "anchor", "athens": "amphora",
	"baltics": "mushroom", "scandinavia": "helmet", "finland": "bucket", "denmark": "bricks", "iceland": "puffin", "dolomites": "cheese", "london": "teapot",
	"england": "football", "morocco": "tagine", "egypt": "scarab", "maghreb": "lemons", "gulf": "coffeepot", "jerusalem": "pomegranate", "persia": "samovar",
	"silkroad": "apple", "westafrica": "djembe", "eastafrica": "drum", "rajasthan": "spice", "delhi": "tiffin", "mumbai": "mango", "tamil": "coconuts", "pakistan": "mango",
	"himalaya": "singingbowl", "srilanka": "teapot", "beijing": "dumplings", "hongkong": "noodles", "taiwan": "bubbletea", "fuji": "daruma", "hokkaido": "milkcan",
	"thailand": "mango", "vietnam": "noodles", "java": "gong", "bali": "monkey", "malaya": "durian", "outback": "tire", "uluru": "cowskull", "newzealand": "kiwi",
	"volcanoes": "turtle", "alaska": "snowman", "denali": "campfire", "losangeles": "donut", "sonora": "cactus", "newmexico": "chili", "utah": "honeypot",
	"rockies": "campfire", "banff": "puck", "prairie": "corncob", "texas": "boot", "midwest": "pumpkin", "newyork": "pizza", "newengland": "pumpkin", "dixie": "peanut",
	"neworleans": "trumpet", "florida": "oranges", "everglades": "gator", "ontario": "puck", "quebec": "syrup", "centralamerica": "banana", "andes": "potato",
	"colombia": "coffee", "lima": "chili", "buenosaires": "mate", "chile": "grapes", "redrock": "dinoegg", "yosemite": "acorn", "redwoods": "mushroom", "glacier": "trout",
	"smokies": "honeypot", "desertpark": "tumbleweed", "cappadocia": "amphora", "blacksea": "cod", "antalya": "oranges", "blueridge": "moonshine", "bluegrass": "horseshoe",
	"nashville": "guitar", "delta": "grill", "deepsouth": "watermelon", "georgia": "peach", "lowcountry": "turtle", "outerbanks": "buoy", "chesapeake": "bluecrab",
	"virginia": "peanut", "washington": "cherries", "philadelphia": "pretzel", "appalachia": "hardhat", "amish": "milkcan", "upstate": "acorn", "niagara": "barrel",
	"vermont": "syrup", "maine": "lobster", "capecod": "anchor", "chicago": "frank", "detroit": "tire", "indiana": "popsicle", "wisconsin": "milkcan", "northwoods": "puck",
	"upmichigan": "cherries", "iowa": "corncob", "ozarks": "bass", "kansascity": "grill", "kansas": "twister", "dakotas": "bale", "badlands": "cowskull",
	"oklahoma": "oildrum", "hillcountry": "armadillo", "gulfcoast": "rocket", "westtexas": "tumbleweed", "roswell": "ufo", "route66": "milkshake", "sanjuans": "minecart",
	"montana": "trout", "wyoming": "boot", "idaho": "potato", "palouse": "apple", "willamette": "mushroom", "oregoncoast": "anchor", "vancouver": "salmon",
	"centralvalley": "oranges", "napa": "grapes", "bigsur": "otter", "palmsprings": "popsicle", "insidepassage": "salmon", "yukon": "minecart", "miami": "flamingofloat",
	"keys": "pie", "spacecoast": "rocket", "cajun": "gator", "acadia": "puffin", "novascotia": "lobster", "newfoundland": "cod", "alberta": "dinoegg",
	"saskatchewan": "puck", "oaxaca": "skull", "jalisco": "sombrero", "baja": "taco", "guatemala": "coffee", "costarica": "toucan", "jamaica": "mango", "bahamas": "shell",
	"cartagena": "banana", "galapagos": "tortoise", "quito": "banana", "amazon": "piranha", "pantanal": "capybara", "bahia": "djembe", "altiplano": "panpipes",
	"atacama": "cowskull", "mendoza": "grapes", "pampas": "grill", "easterisland": "moai", "chilelakes": "honeypot", "bavaria": "stein", "blackforest": "cuckoo",
	"ruhr": "hardhat", "hanseatic": "anchor", "vienna": "violin", "brittany": "pie", "normandy": "apple", "burgundy": "snail", "bordeaux": "grapes", "alsace": "pretzel",
	"belgium": "fries", "sardinia": "turtle", "sicily": "lemons", "naples": "pizza", "puglia": "tomato", "dalmatia": "anchor", "bulgaria": "honeypot",
	"transylvania": "garlic", "hungary": "chili", "crete": "honeypot", "cyprus": "lemons", "andalusia": "guitar", "basque": "shell", "canaries": "banana",
	"fjords": "troll", "lofoten": "cod", "sweden": "dalahorse", "lapland": "snowman", "faroe": "puffin", "belarus": "potato", "stpetersburg": "samovar",
	"tbilisi": "grapes", "baku": "oildrum", "wales": "rugby", "cornwall": "buoy", "cotswolds": "honeypot", "yorkshire": "wellies", "kent": "apple", "highlands": "nessie",
	"connemara": "shell", "ethiopia": "coffee", "sahel": "djembe", "zanzibar": "spice", "namibia": "cowskull", "zulu": "drum", "madagascar": "tortoise",
	"zambia": "watermelon", "uganda": "banana", "sahara": "scarab", "petra": "coffeepot", "beirut": "pomegranate", "oman": "magiclamp", "shiraz": "pomegranate",
	"kerala": "spice", "goa": "coconuts", "punjab": "mango", "ladakh": "singingbowl", "darjeeling": "teapot", "bhutan": "singingbowl", "sichuan": "panda",
	"xian": "noodles", "guilin": "gong", "harbin": "snowman", "tibet": "singingbowl", "xinjiang": "watermelon", "samarkand": "pomegranate", "kyrgyz": "apple",
	"jeju": "oranges", "kyoto": "daruma", "okinawa": "pineapple", "kyushu": "sushi", "halong": "cod", "cambodia": "mango", "laos": "gong", "myanmar": "gong",
	"borneo": "toucan", "sumatra": "coffee", "singapore": "bubbletea", "queensland": "turtle", "tasmania": "apple", "barossa": "grapes", "melbourne": "latte",
	"southisland": "rugby", "tyrol": "milkcan", "eifel": "tire", "riviera": "lemons", "liguria": "shell", "kansai": "luckycat", "nikko": "daruma",
}

static var _baked := {}


static func kind_for(place: String) -> String:
	while not KINDS.has(place):
		var next: String = Region.PLACES.get(place, {}).get("base", "")
		if next == "" or next == place:
			return "cone"
		place = next
	return KINDS[place]


## False for a name that would turn out as a plain cone.
static func known(kind: String) -> bool:
	var model := make(kind)
	var fine := kind == "cone" or model.name != "Cone"
	model.free()
	return fine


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
		"crab", "bluecrab":
			var shell := Color(0.95, 0.27, 0.12) if kind == "crab" else Color(0.2, 0.5, 0.85)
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
		"lobster":
			for k in 4:
				O.call(Vector3(0.8 - k * 0.13, 0.5 - k * 0.06, 0.5), Vector3(0, 0.36, 0.25 - k * 0.3), RED)
			for k in 3:
				O.call(Vector3(0.34, 0.12, 0.42), Vector3((k - 1) * 0.26, 0.3, -0.92), RED.darkened(0.15))
			for s: float in [-1.0, 1.0]:
				T.call(0.1, 0.1, 0.6, Vector3(s * 0.5, 0.6, 0.45), RED, Vector3(0.5, 0, -s * 0.6), 7)
				O.call(Vector3(0.44, 0.72, 0.3), Vector3(s * 0.68, 1.1, 0.6), RED)
				O.call(Vector3(0.2, 0.44, 0.26), Vector3(s * 0.42, 1.2, 0.62), RED.lightened(0.15))
				O.call(Vector3.ONE * 0.16, Vector3(s * 0.17, 0.66, 0.5), BLACK)
				T.call(0.03, 0.015, 1.0, Vector3(s * 0.2, 0.95, 0.75), RED, Vector3(0.6, 0, -s * 0.25), 5)
		"peach", "apple", "tomato", "pomegranate", "mango":
			var skin: Color = {"peach": Color(1.0, 0.62, 0.36), "apple": RED, "tomato": Color(0.95, 0.22, 0.1), "pomegranate": Color(0.72, 0.08, 0.2), "mango": Color(1.0, 0.68, 0.12)}[kind]
			if kind == "mango":
				O.call(Vector3(1.05, 1.35, 0.95), Vector3(0, 0.66, 0), skin)
				O.call(Vector3(0.8, 0.9, 0.8), Vector3(-0.18, 0.86, 0.1), Color(0.95, 0.36, 0.2))
			else:
				for s: float in [-0.17, 0.17]:
					O.call(Vector3(1.05, 1.15 if kind != "tomato" else 0.95, 1.2), Vector3(s, 0.58, 0), skin)
				if kind == "peach":
					O.call(Vector3(0.6, 0.7, 0.4), Vector3(0.32, 0.72, 0.4), Color(0.98, 0.36, 0.3))
			if kind == "pomegranate":
				for k in 5:
					T.call(0.1, 0.0, 0.32, Vector3(sin(k * TAU / 5) * 0.15, 1.24, cos(k * TAU / 5) * 0.15), skin, Vector3(cos(k * TAU / 5) * 0.4, 0, -sin(k * TAU / 5) * 0.4), 5)
				O.call(Vector3(0.62, 0.62, 0.3), Vector3(0, 0.56, 0.5), WHITE)
				for k in 7:
					O.call(Vector3.ONE * 0.17, Vector3(0, 0.56, 0.63) + (Vector3(sin(k * TAU / 6), cos(k * TAU / 6), 0) * 0.18 if k < 6 else Vector3.ZERO), Color(0.95, 0.1, 0.25))
			else:
				T.call(0.05, 0.04, 0.3, Vector3(0, 1.25, 0), WOOD, Vector3(0, 0, 0.2), 6)
				for k in (5 if kind == "tomato" else 1):
					var a := TAU * k / 5.0
					O.call(Vector3(0.42, 0.08, 0.2), Vector3(cos(a) * 0.24, 1.2, -sin(a) * 0.24), Color(0.25, 0.62, 0.22))
		"guitar", "violin":
			var body := Color(0.85, 0.45, 0.12) if kind == "guitar" else Color(0.55, 0.2, 0.08)
			T.call(0.52, 0.52, 0.26, Vector3(0, 0.5, 0), body, flat, 18)
			T.call(0.38, 0.38, 0.26, Vector3(0, 0.98, 0), body, flat, 18)
			T.call(0.17, 0.17, 0.27, Vector3(0, 0.76, 0.01), BLACK, flat)
			B.call(Vector3(0.13, 0.85, 0.12), Vector3(0, 1.55, 0.05), WOOD.darkened(0.3))
			B.call(Vector3(0.24, 0.26, 0.12), Vector3(0, 2.0, 0.03), body)
			B.call(Vector3(0.34, 0.07, 0.08), Vector3(0, 0.36, 0.17), WOOD.darkened(0.4))
			for x: float in [-0.16, 0.16]:
				for y: float in [1.94, 2.06]:
					O.call(Vector3.ONE * 0.09, Vector3(x, y, 0.03), GOLD)
			if kind == "violin":
				T.call(0.03, 0.03, 1.7, Vector3(0.5, 0.85, 0.12), WHITE, Vector3(0, 0, 0.25), 5)
		"grill":
			T.call(0.32, 0.66, 0.4, Vector3(0, 0.82, 0), BLACK, Vector3.ZERO, 18)
			O.call(Vector3(1.3, 0.8, 1.3), Vector3(0, 1.08, 0), RED)
			T.call(0.67, 0.67, 0.07, Vector3(0, 1.04, 0), Color(0.75, 0.77, 0.82), Vector3.ZERO, 18)
			B.call(Vector3(0.34, 0.08, 0.1), Vector3(0, 1.54, 0), WOOD)
			for k in 3:
				var a := TAU * k / 3.0
				T.call(0.05, 0.05, 0.85, Vector3(sin(a) * 0.42, 0.36, cos(a) * 0.42), Color(0.75, 0.77, 0.82), Vector3(-cos(a) * 0.35, 0, sin(a) * 0.35), 6)
		"pizza":
			B.call(Vector3(1.4, 0.16, 1.4), Vector3(0, 0.08, 0), WHITE)
			B.call(Vector3(1.4, 1.4, 0.12), Vector3(0, 0.82, -0.72), WHITE, Vector3(-0.15, 0, 0))
			B.call(Vector3(0.9, 0.3, 0.05), Vector3(0, 0.95, -0.65), RED, Vector3(-0.15, 0, 0))
			T.call(0.66, 0.66, 0.12, Vector3(0, 0.2, 0), Color(0.85, 0.55, 0.22), Vector3.ZERO, 20)
			T.call(0.56, 0.56, 0.14, Vector3(0, 0.22, 0), Color(1.0, 0.8, 0.3), Vector3.ZERO, 20)
			for k in 6:
				T.call(0.12, 0.12, 0.05, Vector3(sin(k * 2.4) * 0.36, 0.3, cos(k * 2.4) * (0.2 + 0.04 * k)), RED, Vector3.ZERO, 10)
		"frank":
			for s: float in [-0.2, 0.2]:
				O.call(Vector3(1.8, 0.66, 0.55), Vector3(0, 0.36, s * 1.2), Color(0.92, 0.66, 0.32))
			O.call(Vector3(2.0, 0.5, 0.45), Vector3(0, 0.62, 0), Color(0.78, 0.26, 0.14))
			for k in 7:
				O.call(Vector3(0.26, 0.12, 0.14), Vector3(-0.66 + k * 0.22, 0.88, 0.08 * (1.0 if k % 2 else -1.0)), GOLD)
			for s: float in [-1.0, 1.0]:
				B.call(Vector3(0.5, 0.1, 0.2), Vector3(s * 0.4, 0.84, -0.2), Color(0.3, 0.68, 0.25), Vector3(0, s * 0.2, 0))
		"corncob":
			O.call(Vector3(0.72, 1.7, 0.72), Vector3(0, 0.9, 0), GOLD)
			for row in 6:
				for k in 8:
					var a := TAU * (k + 0.5 * (row % 2)) / 8.0
					var y := 0.62 + row * 0.17
					var r := 0.35 * sqrt(maxf(1.0 - pow((y - 0.9) / 0.86, 2.0), 0.0))
					O.call(Vector3.ONE * 0.16, Vector3(sin(a) * r, y, cos(a) * r), Color(1.0, 0.86, 0.36))
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				O.call(Vector3(0.42, 1.05, 0.2), Vector3(sin(a) * 0.36, 0.45, cos(a) * 0.36), Color(0.35, 0.66, 0.24))
		"boot", "wellies":
			for s: float in ([0.0] if kind == "boot" else [-0.34, 0.34]):
				var hide := Color(0.62, 0.32, 0.14) if kind == "boot" else Color(0.16, 0.45, 0.26)
				var w := 1.25 if kind == "boot" else 0.95
				T.call(0.27 * w, 0.36 * w, 1.0, Vector3(s, 0.85, -0.12), hide)
				O.call(Vector3(0.52 * w, 0.46, 1.05), Vector3(s, 0.28, 0.2), hide)
				B.call(Vector3(0.46 * w, 0.1, 0.95), Vector3(s, 0.06, 0.2), BLACK)
				T.call(0.38 * w, 0.38 * w, 0.1, Vector3(s, 1.34, -0.12), GOLD if kind == "boot" else hide.darkened(0.3))
				if kind == "boot":
					B.call(Vector3(0.4, 0.24, 0.3), Vector3(s, 0.12, -0.3), BLACK)
					for k in 5:
						O.call(Vector3.ONE * 0.13, Vector3(sin(k * TAU / 5) * 0.16, 0.95 + cos(k * TAU / 5) * 0.16, 0.3), WHITE)
		"chili":
			for k in 7:
				var r := 0.36 * (1.0 - k / 7.5)
				O.call(Vector3(r * 2.1, 0.44, r * 2.1), Vector3(0.1 * k * k * 0.13, 1.25 - k * 0.19, 0), RED)
			T.call(0.36, 0.2, 0.14, Vector3(0, 1.45, 0), Color(0.25, 0.6, 0.2))
			T.call(0.07, 0.05, 0.4, Vector3(-0.06, 1.66, 0), Color(0.25, 0.6, 0.2), Vector3(0, 0, 0.3), 6)
			for s: float in [-0.13, 0.13]:
				O.call(Vector3(0.18, 0.22, 0.1), Vector3(s, 1.12, 0.32), WHITE)
				O.call(Vector3.ONE * 0.09, Vector3(s, 1.12, 0.38), BLACK)
			T.call(0.6, 0.5, 0.1, Vector3(0.3, 0.05, 0), Color(0.86, 0.45, 0.24))
		"gator":
			var green := Color(0.3, 0.55, 0.22)
			O.call(Vector3(1.0, 0.62, 1.1), Vector3(0, 0.36, -0.35), green)
			B.call(Vector3(0.6, 0.2, 0.85), Vector3(0, 0.26, 0.45), green)
			B.call(Vector3(0.58, 0.14, 0.85), Vector3(0, 0.62, 0.42), green, Vector3(-0.38, 0, 0))
			B.call(Vector3(0.5, 0.05, 0.8), Vector3(0, 0.39, 0.45), Color(0.95, 0.5, 0.5))
			for s: float in [-1.0, 1.0]:
				for k in 4:
					T.call(0.06, 0.0, 0.15, Vector3(s * 0.25, 0.44, 0.2 + k * 0.19), WHITE, Vector3.ZERO, 5)
				O.call(Vector3.ONE * 0.3, Vector3(s * 0.22, 0.86, 0.02), green)
				O.call(Vector3.ONE * 0.2, Vector3(s * 0.22, 0.9, 0.12), WHITE)
				O.call(Vector3.ONE * 0.1, Vector3(s * 0.22, 0.92, 0.21), BLACK)
				O.call(Vector3(0.4, 0.22, 0.36), Vector3(s * 0.52, 0.12, -0.2), green)
			for k in 4:
				T.call(0.12, 0.0, 0.26, Vector3(0, 0.72 - k * 0.06, -0.2 - k * 0.22), green.darkened(0.25), Vector3.ZERO, 4)
		"trumpet":
			T.call(0.6, 0.12, 0.6, Vector3(0, 0.3, 0), GOLD, Vector3.ZERO, 18)
			T.call(0.52, 0.52, 0.03, Vector3(0, 0.02, 0), GOLD.darkened(0.4), Vector3.ZERO, 18)
			T.call(0.09, 0.07, 1.2, Vector3(0, 1.15, 0), GOLD, Vector3.ZERO, 8)
			T.call(0.12, 0.17, 0.14, Vector3(0, 1.8, 0), Color(0.85, 0.87, 0.93))
			for x: float in [0.0, 0.36]:
				T.call(0.06, 0.06, 0.7, Vector3(x, 1.05, 0), GOLD, Vector3.ZERO, 7)
			for y: float in [0.7, 1.4]:
				T.call(0.06, 0.06, 0.4, Vector3(0.18, y, 0), GOLD, Vector3(0, 0, PI / 2), 7)
			for k in 3:
				T.call(0.08, 0.08, 0.5, Vector3(0.18, 0.88 + k * 0.19, 0.08), Color(0.85, 0.87, 0.93), flat, 8)
		"potato":
			var spud := Color(0.78, 0.56, 0.3)
			O.call(Vector3(1.05, 1.45, 0.95), Vector3(0, 0.72, 0), spud)
			O.call(Vector3(0.8, 0.8, 0.8), Vector3(0.16, 0.45, 0.06), spud)
			for at: Vector3 in [Vector3(0.36, 0.95, 0.3), Vector3(-0.4, 0.5, 0.26), Vector3(0.05, 0.3, 0.44), Vector3(-0.2, 1.25, 0.24)]:
				O.call(Vector3(0.14, 0.08, 0.08), at, spud.darkened(0.4))
			for s: float in [-0.17, 0.17]:
				O.call(Vector3(0.24, 0.28, 0.12), Vector3(s, 0.95, 0.44), WHITE)
				O.call(Vector3.ONE * 0.12, Vector3(s, 0.95, 0.5), BLACK)
			for k in 3:
				O.call(Vector3(0.12, 0.34, 0.2), Vector3((k - 1) * 0.13, 1.48, 0), Color(0.35, 0.7, 0.25))
		"salmon", "bass", "trout", "piranha", "cod":
			var c: Color = {"salmon": Color(1.0, 0.45, 0.36), "bass": Color(0.35, 0.56, 0.25), "trout": Color(0.72, 0.6, 0.34), "piranha": Color(0.85, 0.2, 0.14), "cod": Color(0.62, 0.68, 0.72)}[kind]
			var fat := 1.25 if kind == "piranha" else 1.0
			O.call(Vector3(0.5, 1.4, 0.66 * fat), Vector3(0, 0.95, 0), c)
			O.call(Vector3(0.42, 1.1, 0.4 * fat), Vector3(0, 0.95, 0.18), WHITE)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.14, 0.24, 0.62), Vector3(0, 0.2, s * 0.26), c.darkened(0.2))
				O.call(Vector3.ONE * 0.17, Vector3(s * 0.19, 1.34, 0.12), WHITE)
				O.call(Vector3.ONE * 0.09, Vector3(s * 0.25, 1.34, 0.15), BLACK)
				O.call(Vector3(0.08, 0.2, 0.34), Vector3(s * 0.27, 0.9, 0.1), c.darkened(0.2))
				for k in 4:
					O.call(Vector3(0.05, 0.1, 0.1), Vector3(s * 0.235, 1.1 - k * 0.2, -0.12), c.darkened(0.45))
			O.call(Vector3(0.1, 0.5, 0.42), Vector3(0, 1.0, -0.34 * fat), c.darkened(0.2))
			if kind == "piranha":
				for k in 4:
					T.call(0.05, 0.0, 0.14, Vector3((k - 1.5) * 0.09, 1.5, 0.27), WHITE, Vector3.ZERO, 4)
			T.call(0.7, 0.6, 0.12, Vector3(0, 0.06, 0), Color(0.45, 0.75, 0.95), Vector3.ZERO, 16)
		"syrup":
			T.call(0.42, 0.5, 0.75, Vector3(0, 0.38, 0), Color(0.66, 0.28, 0.06))
			T.call(0.5, 0.17, 0.4, Vector3(0, 0.95, 0), Color(0.72, 0.32, 0.08))
			T.call(0.15, 0.17, 0.24, Vector3(0, 1.26, 0), Color(0.72, 0.32, 0.08))
			T.call(0.22, 0.22, 0.16, Vector3(0, 1.45, 0), RED)
			B.call(Vector3(0.62, 0.44, 0.1), Vector3(0, 0.45, 0.46), WHITE)
			for k in 3:
				O.call(Vector3(0.12, 0.3, 0.06), Vector3((k - 1) * 0.12, 0.48, 0.52), RED)
			for k in 3:
				O.call(Vector3(0.12, 0.12, 0.12), Vector3(0.24 + [0.0, 0.1, 0.0][k], 1.3 - k * 0.1, 0), Color(0.72, 0.32, 0.08))
		"puck":
			T.call(0.6, 0.6, 0.3, Vector3(0, 0.16, 0.1), BLACK, Vector3.ZERO, 20)
			T.call(0.61, 0.61, 0.06, Vector3(0, 0.16, 0.1), WHITE, Vector3.ZERO, 20)
			for s: float in [-1.0, 1.0]:
				B.call(Vector3(0.1, 1.7, 0.08), Vector3(s * 0.12, 0.95, -0.2), GOLD, Vector3(0, 0, s * 0.5))
				B.call(Vector3(0.5, 0.18, 0.09), Vector3(-s * 0.46, 0.2, -0.2), BLACK if s > 0 else RED)
		"armadillo":
			var plate := Color(0.7, 0.55, 0.42)
			for k in 5:
				var r: float = [0.72, 0.95, 1.05, 0.95, 0.7][k]
				O.call(Vector3(r, r * 0.95, 0.42), Vector3(0, 0.5, 0.42 - k * 0.24), plate if k % 2 else plate.darkened(0.2))
			O.call(Vector3(0.42, 0.42, 0.7), Vector3(0, 0.42, 0.72), plate.lightened(0.2))
			T.call(0.12, 0.02, 0.6, Vector3(0, 0.25, -0.85), plate, Vector3(-1.3, 0, 0), 7)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.14, 0.36, 0.1), Vector3(s * 0.13, 0.76, 0.6), plate.lightened(0.2))
				O.call(Vector3.ONE * 0.1, Vector3(s * 0.16, 0.5, 0.92), BLACK)
				for z: float in [-0.3, 0.3]:
					O.call(Vector3(0.24, 0.2, 0.3), Vector3(s * 0.36, 0.1, z), plate.darkened(0.3))
		"ufo":
			T.call(0.3, 0.8, 0.22, Vector3(0, 0.62, 0), Color(0.62, 0.66, 0.76), Vector3.ZERO, 20)
			T.call(0.8, 0.4, 0.22, Vector3(0, 0.84, 0), Color(0.75, 0.79, 0.88), Vector3.ZERO, 20)
			O.call(Vector3(0.75, 0.8, 0.75), Vector3(0, 0.98, 0), Color(0.5, 0.95, 0.6))
			for s: float in [-0.12, 0.12]:
				O.call(Vector3(0.14, 0.22, 0.1), Vector3(s, 1.12, 0.33), BLACK)
			for k in 8:
				O.call(Vector3.ONE * 0.17, Vector3(sin(k * TAU / 8) * 0.72, 0.74, cos(k * TAU / 8) * 0.72), GOLD if k % 2 else Color(1.0, 0.3, 0.5))
			for k in 3:
				var a := TAU * k / 3.0
				T.call(0.05, 0.05, 0.6, Vector3(sin(a) * 0.45, 0.3, cos(a) * 0.45), Color(0.62, 0.66, 0.76), Vector3(-cos(a) * 0.3, 0, sin(a) * 0.3), 6)
		"pumpkin":
			for k in 8:
				var a := TAU * k / 8.0
				O.call(Vector3(0.62, 1.05, 0.62), Vector3(sin(a) * 0.38, 0.52, cos(a) * 0.38), ORANGE if k % 2 else Color(1.0, 0.55, 0.14))
			T.call(0.12, 0.08, 0.36, Vector3(0, 1.15, 0), Color(0.35, 0.5, 0.2), Vector3(0, 0, 0.25), 6)
			for s: float in [-0.24, 0.24]:
				T.call(0.17, 0.17, 0.1, Vector3(s, 0.7, 0.64), BLACK, flat, 3)
			B.call(Vector3(0.6, 0.12, 0.1), Vector3(0, 0.36, 0.67), BLACK)
			B.call(Vector3(0.12, 0.1, 0.12), Vector3(0.08, 0.41, 0.68), ORANGE)
		"watermelon":
			O.call(Vector3(1.5, 1.05, 1.05), Vector3(0, 0.52, -0.15), Color(0.22, 0.55, 0.22))
			for k in 5:
				T.call(0.535 * sqrt(1.0 - pow((k - 2) * 0.3, 2.0)), 0.535 * sqrt(1.0 - pow((k - 2) * 0.3, 2.0)), 0.08, Vector3((k - 2) * 0.23, 0.52, -0.15), Color(0.08, 0.3, 0.12), Vector3(0, 0, PI / 2), 14)
			T.call(0.5, 0.5, 0.14, Vector3(0.1, 0.4, 0.55), Color(0.22, 0.55, 0.22), flat, 3)
			T.call(0.42, 0.42, 0.17, Vector3(0.1, 0.4, 0.55), Color(1.0, 0.3, 0.32), flat, 3)
			for at: Vector2 in [Vector2(0.1, 0.55), Vector2(0.0, 0.35), Vector2(0.2, 0.35)]:
				O.call(Vector3(0.06, 0.1, 0.05), Vector3(at.x, at.y, 0.65), BLACK)
		"horseshoe":
			for k in 13:
				var a := PI * 1.45 * (k / 12.0 - 0.5)
				B.call(Vector3(0.28, 0.26, 0.2), Vector3(sin(a) * 0.56, 0.72 - cos(a) * 0.58, 0), GOLD, Vector3(0, 0, a))
				if k % 3 == 1:
					O.call(Vector3(0.09, 0.09, 0.06), Vector3(sin(a) * 0.56, 0.72 - cos(a) * 0.58, 0.11), BLACK)
			B.call(Vector3(1.0, 0.1, 0.6), Vector3(0, 0.05, 0), WOOD)
		"mushroom":
			T.call(0.32, 0.24, 0.7, Vector3(0, 0.35, 0), WHITE)
			O.call(Vector3(1.45, 0.95, 1.45), Vector3(0, 0.86, 0), RED)
			T.call(0.68, 0.7, 0.08, Vector3(0, 0.72, 0), SKIN, Vector3.ZERO, 18)
			for k in 7:
				var a := TAU * k / 6.0
				var out := 0.0 if k == 6 else 0.46
				O.call(Vector3.ONE * 0.24, Vector3(sin(a) * out, 1.3 if k == 6 else 1.18, cos(a) * out), WHITE)
			O.call(Vector3(0.36, 0.3, 0.36), Vector3(0.52, 0.2, 0.36), Color(0.95, 0.6, 0.25))
		"tumbleweed":
			for k in 26:
				var way := Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * sqrt(1.0 - pow(1.0 - (k + 0.5) / 13.0, 2.0)) + Vector3(0, 1.0 - (k + 0.5) / 13.0, 0)
				T.call(0.04, 0.03, 0.95, Vector3(0, 0.66, 0) + way * 0.5, Color(0.72, 0.56, 0.3).darkened(0.1 * (k % 3)), Vector3(k * 1.7, k * 2.3, k * 0.9), 4)
			O.call(Vector3.ONE * 0.8, Vector3(0, 0.66, 0), Color(0.52, 0.38, 0.2))
		"skull":   # made of sugar, with icing flowers
			O.call(Vector3(1.25, 1.15, 1.15), Vector3(0, 0.88, 0), WHITE)
			B.call(Vector3(0.7, 0.42, 0.62), Vector3(0, 0.3, 0.12), WHITE)
			for s: float in [-1.0, 1.0]:
				for k in 6:
					O.call(Vector3.ONE * 0.17, Vector3(s * 0.27 + sin(k * TAU / 6) * 0.17, 0.88 + cos(k * TAU / 6) * 0.17, 0.5), [Color(1.0, 0.3, 0.6), Color(0.2, 0.7, 0.85)][0 if s < 0 else 1])
				O.call(Vector3(0.28, 0.28, 0.2), Vector3(s * 0.27, 0.88, 0.52), BLACK)
			O.call(Vector3(0.12, 0.17, 0.1), Vector3(0, 0.62, 0.57), BLACK)
			for k in 5:
				B.call(Vector3(0.03, 0.22, 0.05), Vector3((k - 2) * 0.12, 0.32, 0.44), BLACK)
				O.call(Vector3.ONE * 0.16, Vector3(sin(k * TAU / 5) * 0.14, 1.26 + cos(k * TAU / 5) * 0.12, 0.38), ORANGE)
			O.call(Vector3.ONE * 0.14, Vector3(0, 1.26, 0.45), GOLD)
		"cowskull":
			O.call(Vector3(0.75, 0.62, 0.5), Vector3(0, 1.0, 0), WHITE)
			T.call(0.2, 0.32, 0.85, Vector3(0, 0.52, 0.06), WHITE)
			for s: float in [-1.0, 1.0]:
				T.call(0.12, 0.09, 0.45, Vector3(s * 0.52, 1.15, 0), Color(0.75, 0.66, 0.52), Vector3(0, 0, -s * 1.3), 8)
				T.call(0.09, 0.01, 0.55, Vector3(s * 0.8, 1.42, 0), Color(0.5, 0.42, 0.34), Vector3(0, 0, -s * 0.3), 8)
				O.call(Vector3(0.2, 0.24, 0.16), Vector3(s * 0.2, 0.95, 0.22), BLACK)
				O.call(Vector3(0.09, 0.17, 0.1), Vector3(s * 0.09, 0.3, 0.27), BLACK)
			O.call(Vector3(1.5, 0.3, 1.1), Vector3(0, 0.06, 0), Color(0.82, 0.6, 0.38))
		"egg", "dinoegg":
			var shell := Color(0.95, 0.92, 0.82) if kind == "egg" else Color(0.72, 0.85, 0.6)
			O.call(Vector3(1.1, 1.45, 1.1), Vector3(0, 0.78, 0), shell)
			if kind == "egg":
				for band: Array in [[0.5, RED], [0.78, Color(0.15, 0.3, 0.7)], [1.06, RED]]:
					var r := 0.555 * sqrt(1.0 - pow((band[0] - 0.78) / 0.73, 2.0))
					T.call(r, r, 0.09, Vector3(0, band[0], 0), band[1], Vector3.ZERO, 18)
					for k in 10:
						O.call(Vector3.ONE * 0.1, Vector3(sin(k * TAU / 10) * r, band[0] + 0.13, cos(k * TAU / 10) * r), GOLD)
				T.call(0.42, 0.5, 0.16, Vector3(0, 0.08, 0), GOLD)
			else:
				for k in 10:
					var y := 0.4 + (k % 4) * 0.24
					var r := 0.53 * sqrt(1.0 - pow((y - 0.78) / 0.73, 2.0))
					O.call(Vector3(0.24, 0.2, 0.24), Vector3(sin(k * 1.9) * r, y, cos(k * 1.9) * r), Color(0.4, 0.62, 0.34))
				for k in 9:
					T.call(0.07, 0.07, 0.8, Vector3(sin(k * TAU / 9) * 0.55, 0.14, cos(k * TAU / 9) * 0.55), WOOD, Vector3(PI / 2, k * TAU / 9 + 1.3, 0), 5)
		"clog":
			for s: float in [-0.36, 0.36]:
				O.call(Vector3(0.62, 0.62, 1.3), Vector3(s, 0.32, 0), GOLD)
				O.call(Vector3(0.44, 0.34, 0.6), Vector3(s, 0.5, -0.24), WOOD.darkened(0.35))
				T.call(0.18, 0.05, 0.42, Vector3(s, 0.52, 0.62), GOLD, Vector3(0.5, 0, 0), 8)
				O.call(Vector3(0.24, 0.1, 0.24), Vector3(s, 0.62, 0.26), RED)
		"stein":
			T.call(0.52, 0.46, 1.05, Vector3(0, 0.52, 0), Color(0.75, 0.78, 0.84))
			for k in 8:
				B.call(Vector3(0.14, 0.7, 0.08), Vector3(sin(k * TAU / 8) * 0.47, 0.5, cos(k * TAU / 8) * 0.47), Color(0.95, 0.62, 0.12), Vector3(0, k * TAU / 8, 0))
			for k in 6:
				O.call(Vector3.ONE * 0.5, Vector3(sin(k * TAU / 6) * 0.26, 1.12, cos(k * TAU / 6) * 0.26), WHITE)
			O.call(Vector3.ONE * 0.55, Vector3(0, 1.26, 0), WHITE)
			for at: Array in [[0.66, 0.85, 0.42, 0.12], [0.66, 0.3, 0.42, 0.12], [0.82, 0.57, 0.12, 0.66]]:
				B.call(Vector3(at[2], at[3], 0.16), Vector3(at[0], at[1], 0), Color(0.75, 0.78, 0.84))
		"pretzel":
			var crust := Color(0.62, 0.3, 0.1)
			for s: float in [-1.0, 1.0]:
				for k in 11:
					var a := TAU * k / 11.0
					O.call(Vector3.ONE * 0.29, Vector3(s * 0.36 + sin(a) * 0.38, 0.88 + cos(a) * 0.4, 0), crust)
				for k in 4:
					O.call(Vector3.ONE * 0.27, Vector3(s * (0.42 - k * 0.12), 0.18 + k * 0.17, 0.06), crust)
			for k in 9:
				O.call(Vector3.ONE * 0.09, Vector3(sin(k * 0.7) * 0.68, 0.88 + cos(k * 1.4) * 0.4, 0.15), WHITE)
		"fries":
			T.call(0.2, 0.55, 0.95, Vector3(0, 0.5, 0), RED, Vector3.ZERO, 16)
			T.call(0.3, 0.42, 0.24, Vector3(0, 0.45, 0), GOLD, Vector3.ZERO, 16)
			for k in 13:
				var a := k * 2.4
				var r := 0.1 * sqrt(k)
				B.call(Vector3(0.15, 0.8, 0.15), Vector3(sin(a) * r, 1.15 + 0.06 * (k % 3), cos(a) * r), Color(1.0, 0.82, 0.36), Vector3(cos(a) * r * 0.8, a, -sin(a) * r * 0.8))
			O.call(Vector3(0.5, 0.26, 0.5), Vector3(0.1, 1.5, 0.05), WHITE)
		"croissant":
			for k in 9:
				var a := (k - 4) * 0.36
				var r := 0.36 - absf(k - 4) * 0.055
				O.call(Vector3.ONE * r * 2.0, Vector3(sin(a) * 0.72, 0.36 + (0.06 if k % 2 else 0.0), cos(a) * 0.62 - 0.3), Color(0.9, 0.58, 0.2) if k % 2 else Color(0.78, 0.42, 0.12))
			T.call(0.95, 0.9, 0.08, Vector3(0, 0.04, 0), WHITE, Vector3.ZERO, 18)
		"snail":
			O.call(Vector3(0.6, 0.36, 1.6), Vector3(0, 0.18, 0.1), Color(0.85, 0.75, 0.5))
			for k in 4:
				T.call(0.6 - k * 0.14, 0.6 - k * 0.14, 0.5 + k * 0.07, Vector3(0, 0.76, -0.16), [Color(0.7, 0.4, 0.18), Color(0.9, 0.66, 0.36)][k % 2], Vector3(0, 0, PI / 2), 18)
			O.call(Vector3(0.42, 0.62, 0.42), Vector3(0, 0.42, 0.78), Color(0.85, 0.75, 0.5))
			for s: float in [-0.14, 0.14]:
				T.call(0.04, 0.03, 0.5, Vector3(s, 0.88, 0.86), Color(0.85, 0.75, 0.5), Vector3(0.2, 0, -s), 5)
				O.call(Vector3.ONE * 0.17, Vector3(s * 1.4, 1.14, 0.92), WHITE)
				O.call(Vector3.ONE * 0.09, Vector3(s * 1.4, 1.14, 1.0), BLACK)
		"rooster":
			O.call(Vector3(0.8, 0.85, 1.05), Vector3(0, 0.72, 0), BLACK)
			T.call(0.3, 0.2, 0.7, Vector3(0, 1.15, 0.36), BLACK, Vector3(0.15, 0, 0))
			O.call(Vector3.ONE * 0.44, Vector3(0, 1.48, 0.42), BLACK)
			for k in 3:
				O.call(Vector3(0.1, 0.28, 0.24), Vector3(0, 1.74 - k * 0.04, 0.55 - k * 0.16), RED)
			O.call(Vector3(0.12, 0.3, 0.16), Vector3(0, 1.24, 0.64), RED)
			T.call(0.09, 0.0, 0.28, Vector3(0, 1.46, 0.72), GOLD, flat, 5)
			for k in 5:
				B.call(Vector3(0.1, 0.8, 0.18), Vector3((k - 2) * 0.13, 1.15, -0.55), [RED, GOLD, Color(0.2, 0.5, 0.9), GOLD, RED][k], Vector3(-0.45, 0, -(k - 2) * 0.2))
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.12, 0.42, 0.42), Vector3(s * 0.38, 0.75, 0), RED)
				O.call(Vector3(0.14, 0.2, 0.2), Vector3(s * 0.41, 0.75, 0), GOLD)
				O.call(Vector3.ONE * 0.1, Vector3(s * 0.19, 1.54, 0.52), WHITE)
			T.call(0.5, 0.2, 0.4, Vector3(0, 0.2, 0), GOLD)
		"samovar":
			T.call(0.44, 0.3, 0.2, Vector3(0, 0.1, 0), GOLD.darkened(0.2))
			T.call(0.28, 0.56, 0.35, Vector3(0, 0.38, 0), GOLD)
			T.call(0.56, 0.5, 0.5, Vector3(0, 0.8, 0), GOLD)
			T.call(0.58, 0.58, 0.08, Vector3(0, 1.06, 0), Color(0.75, 0.4, 0.1))
			T.call(0.5, 0.2, 0.22, Vector3(0, 1.18, 0), GOLD)
			O.call(Vector3(0.44, 0.38, 0.44), Vector3(0, 1.44, 0), WHITE)
			O.call(Vector3(0.2, 0.16, 0.12), Vector3(0, 1.46, 0.18), RED)
			T.call(0.06, 0.05, 0.36, Vector3(0, 0.55, 0.62), GOLD, flat, 7)
			B.call(Vector3(0.24, 0.07, 0.07), Vector3(0, 0.68, 0.7), BLACK)
			for s: float in [-1.0, 1.0]:
				B.call(Vector3(0.24, 0.1, 0.1), Vector3(s * 0.64, 0.92, 0), BLACK)
		"troll":
			O.call(Vector3(1.0, 0.95, 0.85), Vector3(0, 0.55, 0), Color(0.3, 0.42, 0.25))
			O.call(Vector3(0.9, 0.8, 0.8), Vector3(0, 1.12, 0.05), Color(0.72, 0.62, 0.45))
			O.call(Vector3(0.3, 0.34, 0.6), Vector3(0, 1.05, 0.5), Color(0.8, 0.56, 0.42))
			for k in 8:
				T.call(0.14, 0.02, 0.6, Vector3((k - 3.5) * 0.12, 1.58, -0.06), Color(0.95, 0.45, 0.1), Vector3(0.1 * (k % 3 - 1), 0, -(k - 3.5) * 0.16), 5)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.36, 0.24, 0.14), Vector3(s * 0.55, 1.18, 0), Color(0.72, 0.62, 0.45))
				O.call(Vector3.ONE * 0.18, Vector3(s * 0.2, 1.26, 0.38), WHITE)
				O.call(Vector3.ONE * 0.09, Vector3(s * 0.19, 1.26, 0.46), BLACK)
				O.call(Vector3(0.4, 0.24, 0.6), Vector3(s * 0.28, 0.12, 0.2), Color(0.72, 0.62, 0.45))
				O.call(Vector3(0.28, 0.6, 0.3), Vector3(s * 0.55, 0.6, 0.1), Color(0.72, 0.62, 0.45))
		"bucket", "milkcan", "oildrum":
			if kind == "bucket":   # for the sauna, with its ladle and birch twigs
				T.call(0.48, 0.58, 0.8, Vector3(0, 0.4, 0), Color(0.86, 0.66, 0.4))
				for y: float in [0.18, 0.62]:
					T.call(0.52 + y * 0.12, 0.53 + y * 0.12, 0.08, Vector3(0, y, 0), Color(0.75, 0.5, 0.2))
				T.call(0.52, 0.52, 0.04, Vector3(0, 0.79, 0), Color(0.5, 0.8, 0.95))
				T.call(0.05, 0.05, 1.2, Vector3(0.24, 1.2, 0), WOOD, Vector3(0, 0, -0.35), 6)
				for k in 6:
					O.call(Vector3(0.34, 0.4, 0.3), Vector3(-0.3 + sin(k * 2.0) * 0.18, 1.05 + 0.08 * (k % 4), cos(k * 2.0) * 0.18), Color(0.4, 0.7, 0.28))
			elif kind == "milkcan":
				T.call(0.5, 0.5, 0.85, Vector3(0, 0.43, 0), Color(0.8, 0.83, 0.88))
				T.call(0.5, 0.28, 0.32, Vector3(0, 1.0, 0), Color(0.8, 0.83, 0.88))
				T.call(0.28, 0.34, 0.24, Vector3(0, 1.26, 0), Color(0.7, 0.73, 0.8))
				T.call(0.38, 0.38, 0.09, Vector3(0, 1.4, 0), Color(0.62, 0.65, 0.72))
				for y: float in [0.1, 0.78]:
					T.call(0.53, 0.53, 0.07, Vector3(0, y, 0), Color(0.62, 0.65, 0.72))
				for s: float in [-1.0, 1.0]:
					B.call(Vector3(0.1, 0.34, 0.16), Vector3(s * 0.46, 1.12, 0), Color(0.62, 0.65, 0.72))
				O.call(Vector3(0.44, 0.5, 0.1), Vector3(0, 0.44, 0.47), Color(0.15, 0.4, 0.8))
			else:
				T.call(0.52, 0.52, 1.3, Vector3(0, 0.65, 0), RED)
				for y: float in [0.06, 0.45, 0.85, 1.26]:
					T.call(0.56, 0.56, 0.08, Vector3(0, y, 0), RED.darkened(0.3))
				B.call(Vector3(0.5, 0.36, 0.08), Vector3(0, 0.66, 0.5), GOLD)
				O.call(Vector3(0.2, 0.26, 0.08), Vector3(0, 0.65, 0.54), BLACK)
				O.call(Vector3(1.3, 0.05, 0.9), Vector3(0.3, 0.02, 0.4), BLACK)
		"bricks":
			for k in 3:
				var c: Color = [RED, Color(0.1, 0.42, 0.85), GOLD][k]
				var at := Vector3([0.0, 0.14, -0.1][k], 0.22 + k * 0.44, 0)
				B.call(Vector3(1.3 - k * 0.25, 0.42, 0.72), at, c, Vector3(0, [0.0, 0.25, -0.2][k], 0))
				for j in 4:
					T.call(0.12, 0.12, 0.12, at + Vector3((-0.3 + (j % 2) * 0.6) * (1.0 - k * 0.2), 0.26, -0.18 + (j / 2) * 0.36), c)
		"puffin":
			O.call(Vector3(0.85, 1.1, 0.8), Vector3(0, 0.62, 0), BLACK)
			O.call(Vector3(0.66, 0.9, 0.5), Vector3(0, 0.56, 0.2), WHITE)
			O.call(Vector3.ONE * 0.68, Vector3(0, 1.22, 0), BLACK)
			for k in 3:
				T.call(0.2 - k * 0.06, 0.14 - k * 0.06, 0.14, Vector3(0, 1.2, 0.36 + k * 0.13), [Color(0.3, 0.36, 0.5), GOLD, ORANGE][k], flat, 8)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.3, 0.42, 0.42), Vector3(s * 0.2, 1.24, 0.12), WHITE)
				O.call(Vector3.ONE * 0.1, Vector3(s * 0.3, 1.32, 0.27), BLACK)
				O.call(Vector3(0.3, 0.1, 0.4), Vector3(s * 0.2, 0.05, 0.25), ORANGE)
				O.call(Vector3(0.14, 0.7, 0.42), Vector3(s * 0.44, 0.66, 0), BLACK)
		"goldpot":
			O.call(Vector3(1.4, 1.1, 1.4), Vector3(0, 0.56, 0), BLACK)
			T.call(0.55, 0.62, 0.14, Vector3(0, 1.02, 0), BLACK.lightened(0.15), Vector3.ZERO, 18)
			for k in 14:
				var r := 0.42 if k < 9 else 0.18
				T.call(0.16, 0.16, 0.06, Vector3(sin(k * 0.7 * (1.0 if k < 9 else 1.8)) * r, 1.12 + (0.0 if k < 9 else 0.12), cos(k * 0.7 * (1.0 if k < 9 else 1.8)) * r), GOLD, Vector3(0.5 * sin(k), 0, 0.5 * cos(k)), 10)
			for k in 4:
				var a := TAU * k / 4.0 + PI / 4
				O.call(Vector3(0.3, 0.3, 0.1), Vector3(cos(a) * 0.15, 0.6 + sin(a) * 0.15, 0.68), Color(0.25, 0.75, 0.3))
		"magiclamp", "coffeepot":
			if kind == "magiclamp":
				T.call(0.42, 0.18, 0.2, Vector3(0, 0.1, 0), GOLD)
				O.call(Vector3(1.25, 0.7, 0.8), Vector3(0, 0.52, 0), GOLD)
				T.call(0.16, 0.09, 0.7, Vector3(0.72, 0.72, 0), GOLD, Vector3(0, 0, -0.95), 8)
				O.call(Vector3(0.6, 0.3, 0.6), Vector3(0, 0.86, 0), GOLD.darkened(0.15))
				O.call(Vector3.ONE * 0.17, Vector3(0, 1.06, 0), RED)
				for k in 8:
					O.call(Vector3.ONE * 0.13, Vector3(-0.72 + sin(k * TAU / 8) * 0.2, 0.6 + cos(k * TAU / 8) * 0.24, 0), GOLD)
				for k in 3:
					O.call(Vector3.ONE * (0.2 + k * 0.09), Vector3(0.98 - k * 0.08, 1.08 + k * 0.22, 0), Color(0.6, 0.5, 1.0))
			else:
				T.call(0.5, 0.42, 0.4, Vector3(0, 0.2, 0), GOLD)
				T.call(0.42, 0.22, 0.45, Vector3(0, 0.62, 0), GOLD)
				T.call(0.22, 0.34, 0.24, Vector3(0, 0.96, 0), GOLD)
				T.call(0.34, 0.03, 0.5, Vector3(0, 1.32, 0), GOLD.darkened(0.15))
				O.call(Vector3.ONE * 0.14, Vector3(0, 1.58, 0), GOLD)
				B.call(Vector3(0.62, 0.12, 0.2), Vector3(0.46, 1.02, 0), GOLD, Vector3(0, 0, -0.35))
				for at: Array in [[-0.42, 1.0, 0.4, 0.1], [-0.6, 0.72, 0.1, 0.6], [-0.5, 0.45, 0.3, 0.1]]:
					B.call(Vector3(at[2], at[3], 0.12), Vector3(at[0], at[1], 0), GOLD)
				T.call(0.44, 0.44, 0.07, Vector3(0, 0.42, 0), RED)
		"tagine":
			T.call(0.5, 0.72, 0.3, Vector3(0, 0.15, 0), Color(0.86, 0.42, 0.2), Vector3.ZERO, 18)
			T.call(0.66, 0.12, 1.0, Vector3(0, 0.78, 0), Color(0.86, 0.42, 0.2), Vector3.ZERO, 18)
			O.call(Vector3(0.32, 0.26, 0.32), Vector3(0, 1.36, 0), Color(0.15, 0.42, 0.75))
			for band: Array in [[0.4, 0.61], [0.85, 0.34]]:
				T.call(band[1] + 0.02, band[1] - 0.03, 0.1, Vector3(0, band[0], 0), Color(0.15, 0.42, 0.75), Vector3.ZERO, 18)
			for k in 10:
				O.call(Vector3.ONE * 0.12, Vector3(sin(k * TAU / 10) * 0.48, 0.62, cos(k * TAU / 10) * 0.48), WHITE)
		"scarab":
			var blue := Color(0.05, 0.42, 0.66)
			O.call(Vector3(1.15, 0.85, 1.35), Vector3(0, 0.42, -0.1), blue)
			B.call(Vector3(0.06, 0.1, 1.05), Vector3(0, 0.83, -0.15), GOLD)
			O.call(Vector3(0.9, 0.62, 0.5), Vector3(0, 0.42, 0.55), Color(0.1, 0.62, 0.66))
			O.call(Vector3(0.52, 0.42, 0.4), Vector3(0, 0.34, 0.84), GOLD)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.12, Vector3(s * 0.16, 0.48, 0.97), BLACK)
				for k in 3:
					T.call(0.06, 0.04, 0.62, Vector3(s * 0.62, 0.22, 0.4 - k * 0.42), GOLD, Vector3(0, 0, s * 0.9), 6)
			T.call(0.32, 0.32, 0.1, Vector3(0, 1.05, 0.5), RED, flat, 16)
		"djembe":
			T.call(0.36, 0.22, 0.55, Vector3(0, 0.27, 0), Color(0.5, 0.26, 0.12))
			T.call(0.22, 0.58, 0.6, Vector3(0, 0.82, 0), Color(0.62, 0.32, 0.14))
			T.call(0.6, 0.6, 0.12, Vector3(0, 1.16, 0), Color(0.95, 0.88, 0.7), Vector3.ZERO, 18)
			for k in 12:
				var a := TAU * k / 12.0
				B.call(Vector3(0.04, 0.62, 0.04), Vector3(sin(a) * 0.43, 0.85, cos(a) * 0.43), WHITE, Vector3(cos(a) * 0.55, 0, -sin(a) * 0.55 + (0.2 if k % 2 else -0.2)))
			for k in 6:
				B.call(Vector3(0.14, 0.24, 0.08), Vector3(sin(k * TAU / 6) * 0.31, 0.25, cos(k * TAU / 6) * 0.31), [GOLD, RED, Color(0.2, 0.6, 0.3)][k % 3], Vector3(0, k * TAU / 6, 0))
		"tortoise", "turtle":
			var land := kind == "tortoise"
			var skin := Color(0.55, 0.52, 0.36) if land else Color(0.35, 0.68, 0.5)
			O.call(Vector3(1.3, 1.2 if land else 0.75, 1.4), Vector3(0, 0.5 if land else 0.36, -0.1), Color(0.42, 0.33, 0.2) if land else Color(0.2, 0.46, 0.3))
			for k in 7:
				var out := 0.0 if k == 6 else 0.4
				O.call(Vector3(0.4, 0.2, 0.4), Vector3(sin(k * TAU / 6) * out, (0.98 if land else 0.6) + (0.1 if k == 6 else 0.0), -0.1 + cos(k * TAU / 6) * out), Color(0.66, 0.54, 0.3) if land else Color(0.55, 0.72, 0.36))
			T.call(0.14, 0.12, 0.5, Vector3(0, 0.62 if land else 0.4, 0.72), skin, Vector3(0.6, 0, 0), 8)
			O.call(Vector3(0.4, 0.38, 0.46), Vector3(0, 0.85 if land else 0.52, 0.94), skin)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.11, Vector3(s * 0.16, 0.92 if land else 0.6, 1.08), BLACK)
				for z: float in [-0.55, 0.42]:
					O.call(Vector3(0.36, 0.5, 0.36) if land else Vector3(0.7, 0.12, 0.36), Vector3(s * (0.46 if land else 0.68), 0.2, z), skin)
		"spice":
			for k in 4:
				var at := Vector3(-0.42 + (k % 2) * 0.84, 0, -0.4 + (k / 2) * 0.8)
				T.call(0.26, 0.42, 0.34, at + Vector3(0, 0.17, 0), Color(0.75, 0.52, 0.28))
				T.call(0.38, 0.02, 0.6, at + Vector3(0, 0.62, 0), [Color(1.0, 0.72, 0.05), RED, Color(0.62, 0.3, 0.1), Color(0.55, 0.7, 0.2)][k])
		"singingbowl":
			T.call(0.75, 0.62, 0.22, Vector3(0, 0.12, 0), RED, Vector3.ZERO, 18)
			T.call(0.3, 0.6, 0.4, Vector3(0, 0.42, 0), GOLD.darkened(0.1), Vector3.ZERO, 18)
			T.call(0.6, 0.64, 0.3, Vector3(0, 0.76, 0), GOLD, Vector3.ZERO, 18)
			T.call(0.57, 0.57, 0.02, Vector3(0, 0.92, 0), Color(0.45, 0.28, 0.08), Vector3.ZERO, 18)
			T.call(0.08, 0.1, 1.0, Vector3(0.22, 1.15, 0), WOOD, Vector3(0, 0, -0.6), 8)
		"bubbletea", "latte", "milkshake":
			var drink: Color = {"bubbletea": Color(0.85, 0.62, 0.42), "latte": WHITE, "milkshake": Color(1.0, 0.62, 0.74)}[kind]
			T.call(0.34, 0.5, 1.1, Vector3(0, 0.55, 0), drink)
			if kind == "bubbletea":
				for k in 14:
					O.call(Vector3.ONE * 0.17, Vector3(sin(k * 2.4) * 0.34, 0.12 + 0.13 * (k % 3), cos(k * 2.4) * 0.34), BLACK)
				T.call(0.54, 0.54, 0.08, Vector3(0, 1.12, 0), Color(1.0, 0.5, 0.65))
				T.call(0.07, 0.07, 0.75, Vector3(0.1, 1.4, 0), Color(0.3, 0.75, 0.9), Vector3(0, 0, -0.2), 8)
			elif kind == "latte":
				T.call(0.42, 0.48, 0.42, Vector3(0, 0.6, 0), Color(0.62, 0.4, 0.24))
				T.call(0.54, 0.54, 0.12, Vector3(0, 1.14, 0), Color(0.2, 0.42, 0.34))
				T.call(0.46, 0.44, 0.12, Vector3(0, 1.24, 0), Color(0.2, 0.42, 0.34))
				O.call(Vector3(0.3, 0.3, 0.08), Vector3(0, 0.62, 0.46), WHITE)
			else:
				T.call(0.55, 0.3, 0.1, Vector3(0, 0.05, 0), Color(0.8, 0.9, 0.95))
				for k in 3:
					O.call(Vector3(0.9, 0.42, 0.9) * (1.0 - k * 0.27), Vector3(0, 1.18 + k * 0.2, 0), WHITE)
				O.call(Vector3.ONE * 0.22, Vector3(0, 1.74, 0), RED)
				T.call(0.06, 0.06, 0.8, Vector3(0.26, 1.5, 0), RED, Vector3(0, 0, -0.3), 7)
		"noodles":
			T.call(0.36, 0.76, 0.62, Vector3(0, 0.32, 0), Color(0.15, 0.3, 0.65), Vector3.ZERO, 18)
			T.call(0.75, 0.77, 0.1, Vector3(0, 0.6, 0), WHITE, Vector3.ZERO, 18)
			T.call(0.68, 0.68, 0.04, Vector3(0, 0.65, 0), Color(0.85, 0.5, 0.2), Vector3.ZERO, 18)
			for k in 9:
				O.call(Vector3(0.5, 0.17, 0.17), Vector3(sin(k * 2.0) * 0.26, 0.7, cos(k * 2.0) * 0.26), Color(1.0, 0.88, 0.5))
			O.call(Vector3(0.36, 0.2, 0.36), Vector3(0.28, 0.76, 0.22), WHITE)
			O.call(Vector3(0.18, 0.2, 0.18), Vector3(0.28, 0.79, 0.24), ORANGE)
			for z: float in [-0.18, -0.02]:
				T.call(0.03, 0.045, 1.5, Vector3(-0.2, 1.1, z), RED, Vector3(0, 0, 0.75), 6)
		"sushi":
			B.call(Vector3(1.5, 0.12, 1.0), Vector3(0, 0.18, 0), WOOD)
			for x: float in [-0.5, 0.5]:
				B.call(Vector3(0.12, 0.16, 0.9), Vector3(x, 0.07, 0), WOOD.darkened(0.3))
			O.call(Vector3(0.62, 0.5, 0.95), Vector3(-0.38, 0.45, 0), WHITE)
			O.call(Vector3(0.66, 0.34, 1.05), Vector3(-0.38, 0.68, 0), Color(1.0, 0.5, 0.3))
			B.call(Vector3(0.68, 0.36, 0.2), Vector3(-0.38, 0.6, 0), BLACK)
			T.call(0.34, 0.34, 0.52, Vector3(0.38, 0.5, 0.05), BLACK)
			T.call(0.29, 0.29, 0.55, Vector3(0.38, 0.5, 0.05), WHITE)
			T.call(0.12, 0.12, 0.59, Vector3(0.38, 0.5, 0.05), Color(1.0, 0.45, 0.3))
		"luckycat":
			O.call(Vector3(1.0, 1.0, 0.85), Vector3(0, 0.5, 0), WHITE)
			O.call(Vector3(0.95, 0.8, 0.8), Vector3(0, 1.15, 0.04), WHITE)
			T.call(0.36, 0.36, 0.09, Vector3(0, 0.84, 0.05), RED)
			O.call(Vector3(0.36, 0.5, 0.12), Vector3(0, 0.48, 0.42), GOLD)
			for s: float in [-1.0, 1.0]:
				T.call(0.18, 0.0, 0.32, Vector3(s * 0.3, 1.56, 0), WHITE, Vector3.ZERO, 5)
				T.call(0.1, 0.0, 0.2, Vector3(s * 0.3, 1.54, 0.09), Color(1.0, 0.5, 0.55), Vector3.ZERO, 5)
				O.call(Vector3(0.12, 0.17, 0.08), Vector3(s * 0.2, 1.22, 0.42), BLACK)
				O.call(Vector3(0.32, 0.24, 0.42), Vector3(s * 0.28, 0.1, 0.36), WHITE)
			O.call(Vector3(0.1, 0.07, 0.07), Vector3(0, 1.1, 0.46), Color(1.0, 0.4, 0.45))
			T.call(0.14, 0.13, 0.7, Vector3(0.58, 1.1, 0.12), WHITE, Vector3.ZERO, 8)
			O.call(Vector3.ONE * 0.34, Vector3(0.58, 1.48, 0.14), WHITE)
		"durian":
			O.call(Vector3(1.05, 1.2, 1.05), Vector3(0, 0.62, 0), Color(0.55, 0.62, 0.2))
			for k in 40:
				var y := 1.0 - (k + 0.5) / 20.0
				var way := Vector3(sin(k * 2.4) * sqrt(1.0 - y * y), y, cos(k * 2.4) * sqrt(1.0 - y * y))
				T.call(0.11, 0.0, 0.22, Vector3(0, 0.62, 0) + way * Vector3(0.58, 0.66, 0.58), Color(0.7, 0.75, 0.28), Basis(Quaternion(Vector3.UP, way)).get_euler(), 4)
			T.call(0.08, 0.08, 0.35, Vector3(0, 1.36, 0), WOOD, Vector3.ZERO, 6)
		"gong":
			for s: float in [-1.0, 1.0]:
				B.call(Vector3(0.14, 1.6, 0.14), Vector3(s * 0.75, 0.8, 0), RED)
				B.call(Vector3(0.24, 0.12, 0.7), Vector3(s * 0.75, 0.06, 0), RED)
			B.call(Vector3(1.8, 0.16, 0.16), Vector3(0, 1.62, 0), RED)
			T.call(0.58, 0.58, 0.14, Vector3(0, 0.86, 0), GOLD, flat, 20)
			T.call(0.44, 0.44, 0.17, Vector3(0, 0.86, 0), GOLD.darkened(0.25), flat, 20)
			O.call(Vector3(0.32, 0.32, 0.28), Vector3(0, 0.86, 0.04), GOLD)
		"monkey":
			var fur := Color(0.56, 0.44, 0.34)
			O.call(Vector3(0.8, 0.95, 0.75), Vector3(0, 0.5, 0), fur)
			O.call(Vector3(0.52, 0.6, 0.3), Vector3(0, 0.48, 0.28), SKIN)
			O.call(Vector3(0.8, 0.72, 0.7), Vector3(0, 1.18, 0), fur)
			O.call(Vector3(0.58, 0.5, 0.36), Vector3(0, 1.12, 0.24), SKIN)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.28, 0.32, 0.14), Vector3(s * 0.44, 1.2, 0), SKIN)
				O.call(Vector3.ONE * 0.11, Vector3(s * 0.13, 1.2, 0.41), BLACK)
				O.call(Vector3(0.26, 0.24, 0.5), Vector3(s * 0.32, 0.12, 0.28), fur)
				T.call(0.09, 0.09, 0.6, Vector3(s * 0.36, 0.72, 0.28), fur, Vector3(0.9, 0, s * 0.4), 7)
			for k in 5:
				O.call(Vector3.ONE * 0.2, Vector3(-0.24 + k * 0.12, 0.8 + absf(k - 2) * 0.06, 0.58), GOLD)
			for k in 6:
				O.call(Vector3.ONE * 0.15, Vector3(sin(k * 0.6) * 0.3, 0.2 + k * 0.17, -0.4 - cos(k * 0.6) * 0.16), fur)
		"sombrero":
			T.call(0.9, 0.95, 0.1, Vector3(0, 0.2, 0), GOLD, Vector3.ZERO, 20)
			T.call(0.95, 0.8, 0.16, Vector3(0, 0.3, 0), RED, Vector3.ZERO, 20)
			T.call(0.76, 0.76, 0.05, Vector3(0, 0.37, 0), GOLD, Vector3.ZERO, 20)
			T.call(0.44, 0.22, 0.8, Vector3(0, 0.7, 0), GOLD)
			T.call(0.47, 0.41, 0.17, Vector3(0, 0.44, 0), Color(0.15, 0.6, 0.4))
			O.call(Vector3(0.46, 0.3, 0.46), Vector3(0, 1.1, 0), GOLD)
			for k in 10:
				O.call(Vector3.ONE * 0.16, Vector3(sin(k * TAU / 10) * 0.9, 0.22, cos(k * TAU / 10) * 0.9), WHITE)
		"coffee":
			O.call(Vector3(1.15, 1.15, 0.95), Vector3(0, 0.55, 0), Color(0.8, 0.64, 0.4))
			T.call(0.36, 0.46, 0.3, Vector3(0, 1.08, 0), Color(0.86, 0.7, 0.46))
			for k in 9:
				O.call(Vector3(0.3, 0.2, 0.22), Vector3(sin(k * 2.4) * 0.09 * sqrt(k) * 1.3, 1.26 + 0.05 * (9 - k) * 0.4, cos(k * 2.4) * 0.09 * sqrt(k) * 1.3), Color(0.36, 0.18, 0.08))
			O.call(Vector3(0.42, 0.55, 0.1), Vector3(0, 0.6, 0.46), Color(0.36, 0.18, 0.08))
			B.call(Vector3(0.05, 0.42, 0.06), Vector3(0, 0.6, 0.51), Color(0.8, 0.64, 0.4), Vector3(0, 0, 0.25))
		"toucan":
			T.call(0.14, 0.14, 1.3, Vector3(0, 0.3, 0), WOOD, Vector3(0, 0, PI / 2), 8)
			for x: float in [-0.5, 0.5]:
				T.call(0.08, 0.08, 0.3, Vector3(x, 0.15, 0), WOOD, Vector3.ZERO, 6)
			O.call(Vector3(0.7, 0.95, 0.75), Vector3(0, 0.82, -0.05), BLACK)
			O.call(Vector3(0.6, 0.62, 0.6), Vector3(0, 1.34, 0.05), BLACK)
			O.call(Vector3(0.46, 0.55, 0.36), Vector3(0, 1.08, 0.22), GOLD)
			for k in 5:
				O.call(Vector3(0.24, 0.34 - k * 0.03, 0.26), Vector3(0, 1.38 - k * k * 0.018, 0.34 + k * 0.16), ORANGE if k < 4 else BLACK)
			B.call(Vector3(0.36, 0.08, 0.7), Vector3(0, 0.42, -0.4), BLACK, Vector3(-0.5, 0, 0))
			for s: float in [-0.23, 0.23]:
				O.call(Vector3(0.14, 0.22, 0.22), Vector3(s, 1.44, 0.18), Color(0.3, 0.75, 0.95))
				O.call(Vector3(0.1, 0.1, 0.1), Vector3(s * 1.2, 1.44, 0.2), BLACK)
		"capybara":
			var fur := Color(0.62, 0.42, 0.24)
			O.call(Vector3(0.95, 0.9, 1.4), Vector3(0, 0.55, -0.15), fur)
			O.call(Vector3(0.62, 0.62, 0.75), Vector3(0, 0.95, 0.55), fur)
			B.call(Vector3(0.42, 0.36, 0.34), Vector3(0, 0.88, 0.82), fur.darkened(0.12))
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.17, 0.17, 0.1), Vector3(s * 0.24, 1.26, 0.36), fur.darkened(0.3))
				B.call(Vector3(0.05, 0.05, 0.15), Vector3(s * 0.29, 1.03, 0.7), BLACK)
				for z: float in [-0.55, 0.25]:
					T.call(0.13, 0.15, 0.36, Vector3(s * 0.28, 0.16, z), fur.darkened(0.25), Vector3.ZERO, 7)
			O.call(Vector3.ONE * 0.34, Vector3(0, 1.4, 0.5), ORANGE)
		"mate":
			T.call(0.5, 0.42, 0.1, Vector3(0, 0.05, 0), Color(0.75, 0.78, 0.84))
			O.call(Vector3(1.1, 1.0, 1.1), Vector3(0, 0.56, 0), Color(0.5, 0.26, 0.12))
			T.call(0.36, 0.46, 0.3, Vector3(0, 1.05, 0), Color(0.5, 0.26, 0.12))
			T.call(0.48, 0.48, 0.12, Vector3(0, 1.2, 0), Color(0.8, 0.83, 0.9))
			O.call(Vector3(0.8, 0.3, 0.8), Vector3(0, 1.22, 0), Color(0.4, 0.62, 0.2))
			T.call(0.05, 0.05, 0.9, Vector3(0.24, 1.5, 0), Color(0.8, 0.83, 0.9), Vector3(0, 0, -0.45), 7)
		"moai":
			var stone := Color(0.52, 0.5, 0.47)
			B.call(Vector3(0.85, 0.6, 0.65), Vector3(0, 0.3, 0), stone)
			B.call(Vector3(0.7, 1.0, 0.62), Vector3(0, 1.05, 0), stone)
			B.call(Vector3(0.74, 0.17, 0.24), Vector3(0, 1.32, 0.3), stone.darkened(0.12))
			B.call(Vector3(0.2, 0.46, 0.26), Vector3(0, 1.08, 0.38), stone.lightened(0.08))
			B.call(Vector3(0.38, 0.08, 0.12), Vector3(0, 0.74, 0.33), stone.darkened(0.35))
			T.call(0.4, 0.36, 0.3, Vector3(0, 1.68, 0), Color(0.66, 0.26, 0.18))
			for s: float in [-1.0, 1.0]:
				B.call(Vector3(0.1, 0.6, 0.24), Vector3(s * 0.4, 1.05, 0), stone.darkened(0.12))
				B.call(Vector3(0.18, 0.1, 0.06), Vector3(s * 0.2, 1.2, 0.32), BLACK)
		"kiwi":
			var fuzz := Color(0.5, 0.34, 0.2)
			O.call(Vector3(1.0, 0.95, 1.2), Vector3(0, 0.75, -0.12), fuzz)
			O.call(Vector3(0.5, 0.5, 0.52), Vector3(0, 1.2, 0.46), fuzz)
			T.call(0.07, 0.03, 0.8, Vector3(0, 0.95, 0.9), Color(0.95, 0.82, 0.6), Vector3(2.1, 0, 0), 7)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.11, Vector3(s * 0.2, 1.28, 0.62), BLACK)
				T.call(0.07, 0.07, 0.5, Vector3(s * 0.22, 0.24, 0), Color(0.85, 0.65, 0.4), Vector3.ZERO, 6)
				for k in 3:
					O.call(Vector3(0.1, 0.09, 0.4), Vector3(s * 0.22 + (k - 1) * 0.11, 0.05, 0.16), Color(0.85, 0.65, 0.4))
		"rugby":
			O.call(Vector3(0.95, 1.5, 0.95), Vector3(0, 0.82, 0), WHITE)
			for y: float in [0.36, 1.28]:
				T.call(0.38, 0.38, 0.12, Vector3(0, y, 0), Color(0.1, 0.4, 0.3), Vector3.ZERO, 16)
			B.call(Vector3(0.08, 0.6, 0.06), Vector3(0, 0.82, 0.46), Color(0.1, 0.4, 0.3))
			for k in 4:
				B.call(Vector3(0.24, 0.05, 0.05), Vector3(0, 0.6 + k * 0.15, 0.49), Color(0.1, 0.4, 0.3))
			T.call(0.5, 0.3, 0.18, Vector3(0, 0.09, 0), ORANGE)
		"panda":
			O.call(Vector3(1.15, 1.05, 1.0), Vector3(0, 0.52, 0), WHITE)
			O.call(Vector3(0.95, 0.82, 0.85), Vector3(0, 1.2, 0.05), WHITE)
			T.call(0.46, 0.44, 0.26, Vector3(0, 0.84, 0), BLACK)
			O.call(Vector3(0.14, 0.1, 0.1), Vector3(0, 1.1, 0.48), BLACK)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.32, 0.32, 0.17), Vector3(s * 0.38, 1.56, 0), BLACK)
				O.call(Vector3(0.24, 0.3, 0.12), Vector3(s * 0.2, 1.23, 0.42), BLACK)
				O.call(Vector3.ONE * 0.09, Vector3(s * 0.18, 1.26, 0.48), WHITE)
				O.call(Vector3(0.36, 0.36, 0.6), Vector3(s * 0.4, 0.18, 0.36), BLACK)
				O.call(Vector3(0.28, 0.55, 0.36), Vector3(s * 0.5, 0.74, 0.24), BLACK)
			T.call(0.06, 0.06, 1.1, Vector3(0.36, 0.85, 0.52), Color(0.45, 0.72, 0.25), Vector3(0, 0, 0.5), 6)
		"grapes":
			for row in 4:
				var many: int = [7, 6, 3, 1][row]
				for k in many:
					var a := TAU * k / many + row * 0.4
					O.call(Vector3.ONE * 0.44, Vector3(sin(a) * [0.42, 0.34, 0.2, 0.0][row], 1.05 - row * 0.28, cos(a) * [0.42, 0.34, 0.2, 0.0][row]), Color(0.45, 0.16, 0.55).lightened(0.08 * (k % 3)))
			O.call(Vector3(0.6, 0.5, 0.6), Vector3(0, 1.12, 0), Color(0.45, 0.16, 0.55))
			T.call(0.06, 0.05, 0.4, Vector3(0, 1.5, 0), WOOD, Vector3(0, 0, 0.3), 6)
			for s: float in [-0.28, 0.28]:
				O.call(Vector3(0.6, 0.12, 0.5), Vector3(s, 1.42, 0.1), Color(0.35, 0.65, 0.25))
		"moonshine":
			T.call(0.5, 0.56, 0.7, Vector3(0, 0.35, 0), Color(0.8, 0.66, 0.46))
			T.call(0.56, 0.2, 0.42, Vector3(0, 0.9, 0), Color(0.55, 0.32, 0.16))
			T.call(0.15, 0.18, 0.24, Vector3(0, 1.2, 0), Color(0.55, 0.32, 0.16))
			T.call(0.12, 0.14, 0.18, Vector3(0, 1.4, 0), Color(0.9, 0.75, 0.5))
			for k in 6:
				O.call(Vector3.ONE * 0.13, Vector3(0.28 + sin(k * TAU / 6) * 0.15, 1.12 + cos(k * TAU / 6) * 0.15, 0), Color(0.55, 0.32, 0.16))
			for k in 3:
				for lean: float in [-0.6, 0.6]:
					B.call(Vector3(0.06, 0.3, 0.05), Vector3((k - 1) * 0.27, 0.42, 0.55 - absf(k - 1) * 0.07), BLACK, Vector3(0, (k - 1) * 0.45, lean))
		"acorn":
			O.call(Vector3(0.95, 1.3, 0.95), Vector3(0, 0.66, 0), Color(0.78, 0.5, 0.2))
			T.call(0.05, 0.0, 0.2, Vector3(0, 0.06, 0), Color(0.5, 0.3, 0.12), Vector3(PI, 0, 0), 6)
			O.call(Vector3(1.2, 0.75, 1.2), Vector3(0, 1.0, 0), Color(0.45, 0.28, 0.14))
			for k in 10:
				O.call(Vector3.ONE * 0.24, Vector3(sin(k * TAU / 10) * 0.5, 1.02, cos(k * TAU / 10) * 0.5), Color(0.55, 0.36, 0.18))
			T.call(0.08, 0.06, 0.34, Vector3(0, 1.48, 0), Color(0.45, 0.28, 0.14), Vector3(0, 0, 0.3), 6)
		"honeypot":
			T.call(0.42, 0.62, 0.45, Vector3(0, 0.23, 0), Color(0.86, 0.5, 0.2))
			T.call(0.62, 0.44, 0.45, Vector3(0, 0.67, 0), Color(0.86, 0.5, 0.2))
			T.call(0.54, 0.54, 0.12, Vector3(0, 0.92, 0), Color(0.72, 0.38, 0.14))
			O.call(Vector3(0.92, 0.22, 0.92), Vector3(0, 0.97, 0), GOLD)
			for k in 4:
				O.call(Vector3(0.24, 0.5, 0.14), Vector3(-0.3 + k * 0.2, 0.75 - 0.1 * (k % 2), 0.5), GOLD)
			T.call(0.05, 0.05, 0.75, Vector3(0.16, 1.4, 0), WOOD, Vector3(0, 0, -0.3), 6)
			O.call(Vector3(0.24, 0.17, 0.17), Vector3(-0.35, 1.38, 0.2), GOLD)
			O.call(Vector3(0.08, 0.18, 0.18), Vector3(-0.35, 1.38, 0.2), BLACK)
			O.call(Vector3(0.14, 0.2, 0.05), Vector3(-0.33, 1.52, 0.2), WHITE)
		"snowman":
			for ball: Array in [[1.1, 0.5], [0.8, 1.15], [0.55, 1.65]]:
				O.call(Vector3.ONE * ball[0], Vector3(0, ball[1], 0), WHITE)
			T.call(0.08, 0.0, 0.42, Vector3(0, 1.66, 0.44), ORANGE, flat, 7)
			T.call(0.3, 0.3, 0.13, Vector3(0, 1.4, 0), RED)
			B.call(Vector3(0.16, 0.45, 0.08), Vector3(0.2, 1.2, 0.38), RED)
			T.call(0.36, 0.36, 0.05, Vector3(0, 1.86, 0), BLACK)
			T.call(0.23, 0.23, 0.3, Vector3(0, 2.0, 0), BLACK)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.09, Vector3(s * 0.11, 1.75, 0.24), BLACK)
				T.call(0.04, 0.02, 0.6, Vector3(s * 0.58, 1.3, 0), WOOD, Vector3(0, 0, -s * 0.9), 5)
			for y: float in [1.0, 1.2]:
				O.call(Vector3.ONE * 0.1, Vector3(0, y, 0.38), BLACK)
		"cowbell":
			T.call(0.6, 0.38, 0.9, Vector3(0, 0.62, 0), GOLD)
			T.call(0.64, 0.6, 0.12, Vector3(0, 0.2, 0), GOLD.darkened(0.2))
			O.call(Vector3(0.76, 0.34, 0.76), Vector3(0, 1.08, 0), GOLD)
			O.call(Vector3.ONE * 0.28, Vector3(0, 0.12, 0), BLACK)
			for s: float in [-1.0, 1.0]:
				B.call(Vector3(0.1, 0.45, 0.3), Vector3(s * 0.3, 1.38, 0), RED, Vector3(0, 0, s * 0.3))
			B.call(Vector3(0.5, 0.1, 0.3), Vector3(0, 1.6, 0), RED)
			B.call(Vector3(0.36, 0.1, 0.05), Vector3(0, 0.66, 0.5), RED)
			B.call(Vector3(0.1, 0.36, 0.05), Vector3(0, 0.66, 0.5), RED)
		"buoy":
			T.call(0.7, 0.7, 0.35, Vector3(0, 0.18, 0), RED, Vector3.ZERO, 18)
			T.call(0.5, 0.2, 0.9, Vector3(0, 0.8, 0), WHITE)
			T.call(0.42, 0.32, 0.28, Vector3(0, 0.78, 0), RED)
			T.call(0.05, 0.05, 0.5, Vector3(0, 1.45, 0), BLACK, Vector3.ZERO, 6)
			O.call(Vector3.ONE * 0.28, Vector3(0, 1.74, 0), GOLD)
		"anchor":
			var iron := Color(0.2, 0.26, 0.36)
			T.call(0.1, 0.1, 1.25, Vector3(0, 0.85, 0), iron, Vector3.ZERO, 8)
			T.call(0.08, 0.08, 0.8, Vector3(0, 1.3, 0), WOOD, Vector3(0, 0, PI / 2), 8)
			for k in 8:
				O.call(Vector3.ONE * 0.13, Vector3(sin(k * TAU / 8) * 0.17, 1.62 + cos(k * TAU / 8) * 0.17, 0), iron)
			for k in 11:
				var a := (k - 5) * 0.24
				O.call(Vector3(0.24, 0.24, 0.2), Vector3(sin(a) * 0.72, 0.86 - cos(a) * 0.7, 0), iron)
			for s: float in [-1.0, 1.0]:
				T.call(0.22, 0.0, 0.4, Vector3(s * 0.68, 0.75, 0), iron, Vector3(0, 0, s * 0.2), 4)
		"peanut":
			for y: float in [0.45, 1.1]:
				O.call(Vector3(0.85, 0.92, 0.8) * (1.0 if y < 1.0 else 0.88), Vector3(0, y, 0), Color(0.85, 0.62, 0.32))
			T.call(0.3, 0.3, 0.5, Vector3(0, 0.8, 0), Color(0.85, 0.62, 0.32))
			for k in 12:
				var y: float = [0.3, 0.55, 1.0, 1.25][k % 4]
				O.call(Vector3(0.08, 0.17, 0.06), Vector3(sin(k * 1.3) * 0.38, y, cos(k * 1.3) * 0.36), Color(0.62, 0.4, 0.18))
			T.call(0.3, 0.28, 0.32, Vector3(0, 1.62, 0), BLACK)
			T.call(0.46, 0.46, 0.05, Vector3(0, 1.48, 0), BLACK)
		"cherries":
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.8, Vector3(s * 0.42, 0.4, 0), Color(0.82, 0.05, 0.16))
				O.call(Vector3(0.16, 0.2, 0.08), Vector3(s * 0.42 - 0.14, 0.58, 0.34), WHITE)
				T.call(0.04, 0.04, 0.95, Vector3(s * 0.22, 1.15, 0), Color(0.35, 0.55, 0.2), Vector3(0, 0, s * 0.42), 6)
			O.call(Vector3(0.75, 0.1, 0.36), Vector3(0.32, 1.6, 0), Color(0.3, 0.68, 0.25))
		"hardhat":
			O.call(Vector3(1.3, 1.25, 1.45), Vector3(0, 0.36, 0), GOLD)
			T.call(0.76, 0.76, 0.1, Vector3(0, 0.3, 0.06), GOLD.darkened(0.15), Vector3.ZERO, 20)
			B.call(Vector3(0.24, 0.12, 1.1), Vector3(0, 0.96, 0), GOLD.darkened(0.1))
			T.call(0.2, 0.24, 0.2, Vector3(0, 0.72, 0.68), Color(0.45, 0.48, 0.55), flat)
			T.call(0.17, 0.17, 0.05, Vector3(0, 0.72, 0.8), WHITE, flat)
			O.call(Vector3(1.4, 0.4, 1.2), Vector3(0, 0.08, -0.05), BLACK)
		"tire":
			for k in 3:
				var at := Vector3([0.0, 0.08, -0.05][k], 0.2 + k * 0.4, 0)
				T.call(0.68, 0.68, 0.34, at, BLACK, Vector3.ZERO, 18)
				T.call(0.6, 0.6, 0.4, at, [WHITE, RED, WHITE][k], Vector3.ZERO, 18)
			T.call(0.34, 0.34, 0.03, Vector3(-0.05, 1.21, 0), BLACK, Vector3.ZERO, 14)
		"twister":
			for k in 8:
				O.call(Vector3(0.3 + k * 0.16, 0.24, 0.3 + k * 0.16), Vector3(sin(k * 1.1) * 0.12, 0.12 + k * 0.2, cos(k * 1.1) * 0.12), Color(0.62, 0.66, 0.76) if k % 2 else Color(0.82, 0.85, 0.92))
			B.call(Vector3(0.24, 0.2, 0.2), Vector3(0.72, 1.1, 0.1), RED, Vector3(0.4, 0.3, 0.6))
			for s: float in [-0.17, 0.17]:
				O.call(Vector3(0.17, 0.24, 0.1), Vector3(s, 1.2, 0.56), BLACK)
		"bale":
			T.call(0.7, 0.7, 1.1, Vector3(0, 0.7, 0), Color(0.88, 0.7, 0.3), Vector3(0, 0, PI / 2), 18)
			for r: float in [0.55, 0.36, 0.17]:
				T.call(r, r, 1.14 + (0.6 - r) * 0.1, Vector3(0, 0.7, 0), Color(0.75, 0.56, 0.2) if r != 0.36 else Color(0.95, 0.8, 0.42), Vector3(0, 0, PI / 2), 16)
			for x: float in [-0.3, 0.3]:
				T.call(0.715, 0.715, 0.05, Vector3(x, 0.7, 0), WHITE, Vector3(0, 0, PI / 2), 18)
		"rocket":
			T.call(0.36, 0.42, 1.1, Vector3(0, 0.75, 0), WHITE)
			T.call(0.42, 0.02, 0.6, Vector3(0, 1.6, 0), RED)
			T.call(0.2, 0.2, 0.1, Vector3(0, 1.0, 0.4), Color(0.3, 0.7, 0.95), flat)
			T.call(0.43, 0.43, 0.1, Vector3(0, 1.28, 0), Color(0.15, 0.3, 0.7))
			for k in 4:
				var a := TAU * k / 4.0 + PI / 4
				B.call(Vector3(0.08, 0.6, 0.42), Vector3(sin(a) * 0.48, 0.38, cos(a) * 0.48), RED, Vector3(0, a, 0))
			T.call(0.05, 0.28, 0.24, Vector3(0, 0.12, 0), ORANGE)
		"minecart":
			B.call(Vector3(1.3, 0.62, 0.85), Vector3(0, 0.68, 0), Color(0.45, 0.42, 0.45))
			for y: float in [0.4, 0.96]:
				B.call(Vector3(1.4, 0.1, 0.95), Vector3(0, y, 0), WOOD)
			for x: float in [-0.4, 0.4]:
				for z: float in [-0.45, 0.45]:
					T.call(0.24, 0.24, 0.1, Vector3(x, 0.24, z), BLACK, flat)
			for k in 9:
				O.call(Vector3.ONE * (0.36 if k < 6 else 0.42), Vector3(-0.42 + (k % 3) * 0.42, 1.08 + (0.12 if k > 5 else 0.0), -0.2 + (k / 3 % 2) * 0.36), GOLD if k % 3 else Color(1.0, 0.88, 0.45))
		"otter":
			var fur := Color(0.45, 0.28, 0.17)
			O.call(Vector3(1.4, 0.2, 1.7), Vector3(0, 0.08, 0), Color(0.35, 0.65, 0.85))
			O.call(Vector3(0.7, 0.55, 1.4), Vector3(0, 0.36, 0), fur)
			O.call(Vector3(0.62, 0.62, 0.62), Vector3(0, 0.62, 0.72), Color(0.82, 0.68, 0.5))
			O.call(Vector3(0.17, 0.12, 0.12), Vector3(0, 0.78, 1.0), BLACK)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.09, Vector3(s * 0.15, 0.88, 0.92), BLACK)
				O.call(Vector3(0.17, 0.17, 0.1), Vector3(s * 0.27, 0.86, 0.62), fur)
				O.call(Vector3(0.24, 0.24, 0.42), Vector3(s * 0.2, 0.7, 0.22), fur)
				O.call(Vector3(0.28, 0.36, 0.17), Vector3(s * 0.22, 0.55, -0.66), fur)
			O.call(Vector3(0.42, 0.2, 0.36), Vector3(0, 0.84, 0.2), Color(0.95, 0.72, 0.6))
		"popsicle":
			for c: Array in [[0.55, RED], [0.95, ORANGE], [1.35, GOLD]]:
				B.call(Vector3(0.75, 0.42, 0.36), Vector3(0, c[0], 0), c[1])
			O.call(Vector3(0.75, 0.6, 0.36), Vector3(0, 1.55, 0), GOLD)
			for x: float in [-0.17, 0.17]:
				B.call(Vector3(0.08, 0.9, 0.05), Vector3(x, 1.0, 0.18), WHITE)
			B.call(Vector3(0.17, 0.5, 0.1), Vector3(0, 0.2, 0), Color(0.9, 0.75, 0.5))
			O.call(Vector3(1.3, 0.08, 1.0), Vector3(0, 0.03, 0), RED)
		"pie":
			T.call(0.6, 0.78, 0.36, Vector3(0, 0.18, 0), Color(0.85, 0.87, 0.92), Vector3.ZERO, 20)
			T.call(0.78, 0.78, 0.12, Vector3(0, 0.4, 0), Color(0.85, 0.58, 0.26), Vector3.ZERO, 20)
			T.call(0.68, 0.68, 0.1, Vector3(0, 0.45, 0), Color(0.72, 0.9, 0.36), Vector3.ZERO, 20)
			for k in 8:
				O.call(Vector3(0.36, 0.42, 0.36), Vector3(sin(k * TAU / 8) * 0.48, 0.58, cos(k * TAU / 8) * 0.48), WHITE)
			T.call(0.36, 0.36, 0.09, Vector3(0, 0.82, 0), Color(0.3, 0.7, 0.2), flat, 16)
			T.call(0.29, 0.29, 0.11, Vector3(0, 0.82, 0), Color(0.85, 0.95, 0.55), flat, 16)
		"flamingofloat":
			var pink := Color(1.0, 0.45, 0.66)
			for k in 12:
				O.call(Vector3(0.52, 0.46, 0.52), Vector3(sin(k * TAU / 12) * 0.56, 0.24, cos(k * TAU / 12) * 0.56), pink)
			T.call(0.17, 0.13, 0.8, Vector3(0, 0.8, 0.55), pink, Vector3(0.1, 0, 0), 9)
			O.call(Vector3(0.38, 0.38, 0.46), Vector3(0, 1.25, 0.66), pink)
			T.call(0.12, 0.02, 0.36, Vector3(0, 1.17, 0.94), BLACK, Vector3(2.1, 0, 0), 7)
			for s: float in [-0.17, 0.17]:
				O.call(Vector3.ONE * 0.11, Vector3(s, 1.33, 0.76), BLACK)
			O.call(Vector3(0.5, 0.5, 0.36), Vector3(0, 0.6, -0.62), pink.lightened(0.25))
		"taco":
			for s: float in [-1.0, 1.0]:
				T.call(0.72, 0.72, 0.09, Vector3(0, 0.55, s * 0.2), Color(1.0, 0.76, 0.3), Vector3(PI / 2 - s * 0.24, 0, 0), 20)
			for k in 9:
				var a := (k - 4) * 0.33
				O.call(Vector3(0.34, 0.3, 0.42), Vector3(sin(a) * 0.62, 0.58 + cos(a) * 0.6, 0), [Color(0.4, 0.75, 0.25), RED, Color(0.55, 0.28, 0.12)][k % 3])
			B.call(Vector3(1.2, 0.24, 0.7), Vector3(0, 0.12, 0), RED)
		"banana":
			for k in 5:
				var a := (k - 2) * 0.34
				for j in 6:
					var b := j / 5.0
					O.call(Vector3.ONE * (0.3 - absf(b - 0.5) * 0.26), Vector3(sin(a) * (0.22 + sin(b * PI) * 0.5), 1.3 - b * 1.1, cos(a) * (0.1 + sin(b * PI) * 0.5)), GOLD if j < 5 else WOOD)
			T.call(0.17, 0.12, 0.34, Vector3(0, 1.42, 0), Color(0.5, 0.6, 0.2))
		"panpipes":
			for k in 7:
				var tall := 1.6 - k * 0.17
				T.call(0.1, 0.1, tall, Vector3((k - 3) * 0.2, 1.62 - tall / 2.0, 0), Color(0.88, 0.7, 0.4), Vector3.ZERO, 8)
			for y: float in [1.15, 1.35]:
				B.call(Vector3(1.45, 0.1, 0.26), Vector3(0, y, 0), RED if y > 1.2 else Color(0.2, 0.6, 0.5))
			T.call(0.5, 0.4, 0.1, Vector3(-0.3, 0.05, 0), Color(0.6, 0.5, 0.4))
		"cuckoo":
			var wood := Color(0.42, 0.24, 0.12)
			B.call(Vector3(0.8, 0.8, 0.5), Vector3(0, 0.75, 0), wood)
			for s: float in [-1.0, 1.0]:
				B.call(Vector3(0.75, 0.1, 0.65), Vector3(s * 0.28, 1.32, 0), wood.darkened(0.3), Vector3(0, 0, -s * 0.75))
				T.call(0.07, 0.07, 0.3, Vector3(s * 0.2, 0.16, 0.1), Color(0.5, 0.3, 0.12), Vector3.ZERO, 7)
			T.call(0.28, 0.28, 0.06, Vector3(0, 0.7, 0.27), WHITE, flat, 16)
			B.call(Vector3(0.04, 0.22, 0.03), Vector3(0, 0.78, 0.31), BLACK)
			B.call(Vector3(0.16, 0.04, 0.03), Vector3(0.07, 0.7, 0.31), BLACK)
			O.call(Vector3(0.24, 0.26, 0.36), Vector3(0, 1.15, 0.36), Color(0.3, 0.6, 0.9))
			T.call(0.05, 0.0, 0.14, Vector3(0, 1.17, 0.58), GOLD, flat, 5)
			for k in 5:
				O.call(Vector3(0.24, 0.24, 0.1), Vector3((k - 2) * 0.2, 1.6 - absf(k - 2) * 0.17, 0.32), Color(0.3, 0.55, 0.2))
			B.call(Vector3(0.6, 0.12, 0.5), Vector3(0, 0.06, 0), wood)
			B.call(Vector3(0.12, 0.4, 0.12), Vector3(0, 0.25, -0.1), wood)
		"lemons":
			for at: Vector3 in [Vector3(-0.42, 0.36, 0.12), Vector3(0.42, 0.36, 0.12), Vector3(0, 0.36, -0.5), Vector3(0, 0.92, -0.06)]:
				O.call(Vector3(0.95, 0.72, 0.72), at, Color(1.0, 0.9, 0.2))
				O.call(Vector3(0.22, 0.2, 0.2), at + Vector3(0.46, 0, 0), Color(1.0, 0.9, 0.2))
			for s: float in [-0.2, 0.2]:
				O.call(Vector3(0.46, 0.1, 0.24), Vector3(s, 1.32, -0.06), Color(0.3, 0.65, 0.25))
		"garlic":
			for k in 6:
				var a := TAU * k / 6.0
				O.call(Vector3(0.62, 0.95, 0.62), Vector3(sin(a) * 0.3, 0.5, cos(a) * 0.3), WHITE if k % 2 else Color(0.92, 0.86, 0.95))
			T.call(0.3, 0.08, 0.7, Vector3(0, 1.15, 0), WHITE, Vector3(0, 0, 0.1))
			for s: float in [-1.0, 1.0]:
				O.call(Vector3(0.17, 0.2, 0.1), Vector3(s * 0.17, 0.66, 0.58), BLACK)
				T.call(0.06, 0.0, 0.2, Vector3(s * 0.12, 0.34, 0.62), WHITE, Vector3(PI, 0, 0), 4)
			B.call(Vector3(0.4, 0.06, 0.06), Vector3(0, 0.44, 0.6), RED)
		"shell":
			for k in 9:
				var a := (k - 4) * 0.27
				T.call(0.06, 0.16, 1.05, Vector3(sin(a) * 0.58, 0.3 + cos(a) * 0.58, 0), Color(1.0, 0.72, 0.6) if k % 2 else Color(1.0, 0.86, 0.76), Vector3(0, 0, -a), 7)
			B.call(Vector3(0.7, 0.2, 0.26), Vector3(0, 0.2, 0), Color(1.0, 0.72, 0.6))
			O.call(Vector3(1.4, 0.24, 0.9), Vector3(0, 0.05, 0), Color(0.95, 0.85, 0.62))
		"dalahorse":
			B.call(Vector3(0.44, 0.6, 1.15), Vector3(0, 0.85, 0), RED)
			B.call(Vector3(0.4, 0.75, 0.42), Vector3(0, 1.3, 0.46), RED, Vector3(0.25, 0, 0))
			B.call(Vector3(0.36, 0.34, 0.62), Vector3(0, 1.62, 0.7), RED, Vector3(0.25, 0, 0))
			for x: float in [-0.13, 0.13]:
				B.call(Vector3(0.17, 0.62, 0.24), Vector3(x, 0.3, 0.42), RED)
				B.call(Vector3(0.17, 0.62, 0.24), Vector3(x, 0.3, -0.42), RED)
				T.call(0.07, 0.0, 0.2, Vector3(x, 1.88, 0.5), RED, Vector3.ZERO, 4)
			B.call(Vector3(0.46, 0.24, 0.5), Vector3(0, 1.0, 0), Color(0.15, 0.4, 0.8))
			for s: float in [-0.23, 0.23]:
				O.call(Vector3(0.06, 0.24, 0.24), Vector3(s, 0.8, 0.0), GOLD)
				O.call(Vector3(0.06, 0.1, 0.1), Vector3(s * 0.85, 1.7, 0.7), WHITE)
			B.call(Vector3(0.44, 0.08, 0.3), Vector3(0, 1.45, 0.4), GOLD, Vector3(0.25, 0, 0))
		"nessie":
			var skin := Color(0.25, 0.62, 0.55)
			O.call(Vector3(1.7, 0.16, 1.2), Vector3(0, 0.06, 0), Color(0.3, 0.55, 0.8))
			O.call(Vector3(0.85, 0.95, 0.62), Vector3(-0.2, 0.3, 0), skin)
			O.call(Vector3(0.5, 0.55, 0.42), Vector3(-0.78, 0.2, 0), skin)
			for k in 6:
				O.call(Vector3.ONE * (0.42 - k * 0.02), Vector3(0.4 + sin(k * 0.6) * 0.17, 0.2 + k * 0.23, 0), skin)
			O.call(Vector3(0.62, 0.4, 0.42), Vector3(0.66, 1.5, 0), skin)
			for s: float in [-1.0, 1.0]:
				O.call(Vector3.ONE * 0.14, Vector3(0.68, 1.62, s * 0.17), WHITE)
				O.call(Vector3.ONE * 0.08, Vector3(0.72, 1.63, s * 0.22), BLACK)
			T.call(0.28, 0.28, 0.06, Vector3(0.52, 1.72, 0), RED)
			O.call(Vector3(0.4, 0.24, 0.4), Vector3(0.52, 1.78, 0), RED)
			O.call(Vector3.ONE * 0.13, Vector3(0.52, 1.92, 0), WHITE)
		_:
			p.name = "Cone"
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
