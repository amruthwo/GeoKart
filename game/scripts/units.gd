class_name Units
extends RefCounted
## Speeds and distances in the player's units. The game itself always works in meters.

const NAMES: Array[String] = ["METRIC (KM/H)", "IMPERIAL (MPH)"]

static var imperial := usual()


## What people use where the phone is from.
static func usual() -> bool:
	return OS.get_locale().get_slice(".", 0).get_slice("@", 0).right(3).to_upper() in ["_US", "_GB", "_LR", "_MM"]


static func speed(meters_per_second: float) -> float:
	return meters_per_second * (2.237 if imperial else 3.6)


static func speed_name() -> String:
	return "MPH" if imperial else "KM/H"


## Short distances, such as how far off a rival is.
static func near(meters: float) -> String:
	return "%d FT" % int(meters * 3.281) if imperial else "%d M" % int(meters)


## Track lengths.
static func far(meters: float) -> String:
	return "%.1f MI" % (meters / 1609.34) if imperial else "%.1f KM" % (meters / 1000.0)


## What's left of a run: far away in miles or km, then counting down.
static func left(meters: float) -> String:
	return far(meters) if meters >= (1609.34 if imperial else 1000.0) else near(meters)
