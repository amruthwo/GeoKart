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
signal ballot_wanted        ## host: put four tracks to the vote
signal ballot_won(id: String)

enum Role { OFF, JOINING, HOST, GUEST }
enum Mode { SINGLE, CUP, VOTE }
const MODE_NAMES: Array[String] = ["SINGLE RACE", "CUP", "ENDLESS VOTE"]
const LOOKS: Array[String] = ["", "day", "sunset", "night"]
const LOOK_NAMES: Array[String] = ["USUAL", "DAY", "SUNSET", "NIGHT"]
const VOTE_TIME := 20.0     ## seconds to vote, once there is someone to vote with

const VERSION := 9          ## raise this when messages, tracks or physics change
const PORT := 24642
const FIND_PORT := 24643
const WEB_PORT := 24644     ## where browsers connect
const SEATS := 8
const HELLO := "GEOKART?"
const CHUNK := 24000        ## bytes of a track in each message
const MOST_TRACK := 48000000
const MOST_PACKED := 16000000
const LOAD_TIME := 60.0     ## seconds before starting without someone
const SHARED := "user://shared/"
const NAMES_A: Array[String] = ["TURBO", "CAPTAIN", "SPICY", "DIZZY", "MEGA", "SNEAKY", "COSMIC", "LUCKY", "RUSTY", "FUZZY"]
const NAMES_B: Array[String] = ["TACO", "NOODLE", "WAFFLE", "GECKO", "PICKLE", "BISCUIT", "MANGO", "BADGER", "PRETZEL", "DUMPLING"]
const ROUND_TRIP := 3        ## ENetPacketPeer.PEER_ROUND_TRIP_TIME
const PACKET_LOSS := 0       ## ENetPacketPeer.PEER_PACKET_LOSS
const TAG_CONTROL := 1
const TAG_RACE := 2
const TAG_TRACK := 3
const TAG_PING := 4
const TAG_PONG := 5
const MOST_LINKS := 12      ## browsers connected at once, including ones not in the lobby yet

static var _shared: Net

var role := Role.OFF
var players: Array[Dictionary] = []   ## host first: {"id", "name", "car", "paint", "rims", "graphic", "ups", "seat", "loaded", "done"}
var rules := {"track": "", "track_name": "", "laps": 1, "level": 1, "rivals": true, "upgrades": true, "busy": false, "mode": 0, "look": 0, "weather": 0, "snowy": true, "ballot": [], "votes": [], "left": 0, "stage": "", "table": []}
var cup := {}                         ## host: the cup being raced: {"name", "ids", "at", "points", "rivals"}
var my_vote := -1
var vote_ends := 0                    ## when voting closes, on this phone's own clock
var _vote_wait := 0.0                 ## host: seconds left to vote
var _picked := false                  ## host: the vote is over and the race starts soon
var race := {}                        ## the race being run: {"cars", "looks", "names", "ups", "seat", "seed", "people", ...}
var me := {}                          ## this player's own entry
var found := {}                       ## nearby games, by address: {"name", "players", "racing", "seen"}
var racing := false
var share := 1.0                      ## how much of the track has arrived
var port := PORT
## ENet, held loosely because browsers don't have it and wouldn't load a script that names it.
var _peer: MultiplayerPeer
var web_port := WEB_PORT
var by_web := false                   ## join the way browsers do, for tests
var door: GuestDoor                   ## host: hands the browser version to guests who don't have the app
var _links := {}                      ## browsers, by player id. On a browser: the host, as 1
var _web_server: TCPServer
var _finder: PacketPeerUDP
var _answer: PacketPeerUDP
var _ask_wait := 0.0
var _join_wait := 0.0
var _load_wait := 0.0
var joined := ""                     ## the address of the last game this player tried to join
var _visit := ""                      ## in a browser: whose page to go to if connecting from here doesn't work
var _lost := ""                       ## the connection dropped, and what to tell the player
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


## Browsers can join a game but never host one, because nothing can connect to them.
static func can_host() -> bool:
	return not OS.has_feature("web")


## In a browser, the address of the phone this page came from, or "" on the website.
static func page_host() -> String:
	return str(JavaScriptBridge.eval("window.GEOKART_HOST || ''", true)) if OS.has_feature("web") else ""


## The website reaches a phone by itself, through RtcDoor. A page from one phone can't reach another phone, but the
## browser can go to the page that one hands out.
static func must_visit(address: String) -> bool:
	return page_host() != "" and page_host() != address


static func visit(address: String) -> void:
	JavaScriptBridge.eval("location.href = 'http://%s:%d/'" % [address, GuestDoor.PORT], true)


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
	if not can_host():
		return false
	_peer = ClassDB.instantiate("ENetMultiplayerPeer")
	if _peer.call("create_server", port, SEATS - 1, 3) != OK:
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
	_web_server = TCPServer.new()
	if _web_server.listen(web_port) != OK:
		_web_server = null
	elif GuestDoor.possible():
		door = GuestDoor.new()
		if not door.open():
			door = null
	if _web_server:
		RtcDoor.open(web_port)
	stop_looking()
	_hold_radio(true)
	changed.emit()
	return true


func join(address: String, entry: Dictionary) -> bool:
	leave("")
	joined = address
	if by_web or not can_host():
		var link := WebLink.call_host(address, web_port)
		if link == null:
			return false
		# Long enough to answer a browser's question about connecting to nearby devices.
		link.patience = 30.0
		_links[1] = link
		role = Role.JOINING
		me = tidy_player(entry)
		_join_wait = 25.0 if OS.has_feature("web") and page_host() == "" else 6.0
		# Hosts from before 0.2.2 only have their own page.
		_visit = address if OS.has_feature("web") and page_host() == "" else ""
		changed.emit()
		return true
	_peer = ClassDB.instantiate("ENetMultiplayerPeer")
	if _peer.call("create_client", address, port, 3) != OK:
		_peer = null
		return false
	role = Role.JOINING
	me = tidy_player(entry)
	_join_wait = 6.0
	_peer.peer_connected.connect(func(id: int) -> void:
		_patience(id)
		_tell(id, ["hello", VERSION, me]))
	_peer.peer_disconnected.connect(func(_id: int) -> void: _lost = "THE HOST LEFT" if role == Role.GUEST else "COULDN'T JOIN THAT GAME")
	_hold_radio(true)
	changed.emit()
	return true


## Ends the session. With a reason, the game tells the player why.
func leave(why := "") -> void:
	if role == Role.OFF:
		return
	if role == Role.HOST:
		_tell_all(["bye", "THE HOST LEFT"])
	if _peer and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_peer.get("host").flush()
	_lost = ""
	_greeted = false
	if _peer:
		_peer.close()
		_peer = null
	for id: int in _links:
		_links[id].close()
	_links.clear()
	if _web_server:
		_web_server.stop()
		_web_server = null
	if role == Role.HOST:
		RtcDoor.close()
	if door:
		door.close()
		door = null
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
	cup = {}
	my_vote = -1
	rules.merge({"mode": Mode.SINGLE, "ballot": [], "votes": [], "stage": "", "table": []}, true)
	_hold_radio(false)
	ended.emit(why)


## Drops a silent connection after a few seconds instead of half a minute.
## Building a big track can keep a phone busy for longer than that, so loading gets more time.
func _patience(id: int, loading := false) -> void:
	if _links.has(id):
		_links[id].be_patient(60.0 if loading else 9.0)
		return
	if _peer == null:
		return
	var link: Variant = _peer.call("get_peer", id)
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
	if _finder or not can_host():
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
		if said is Array and said.size() == 6 and said[0] is String and said[0] == "GEOKART!" and said[1] is int and said[2] is String and said[3] is int and said[4] is bool and said[5] is String:
			found[from] = {"version": said[1], "name": clean_name(said[2]), "players": clampi(said[3], 1, SEATS), "racing": said[4], "code": said[5], "seen": Time.get_ticks_msec()}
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
			_answer.put_packet(var_to_bytes(["GEOKART!", VERSION, me["name"], players.size(), racing, ""]))


# --- Messages

func _tell(id: int, what: Array) -> void:
	_put(id, TAG_CONTROL, var_to_bytes(what), true, 0)


func _tell_all(what: Array) -> void:
	for p in players:
		if p["id"] != 1:
			_tell(p["id"], what)


func _put(id: int, tag: int, body: PackedByteArray, sure: bool, lane: int) -> void:
	if _links.has(id):
		var whole := PackedByteArray([tag])
		whole.append_array(body)
		_links[id].send(whole, sure)
		return
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if role == Role.HOST and _peer.call("get_peer", id) == null:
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
	if role == Role.OFF:
		return
	if _peer:
		_peer.poll()
	while _peer and _peer.get_available_packet_count() > 0:
		var from := _peer.get_packet_peer()
		_hear(from, _peer.get_packet())
	_poll_links(dt)
	# Only now, because letting go of the connection while it's busy polling crashes the game.
	if role != Role.OFF and _lost != "":
		if role == Role.JOINING and _visit != "" and not _greeted:
			visit(_visit)
			leave("GOING TO YOUR FRIEND'S PHONE...")
			return
		leave(_lost)
		return
	if role == Role.JOINING:
		_join_wait -= dt
		if _join_wait <= 0.0:
			leave("NOBODY ANSWERED. CHECK THAT YOU'RE ON THE SAME WI-FI")
	elif role == Role.HOST:
		_send_tracks()
		_run_vote(dt)
		if racing and _load_wait > 0.0:
			_load_wait -= dt
			_check_loaded()


func _physics_process(dt: float) -> void:
	poll(dt)


func _hear(from: int, bytes: PackedByteArray) -> void:
	if bytes.size() < 2 or (role != Role.HOST and from != 1):
		return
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


var _greeted := false


## Browsers: new ones, what they say, and ones that left.
func _poll_links(dt: float) -> void:
	while _web_server and _web_server.is_connection_available():
		var stream := _web_server.take_connection()
		var link := WebLink.answer(stream) if _links.size() < MOST_LINKS else null
		if link == null:
			stream.disconnect_from_host()
			continue
		var id := randi_range(2, 0x7FFFFFFF)
		while _links.has(id) or not entry_of(id).is_empty():
			id = randi_range(2, 0x7FFFFFFF)
		_links[id] = link
	for id: int in _links.keys():
		var link: WebLink = _links.get(id)
		if link == null:
			continue
		if role == Role.JOINING and link.open() and not _greeted:
			_greeted = true
			_tell(1, ["hello", VERSION, me])
		for bytes in link.poll(dt):
			_hear(id, bytes)
			if not _links.has(id):
				return      # That message ended the game.
		if not link.gone():
			continue
		if role == Role.HOST:
			link.close()
			_links.erase(id)
			_on_left(id)
		else:
			_lost = "THE HOST LEFT" if role == Role.GUEST else "COULDN'T JOIN THAT GAME"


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
		"vote":
			if said.size() == 2 and said[1] is int and said[1] >= 0 and said[1] < rules["ballot"].size() and not racing and not _picked:
				entry["vote"] = said[1]
				_count_votes()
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
			var before: Array = rules["ballot"]
			rules = tidy_rules(said[2])
			if rules["ballot"] != before:
				my_vote = -1
			vote_ends = Time.get_ticks_msec() + int(rules["left"]) * 1000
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
			var trip := 0.0
			if _links.has(1):
				trip = _links[1].trip
			elif _peer and _peer.call("get_peer", 1):
				trip = _peer.call("get_peer", 1).get_statistic(ROUND_TRIP) / 1000.0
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
	if not racing and not rules["ballot"].is_empty() and not _picked:
		_count_votes()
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
	rules["left"] = maxi(ceili(_vote_wait), 0)
	vote_ends = Time.get_ticks_msec() + int(_vote_wait * 1000.0)
	for p in players:
		if p["id"] != 1:
			_tell(p["id"], ["lobby", players, rules, p["id"]])
	changed.emit()


# --- Voting

## Puts tracks to the vote: [[id, name], ...]. The host only.
func open_ballot(list: Array) -> void:
	rules["ballot"] = list
	my_vote = -1
	for p in players:
		p.erase("vote")
	_vote_wait = VOTE_TIME
	_picked = false
	_count_votes()


func vote(which: int) -> void:
	if racing or _picked or which < 0 or which >= rules["ballot"].size():
		return
	my_vote = which
	if role == Role.HOST:
		players[0]["vote"] = which
		_count_votes()
	else:
		_tell(1, ["vote", which])
		changed.emit()


func _count_votes() -> void:
	var counts := []
	counts.resize(rules["ballot"].size())
	counts.fill(0)
	for p in players:
		if p.get("vote", -1) >= 0:
			counts[p["vote"]] += 1
	rules["votes"] = counts
	if players.all(func(p: Dictionary) -> bool: return p.get("vote", -1) >= 0):
		_vote_wait = minf(_vote_wait, 3.0)
	_spread()


## The most votes wins, and a tie is settled by luck.
static func winner(votes: Array) -> int:
	var most: int = votes.max()
	return range(votes.size()).filter(func(i: int) -> bool: return votes[i] == most).pick_random()


## Stops waiting for more votes.
func close_vote() -> void:
	_vote_wait = 0.01


func _run_vote(dt: float) -> void:
	if rules["mode"] != Mode.VOTE or racing:
		return
	if rules["ballot"].is_empty():
		ballot_wanted.emit()
		return
	if _picked:
		# A moment to see what won, and for everyone to get the map.
		_vote_wait -= dt
		if _vote_wait <= 0.0 and all_ready():
			start()
		return
	# With nobody else here there's no hurry, unless the host votes.
	if players.size() < 2 and my_vote < 0 and _vote_wait > 0.01:
		return
	_vote_wait -= dt
	if _vote_wait <= 0.0:
		_picked = true
		_vote_wait = 4.0
		var won: Array = rules["ballot"][winner(rules["votes"])]
		rules["stage"] = "%s IT IS!" % won[1]
		ballot_won.emit(won[0])


func set_mode(mode: int) -> void:
	rules["mode"] = mode
	rules["ballot"] = []
	rules["votes"] = []
	rules["table"] = []
	rules["stage"] = ""
	cup = {}
	_picked = false
	_vote_wait = 0.0
	_spread()


# --- Cups

func begin_cup(name: String, ids: Array) -> void:
	cup = {"name": name, "ids": ids, "at": 0, "points": {}, "names": {}, "rivals": []}
	rules["table"] = []
	rules["stage"] = "%s, RACE 1 OF %d" % [name, ids.size()]


## Adds up a finished cup race. "order" lists seats, winner first. False once the cup is over.
func score_cup(order: Array) -> bool:
	for place in order.size():
		var seat: int = order[place]
		var who := "car%d" % race["cars"][seat]
		if seat < race["people"]:
			var p := players.filter(func(q: Dictionary) -> bool: return q["seat"] == seat)
			who = "id%d" % p[0]["id"] if not p.is_empty() else "gone%s" % race["names"][seat]
		cup["points"][who] = int(cup["points"].get(who, 0)) + Cups.POINTS[place]
		cup["names"][who] = race["names"][seat]
	var all: Array = cup["points"].keys()
	all.sort_custom(func(a: String, b: String) -> bool: return cup["points"][a] > cup["points"][b])
	rules["table"] = all.slice(0, SEATS).map(func(who: String) -> Array: return [cup["names"][who], cup["points"][who]])
	cup["at"] += 1
	if cup["at"] < cup["ids"].size():
		rules["stage"] = "%s, RACE %d OF %d" % [cup["name"], cup["at"] + 1, cup["ids"].size()]
		return true
	rules["stage"] = "%s WINS THE CUP!" % rules["table"][0][0]
	return false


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
	var plan := {"cars": [], "looks": [], "names": [], "ups": [], "seed": randi(), "people": players.size(), "laps": rules["laps"], "level": rules["level"], "track": rules["track"], "track_name": rules["track_name"], "look": rules["look"], "weather": Weather.settle(rules["weather"], rules["snowy"]), "mode": rules["mode"], "replays": true}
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
		if rules["mode"] == Mode.CUP and not cup.is_empty():
			# The same rivals all through a cup.
			var kept: Array = cup["rivals"].filter(func(c: int) -> bool: return c in spare)
			spare = kept + spare.filter(func(c: int) -> bool: return not c in kept)
			cup["rivals"] = spare.slice(0, SEATS)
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
	rules["ballot"] = []
	rules["votes"] = []
	_picked = false
	if rules["mode"] == Mode.VOTE:
		rules["stage"] = ""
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
		if _links.has(id):
			if _links[id].waiting() > CHUNK * 4:
				continue
		else:
			var link: Variant = _peer.call("get_peer", id)
			if link == null:
				_sending.erase(id)
				continue
			# Lost messages pile up as unsent data, so wait for those to clear.
			if link.get_statistic(PACKET_LOSS) > 12000 and Engine.get_physics_frames() % 4 != 0:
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
	return {"track": key.left(64), "track_name": clean_name_long(from.get("track_name", "")), "laps": clampi(_whole(from, "laps", 9), 1, 9), "level": _whole(from, "level", CpuDriver.LEVELS.size() - 1), "rivals": bool(from.get("rivals", true)), "upgrades": bool(from.get("upgrades", true)), "busy": bool(from.get("busy", false)), "mode": _whole(from, "mode", 2), "look": _whole(from, "look", LOOKS.size() - 1), "weather": _whole(from, "weather", Weather.SURPRISE), "snowy": bool(from.get("snowy", true)), "ballot": _pairs(from.get("ballot"), 4, true), "votes": _numbers(from.get("votes"), 4), "left": _whole(from, "left", 60), "stage": clean_name_long(from.get("stage", "")), "table": _pairs(from.get("table"), SEATS, false)}


## Lists of [text, text] or [text, number] from another phone.
static func _pairs(from: Variant, most: int, words: bool) -> Array:
	var out := []
	if from is Array:
		for p: Variant in from.slice(0, most):
			if p is Array and p.size() == 2 and p[0] is String and (p[1] is String if words else p[1] is int):
				out.append([clean_name_long(p[0]), clean_name_long(p[1]) if words else p[1]])
	return out


static func _numbers(from: Variant, most: int) -> Array:
	return from.slice(0, most).map(func(n: Variant) -> int: return clampi(n, 0, SEATS) if n is int else 0) if from is Array else []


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
	out.merge({"cars": cars, "looks": looks, "names": names, "ups": ups, "people": people, "seed": from["seed"], "seat": mini(_whole(from, "seat", SEATS - 1), people - 1), "replays": from.get("replays") is bool and from["replays"]})
	return out


## Race events, minus anything that could confuse the screen.
static func tidy_events(from: Array) -> Array[Array]:
	var out: Array[Array] = []
	for e: Variant in from.slice(0, 64):
		if e is Array and e.size() >= 2 and e[0] is String and e[1] is int and e[1] >= 0 and e[1] < SEATS:
			if e[0] in ["yank", "cut"] and not (e.size() == 3 and e[2] is int and e[2] >= 0 and e[2] < SEATS):
				continue
			if e[0] == "shoved" and not (e.size() == 4 and e[2] is int and e[2] >= 0 and e[2] < SEATS and e[3] is int):
				continue
			if e[0] in ["item", "use", "guard", "block", "snatch"] and not (e.size() == 3 and e[2] is int and e[2] >= 0 and e[2] < Race.Item.size()):
				continue
			if e[0] == "bump" and not (e.size() == 4 and e[2] is int and e[2] >= 0 and e[2] < SEATS and e[3] is float):
				continue
			out.append(e)
	return out
