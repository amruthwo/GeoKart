class_name Shop
extends RefCounted
## What coins buy, what's owned, and how each car is dressed. Paint, rims and graphics are bought once
## and work on every car. Upgrades belong to one car.

const SAVE := "user://records.cfg"
const UPGRADE_PRICES: Array[int] = [150, 400, 900, 1800]
## Coins for finishing, by place, before the difficulty bonus.
const PRIZES: Array[int] = [40, 30, 22, 16, 12, 9, 7, 5]
const LEVEL_BONUS: Array[float] = [0.75, 1.0, 1.25, 1.5]
const KINDS: Array[String] = ["paint", "rims", "graphic"]

## The first of each is what the car comes with.
const PAINTS: Array[Dictionary] = [
	{"name": "FACTORY", "price": 0},
	{"name": "TOMATO", "color": Color(0.85, 0.08, 0.05), "price": 0},
	{"name": "OCEAN", "color": Color(0.04, 0.3, 0.85), "price": 0},
	{"name": "SNOW", "color": Color(0.9, 0.91, 0.95), "price": 0},
	{"name": "TAXI", "color": Color(1.0, 0.72, 0.02), "price": 100},
	{"name": "LIME", "color": Color(0.45, 0.85, 0.05), "price": 100},
	{"name": "FOREST", "color": Color(0.04, 0.3, 0.14), "price": 100},
	{"name": "TURQUOISE", "color": Color(0.03, 0.62, 0.62), "price": 100},
	{"name": "SUNSET", "color": Color(1.0, 0.34, 0.04), "price": 150},
	{"name": "BUBBLEGUM", "color": Color(1.0, 0.3, 0.6), "price": 150},
	{"name": "GRAPE", "color": Color(0.36, 0.08, 0.7), "price": 150},
	{"name": "BABY BLUE", "color": Color(0.4, 0.72, 1.0), "price": 150},
	{"name": "MIDNIGHT", "color": Color(0.02, 0.03, 0.09), "price": 250, "metal": 0.4},
	{"name": "STEEL", "color": Color(0.42, 0.46, 0.52), "price": 250, "metal": 0.6},
	{"name": "ROSE GOLD", "color": Color(0.85, 0.42, 0.36), "price": 500, "metal": 0.6},
	{"name": "SOLID GOLD", "color": Color(1.0, 0.62, 0.1), "price": 1200, "metal": 0.7},
]
const RIMS: Array[Dictionary] = [
	{"name": "FACTORY", "price": 0},
	{"name": "BLACKOUT", "color": Color(0.03, 0.03, 0.04), "price": 300},
	{"name": "WHITE", "color": Color(0.95, 0.95, 0.97), "price": 300},
	{"name": "RED HOT", "color": Color(0.9, 0.05, 0.04), "price": 350},
	{"name": "BRONZE", "color": Color(0.55, 0.3, 0.12), "price": 450},
	{"name": "GOLD", "color": Color(1.0, 0.65, 0.12), "price": 600},
	{"name": "NEON PINK", "color": Color(1.0, 0.1, 0.6), "price": 800, "glow": 1.4},
	{"name": "NEON BLUE", "color": Color(0.05, 0.6, 1.0), "price": 800, "glow": 1.4},
]
const GRAPHICS: Array[Dictionary] = [
	{"name": "NONE", "price": 0},
	{"name": "RACING STRIPES", "price": 250},
	{"name": "TWO-TONE", "price": 250},
	{"name": "POLKA DOTS", "price": 350},
	{"name": "CHECKERS", "price": 400},
	{"name": "ZEBRA", "price": 500},
	{"name": "LIGHTNING", "price": 600},
	{"name": "FLAMES", "price": 800},
]

static var bank := 0
static var owned := {}     ## "paint/4": true
static var cars := {}      ## body name: {"paint", "rims", "graphic", "ups"}
static var path := SAVE    ## tests point this elsewhere


static func restore() -> void:
	var config := ConfigFile.new()
	config.load(path)
	bank = config.get_value("coins", "bank", 0)
	owned = config.get_value("garage", "owned", {})
	cars = config.get_value("garage", "cars", {})


static func keep() -> void:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("coins", "bank", bank)
	config.set_value("garage", "owned", owned)
	config.set_value("garage", "cars", cars)
	config.save(path)


static func list(kind: String) -> Array[Dictionary]:
	return {"paint": PAINTS, "rims": RIMS, "graphic": GRAPHICS}[kind]


static func has(kind: String, id: int) -> bool:
	return list(kind)[id]["price"] == 0 or owned.has("%s/%d" % [kind, id])


static func outfit(car: int) -> Dictionary:
	var saved: Dictionary = cars.get(Garage.CARS[car]["body"], {})
	return {"paint": saved.get("paint", 0), "rims": saved.get("rims", 0), "graphic": saved.get("graphic", 0), "ups": saved.get("ups", [0, 0, 0]).duplicate()}


static func wear(car: int, kind: String, id: int) -> void:
	var now := outfit(car)
	now[kind] = id
	cars[Garage.CARS[car]["body"]] = now
	keep()


## Buys something, and puts it on. False when there aren't enough coins.
static func buy(car: int, kind: String, id: int) -> bool:
	if not has(kind, id):
		if bank < int(list(kind)[id]["price"]):
			return false
		bank -= int(list(kind)[id]["price"])
		owned["%s/%d" % [kind, id]] = true
	wear(car, kind, id)
	return true


## The next upgrade's price, or -1 when there are no more.
static func upgrade_price(car: int, stat: int) -> int:
	var done := int(outfit(car)["ups"][stat])
	return UPGRADE_PRICES[done] if done < UPGRADE_PRICES.size() else -1


static func upgrade(car: int, stat: int) -> bool:
	var price := upgrade_price(car, stat)
	if price < 0 or bank < price:
		return false
	bank -= price
	var now := outfit(car)
	now["ups"][stat] += 1
	cars[Garage.CARS[car]["body"]] = now
	keep()
	return true


static func prize(place: int, level: int) -> int:
	return roundi(PRIZES[clampi(place - 1, 0, PRIZES.size() - 1)] * LEVEL_BONUS[level])


## Paints a car model.
static func dress(model: Node3D, car: int, look := {}) -> void:
	var paint: Dictionary = PAINTS[look.get("paint", 0)]
	var color: Color = paint.get("color", Garage.CARS[car]["color"])
	var body := model.find_child("Body", true, false) as MeshInstance3D
	var graphic: int = look.get("graphic", 0)
	for node: String in ["Body", "Cockpit"]:
		var part := model.find_child(node, true, false) as MeshInstance3D
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name != "Paint":
				continue
			if graphic > 0:
				var wrap := ShaderMaterial.new()
				wrap.shader = load("res://scripts/wrap.gdshader")
				wrap.set_shader_parameter("base", color)
				# Whichever stands out more against the paint.
				wrap.set_shader_parameter("second", Color(0.03, 0.03, 0.05) if color.get_luminance() > 0.25 else Color(0.95, 0.95, 0.97))
				wrap.set_shader_parameter("kind", graphic)
				wrap.set_shader_parameter("metal", paint.get("metal", 0.2))
				part.set_surface_override_material(i, wrap)
			else:
				var coat := part.mesh.surface_get_material(i).duplicate() as StandardMaterial3D
				coat.albedo_color = color
				coat.metallic = paint.get("metal", coat.metallic)
				part.set_surface_override_material(i, coat)
	var rims: Dictionary = RIMS[look.get("rims", 0)]
	for name: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var wheel := model.find_child(name, true, false) as MeshInstance3D
		for i in wheel.mesh.get_surface_count():
			var m := wheel.mesh.surface_get_material(i)
			wheel.set_surface_override_material(i, null)
			if rims.has("color") and m.resource_name in ["Chrome", "Silver"]:
				var coat := m.duplicate() as StandardMaterial3D
				coat.albedo_color = rims["color"]
				if rims.has("glow"):
					coat.emission_enabled = true
					coat.emission = rims["color"]
					coat.emission_energy_multiplier = rims["glow"]
				wheel.set_surface_override_material(i, coat)
