class_name RtcDoor
extends RefCounted
## Runs the small program from the rtc folder beside a hosted game. Through it, browsers on the website reach
## this phone. It stops by itself when the game does.

const SITE := "https://amruthwo.github.io/GeoKart/"

static var _pid := -1


static func path() -> String:
	if OS.get_name() == "Android" and Engine.has_singleton("JavaClassWrapper"):
		var java: Variant = Engine.get_singleton("JavaClassWrapper").wrap("io.github.amruthwo.geokart.Door")
		return str(java.path(Engine.get_singleton("AndroidRuntime").getApplicationContext())) if java else ""
	# On a computer, for tests: go build in the rtc folder.
	return OS.get_environment("GEOKART_DOOR")


static func open(port: int) -> bool:
	close()
	var program := path()
	# Godot can't see files in the folder Android keeps programs in, so there's no asking first whether it exists.
	if program == "":
		return false
	var how := ["-game", "ws://127.0.0.1:%d" % port]
	if not OS.has_feature("public"):
		how.append_array(["-log", OS.get_user_data_dir() + "/door.log"])
	_pid = OS.create_process(program, how)
	if _pid <= 0:
		push_warning("Browsers on the website can't join: %s didn't start" % program)
	return _pid > 0


static func is_open() -> bool:
	return _pid > 0 and OS.is_process_running(_pid)


static func close() -> void:
	if is_open():
		OS.kill(_pid)
	_pid = -1


## In a browser: the join code in the address, from a host's QR code, or "". Only once, so reloading later
## doesn't bring back an old game.
static func invited() -> String:
	if not OS.has_feature("web") or Net.page_host() != "":
		return ""
	var code := JoinCode.tidy(str(JavaScriptBridge.eval("(() => { const at = location.hash.slice(1, 20); if (at) history.replaceState(null, '', location.pathname + location.search); return at; })()", true)))
	return code if JoinCode.decode(code) != "" else ""
