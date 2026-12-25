class_name Garage
extends RefCounted
## The cars on the grid. All are parodies: no real names or badges.

const CARS: Array[Dictionary] = [
	{"name": "F-WON FIDDY", "body": "pickup", "color": Color(0.80, 0.05, 0.04), "class": "HEAVY"},
	{"name": "SEE ARE VEE", "body": "suv", "color": Color(0.05, 0.32, 0.85), "class": "MEDIUM"},
	{"name": "CRULLER", "body": "sedan", "color": Color(1.0, 0.62, 0.03), "class": "LIGHT"},
	{"name": "RAVIOLI 4", "body": "suv", "color": Color(0.08, 0.55, 0.22), "class": "MEDIUM"},
	{"name": "SILVER RODEO", "body": "pickup", "color": Color(0.55, 0.6, 0.68), "class": "HEAVY"},
	{"name": "SIVVY", "body": "sedan", "color": Color(0.85, 0.12, 0.55), "class": "LIGHT"},
	{"name": "MODEL WHY", "body": "suv", "color": Color(0.88, 0.9, 0.95), "class": "MEDIUM"},
	{"name": "CAM-RYE", "body": "sedan", "color": Color(0.35, 0.12, 0.7), "class": "LIGHT"},
]
## Multipliers: top speed, acceleration, steering, and how hard the car is to push around.
const CLASSES := {
	"HEAVY": [1.025, 0.93, 0.97, 1.4],
	"MEDIUM": [1.0, 1.0, 1.0, 1.0],
	"LIGHT": [0.98, 1.1, 1.04, 0.7],
}


static func tune(kart: KartSim, car: int) -> void:
	var c: Array = CLASSES[CARS[car]["class"]]
	kart.top_speed *= c[0]
	kart.boost_speed *= c[0]
	kart.accel *= c[1]
	kart.turn_rate *= c[2]
	kart.drift_rate *= c[2]
	kart.weight = c[3]


static func engine(car: int) -> String:
	if CARS[car]["name"] == "MODEL WHY":
		return "electric"
	return "v8" if CARS[car]["class"] == "HEAVY" else "four"
