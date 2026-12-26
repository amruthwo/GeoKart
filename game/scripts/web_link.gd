class_name WebLink
extends RefCounted
## One connection between the host and a browser. Browsers can't use ENet, so these are WebSockets: every
## message arrives, in order, which means old news can hold up fresh news when the Wi-Fi is bad.

const PING := 0.1            ## seconds between checks that the other side still answers
const BEHIND := 0.35         ## seconds without an answer before race news is skipped instead of piling up
const FULL := 16000          ## bytes waiting to leave before race news is skipped

var socket := WebSocketPeer.new()
var trip := 0.0              ## seconds for a message to get there and back
var patience := 9.0          ## seconds of silence before giving up
var skipped := 0             ## race messages not sent because the connection was behind, for tests
var _heard := Time.get_ticks_msec()
var _ping_wait := 0.0
var _asked := 0              ## when the unanswered check was sent, or 0


func _init() -> void:
	socket.inbound_buffer_size = 1 << 20
	socket.outbound_buffer_size = 1 << 20
	socket.max_queued_packets = 8192


## The host's half: a browser is knocking.
static func answer(stream: StreamPeerTCP) -> WebLink:
	stream.set_no_delay(true)
	var link := WebLink.new()
	return link if link.socket.accept_stream(stream) == OK else null


## The guest's half.
static func call_host(address: String, port: int) -> WebLink:
	var link := WebLink.new()
	if link.socket.connect_to_url("ws://%s:%d" % [address, port]) != OK:
		return null
	if not OS.has_feature("web"):
		link.socket.set_no_delay(true)
	return link


func open() -> bool:
	return socket.get_ready_state() == WebSocketPeer.STATE_OPEN


func gone() -> bool:
	return socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or Time.get_ticks_msec() - _heard > patience * 1000.0


func be_patient(seconds: float) -> void:
	patience = seconds
	_heard = Time.get_ticks_msec()


func behind() -> bool:
	return socket.get_current_outbound_buffered_amount() > FULL or (_asked > 0 and Time.get_ticks_msec() - _asked > BEHIND * 1000.0)


func waiting() -> int:
	return socket.get_current_outbound_buffered_amount()


func send(bytes: PackedByteArray, sure: bool) -> void:
	if not open():
		return
	if not sure and behind():
		skipped += 1
		return
	socket.put_packet(bytes)


## Everything that has arrived, minus the checks.
func poll(dt: float) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	socket.poll()
	if not open():
		return out
	while socket.get_available_packet_count() > 0:
		var bytes := socket.get_packet()
		_heard = Time.get_ticks_msec()
		if bytes.size() == 1 and bytes[0] == Net.TAG_PING:
			socket.put_packet(PackedByteArray([Net.TAG_PONG]))
		elif bytes.size() == 1 and bytes[0] == Net.TAG_PONG:
			if _asked > 0:
				var now := (_heard - _asked) / 1000.0
				trip = now if trip == 0.0 else lerpf(trip, now, 0.2)
			_asked = 0
		else:
			out.append(bytes)
	_ping_wait -= dt
	if _ping_wait <= 0.0 and _asked == 0:
		_ping_wait = PING
		_asked = maxi(Time.get_ticks_msec(), 1)
		socket.put_packet(PackedByteArray([Net.TAG_PING]))
	return out


func close() -> void:
	socket.close()
	socket.poll()
