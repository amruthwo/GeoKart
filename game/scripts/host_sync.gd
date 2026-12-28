class_name HostSync
extends RefCounted
## The host's half of a networked race. It runs the real race, using each guest's input for the exact
## tick it was made on, and tells guests what happened. Knows nothing about sockets.

const EVERY := 3        ## ticks between snapshots
const SILENT := 90      ## ticks without a word before a CPU takes the wheel
const TOO_EARLY := 120  ## ticks ahead that can't be right
const REDO := 45        ## ticks a kart can be driven again when its input comes late
const TOUCHED := 0.6    ## meters. Off by more than this, something else moved the kart, so leave it
const FARTHEST := 6.0   ## meters a kart may be moved by driving it again
const MOVING: Array[StringName] = [&"pos", &"yaw", &"travel", &"speed", &"vertical", &"shove", &"steer", &"drift_dir", &"drift_time", &"boost_time", &"stunt_time", &"stunt_kind", &"stunt_dir", &"stunts", &"pace", &"coins", &"hit_time", &"slick_time", &"red_time", &"grounded", &"on_grass", &"on_dirt", &"braking", &"hit", &"lap", &"lap_time", &"last_lap", &"progress", &"_drift_held", &"_ground", &"_tilt", &"_air", &"_hopping", &"_stunt_pending", &"_pad_window", &"_press_window"]

class Seat:
	var waiting := {}               ## tick: KartInput
	var missed := {}                ## ticks that went by before their input came
	var last := KartInput.new()
	var newest := 0
	var heard := 0                  ## when anything last arrived
	var gone := false
	var before := {}                ## the kart as it was when input first went missing
	var since := 0                  ## the last tick before that
	var used: Array[KartInput] = [] ## what it was driven with from there
	var real := {}                  ## tick: what turned out to be meant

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
			seat.real[at] = input
			if input.raise or input.fire:
				_late[id] = input
	_redo(id)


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
	_dt = dt
	for id: int in nudges:
		nudges[id] *= exp(-9.0 * dt)
		turns[id] *= exp(-9.0 * dt)
	for id: int in seats:
		var seat: Seat = seats[id]
		if seat.before.is_empty() and seat.missed.has(tick + 1):
			seat.since = tick
			seat.before = _movement(race.karts[id])
		if not seat.before.is_empty():
			seat.used.append(inputs[id])
			if seat.used.size() > REDO:
				outcomes["given up"] += 1
				_forget(seat)
	race.step(inputs, dt)
	tick += 1
	_inputs = inputs


var _inputs: Array[KartInput] = []
var _dt := 1.0 / 60.0
var nudges := {}                    ## kart id: where to draw a kart that was just driven again, relative to where it is
var turns := {}
var outcomes := {"driven again": 0, "given up": 0, "touched": 0, "too far": 0}   ## for tests


## A phone that stops for a moment sends its steering late, and by then the kart has gone on with the wheel held
## still. The guest drove on properly, so it would be pushed sideways to where the host has it. Instead, the host
## drives that kart again from there with what was really meant.
func _redo(id: int) -> void:
	var seat: Seat = seats[id]
	if seat.before.is_empty():
		return
	for i in seat.used.size():
		if seat.missed.has(seat.since + 1 + i):
			return
	var kart := race.karts[id]
	var guessed := _drive_again(kart, seat, false)
	var meant := _drive_again(kart, seat, true)
	_forget(seat)
	# A bump, a hit or a hook along the way can't be driven again without everyone else.
	if guessed.pos.distance_to(kart.pos) > TOUCHED or absf(guessed.speed - kart.speed) > 2.0 or guessed.hit_time != kart.hit_time or kart.finish_time > 0.0:
		outcomes["touched"] += 1
		return
	if meant.lap != kart.lap or guessed.lap != kart.lap or meant.pos.distance_to(guessed.pos) > FARTHEST:
		outcomes["too far"] += 1
		return
	outcomes["driven again"] += 1
	var shown: Vector3 = kart.pos + nudges.get(id, Vector3.ZERO)
	var facing: float = kart.yaw + turns.get(id, 0.0)
	for key in MOVING:
		# Only what the steering changed, so a coin or a boost picked up meanwhile stays.
		if key != &"hit" and meant.get(key) != guessed.get(key):
			kart.set(key, meant.get(key))
	kart.hit = race.track.locate(kart.pos, meant.hit.index)
	nudges[id] = shown - kart.pos
	turns[id] = wrapf(facing - kart.yaw, -PI, PI)


func _drive_again(kart: KartSim, seat: Seat, truly: bool) -> KartSim:
	var out := KartSim.new()
	for key: StringName in [&"top_speed", &"accel", &"turn_rate", &"drift_rate", &"grip", &"drift_grip", &"boost_speed", &"weight"]:
		out.set(key, kart.get(key))
	for key in MOVING:
		out.set(key, seat.before[key])
	for i in seat.used.size():
		out.step(seat.real.get(seat.since + 1 + i, seat.used[i]) if truly else seat.used[i], race.track, _dt)
	return out


func _movement(kart: KartSim) -> Dictionary:
	var out := {}
	for key in MOVING:
		out[key] = kart.get(key)
	return out


func _forget(seat: Seat) -> void:
	seat.before = {}
	seat.used.clear()
	seat.real.clear()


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
