class_name MapCode
extends RefCounted
## A custom map as a short piece of text that fits in any chat. It holds only the drawn route, so the other
## phone builds the same track from the same open map.

const MARK := "GEOKART1:"
const MOST := 6000
const LOOKS: Array[String] = ["day", "sunset", "night"]


## "" for tracks that can't be built again.
static func write(track: Dictionary) -> String:
	var recipe: Dictionary = track.get("recipe", {})
	if recipe.is_empty():
		return ""
	var spots: Array = recipe.get("stops", [])
	var drawn := int(recipe["way"]) == MapMaker.Way.DRAW
	if drawn:
		spots = _thin(recipe.get("line", []))
	var out := StreamPeerBuffer.new()
	out.put_u8(int(recipe["way"]))
	out.put_u8(maxi(LOOKS.find(track.get("city", {}).get("look", "day")), 0))
	out.put_utf8_string(String(track["name"]).left(40))
	out.put_u16(spots.size())
	# Billionths of the world, about 4 cm, with only the difference from spot to spot.
	var x := 0
	var y := 0
	for p: Array in spots:
		var nx := int(round(float(p[0]) * 1e9))
		var ny := int(round(float(p[1]) * 1e9))
		out.put_32(nx - x)
		out.put_32(ny - y)
		x = nx
		y = ny
	var packed := out.data_array.compress(FileAccess.COMPRESSION_DEFLATE)
	var whole := PackedByteArray([out.data_array.size() >> 8 & 255, out.data_array.size() & 255])
	whole.append_array(packed)
	return MARK + Marshalls.raw_to_base64(whole).replace("+", "-").replace("/", "_").replace("=", "")


## {"name", "look", "recipe"}, or {} when it isn't a map code. Other words around the code don't matter.
static func read(words: String) -> Dictionary:
	var from := words.find(MARK)
	if from < 0:
		return {}
	var code := ""
	for c in words.substr(from + MARK.length(), MOST * 2):
		if (c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "-" or c == "_":
			code += c
		elif c != "\n" and c != "\r":
			break
	code = code.replace("-", "+").replace("_", "/")
	while code.length() % 4 != 0:
		code += "="
	var whole := Marshalls.base64_to_raw(code)
	if whole.size() < 6:
		return {}
	var plain := whole.slice(2).decompress(whole[0] << 8 | whole[1], FileAccess.COMPRESSION_DEFLATE)
	if plain.size() < 10:
		return {}
	var data := StreamPeerBuffer.new()
	data.data_array = plain
	var way := data.get_u8()
	var look := data.get_u8()
	var long := data.get_32()
	if way > MapMaker.Way.DRAW or look >= LOOKS.size() or long < 0 or long > 200 or data.get_position() + long + 2 > plain.size():
		return {}
	var name := data.get_utf8_string(long).strip_edges().replace("\n", " ").left(40)
	var many := data.get_u16()
	if many < 2 or many > 700 or data.get_position() + many * 8 != plain.size():
		return {}
	var spots := []
	var x := 0
	var y := 0
	for i in many:
		x += data.get_32()
		y += data.get_32()
		if x < 0 or y < 0 or x > 1000000000 or y > 1000000000:
			return {}
		spots.append([x / 1e9, y / 1e9])
	var drawn := way == MapMaker.Way.DRAW
	return {"name": name if name != "" else "SHARED MAP", "look": LOOKS[look], "recipe": {"way": way, "stops": [] if drawn else spots, "line": spots if drawn else []}}


## A drawn line has a point for every twitch of the finger. A few hundred say the same.
static func _thin(line: Array) -> Array:
	var out := []
	var step := maxf(line.size() / 500.0, 1.0)
	var at := 0.0
	while at < line.size() - 1:
		out.append(line[int(at)])
		at += step
	if not line.is_empty():
		out.append(line[-1])
	return out
