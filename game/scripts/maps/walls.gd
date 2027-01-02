class_name Walls
extends RefCounted
## How buildings are put together in each part of the world, for regional.gdshader and CustomView.
## Places take their base kit's walls and change what's different there.

const PLASTER := 0
const BRICK := 1
const BLOCKS := 2
const BOARDS := 3
const PLANKS := 4        ## standing boards
const CERAMIC := 5
const MUD := 6
const TIMBER := 7
const CONCRETE := 8
const GLAZED := 9
const RUBBLE := 10
const METAL := 11

const WHITE := Color(0.96, 0.95, 0.91)
const STONE := Color(0.88, 0.82, 0.7)
const DARK := Color(0.3, 0.2, 0.15)

## Drawn by the shader. "main" is what walls are made of, and "other" what a share of them are made of
## instead. "upper" changes the floors above the street. "arch" is 0 square, 1 round, 2 pointed. "crown" is
## the top edge: 0 plain, 1 cornice, 2 painted, 3 tile band, 4 timber, 5 stripes. "roofing" is 0 clay tiles,
## 1 slate, 2 metal, 3 thatch.
const LOOK := {
	"main": PLASTER, "other": PLASTER, "other_share": 0.0, "upper": -1, "upper_share": 1.0, "upper_color": DARK, "upper_tint": 0.0,
	"bay": 2.7, "half": 0.5, "low": 0.75, "high": 2.2, "arch": 0, "cols": 2.0, "rows": 2.0, "attic": false, "deep": 0.6, "skip": 0.08,
	"trim": WHITE, "trim_w": 0.1, "sash": WHITE, "hood": 0.0, "quoins": 0.0, "grille": 0.0, "shutters": 0.0,
	"doors": 0.4, "shops": 0.32, "garages": 0.0, "drives": 0.0, "door_arch": 0, "plinth": 0.0, "plinth_color": Color(0.6, 0.57, 0.52), "plinth_mix": 0.0,
	"crown": 0, "roofing": 0, "age": 0.3, "vines": 0.0, "bloom": Color(0.88, 0.3, 0.58),
	"paint": [Color(0.24, 0.42, 0.36), Color(0.5, 0.26, 0.2), Color(0.28, 0.36, 0.5), Color(0.45, 0.32, 0.22)],
}
## Built as real shapes, each with the share of windows or buildings that get one.
## "balcony": iron, wood, slab or lace. "box": carved wooden bay. "porch": roof on posts over the pavement.
## "gable": stepped or curved, standing in front of the roof. "beams": roof beam ends.
const PARTS := {
	"balcony": "", "balconies": 0.0, "boxes": 0.0, "box_color": Color(0.42, 0.27, 0.18), "porches": 0.0, "gables": 0.0, "curved": false, "escapes": 0.0, "beams": 0.0,
	"awnings": 0.15, "flowers": 0.0, "laundry": 0.0, "ac": 0.0, "boards": 0.3, "upright": 0.0, "bays": false, "cornices": false, "ends": 0.0,
}

const KITS := {
	"anatolia": {"other": CONCRETE, "other_share": 0.4, "half": 0.6, "trim_w": 0.07, "rows": 1.0, "shops": 0.55, "doors": 0.25, "balcony": "slab", "balconies": 0.35, "ac": 0.15, "laundry": 0.06, "awnings": 0.35, "boards": 0.55, "age": 0.4},
	"mediterranean": {"shutters": 0.85, "half": 0.45, "trim": STONE, "trim_w": 0.12, "door_arch": 1, "attic": true, "age": 0.55, "balcony": "iron", "balconies": 0.14, "vines": 0.12, "awnings": 0.22},
	"aegean": {"half": 0.38, "low": 0.85, "high": 2.0, "shutters": 0.6, "skip": 0.22, "trim_w": 0.06, "door_arch": 1, "age": 0.1, "vines": 0.35, "sash": Color(0.2, 0.42, 0.72), "balcony": "wood", "balconies": 0.08, "awnings": 0.1, "boards": 0.1, "doors": 0.5, "shops": 0.15,
		"paint": [Color(0.16, 0.4, 0.75), Color(0.2, 0.5, 0.78), Color(0.3, 0.6, 0.72), Color(0.14, 0.32, 0.62)]},
	"britain": {"main": BRICK, "rows": 2.0, "half": 0.48, "low": 0.6, "hood": 0.7, "trim_w": 0.07, "doors": 0.5, "shops": 0.22, "roofing": 1, "crown": 2, "age": 0.2, "awnings": 0.06, "boards": 0.3, "plinth": 0.4,
		"paint": [Color(0.13, 0.22, 0.36), Color(0.55, 0.13, 0.14), Color(0.12, 0.34, 0.24), Color(0.16, 0.17, 0.2)]},
	"europe": {"trim_w": 0.14, "hood": 0.45, "half": 0.46, "low": 0.6, "door_arch": 1, "crown": 1, "age": 0.25, "roofing": 1, "awnings": 0.15, "plinth": 0.5, "flowers": 0.08},
	"nordic": {"main": PLANKS, "half": 0.48, "low": 0.8, "rows": 3.0, "trim_w": 0.13, "plinth": 0.45, "roofing": 1, "age": 0.1, "doors": 0.5, "shops": 0.15, "awnings": 0.04, "boards": 0.15, "deep": 0.2},
	"desert": {"main": MUD, "half": 0.34, "low": 0.95, "high": 2.1, "arch": 1, "skip": 0.34, "trim": STONE, "trim_w": 0.07, "door_arch": 1, "sash": DARK, "age": 0.5, "shops": 0.25, "awnings": 0.25, "boards": 0.2, "beams": 0.2},
	"savanna": {"other": METAL, "other_share": 0.2, "half": 0.55, "low": 0.95, "high": 2.0, "rows": 1.0, "grille": 0.6, "plinth": 1.05, "plinth_mix": 0.7, "plinth_color": Color(0.7, 0.42, 0.3), "trim_w": 0.08, "roofing": 2, "shops": 0.5, "doors": 0.3, "porches": 0.35, "boards": 0.7, "awnings": 0.12, "age": 0.4,
		"paint": [Color(0.16, 0.42, 0.62), Color(0.72, 0.24, 0.16), Color(0.14, 0.46, 0.34), Color(0.86, 0.6, 0.12)]},
	"southasia": {"half": 0.52, "rows": 1.0, "grille": 0.8, "crown": 2, "plinth": 0.8, "plinth_mix": 0.8, "plinth_color": Color(0.72, 0.5, 0.42), "trim_w": 0.1, "age": 0.65, "shops": 0.5, "doors": 0.25, "balcony": "slab", "balconies": 0.35, "boards": 0.75, "laundry": 0.08, "awnings": 0.25, "ac": 0.08,
		"paint": [Color(0.12, 0.44, 0.46), Color(0.75, 0.3, 0.15), Color(0.2, 0.3, 0.6), Color(0.55, 0.2, 0.38)]},
	"eastasia": {"main": GLAZED, "other": CONCRETE, "other_share": 0.45, "half": 0.78, "low": 0.85, "high": 2.1, "rows": 1.0, "trim_w": 0.05, "sash": Color(0.75, 0.78, 0.8), "trim": Color(0.8, 0.82, 0.82), "grille": 0.35, "shops": 0.65, "doors": 0.15, "ac": 0.35, "upright": 0.45, "boards": 0.9, "balcony": "slab", "balconies": 0.18, "awnings": 0.12, "age": 0.3},
	"tropics": {"shutters": 0.55, "half": 0.48, "trim_w": 0.09, "age": 0.55, "shops": 0.5, "doors": 0.25, "roofing": 0, "porches": 0.3, "boards": 0.55, "ac": 0.12, "laundry": 0.06, "vines": 0.1,
		"paint": [Color(0.18, 0.5, 0.42), Color(0.62, 0.34, 0.2), Color(0.2, 0.44, 0.62), Color(0.85, 0.62, 0.24)]},
	"latin": {"half": 0.46, "low": 0.45, "high": 2.25, "grille": 0.75, "trim_w": 0.14, "plinth": 0.9, "plinth_mix": 0.9, "plinth_color": Color(0.66, 0.42, 0.36), "crown": 2, "age": 0.4, "shops": 0.25, "doors": 0.45, "balcony": "iron", "balconies": 0.14, "flowers": 0.08, "vines": 0.1, "awnings": 0.08,
		"paint": [Color(0.42, 0.26, 0.16), Color(0.18, 0.38, 0.5), Color(0.2, 0.44, 0.3), Color(0.55, 0.2, 0.16)]},
	"southwest": {"drives": 0.25, "main": MUD, "half": 0.42, "low": 0.95, "high": 2.0, "skip": 0.32, "trim": Color(0.5, 0.36, 0.25), "trim_w": 0.08, "sash": Color(0.2, 0.55, 0.56), "beams": 0.75, "porches": 0.4, "awnings": 0.05, "shops": 0.25, "age": 0.35,
		"paint": [Color(0.16, 0.52, 0.54), Color(0.48, 0.3, 0.2), Color(0.66, 0.26, 0.18), Color(0.2, 0.4, 0.55)]},
	"mountainwest": {"drives": 0.22, "main": BOARDS, "other": BRICK, "other_share": 0.4, "half": 0.45, "low": 0.7, "trim_w": 0.1, "crown": 1, "shops": 0.5, "doors": 0.25, "porches": 0.45, "boards": 0.75, "awnings": 0.12, "roofing": 2, "ends": 0.5, "age": 0.3},
	"america": {"drives": 0.22, "main": BRICK, "other": BOARDS, "other_share": 0.35, "half": 0.46, "low": 0.65, "hood": 0.75, "crown": 1, "cornices": true, "shops": 0.55, "doors": 0.25, "awnings": 0.35, "boards": 0.7, "roofing": 1, "age": 0.2,
		"paint": [Color(0.14, 0.3, 0.26), Color(0.5, 0.16, 0.14), Color(0.16, 0.24, 0.4), Color(0.75, 0.6, 0.35)]},
	"pacificcoast": {"drives": 0.28, "other": BOARDS, "other_share": 0.4, "half": 0.7, "low": 0.8, "high": 2.1, "rows": 1.0, "trim_w": 0.08, "garages": 0.35, "shops": 0.3, "doors": 0.2, "awnings": 0.2, "boards": 0.45, "vines": 0.15, "age": 0.15, "roofing": 1},
	"oceania": {"drives": 0.2, "main": BOARDS, "other": BRICK, "other_share": 0.4, "half": 0.55, "low": 0.7, "rows": 2.0, "trim_w": 0.09, "porches": 0.65, "shops": 0.35, "doors": 0.35, "garages": 0.1, "roofing": 2, "boards": 0.45, "awnings": 0.1, "balcony": "lace", "balconies": 0.2, "age": 0.15},
}

const PLACES := {
	# Turkey and Greece
	"istanbul": {"other": PLANKS, "other_share": 0.22, "bays": true, "arch": 1, "half": 0.42, "high": 2.3, "trim_w": 0.12, "crown": 1, "balconies": 0.12, "balcony": "iron", "age": 0.55},
	"izmir": {"bays": true, "balconies": 0.3, "shutters": 0.4},
	"antalya": {"balconies": 0.5, "vines": 0.3},
	"blacksea": {"upper": PLANKS, "upper_tint": 0.75, "upper_share": 0.6, "upper_color": Color(0.7, 0.48, 0.32), "main": RUBBLE, "balcony": "wood", "balconies": 0.2, "other_share": 0.0},
	"athens": {"main": CONCRETE, "half": 0.7, "balcony": "slab", "balconies": 0.7, "awnings": 0.4, "shops": 0.5, "shutters": 0.0, "vines": 0.1, "ac": 0.2, "boards": 0.5, "skip": 0.05, "sash": WHITE},
	# Italy, Spain and Portugal
	"rome": {"hood": 0.6, "laundry": 0.06, "vines": 0.2, "paint": [Color(0.38, 0.3, 0.22), Color(0.3, 0.36, 0.28), Color(0.45, 0.33, 0.24), Color(0.32, 0.28, 0.24)]},
	"tuscany": {"other": RUBBLE, "other_share": 0.4, "arch": 1, "paint": [Color(0.24, 0.36, 0.26), Color(0.4, 0.26, 0.18), Color(0.3, 0.4, 0.32), Color(0.45, 0.32, 0.22)]},
	"venice": {"arch": 2, "half": 0.42, "low": 0.45, "high": 2.4, "trim": Color(0.95, 0.93, 0.87), "trim_w": 0.15, "age": 0.95, "shutters": 0.35, "balconies": 0.2, "balcony": "iron", "flowers": 0.2, "other": BRICK, "other_share": 0.25, "door_arch": 2},
	"spain": {"shutters": 0.3, "balconies": 0.45, "awnings": 0.35, "low": 0.35, "high": 2.3, "trim": WHITE, "flowers": 0.12, "age": 0.35, "crown": 1, "paint": [Color(0.4, 0.26, 0.17), Color(0.2, 0.36, 0.3), Color(0.5, 0.36, 0.22), Color(0.26, 0.24, 0.24)]},
	"barcelona": {"main": BLOCKS, "other": PLASTER, "other_share": 0.4, "balconies": 0.7, "shutters": 0.5, "low": 0.25, "high": 2.4, "crown": 1, "shops": 0.6, "doors": 0.25, "age": 0.35},
	"portugal": {"other": CERAMIC, "other_share": 0.55, "shutters": 0.0, "trim": Color(0.92, 0.88, 0.8), "trim_w": 0.2, "low": 0.35, "high": 2.3, "balconies": 0.35, "laundry": 0.12, "door_arch": 0, "crown": 1, "paint": [Color(0.16, 0.36, 0.28), Color(0.55, 0.16, 0.14), Color(0.18, 0.28, 0.5), Color(0.4, 0.26, 0.16)]},
	# Northern and central Europe
	"alps": {"main": PLASTER, "upper": BOARDS, "upper_color": Color(0.72, 0.47, 0.29), "upper_tint": 0.85, "shutters": 0.7, "rows": 2.0, "balcony": "wood", "balconies": 0.75, "flowers": 0.45, "crown": 4, "roofing": 1, "paint": [Color(0.2, 0.4, 0.26), Color(0.62, 0.18, 0.14), Color(0.45, 0.28, 0.16), Color(0.22, 0.36, 0.3)]},
	"paris": {"main": BLOCKS, "half": 0.5, "low": 0.2, "high": 2.35, "rows": 3.0, "balcony": "iron", "balconies": 0.55, "shutters": 0.35, "crown": 1, "cornices": true, "shops": 0.6, "doors": 0.25, "awnings": 0.4, "skip": 0.0, "trim": Color(0.96, 0.92, 0.82), "roofing": 2, "paint": [Color(0.13, 0.24, 0.22), Color(0.4, 0.12, 0.14), Color(0.8, 0.8, 0.78), Color(0.15, 0.2, 0.34)]},
	"netherlands": {"main": BRICK, "half": 0.62, "low": 0.45, "high": 2.4, "rows": 3.0, "gables": 0.8, "skip": 0.0, "hood": 0.5, "crown": 0, "doors": 0.45, "shops": 0.25, "flowers": 0.12, "door_arch": 0, "paint": [Color(0.1, 0.3, 0.24), Color(0.14, 0.2, 0.36), Color(0.5, 0.13, 0.13), Color(0.16, 0.16, 0.18)]},
	"germany": {"upper": TIMBER, "upper_share": 0.7, "shutters": 0.35, "flowers": 0.35, "crown": 4, "hood": 0.0, "rows": 2.0, "roofing": 0},
	"bohemia": {"hood": 0.9, "quoins": 1.0, "trim_w": 0.16, "roofing": 0, "gables": 0.3, "curved": true},
	"poland": {"hood": 0.8, "quoins": 0.6, "gables": 0.45, "roofing": 0, "other": BRICK, "other_share": 0.25},
	"danube": {"hood": 0.8, "crown": 1, "cornices": true, "balcony": "iron", "balconies": 0.15, "shops": 0.45},
	"russia": {"other": CONCRETE, "other_share": 0.45, "hood": 0.6, "quoins": 0.4, "balcony": "slab", "balconies": 0.18, "roofing": 2, "shops": 0.45},
	"ukraine": {"hood": 0.6, "roofing": 2, "other": BRICK, "other_share": 0.3, "balcony": "iron", "balconies": 0.18},
	"caucasus": {"balcony": "wood", "balconies": 0.6, "other": BRICK, "other_share": 0.4, "crown": 4, "laundry": 0.1, "vines": 0.3, "roofing": 2, "bloom": Color(0.5, 0.2, 0.4)},
	"quebec": {"main": RUBBLE, "other": BRICK, "other_share": 0.4, "shutters": 0.4, "rows": 3.0, "roofing": 2, "flowers": 0.2, "crown": 0, "door_arch": 0, "boards": 0.5, "paint": [Color(0.62, 0.14, 0.14), Color(0.14, 0.32, 0.5), Color(0.16, 0.38, 0.26), Color(0.75, 0.55, 0.2)]},
	"scandinavia": {"main": PLASTER, "other": PLANKS, "other_share": 0.3, "crown": 1, "rows": 3.0, "shops": 0.35, "trim_w": 0.1, "roofing": 0},
	"denmark": {"main": PLASTER, "other": BRICK, "other_share": 0.45, "rows": 3.0, "half": 0.5, "crown": 2, "flowers": 0.15, "shops": 0.3, "roofing": 0, "gables": 0.15},
	"finland": {"main": BOARDS, "other": PLASTER, "other_share": 0.35, "roofing": 2},
	"baltics": {"main": PLASTER, "other": PLANKS, "other_share": 0.35, "gables": 0.3, "hood": 0.4, "roofing": 0},
	"iceland": {"main": METAL, "other": PLASTER, "other_share": 0.25, "roofing": 2},
	"siberia": {"main": BOARDS, "trim": Color(0.55, 0.76, 0.86), "trim_w": 0.2, "hood": 1.0, "shutters": 0.5, "roofing": 2, "other": CONCRETE, "other_share": 0.25, "paint": [Color(0.4, 0.66, 0.8), Color(0.9, 0.92, 0.92), Color(0.3, 0.52, 0.42), Color(0.45, 0.62, 0.78)]},
	"patagonia": {"main": METAL, "other": BOARDS, "other_share": 0.4, "roofing": 2, "porches": 0.2},
	# Britain and Ireland
	"london": {"plinth": 2.75, "plinth_color": Color(0.95, 0.94, 0.9), "bays": false, "balcony": "iron", "balconies": 0.12, "crown": 1, "shops": 0.4, "awnings": 0.12},
	"england": {"bays": true, "flowers": 0.15, "vines": 0.2, "bloom": Color(0.9, 0.55, 0.65), "other": RUBBLE, "other_share": 0.25},
	"scotland": {"main": BLOCKS, "other": RUBBLE, "other_share": 0.35, "quoins": 0.7, "trim": Color(0.74, 0.7, 0.64), "gables": 0.25},
	"ireland": {"main": PLASTER, "trim_w": 0.12, "shops": 0.5, "boards": 0.7, "flowers": 0.3, "quoins": 0.4, "hood": 0.3, "plinth_mix": 0.8},
	# North Africa and the Middle East
	"morocco": {"arch": 2, "crown": 3, "boxes": 0.08, "door_arch": 2, "paint": [Color(0.14, 0.46, 0.4), Color(0.16, 0.36, 0.62), Color(0.45, 0.26, 0.15), Color(0.2, 0.5, 0.34)]},
	"maghreb": {"main": PLASTER, "balcony": "iron", "balconies": 0.25, "shutters": 0.5, "beams": 0.0, "sash": Color(0.2, 0.42, 0.7), "paint": [Color(0.16, 0.4, 0.72), Color(0.2, 0.5, 0.74), Color(0.16, 0.44, 0.5), Color(0.14, 0.34, 0.6)]},
	"egypt": {"main": BRICK, "other": CONCRETE, "other_share": 0.5, "arch": 0, "half": 0.5, "boxes": 0.12, "balcony": "slab", "balconies": 0.35, "laundry": 0.14, "ac": 0.2, "skip": 0.12, "beams": 0.0, "shops": 0.5, "boards": 0.7},
	"jerusalem": {"main": BLOCKS, "arch": 1, "half": 0.42, "trim": Color(0.95, 0.89, 0.76), "trim_w": 0.13, "skip": 0.14, "beams": 0.0, "grille": 0.5, "vines": 0.2, "balcony": "iron", "balconies": 0.12},
	"gulf": {"main": CONCRETE, "half": 0.95, "low": 0.5, "high": 2.4, "arch": 0, "rows": 1.0, "skip": 0.03, "beams": 0.0, "crown": 2, "trim_w": 0.05, "ac": 0.12, "shops": 0.6, "boards": 0.7, "sash": Color(0.7, 0.74, 0.78), "boxes": 0.06},
	"persia": {"main": BRICK, "arch": 2, "half": 0.42, "skip": 0.18, "crown": 3, "door_arch": 2, "beams": 0.0, "trim": Color(0.25, 0.62, 0.66), "paint": [Color(0.12, 0.5, 0.58), Color(0.16, 0.36, 0.62), Color(0.1, 0.56, 0.5), Color(0.38, 0.25, 0.16)]},
	"silkroad": {"arch": 2, "crown": 3, "door_arch": 2, "boxes": 0.06, "trim": Color(0.3, 0.64, 0.7), "paint": [Color(0.1, 0.48, 0.62), Color(0.14, 0.34, 0.64), Color(0.4, 0.27, 0.17), Color(0.1, 0.56, 0.56)]},
	"mongolia": {"main": PLASTER, "other": CONCRETE, "other_share": 0.5, "arch": 0, "half": 0.5, "skip": 0.08, "beams": 0.0, "roofing": 2, "boards": 0.6, "shops": 0.45},
	# Africa
	"westafrica": {"boards": 0.85, "balcony": "slab", "balconies": 0.18, "laundry": 0.06},
	"southafrica": {"gables": 0.45, "curved": true, "other": BRICK, "other_share": 0.3, "plinth": 0.4, "plinth_mix": 0.0, "grille": 0.3, "balcony": "lace", "balconies": 0.25, "trim_w": 0.12, "shutters": 0.35},
	# South Asia
	"rajasthan": {"main": PLASTER, "other": BLOCKS, "other_share": 0.4, "arch": 2, "half": 0.4, "boxes": 0.32, "box_color": Color(0.9, 0.68, 0.54), "grille": 0.0, "crown": 3, "trim_w": 0.14, "balconies": 0.08, "door_arch": 2, "age": 0.4},
	"delhi": {"other": BRICK, "other_share": 0.35, "ac": 0.2, "laundry": 0.12},
	"mumbai": {"half": 0.65, "balconies": 0.45, "ac": 0.25, "age": 0.9, "laundry": 0.15, "other": CONCRETE, "other_share": 0.4},
	"tamil": {"plinth": 1.1, "crown": 5, "porches": 0.35, "age": 0.35, "roofing": 0},
	"bengal": {"shutters": 0.75, "arch": 1, "age": 0.9, "laundry": 0.14, "balcony": "iron", "vines": 0.15, "crown": 1, "paint": [Color(0.18, 0.42, 0.32), Color(0.24, 0.46, 0.38), Color(0.5, 0.24, 0.16), Color(0.2, 0.36, 0.42)]},
	"pakistan": {"main": BRICK, "arch": 2, "boxes": 0.2, "crown": 3},
	"himalaya": {"main": RUBBLE, "upper": PLASTER, "upper_color": Color(0.94, 0.9, 0.82), "upper_tint": 0.7, "trim": DARK, "trim_w": 0.17, "hood": 1.0, "sash": DARK, "grille": 0.0, "crown": 4, "boxes": 0.12, "balcony": "wood", "balconies": 0.12, "age": 0.3, "roofing": 1, "boards": 0.45},
	"srilanka": {"shutters": 0.3, "arch": 1, "porches": 0.55, "main": PLASTER},
	# East and Southeast Asia
	"beijing": {"main": BRICK, "other": GLAZED, "other_share": 0.35, "half": 0.6, "rows": 3.0, "cols": 3.0, "sash": Color(0.6, 0.16, 0.12), "trim": Color(0.6, 0.18, 0.14), "crown": 3, "grille": 0.0, "ac": 0.18, "upright": 0.15, "paint": [Color(0.62, 0.14, 0.11), Color(0.55, 0.13, 0.1), Color(0.14, 0.42, 0.36), Color(0.6, 0.16, 0.12)]},
	"shanghai": {"other": BRICK, "other_share": 0.35, "laundry": 0.18, "grille": 0.5, "ac": 0.45},
	"hongkong": {"half": 0.85, "ac": 0.6, "laundry": 0.14, "upright": 0.8, "balconies": 0.12, "grille": 0.4, "skip": 0.02},
	"taiwan": {"grille": 0.8, "ac": 0.4, "upright": 0.7, "porches": 0.5, "vines": 0.12},
	"korea": {"main": BRICK, "other": CONCRETE, "other_share": 0.5, "grille": 0.0, "ac": 0.3, "upright": 0.75, "balconies": 0.08},
	"thailand": {"other": BOARDS, "other_share": 0.4, "crown": 4, "upright": 0.15, "balcony": "wood", "balconies": 0.15},
	"vietnam": {"shutters": 0.55, "half": 0.55, "low": 0.3, "high": 2.3, "balcony": "iron", "balconies": 0.55, "flowers": 0.25, "crown": 2, "door_arch": 1, "arch": 1, "ac": 0.2, "boards": 0.8, "porches": 0.05, "bay": 2.4, "paint": [Color(0.16, 0.42, 0.34), Color(0.2, 0.46, 0.4), Color(0.4, 0.26, 0.17), Color(0.16, 0.38, 0.46)]},
	"java": {"other": BOARDS, "other_share": 0.3, "porches": 0.55, "shutters": 0.35},
	"bali": {"main": BRICK, "other": RUBBLE, "other_share": 0.4, "trim": Color(0.7, 0.66, 0.6), "trim_w": 0.18, "hood": 1.0, "crown": 3, "shutters": 0.0, "roofing": 3, "porches": 0.45, "vines": 0.25, "paint": [Color(0.55, 0.3, 0.16), Color(0.7, 0.5, 0.2), Color(0.45, 0.24, 0.14), Color(0.6, 0.38, 0.18)]},
	"manila": {"main": CONCRETE, "grille": 0.7, "laundry": 0.15, "upper": BOARDS, "upper_share": 0.3, "upper_tint": 0.6, "upper_color": Color(0.5, 0.35, 0.25), "roofing": 2, "ac": 0.3, "shutters": 0.1, "boards": 0.8},
	"malaya": {"shutters": 0.9, "arch": 1, "low": 0.35, "high": 2.35, "hood": 0.6, "trim_w": 0.13, "crown": 1, "porches": 0.85, "quoins": 0.5, "upright": 0.15, "bay": 2.3, "half": 0.42},
	"polynesia": {"main": BOARDS, "roofing": 3, "porches": 0.8, "shutters": 0.4, "boards": 0.3},
	"hawaii": {"main": BOARDS, "porches": 0.7, "roofing": 2, "shutters": 0.15, "garages": 0.2, "shops": 0.35, "boards": 0.5, "ac": 0.0, "laundry": 0.0, "age": 0.15, "balcony": "wood", "balconies": 0.2},
	# Australia and New Zealand
	"sydney": {"main": BRICK, "other": PLASTER, "other_share": 0.35, "balcony": "lace", "balconies": 0.7, "porches": 0.4},
	"outback": {"main": METAL, "other": BOARDS, "other_share": 0.4, "porches": 0.95, "garages": 0.15},
	# United States and Canada
	"alaska": {"main": BOARDS, "other": METAL, "other_share": 0.2, "porches": 0.5},
	"cascadia": {"main": BOARDS, "other": BRICK, "other_share": 0.35, "porches": 0.35, "vines": 0.15, "bloom": Color(0.5, 0.65, 0.3)},
	"florida": {"main": PLASTER, "other_share": 0.0, "crown": 5, "trim_w": 0.06, "balcony": "slab", "balconies": 0.2, "garages": 0.12, "awnings": 0.3, "upright": 0.35, "paint": [Color(0.95, 0.5, 0.55), Color(0.3, 0.7, 0.72), Color(0.98, 0.75, 0.4), Color(0.5, 0.65, 0.88)]},
	"nevada": {"main": PLASTER, "beams": 0.1, "half": 0.6, "skip": 0.1, "garages": 0.25, "boards": 0.6, "upright": 0.2, "sash": WHITE},
	"newmexico": {"beams": 1.0, "vines": 0.1, "flowers": 0.1},
	"utah": {"main": BRICK, "other": BLOCKS, "other_share": 0.35},
	"banff": {"main": BOARDS, "other": RUBBLE, "other_share": 0.45, "balcony": "wood", "balconies": 0.4, "flowers": 0.3, "crown": 4, "roofing": 1},
	"prairie": {"main": BOARDS, "other_share": 0.45, "other": BRICK, "porches": 0.4, "cornices": false, "ends": 0.6},
	"texas": {"main": BRICK, "other": BLOCKS, "other_share": 0.4, "porches": 0.6, "arch": 1, "ends": 0.3},
	"midwest": {"arch": 1, "other_share": 0.12},
	"newyork": {"other": BLOCKS, "other_share": 0.25, "escapes": 0.45, "ac": 0.12, "hood": 0.9, "shops": 0.6, "awnings": 0.4, "skip": 0.0},
	"newengland": {"main": BOARDS, "other": BRICK, "other_share": 0.4, "shutters": 0.75, "rows": 3.0, "hood": 0.4, "shops": 0.35, "doors": 0.4, "cornices": false, "paint": [Color(0.14, 0.18, 0.2), Color(0.13, 0.28, 0.22), Color(0.4, 0.13, 0.14), Color(0.15, 0.22, 0.36)]},
	"dixie": {"main": BOARDS, "other": BRICK, "other_share": 0.45, "shutters": 0.6, "porches": 0.65, "flowers": 0.12, "cornices": false},
	"neworleans": {"main": PLASTER, "other": BRICK, "other_share": 0.35, "shutters": 0.95, "low": 0.2, "high": 2.35, "balcony": "lace", "balconies": 0.95, "flowers": 0.35, "age": 0.7, "vines": 0.1, "cornices": false, "paint": [Color(0.12, 0.34, 0.26), Color(0.16, 0.4, 0.4), Color(0.2, 0.28, 0.4), Color(0.5, 0.2, 0.18)]},
	"ontario": {"other_share": 0.2, "gables": 0.0, "bays": true, "porches": 0.35},
	# Latin America
	"yucatan": {"paint": [Color(0.75, 0.45, 0.2), Color(0.3, 0.5, 0.45), Color(0.45, 0.28, 0.18), Color(0.7, 0.3, 0.25)], "age": 0.55, "door_arch": 1},
	"havana": {"age": 1.0, "arch": 1, "low": 0.2, "high": 2.4, "balconies": 0.5, "laundry": 0.14, "porches": 0.5, "crown": 1, "shutters": 0.5},
	"caribbean": {"main": BOARDS, "other": PLASTER, "other_share": 0.4, "shutters": 0.85, "roofing": 2, "porches": 0.6, "grille": 0.0, "plinth": 0.0, "balcony": "wood", "balconies": 0.3},
	"centralamerica": {"porches": 0.35, "age": 0.6},
	"andes": {"main": PLASTER, "other": RUBBLE, "other_share": 0.3, "balcony": "wood", "balconies": 0.35, "box_color": Color(0.16, 0.36, 0.6), "door_arch": 1, "age": 0.5, "paint": [Color(0.14, 0.34, 0.6), Color(0.42, 0.26, 0.16), Color(0.16, 0.4, 0.34), Color(0.18, 0.4, 0.62)]},
	"colombia": {"balcony": "wood", "balconies": 0.5, "flowers": 0.35, "vines": 0.25},
	"lima": {"boxes": 0.4, "box_color": Color(0.36, 0.21, 0.13)},
	"rio": {"other": CONCRETE, "other_share": 0.5, "half": 0.65, "balcony": "slab", "balconies": 0.4, "ac": 0.25, "laundry": 0.08, "shops": 0.45},
	"buenosaires": {"other": BLOCKS, "other_share": 0.5, "balconies": 0.45, "shutters": 0.4, "crown": 1, "grille": 0.2, "shops": 0.45, "low": 0.25},
	"chile": {"main": METAL, "other": PLASTER, "other_share": 0.35, "roofing": 2, "bays": true, "grille": 0.0, "crown": 1},
	# Places with a base above that build in their own way
	"blueridge": {"main": BOARDS, "other": RUBBLE, "other_share": 0.45, "porches": 0.8, "beams": 0.3},
	"bluegrass": {"main": BRICK, "other": BOARDS, "other_share": 0.4, "cornices": true}, "nashville": {"main": BRICK, "other_share": 0.2, "boards": 0.8, "upright": 0.45},
	"delta": {"main": BRICK, "other": BOARDS, "other_share": 0.45, "age": 0.8, "awnings": 0.5}, "lowcountry": {"main": PLASTER, "shutters": 0.95, "porches": 0.75, "balcony": "iron", "balconies": 0.3, "flowers": 0.3},
	"outerbanks": {"main": PLANKS, "other": BOARDS, "porches": 0.85, "shutters": 0.3}, "washington": {"main": BRICK, "other": BLOCKS, "other_share": 0.5, "hood": 0.6, "crown": 1},
	"philadelphia": {"main": BRICK, "shutters": 0.6, "escapes": 0.15, "crown": 1}, "appalachia": {"main": BRICK, "other": BOARDS, "age": 0.75}, "amish": {"main": BOARDS, "other": RUBBLE, "other_share": 0.35, "shutters": 0.3, "boards": 0.05},
	"vermont": {"main": BOARDS, "other": BRICK, "other_share": 0.2, "shutters": 0.9, "roofing": 2, "porches": 0.5}, "maine": {"main": PLANKS, "other": BOARDS, "other_share": 0.5, "shutters": 0.5},
	"capecod": {"main": PLANKS, "other_share": 0.1, "shutters": 0.6, "flowers": 0.35}, "chicago": {"main": BRICK, "other": BLOCKS, "other_share": 0.35, "bays": true, "escapes": 0.3}, "detroit": {"main": BRICK, "age": 0.7, "arch": 1},
	"northwoods": {"main": BOARDS, "other": RUBBLE, "other_share": 0.3, "beams": 0.4}, "dakotas": {"main": BOARDS, "crown": 1, "porches": 0.5}, "oklahoma": {"main": BRICK, "other": BLOCKS, "boards": 0.7},
	"hillcountry": {"main": BLOCKS, "other": RUBBLE, "other_share": 0.5, "roofing": 2, "porches": 0.75}, "gulfcoast": {"main": BOARDS, "shutters": 0.6, "porches": 0.7}, "westtexas": {"main": PLASTER, "other": BRICK, "age": 0.6},
	"route66": {"main": PLASTER, "upright": 0.7, "boards": 0.9, "awnings": 0.4}, "sanjuans": {"main": BOARDS, "other": BRICK, "other_share": 0.4, "crown": 1, "cornices": true}, "montana": {"main": BRICK, "other": BOARDS, "beams": 0.4},
	"wyoming": {"main": PLANKS, "other": BRICK, "porches": 0.9, "boards": 0.7}, "vancouver": {"main": GLAZED, "other": BOARDS, "other_share": 0.5, "half": 0.75}, "napa": {"main": RUBBLE, "other": PLASTER, "vines": 0.4, "arch": 1},
	"palmsprings": {"main": BLOCKS, "other": PLASTER, "half": 0.95, "shutters": 0.0, "garages": 0.35}, "miami": {"main": PLASTER, "crown": 5, "half": 0.7, "upright": 0.5}, "keys": {"main": BOARDS, "shutters": 0.95, "porches": 0.9, "roofing": 2},
	"cajun": {"main": BOARDS, "porches": 0.9, "shutters": 0.8, "roofing": 2}, "newfoundland": {"main": BOARDS, "other_share": 0.0, "shutters": 0.0, "trim_w": 0.16}, "novascotia": {"main": BOARDS, "other": PLANKS, "bays": true},
	"oaxaca": {"main": PLASTER, "grille": 0.8, "flowers": 0.3}, "guatemala": {"main": PLASTER, "roofing": 0, "grille": 0.7, "porches": 0.3}, "jamaica": {"main": BOARDS, "roofing": 2, "shutters": 0.7}, "bahamas": {"main": PLASTER, "shutters": 0.95, "quoins": 0.8},
	"cartagena": {"balcony": "wood", "balconies": 0.75, "flowers": 0.5, "vines": 0.35}, "amazon": {"main": PLANKS, "roofing": 3, "porches": 0.6}, "altiplano": {"main": MUD, "other": BRICK, "other_share": 0.5}, "atacama": {"main": MUD, "roofing": 3, "beams": 0.5},
	"pampas": {"main": BRICK, "other": PLASTER, "grille": 0.6}, "chilelakes": {"main": PLANKS, "other": BOARDS, "roofing": 2, "gables": 0.4}, "bavaria": {"upper": BOARDS, "upper_share": 0.45, "balcony": "wood", "balconies": 0.5, "flowers": 0.6, "shutters": 0.8},
	"blackforest": {"main": PLASTER, "upper": TIMBER, "upper_share": 0.5, "flowers": 0.6, "shutters": 0.6}, "ruhr": {"main": BRICK, "other": CONCRETE, "upper": -1, "age": 0.6}, "hanseatic": {"main": BRICK, "upper": -1, "gables": 0.7, "other_share": 0.2},
	"brittany": {"main": BLOCKS, "other": RUBBLE, "shutters": 0.7, "roofing": 1, "balconies": 0.0}, "normandy": {"main": PLASTER, "upper": TIMBER, "upper_share": 0.85, "balconies": 0.0, "roofing": 1}, "burgundy": {"main": BLOCKS, "shutters": 0.8},
	"alsace": {"upper": TIMBER, "upper_share": 0.95, "flowers": 0.7, "shutters": 0.5}, "puglia": {"main": PLASTER, "arch": 1, "shutters": 0.2, "age": 0.15}, "dalmatia": {"main": BLOCKS, "shutters": 0.9, "quoins": 0.4},
	"transylvania": {"main": PLASTER, "upper": -1, "gables": 0.4, "curved": true, "shutters": 0.6, "age": 0.6}, "andalusia": {"main": PLASTER, "grille": 0.9, "flowers": 0.6, "arch": 1}, "basque": {"upper": TIMBER, "upper_share": 0.6, "main": RUBBLE},
	"fjords": {"main": BOARDS, "gables": 0.7, "other_share": 0.1}, "lofoten": {"main": PLANKS, "other_share": 0.0}, "sweden": {"main": PLANKS, "other": PLASTER, "other_share": 0.35}, "lapland": {"main": BOARDS, "roofing": 2}, "faroe": {"main": PLANKS, "roofing": 3},
	"tbilisi": {"balcony": "wood", "balconies": 0.85, "vines": 0.45, "flowers": 0.2}, "baku": {"main": BLOCKS, "arch": 2, "boxes": 0.3}, "wales": {"main": RUBBLE, "roofing": 1, "other": PLASTER}, "cornwall": {"main": PLASTER, "other": RUBBLE, "roofing": 1},
	"cotswolds": {"main": RUBBLE, "other": BLOCKS, "vines": 0.4, "flowers": 0.35, "roofing": 1}, "yorkshire": {"main": BLOCKS, "other": BRICK, "roofing": 1}, "kent": {"main": BRICK, "other": BOARDS, "other_share": 0.4}, "highlands": {"main": RUBBLE, "other": PLASTER, "roofing": 1},
	"connemara": {"main": PLASTER, "other": RUBBLE, "roofing": 3, "shops": 0.2}, "ethiopia": {"main": MUD, "other": METAL, "other_share": 0.35, "roofing": 2}, "sahel": {"main": MUD, "beams": 0.8, "skip": 0.35}, "zanzibar": {"main": PLASTER, "boxes": 0.3, "door_arch": 2, "arch": 2},
	"zulu": {"main": BRICK, "other": PLASTER, "roofing": 2}, "madagascar": {"main": BRICK, "balcony": "wood", "balconies": 0.5, "roofing": 3}, "petra": {"main": BLOCKS, "arch": 1}, "beirut": {"main": BLOCKS, "arch": 2, "balcony": "iron", "balconies": 0.5},
	"kerala": {"main": PLASTER, "porches": 0.6, "roofing": 0, "beams": 0.5}, "goa": {"main": PLASTER, "shutters": 0.8, "porches": 0.7}, "ladakh": {"main": MUD, "beams": 0.8}, "bhutan": {"main": PLASTER, "boxes": 0.7, "beams": 0.9}, "tibet": {"main": RUBBLE, "trim": DARK, "beams": 0.8},
	"sichuan": {"main": PLANKS, "other": PLASTER, "other_share": 0.5, "balcony": "wood", "balconies": 0.3}, "guilin": {"main": BRICK, "other": PLANKS, "other_share": 0.4}, "harbin": {"main": BRICK, "hood": 0.7, "roofing": 2}, "xinjiang": {"main": MUD, "arch": 2},
	"kyoto": {"main": PLANKS, "other": PLASTER, "other_share": 0.25, "ac": 0.0, "upright": 0.1}, "okinawa": {"main": CONCRETE, "other": PLANKS, "porches": 0.4}, "jeju": {"main": RUBBLE, "other": PLASTER, "roofing": 3}, "halong": {"main": PLASTER, "ac": 0.4},
	"myanmar": {"main": PLANKS, "other": BRICK, "porches": 0.4}, "borneo": {"main": PLANKS, "roofing": 2, "porches": 0.7}, "sumatra": {"main": PLANKS, "gables": 0.5, "roofing": 3}, "singapore": {"shutters": 0.95, "hood": 0.8, "porches": 0.9},
	"queensland": {"main": BOARDS, "porches": 0.95, "roofing": 2, "balcony": "wood", "balconies": 0.4}, "tasmania": {"main": BLOCKS, "other": BOARDS, "roofing": 2}, "barossa": {"main": RUBBLE, "porches": 0.7, "roofing": 2}, "southisland": {"main": RUBBLE, "other": BOARDS, "roofing": 2},
}


## Everything about a style's walls. Places without anything of their own look like their base.
static func of(style: String) -> Dictionary:
	var chain: Array[Dictionary] = []
	var at := style
	while Region.PLACES.has(at):
		if PLACES.has(at):
			chain.push_front(PLACES[at])
		at = Region.PLACES[at]["base"]
	var out := LOOK.duplicate()
	out.merge(PARTS)
	out.merge(KITS.get(at, KITS["europe"]), true)
	for more in chain:
		out.merge(more, true)
	return out


## The shader for a style, with its choices written in as constants.
static func shader(walls: Dictionary) -> Shader:
	var lines := PackedStringArray()
	for key: String in LOOK:
		var value: Variant = walls[key]
		var words := str(value)
		if value is Array:
			words = "vec3[4](%s)" % ", ".join(value.map(_vec))
		elif value is Color:
			words = _vec(value)
		elif value is float:
			words = "%.4f" % value
		lines.append("#define %s %s" % [{"roofing": "ROOF"}.get(key, key.to_upper()), words])
	return Shaders.from_code((load("res://scripts/regional.gdshader") as Shader).code.replace("//DEFINES", "\n".join(lines)))


static func _vec(c: Color) -> String:
	return "vec3(%.3f, %.3f, %.3f)" % [c.r, c.g, c.b]
