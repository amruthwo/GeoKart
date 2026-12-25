class_name Region
extends RefCounted
## What each part of the world looks like: colors, roofs, heights, trees and roadside things.
## Trees: 0 leafy, 1 pine, 2 cypress, 3 palm, 4 cactus, 5 cherry, 6 acacia, 7 birch.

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


static func at(lat: float, lon: float) -> String:
	if lon < -30.0:
		if lat < 32.0 and not (lon < -97.0 and lat > 31.0) and not (lat > 25.0 and lon > -98.0):
			return "latin"
		if lon < -117.0 and lat < 50.0:
			return "pacificcoast"
		if lon < -103.0:
			return "southwest" if lat < 37.5 else "mountainwest"
		return "america"
	if lon < 45.0 and lat > 35.7 and lat < 42.2 and lon > 26.0:
		return "anatolia"
	if lat > 34.5 and lat < 41.0 and lon > 19.5 and lon <= 28.5:
		return "aegean"
	if lon < 45.0:
		if lat > 57.0:
			return "nordic"
		if lat > 49.8 and lon < 2.0:
			return "britain"
		if lat > 45.5:
			return "europe"
		if lat > 35.8:
			return "mediterranean"
		return "desert" if lat > 12.0 else "savanna"
	if lat < -10.0 and lon > 110.0:
		return "oceania"
	if lon < 62.0:
		return "desert" if lat < 38.0 else "europe"
	if lon < 92.0:
		return "southasia" if lat < 34.0 else "europe"
	if lat < 21.0:
		return "tropics"
	return "eastasia" if lat < 50.0 else "nordic"
