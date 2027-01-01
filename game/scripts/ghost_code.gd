class_name GhostCode
extends RefCounted
## A ghost as a short link. Both phones have the track, so it only says how far along the road the car was, and
## how far to the side, twice or so a second. That packs into about a third of the space.

const PAGE := "https://amruthwo.github.io/GeoKart/ghost.html#"
const FORM := 3              ## the first byte. Raise it when this changes, or when roads or driving do, so old ghosts are recognized
const EVERY := 2             ## of a ghost's spots that are kept
const ALONG := 0.4           ## meters
const ASIDE := 0.2
const UP := 0.25
const TURN := 0.1            ## radians
const LONGEST := 60000       ## letters
const OLD := "THAT GHOST WAS MADE WITH AN OLDER GEOKART. ASK FOR A NEW ONE"
const NEW := "THAT WAS MADE WITH A NEWER GEOKART. UPDATE YOURS TO USE IT"


## "" when the ghost can't be sent.
static func write(ghost: Ghost, track: Track) -> String:
	if ghost.track == "" or ghost.spots.size() < 4:
		return ""
	var head := StreamPeerBuffer.new()
	head.put_u8(FORM)
	for words: String in [ghost.track, ghost.name]:
		var bytes := words.to_utf8_buffer().slice(0, 200)
		head.put_u8(bytes.size())
		head.put_data(bytes)
	for v: int in [ghost.length, roundi(ghost.time * 1000.0), ghost.spots.size()]:
		Ghost._put(head, v)
	for v: int in [ghost.weather, ghost.car, ghost.look.get("paint", 0), ghost.look.get("rims", 0), ghost.look.get("graphic", 0)]:
		head.put_u8(v)
	var way := _measure(ghost, track)
	var out := Packer.new()
	_run(out, way)
	var whole := PackedByteArray([0, 0])
	whole.append_array(head.data_array)
	whole.append_array(out.finish())
	whole.encode_u16(0, whole.size())
	whole.append_array(_check(whole))
	return letters(whole)


## Chat apps can leave a dash at the end out of a link, so it ends in a letter that doesn't matter.
static func letters(whole: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(whole).replace("+", "-").replace("/", "_").replace("=", "") + "z"


## The same as digits, which make smaller QR codes: 17 for every 7 bytes.
static func digits(link: String) -> String:
	var whole := _bytes(link.get_slice("#", 1))
	var out := ""
	for i in range(0, whole.size(), 7):
		var n := 0
		for k in 7:
			n = n << 8 | (whole[i + k] if i + k < whole.size() else 0)
		out += str(n).pad_zeros(17)
	return out


## What a code holds, with its size checked, or nothing.
static func _bytes(code: String) -> PackedByteArray:
	var none := PackedByteArray()
	if code.length() < 17:
		return none
	var whole := PackedByteArray()
	if code.left(200).is_valid_int() and not code.contains("-"):
		for i in range(0, code.length() - 16, 17):
			var n := int(code.substr(i, 17))
			for k in 7:
				whole.append(n >> (48 - k * 8) & 255)
	else:
		code = code.replace("-", "+").replace("_", "/")
		var letters := ceili((Marshalls.base64_to_raw(code.left(4)).decode_u16(0) + 2) * 4.0 / 3.0)
		if code.length() < letters:
			return none
		code = code.left(letters)
		while code.length() % 4 != 0:
			code += "="
		whole = Marshalls.base64_to_raw(code)
	var size := whole.decode_u16(0) + 2
	return whole.slice(0, size) if size >= 14 and whole.size() >= size else none


## Finds a ghost in a message or a link, or returns null. It has no spots yet, see fill.
static func read(words: String) -> Ghost:
	return open(_bytes(code_in(words, ["ghost.html#", "geokart://ghost/", "#ghost="])))


## The code after one of these marks, or "".
static func code_in(words: String, marks: Array) -> String:
	var from := -1
	for mark: String in marks:
		if from < 0 and words.contains(mark):
			from = words.find(mark) + mark.length()
	if from < 0:
		return ""
	var code := ""
	for c in words.substr(from, LONGEST):
		if (c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "-" or c == "_":
			code += c
		elif c != "\n" and c != "\r":
			break
	return code


## Whether a whole ghost was made by an older (-1) or a newer (1) version. 0 for this one's, and when it's damaged.
static func age(whole: PackedByteArray, form := FORM) -> int:
	var size := whole.size()
	if size < 14 or whole.decode_u16(0) + 2 != size or _check(whole.slice(0, size - 2)) != whole.slice(size - 2):
		return 0
	return signi(whole[2] - form)


## What to tell whoever opens a link that holds nothing this version can use, or "" when it isn't about versions.
static func old_news(words: String) -> String:
	var how := age(_bytes(code_in(words, ["ghost.html#", "geokart://ghost/", "#ghost="])))
	if how == 0:
		how = age(_bytes(code_in(words, ["map.html#", "geokart://map/", "#map="])), MapCode.FORM)
	return "" if how == 0 else OLD if how < 0 else NEW


static func open(whole: PackedByteArray) -> Ghost:
	var size := whole.size()
	if size < 14 or whole.decode_u16(0) + 2 != size or whole[2] != FORM or _check(whole.slice(0, size - 2)) != whole.slice(size - 2):
		return null
	var data := StreamPeerBuffer.new()
	data.data_array = whole
	data.seek(3)
	var g := Ghost.new()
	var said := []
	for i in 2:
		var long := data.get_u8()
		if long > data.get_available_bytes():
			return null
		said.append(whole.slice(data.get_position(), data.get_position() + long).get_string_from_utf8())
		data.seek(data.get_position() + long)
	g.track = said[0]
	g.name = Net.clean_name(said[1])
	g.length = _number(data)
	g.time = _number(data) / 1000.0
	g.many = _number(data)
	if data.get_available_bytes() < 7:
		return null
	g.weather = data.get_u8()
	g.car = data.get_u8()
	g.look = {"paint": data.get_u8(), "rims": data.get_u8(), "graphic": data.get_u8()}
	g.packed = whole.slice(data.get_position(), size - 2)
	return g if g.fine(g.many) else null


## Works out where the car was. False when the ghost is from a different version of this road.
static func fill(ghost: Ghost, track: Track) -> bool:
	if not ghost.fits(track):
		return false
	var from := Unpacker.new(ghost.packed)
	var way: Array[PackedInt32Array] = []
	var kept := _kept(ghost.many)
	for k in 4:
		var line := PackedInt32Array()
		line.resize(kept)
		way.append(line)
	_run(from, way)
	var turns := _turns(way, track)
	var spots := PackedVector3Array()
	var yaws := PackedFloat32Array()
	for i in ghost.many:
		var k := i / EVERY
		var t := float(i % EVERY) / EVERY
		var place := [0.0, 0.0, 0.0]
		for line in 3:
			var p := way[line]
			place[line] = cubic_interpolate(p[k], p[mini(k + 1, kept - 1)], p[maxi(k - 1, 0)], p[mini(k + 2, kept - 1)], t)
		spots.append(_spot(track, place[0] * ALONG, place[1] * ASIDE, maxf(place[2], 0.0) * UP))
		yaws.append(lerp_angle(turns[k] + way[3][k] * TURN, turns[mini(k + 1, kept - 1)] + way[3][mini(k + 1, kept - 1)] * TURN, t))
	ghost.spots = spots
	ghost.yaws = yaws
	return true


static func _number(data: StreamPeerBuffer) -> int:
	var n := 0
	for shift in range(0, 35, 7):
		var b := data.get_u8() if data.get_available_bytes() > 0 else 0
		n |= (b & 127) << shift
		if b < 128:
			break
	return n >> 1


static func _check(bytes: PackedByteArray) -> PackedByteArray:
	var a := 1
	var b := 0
	for v in bytes:
		a = (a + v) % 251
		b = (b + a) % 251
	return PackedByteArray([a, b])


static func _kept(many: int) -> int:
	return (many + EVERY - 2) / EVERY + 1


## Along the road, to the side, above the ground, and turned away from where it's going: one list of each.
static func _measure(ghost: Ghost, track: Track) -> Array[PackedInt32Array]:
	var way: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	var hit := track.locate(ghost.spots[0])
	var along := hit.dist
	var yaws := PackedFloat32Array()
	var many := ghost.spots.size()
	for i in _kept(many) * EVERY - EVERY + 1:
		var at := ghost.spots[mini(i, many - 1)]
		if i >= many:
			# The last one kept can lie past the end.
			at += (ghost.spots[many - 1] - ghost.spots[many - 2]) * (i - many + 1)
		var now := track.locate(at, hit.index)
		if absf(now.lateral) > track.half_width + 30.0:
			now = track.locate(at)
		along += track.ahead(hit.dist, now.dist)
		hit = now
		if i % EVERY == 0:
			way[0].append(roundi(along / ALONG))
			way[1].append(roundi(now.lateral / ASIDE))
			var up := at.y - now.height
			way[2].append(roundi(up / UP) if up > 0.4 else 0)
			yaws.append(ghost.yaws[mini(i, many - 1)])
	var turns := _turns(way, track)
	for k in yaws.size():
		way[3].append(roundi(wrapf(yaws[k] - turns[k], -PI, PI) / TURN))
	return way


static func _spot(track: Track, along: float, aside: float, up: float) -> Vector3:
	var i := track._index_at(along)
	var j := (i + 1) % track.size()
	var run := Track._flat(track.centers[j] - track.centers[i]).length()
	var t := clampf((track.on_road(along) - track.dists[i]) / run, 0.0, 1.0)
	var bank := lerpf(track.banks[i], track.banks[j], t)
	return track.centers[i].lerp(track.centers[j], t) + track.rights[i].lerp(track.rights[j], t).normalized() * aside + Vector3.UP * (bank * aside + up)


## Which way the car was going, from its places alone, so both phones agree.
static func _turns(way: Array[PackedInt32Array], track: Track) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var many := way[0].size()
	var spots := PackedVector3Array()
	for k in many:
		spots.append(_spot(track, way[0][k] * ALONG, way[1][k] * ASIDE, 0.0))
	for k in many:
		var to := spots[mini(k + 1, many - 1)] - spots[maxi(k - 1, 0)]
		if Vector2(to.x, to.z).length() > 1.5:
			out.append(atan2(-to.x, -to.z))
		elif k > 0:
			out.append(out[-1])
		else:
			var right := track.right_at(way[0][0] * ALONG)
			out.append(atan2(-right.z, right.x))
	return out


## Writes or reads the four lists, depending on what `coder` is. What's kept is the change of pace, or the change.
static func _run(coder: Variant, way: Array[PackedInt32Array]) -> void:
	var last := [0, 0, 0, 0]
	var pace := [0, 0, 0, 0]
	var before := [0, 0, 0, 0]
	for k in way[0].size():
		for line in 4:
			var guess: int = last[line] + (pace[line] if line < 2 else 0)
			var off: int = coder.number(line * 100 + mini(absi(before[line]), 3) * 25, way[line][k] - guess)
			var now := guess + off
			way[line][k] = now
			pace[line] = clampi(now - last[line], -100000, 100000)
			last[line] = clampi(now, -10000000, 10000000)
			before[line] = off


## Counts how often each yes or no came up, so the usual ones take next to no room.
class Odds:
	var _no := PackedInt32Array()
	var _yes := PackedInt32Array()

	func _init() -> void:
		_no.resize(1000)
		_yes.resize(1000)

	func of(which: int) -> int:
		return clampi(((_no[which] * 2 + 1) << 16) / ((_no[which] + _yes[which]) * 2 + 2), 256, 65280)

	func saw(which: int, bit: int) -> void:
		if bit:
			_yes[which] += 1
		else:
			_no[which] += 1
		if _no[which] + _yes[which] > 60:
			_no[which] = (_no[which] + 1) / 2
			_yes[which] = (_yes[which] + 1) / 2

	## A number as yeses and noes: is it 0, is it negative, is it more than 1, more than 2 and so on.
	func number(which: int, value: int) -> int:
		var size := absi(value)
		if bit(which, int(size > 0)) == 0:
			return 0
		var negative := bit(which + 1, int(value < 0))
		var n := 1
		while n < 14 and bit(which + 1 + mini(n, 12), int(size > n)) == 1:
			n += 1
		if n == 14:
			# Rare, such as the very first one.
			var rest := size - 14 + 1
			var long := 0
			while long < 30 and bit(900 + long, int(rest >> (long + 1) > 0)) == 1:
				long += 1
			var got := 1
			for k in range(long - 1, -1, -1):
				got = got << 1 | bit(950, rest >> k & 1)
			n = got - 1 + 14
		return -n if negative else n

	func bit(_which: int, _value: int) -> int:
		return 0


## A range coder, the way LZMA does it.
class Packer extends Odds:
	var _out := PackedByteArray()
	var _low := 0
	var _range := 0xFFFFFFFF
	var _held := 0
	var _waiting := 0
	var _begun := false

	func bit(which: int, value: int) -> int:
		var part := (_range >> 16) * of(which)
		if value:
			_low += part
			_range -= part
		else:
			_range = part
		saw(which, value)
		while _range < 1 << 24:
			_range = _range << 8 & 0xFFFFFFFF
			_shift()
		return value

	func _shift() -> void:
		if _low < 0xFF000000 or _low > 0xFFFFFFFF:
			var carry := _low >> 32
			if _begun:
				_out.append(_held + carry & 255)
			_begun = true
			for i in _waiting:
				_out.append(255 + carry & 255)
			_waiting = 0
			_held = _low >> 24 & 255
		else:
			_waiting += 1
		_low = (_low & 0xFFFFFF) << 8

	func finish() -> PackedByteArray:
		# Any number in the range will do, so take the one with the most zeros at the end. Those needn't be sent.
		_low = (_low + _range - 1) & ~0xFFFFFF
		for i in 5:
			_shift()
		while not _out.is_empty() and _out[-1] == 0:
			_out.resize(_out.size() - 1)
		return _out


class Unpacker extends Odds:
	var _in: PackedByteArray
	var _at := 0
	var _code := 0
	var _range := 0xFFFFFFFF

	func _init(bytes: PackedByteArray) -> void:
		super()
		_in = bytes
		for i in 4:
			_code = _code << 8 | _next()

	func _next() -> int:
		_at += 1
		return _in[_at - 1] if _at <= _in.size() else 0

	func bit(which: int, _value: int) -> int:
		var part := (_range >> 16) * of(which)
		var value := int(_code >= part)
		if value:
			_code -= part
			_range -= part
		else:
			_range = part
		saw(which, value)
		while _range < 1 << 24:
			_range = _range << 8 & 0xFFFFFFFF
			_code = (_code << 8 | _next()) & 0xFFFFFFFF
		return value
