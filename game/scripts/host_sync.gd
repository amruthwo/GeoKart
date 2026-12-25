class_name HostSync
extends RefCounted
## The host's half of a networked race. It runs the real race, using each guest's input for the exact
## tick it was made on, and tells guests what happened. Knows nothing about sockets.

const EVERY := 3        ## ticks between snapshots
const SILENT := 90      ## ticks without a word before a CPU takes the wheel
const TOO_EARLY := 120  ## ticks ahead that can't be right

class Seat:
	var waiting := {}               ## tick: KartInput
	var missed := {}                ## ticks that went by before their input came
	var last := KartInput.new()
	var newest := 0
	var heard := 0                  ## when anything last arrived
	var gone := false

var race: Race
var tick := 0
var seats := {}                     ## kart id: Seat
var _late := {}                     ## kart id: a button press that came too late for its own tick


func _init(source: Race, guests: Array[int]) -> void:
	race = source
	for id in guests:
		seats[id] = Seat.new()


## A message from a guest: its newest tick, then inputs counting back from there.
func take(id: int, bytes: PackedByteArray) -> void:
	if not seats.has(id) or bytes.size() < 5 or bytes.size() != 5 + bytes[4] * GuestSync.INPUT_SIZE:
		return
	var seat: Seat = seats[id]
	var newest := bytes.decode_u32(0)
	if newest > tick + TOO_EARLY:
		return
	seat.heard = tick
	seat.newest = maxi(seat.newest, newest)
	for i in bytes[4]:
		var at := newest - i
		var input := GuestSync.unpack(bytes, 5 + i * GuestSync.INPUT_SIZE)
		if at > tick:
			if not seat.waiting.has(at):
				seat.waiting[at] = input
		elif seat.missed.has(at):
			seat.missed.erase(at)
			if input.raise or input.fire:
				_late[id] = input


## True when a CPU should drive this kart for now.
func away(id: int) -> bool:
	var seat: Seat = seats[id]
	return seat.gone or tick - seat.heard > SILENT


## The guest's input for the tick about to run.
func input_for(id: int) -> KartInput:
	var seat: Seat = seats[id]
	var next := tick + 1
	var input := KartInput.new()
	if seat.waiting.has(next):
		input = seat.waiting[next]
		seat.waiting.erase(next)
		seat.last = input
	else:
		# Not here yet. People rarely change what they're doing within a few ticks, so carry on.
		input = GuestSync.held(seat.last)
		seat.missed[next] = true
		seat.missed.erase(next - 120)
	if _late.has(id):
		input.raise = input.raise or _late[id].raise
		input.fire = input.fire or _late[id].fire
		input.launch = maxi(input.launch, _late[id].launch)
		input.aim = _late[id].aim if input.aim == 0 else input.aim
		_late.erase(id)
	return input


func step(inputs: Array[KartInput], dt: float) -> void:
	race.step(inputs, dt)
	tick += 1
	_inputs = inputs


var _inputs: Array[KartInput] = []


func due() -> bool:
	return tick % EVERY == 0


## Everyone's input, then the state of the race. The same for every guest except the first two numbers, so the rest is only built once.
func snapshot() -> PackedByteArray:
	var out := PackedByteArray()
	for input in _inputs:
		out.append_array(GuestSync.pack(input))
	out.append_array(RaceState.write(race).to_byte_array())
	# Packed, it fits in a single Wi-Fi packet. Split in two, losing either half would lose it all.
	var packed := PackedByteArray([0, 0])
	packed.encode_u16(0, out.size())
	packed.append_array(out.compress(FileAccess.COMPRESSION_ZSTD))
	return packed


func address(id: int, body: PackedByteArray) -> PackedByteArray:
	var head := PackedByteArray()
	head.resize(6)
	head.encode_u32(0, tick)
	# How many ticks of input are in hand. Guests use this to run just far enough ahead.
	head.encode_s16(4, clampi((seats[id] as Seat).newest - tick, -9999, 9999))
	head.append_array(body)
	return head
