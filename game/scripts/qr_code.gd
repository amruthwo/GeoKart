class_name QrCode
extends RefCounted
## Makes QR codes with the lowest error correction, and finds them in pictures again.

## By version, 1 to 40: bytes of error correction in each block, and how many blocks there are.
const CHECK: Array[int] = [7, 10, 15, 20, 26, 18, 20, 24, 30, 18, 20, 24, 26, 30, 22, 24, 28, 30, 28, 28, 28, 28, 30, 30, 26, 28, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30, 30]
const BLOCKS: Array[int] = [1, 1, 1, 1, 1, 2, 2, 2, 2, 4, 4, 4, 4, 4, 6, 6, 6, 6, 7, 8, 8, 9, 9, 10, 12, 12, 12, 13, 14, 15, 16, 17, 18, 19, 19, 20, 21, 22, 24, 25]

static var _exp := PackedInt32Array()
static var _log := PackedInt32Array()


## Rows of 0 and 1, or [] when it's too long. Digits after the text take up less room than letters would.
static func make(text: String, digits := "") -> Array[PackedByteArray]:
	var bytes := text.to_utf8_buffer()
	var version := 0
	var bits: Array[int] = []
	while version < 40:
		version += 1
		var need := 4 + (8 if version < 10 else 16) + bytes.size() * 8
		if digits != "":
			need += 4 + _digits_length(version) + digits.length() / 3 * 10 + [0, 4, 7][digits.length() % 3]
		if need <= _room(version) * 8:
			break
		if version == 40:
			return []
	_push(bits, 4, 4)
	_push(bits, bytes.size(), 8 if version < 10 else 16)
	for b in bytes:
		_push(bits, b, 8)
	if digits != "":
		_push(bits, 1, 4)
		_push(bits, digits.length(), _digits_length(version))
		for i in range(0, digits.length(), 3):
			var three := digits.substr(i, 3)
			_push(bits, int(three), three.length() * 3 + 1)
	var room := _room(version)
	_push(bits, 0, mini(4, room * 8 - bits.size()))
	while bits.size() % 8 != 0:
		bits.append(0)
	var words := PackedByteArray()
	for i in range(0, bits.size(), 8):
		var w := 0
		for k in 8:
			w = w << 1 | bits[i + k]
		words.append(w)
	var pad := true
	while words.size() < room:
		words.append(0xEC if pad else 0x11)
		pad = not pad
	# Long codes are cut into blocks that take turns.
	var many := BLOCKS[version - 1]
	var short := room / many
	var longer := room % many
	var parts: Array[PackedByteArray] = []
	var checks: Array[PackedByteArray] = []
	var at := 0
	for b in many:
		var long := short + int(b >= many - longer)
		parts.append(words.slice(at, at + long))
		checks.append(_correction(parts[-1], CHECK[version - 1]))
		at += long
	bits.clear()
	for i in short + 1:
		for part in parts:
			if i < part.size():
				_push(bits, part[i], 8)
	for i in CHECK[version - 1]:
		for check in checks:
			_push(bits, check[i], 8)
	var made := _frame(version)
	var grid: Array[PackedByteArray] = made[0]
	var next := 0
	for spot in _path(made[1]):
		grid[spot.y][spot.x] = (bits[next] if next < bits.size() else 0) ^ int((spot.y + spot.x) % 2 == 0)
		next += 1
	return grid


static func _digits_length(version: int) -> int:
	return 10 if version < 10 else 12 if version < 27 else 14


## Bytes that fit in a version, error correction included or not.
static func _whole(version: int) -> int:
	var out := (16 * version + 128) * version + 64
	if version > 1:
		var n := version / 7 + 2
		out -= (25 * n - 10) * n - 55
		if version > 6:
			out -= 36
	return out / 8


static func _room(version: int) -> int:
	return _whole(version) - CHECK[version - 1] * BLOCKS[version - 1]


## The parts that are the same in every code of a version, and where they are.
static func _frame(version: int) -> Array:
	var side := 17 + version * 4
	var grid: Array[PackedByteArray] = []
	var fixed: Array[PackedByteArray] = []
	for i in side:
		var row := PackedByteArray()
		row.resize(side)
		grid.append(row)
		fixed.append(row.duplicate())
	for i in range(8, side - 8):
		for at: Vector2i in [Vector2i(i, 6), Vector2i(6, i)]:
			grid[at.y][at.x] = int(i % 2 == 0)
			fixed[at.y][at.x] = 1
	for corner: Vector2i in [Vector2i(3, 3), Vector2i(side - 4, 3), Vector2i(3, side - 4)]:
		for y in range(-4, 5):
			for x in range(-4, 5):
				var at := corner + Vector2i(x, y)
				if at.x >= 0 and at.y >= 0 and at.x < side and at.y < side:
					var ring := maxi(absi(x), absi(y))
					grid[at.y][at.x] = int(ring != 2 and ring != 4)
					fixed[at.y][at.x] = 1
	if version > 1:
		var n := version / 7 + 2
		var step := (version * 8 + n * 3 + 5) / (n * 4 - 4) * 2
		var spots: Array[int] = [6]
		for i in range(n - 2, -1, -1):
			spots.append(side - 7 - i * step)
		for cy in spots:
			for cx in spots:
				if (cx == 6 and cy == 6) or (cx == 6 and cy == side - 7) or (cx == side - 7 and cy == 6):
					continue
				for y in range(-2, 3):
					for x in range(-2, 3):
						grid[cy + y][cx + x] = int(maxi(absi(x), absi(y)) != 1)
						fixed[cy + y][cx + x] = 1
	# What kind of code this is, twice: lowest correction, mask 0.
	const FORMAT := 0b111011111000100
	for i in 15:
		var bit := FORMAT >> i & 1
		var a := Vector2i(8, i if i < 6 else i + 1 if i < 8 else side - 15 + i)
		var b := Vector2i(side - 1 - i if i < 8 else 7 if i == 8 else 14 - i, 8)
		for at: Vector2i in [a, b]:
			grid[at.y][at.x] = bit
			fixed[at.y][at.x] = 1
	grid[side - 8][8] = 1
	fixed[side - 8][8] = 1
	if version > 6:
		var rest := version
		for i in 12:
			rest = rest << 1 ^ (rest >> 11) * 0x1F25
		var said := version << 12 | rest
		for i in 18:
			for at: Vector2i in [Vector2i(side - 11 + i % 3, i / 3), Vector2i(i / 3, side - 11 + i % 3)]:
				grid[at.y][at.x] = said >> i & 1
				fixed[at.y][at.x] = 1
	return [grid, fixed]


## The message winds up and down in pairs of columns.
static func _path(fixed: Array[PackedByteArray]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var side := fixed.size()
	var up := true
	var x := side - 1
	while x > 0:
		if x == 6:
			x -= 1
		for i in side:
			var y := side - 1 - i if up else i
			for k in 2:
				if fixed[y][x - k] == 0:
					out.append(Vector2i(x - k, y))
		up = not up
		x -= 2
	return out


static func draw(on: CanvasItem, grid: Array[PackedByteArray], rect: Rect2) -> void:
	on.draw_rect(rect, Color.WHITE)
	if grid.is_empty():
		return
	# The empty border is part of the code.
	var step := rect.size.x / (grid.size() + 8)
	for y in grid.size():
		for x in grid.size():
			if grid[y][x] == 1:
				on.draw_rect(Rect2(rect.position + Vector2(x + 4, y + 4) * step, Vector2.ONE * (step + 0.5)), Color.BLACK)


## The code as a picture with a dot for each square, and the empty border.
static func picture(grid: Array[PackedByteArray]) -> Image:
	var side := grid.size() + 8
	var out := Image.create_empty(side, side, false, Image.FORMAT_L8)
	out.fill(Color.WHITE)
	for y in grid.size():
		for x in grid.size():
			if grid[y][x] == 1:
				out.set_pixel(x + 4, y + 4, Color.BLACK)
	return out


# --- Reading

## What the code in a picture says, or "". The picture has to be seen straight on, such as a saved one or a
## screenshot, and the code one of ours: phones have cameras for all the others.
static func read(from: Image) -> String:
	var image: Image = from.duplicate()
	if image.is_compressed():
		image.decompress()
	var most := maxi(image.get_width(), image.get_height())
	if most > 2000:
		image.resize(image.get_width() * 2000 / most, image.get_height() * 2000 / most, Image.INTERPOLATE_BILINEAR)
	image.convert(Image.FORMAT_L8)
	var dots := image.get_data()
	var wide := image.get_width()
	var corners := _corners(dots, wide, image.get_height())
	for three: Array in _threes(corners):
		var module: float = three[3]
		var across: Vector2 = three[1] - three[0]
		var guess := roundi(((across.length() + (three[2] - three[0]).length()) / 2.0 / module + 7.0 - 17.0) / 4.0)
		for version: int in [guess, guess - 1, guess + 1, guess - 2, guess + 2]:
			if version < 1 or version > 40:
				continue
			var said := _sample(dots, wide, image.get_height(), three, version)
			if said != "":
				return said
	return ""


## Places that look like the big squares in the corners: dark, light, dark, light and dark, 1:1:3:1:1. Each is
## [middle, size of one square, how often it was seen].
static func _corners(dots: PackedByteArray, wide: int, tall: int) -> Array[Array]:
	var found: Array[Array] = []
	for y in range(0, tall, 2):
		var runs: Array[int] = [0, 0, 0, 0, 0]
		var dark := false
		var from := y * wide
		var since := 0
		for x in wide:
			var now := dots[from + x] < 128
			if now == dark:
				continue
			runs = [runs[1], runs[2], runs[3], runs[4], x - since]
			since = x
			if dark and _alike(runs):
				var middle := x - runs[4] - runs[3] - runs[2] / 2.0
				var up := _upright(dots, wide, tall, int(middle), y)
				if up.y > 0.0:
					var spot := Vector2(middle, up.x)
					var size := (runs[0] + runs[1] + runs[2] + runs[3] + runs[4]) / 7.0
					var known := false
					for f in found:
						if f[0].distance_to(spot) < size * 2.0 and absf(f[1] - size) < size * 0.4:
							f[0] = (f[0] * f[2] + spot) / (f[2] + 1)
							f[1] = (f[1] * f[2] + size) / (f[2] + 1)
							f[2] += 1
							known = true
							break
					if not known:
						found.append([spot, size, 1])
			dark = now
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return found.slice(0, 12)


static func _alike(runs: Array[int]) -> bool:
	var size := (runs[0] + runs[1] + runs[2] + runs[3] + runs[4]) / 7.0
	if size < 1.4 or runs[0] == 0:
		return false
	var off := size * 0.55 + 0.6
	return absf(runs[0] - size) < off and absf(runs[1] - size) < off and absf(runs[2] - size * 3.0) < off * 2.0 and absf(runs[3] - size) < off and absf(runs[4] - size) < off


## The same from top to bottom: [the middle, whether it fits].
static func _upright(dots: PackedByteArray, wide: int, tall: int, x: int, y: int) -> Vector2:
	var runs: Array[int] = [0, 0, 0, 0, 0]
	if dots[y * wide + x] >= 128:
		return Vector2.ZERO
	var top := y
	while top > 0 and dots[(top - 1) * wide + x] < 128:
		top -= 1
	var end := y + 1
	while end < tall and dots[end * wide + x] < 128:
		end += 1
	runs[2] = end - top
	var at := top
	for k: int in [1, 0]:
		while at > 0 and (dots[(at - 1) * wide + x] < 128) == (k == 0) and runs[k] <= runs[2]:
			at -= 1
			runs[k] += 1
	at = end
	for k: int in [3, 4]:
		while at < tall and (dots[at * wide + x] < 128) == (k == 4) and runs[k] <= runs[2]:
			at += 1
			runs[k] += 1
	return Vector2((top + end) / 2.0, 1.0) if _alike(runs) else Vector2.ZERO


## Sets of three that could be the corners of one code, best first: [top left, top right, bottom left, square size].
static func _threes(corners: Array[Array]) -> Array[Array]:
	var out: Array[Array] = []
	for a in corners.size():
		for b in corners.size():
			for c in corners.size():
				if a == b or b == c or a == c:
					continue
				var right: Vector2 = corners[b][0] - corners[a][0]
				var down: Vector2 = corners[c][0] - corners[a][0]
				if right.cross(down) <= 0.0 or right.length() < corners[a][1] * 12.0:
					continue
				var size: float = (corners[a][1] + corners[b][1] + corners[c][1]) / 3.0
				var off := absf(right.length() / down.length() - 1.0) + absf(right.normalized().dot(down.normalized()))
				off += (absf(corners[a][1] - size) + absf(corners[b][1] - size) + absf(corners[c][1] - size)) / size
				if off < 0.7:
					out.append([corners[a][0], corners[b][0], corners[c][0], size, off])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[4] < y[4])
	return out.slice(0, 6)


static func _sample(dots: PackedByteArray, wide: int, tall: int, three: Array, version: int) -> String:
	var side := 17 + version * 4
	var right: Vector2 = (three[1] - three[0]) / (side - 7.0)
	var down: Vector2 = (three[2] - three[0]) / (side - 7.0)
	var from: Vector2 = three[0] - (right + down) * 3.0
	# The dotted line between the corners tells whether the size is right.
	var good := 0
	for i in range(8, side - 8):
		var at := (from + right * i + down * 6.0).round()
		var x := clampi(int(at.x), 0, wide - 1)
		var y := clampi(int(at.y), 0, tall - 1)
		good += int((dots[y * wide + x] < 128) == (i % 2 == 0))
	if good < (side - 16) * 0.85:
		return ""
	var words := PackedByteArray()
	var word := 0
	var many := 0
	for spot in _path(_frame(version)[1]):
		var at := from + right * spot.x + down * spot.y
		var x := clampi(roundi(at.x), 1, wide - 2)
		var y := clampi(roundi(at.y), 1, tall - 2)
		var i := y * wide + x
		var light := dots[i] * 2 + dots[i - 1] + dots[i + 1] + dots[i - wide] + dots[i + wide]
		word = word << 1 | (int(light < 768) ^ int((spot.x + spot.y) % 2 == 0))
		many += 1
		if many % 8 == 0:
			words.append(word & 255)
			word = 0
	return _understand(words, version)


static func _understand(words: PackedByteArray, version: int) -> String:
	var many := BLOCKS[version - 1]
	var check := CHECK[version - 1]
	var room := _room(version)
	var short := room / many
	var longer := room % many
	var parts: Array[PackedByteArray] = []
	for b in many:
		parts.append(PackedByteArray())
	var at := 0
	for i in short + 1:
		for b in many:
			if i < short or b >= many - longer:
				parts[b].append(words[at])
				at += 1
	for i in check:
		for b in many:
			parts[b].append(words[at])
			at += 1
	var data := PackedByteArray()
	for part in parts:
		if not _mend(part, check):
			return ""
		data.append_array(part.slice(0, part.size() - check))
	var out := ""
	var bit := 0
	while bit + 4 <= data.size() * 8:
		var kind := _pull(data, bit, 4)
		bit += 4
		if kind == 4:
			var size := 8 if version < 10 else 16
			var long := _pull(data, bit, size)
			bit += size
			if bit + long * 8 > data.size() * 8:
				return ""
			var bytes := PackedByteArray()
			for i in long:
				bytes.append(_pull(data, bit, 8))
				bit += 8
			out += bytes.get_string_from_utf8()
		elif kind == 1:
			var size := _digits_length(version)
			var long := _pull(data, bit, size)
			bit += size
			while long > 0:
				var few := mini(long, 3)
				if bit + few * 3 + 1 > data.size() * 8:
					return ""
				out += str(_pull(data, bit, few * 3 + 1)).pad_zeros(few)
				bit += few * 3 + 1
				long -= few
		else:
			break
	return out


static func _pull(data: PackedByteArray, from: int, many: int) -> int:
	var out := 0
	for i in range(from, from + many):
		out = out << 1 | ((data[i >> 3] >> (7 - (i & 7)) & 1) if i >> 3 < data.size() else 0)
	return out


## Puts bytes right that were read wrong. False when there are too many of them.
static func _mend(part: PackedByteArray, check: int) -> bool:
	_tables()
	var signs := PackedInt32Array()
	var clean := true
	for i in check:
		var sum := 0
		for b in part:
			sum = b if sum == 0 else _exp[_log[sum] + i] ^ b
		signs.append(sum)
		clean = clean and sum == 0
	if clean:
		return true
	# Berlekamp and Massey's way to find where the wrong ones are.
	var where: Array[int] = [1]
	var old: Array[int] = [1]
	var wrong := 0
	var gap := 1
	var before := 1
	for n in check:
		var off := signs[n]
		for i in range(1, wrong + 1):
			if i < where.size():
				off ^= _times(where[i], signs[n - i])
		if off == 0:
			gap += 1
			continue
		var next := where.duplicate()
		var by := _times(off, _exp[255 - _log[before]])
		while next.size() < old.size() + gap:
			next.append(0)
		for i in old.size():
			next[i + gap] ^= _times(by, old[i])
		if wrong * 2 <= n:
			old = where
			before = off
			wrong = n + 1 - wrong
			gap = 1
		else:
			gap += 1
		where = next
	if wrong * 2 > check:
		return false
	var spots: Array[int] = []
	for i in part.size():
		var sum := 0
		for k in where.size():
			if where[k] != 0:
				sum ^= _exp[(_log[where[k]] + k * (255 - i % 255)) % 255]
		if sum == 0:
			spots.append(i)
	if spots.size() != wrong:
		return false
	# Forney's way to find by how much.
	var over: Array[int] = []
	for i in check:
		var sum := 0
		for k in mini(i + 1, where.size()):
			sum ^= _times(where[k], signs[i - k])
		over.append(sum)
	for i in spots:
		var back := (255 - i % 255) % 255
		var top := 0
		for k in check:
			if over[k] != 0:
				top ^= _exp[(_log[over[k]] + k * back) % 255]
		var bottom := 0
		for k in range(1, where.size(), 2):
			if where[k] != 0:
				bottom ^= _exp[(_log[where[k]] + (k - 1) * back) % 255]
		if bottom == 0:
			return false
		part[part.size() - 1 - i] ^= _times(_times(top, _exp[255 - _log[bottom]]), _exp[i % 255])
	return true


static func _push(bits: Array[int], value: int, many: int) -> void:
	for i in range(many - 1, -1, -1):
		bits.append(value >> i & 1)


static func _tables() -> void:
	if not _exp.is_empty():
		return
	_exp.resize(512)
	_log.resize(256)
	var v := 1
	for i in 512:
		_exp[i] = v
		if i < 255:
			_log[v] = i
		v = v << 1 ^ (0x11D if v > 127 else 0)


static func _times(a: int, b: int) -> int:
	return 0 if a == 0 or b == 0 else _exp[_log[a] + _log[b]]


static func _correction(words: PackedByteArray, many: int) -> PackedByteArray:
	_tables()
	var by: Array[int] = [1]
	for i in many:
		var next: Array[int] = []
		next.resize(by.size() + 1)
		next.fill(0)
		for k in by.size():
			next[k] ^= by[k]
			next[k + 1] ^= _times(by[k], _exp[i])
		by = next
	var rest := words.duplicate()
	rest.resize(words.size() + many)
	for i in words.size():
		var lead := rest[i]
		if lead != 0:
			for k in by.size():
				rest[i + k] ^= _times(by[k], lead)
	return rest.slice(words.size())
