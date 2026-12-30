class_name Lands
extends RefCounted
## What the land itself looks like, whoever lives there: what grows, how the ground is colored, and how roads are
## edged. Region says how people build. A track names its land in city.land.
## "greens" tint the treetops and "firs" is the share of evergreens.

const ALL := {
	"blueridge": {
		"kit": {"trees": [0, 1, 0], "fields": ["logs", "rock", "bear"]},
		"greens": [Color(0.62, 0.86, 0.5), Color(0.78, 0.95, 0.5), Color(0.5, 0.76, 0.46), Color(0.92, 1.0, 0.55), Color(0.56, 0.8, 0.58)],
		"firs": 0.16, "bloom": Color(0.86, 0.42, 0.75), "tall": 1.0,
		"floor": Color(0.2, 0.27, 0.11), "verge": [Vector3(0.09, 0.19, 0.04), Vector3(0.22, 0.34, 0.09)],
		"guard": "stone", "wood": Color(0.27, 0.24, 0.21), "rock": Color(0.27, 0.27, 0.26),
	},
}


static func of(city: Dictionary) -> Dictionary:
	return ALL.get(city.get("land", ""), {})
