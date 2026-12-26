extends SceneTree
## Checks that an exported game can hand out its browser version. Needs an export, because that's where the
## browser's files are:
## godot --headless --path game --export-pack "Android dev" <file.pck>
## godot --headless --main-pack <file.pck> -s game/tests/check_door.gd

var failures := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _initialize() -> void:
	_run.call_deferred()


func ask(path: String) -> Array:
	var http := HTTPRequest.new()
	http.accept_gzip = false
	http.timeout = 30.0
	root.add_child(http)
	http.request("http://127.0.0.1:%d%s" % [GuestDoor.PORT, path])
	var got: Array = await http.request_completed
	http.queue_free()
	return got


## HTTPRequest doesn't take answers without a body, so this asks by hand.
func _first_line(path: String, extra: String) -> String:
	var stream := StreamPeerTCP.new()
	stream.connect_to_host("127.0.0.1", GuestDoor.PORT)
	var end := Time.get_ticks_msec() + 5000
	var asked := false
	while Time.get_ticks_msec() < end:
		stream.poll()
		if stream.get_status() == StreamPeerTCP.STATUS_CONNECTED and not asked:
			asked = true
			stream.put_data(("GET %s HTTP/1.1\r\nHost: x\r\n%s\r\n\r\n" % [path, extra]).to_ascii_buffer())
		if stream.get_available_bytes() > 0:
			return stream.get_partial_data(stream.get_available_bytes())[1].get_string_from_ascii().get_slice("\r\n", 0)
		await process_frame
	return ""


func _run() -> void:
	check(GuestDoor.possible(), "this build has the browser version inside")
	for old in DirAccess.get_files_at(GuestDoor.FOLDER):
		DirAccess.remove_absolute(GuestDoor.FOLDER + old)
	var door := GuestDoor.new()
	check(door.open(), "the door opens")
	var t := Time.get_ticks_msec()
	var pack: Array = await ask("/index.pck")
	check(pack[1] == 200 and door.ready, "the game's data is put together and sent (%d kB, %d ms)" % [pack[3].size() / 1000, Time.get_ticks_msec() - t])
	check(pack[3].slice(0, 4).get_string_from_ascii() == "GDPC" and pack[3] == FileAccess.get_file_as_bytes(door.pack_path()), "and arrives whole")
	var page: Array = await ask("/?again")
	check(page[1] == 200 and "GEOKART_HOST" in page[3].get_string_from_utf8(), "the page is there")
	var engine: Array = await ask("/index.wasm")
	check(engine[1] == 200 and "Content-Encoding: gzip" in engine[2] and engine[3].decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).slice(0, 4) == PackedByteArray([0, 97, 115, 109]), "so is the engine")
	var tag: String = Array(page[2]).filter(func(h: String) -> bool: return h.begins_with("ETag"))[0].trim_prefix("ETag: ")
	check((await _first_line("/index.pck", "If-None-Match: " + tag)).contains("304"), "a browser that has it already isn't sent it again")
	check((await ask("/../settings.cfg"))[1] == 404 and (await ask("/nothing"))[1] == 404, "nothing else can be had")
	var many := []
	for i in 6:
		_count("/index.pck", many)
	var end := Time.get_ticks_msec() + 20000
	while many.size() < 6 and Time.get_ticks_msec() < end:
		await process_frame
	check(many == [pack[3].size(), pack[3].size(), pack[3].size(), pack[3].size(), pack[3].size(), pack[3].size()], "six guests at once all get it")
	door.close()
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)


func _count(path: String, into: Array) -> void:
	into.append((await ask(path))[3].size())
