class_name Ghost
extends RefCounted
## One lap as it was driven: where the car was, five times a second. It can be raced against, and shared as text.

const MARK := "GEOGHOST1:"
const STEP := 0.2
const MOST := 6000           ## samples, 20 minutes
const FINE := 10.0           ## parts of a meter that are kept

var track := ""              ## which road this was, see Records.road_key
var length := 0              ## and how long that road was, in meters
var weather := 0
var time := 0.0
var name := ""
var car := 0
var look := {}
var spots := PackedVector3Array()
var yaws := PackedFloat32Array()


## Called every step of the lap.
func note(kart: KartSim) -> void:
	if spots.size() < MOST and kart.lap_time >= spots.size() * STEP - 0.001:
		spots.append(kart.pos)
		yaws.append(kart.yaw)


## Where the car was this many seconds into the lap, or null once it's done.
func at(seconds: float) -> Variant:
	var k := seconds / STEP
	var i := int(k)
	if spots.size() < 2 or i >= spots.size() - 1 or seconds > time:
		return null
	var before := spots[maxi(i - 1, 0)]
	var after := spots[mini(i + 2, spots.size() - 1)]
	return [spots[i].cubic_interpolate(spots[i + 1], before, after, k - i), lerp_angle(yaws[i], yaws[i + 1], k - i)]


func to_bytes() -> PackedByteArray:
	var out := StreamPeerBuffer.new()
	out.put_utf8_string(track)
	out.put_utf8_string(name)
	out.put_u32(length)
	out.put_u8(weather)
	out.put_u32(roundi(time * 1000.0))
	for v: int in [car, look.get("paint", 0), look.get("rims", 0), look.get("graphic", 0)]:
		out.put_u8(v)
	out.put_u16(spots.size())
	# A car mostly keeps going the way it was, so what's kept is how far each spot is from where that leads.
	# These are small numbers, which pack well.
	for axis in 4:
		var last := 0
		var pace := 0
		for i in spots.size():
			var now := roundi(yaws[i] / TAU * 256.0) if axis == 3 else roundi(spots[i][axis] * FINE)
			var step := now - last
			if axis == 3:
				step = wrapi(step, -128, 128)
				now = last + step
			_put(out, step - pace)
			pace = step
			last = now
	return out.data_array


static func _put(out: StreamPeerBuffer, value: int) -> void:
	var n := value * 2 if value >= 0 else -value * 2 - 1
	while n > 127:
		out.put_u8(n & 127 | 128)
		n >>= 7
	out.put_u8(n)


static func from_bytes(bytes: PackedByteArray) -> Ghost:
	var data := StreamPeerBuffer.new()
	data.data_array = bytes
	var g := Ghost.new()
	var words := []
	for most: int in [80, 160]:
		if data.get_available_bytes() < 4:
			return null
		var long := data.get_32()
		if long < 0 or long > most or long > data.get_available_bytes():
			return null
		words.append(data.get_utf8_string(long) if long > 0 else "")
	if data.get_available_bytes() < 15:
		return null
	g.track = words[0]
	g.name = Net.clean_name(words[1])
	g.length = data.get_u32()
	g.weather = data.get_u8()
	g.time = data.get_u32() / 1000.0
	g.car = data.get_u8()
	g.look = {"paint": data.get_u8(), "rims": data.get_u8(), "graphic": data.get_u8()}
	var many := data.get_u16()
	if g.weather > Weather.SNOW or g.car >= Garage.CARS.size() or g.look["paint"] >= Shop.PAINTS.size() or g.look["rims"] >= Shop.RIMS.size() or g.look["graphic"] >= Shop.GRAPHICS.size():
		return null
	if many < 2 or many > MOST or g.time <= 0.0 or g.time > many * STEP + 1.0:
		return null
	var spots := PackedVector3Array()
	var yaws := PackedFloat32Array()
	spots.resize(many)
	yaws.resize(many)
	for axis in 4:
		var last := 0
		var pace := 0
		for i in many:
			var n := 0
			var shift := 0
			while true:
				if data.get_available_bytes() < 1 or shift > 28:
					return null
				var b := data.get_u8()
				n |= (b & 127) << shift
				shift += 7
				if b < 128:
					break
			pace += (n >> 1) if n % 2 == 0 else -(n >> 1) - 1
			last += pace
			if absi(last) > 1000000:
				return null
			if axis == 3:
				yaws[i] = last / 256.0 * TAU
			else:
				spots[i][axis] = last / FINE
	g.spots = spots
	g.yaws = yaws
	return g


## The text to send a friend.
func code() -> String:
	var plain := to_bytes()
	var whole := PackedByteArray([plain.size() >> 16 & 255, plain.size() >> 8 & 255, plain.size() & 255])
	whole.append_array(plain.compress(FileAccess.COMPRESSION_DEFLATE))
	return MARK + Marshalls.raw_to_base64(whole).replace("+", "-").replace("/", "_").replace("=", "")


## Reads a ghost out of a message, or null. Other words around it don't matter.
static func read(words: String) -> Ghost:
	var from := words.find(MARK)
	if from < 0:
		return null
	var tail := words.substr(from + MARK.length(), 90000).replace("\n", "").replace("\r", "")
	var end := 0
	while end < tail.length() and (tail[end] == "-" or tail[end] == "_" or (tail.unicode_at(end) < 128 and tail[end].is_valid_identifier()) or tail[end].is_valid_int()):
		end += 1
	var base := tail.left(end).replace("-", "+").replace("_", "/")
	while base.length() % 4 != 0:
		base += "="
	var whole := Marshalls.base64_to_raw(base)
	if whole.size() < 8:
		return null
	var size := whole[0] << 16 | whole[1] << 8 | whole[2]
	if size < 30 or size > MOST * 12:
		return null
	var plain := whole.slice(3).decompress(size, FileAccess.COMPRESSION_DEFLATE)
	return from_bytes(plain) if plain.size() == size else null
