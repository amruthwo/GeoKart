class_name Cups
extends RefCounted
## The ten cups: four races each, points after every race, and a trophy at the end.
## A cup in progress is saved after each race, so it can be finished later.

const POINTS: Array[int] = [10, 8, 6, 5, 4, 3, 2, 1]
const BONUS: Array[int] = [300, 150, 75]   ## coins for gold, silver and bronze
const MEDALS: Array[Color] = [Color(1.0, 0.8, 0.2), Color(0.8, 0.85, 0.92), Color(0.86, 0.52, 0.27)]
const MEDAL_NAMES: Array[String] = ["GOLD", "SILVER", "BRONZE"]
## Each track is [file, name, laps, where it is].
const LIST: Array[Dictionary] = [
	{"name": "ROAD TRIP", "color": Color(0.95, 0.25, 0.4), "tracks": [["las_vegas", "LAS VEGAS", 2, "NEVADA"], ["grandcanyon", "GRAND CANYON", 1, "ARIZONA"], ["bigsur", "BIG SUR", 1, "CALIFORNIA"], ["san_francisco", "SAN FRANCISCO", 3, "CALIFORNIA"]]},
	{"name": "CROSSROADS", "color": Color(0.1, 0.6, 0.65), "tracks": [["istanbul", "ISTANBUL", 2, "TÜRKİYE"], ["cappadocia", "CAPPADOCIA", 1, "TÜRKİYE"], ["ankara", "ANKARA", 1, "TÜRKİYE"], ["bosphorus", "TWO CONTINENTS", 1, "ISTANBUL, TÜRKİYE"]]},
	{"name": "RIVIERA", "color": Color(0.1, 0.52, 0.86), "tracks": [["portofino", "PORTOFINO", 1, "ITALY"], ["eze", "RIVIERA CORNICHE", 1, "FRANCE"], ["amalfi", "AMALFI COAST", 1, "ITALY"], ["monaco", "MONACO", 2, "MONTE CARLO"]]},
	{"name": "NEON", "color": Color(0.7, 0.2, 0.8), "tracks": [["tokyo", "TOKYO", 2, "JAPAN"], ["seoul", "SEOUL", 1, "SOUTH KOREA"], ["singapore", "SINGAPORE", 2, "MARINA BAY"], ["hongkong", "HONG KONG", 1, "VICTORIA PEAK"]]},
	{"name": "FRONTIER", "color": Color(0.85, 0.42, 0.12), "tracks": [["goldengate", "GOLDEN GATE", 1, "CALIFORNIA"], ["yosemite", "YOSEMITE", 1, "CALIFORNIA"], ["dragon", "DRAGON'S TAIL", 1, "TENNESSEE"], ["pikespeak", "PIKES PEAK", 1, "COLORADO"]]},
	{"name": "OLD WORLD", "color": Color(0.72, 0.5, 0.15), "tracks": [["rome", "ROME", 2, "ITALY"], ["prague", "PRAGUE", 2, "CZECHIA"], ["lisbon", "LISBON", 2, "PORTUGAL"], ["edinburgh", "EDINBURGH", 1, "SCOTLAND"]]},
	{"name": "ISLAND", "color": Color(0.1, 0.66, 0.42), "tracks": [["havana", "HAVANA", 1, "CUBA"], ["reykjavik", "REYKJAVIK", 2, "ICELAND"], ["hana", "HANA ROAD", 1, "MAUI, HAWAII"], ["madeira", "MADEIRA", 1, "PORTUGAL"]]},
	{"name": "SOUTHERN", "color": Color(0.35, 0.6, 0.15), "tracks": [["sydney", "SYDNEY", 1, "AUSTRALIA"], ["greatocean", "GREAT OCEAN ROAD", 1, "AUSTRALIA"], ["chapmans", "CHAPMAN'S PEAK", 1, "SOUTH AFRICA"], ["rio", "RIO", 1, "BRAZIL"]]},
	{"name": "HIGH EAST", "color": Color(0.85, 0.3, 0.55), "tracks": [["kathmandu", "KATHMANDU", 1, "NEPAL"], ["haivan", "HAI VAN PASS", 1, "VIETNAM"], ["irohazaka", "IROHAZAKA", 1, "JAPAN"], ["tianmen", "HEAVEN'S GATE", 1, "ZHANGJIAJIE, CHINA"]]},
	{"name": "SUMMIT", "color": Color(0.3, 0.38, 0.75), "tracks": [["trollstigen", "TROLL'S LADDER", 1, "NORWAY"], ["gotthard", "TREMOLA", 1, "SWITZERLAND"], ["transfagarasan", "TRANSYLVANIA", 1, "ROMANIA"], ["stelvio", "STELVIO PASS", 1, "ITALY"]]},
]

static var path := "user://cups.cfg"   ## tests use their own
static var playing := false            ## the race being driven counts toward the saved cup
static var run := {}                   ## {"cup", "race", "level", "cars", "points", "grid"}
static var trophies := {}              ## "cup name/level" -> 1 for gold, 2, 3


static func restore() -> void:
	var config := ConfigFile.new()
	config.load(path)
	trophies = config.get_value("cups", "trophies", {})
	run = config.get_value("cups", "run", {})
	# A cup saved by a different version may no longer fit.
	if not run.is_empty() and (run.get("cup", -1) not in range(LIST.size()) or run.get("race", -1) not in range(4) or run.get("cars", []).size() != run.get("points", []).size() or run["cars"].size() < 2 or run["cars"].any(func(c: int) -> bool: return c < 0 or c >= Garage.CARS.size())):
		run = {}


static func keep() -> void:
	var config := ConfigFile.new()
	config.set_value("cups", "trophies", trophies)
	config.set_value("cups", "run", run)
	config.save(path)


## Starts over with the same rivals for all four races.
static func begin(cup: int, level: int, car: int, rivals: int) -> void:
	var others: Array = range(Garage.CARS.size()).filter(func(i: int) -> bool: return i != car)
	others.shuffle()
	var points := []
	points.resize(rivals + 1)
	points.fill(0)
	run = {"cup": cup, "race": 0, "level": level, "cars": [car] + others.slice(0, rivals), "points": points}
	keep()


## The player can switch cars between races. A rival already driving that one takes the old car.
static func lineup(car: int) -> Array[int]:
	var cars: Array = run["cars"]
	var taken := cars.find(car)
	if taken > 0:
		cars[taken] = cars[0]
	cars[0] = car
	var out: Array[int] = []
	out.assign(cars)
	return out


static func track() -> String:
	return LIST[run["cup"]]["tracks"][run["race"]][0]


static func last_race() -> bool:
	return run["race"] == 3


## Everyone's points if the race ended in this order.
static func totals(order: Array) -> Array:
	var out: Array = run["points"].duplicate()
	for place in order.size():
		out[order[place]] += POINTS[place]
	return out


## Who leads the cup. The better finish in the latest race settles ties.
static func standings(order: Array) -> Array:
	var sums := totals(order)
	var out := order.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool: return sums[a] > sums[b] if sums[a] != sums[b] else order.find(a) < order.find(b))
	return out


## Counts a finished race. After the fourth it returns the player's final place, otherwise 0.
static func finish_race(order: Array) -> int:
	var place := standings(order).find(0) + 1
	if not last_race():
		run["points"] = totals(order)
		run["race"] += 1
		run["grid"] = order.duplicate()   # the next race lines up the way this one finished
		keep()
		return 0
	if place <= 3:
		var key := _key(run["cup"], run["level"])
		trophies[key] = mini(trophies.get(key, 9), place)
	run = {}
	playing = false
	keep()
	return place


static func bonus(place: int, level: int) -> int:
	return BONUS[place - 1] * (level + 1) if place in [1, 2, 3] else 0


## The best trophy won at a difficulty, or at any with -1. 0 for none.
static func trophy(cup: int, level := -1) -> int:
	var best := 9
	for l in CpuDriver.LEVELS.size():
		if level < 0 or l == level:
			best = mini(best, trophies.get(_key(cup, l), 9))
	return best if best < 9 else 0


static func _key(cup: int, level: int) -> String:
	return "%s/%d" % [LIST[cup]["name"], level]


## Where a built-in track is, or "".
static func where(track_id: String) -> String:
	for cup in LIST:
		for t: Array in cup["tracks"]:
			if t[0] == track_id:
				return t[3]
	return ""


static func picture(track_id: String) -> Texture2D:
	return load("res://art/tracks/%s.webp" % track_id)
