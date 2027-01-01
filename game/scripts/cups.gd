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
	{"name": "ROAD TRIP", "color": Color(0.95, 0.25, 0.4), "tracks": [["las_vegas", "LAS VEGAS", 3, "NEVADA"], ["grandcanyon", "GRAND CANYON", 1, "ARIZONA"], ["bigsur", "BIG SUR", 1, "CALIFORNIA"], ["san_francisco", "SAN FRANCISCO", 2, "CALIFORNIA"]]},
	{"name": "CROSSROADS", "color": Color(0.1, 0.6, 0.65), "tracks": [["istanbul", "ISTANBUL", 2, "TÜRKİYE"], ["cappadocia", "CAPPADOCIA", 1, "TÜRKİYE"], ["ankara", "ANKARA", 1, "TÜRKİYE"], ["bosphorus", "TWO CONTINENTS", 1, "ISTANBUL, TÜRKİYE"]]},
	{"name": "RIVIERA", "color": Color(0.1, 0.52, 0.86), "tracks": [["portofino", "PORTOFINO", 1, "ITALY"], ["eze", "RIVIERA CORNICHE", 1, "FRANCE"], ["amalfi", "AMALFI COAST", 1, "ITALY"], ["monaco", "MONACO", 3, "MONTE CARLO"]]},
	{"name": "NEON", "color": Color(0.7, 0.2, 0.8), "tracks": [["tokyo", "TOKYO", 3, "JAPAN"], ["seoul", "SEOUL", 1, "SOUTH KOREA"], ["singapore", "SINGAPORE", 2, "MARINA BAY"], ["hongkong", "HONG KONG", 1, "VICTORIA PEAK"]]},
	{"name": "FRONTIER", "color": Color(0.85, 0.42, 0.12), "tracks": [["goldengate", "GOLDEN GATE", 1, "CALIFORNIA"], ["yosemite", "YOSEMITE", 1, "CALIFORNIA"], ["dragon", "DRAGON'S TAIL", 1, "TENNESSEE"], ["pikespeak", "PIKES PEAK", 1, "COLORADO"]]},
	{"name": "OLD WORLD", "color": Color(0.72, 0.5, 0.15), "tracks": [["rome", "ROME", 2, "ITALY"], ["prague", "PRAGUE", 3, "CZECHIA"], ["lisbon", "LISBON", 3, "PORTUGAL"], ["edinburgh", "EDINBURGH", 3, "SCOTLAND"]]},
	{"name": "ISLAND", "color": Color(0.1, 0.66, 0.42), "tracks": [["havana", "HAVANA", 1, "CUBA"], ["reykjavik", "REYKJAVIK", 3, "ICELAND"], ["hana", "HANA ROAD", 1, "MAUI, HAWAII"], ["madeira", "MADEIRA", 1, "PORTUGAL"]]},
	{"name": "SOUTHERN", "color": Color(0.35, 0.6, 0.15), "tracks": [["sydney", "SYDNEY", 1, "AUSTRALIA"], ["greatocean", "GREAT OCEAN ROAD", 1, "AUSTRALIA"], ["chapmans", "CHAPMAN'S PEAK", 1, "SOUTH AFRICA"], ["rio", "RIO", 1, "BRAZIL"]]},
	{"name": "HIGH EAST", "color": Color(0.85, 0.3, 0.55), "tracks": [["kathmandu", "KATHMANDU", 3, "NEPAL"], ["haivan", "HAI VAN PASS", 1, "VIETNAM"], ["irohazaka", "IROHAZAKA", 1, "JAPAN"], ["tianmen", "HEAVEN'S GATE", 1, "ZHANGJIAJIE, CHINA"]]},
	{"name": "SUMMIT", "color": Color(0.3, 0.38, 0.75), "tracks": [["trollstigen", "TROLL'S LADDER", 1, "NORWAY"], ["gotthard", "TREMOLA", 1, "SWITZERLAND"], ["transfagarasan", "TRANSYLVANIA", 1, "ROMANIA"], ["stelvio", "STELVIO PASS", 1, "ITALY"]]},
]

## Tracks outside the cups, for single races, multiplayer and custom cups.
const EXTRAS := {"name": "EXTRAS", "color": Color(0.35, 0.32, 0.55), "tracks": [
	["realtown", "REAL STREETS TEST", 2, "TEST TOWN"], ["realsf", "REAL SAN FRANCISCO TEST", 2, "CALIFORNIA"], ["realist", "REAL ISTANBUL TEST", 2, "TÜRKİYE"], ["reallondon", "REAL LONDON TEST", 2, "ENGLAND"], ["realrio", "REAL RIO TEST", 1, "BRAZIL"], ["realvegas", "REAL LAS VEGAS TEST", 1, "NEVADA"], ["realridge", "BLUE RIDGE FOREST TEST", 1, "NORTH CAROLINA"], ["realroad", "REAL MOUNTAIN TEST", 1, "AUSTRIA"], ["paris", "PARIS", 2, "FRANCE"], ["london", "LONDON", 3, "ENGLAND"], ["osaka", "OSAKA", 3, "JAPAN"], ["izmir", "IZMIR", 2, "TÜRKİYE"],
	["kas", "TURQUOISE COAST", 1, "KAŞ, TÜRKİYE"], ["santorini", "SANTORINI", 1, "GREECE"], ["copacabana", "COPACABANA", 1, "BRAZIL"], ["mulholland", "MULHOLLAND", 1, "CALIFORNIA"],
	["glockner", "GROSSGLOCKNER", 1, "AUSTRIA"], ["greenhell", "GREEN HELL", 1, "GERMANY"], ["haruna", "MOUNT HARUNA", 1, "JAPAN"], ["lapaz", "DEATH ROAD", 1, "BOLIVIA"],
	["crownrange", "CROWN RANGE", 1, "NEW ZEALAND"], ["hafeet", "DESERT PEAK", 1, "UNITED ARAB EMIRATES"], ["atlantic", "ATLANTIC ROAD", 1, "NORWAY"],
]}

static var path := "user://cups.cfg"   ## tests use their own
static var playing := false            ## the race being driven counts toward the saved cup
static var run := {}                   ## {"cup", "race", "level", "cars", "points", "grid"}
static var mine: Array[Dictionary] = []    ## the player's own cups: {"name", "ids"}, four tracks each
static var trophies := {}              ## "cup name/level" -> 1 for gold, 2, 3


## The built-in cups, then the player's own. Cups are known by their place in this list.
static func all() -> Array[Dictionary]:
	var out := LIST.duplicate()
	for c in mine:
		out.append({"name": c["name"], "color": Color(0.16, 0.44, 0.62), "tracks": c["ids"].map(row), "mine": true})
	return out


## [file, name, laps, where] of any track, built in or the player's own. The name is "" when it's gone.
static func row(id: String) -> Array:
	for cup in LIST + [EXTRAS]:
		for t: Array in cup["tracks"]:
			if t[0] == id:
				return t
	for t in TrackShelf.all():
		if t["id"] == id:
			return [id, String(t["name"]).to_upper(), laps_for(t["length"], t["open"]), ""]
	return [id, "", 1, ""]


## Laps that make a race of five minutes or so.
static func laps_for(length: float, open: bool) -> int:
	return 1 if open else clampi(roundi(10500.0 / maxf(length, 1.0)), 1, 9)


## Whether every track of a cup is still there.
static func whole(cup: int) -> bool:
	return all()[cup]["tracks"].all(func(t: Array) -> bool: return t[1] != "")


static func add_cup(name: String, ids: Array) -> int:
	mine.append({"name": name, "ids": ids.duplicate()})
	keep()
	return LIST.size() + mine.size() - 1


static func drop_cup(cup: int) -> void:
	for l in CpuDriver.LEVELS.size():
		trophies.erase(_key(cup, l))
	mine.remove_at(cup - LIST.size())
	if run.get("cup", -1) == cup:
		run = {}
		playing = false
	elif run.get("cup", -1) > cup:
		run["cup"] -= 1
	keep()


static func free_name() -> String:
	var n := 1
	while mine.any(func(c: Dictionary) -> bool: return c["name"] == "MY CUP %d" % n):
		n += 1
	return "MY CUP %d" % n


static func restore() -> void:
	var config := ConfigFile.new()
	config.load(path)
	mine.clear()
	for c: Variant in config.get_value("cups", "mine", []):
		if c is Dictionary and c.get("name") is String and c.get("ids") is Array and c["ids"].size() == 4:
			mine.append(c)
	trophies = config.get_value("cups", "trophies", {})
	run = config.get_value("cups", "run", {})
	if int(config.get_value("cups", "levels", 3)) < 4:
		# Before there was an easier level, every level's number was one lower.
		var moved := {}
		for key: String in trophies:
			moved["%s/%d" % [key.get_slice("/", 0), int(key.get_slice("/", 1)) + 1]] = trophies[key]
		trophies = moved
		if run.has("level"):
			run["level"] += 1
	# A cup saved by a different version may no longer fit.
	if not run.is_empty() and (run.get("cup", -1) not in range(LIST.size() + mine.size()) or run.get("race", -1) not in range(4) or run.get("cars", []).size() != run.get("points", []).size() or run["cars"].size() < 2 or run["cars"].any(func(c: int) -> bool: return c < 0 or c >= Garage.CARS.size())):
		run = {}


static func keep() -> void:
	var config := ConfigFile.new()
	config.set_value("cups", "levels", 4)
	config.set_value("cups", "trophies", trophies)
	config.set_value("cups", "run", run)
	config.set_value("cups", "mine", mine)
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
	return all()[run["cup"]]["tracks"][run["race"]][0]


## The track to get ready while another is being driven or a cup's page is open: this cup's next one, or "".
static func coming(cup: int) -> String:
	var tracks: Array = all()[cup]["tracks"]
	if run.is_empty() or run["cup"] != cup:
		return tracks[0][0]
	var next: int = run["race"] + int(playing)
	return tracks[next][0] if next < tracks.size() else ""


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
	return int(BONUS[place - 1] * [0.5, 1.0, 2.0, 3.0][level]) if place in [1, 2, 3] else 0


## The best trophy won at a difficulty, or at any with -1. 0 for none.
static func trophy(cup: int, level := -1) -> int:
	var best := 9
	for l in CpuDriver.LEVELS.size():
		if level < 0 or l == level:
			best = mini(best, trophies.get(_key(cup, l), 9))
	return best if best < 9 else 0


static func _key(cup: int, level: int) -> String:
	return "%s/%d" % [all()[cup]["name"], level]


## Where a built-in track is, or "".
static func where(track_id: String) -> String:
	for cup in LIST + [EXTRAS]:
		for t: Array in cup["tracks"]:
			if t[0] == track_id:
				return t[3]
	return ""


static func picture(track_id: String) -> Texture2D:
	return load("res://art/tracks/%s.webp" % track_id)
