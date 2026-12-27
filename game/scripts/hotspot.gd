class_name Hotspot
extends RefCounted
## A hotspot made by this phone, for playing where there's no Wi-Fi. Android only, with the Java in
## android/src built into the app.

## The same every time and only letters, so friends type them once and their phones remember. It isn't much of a
## secret, but there is nothing on this network except the game.
const NAME := "GeoKart"
const PASSWORD := "geokarting"

static var _java: Variant = null
static var _looked := false


static func _helper() -> Variant:
	if not _looked:
		_looked = true
		if OS.get_name() == "Android" and Engine.has_singleton("JavaClassWrapper"):
			_java = Engine.get_singleton("JavaClassWrapper").wrap("io.github.amruthwo.geokart.Hotspot")
	return _java


static func possible() -> bool:
	return _helper() != null


## Android wants a permission first: nearby devices, or location before Android 13. False while it asks.
static func start() -> bool:
	if not possible():
		return false
	var have := OS.get_granted_permissions()
	var needs: Array[String] = ["android.permission.ACCESS_FINE_LOCATION"]
	if int(OS.get_version().get_slice(".", 0)) >= 13:
		needs.append("android.permission.NEARBY_WIFI_DEVICES")
	for need in needs:
		if not need in have:
			OS.request_permissions()
			return false
	if status() in ["on", "starting"]:
		return true
	_helper().start(Engine.get_singleton("AndroidRuntime").getApplicationContext(), NAME, PASSWORD)
	return true


static func stop() -> void:
	if possible() and status() != "off":
		_helper().stop()


## "off", "starting", "on", "denied", "busy" or "failed".
static func status() -> String:
	return str(_helper().status()) if possible() else "off"


static func network() -> String:
	return str(_helper().name()).trim_prefix("\"").trim_suffix("\"")


static func password() -> String:
	return str(_helper().password())


## What phone cameras understand as a Wi-Fi network to join.
static func code() -> String:
	return "WIFI:S:%s;T:WPA;P:%s;;" % [_safe(network()), _safe(password())]


static func _safe(words: String) -> String:
	for c: String in ["\\", ";", ",", ":", "\""]:
		words = words.replace(c, "\\" + c)
	return words
