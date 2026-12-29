class_name Ghost
extends RefCounted
## One lap as it was driven: where the car was, five times a second. It can be raced against, and shared as a
## link, see GhostCode.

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
var many := 0                ## from a link: how many spots are still packed
var packed := PackedByteArray()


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


## Time trials start from the grid. Laps from before that was so could start at full speed.
func rolling() -> bool:
	return spots.size() > 1 and spots[0].distance_to(spots[1]) > 2.0


## Whether everything about it can be true.
func fine(spots_there: int) -> bool:
	if weather > Weather.SNOW or car >= Garage.CARS.size() or look["paint"] >= Shop.PAINTS.size() or look["rims"] >= Shop.RIMS.size() or look["graphic"] >= Shop.GRAPHICS.size():
		return false
	return spots_there >= 2 and spots_there <= MOST and time > 0.0 and time <= spots_there * STEP + 1.0


## A map built again from newer streets can have another road.
func fits(road: Track) -> bool:
	return absf(length - road.lap_length) < maxf(road.lap_length * 0.01, 5.0)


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
	if not g.fine(many):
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
