class_name QrCode
extends RefCounted
## Makes QR codes for up to 106 letters: versions 1 to 5 with the lowest error correction.

const DATA: Array[int] = [19, 34, 55, 80, 108]    ## bytes of data by version
const CHECK: Array[int] = [7, 10, 15, 20, 26]     ## bytes of error correction


## Rows of 0 and 1, or [] when the text is too long.
static func make(text: String) -> Array[PackedByteArray]:
	var bytes := text.to_utf8_buffer()
	var version := 0
	while version < 5 and DATA[version] < bytes.size() + 2:
		version += 1
	if version == 5:
		return []
	# Byte mode, the length, the text, then padding.
	var bits: Array[int] = []
	_push(bits, 4, 4)
	_push(bits, bytes.size(), 8)
	for b in bytes:
		_push(bits, b, 8)
	_push(bits, 0, mini(4, DATA[version] * 8 - bits.size()))
	while bits.size() % 8 != 0:
		bits.append(0)
	var words: Array[int] = []
	for i in range(0, bits.size(), 8):
		var w := 0
		for k in 8:
			w = w << 1 | bits[i + k]
		words.append(w)
	var pad := true
	while words.size() < DATA[version]:
		words.append(0xEC if pad else 0x11)
		pad = not pad
	words.append_array(_correction(words, CHECK[version]))
	bits.clear()
	for w in words:
		_push(bits, w, 8)

	var side := 21 + version * 4
	var grid: Array[PackedByteArray] = []
	var fixed: Array[PackedByteArray] = []
	for i in side:
		var row := PackedByteArray()
		row.resize(side)
		grid.append(row)
		fixed.append(row.duplicate())
	for corner: Vector2i in [Vector2i(3, 3), Vector2i(side - 4, 3), Vector2i(3, side - 4)]:
		for y in range(-4, 5):
			for x in range(-4, 5):
				var at := corner + Vector2i(x, y)
				if at.x >= 0 and at.y >= 0 and at.x < side and at.y < side:
					var ring := maxi(absi(x), absi(y))
					grid[at.y][at.x] = int(ring != 2 and ring != 4)
					fixed[at.y][at.x] = 1
	for i in range(8, side - 8):
		for at: Vector2i in [Vector2i(i, 6), Vector2i(6, i)]:
			grid[at.y][at.x] = int(i % 2 == 0)
			fixed[at.y][at.x] = 1
	if version > 0:
		for y in range(-2, 3):
			for x in range(-2, 3):
				grid[side - 7 + y][side - 7 + x] = int(maxi(absi(x), absi(y)) != 1)
				fixed[side - 7 + y][side - 7 + x] = 1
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
	# The message winds up and down in pairs of columns.
	var next := 0
	var up := true
	var x := side - 1
	while x > 0:
		if x == 6:
			x -= 1
		for i in side:
			var y := side - 1 - i if up else i
			for k in 2:
				if fixed[y][x - k] == 0:
					var bit := bits[next] if next < bits.size() else 0
					next += 1
					grid[y][x - k] = bit ^ int((y + x - k) % 2 == 0)
		up = not up
		x -= 2
	return grid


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


static func _push(bits: Array[int], value: int, many: int) -> void:
	for i in range(many - 1, -1, -1):
		bits.append(value >> i & 1)


static func _times(a: int, b: int) -> int:
	var out := 0
	while b > 0:
		if b & 1:
			out ^= a
		a <<= 1
		if a > 255:
			a ^= 0x11D
		b >>= 1
	return out


static func _correction(words: Array[int], many: int) -> Array[int]:
	var by: Array[int] = [1]
	var root := 1
	for i in many:
		var next: Array[int] = []
		next.resize(by.size() + 1)
		next.fill(0)
		for k in by.size():
			next[k] ^= by[k]
			next[k + 1] ^= _times(by[k], root)
		by = next
		root = _times(root, 2)
	var rest: Array[int] = words.duplicate()
	for i in many:
		rest.append(0)
	for i in words.size():
		var lead: int = rest[i]
		if lead != 0:
			for k in by.size():
				rest[i + k] ^= _times(by[k], lead)
	return rest.slice(words.size())
