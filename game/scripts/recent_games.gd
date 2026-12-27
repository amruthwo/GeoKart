class_name RecentGames
extends RefCounted
## The last few games this player joined. Phones often keep their address, so the same code tends to work again.

const MOST := 3
const SETTINGS := "user://settings.cfg"


## [code, host's name], newest first.
static func all() -> Array:
	var config := ConfigFile.new()
	config.load(SETTINGS)
	var out := []
	var saved: Variant = config.get_value("net", "recent", [])
	for one: Variant in saved if saved is Array else []:
		if one is Array and one.size() == 2 and JoinCode.decode(str(one[0])) != "":
			out.append([str(one[0]), Net.clean_name(one[1])])
	return out.slice(0, MOST)


static func add(code: String, host: String) -> void:
	if JoinCode.decode(code) == "":
		return
	var list := all()
	if not list.is_empty() and list[0] == [code, host]:
		return
	# The same friend can be there twice, such as for their Wi-Fi and their hotspot.
	list = list.filter(func(one: Array) -> bool: return one[0] != code)
	list.push_front([code, host])
	var config := ConfigFile.new()
	config.load(SETTINGS)
	config.set_value("net", "recent", list.slice(0, MOST))
	config.save(SETTINGS)
