class_name GuestDoor
extends RefCounted
## A small web server that hands the browser version of this very game to guests, so an iPhone or a laptop can
## join with no app and no internet. Everything it needs is already in the app except Godot's web engine, which
## tools/make_guest_page.py puts in res://web. The game's data file is put together from the app's own files
## the first time someone hosts.

const PORT := 8642
const LIST := "res://web/files.txt"     ## first line: this build's mark. Then one file per line
const FOLDER := "user://guests/"
const MOST := 24                         ## connections at once
const PIECE := 1 << 17
const SLOW := 15000                      ## milliseconds to finish asking for something
const PAGES := {
	"/": ["res://web/page.html", "text/html; charset=utf-8", false],
	"/index.html": ["res://web/page.html", "text/html; charset=utf-8", false],
	"/index.js": ["res://web/engine.js", "text/javascript", false],
	"/index.wasm": ["res://web/engine.wasm.gz", "application/wasm", true],
	"/index.icon.png": ["res://web/icon.bin", "image/png", false],
	"/index.apple-touch-icon.png": ["res://web/icon.bin", "image/png", false],
	"/favicon.ico": ["res://web/icon.bin", "image/png", false],
	"/index.png": ["res://web/splash.bin", "image/png", false],
	"/index.pck": ["", "application/octet-stream", false],
}

var ready := false           ## the game's data is ready to hand out
var failed := false
var _server := TCPServer.new()
var _thread := Thread.new()
var _builder := Thread.new()
var _stop := false
var _mark := ""
var _notes: FileAccess      ## what browsers say about how well they run, in development builds


class Guest extends RefCounted:
	var stream: StreamPeerTCP
	var asked := PackedByteArray()
	var since := 0
	var path := ""
	var head := PackedByteArray()
	var file: FileAccess
	var piece := PackedByteArray()
	var left := 0


## False in builds without the browser version inside.
static func possible() -> bool:
	return not OS.has_feature("web") and FileAccess.file_exists(LIST)


func open() -> bool:
	if not possible() or _server.listen(PORT) != OK:
		return false
	_mark = FileAccess.get_file_as_string(LIST).get_slice("\n", 0).strip_edges()
	if not OS.has_feature("public"):
		DirAccess.make_dir_recursive_absolute(FOLDER)
		_notes = FileAccess.open("user://browser_notes.txt", FileAccess.WRITE)
	_builder.start(_build)
	_thread.start(_serve)
	return true


func close() -> void:
	_stop = true
	if _thread.is_started():
		_thread.wait_to_finish()
	if _builder.is_started():
		_builder.wait_to_finish()
	_server.stop()


func pack_path() -> String:
	return FOLDER + _mark + ".pck"


# --- Putting the data file together

func _build() -> void:
	if FileAccess.file_exists(pack_path()):
		ready = true
		return
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for old in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER + old)
	var half := FOLDER + "half"
	var packer := PCKPacker.new()
	var ok := packer.pck_start(half) == OK
	var spare: Array[String] = []
	var list := FileAccess.get_file_as_string(LIST).split("\n", false).slice(1)
	# The app keeps its tracks plain. Browsers get them squeezed, which is slow, so every core helps.
	for path in list:
		if path.begins_with("tracks/") and path.ends_with(".json.z"):
			spare.append(path)
	var job := WorkerThreadPool.add_group_task(func(i: int) -> void: _squeeze(spare[i]), spare.size())
	WorkerThreadPool.wait_for_group_task_completion(job)
	for path in list:
		if _stop or not ok:
			break
		var from := "res://" + path
		if path in spare:
			from = FOLDER + path.get_file()
		ok = ok and FileAccess.file_exists(from) and packer.add_file("res://" + path, from) == OK
	ok = ok and not _stop and packer.flush() == OK
	for path in spare:
		DirAccess.remove_absolute(FOLDER + path.get_file())
	if ok:
		ok = DirAccess.rename_absolute(half, pack_path()) == OK
	else:
		DirAccess.remove_absolute(half)
	failed = not ok and not _stop
	ready = ok


func _squeeze(path: String) -> void:
	if _stop:
		return
	var out := FileAccess.open_compressed(FOLDER + path.get_file(), FileAccess.WRITE, FileAccess.COMPRESSION_DEFLATE)
	if out:
		out.store_buffer(FileAccess.get_file_as_bytes("res://" + path.trim_suffix(".z")))
		out.close()


# --- Handing things out

func _serve() -> void:
	var guests: Array[Guest] = []
	while not _stop:
		var busy := false
		while _server.is_connection_available():
			var stream := _server.take_connection()
			if guests.size() >= MOST:
				stream.disconnect_from_host()
				continue
			var g := Guest.new()
			g.stream = stream
			g.since = Time.get_ticks_msec()
			guests.append(g)
		for i in range(guests.size() - 1, -1, -1):
			match _attend(guests[i]):
				1: busy = true
				2:
					guests[i].stream.disconnect_from_host()
					guests.remove_at(i)
		OS.delay_usec(200 if busy else 8000)
	for g in guests:
		g.stream.disconnect_from_host()


## 0: nothing to do, 1: made progress, 2: finished with this one.
func _attend(g: Guest) -> int:
	g.stream.poll()
	if g.stream.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return 2
	if g.path == "":
		var many := mini(g.stream.get_available_bytes(), 8192)
		if many > 0:
			g.asked.append_array(g.stream.get_partial_data(many)[1])
		var words := g.asked.get_string_from_ascii()
		if "\r\n\r\n" in words:
			g.path = words.get_slice(" ", 1).get_slice("?", 0)
			if g.path == "/note" and _notes and _notes.get_length() < 500000:
				_notes.store_line(words.get_slice(" ", 1).get_slice("?", 1).left(1500).uri_decode().replace("\n", " "))
				_notes.flush()
			if not words.begins_with("GET "):
				g.path = "/not"
			g.since = Time.get_ticks_msec()
		elif g.asked.size() > 16000 or Time.get_ticks_msec() - g.since > SLOW:
			return 2
		if g.path == "":
			return 0
	if g.head.is_empty() and g.piece.is_empty() and g.file == null:
		if g.path == "/index.pck" and not ready:
			return 2 if failed else 0      # It's nearly done. The page waits.
		_start(g)
	if g.piece.is_empty():
		if not g.head.is_empty():
			g.piece = g.head
		elif g.left > 0:
			g.piece = g.file.get_buffer(mini(g.left, PIECE))
			g.left -= g.piece.size()
			if g.piece.is_empty():
				return 2
	if g.piece.is_empty():
		# Everything is on its way. The browser hangs up, or we do after a moment.
		return 2 if Time.get_ticks_msec() - g.since > 1500 else 0
	var sent: Array = g.stream.put_partial_data(g.piece)
	if sent[0] != OK:
		return 2
	if sent[1] == 0:
		return 2 if Time.get_ticks_msec() - g.since > SLOW else 0
	g.since = Time.get_ticks_msec()
	g.piece = g.piece.slice(sent[1])
	if not g.head.is_empty() and g.piece.is_empty():
		g.head = PackedByteArray([])
		if g.file == null:
			g.file = FileAccess.open(LIST, FileAccess.READ)   # Nothing more to send.
	return 1


func _start(g: Guest) -> void:
	var page: Array = PAGES.get(g.path, [])
	var from: String = "" if page.is_empty() else pack_path() if g.path == "/index.pck" else page[0]
	var tag := '"%s"' % _mark
	if g.path == "/note" and _notes:
		g.head = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".to_ascii_buffer()
		return
	if from == "" or not FileAccess.file_exists(from):
		g.head = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".to_ascii_buffer()
		return
	if tag in g.asked.get_string_from_ascii():
		g.head = ("HTTP/1.1 304 Not Modified\r\nETag: %s\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n" % tag).to_ascii_buffer()
		return
	g.file = FileAccess.open(from, FileAccess.READ)
	g.left = g.file.get_length()
	g.head = ("HTTP/1.1 200 OK\r\nContent-Type: %s\r\nContent-Length: %d\r\n%sETag: %s\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n" % [page[1], g.left, "Content-Encoding: gzip\r\n" if page[2] else "", tag]).to_ascii_buffer()
