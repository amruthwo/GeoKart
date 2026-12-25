class_name JoinCode
extends RefCounted
## Turns a host's address on the local network into six letters and digits, and back. Look-alikes such as
## O and 0 are left out, and a mistyped code is almost always noticed.

const LETTERS := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
const LENGTH := 6
const MASK := (1 << 30) - 1
const MIX := 0x2545F491        ## odd, so multiplying by it can be undone
## The address ranges set aside for private networks: [first address, how many bits vary].
const RANGES: Array[Array] = [[0xC0A80000, 16], [0xAC100000, 20], [0x0A000000, 24]]


## "" for an address that isn't on a private network.
static func encode(address: String) -> String:
	var value := _number(address)
	var from := 0
	for r in RANGES:
		var many := 1 << int(r[1])
		if value >= r[0] and value < r[0] + many:
			return _write(from + value - int(r[0]))
		from += many
	return ""


static func _write(at: int) -> String:
	var mixed := (at << 5 | _check(at)) * MIX & MASK
	var out := ""
	for i in LENGTH:
		out = LETTERS[mixed & 31] + out
		mixed >>= 5
	return out


## A code for a hotspot, made up before its address is known. These use the numbers left over once every
## private address has one, so they never clash with a code made from an address.
static func room() -> String:
	return _write(randi_range(_taken(), (1 << 25) - 1))


static func is_room(code: String) -> bool:
	var at := _read(code)
	return at >= _taken()


static func _taken() -> int:
	return RANGES.reduce(func(sum: int, r: Array) -> int: return sum + (1 << int(r[1])), 0)


## The number in a code, or -1 when it can't be right.
static func _read(code: String) -> int:
	code = tidy(code)
	if code.length() != LENGTH:
		return -1
	var mixed := 0
	for c in code:
		mixed = mixed << 5 | LETTERS.find(c)
	var plain := mixed * _undo() & MASK
	return plain >> 5 if plain & 31 == _check(plain >> 5) else -1


## "" when the code can't be right, or belongs to a hotspot.
static func decode(code: String) -> String:
	var at := _read(code)
	if at < 0:
		return ""
	for r in RANGES:
		var many := 1 << int(r[1])
		if at < many:
			var value := int(r[0]) + at
			return "%d.%d.%d.%d" % [value >> 24 & 255, value >> 16 & 255, value >> 8 & 255, value & 255]
		at -= many
	return ""


## Capitals only, without spaces or letters that codes never use.
static func tidy(typed: String) -> String:
	var out := ""
	for c in typed.to_upper():
		if c in LETTERS:
			out += c
	return out.left(LENGTH)


static func _check(value: int) -> int:
	return (value ^ value >> 5 ^ value >> 10 ^ value >> 15 ^ value >> 20) * 11 + 7 & 31


static func _undo() -> int:
	# Each round doubles how many bits of the inverse are right.
	var x := 1
	for i in 5:
		x = x * (2 - MIX * x) & MASK
	return x


static func _number(address: String) -> int:
	var parts := address.split(".")
	if parts.size() != 4:
		return -1
	var value := 0
	for p in parts:
		if not p.is_valid_int() or int(p) < 0 or int(p) > 255:
			return -1
		value = value << 8 | int(p)
	return value


## This device's address on the local network, or "". A hotspot this phone runs comes before the Wi-Fi it's
## joined to, and mobile data never counts.
static func here() -> String:
	var best := ""
	var top := -1
	for link in IP.get_local_interfaces():
		var name: String = String(link["name"]).to_lower()
		var score := 1
		if name.begins_with("rmnet") or name.begins_with("ccmni") or name.begins_with("tun") or name.begins_with("lo") or name.begins_with("docker") or name.begins_with("virbr") or name.begins_with("wg") or name.begins_with("dummy") or name.begins_with("veth") or name.begins_with("pdp"):
			continue
		if name.begins_with("ap") or name.begins_with("swlan") or name.begins_with("softap") or name.begins_with("p2p") or name.begins_with("wlan1"):
			score = 4
		elif name.begins_with("wl"):
			score = 3
		elif name.begins_with("en") or name.begins_with("eth"):
			score = 2
		for address: String in link["addresses"]:
			if score > top and encode(address) != "":
				top = score
				best = address
	return best
