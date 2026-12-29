class_name Region
extends RefCounted
## What each part of the world looks like: colors, roofs, heights, trees and roadside things.
## KITS are complete styles. PLACES are local ones that borrow a kit and change what's different there.
## A spot takes the style of the closest place, so adding one is a single line.
## "facade" names a wall shader of its own, and "pitch" sets how steep the roofs are.
## Trees: 0 leafy, 1 pine, 2 cypress, 3 palm, 4 cactus, 5 cherry, 6 acacia, 7 birch, 8 maple, 9 baobab, 10 tulip bed.

const KITS := {
	"anatolia": {"roof": "hip", "tiles": Color(0.74, 0.33, 0.2), "floors": [3, 7], "trees": [0, 1, 2, 2, 0], "thing": "simit", "extra": "nazar", "balcony": true, "faith": "muslim",
		"paint": [Color(0.96, 0.87, 0.7), Color(0.95, 0.72, 0.56), Color(0.98, 0.93, 0.82), Color(0.9, 0.62, 0.45), Color(0.78, 0.84, 0.76), Color(0.97, 0.82, 0.5), Color(0.86, 0.75, 0.72)]},
	"mediterranean": {"roof": "hip", "tiles": Color(0.78, 0.42, 0.26), "floors": [2, 5], "trees": [2, 2, 1, 0, 3], "thing": "cafe", "extra": "scooter", "balcony": true, "faith": "christian",
		"paint": [Color(0.96, 0.75, 0.48), Color(0.93, 0.56, 0.4), Color(0.98, 0.88, 0.66), Color(0.9, 0.68, 0.6), Color(0.97, 0.94, 0.86)]},
	"aegean": {"roof": "flat", "tiles": Color(0.2, 0.42, 0.75), "floors": [1, 3], "trees": [2, 0, 3], "thing": "cafe", "extra": "boat", "balcony": false, "faith": "christian",
		"paint": [Color(0.98, 0.98, 0.96), Color(0.94, 0.96, 0.98), Color(0.98, 0.95, 0.88)]},
	"britain": {"roof": "gable", "tiles": Color(0.32, 0.33, 0.38), "floors": [2, 3], "trees": [0, 0, 7], "thing": "phonebox", "extra": "cafe", "balcony": false, "faith": "christian",
		"paint": [Color(0.7, 0.36, 0.28), Color(0.8, 0.5, 0.36), Color(0.9, 0.86, 0.76), Color(0.58, 0.32, 0.28)]},
	"europe": {"roof": "gable", "tiles": Color(0.6, 0.27, 0.2), "floors": [2, 5], "trees": [0, 0, 1, 7], "thing": "cafe", "extra": "barrels", "balcony": false, "faith": "christian",
		"paint": [Color(0.96, 0.88, 0.7), Color(0.88, 0.72, 0.52), Color(0.8, 0.86, 0.8), Color(0.94, 0.72, 0.62), Color(0.95, 0.94, 0.9)]},
	"nordic": {"roof": "gable", "tiles": Color(0.27, 0.27, 0.32), "floors": [1, 3], "trees": [1, 1, 7], "thing": "logs", "extra": "cafe", "balcony": false, "faith": "christian",
		"paint": [Color(0.7, 0.18, 0.15), Color(0.93, 0.78, 0.4), Color(0.95, 0.95, 0.93), Color(0.36, 0.5, 0.62)]},
	"desert": {"roof": "flat", "tiles": Color(0.85, 0.7, 0.5), "floors": [1, 4], "trees": [3, 3, 6], "thing": "camel", "extra": "pots", "balcony": false, "faith": "muslim",
		"paint": [Color(0.93, 0.82, 0.62), Color(0.88, 0.74, 0.54), Color(0.96, 0.9, 0.76), Color(0.82, 0.66, 0.5)]},
	"savanna": {"roof": "hip", "tiles": Color(0.62, 0.5, 0.42), "floors": [1, 3], "trees": [6, 6, 0, 3], "thing": "drums", "extra": "fruit", "balcony": false, "faith": "christian",
		"paint": [Color(0.95, 0.7, 0.3), Color(0.4, 0.68, 0.66), Color(0.9, 0.5, 0.36), Color(0.94, 0.88, 0.74)]},
	"southasia": {"roof": "flat", "tiles": Color(0.8, 0.5, 0.35), "floors": [2, 5], "trees": [0, 3, 0], "thing": "rickshaw", "extra": "fruit", "balcony": true, "faith": "hindu",
		"paint": [Color(0.98, 0.7, 0.3), Color(0.95, 0.5, 0.6), Color(0.45, 0.74, 0.8), Color(0.7, 0.82, 0.45), Color(0.95, 0.9, 0.8)]},
	"eastasia": {"roof": "eaves", "tiles": Color(0.25, 0.32, 0.42), "floors": [2, 6], "trees": [5, 1, 0, 5], "thing": "lantern", "extra": "vending", "balcony": true, "faith": "buddhist",
		"paint": [Color(0.93, 0.92, 0.88), Color(0.8, 0.78, 0.74), Color(0.86, 0.72, 0.58), Color(0.72, 0.8, 0.84)]},
	"tropics": {"roof": "hip", "tiles": Color(0.7, 0.36, 0.25), "floors": [1, 4], "trees": [3, 3, 0], "thing": "fruit", "extra": "scooter", "balcony": true, "faith": "buddhist",
		"paint": [Color(0.98, 0.8, 0.36), Color(0.4, 0.78, 0.76), Color(0.96, 0.56, 0.5), Color(0.96, 0.94, 0.86)]},
	"latin": {"roof": "hip", "tiles": Color(0.76, 0.38, 0.24), "floors": [1, 3], "trees": [3, 0, 4], "thing": "fruit", "extra": "pots", "balcony": false, "faith": "christian",
		"paint": [Color(0.98, 0.74, 0.16), Color(0.16, 0.62, 0.72), Color(0.92, 0.36, 0.4), Color(0.42, 0.7, 0.36), Color(0.9, 0.46, 0.7), Color(0.96, 0.92, 0.82)]},
	"southwest": {"roof": "flat", "tiles": Color(0.8, 0.55, 0.4), "floors": [1, 2], "trees": [4, 4, 1, 3], "thing": "hydrant", "extra": "barrels", "balcony": false, "faith": "christian",
		"paint": [Color(0.9, 0.7, 0.52), Color(0.84, 0.58, 0.42), Color(0.95, 0.86, 0.72)]},
	"mountainwest": {"roof": "gable", "tiles": Color(0.38, 0.34, 0.33), "floors": [1, 2], "trees": [1, 1, 0, 7], "thing": "hydrant", "extra": "logs", "balcony": false, "faith": "christian",
		"paint": [Color(0.72, 0.42, 0.32), Color(0.86, 0.78, 0.64), Color(0.62, 0.68, 0.66), Color(0.93, 0.9, 0.84)]},
	"america": {"roof": "gable", "tiles": Color(0.35, 0.33, 0.36), "floors": [1, 3], "trees": [0, 0, 0, 1], "thing": "hydrant", "extra": "mailbox", "balcony": false, "faith": "christian",
		"paint": [Color(0.7, 0.36, 0.3), Color(0.93, 0.92, 0.88), Color(0.68, 0.78, 0.84), Color(0.95, 0.86, 0.62), Color(0.7, 0.76, 0.62)]},
	"pacificcoast": {"roof": "gable", "tiles": Color(0.45, 0.36, 0.33), "floors": [1, 3], "trees": [3, 0, 1], "thing": "hydrant", "extra": "surfboards", "balcony": false, "faith": "christian",
		"paint": [Color(0.96, 0.78, 0.55), Color(0.66, 0.85, 0.87), Color(0.97, 0.7, 0.68), Color(0.76, 0.86, 0.66), Color(0.93, 0.92, 0.88)]},
	"oceania": {"roof": "hip", "tiles": Color(0.62, 0.3, 0.24), "floors": [1, 2], "trees": [0, 7, 3], "thing": "surfboards", "extra": "mailbox", "balcony": false, "faith": "christian",
		"paint": [Color(0.94, 0.9, 0.8), Color(0.8, 0.5, 0.36), Color(0.7, 0.82, 0.86), Color(0.96, 0.8, 0.56)]},
}

## Famous bridges: where, how close in km, paint, and how tall the towers stand.
const BRIDGES: Array[Array] = [
	[41.0200, 28.9733, 0.4, Color(0.6, 0.63, 0.7), 0.0],    # Galata: low, no towers
	[41.0240, 28.9650, 0.5, Color(0.6, 0.63, 0.7), 0.0],    # Atatürk: the same
	[37.82, -122.478, 3.0, Color(0.78, 0.2, 0.1), 46.0],    # Golden Gate
	[40.706, -73.997, 0.8, Color(0.66, 0.56, 0.45), 30.0],  # Brooklyn
	[41.045, 29.034, 6.0, Color(0.62, 0.66, 0.74), 40.0],   # Bosphorus
	[38.69, -9.177, 3.0, Color(0.75, 0.18, 0.12), 44.0],    # Lisbon
	[-33.852, 151.211, 1.0, Color(0.35, 0.37, 0.4), 32.0],  # Sydney Harbour
]


## Buildings everyone knows: model, where, and how much room it takes. Shown when a track passes by.
const LANDMARKS: Array[Array] = [
	["galata", 41.0256, 28.9742, 8.0], ["grandmosque", 41.0162, 28.9640, 24.0], ["grandmosque", 41.0169, 28.9718, 20.0], ["grandmosque", 41.0054, 28.9768, 26.0],
	["grandmosque", 41.0086, 28.9802, 26.0], ["maidentower", 41.0211, 29.0041, 8.0],
	["anitkabir", 39.9251, 32.8369, 30.0], ["atakule", 39.8860, 32.8560, 8.0], ["castle", 39.9409, 32.8642, 26.0], ["grandmosque", 39.9168, 32.8608, 26.0],
	["eiffel", 48.8584, 2.2945, 24.0], ["eiffel", 35.6586, 139.7454, 20.0], ["bigben", 51.5007, -0.1246, 8.0], ["colosseum", 41.8902, 12.4922, 34.0], ["pisa", 43.7230, 10.3966, 9.0],
	["needle", 47.6205, -122.3493, 9.0], ["obelisk", 38.8895, -77.0353, 7.0], ["liberty", 40.6892, -74.0445, 14.0], ["windmill", 52.3677, 4.9279, 6.0],
	["orb", 36.1209, -115.1616, 50.0], ["wheel", 36.1176, -115.1682, 14.0], ["tower", 36.1125, -115.1712, 19.0], ["fountain", 36.1129, -115.1743, 34.0], ["temple", 36.1167, -115.1737, 13.0],
	["campanile", 36.1211, -115.1711, 8.0], ["ship", 36.1246, -115.1712, 14.0], ["needle", 36.1474, -115.1555, 9.0], ["liberty", 36.1015, -115.1737, 14.0],
]
## These move or light up, so CityView builds them one by one.
const LIVE: Array[String] = ["orb", "wheel", "tower", "fountain", "temple", "campanile", "ship"]
## Neon in front of well-known addresses: [words, style, latitude, longitude].
const NEON: Array[Array] = [
	["WELCOME TO FABULOUS-ISH LOST WAGES", "welcome", 36.0820, -115.1728], ["MANDALAZY BAY", "board", 36.0919, -115.1740], ["LUXER", "pylon", 36.0955, -115.1735], ["EXCALI-BURGER", "board", 36.0988, -115.1735],
	["NEW YORK-ISH", "board", 36.1024, -115.1735], ["LION'S SHARE", "board", 36.1026, -115.1712], ["PLANET JOLLYWOOD", "board", 36.1096, -115.1715], ["PLASTER OF PARIS", "board", 36.1120, -115.1718], ["BELLY-JOE'S", "board", 36.1137, -115.1735],
	["HORSE SHOO", "pylon", 36.1142, -115.1718], ["FLAMIN' GO", "pylon", 36.1158, -115.1718], ["SALAD PALACE", "board", 36.1170, -115.1735], ["BLINQ", "pylon", 36.1180, -115.1715], ["THE VENUSIAN", "board", 36.1215, -115.1712],
	["SOFT ROCK", "pylon", 36.1212, -115.1728], ["LEISURE ISLAND", "board", 36.1247, -115.1715], ["WINN-ISH", "pylon", 36.1265, -115.1675], ["CIRCUS SQUARED", "board", 36.1370, -115.1630], ["SA-HORROR", "pylon", 36.1424, -115.1570],
	["THE STRATOS-FEAR", "board", 36.1470, -115.1562], ["GOLDEN NOUGAT", "board", 36.1702, -115.1446], ["FREE-MONTH STREET", "board", 36.1708, -115.1430], ["FOUR QUEENS-ISH", "pylon", 36.1700, -115.1437], ["THE HARD-WAY EIGHT", "pylon", 36.1125, -115.1580],
]


## [paint, tower height] for a suspension bridge at this spot.
static func bridge(lat: float, lon: float) -> Array:
	for b in BRIDGES:
		if _ball(lat, lon).dot(_ball(b[0], b[1])) > cos(b[2] / 6371.0):
			return [b[3], b[4]]
	return [Color(0.82, 0.84, 0.9), 34.0]


## Open country, away from town, when a style doesn't say.
const FIELDS: Array[String] = ["hay", "fence", "cow", "tractor", "horse", "sheep", "barn", "logs", "stonewall"]

const PLACES := {
	"ankara": {"fields": ["sunflowers", "hay", "sheep", "olive", "tractor"], "base": "anatolia", "at": [[39.93, 32.86], [38.72, 35.48], [37.87, 32.48], [39.77, 30.52]], "things": ["simit", "nazar", "teagarden", "cat", "scooter"], "roofs": ["solar", "dish"]},
	"istanbul": {"fields": ["sunflowers", "hay", "sheep", "olive", "tractor"], "base": "anatolia", "at": [[41.02, 28.97], [40.19, 29.06], [40.77, 29.92]], "paint": [Color(0.91, 0.79, 0.63), Color(0.85, 0.56, 0.42), Color(0.94, 0.88, 0.75), Color(0.72, 0.77, 0.69), Color(0.88, 0.66, 0.47), Color(0.79, 0.71, 0.65), Color(0.95, 0.82, 0.54)], "floors": [4, 7], "things": ["simit", "cat", "teagarden", "nazar", "chestnut"], "roofs": ["dish", "dish", "solar"], "wall": "laundry"},
	"izmir": {"fields": ["olive", "vineyard", "sheep", "stonewall", "farmhouse"], "base": "anatolia", "at": [[38.42, 27.14], [37.04, 27.43], [37.85, 27.26]], "tiles": Color(0.72, 0.35, 0.22), "paint": [Color(0.97, 0.96, 0.92), Color(0.94, 0.91, 0.85), Color(0.85, 0.91, 0.94), Color(0.97, 0.88, 0.78)], "floors": [2, 6], "trees": [3, 2, 0, 3], "things": ["simit", "boat", "teagarden", "cat"], "roofs": ["solar", "solar", "dish"]},
	"antalya": {"fields": ["olive", "vineyard", "sheep", "stonewall", "farmhouse", "horse"], "base": "anatolia", "at": [[36.89, 30.7], [36.2, 29.6], [36.8, 34.63], [37.0, 35.32]], "paint": [Color(0.97, 0.93, 0.82), Color(0.94, 0.82, 0.63), Color(0.91, 0.91, 0.88), Color(0.94, 0.72, 0.56)], "trees": [3, 3, 2, 1], "things": ["fruit", "teagarden", "nazar", "surfboards"], "roofs": ["solar"]},
	"blacksea": {"fields": ["sunflowers", "hay", "sheep", "olive", "tractor"], "base": "anatolia", "at": [[41.0, 39.72], [41.29, 36.33]], "tiles": Color(0.54, 0.25, 0.19), "paint": [Color(0.91, 0.86, 0.78), Color(0.78, 0.82, 0.75), Color(0.85, 0.66, 0.53), Color(0.94, 0.91, 0.88)], "trees": [1, 1, 0, 7], "things": ["teagarden", "simit", "logs"], "roofs": ["dish"]},
	"santorini": {"fields": ["olive", "vineyard", "stonewall", "sheep"], "base": "aegean", "at": [[36.4, 25.43], [37.45, 25.33], [35.34, 25.14], [36.44, 28.22]], "things": ["cafe", "boat", "cat", "pots"], "wall": "flowers"},
	"athens": {"fields": ["olive", "vineyard", "sheep", "stonewall", "farmhouse"], "base": "aegean", "at": [[37.98, 23.73], [40.64, 22.94]], "tiles": Color(0.75, 0.44, 0.28), "paint": [Color(0.94, 0.91, 0.85), Color(0.91, 0.85, 0.72), Color(0.94, 0.78, 0.63), Color(0.88, 0.88, 0.86)], "floors": [3, 6], "balcony": true, "things": ["cafe", "scooter", "pots", "kiosk"], "roofs": ["solar", "dish"], "wall": "flowers"},
	"rome": {"fields": ["vineyard", "vineyard", "olive", "farmhouse", "sunflowers"], "base": "mediterranean", "at": [[41.9, 12.5], [40.85, 14.27]], "paint": [Color(0.91, 0.66, 0.38), Color(0.85, 0.53, 0.35), Color(0.94, 0.78, 0.53), Color(0.78, 0.47, 0.31), Color(0.94, 0.86, 0.72)], "floors": [3, 6], "trees": [2, 1, 2, 0], "things": ["scooter", "cafe", "fountain", "gelato"], "wall": "laundry"},
	"tuscany": {"fields": ["vineyard", "vineyard", "olive", "farmhouse", "sunflowers"], "base": "mediterranean", "at": [[43.77, 11.25], [44.49, 11.34], [45.46, 9.19]], "tiles": Color(0.66, 0.35, 0.19), "paint": [Color(0.91, 0.75, 0.5), Color(0.85, 0.63, 0.38), Color(0.94, 0.85, 0.66), Color(0.78, 0.6, 0.44)], "things": ["cafe", "pots", "scooter", "barrels"], "trees": [2, 2, 2, 0], "wall": "shutters"},
	"venice": {"base": "mediterranean", "at": [[45.44, 12.33]], "tiles": Color(0.69, 0.35, 0.22), "paint": [Color(0.85, 0.47, 0.35), Color(0.91, 0.66, 0.47), Color(0.94, 0.78, 0.63), Color(0.78, 0.38, 0.31), Color(0.91, 0.85, 0.72)], "things": ["boat", "cafe", "gelato"], "trees": [0, 2], "wall": "flowers"},
	"alps": {"fields": ["cow", "sheep", "redbarn", "hay", "fence", "logs", "farmhouse", "horse"], "base": "nordic", "at": [[46.6, 8.2], [47.27, 11.4], [46.5, 11.35], [45.92, 6.87], [47.37, 8.54], [47.8, 13.04]], "tiles": Color(0.35, 0.25, 0.19), "paint": [Color(0.66, 0.47, 0.28), Color(0.94, 0.91, 0.85), Color(0.54, 0.35, 0.22), Color(0.91, 0.86, 0.75)], "roof": "gable", "floors": [2, 4], "things": ["logs", "cow", "bench", "flowerpot"], "trees": [1, 1, 1, 0], "wall": "flowers", "balcony": true},
	"spain": {"fields": ["vineyard", "vineyard", "olive", "farmhouse", "sunflowers"], "base": "mediterranean", "at": [[40.42, -3.7], [37.39, -5.99], [39.47, -0.38], [41.65, -0.88]], "tiles": Color(0.72, 0.41, 0.25), "paint": [Color(0.94, 0.82, 0.63), Color(0.91, 0.69, 0.44), Color(0.97, 0.94, 0.88), Color(0.85, 0.53, 0.38)], "things": ["cafe", "pots", "oranges", "scooter"], "trees": [2, 3, 0], "wall": "shutters"},
	"barcelona": {"base": "mediterranean", "at": [[41.39, 2.17]], "paint": [Color(0.91, 0.78, 0.6), Color(0.85, 0.66, 0.47), Color(0.88, 0.85, 0.75), Color(0.78, 0.6, 0.47), Color(0.72, 0.78, 0.72)], "floors": [4, 7], "roof": "flat", "things": ["cafe", "scooter", "bikes", "kiosk"], "trees": [0, 0, 3], "wall": "shutters"},
	"portugal": {"fields": ["vineyard", "vineyard", "olive", "farmhouse", "sunflowers"], "base": "mediterranean", "at": [[38.72, -9.14], [41.15, -8.61], [32.7, -17.0]], "paint": [Color(0.47, 0.66, 0.82), Color(0.94, 0.85, 0.44), Color(0.94, 0.94, 0.93), Color(0.91, 0.6, 0.5), Color(0.53, 0.72, 0.63)], "things": ["cafe", "oranges", "pots"], "wall": "laundry"},
	"paris": {"base": "europe", "at": [[48.86, 2.35], [49.44, 1.1]], "tiles": Color(0.41, 0.44, 0.49), "paint": [Color(0.91, 0.86, 0.75), Color(0.94, 0.89, 0.78), Color(0.86, 0.82, 0.71), Color(0.93, 0.88, 0.8)], "roof": "hip", "floors": [5, 7], "balcony": true, "things": ["cafe", "kiosk", "bikes", "fountain"], "trees": [0, 0, 7], "wall": "flowers"},
	"provence": {"fields": ["lavender", "lavender", "lavender", "vineyard", "sunflowers", "farmhouse"], "base": "mediterranean", "at": [[43.3, 5.37], [43.7, 7.26], [43.6, 1.44], [44.84, -0.58]], "paint": [Color(0.94, 0.75, 0.44), Color(0.91, 0.6, 0.41), Color(0.97, 0.88, 0.63), Color(0.85, 0.66, 0.53)], "things": ["cafe", "barrels", "pots", "bikes"], "roof": "gable", "pitch": 0.2, "floors": [2, 4], "facade": "provence"},
	"netherlands": {"fields": ["windmill", "flowers", "flowers", "cow", "sheep", "fence", "farmhouse"], "base": "europe", "at": [[52.37, 4.9], [51.92, 4.48], [51.22, 4.4], [50.85, 4.35], [51.05, 3.72]], "tiles": Color(0.38, 0.22, 0.19), "paint": [Color(0.54, 0.25, 0.19), Color(0.66, 0.35, 0.25), Color(0.35, 0.19, 0.16), Color(0.91, 0.88, 0.82), Color(0.22, 0.25, 0.28)], "floors": [3, 4], "things": ["bikes", "windmill", "flowerpot", "boat"], "trees": [0, 0, 10], "wall": "flowers"},
	"germany": {"base": "europe", "at": [[52.52, 13.4], [50.94, 6.96], [50.11, 8.68], [48.14, 11.58], [53.55, 9.99]], "things": ["bikes", "barrels", "bench", "kiosk"], "wall": "timber", "trees": [0, 1, 0]},
	"bohemia": {"base": "europe", "at": [[50.08, 14.44], [48.21, 16.37], [48.15, 17.11], [49.2, 16.6]], "tiles": Color(0.69, 0.31, 0.19), "paint": [Color(0.94, 0.85, 0.56), Color(0.91, 0.69, 0.63), Color(0.72, 0.82, 0.69), Color(0.94, 0.91, 0.82), Color(0.78, 0.85, 0.88)], "floors": [3, 5], "things": ["fountain", "cafe", "barrels", "bench"]},
	"poland": {"base": "europe", "at": [[52.23, 21.01], [50.06, 19.94], [54.35, 18.65]], "tiles": Color(0.63, 0.28, 0.19), "paint": [Color(0.91, 0.63, 0.31), Color(0.82, 0.41, 0.31), Color(0.94, 0.85, 0.63), Color(0.56, 0.66, 0.56), Color(0.94, 0.94, 0.91)], "things": ["bench", "flowerpot", "bikes"], "trees": [7, 0, 1]},
	"danube": {"base": "europe", "at": [[47.5, 19.04], [44.79, 20.45], [45.81, 15.98], [44.43, 26.1], [42.7, 23.32], [43.86, 18.41]], "tiles": Color(0.66, 0.35, 0.22), "paint": [Color(0.91, 0.78, 0.53), Color(0.85, 0.69, 0.6), Color(0.94, 0.91, 0.85), Color(0.75, 0.66, 0.53)], "floors": [2, 6], "things": ["kiosk", "cafe", "fruit", "bench"], "roofs": ["dish"], "trees": [0, 0, 2]},
	"russia": {"base": "europe", "at": [[55.76, 37.62], [59.93, 30.34], [56.84, 60.6]], "tiles": Color(0.28, 0.41, 0.35), "paint": [Color(0.94, 0.78, 0.38), Color(0.91, 0.88, 0.82), Color(0.56, 0.72, 0.78), Color(0.88, 0.63, 0.53), Color(0.66, 0.78, 0.63)], "floors": [4, 8], "things": ["matryoshka", "bench", "kiosk"], "trees": [7, 7, 1]},
	"ukraine": {"base": "europe", "at": [[50.45, 30.52], [49.84, 24.03], [46.48, 30.73], [53.9, 27.56]], "tiles": Color(0.31, 0.44, 0.38), "paint": [Color(0.94, 0.85, 0.47), Color(0.66, 0.78, 0.88), Color(0.94, 0.91, 0.85), Color(0.85, 0.66, 0.56)], "things": ["sunflowers", "bench", "kiosk"], "trees": [0, 7, 0]},
	"baltics": {"fields": ["redbarn", "hay", "logs", "horse", "fence", "cow"], "base": "nordic", "at": [[56.95, 24.11], [59.44, 24.75], [54.69, 25.28]], "tiles": Color(0.63, 0.28, 0.19), "paint": [Color(0.94, 0.78, 0.44), Color(0.91, 0.69, 0.63), Color(0.72, 0.82, 0.75), Color(0.94, 0.93, 0.88)], "things": ["bikes", "logs", "bench"]},
	"scandinavia": {"fields": ["redbarn", "hay", "logs", "reindeer", "fence", "sheep", "farmhouse"], "base": "nordic", "at": [[59.33, 18.07], [59.91, 10.75], [60.39, 5.32], [57.71, 11.97], [63.43, 10.4]], "floors": [2, 5], "things": ["bikes", "logs", "boat", "bench"]},
	"finland": {"fields": ["redbarn", "hay", "logs", "reindeer", "fence"], "base": "nordic", "at": [[60.17, 24.94], [65.01, 25.47], [67.5, 26.0]], "paint": [Color(0.94, 0.93, 0.88), Color(0.91, 0.85, 0.63), Color(0.63, 0.19, 0.16), Color(0.53, 0.66, 0.72)], "things": ["reindeer", "logs", "bench"], "trees": [1, 7, 1, 7]},
	"denmark": {"fields": ["redbarn", "hay", "cow", "fence", "sheep", "windmill"], "base": "nordic", "at": [[55.68, 12.57], [56.16, 10.2]], "tiles": Color(0.63, 0.28, 0.22), "paint": [Color(0.91, 0.69, 0.19), Color(0.75, 0.28, 0.22), Color(0.28, 0.47, 0.63), Color(0.94, 0.93, 0.88), Color(0.88, 0.5, 0.31)], "floors": [3, 5], "things": ["bikes", "boat", "cafe"], "trees": [0, 0, 7], "wall": "flowers"},
	"iceland": {"fields": ["sheep", "horse", "hay", "stonewall", "farmhouse"], "base": "nordic", "at": [[64.15, -21.94], [65.68, -18.09]], "tiles": Color(0.75, 0.22, 0.19), "paint": [Color(0.94, 0.94, 0.93), Color(0.28, 0.44, 0.63), Color(0.78, 0.28, 0.22), Color(0.91, 0.82, 0.38), Color(0.28, 0.47, 0.35)], "floors": [1, 3], "things": ["sheep", "boat", "bench"], "trees": [7, 1]},
	"london": {"base": "britain", "at": [[51.51, -0.13]], "paint": [Color(0.66, 0.38, 0.28), Color(0.78, 0.56, 0.44), Color(0.91, 0.89, 0.85), Color(0.53, 0.28, 0.22)], "floors": [3, 5], "things": ["phonebox", "bench", "bikes", "postbox"]},
	"england": {"fields": ["sheep", "hay", "stonewall", "farmhouse", "cow", "horse", "fence"], "base": "britain", "at": [[52.48, -1.9], [53.48, -2.24], [51.45, -2.59], [53.8, -1.55], [54.97, -1.61]], "things": ["phonebox", "postbox", "bench", "sheep"], "wall": "flowers"},
	"scotland": {"fields": ["sheep", "hay", "stonewall", "farmhouse", "cow", "logs"], "base": "britain", "at": [[55.95, -3.19], [57.48, -4.22], [55.86, -4.25]], "tiles": Color(0.25, 0.28, 0.31), "paint": [Color(0.63, 0.6, 0.55), Color(0.72, 0.69, 0.63), Color(0.53, 0.5, 0.49), Color(0.78, 0.75, 0.69)], "floors": [2, 5], "things": ["sheep", "phonebox", "barrels", "postbox"], "trees": [1, 0, 7]},
	"ireland": {"fields": ["sheep", "cow", "horse", "hay", "stonewall", "farmhouse"], "base": "britain", "at": [[53.35, -6.26], [51.9, -8.47], [53.27, -9.05], [54.6, -5.93]], "tiles": Color(0.28, 0.31, 0.35), "paint": [Color(0.91, 0.38, 0.28), Color(0.94, 0.75, 0.25), Color(0.31, 0.66, 0.47), Color(0.28, 0.56, 0.75), Color(0.78, 0.44, 0.63), Color(0.94, 0.93, 0.88)], "things": ["barrels", "sheep", "bench", "postbox"], "wall": "flowers"},
	"morocco": {"fields": ["camel", "sheep", "olive", "rock"], "base": "desert", "at": [[31.63, -7.99], [33.57, -7.59], [34.03, -5.0]], "tiles": Color(0.75, 0.41, 0.25), "paint": [Color(0.85, 0.53, 0.35), Color(0.88, 0.6, 0.41), Color(0.78, 0.47, 0.31), Color(0.91, 0.66, 0.5)], "things": ["pots", "rugs", "camel", "teagarden"], "trees": [3, 3, 2], "roofs": ["dish"]},
	"maghreb": {"base": "desert", "at": [[36.75, 3.06], [36.81, 10.18], [32.89, 13.19]], "tiles": Color(0.22, 0.47, 0.66), "paint": [Color(0.97, 0.97, 0.96), Color(0.94, 0.94, 0.91), Color(0.91, 0.94, 0.96)], "things": ["cafe", "pots", "cat", "oranges"], "trees": [3, 2, 0], "roofs": ["dish"], "balcony": true},
	"egypt": {"fields": ["camel", "rock", "tent"], "base": "desert", "at": [[30.04, 31.24], [25.69, 32.64], [31.2, 29.92], [24.09, 32.9]], "paint": [Color(0.85, 0.72, 0.53), Color(0.78, 0.63, 0.44), Color(0.91, 0.82, 0.63), Color(0.72, 0.6, 0.47)], "floors": [3, 8], "things": ["camel", "rugs", "fruit", "pots"], "roofs": ["dish", "dish", "pigeons"], "wall": "laundry"},
	"westafrica": {"base": "savanna", "at": [[6.52, 3.38], [5.6, -0.19], [14.72, -17.47], [5.36, -4.01], [12.64, -8.0]], "tiles": Color(0.63, 0.44, 0.31), "paint": [Color(0.94, 0.69, 0.25), Color(0.35, 0.66, 0.47), Color(0.88, 0.47, 0.28), Color(0.94, 0.88, 0.69), Color(0.35, 0.56, 0.72)], "things": ["fruit", "drums", "fabrics", "scooter"], "trees": [3, 9, 0, 6], "roofs": ["dish"]},
	"eastafrica": {"fields": ["giraffe", "elephant", "rock", "cow", "corn", "tea"], "base": "savanna", "at": [[-1.29, 36.82], [-6.79, 39.21], [-3.39, 36.68], [0.35, 32.58], [9.02, 38.75]], "things": ["drums", "giraffe", "fruit", "fabrics"], "trees": [6, 6, 9, 0]},
	"southafrica": {"fields": ["giraffe", "elephant", "rock", "vineyard", "sheep", "fence"], "base": "savanna", "at": [[-33.92, 18.42], [-26.2, 28.05], [-29.86, 31.02]], "paint": [Color(0.94, 0.47, 0.28), Color(0.35, 0.72, 0.69), Color(0.94, 0.78, 0.25), Color(0.91, 0.41, 0.53), Color(0.94, 0.94, 0.91)], "floors": [1, 3], "things": ["penguin", "fruit", "bench", "surfboards"], "trees": [0, 6, 3]},
	"jerusalem": {"base": "desert", "at": [[31.78, 35.22], [32.08, 34.78], [31.95, 35.93], [33.89, 35.5], [33.51, 36.29]], "tiles": Color(0.78, 0.66, 0.47), "paint": [Color(0.91, 0.85, 0.69), Color(0.94, 0.89, 0.77), Color(0.86, 0.78, 0.63)], "floors": [2, 6], "things": ["fruit", "cafe", "cat", "oranges"], "trees": [2, 3, 2], "roofs": ["solar", "solar", "dish"], "faith": "muslim"},
	"gulf": {"fields": ["camel", "rock", "ger", "fence", "tent"], "base": "desert", "at": [[25.2, 55.27], [24.71, 46.68], [25.29, 51.53], [24.45, 54.38], [26.23, 50.58]], "paint": [Color(0.91, 0.85, 0.72), Color(0.82, 0.86, 0.89), Color(0.94, 0.93, 0.88), Color(0.72, 0.78, 0.83)], "floors": [2, 10], "things": ["camel", "fountain", "pots"], "trees": [3, 3, 3], "roofs": ["ac"]},
	"persia": {"base": "desert", "at": [[35.69, 51.39], [32.65, 51.67], [29.59, 52.58], [36.3, 59.6]], "tiles": Color(0.22, 0.6, 0.66), "paint": [Color(0.85, 0.69, 0.5), Color(0.91, 0.8, 0.63), Color(0.78, 0.6, 0.41)], "floors": [2, 5], "things": ["rugs", "fruit", "teagarden", "fountain"], "trees": [2, 0, 2], "roofs": ["dish", "ac"]},
	"caucasus": {"base": "europe", "at": [[41.72, 44.79], [40.18, 44.51], [40.41, 49.87]], "tiles": Color(0.66, 0.31, 0.22), "paint": [Color(0.88, 0.66, 0.5), Color(0.91, 0.78, 0.63), Color(0.78, 0.53, 0.44), Color(0.66, 0.72, 0.66)], "floors": [2, 5], "balcony": true, "things": ["fruit", "rugs", "barrels", "cat"], "wall": "laundry"},
	"silkroad": {"base": "desert", "at": [[41.3, 69.24], [39.65, 66.96], [43.24, 76.89], [42.87, 74.59]], "tiles": Color(0.16, 0.56, 0.66), "paint": [Color(0.88, 0.72, 0.53), Color(0.91, 0.82, 0.66), Color(0.82, 0.63, 0.44)], "things": ["rugs", "fruit", "teagarden", "pots"], "trees": [0, 2, 7]},
	"rajasthan": {"fields": ["camel", "cow", "elephant", "sunflowers"], "base": "southasia", "at": [[26.92, 75.79], [26.24, 73.02], [24.58, 73.68]], "tiles": Color(0.75, 0.38, 0.31), "paint": [Color(0.91, 0.6, 0.5), Color(0.94, 0.72, 0.6), Color(0.47, 0.66, 0.85), Color(0.94, 0.82, 0.63)], "things": ["camel", "rickshaw", "fabrics", "elephant"], "roofs": ["tank"]},
	"delhi": {"base": "southasia", "at": [[28.61, 77.21], [26.85, 80.95], [25.32, 82.97], [23.02, 72.57]], "things": ["rickshaw", "cow", "fruit", "fabrics"], "roofs": ["tank", "dish"], "wall": "laundry"},
	"mumbai": {"base": "southasia", "at": [[19.08, 72.88], [15.5, 73.83], [18.52, 73.86]], "paint": [Color(0.94, 0.78, 0.5), Color(0.66, 0.78, 0.72), Color(0.91, 0.66, 0.56), Color(0.85, 0.82, 0.75)], "floors": [3, 8], "trees": [3, 0, 3], "things": ["rickshaw", "fruit", "scooter"], "roofs": ["tank", "dish"], "wall": "laundry"},
	"tamil": {"base": "southasia", "at": [[13.08, 80.27], [9.93, 78.12], [12.97, 77.59], [9.93, 76.27], [17.39, 78.49]], "paint": [Color(0.94, 0.44, 0.63), Color(0.31, 0.72, 0.69), Color(0.94, 0.75, 0.19), Color(0.6, 0.47, 0.78), Color(0.47, 0.75, 0.38)], "trees": [3, 3, 0], "things": ["rickshaw", "flowers", "elephant", "fruit"], "roofs": ["tank"]},
	"bengal": {"base": "southasia", "at": [[22.57, 88.36], [23.81, 90.41]], "paint": [Color(0.85, 0.41, 0.28), Color(0.91, 0.78, 0.44), Color(0.47, 0.66, 0.56), Color(0.91, 0.88, 0.82)], "things": ["rickshaw", "fruit", "boat", "scooter"], "faith": "hindu", "roofs": ["tank"], "wall": "laundry"},
	"pakistan": {"base": "southasia", "at": [[31.55, 74.34], [24.86, 67.0], [33.68, 73.05]], "paint": [Color(0.88, 0.75, 0.56), Color(0.78, 0.63, 0.47), Color(0.91, 0.85, 0.72), Color(0.69, 0.78, 0.72)], "faith": "muslim", "things": ["rickshaw", "rugs", "fruit"], "roofs": ["tank", "dish"]},
	"himalaya": {"base": "southasia", "at": [[27.72, 85.32], [27.47, 89.64], [34.15, 77.58], [28.21, 83.99]], "tiles": Color(0.47, 0.25, 0.19), "paint": [Color(0.91, 0.85, 0.72), Color(0.72, 0.38, 0.28), Color(0.94, 0.93, 0.88), Color(0.85, 0.6, 0.31)], "roof": "eaves", "floors": [2, 4], "faith": "buddhist", "things": ["prayerflags", "logs", "rugs", "cow"], "trees": [1, 1, 0]},
	"srilanka": {"base": "tropics", "at": [[6.93, 79.86], [7.29, 80.64]], "things": ["rickshaw", "fruit", "elephant"]},
	"beijing": {"base": "eastasia", "at": [[39.9, 116.41], [34.34, 108.94], [36.07, 120.38]], "tiles": Color(0.28, 0.41, 0.28), "paint": [Color(0.78, 0.31, 0.25), Color(0.72, 0.69, 0.64), Color(0.88, 0.83, 0.74), Color(0.66, 0.61, 0.56)], "floors": [2, 7], "things": ["lantern", "bikes", "liondog", "fruit"], "trees": [0, 7, 1], "roofs": ["ac"], "balcony": false},
	"shanghai": {"fields": ["paddy", "tea", "scarecrow", "farmhouse"], "base": "eastasia", "at": [[31.23, 121.47], [30.27, 120.16], [23.13, 113.26], [30.57, 104.07], [29.56, 106.55]], "floors": [3, 10], "things": ["lantern", "scooter", "fruit", "bikes"], "trees": [0, 0, 5], "roofs": ["ac", "solar"], "wall": "laundry"},
	"hongkong": {"base": "eastasia", "at": [[22.3, 114.17]], "paint": [Color(0.91, 0.78, 0.66), Color(0.78, 0.85, 0.85), Color(0.94, 0.69, 0.66), Color(0.72, 0.82, 0.66), Color(0.85, 0.78, 0.88)], "roof": "flat", "floors": [7, 14], "things": ["lantern", "fruit", "vending"], "trees": [0, 3], "roofs": ["ac", "dish"], "wall": "neon"},
	"taiwan": {"fields": ["paddy", "tea", "scarecrow", "farmhouse"], "base": "eastasia", "at": [[25.03, 121.57], [22.63, 120.3]], "paint": [Color(0.85, 0.82, 0.77), Color(0.78, 0.72, 0.66), Color(0.91, 0.88, 0.83), Color(0.72, 0.77, 0.75)], "floors": [3, 7], "things": ["scooter", "lantern", "fruit", "vending"], "trees": [0, 3, 5], "roofs": ["tank", "ac"], "wall": "neon"},
	"korea": {"fields": ["paddy", "tea", "scarecrow", "farmhouse", "logs"], "base": "eastasia", "at": [[37.57, 126.98], [35.18, 129.08]], "tiles": Color(0.25, 0.28, 0.35), "paint": [Color(0.91, 0.89, 0.86), Color(0.78, 0.41, 0.28), Color(0.82, 0.8, 0.77), Color(0.72, 0.77, 0.8)], "floors": [2, 6], "things": ["vending", "lantern", "scooter", "kiosk"], "trees": [5, 1, 8], "roofs": ["tank", "ac"], "wall": "neon"},
	"japan": {"fields": ["paddy", "tea", "torii", "scarecrow", "farmhouse", "logs", "fence"], "base": "eastasia", "at": [[35.68, 139.7], [34.69, 135.5], [35.01, 135.77], [33.59, 130.4], [35.18, 136.9]], "tiles": Color(0.25, 0.31, 0.41), "faith": "shinto", "facade": "japan", "paint": [Color(0.93, 0.92, 0.88), Color(0.83, 0.8, 0.74), Color(0.76, 0.76, 0.75), Color(0.86, 0.77, 0.65), Color(0.72, 0.6, 0.5)], "floors": [2, 5], "things": ["vending", "lantern", "bikes", "koi", "torii"], "trees": [5, 5, 1, 8], "roofs": ["ac"], "wall": "neon"},
	"hokkaido": {"fields": ["paddy", "cow", "lavender", "redbarn", "logs", "fence"], "base": "japan", "at": [[43.06, 141.35]], "paint": [Color(0.94, 0.94, 0.93), Color(0.78, 0.72, 0.63), Color(0.66, 0.35, 0.25), Color(0.53, 0.63, 0.69)], "roof": "gable", "floors": [1, 3], "things": ["vending", "logs", "bench"], "trees": [1, 7, 8]},
	"mongolia": {"fields": ["horse", "sheep", "ger", "rock"], "base": "desert", "at": [[47.89, 106.91], [44.0, 105.0]], "paint": [Color(0.94, 0.93, 0.88), Color(0.91, 0.85, 0.75), Color(0.72, 0.78, 0.82)], "things": ["ger", "horse", "prayerflags"], "trees": [1, 7], "faith": "buddhist"},
	"siberia": {"base": "nordic", "at": [[56.01, 92.87], [55.03, 82.92], [52.29, 104.28], [62.03, 129.73]], "tiles": Color(0.28, 0.41, 0.47), "paint": [Color(0.53, 0.38, 0.25), Color(0.63, 0.47, 0.31), Color(0.35, 0.53, 0.63), Color(0.91, 0.88, 0.82)], "things": ["logs", "matryoshka", "bench"], "trees": [7, 1, 7]},
	"thailand": {"fields": ["paddy", "tea", "scarecrow", "elephant", "cow"], "base": "tropics", "at": [[13.76, 100.5], [18.79, 98.98], [7.88, 98.39]], "tiles": Color(0.78, 0.41, 0.19), "roof": "eaves", "things": ["rickshaw", "elephant", "fruit", "lantern"], "roofs": ["tank", "ac"]},
	"vietnam": {"fields": ["paddy", "tea", "scarecrow", "cow", "farmhouse"], "base": "tropics", "at": [[21.03, 105.85], [10.78, 106.7], [16.05, 108.2]], "paint": [Color(0.94, 0.82, 0.38), Color(0.53, 0.75, 0.63), Color(0.94, 0.72, 0.63), Color(0.66, 0.78, 0.88), Color(0.94, 0.93, 0.88)], "floors": [3, 6], "roof": "flat", "things": ["scooter", "lantern", "fruit", "bikes"], "roofs": ["tank", "dish"], "wall": "flowers"},
	"java": {"fields": ["paddy", "tea", "scarecrow", "cow", "farmhouse"], "base": "tropics", "at": [[-6.21, 106.85], [-7.8, 110.37]], "faith": "muslim", "things": ["scooter", "fruit", "pots"], "roofs": ["tank", "dish"]},
	"bali": {"fields": ["paddy", "paddy", "tea", "scarecrow", "statue"], "base": "tropics", "at": [[-8.65, 115.22], [-8.41, 115.19]], "tiles": Color(0.6, 0.35, 0.22), "paint": [Color(0.85, 0.56, 0.41), Color(0.91, 0.78, 0.63), Color(0.72, 0.44, 0.35)], "roof": "eaves", "floors": [1, 2], "faith": "hindu", "things": ["statue", "scooter", "surfboards", "flowers"]},
	"manila": {"base": "tropics", "at": [[14.6, 120.98], [10.32, 123.89]], "faith": "christian", "things": ["jeepney", "fruit", "scooter"], "roofs": ["tank", "ac"], "wall": "laundry"},
	"malaya": {"base": "tropics", "at": [[3.14, 101.69], [1.35, 103.82], [5.41, 100.34]], "paint": [Color(0.44, 0.72, 0.75), Color(0.94, 0.78, 0.47), Color(0.94, 0.63, 0.63), Color(0.66, 0.82, 0.63), Color(0.75, 0.66, 0.85), Color(0.94, 0.93, 0.88)], "floors": [2, 6], "faith": "muslim", "things": ["fruit", "lantern", "scooter", "vending"], "roofs": ["ac"], "wall": "shutters"},
	"sydney": {"fields": ["sheep", "horse", "windpump", "hay", "fence", "cow", "logs"], "base": "oceania", "at": [[-33.87, 151.21], [-37.81, 144.96], [-27.47, 153.03], [-34.93, 138.6]], "things": ["surfboards", "roosign", "mailbox", "bench"], "roofs": ["solar"]},
	"outback": {"fields": ["windpump", "rock", "cow", "fence", "horse"], "base": "oceania", "at": [[-23.7, 133.88], [-31.95, 115.86], [-12.46, 130.84], [-30.75, 121.47]], "tiles": Color(0.66, 0.31, 0.19), "paint": [Color(0.85, 0.63, 0.44), Color(0.91, 0.82, 0.66), Color(0.78, 0.5, 0.35)], "floors": [1, 1], "things": ["roosign", "barrels", "mailbox"], "trees": [6, 0], "roofs": ["solar", "tank"]},
	"newzealand": {"fields": ["sheep", "hay", "stonewall", "farmhouse", "cow", "horse", "fence", "logs"], "base": "oceania", "at": [[-36.85, 174.76], [-41.29, 174.78], [-43.53, 172.64], [-45.03, 168.66]], "tiles": Color(0.28, 0.38, 0.35), "paint": [Color(0.94, 0.94, 0.93), Color(0.66, 0.78, 0.75), Color(0.91, 0.85, 0.66), Color(0.78, 0.41, 0.35)], "things": ["sheep", "bench", "boat", "mailbox"], "trees": [1, 0, 7]},
	"polynesia": {"base": "tropics", "at": [[-17.53, -149.57], [-18.14, 178.44], [-13.83, -171.77]], "tiles": Color(0.63, 0.47, 0.28), "floors": [1, 2], "faith": "christian", "things": ["surfboards", "tiki", "fruit", "boat"], "trees": [3, 3, 3]},
	"hawaii": {"base": "tropics", "at": [[21.31, -157.86], [20.8, -156.33], [19.72, -155.08]], "paint": [Color(0.94, 0.94, 0.89), Color(0.53, 0.78, 0.75), Color(0.94, 0.78, 0.47), Color(0.94, 0.56, 0.5)], "floors": [1, 3], "faith": "christian", "things": ["surfboards", "tiki", "foodtruck", "flowers"], "trees": [3, 3, 0]},
	"alaska": {"base": "mountainwest", "at": [[61.22, -149.9], [64.84, -147.72], [58.3, -134.42], [60.72, -135.06]], "paint": [Color(0.66, 0.41, 0.25), Color(0.47, 0.31, 0.22), Color(0.53, 0.63, 0.66), Color(0.91, 0.86, 0.75)], "things": ["bear", "logs", "mailbox"], "trees": [1, 1, 7]},
	"cascadia": {"base": "america", "at": [[47.61, -122.33], [49.28, -123.12], [45.52, -122.68]], "tiles": Color(0.28, 0.31, 0.35), "paint": [Color(0.47, 0.6, 0.63), Color(0.78, 0.72, 0.6), Color(0.91, 0.89, 0.85), Color(0.66, 0.38, 0.28), Color(0.41, 0.53, 0.44)], "things": ["coffee", "bikes", "bear", "mailbox"], "trees": [1, 1, 1, 8]},
	"losangeles": {"base": "pacificcoast", "at": [[34.05, -118.24], [32.72, -117.16], [33.77, -118.19], [34.42, -119.7]], "things": ["surfboards", "foodtruck", "hydrant", "bench"], "trees": [3, 3, 0]},
	"bayarea": {"fields": ["cow", "horse", "fence", "hay", "vineyard", "barn", "windpump", "logs"], "facade": "victorian", "base": "pacificcoast", "at": [[37.77, -122.42], [37.8, -122.27], [37.34, -121.89], [36.6, -121.89], [38.58, -121.49]], "floors": [2, 4], "things": ["bikes", "foodtruck", "hydrant", "mailbox"], "wall": "flowers"},
	"sonora": {"fields": ["windpump", "rock", "horse", "fence"], "base": "southwest", "at": [[33.45, -112.07], [32.22, -110.97], [32.51, -117.04], [29.07, -110.96]], "things": ["barrels", "hydrant", "pots"], "roofs": ["ac", "solar"]},
	"newmexico": {"fields": ["windpump", "rock", "horse", "fence"], "base": "southwest", "at": [[35.08, -106.65], [35.69, -105.94], [31.76, -106.49]], "paint": [Color(0.82, 0.56, 0.42), Color(0.75, 0.49, 0.35), Color(0.88, 0.69, 0.56)], "things": ["pots", "rugs", "barrels"], "trees": [4, 1, 0], "roofs": ["tank"]},
	"vegas": {"base": "nevada", "at": [[36.115, -115.172], [36.170, -115.144], [36.143, -115.157], [36.085, -115.173]], "reach": 7, "things": ["slot", "dice", "chips", "flamingo", "cards", "hydrant"], "trees": [3, 3, 4], "roofs": ["ac"], "facade": "facade"},
	"nevada": {"fields": ["windpump", "rock", "horse", "fence"], "base": "southwest", "at": [[36.27, -115.02], [39.53, -119.81]], "things": ["flamingo", "hydrant", "barrels"], "trees": [3, 4, 3], "roofs": ["ac"]},
	"utah": {"fields": ["barn", "hay", "windpump", "horse", "fence"], "base": "mountainwest", "at": [[40.76, -111.89], [41.22, -111.97], [40.23, -111.66], [37.1, -113.58]], "things": ["hydrant", "logs", "bench", "mailbox", "hay"]},
	"rockies": {"fields": ["barn", "hay", "windpump", "horse", "fence"], "base": "mountainwest", "at": [[39.74, -104.99], [39.19, -106.82], [43.62, -116.2], [46.87, -113.99], [43.48, -110.76]], "paint": [Color(0.53, 0.35, 0.22), Color(0.66, 0.47, 0.31), Color(0.85, 0.78, 0.66), Color(0.47, 0.53, 0.49)], "things": ["bear", "logs", "bikes", "hay"]},
	"banff": {"fields": ["barn", "hay", "windpump", "horse", "fence"], "base": "mountainwest", "at": [[51.05, -114.07], [51.18, -115.57], [53.55, -113.49], [50.45, -104.62], [49.9, -97.14]], "things": ["moose", "logs", "hay"], "trees": [1, 1, 7, 8]},
	"prairie": {"fields": ["barn", "barn", "tractor", "windpump", "corn", "corn", "hay", "fence", "cow"], "base": "america", "at": [[41.26, -95.93], [39.1, -94.58], [37.69, -97.34], [43.55, -96.73], [35.47, -97.52]], "paint": [Color(0.91, 0.89, 0.85), Color(0.66, 0.28, 0.22), Color(0.78, 0.72, 0.56), Color(0.56, 0.66, 0.72)], "floors": [1, 2], "things": ["hay", "mailbox", "hydrant", "cow"], "trees": [0, 0, 1]},
	"texas": {"fields": ["windpump", "barn", "longhorn", "hay", "fence"], "base": "america", "at": [[29.76, -95.37], [32.78, -96.8], [30.27, -97.74], [29.42, -98.49]], "tiles": Color(0.6, 0.41, 0.28), "paint": [Color(0.78, 0.6, 0.41), Color(0.91, 0.85, 0.72), Color(0.69, 0.41, 0.25), Color(0.66, 0.72, 0.69)], "floors": [1, 3], "things": ["longhorn", "foodtruck", "barrels", "hydrant"], "trees": [0, 4, 0]},
	"midwest": {"fields": ["barn", "barn", "tractor", "windpump", "corn", "corn", "hay", "fence", "cow"], "base": "america", "at": [[41.88, -87.63], [42.33, -83.05], [44.98, -93.27], [43.04, -87.91], [39.96, -83.0], [39.77, -86.16]], "paint": [Color(0.63, 0.35, 0.25), Color(0.72, 0.47, 0.35), Color(0.78, 0.72, 0.63), Color(0.53, 0.44, 0.41)], "floors": [2, 4], "things": ["hydrant", "newsbox", "mailbox", "hotdog"], "trees": [0, 0, 8], "roofs": ["tank"]},
	"newyork": {"base": "america", "at": [[40.71, -74.0]], "paint": [Color(0.63, 0.31, 0.25), Color(0.72, 0.47, 0.35), Color(0.47, 0.28, 0.25), Color(0.78, 0.69, 0.6), Color(0.56, 0.58, 0.6)], "roof": "flat", "floors": [4, 9], "things": ["hotdog", "hydrant", "newsbox", "bikes"], "roofs": ["tank", "ac"], "trees": [0, 0]},
	"newengland": {"fields": ["barn", "tractor", "corn", "hay", "stonewall", "horse", "cow", "logs"], "base": "america", "at": [[42.36, -71.06], [39.95, -75.17], [43.66, -70.26], [41.82, -71.41], [38.91, -77.04]], "paint": [Color(0.63, 0.28, 0.22), Color(0.94, 0.94, 0.93), Color(0.41, 0.53, 0.63), Color(0.91, 0.85, 0.63), Color(0.35, 0.44, 0.38)], "floors": [2, 4], "things": ["hydrant", "mailbox", "newsbox", "boat"], "trees": [8, 8, 0, 1], "wall": "shutters"},
	"dixie": {"fields": ["barn", "tractor", "corn", "hay", "fence", "horse", "cow", "logs"], "base": "america", "at": [[33.75, -84.39], [36.16, -86.78], [35.23, -80.84], [35.15, -90.05], [32.08, -81.09]], "things": ["mailbox", "hydrant", "barrels", "flowers"], "trees": [0, 0, 5], "wall": "flowers"},
	"neworleans": {"base": "america", "at": [[29.95, -90.07]], "paint": [Color(0.91, 0.44, 0.6), Color(0.31, 0.69, 0.66), Color(0.94, 0.75, 0.25), Color(0.6, 0.41, 0.72), Color(0.94, 0.56, 0.31), Color(0.44, 0.66, 0.31)], "floors": [2, 3], "balcony": true, "things": ["jazz", "hydrant", "flowers", "newsbox"], "trees": [0, 3, 0], "wall": "flowers"},
	"florida": {"base": "pacificcoast", "at": [[25.76, -80.19], [28.54, -81.38], [27.95, -82.46], [30.33, -81.66], [24.56, -81.78]], "paint": [Color(0.97, 0.66, 0.69), Color(0.53, 0.85, 0.82), Color(0.97, 0.88, 0.6), Color(0.66, 0.78, 0.94), Color(0.97, 0.94, 0.91)], "floors": [2, 5], "things": ["flamingo", "surfboards", "foodtruck", "hydrant"], "trees": [3, 3, 3, 0], "roofs": ["ac"], "wall": "neon"},
	"ontario": {"fields": ["barn", "tractor", "corn", "hay", "fence"], "base": "america", "at": [[43.65, -79.38], [45.42, -75.7], [46.49, -81.0]], "things": ["moose", "hydrant", "bikes", "hotdog"], "trees": [8, 8, 1, 0]},
	"quebec": {"base": "europe", "at": [[46.81, -71.21], [45.5, -73.57], [44.65, -63.57], [47.56, -52.71]], "tiles": Color(0.31, 0.38, 0.36), "paint": [Color(0.66, 0.41, 0.31), Color(0.53, 0.5, 0.47), Color(0.78, 0.72, 0.63), Color(0.85, 0.47, 0.31), Color(0.35, 0.47, 0.63)], "things": ["bench", "flowerpot", "moose", "bikes"], "trees": [8, 8, 1]},
	"mexico": {"base": "latin", "at": [[19.43, -99.13], [20.67, -103.35], [20.97, -101.0], [17.06, -96.72], [25.69, -100.32]], "things": ["pinata", "fruit", "pots", "foodtruck"], "roofs": ["tank", "tank", "dish"], "trees": [4, 0, 3]},
	"yucatan": {"base": "latin", "at": [[21.16, -86.85], [20.97, -89.62]], "paint": [Color(0.94, 0.82, 0.38), Color(0.94, 0.94, 0.91), Color(0.94, 0.63, 0.53), Color(0.53, 0.78, 0.78)], "things": ["pinata", "fruit", "surfboards"], "trees": [3, 3, 0], "roofs": ["tank"]},
	"havana": {"base": "latin", "at": [[23.11, -82.37], [18.47, -69.9]], "paint": [Color(0.35, 0.72, 0.69), Color(0.94, 0.69, 0.31), Color(0.94, 0.5, 0.5), Color(0.53, 0.66, 0.85), Color(0.94, 0.88, 0.69)], "floors": [2, 4], "balcony": true, "things": ["drums", "fruit", "oldcar", "bikes"], "trees": [3, 3, 0], "wall": "laundry"},
	"caribbean": {"base": "latin", "at": [[18.47, -66.11], [17.97, -76.79], [13.1, -59.62], [12.12, -68.93]], "things": ["drums", "fruit", "surfboards", "boat"], "trees": [3, 3]},
	"centralamerica": {"base": "latin", "at": [[14.63, -90.51], [9.93, -84.08], [8.98, -79.52], [12.11, -86.24]], "things": ["fruit", "pots", "chickenbus"], "trees": [3, 0, 0]},
	"andes": {"fields": ["llama", "stonewall", "sheep", "corn", "farmhouse"], "base": "latin", "at": [[-13.53, -71.97], [-16.5, -68.15], [-0.18, -78.47], [-16.41, -71.54]], "tiles": Color(0.66, 0.31, 0.19), "paint": [Color(0.72, 0.44, 0.28), Color(0.85, 0.6, 0.41), Color(0.94, 0.91, 0.85), Color(0.78, 0.5, 0.35)], "floors": [2, 4], "things": ["llama", "rugs", "fruit", "pots"], "trees": [1, 0], "roofs": ["dish"]},
	"colombia": {"base": "latin", "at": [[4.71, -74.07], [6.25, -75.56], [10.39, -75.51], [10.48, -66.9]], "floors": [2, 5], "balcony": true, "things": ["fruit", "flowers", "chickenbus"], "trees": [3, 0, 0], "wall": "flowers"},
	"lima": {"base": "latin", "at": [[-12.05, -77.04]], "things": ["llama", "fruit", "pots"], "roofs": ["tank"]},
	"rio": {"fields": ["horse", "cow", "fence", "rock", "corn", "farmhouse"], "base": "latin", "at": [[-22.91, -43.17], [-23.55, -46.63], [-12.97, -38.5], [-8.05, -34.88]], "paint": [Color(0.94, 0.75, 0.25), Color(0.91, 0.47, 0.31), Color(0.35, 0.69, 0.56), Color(0.94, 0.93, 0.88), Color(0.35, 0.6, 0.78)], "floors": [2, 7], "things": ["drums", "surfboards", "fruit", "kiosk"], "trees": [3, 3, 0], "roofs": ["tank", "dish"]},
	"buenosaires": {"base": "latin", "at": [[-34.6, -58.38], [-34.9, -56.16], [-31.42, -64.18]], "paint": [Color(0.93, 0.88, 0.77), Color(0.88, 0.8, 0.68), Color(0.9, 0.74, 0.55), Color(0.84, 0.84, 0.8), Color(0.91, 0.28, 0.22), Color(0.22, 0.47, 0.72), Color(0.94, 0.75, 0.19), Color(0.31, 0.63, 0.35), Color(0.91, 0.88, 0.82)], "floors": [2, 6], "balcony": true, "things": ["cafe", "kiosk", "bench"], "trees": [0, 0, 3], "roofs": ["tank"]},
	"chile": {"base": "latin", "at": [[-33.45, -70.67], [-33.05, -71.62]], "floors": [2, 4], "things": ["fruit", "bench", "barrels"], "trees": [2, 0, 1]},
	"patagonia": {"base": "nordic", "at": [[-51.73, -72.51], [-54.8, -68.3], [-41.13, -71.31]], "tiles": Color(0.56, 0.31, 0.25), "paint": [Color(0.78, 0.35, 0.25), Color(0.94, 0.78, 0.38), Color(0.35, 0.53, 0.63), Color(0.91, 0.88, 0.82)], "things": ["sheep", "penguin", "logs"], "trees": [1, 0]},
	# Wild places: only used within "reach" km, with no made-up houses. "strata" bands the rock.
	"grandcanyon": {"base": "southwest", "wild": true, "reach": 45, "at": [[36.06, -112.12], [36.21, -112.06], [36.04, -111.83]], "things": ["parksign", "bench", "tent", "rv", "barrels", "logs"], "fields": ["hoodoo", "rock", "butte"], "trees": [1, 4, 1], "strata": [Color(0.66, 0.31, 0.19), Color(0.88, 0.71, 0.55), Color(0.54, 0.23, 0.15), Color(0.79, 0.5, 0.35), Color(0.85, 0.75, 0.63), Color(0.58, 0.27, 0.19)]},
	"redrock": {"base": "southwest", "wild": true, "reach": 40, "at": [[37.25, -112.95], [37.59, -112.19], [38.68, -109.55], [38.57, -109.55], [36.98, -110.1], [38.2, -111.17], [36.14, -115.43, 13]], "things": ["parksign", "tent", "rv"], "fields": ["butte", "arch", "hoodoo", "rock"], "trees": [1, 4, 4], "strata": [Color(0.72, 0.34, 0.18), Color(0.85, 0.54, 0.33), Color(0.56, 0.24, 0.14), Color(0.91, 0.72, 0.53), Color(0.66, 0.29, 0.16), Color(0.79, 0.44, 0.28)]},
	"yellowstone": {"base": "mountainwest", "wild": true, "reach": 60, "at": [[44.46, -110.83], [44.73, -110.5], [43.79, -110.68]], "things": ["parksign", "tent", "rv", "bear"], "fields": ["geyser", "bison", "bison", "rock"], "trees": [1, 1, 1, 7]},
	"yosemite": {"base": "mountainwest", "wild": true, "reach": 50, "at": [[37.75, -119.59], [36.56, -118.77], [36.8, -118.55]], "things": ["parksign", "tent", "bear"], "fields": ["sequoia", "rock", "rock"], "trees": [1, 1, 1]},
	"redwoods": {"base": "cascadia", "wild": true, "reach": 9, "at": [[41.21, -124.0], [37.17, -122.22], [37.89, -122.57]], "things": ["parksign", "bench", "logs"], "fields": ["sequoia", "sequoia", "sequoia"], "trees": [1, 1]},
	"glacier": {"base": "mountainwest", "wild": true, "reach": 35, "at": [[48.7, -113.72], [46.85, -121.76], [47.8, -123.6], [40.34, -105.68], [52.87, -118.08], [51.42, -116.18]], "things": ["parksign", "tent", "moose"], "fields": ["rock", "sequoia", "moose"], "trees": [1, 1, 7]},
	"smokies": {"base": "dixie", "wild": true, "reach": 35, "at": [[35.61, -83.49], [38.53, -78.44], [44.34, -68.27]], "things": ["parksign", "bench", "bear"], "fields": ["logs", "bear", "rock"], "trees": [8, 8, 1, 0]},
	"everglades": {"base": "florida", "wild": true, "reach": 45, "at": [[25.39, -80.6], [25.86, -81.03]], "things": ["parksign", "flamingo", "boat"], "fields": ["flamingo", "flamingo", "wildflowers"], "trees": [3, 3, 2]},
	"desertpark": {"base": "southwest", "wild": true, "reach": 35, "at": [[36.46, -116.87], [33.88, -115.9], [32.25, -111.17, 12], [32.25, -110.6, 22], [29.25, -103.25]], "things": ["parksign", "rv", "tent"], "fields": ["joshua", "joshua", "rock", "hoodoo"], "trees": [4, 4], "strata": [Color(0.78, 0.63, 0.44), Color(0.86, 0.75, 0.59), Color(0.69, 0.53, 0.36), Color(0.89, 0.81, 0.66)]},
	"denali": {"base": "alaska", "wild": true, "reach": 90, "at": [[63.33, -150.5], [63.73, -148.91]], "things": ["parksign", "moose", "bear"], "fields": ["moose", "rock", "bear"], "trees": [1, 1, 7]},
	"volcanoes": {"base": "hawaii", "wild": true, "reach": 22, "at": [[19.42, -155.29], [20.71, -156.25]], "things": ["parksign", "tent", "rock", "rv", "flowers"], "fields": ["rock", "rock"], "trees": [3, 0], "strata": [Color(0.17, 0.15, 0.16), Color(0.27, 0.23, 0.22), Color(0.12, 0.11, 0.12), Color(0.35, 0.23, 0.19)]},
	"uluru": {"base": "outback", "wild": true, "reach": 50, "at": [[-25.34, 131.04]], "things": ["parksign", "roosign"], "fields": ["butte", "rock"], "trees": [6], "strata": [Color(0.72, 0.34, 0.18), Color(0.85, 0.54, 0.33), Color(0.56, 0.24, 0.14), Color(0.91, 0.72, 0.53), Color(0.66, 0.29, 0.16), Color(0.79, 0.44, 0.28)]},
	"safari": {"base": "eastafrica", "wild": true, "reach": 90, "at": [[-2.33, 34.83], [-1.49, 35.14], [-3.17, 35.59], [-24.0, 31.5]], "things": ["parksign", "tent", "giraffe"], "fields": ["giraffe", "elephant", "bison"], "trees": [6, 6, 9]},
	"cappadocia": {"base": "ankara", "wild": true, "reach": 28, "at": [[38.64, 34.83], [38.65, 34.85]], "things": ["teagarden", "pots", "horse"], "fields": ["chimney", "chimney", "rock", "vineyard", "olive"], "trees": [0, 2], "strata": [Color(0.85, 0.72, 0.56), Color(0.91, 0.82, 0.67), Color(0.78, 0.64, 0.49), Color(0.94, 0.87, 0.75)]},
	"dolomites": {"base": "alps", "wild": true, "reach": 25, "at": [[46.41, 11.84], [46.02, 7.75], [46.54, 8.0]], "things": ["parksign", "logs", "cow"], "fields": ["cow", "hay", "rock"], "trees": [1, 1, 1]},
	"patagoniapark": {"base": "patagonia", "wild": true, "reach": 70, "at": [[-50.94, -73.41], [-49.33, -72.89]], "things": ["parksign", "tent"], "fields": ["rock", "llama"], "trees": [1, 0]},
	"lakedistrict": {"base": "england", "wild": true, "reach": 25, "at": [[54.46, -3.09], [53.07, -4.08]], "things": ["parksign", "sheep", "postbox"], "fields": ["sheep", "stonewall", "sheep"], "trees": [0, 0, 1]},
	"fuji": {"base": "japan", "wild": true, "reach": 22, "at": [[35.36, 138.73]], "things": ["torii", "parksign", "vending"], "fields": ["tea", "torii"], "trees": [5, 1, 1]},
}


## The style for a spot on the map.
static func at(lat: float, lon: float) -> String:
	var here := _ball(lat, lon)
	var best := "europe"
	var closest := -2.0
	for name: String in PLACES:
		for spot: Array in PLACES[name]["at"]:
			# A spot next to a city can have a shorter reach of its own.
			var limit := cos(float(spot[2] if spot.size() > 2 else PLACES[name].get("reach", 20000)) / 6371.0)
			var near := here.dot(_ball(spot[0], spot[1]))
			# A park wins over any town inside its borders.
			if near < limit:
				continue
			if PLACES[name].has("wild"):
				return name
			if near > closest:
				closest = near
				best = name
	return best


static func _ball(lat: float, lon: float) -> Vector3:
	var a := deg_to_rad(lat)
	var b := deg_to_rad(lon)
	return Vector3(cos(a) * cos(b), cos(a) * sin(b), sin(a))


## The complete style a place grew from.
static func root(name: String) -> String:
	while PLACES.has(name):
		name = PLACES[name]["base"]
	return name


## A complete style, by the name of a kit or a place.
static func kit(name: String) -> Dictionary:
	if KITS.has(name):
		var plain: Dictionary = KITS[name].duplicate()
		plain["things"] = [plain["thing"], plain["extra"]]
		return plain
	if not PLACES.has(name):
		return kit("europe")
	var out := kit(PLACES[name]["base"])
	out.merge(PLACES[name], true)
	return out
