class_name Net
extends Node
## Local multiplayer: finding games, the lobby, sharing tracks, and carrying race messages. The host's
## phone is the server and nothing leaves the local network. Lives outside the scene, so it survives
## loading a track.

signal changed              ## the lobby looks different
signal started              ## load the track and get on the grid
signal go(delay: float)     ## everyone's ready
signal lobby_opened         ## the race is over for everyone
signal ended(why: String)   ## no longer connected

enum Role { OFF, JOINING, HOST, GUEST }

const VERSION := 1          ## raise this when messages, tracks or physics change
const PORT := 24642
const FIND_PORT := 24643
const SEATS := 8
const HELLO := "GEOKART?"
const CHUNK := 24000        ## bytes of a track in each message
const MOST_TRACK := 48000000
const MOST_PACKED := 16000000
const LOAD_TIME := 60.0     ## seconds before starting without someone
const SHARED := "user://shared/"
const NAMES_A: Array[String] = ["TURBO", "CAPTAIN", "SPICY", "DIZZY", "MEGA", "SNEAKY", "COSMIC", "LUCKY", "RUSTY", "FUZZY"]
const NAMES_B: Array[String] = ["TACO", "NOODLE", "WAFFLE", "GECKO", "PICKLE", "BISCUIT", "MANGO", "BADGER", "PRETZEL", "DUMPLING"]
const TAG_CONTROL := 1
const TAG_RACE := 2
const TAG_TRACK := 3

static var _shared: Net

var role := Role.OFF
var players: Array[Dictionary] = []   ## host first: {"id", "name", "car", "paint", "rims", "graphic", "ups", "seat", "loaded", "done"}
var rules := {"track": "", "track_name": "", "laps": 1, "level": 1, "rivals": true, "upgrades": true, "busy": false}
var race := {}                        ## the race being run: {"cars", "looks", "names", "ups", "seat", "seed", "people", ...}
var me := {}                          ## this player's own entry
var found := {}                       ## nearby games, by address: {"name", "players", "racing", "seen"}
var racing := false
var share := 1.0                      ## how much of the track has arrived
var port := PORT
var _peer: ENetMultiplayerPeer
var _finder: PacketPeerUDP
var _answer: PacketPeerUDP
var _ask_wait := 0.0
var _join_wait := 0.0
var _load_wait := 0.0
var _track_bytes := PackedByteArray() ## host: the shared track, packed. Guest: what has come so far
var _track_size := 0
var _track_hash := ""
var _sending := {}                    ## host: peer id: how many bytes it has been sent
var _locks: Array = []


static func shared(tree: SceneTree) -> Net:
	if _shared == null:
		_shared = Net.new()
		_shared.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child.call_deferred(_shared)
	return _shared


## The running game, if there is one.
static func now() -> Net:
	return _shared if _shared and _shared.role in [Role.HOST, Role.GUEST] else null


static func random_name() -> String:
	return NAMES_A.pick_random() + " " + NAMES_B.pick_random()


static func clean_name(typed: Variant) -> String:
	var out := ""
	for c in str(typed).to_upper():
		if (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c in " -!?":
			out += c
	return out.strip_edges().left(16)


# --- Starting and stopping

func host(entry: Dictionary) -> bool:
	leave("")
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_server(port, SEATS - 1, 3) != OK:
		_peer = null
		return false
	role = Role.HOST
	me = tidy_player(entry)
	me["id"] = 1
	players = [me]
	_peer.peer_disconnected.connect(_on_left)
	_answer = PacketPeerUDP.new()
	if _answer.bind(FIND_PORT) != OK:
		_answer = null      # Codes still work.
	stop_looking()
	_hold_radio(true)
	changed.emit()
	return true


func join(address: String, entry: Dictionary) -> bool:
	leave("")
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(address, port, 3) != OK:
		_peer = null
		return false
	role = Role.JOINING
	me = tidy_player(entry)
	_join_wait = 6.0
	_peer.peer_connected.connect(func(id: int) -> void:
		_patience(id)
		_tell(id, ["hello", VERSION, me]))
	_peer.peer_disconnected.connect(func(_id: int) -> void: leave("THE HOST LEFT" if role == Role.GUEST else "COULDN'T JOIN THAT GAME"))
	_hold_radio(true)
	changed.emit()
	return true


## Ends the session. With a reason, the game tells the player why.
func leave(why := "") -> void:
	if role == Role.OFF:
		return
	if role == Role.HOST:
		_tell_all(["bye", "THE HOST LEFT"])
	if _peer and _peer.host:
		_peer.host.flush()
	_peer.close()
	_peer = null
	if _answer:
		_answer.close()
		_answer = null
	role = Role.OFF
	racing = false
	players.clear()
	race = {}
	_sending.clear()
	_track_bytes = PackedByteArray()
	_track_hash = ""
	share = 1.0
	_hold_radio(false)
	ended.emit(why)


## Drops a silent connection after a few seconds instead of half a minute.
## Building a big track can keep a phone busy for longer than that, so loading gets more time.
func _patience(id: int, loading := false) -> void:
	var link := _peer.get_peer(id)
	if link:
		link.set_timeout(64 if loading else 16, 45000 if loading else 5000, 60000 if loading else 9000)


## Android saves power by ignoring broadcasts and dozing between messages. This asks it not to.
func _hold_radio(on: bool) -> void:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return
	if not on:
		for lock: Variant in _locks:
			lock.release()
		_locks.clear()
		return
	if not _locks.is_empty():
		return
	var context: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var wifi: Variant = context.getSystemService("wifi") if context else null
	if wifi == null:
		return
	for lock: Variant in [wifi.createMulticastLock("geokart"), wifi.createWifiLock(4, "geokart")]:
		if lock:
			lock.acquire()
			_locks.append(lock)


# --- Nearby games

func look() -> void:
	if _finder:
		return
	found.clear()
	_finder = PacketPeerUDP.new()
	_finder.set_broadcast_enabled(true)
	if _finder.bind(0) != OK:
		_finder = null
	_ask_wait = 0.0


func stop_looking() -> void:
	if _finder:
		_finder.close()
		_finder = null
	found.clear()


func _find(dt: float) -> void:
	_ask_wait -= dt
	if _ask_wait <= 0.0:
		_ask_wait = 1.0
		var places := {"255.255.255.255": true}
		var here := JoinCode.here()
		if here != "":
			places[here.get_slice(".", 0) + "." + here.get_slice(".", 1) + "." + here.get_slice(".", 2) + ".255"] = true
		for place: String in places:
			_finder.set_dest_address(place, FIND_PORT)
			_finder.put_packet(HELLO.to_ascii_buffer())
	var before := found.keys()
	for i in mini(_finder.get_available_packet_count(), 32):
		var bytes := _finder.get_packet()
		var from := _finder.get_packet_ip()
		if bytes.size() > 200 or from == "":
			continue
		var said: Variant = bytes_to_var(bytes)
		if said is Array and said.size() == 5 and said[0] is String and said[0] == "GEOKART!" and said[1] is int and said[2] is String and said[3] is int and said[4] is bool:
			found[from] = {"version": said[1], "name": clean_name(said[2]), "players": clampi(said[3], 1, SEATS), "racing": said[4], "seen": Time.get_ticks_msec()}
	for from: String in found.keys():
		if Time.get_ticks_msec() - int(found[from]["seen"]) > 3500:
			found.erase(from)
	if found.keys() != before:
		changed.emit()


func _reply() -> void:
	for i in mini(_answer.get_available_packet_count(), 32):
		var bytes := _answer.get_packet()
		if bytes == HELLO.to_ascii_buffer():
			_answer.set_dest_address(_answer.get_packet_ip(), _answer.get_packet_port())
			_answer.put_packet(var_to_bytes(["GEOKART!", VERSION, me["name"], players.size(), racing]))


# --- Messages

func _tell(id: int, what: Array) -> void:
	_put(id, TAG_CONTROL, var_to_bytes(what), true, 0)


func _tell_all(what: Array) -> void:
	for p in players:
		if p["id"] != 1:
			_tell(p["id"], what)


func _put(id: int, tag: int, body: PackedByteArray, sure: bool, lane: int) -> void:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if role == Role.HOST and _peer.get_peer(id) == null:
		return
	var out := PackedByteArray([tag])
	out.append_array(body)
	_peer.set_target_peer(id)
	_peer.transfer_channel = lane
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if sure else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_peer.put_packet(out)


signal race_message(seat: int, bytes: PackedByteArray)
signal race_events(list: Array)


## Guests send their driving to the host; the host sends snapshots to a seat.
func send_race(seat: int, bytes: PackedByteArray) -> void:
	if role == Role.GUEST:
		_put(1, TAG_RACE, bytes, false, 1)
		return
	for p in players:
		if p["seat"] == seat and p["id"] != 1:
			_put(p["id"], TAG_RACE, bytes, false, 1)


func send_events(list: Array) -> void:
	_tell_all(["events", list])


## Runs before the race each tick, so messages are as fresh as they can be.
func poll(dt := 0.0) -> void:
	if _finder:
		_find(dt)
	if _answer:
		_reply()
	if _peer == null:
		return
	_peer.poll()
	while _peer and _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		var bytes := _peer.get_packet()
		if bytes.size() < 2 or (role != Role.HOST and from != 1):
			continue
		var body := bytes.slice(1)
		match bytes[0]:
			TAG_RACE:
				if role == Role.GUEST:
					race_message.emit(0, body)
				elif not entry_of(from).is_empty() and racing:
					race_message.emit(entry_of(from)["seat"], body)
			TAG_TRACK:
				if role == Role.GUEST:
					_take_track(body)
			TAG_CONTROL:
				# Objects are never decoded, so a message can only ever be plain data.
				var said: Variant = bytes_to_var(body) if body.size() < 60000 else null
				if said is Array and not said.is_empty() and said[0] is String:
					if role == Role.HOST:
						_hear_guest(from, said)
					else:
						_hear_host(said)
	if role == Role.JOINING:
		_join_wait -= dt
		if _join_wait <= 0.0:
			leave("NOBODY ANSWERED. CHECK THAT YOU'RE ON THE SAME WI-FI")
	elif role == Role.HOST:
		_send_tracks()
		if racing and _load_wait > 0.0:
			_load_wait -= dt
			_check_loaded()


func _physics_process(dt: float) -> void:
	poll(dt)


func _hear_guest(id: int, said: Array) -> void:
	var entry := entry_of(id)
	if said[0] == "hello":
		if not entry.is_empty() or said.size() != 3 or not said[1] is int or not said[2] is Dictionary:
			return
		_patience(id)
		if said[1] != VERSION:
			_tell(id, ["bye", "UPDATE GEOKART TO PLAY TOGETHER" if said[1] < VERSION else "THE HOST NEEDS TO UPDATE GEOKART"])
			return
		if players.size() >= SEATS:
			_tell(id, ["bye", "THAT GAME IS FULL"])
			return
		entry = tidy_player(said[2])
		entry["id"] = id
		players.append(entry)
		_spread()
		return
	if entry.is_empty():
		return
	match said[0]:
		"me":
			if said.size() == 2 and said[1] is Dictionary and not racing:
				entry.merge(tidy_player(said[1]), true)
				entry["id"] = id
				_spread()
		"want":
			_sending[id] = 0
			_tell(id, ["track", _track_hash, _track_bytes.size(), _track_size])
		"have":
			_sending.erase(id)
			entry["has"] = _track_hash if said.size() == 2 and said[1] is String and said[1] == _track_hash else ""
			_spread()
		"loaded":
			entry["loaded"] = true
			_check_loaded()


func _hear_host(said: Array) -> void:
	match said[0]:
		"lobby":
			if said.size() != 4 or not said[1] is Array or not said[2] is Dictionary or not said[3] is int:
				return
			role = Role.GUEST
			players.clear()
			for p: Variant in said[1]:
				if p is Dictionary and p.get("id") is int and players.size() < SEATS:
					var entry := tidy_player(p)
					entry["id"] = p["id"]
					players.append(entry)
					if p["id"] == said[3]:
						me = entry
			rules = tidy_rules(said[2])
			_check_track()
			changed.emit()
		"track":
			if said.size() == 4 and said[1] is String and said[2] is int and said[3] is int and said[2] <= MOST_PACKED and said[3] <= MOST_TRACK and "shared:" + said[1] == rules["track"]:
				_track_hash = said[1]
				_track_need = said[2]
				_track_size = said[3]
				_track_bytes = PackedByteArray()
		"start":
			if said.size() == 2 and said[1] is Dictionary:
				var plan := tidy_race(said[1])
				if plan.is_empty():
					leave("SOMETHING WENT WRONG. TRY JOINING AGAIN")
					return
				race = plan
				racing = true
				_patience(1, true)
				started.emit()
		"go":
			_patience(1)
			var trip := _peer.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0 if _peer.get_peer(1) else 0.0
			go.emit(minf(trip, 0.5))
		"events":
			if said.size() == 2 and said[1] is Array:
				race_events.emit(tidy_events(said[1]))
		"over":
			racing = false
			race = {}
			lobby_opened.emit()
		"bye":
			leave(clean_name_long(said[1]) if said.size() > 1 else "THE HOST LEFT")


func _on_left(id: int) -> void:
	_sending.erase(id)
	var entry := entry_of(id)
	if entry.is_empty():
		return
	players.erase(entry)
	left.emit(entry["seat"])
	if racing:
		_check_loaded()
	_spread()


signal left(seat: int)


func entry_of(id: int) -> Dictionary:
	for p in players:
		if p["id"] == id:
			return p
	return {}


# --- Lobby

## Tells the host about a new name, car or paint job.
func update_me(entry: Dictionary) -> void:
	var id: int = me.get("id", 0)
	me.merge(tidy_player(entry), true)
	me["id"] = id
	if role == Role.HOST:
		_spread()
	elif role == Role.GUEST:
		_tell(1, ["me", me])


## Host only: a built-in track's name, or one of the player's own by id.
func set_track(key: String, title: String, laps: int, path := "") -> bool:
	_sending.clear()
	_track_bytes = PackedByteArray()
	_track_hash = ""
	if path != "":
		var plain := FileAccess.get_file_as_bytes(path)
		if plain.is_empty() or plain.size() > MOST_TRACK:
			return false
		_track_size = plain.size()
		_track_hash = _hash(plain)
		_track_bytes = plain.compress(FileAccess.COMPRESSION_ZSTD)
		_track_need = _track_bytes.size()
		key = "shared:" + _track_hash
		if not _keep_shared(plain, _track_hash):
			return false
	rules["track"] = key
	rules["track_name"] = title
	rules["laps"] = laps
	_spread()
	return true


func set_rule(key: String, value: Variant) -> void:
	rules[key] = value
	_spread()


func _spread() -> void:
	if role != Role.HOST:
		return
	rules["busy"] = racing
	for p in players:
		if p["id"] != 1:
			_tell(p["id"], ["lobby", players, rules, p["id"]])
	changed.emit()


## True when this player's phone has the track.
func ready(entry: Dictionary) -> bool:
	return not String(rules["track"]).begins_with("shared:") or entry["id"] == 1 or "shared:" + String(entry.get("has", "")) == rules["track"]


func all_ready() -> bool:
	return players.all(ready)


## Host only. Hands out seats and sends everyone to the grid.
func start() -> void:
	if role != Role.HOST or racing:
		return
	var spare: Array = range(Garage.CARS.size())
	var plan := {"cars": [], "looks": [], "names": [], "ups": [], "seed": randi(), "people": players.size(), "laps": rules["laps"], "level": rules["level"], "track": rules["track"], "track_name": rules["track_name"]}
	for i in players.size():
		var p := players[i]
		p["seat"] = i
		p["loaded"] = false
		plan["cars"].append(p["car"])
		plan["looks"].append({"paint": p["paint"], "rims": p["rims"], "graphic": p["graphic"]})
		plan["names"].append(p["name"])
		plan["ups"].append(p["ups"] if rules["upgrades"] else [0, 0, 0])
		spare.erase(p["car"])
	if rules["rivals"]:
		spare.shuffle()
		# With many different cars picked there may be too few left for one each.
		while spare.size() < SEATS:
			spare.append(randi() % Garage.CARS.size())
		for i in SEATS - players.size():
			plan["cars"].append(spare[i])
			plan["looks"].append({})
			plan["names"].append(Garage.CARS[spare[i]]["name"])
	racing = true
	_load_wait = LOAD_TIME
	for p in players:
		if p["id"] != 1:
			plan["seat"] = p["seat"]
			_patience(p["id"], true)
			_tell(p["id"], ["start", plan])
	plan["seat"] = 0
	race = tidy_race(plan)
	started.emit()


## This phone has built the world and is on the grid.
func loaded() -> void:
	if role == Role.HOST:
		me["loaded"] = true
		_check_loaded()
	elif role == Role.GUEST:
		_tell(1, ["loaded"])


func _check_loaded() -> void:
	if not racing or _load_wait == 0.0 or not me.get("loaded", false):
		return
	if _load_wait > 0.0 and players.any(func(p: Dictionary) -> bool: return p["seat"] >= 0 and not p.get("loaded", false)):
		return
	_load_wait = 0.0
	for p in players:
		if p["id"] != 1:
			_patience(p["id"])
	_tell_all(["go"])
	go.emit(0.0)


## How many racers the grid is still waiting for.
func loading() -> int:
	return players.filter(func(p: Dictionary) -> bool: return p["seat"] >= 0 and not p.get("loaded", false)).size()


## Host only: everyone back to the lobby.
func finish() -> void:
	if role != Role.HOST or not racing:
		return
	racing = false
	race = {}
	for p in players:
		p["seat"] = -1
	_tell_all(["over"])
	lobby_opened.emit()
	_spread()


# --- Sharing tracks

var _track_need := 0


static func shared_path(key: String) -> String:
	return SHARED + key.trim_prefix("shared:") + ".json"


static func _hash(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode().left(32)


## Keeps the last few shared tracks, so nobody downloads the same one twice.
func _keep_shared(plain: PackedByteArray, hash: String) -> bool:
	DirAccess.make_dir_recursive_absolute(SHARED)
	var old := Array(DirAccess.get_files_at(SHARED)).filter(func(f: String) -> bool: return f.ends_with(".json") and f != hash + ".json")
	old.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(SHARED + a) > FileAccess.get_modified_time(SHARED + b))
	for f: String in old.slice(5):
		DirAccess.remove_absolute(SHARED + f)
	var file := FileAccess.open(SHARED + hash + ".json", FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(plain)
	file.close()
	return true


func _check_track() -> void:
	var key: String = rules["track"]
	if not key.begins_with("shared:"):
		share = 1.0
		return
	var hash := key.trim_prefix("shared:")
	if FileAccess.file_exists(shared_path(key)) and (hash == _track_hash and share == 1.0 or _hash(FileAccess.get_file_as_bytes(shared_path(key))) == hash):
		share = 1.0
		_track_hash = hash
		if me.get("has", "") != hash:
			_tell(1, ["have", hash])
	elif hash != _track_hash or share == 1.0:
		_track_hash = hash
		_track_bytes = PackedByteArray()
		_track_need = 0
		share = 0.0
		_tell(1, ["want"])


## Feeds each waiting guest a little per tick, so the lobby stays responsive.
func _send_tracks() -> void:
	for id: int in _sending.keys():
		var link := _peer.get_peer(id)
		if link == null:
			_sending.erase(id)
			continue
		# Lost messages pile up as unsent data, so wait for those to clear.
		if link.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) > 12000 and Engine.get_physics_frames() % 4 != 0:
			continue
		var from: int = _sending[id]
		if from >= _track_bytes.size():
			_sending.erase(id)
			continue
		_put(id, TAG_TRACK, _track_bytes.slice(from, from + CHUNK), true, 2)
		_sending[id] = from + CHUNK


func _take_track(body: PackedByteArray) -> void:
	if share >= 1.0 or _track_need == 0:
		return
	_track_bytes.append_array(body)
	share = minf(float(_track_bytes.size()) / _track_need, 0.99)
	if _track_bytes.size() < _track_need:
		return
	var plain := _track_bytes.decompress(_track_size, FileAccess.COMPRESSION_ZSTD) if _track_bytes.size() == _track_need else PackedByteArray()
	_track_bytes = PackedByteArray()
	if plain.is_empty() or _hash(plain) != _track_hash or not fits(plain) or not _keep_shared(plain, _track_hash):
		leave("THE TRACK DIDN'T ARRIVE PROPERLY. TRY JOINING AGAIN")
		return
	share = 1.0
	_tell(1, ["have", _track_hash])
	changed.emit()


## Checks that a file from another phone at least looks like a track.
static func fits(plain: PackedByteArray) -> bool:
	var data: Variant = JSON.parse_string(plain.get_string_from_utf8())
	if not data is Dictionary or not data.get("name") is String or not data.get("points") is Array or not data.get("width") is float or not data.get("verge") is float or not data.get("city", {}) is Dictionary:
		return false
	if data["points"].size() < 4 or data["points"].size() > 60000 or data["width"] < 4.0 or data["width"] > 60.0:
		return false
	return data["points"].all(func(p: Variant) -> bool: return p is Array and p.size() == 3 and p[0] is float and p[1] is float and p[2] is float)


# --- Checking what other phones say

static func _whole(from: Dictionary, key: String, top: int) -> int:
	var value: Variant = from.get(key, 0)
	return clampi(value, 0, top) if value is int else 0


static func tidy_player(from: Dictionary) -> Dictionary:
	var ups: Array[int] = []
	var claimed: Variant = from.get("ups", [])
	for i in 3:
		ups.append(clampi(claimed[i], 0, Shop.UPGRADE_PRICES.size()) if claimed is Array and claimed.size() > i and claimed[i] is int else 0)
	var name := clean_name(from.get("name", ""))
	return {"name": name if name != "" else "RACER", "car": _whole(from, "car", Garage.CARS.size() - 1), "paint": _whole(from, "paint", Shop.PAINTS.size() - 1), "rims": _whole(from, "rims", Shop.RIMS.size() - 1), "graphic": _whole(from, "graphic", Shop.GRAPHICS.size() - 1), "ups": ups, "seat": -1 if not from.get("seat") is int else clampi(from["seat"], -1, SEATS - 1), "has": str(from.get("has", "")).left(32)}


static func tidy_rules(from: Dictionary) -> Dictionary:
	var key := str(from.get("track", ""))
	if key.begins_with("shared:") and not key.trim_prefix("shared:").is_valid_hex_number():
		key = ""
	return {"track": key.left(64), "track_name": clean_name_long(from.get("track_name", "")), "laps": clampi(_whole(from, "laps", 9), 1, 9), "level": _whole(from, "level", CpuDriver.LEVELS.size() - 1), "rivals": bool(from.get("rivals", true)), "upgrades": bool(from.get("upgrades", true)), "busy": bool(from.get("busy", false))}


static func clean_name_long(typed: Variant) -> String:
	return str(typed).left(60).replace("\n", " ")


## {} when it doesn't make sense.
static func tidy_race(from: Dictionary) -> Dictionary:
	for key: String in ["cars", "looks", "names", "ups"]:
		if not from.get(key) is Array:
			return {}
	var many: int = from["cars"].size()
	var people := _whole(from, "people", SEATS)
	if many < 1 or many > SEATS or people < 1 or people > many or from["looks"].size() != many or from["names"].size() != many or from["ups"].size() != people or not from.get("seed") is int:
		return {}
	var cars: Array[int] = []
	var looks: Array[Dictionary] = []
	var names: Array[String] = []
	var ups: Array = []
	for i in many:
		var look: Variant = from["looks"][i]
		var p := tidy_player({"car": from["cars"][i], "name": from["names"][i], "ups": from["ups"][i] if i < people else []}.merged(look if look is Dictionary else {}))
		cars.append(p["car"])
		names.append(p["name"])
		looks.append({"paint": p["paint"], "rims": p["rims"], "graphic": p["graphic"]})
		if i < people:
			ups.append(p["ups"])
	var out := tidy_rules(from)
	out.merge({"cars": cars, "looks": looks, "names": names, "ups": ups, "people": people, "seed": from["seed"], "seat": mini(_whole(from, "seat", SEATS - 1), people - 1)})
	return out


## Race events, minus anything that could confuse the screen.
static func tidy_events(from: Array) -> Array[Array]:
	var out: Array[Array] = []
	for e: Variant in from.slice(0, 64):
		if e is Array and e.size() >= 2 and e[0] is String and e[1] is int and e[1] >= 0 and e[1] < SEATS:
			if e[0] in ["item", "use", "guard", "block", "snatch"] and not (e.size() == 3 and e[2] is int and e[2] >= 0 and e[2] < Race.Item.size()):
				continue
			if e[0] == "bump" and not (e.size() == 4 and e[2] is int and e[2] >= 0 and e[2] < SEATS and e[3] is float):
				continue
			out.append(e)
	return out
