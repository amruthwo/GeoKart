class_name Garage
extends RefCounted
## The cars on the grid. All are parodies: no real names or badges.

const CARS: Array[Dictionary] = [
	{"name": "F-WON FIDDY", "body": "fwon", "color": Color(0.80, 0.05, 0.04), "stats": [2.5, 1.5, 1.5, 4.5]},
	{"name": "SEE ARE VEE", "body": "searvee", "color": Color(0.05, 0.32, 0.85), "stats": [2.0, 2.0, 2.0, 3.0]},
	{"name": "CRULLER", "body": "cruller", "color": Color(1.0, 0.62, 0.03), "stats": [2.0, 2.5, 3.0, 2.0]},
	{"name": "RAVIOLI 4", "body": "ravioli", "color": Color(0.08, 0.55, 0.22), "stats": [1.5, 2.5, 2.0, 3.0]},
	{"name": "SILVER RODEO", "body": "rodeo", "color": Color(0.55, 0.6, 0.68), "stats": [3.0, 1.0, 1.0, 4.5]},
	{"name": "SIVVY", "body": "sivvy", "color": Color(0.85, 0.12, 0.55), "stats": [2.5, 2.0, 2.5, 1.5]},
	{"name": "MODEL WHY", "body": "why", "color": Color(0.88, 0.9, 0.95), "stats": [2.0, 3.0, 1.5, 3.5], "electric": true},
	{"name": "CAM-RYE", "body": "camrye", "color": Color(0.35, 0.12, 0.7), "stats": [2.5, 1.5, 2.5, 2.5]},
	# Requested by friends of the game.
	{"name": "FORAGER", "body": "forager", "color": Color(0.1, 0.34, 0.24), "stats": [2.0, 2.0, 2.5, 3.0]},
	{"name": "E-V SICKS", "body": "sicks", "color": Color(0.12, 0.5, 0.62), "stats": [2.0, 3.0, 1.0, 4.0], "electric": true},
	{"name": "SEE EX THIRSTY", "body": "thirsty", "color": Color(0.6, 0.02, 0.07), "stats": [2.0, 1.5, 3.0, 2.0]},
]
const STATS: Array[String] = ["TOP SPEED", "ACCELERATION", "STEERING", "WEIGHT"]
const MOST := 5.0
const UPGRADE := 0.5                                  ## points per upgrade
const EXTRA := 2.0                                    ## an upgraded point is worth this many built-in ones
const PER_POINT: Array[float] = [0.012, 0.05, 0.035]  ## what a point is worth
const MIDDLE := 2.0                                   ## a stat with no bonus or penalty


## A car's four stats, from 0 to 5, with upgrades counted in.
static func stats(car: int, upgrades := []) -> Array[float]:
	var out: Array[float] = []
	for i in 4:
		out.append(minf(CARS[car]["stats"][i] + (UPGRADE * upgrades[i] if i < upgrades.size() else 0.0), MOST))
	return out


static func tune(kart: KartSim, car: int, upgrades := []) -> void:
	var s := stats(car, upgrades)
	var built := stats(car)
	var gain: Array[float] = []
	for i in 3:
		gain.append(1.0 + PER_POINT[i] * (built[i] - MIDDLE + EXTRA * (s[i] - built[i])))
	kart.top_speed *= gain[0]
	kart.boost_speed *= gain[0]
	kart.accel *= gain[1]
	kart.turn_rate *= gain[2]
	kart.drift_rate *= gain[2]
	kart.weight = 0.6 + 0.2 * s[3]
	# Heavy cars take a moment longer to change direction.
	kart.grip *= 1.12 - 0.05 * s[3]


static func engine(car: int) -> String:
	if CARS[car].has("electric"):
		return "electric"
	return "v8" if CARS[car]["body"] in ["fwon", "rodeo"] else "four"
