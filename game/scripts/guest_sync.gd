class_name GuestSync
extends RefCounted
## A guest's half of a networked race. The guest runs the race slightly ahead of the host, so its own
## steering is instant. Each snapshot from the host replaces its copy of the past, and the ticks since
## then are played again on top. Karts slide to their corrected places instead of jumping.

const INPUT_SIZE := 4
const REPEAT := 12         ## inputs in each message, so losing a few messages costs nothing
const SPARE := 2           ## ticks of input the host should have in hand at the worst moments
const REPEAT_MOST := 60    ## the same after a pause, when the host may be missing more
const PATIENCE := 45       ## ticks to run on without news from the host
const SHARE := 6           ## after a correction, rest this many times as long as it took
const DOUBT := 30          ## steps to wait for better news while the host is guessing what we do
const HURRY := 4           ## extra ticks a step while catching up after a pause
const LOST := 40           ## ticks behind the host that are too many to catch up on
const SLIDE := 12.0        ## m/s. The fastest a kart slides to its place
const SNAP := 7.0          ## meters. A correction this large is shown at once

var race: Race
var me := 0
var tick := 0
var host_tick := 0
var events: Array[Array] = []
var nudges := PackedVector3Array()   ## where to draw each kart, relative to where it is
var turns := PackedFloat32Array()
var corrections := PackedFloat32Array()   ## size of recent corrections to our own kart, for tests
var _mine := {}            ## tick: KartInput
var _others: Array[KartInput] = []
var _fresh := PackedByteArray()
var _margins: Array[int] = []
var _settle := 0
var replays := false       ## the host drives our kart again when our input comes late. Hosts up to 0.2.2 don't
var _lead := 0             ## how far ahead of the news we run when our input gets there in time
var _news := false         ## a snapshot came since the last step
var _got := 0              ## the host had our input up to here
var _doubt := 0
var _guessed := false      ## the newest snapshot was made without our latest input
var _notes: FileAccess     ## development builds only: why our kart was put somewhere else
var _was := {}             ## tick: what we thought our kart was doing, for the notes
var _rest := 0             ## steps to go before there's time for the next correction


func _init(source: Race, seat: int) -> void:
	race = source
	race.follows = true
	me = seat
	nudges.resize(race.karts.size())
	turns.resize(race.karts.size())
	for kart in race.karts:
		_others.append(KartInput.new())
	if OS.get_name() == "Android" and not OS.has_feature("public"):
		if FileAccess.file_exists("user://sync_notes.txt"):
			DirAccess.rename_absolute("user://sync_notes.txt", "user://sync_notes_before.txt")
		_notes = FileAccess.open("user://sync_notes.txt", FileAccess.WRITE)


# --- Inputs on the wire

static func pack(input: KartInput) -> PackedByteArray:
	var out := PackedByteArray([0, 0, 0, 0])
	out.encode_s8(0, roundi(clampf(input.steer, -1.0, 1.0) * 127.0))
	out[1] = roundi(clampf(input.throttle, 0.0, 1.0) * 255.0)
	out[2] = roundi(clampf(input.brake, 0.0, 1.0) * 255.0)
	out[3] = int(input.drift) | int(input.raise) << 1 | int(input.fire) << 2 | (signi(input.aim) + 1) << 3 | clampi(input.launch, 0, 3) << 5
	return out


static func unpack(bytes: PackedByteArray, at := 0) -> KartInput:
	var input := KartInput.new()
	input.steer = maxf(bytes.decode_s8(at) / 127.0, -1.0)
	input.throttle = bytes[at + 1] / 255.0
	input.brake = bytes[at + 2] / 255.0
	input.drift = bool(bytes[at + 3] & 1)
	input.raise = bool(bytes[at + 3] & 2)
	input.fire = bool(bytes[at + 3] & 4)
	input.aim = clampi((bytes[at + 3] >> 3 & 3) - 1, -1, 1)
	input.launch = bytes[at + 3] >> 5 & 3
	return input


## The same input without its button presses, which only count once.
static func held(input: KartInput) -> KartInput:
	var out := KartInput.new()
	out.steer = input.steer
	out.throttle = input.throttle
	out.brake = input.brake
	out.drift = input.drift
	return out


func message() -> PackedByteArray:
	var out := PackedByteArray([0, 0, 0, 0, 0])
	out.encode_u32(0, tick)
	# Everything the host didn't have yet when it last wrote, in case the messages with it were lost.
	for i in clampi(tick - _got + 4, REPEAT, REPEAT_MOST) if _got > 0 else REPEAT:
		if not _mine.has(tick - i):
			break
		out.append_array(pack(_mine[tick - i]))
		out[4] += 1
	return out


# --- Running

## Keeps the newest snapshot until the next step.
func take(bytes: PackedByteArray) -> void:
	if bytes.size() < 12 or bytes.size() > 40000:
		return
	if bytes.decode_u32(0) <= host_tick and host_tick > 0:
		return
	var body := bytes.slice(8).decompress(bytes.decode_u16(6), FileAccess.COMPRESSION_ZSTD)
	if body.size() < race.karts.size() * INPUT_SIZE or body.size() % 4 != 0:
		return
	host_tick = bytes.decode_u32(0)
	_guessed = bytes.decode_s16(4) < 0
	_got = mini(host_tick, host_tick + bytes.decode_s16(4))
	_news = true
	_margins.append(bytes.decode_s16(4))
	_fresh = body


## Runs this frame's ticks. Returns how many there were: usually one, but now and then none or several to
## stay the right distance ahead of the host.
func step(input: KartInput, dt: float) -> int:
	events.clear()
	for i in nudges.size():
		# Large ones take longer, or the slide would look like the leap it's there to hide.
		nudges[i] -= (nudges[i] * (1.0 - exp(-9.0 * dt))).limit_length(SLIDE * dt)
		turns[i] *= exp(-9.0 * dt)
	var before := race.pickups.waits.duplicate()
	# After a pause, get back to the lead we had. Skipping those ticks would leave the host guessing what we did in them.
	if _news and not _guessed:
		# News from during a pause comes all at once and would make it look like we never had a lead, so forget slowly.
		_lead = maxi(tick - host_tick, _lead - 1)
	_news = false
	var behind := host_tick + _lead - tick
	var unsure := replays and (_guessed or tick < host_tick)
	var hurry := unsure and _lead > 0 and behind > 0 and behind < LOST
	if hurry:
		_margins.clear()
	var count := 1 + (mini(behind, HURRY) if hurry else _drift())
	# Catching up takes longer the further behind this phone is, so without a limit a slow one would do little else.
	_rest -= 1
	# Once our input gets there, the host drives our kart again with it, so what it says before that isn't worth following.
	_doubt = _doubt + 1 if unsure else 0
	if not _fresh.is_empty() and _rest <= 0 and (_doubt == 0 or _doubt > DOUBT or behind >= LOST):
		var start := Time.get_ticks_usec()
		_correct(dt)
		_rest = int((Time.get_ticks_usec() - start) / 1e6 * SHARE / dt)
	if tick - host_tick > PATIENCE + SPARE:
		count = 0
	var shown := PackedVector3Array()
	var facing := PackedFloat32Array()
	for i in race.karts.size():
		shown.append(race.karts[i].pos + nudges[i] + race.karts[i].velocity() * dt)
		facing.append(race.karts[i].yaw + turns[i])
	# What was sent is what counts, so use exactly that here too.
	var sent := unpack(pack(input))
	for i in count:
		tick += 1
		_mine[tick] = sent
		_mine.erase(tick - 200)
		_run(dt)
		if _notes:
			_was[tick] = _doing()
			_was.erase(tick - 200)
		events.append_array(race.events.duplicate(true))
		sent = held(sent)
	if _notes and race.karts[me].finish_time <= 0.0 and absi(count - 1) > 1:
		_notes.store_line("%d CAUGHT UP %d ticks, ahead %d lead %d guessed %s slide %.2f m fps %d" % [tick, count - 1, tick - host_tick, _lead, _guessed, shown[me].distance_to(race.karts[me].pos), Engine.get_frames_per_second()])
		_notes.flush()
	if count != 1:
		# Several ticks at once would show as a leap, so slide there instead.
		for i in race.karts.size():
			nudges[i] = shown[i] - race.karts[i].pos
			turns[i] = wrapf(facing[i] - race.karts[i].yaw, -PI, PI)
	race.pickups.changed.clear()
	for i in before.size():
		if (before[i] > 0.0) != (race.pickups.waits[i] > 0.0):
			race.pickups.changed.append(i)
	return count


func _run(dt: float) -> void:
	var inputs := _others.duplicate()
	if race.karts[me].finish_time <= 0.0:
		inputs[me] = _mine.get(tick, _others[me])
	race.step(inputs, dt)


## Ticks to add or drop. Only looks at the worst of several snapshots, because one late message is normal.
func _drift() -> int:
	_settle -= 1
	if _settle > 0 or _margins.size() < 4:
		if _settle > 0:
			_margins.clear()
		return 0
	var worst: int = _margins.min()
	if worst < SPARE:
		_margins.clear()
		_settle = 20
		return mini(SPARE + 1 - worst, 12)
	if _margins.size() >= 16:
		_margins.clear()
		if worst > SPARE + 2:
			_settle = 20
			return -1
	return 0


func _correct(dt: float) -> void:
	var shown: Array[Vector3] = []
	var facing := PackedFloat32Array()
	for i in race.karts.size():
		shown.append(race.karts[i].pos + nudges[i])
		facing.append(race.karts[i].yaw + turns[i])
	var ours := race.karts[me].pos
	var inputs := race.karts.size() * INPUT_SIZE
	var ok := RaceState.read(race, _fresh.slice(inputs).to_float32_array())
	if ok:
		if _notes and _was.has(host_tick) and race.karts[me].finish_time <= 0.0:
			_compare(_was[host_tick], _doing(), unpack(_fresh, me * INPUT_SIZE))
		for i in race.karts.size():
			_others[i] = held(unpack(_fresh, i * INPUT_SIZE))
		var until := tick
		tick = host_tick
		while tick < until:
			tick += 1
			_run(dt)
		if until >= host_tick:
			corrections.append(ours.distance_to(race.karts[me].pos))
			if corrections.size() > 600:
				corrections = corrections.slice(300)
		for i in race.karts.size():
			var slide := nudges[i]
			nudges[i] = shown[i] - race.karts[i].pos
			turns[i] = wrapf(facing[i] - race.karts[i].yaw, -PI, PI)
			# Still sliding from before is fine. Only a large correction means the kart was put somewhere else.
			if nudges[i].distance_to(slide) > SNAP:
				nudges[i] = Vector3.ZERO
				turns[i] = 0.0
	_fresh = PackedByteArray()


func _doing() -> Dictionary:
	var k := race.karts[me]
	return {"side": k.hit.lateral, "dist": k.hit.dist, "yaw": k.yaw, "travel": k.travel, "steer": k.steer, "speed": k.speed, "shove": k.shove.dot(k.hit.right), "drift": k.drift_dir, "hook": k.hook_target, "slick": k.slick_time, "hit": k.hit_time, "coins": k.coins, "air": not k.grounded}


## Writes down the moment the host's version of our kart and ours part ways.
func _compare(ours: Dictionary, theirs: Dictionary, used: KartInput) -> void:
	var off: float = theirs["side"] - ours["side"]
	var mine: KartInput = _mine.get(host_tick)
	var steered := mine.steer if mine else 9.0
	if absf(off) < 0.15 and absf(theirs["shove"] - ours["shove"]) < 0.5 and absf(steered - used.steer) < 0.1:
		return
	var near := []
	for k in race.karts:
		if k.id != me and k.pos.distance_to(race.karts[me].pos) < 12.0:
			near.append([k.id, snappedf(k.pos.distance_to(race.karts[me].pos), 0.1), snappedf(k.hit.lateral - race.karts[me].hit.lateral, 0.1)])
	var changed := ""
	for key: String in ours:
		var a: float = float(ours[key])
		var b: float = float(theirs[key])
		if absf(a - b) > 0.01:
			changed += " %s %.2f>%.2f" % [key, a, b]
	_notes.store_line("%d ahead %d right %.2f steering sent %.2f used %.2f drift %s/%s margin %s fps %d near %s |%s" % [host_tick, tick - host_tick, off, steered, used.steer, mine.drift if mine else "?", used.drift, _margins.slice(-3), Engine.get_frames_per_second(), near, changed])
	_notes.flush()
