class_name Updates
extends RefCounted
## Asks GitHub whether there's a newer version: when the released Android app opens or comes back, at most once
## an hour, or whenever the player presses the button. All it sends is the question. Getting the update is up to
## the player.

const LATEST := "https://api.github.com/repos/amruthwo/GeoKart/releases/latest"
const SETTINGS := "user://settings.cfg"
const HOUR := 3600
const AGAIN := 300000        ## milliseconds before trying again by itself after failing

static var newer := ""       ## the newer version, or ""
static var _page := ""
static var said := ""        ## how the last check went, for the settings page
static var _busy := false
static var _tried := -AGAIN


static func version() -> String:
	return ProjectSettings.get_setting("application/config/version", "0")


## The website is always the newest version, so there's nothing to check in a browser.
static func possible() -> bool:
	return not OS.has_feature("web")


## The check the game does by itself.
static func look(tree: SceneTree) -> void:
	if _busy or not OS.has_feature("public") or OS.get_name() != "Android":
		return
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	_consider(saved.get_value("updates", "version", ""), saved.get_value("updates", "page", ""))
	if absf(Time.get_unix_time_from_system() - float(saved.get_value("updates", "asked", 0))) < HOUR or Time.get_ticks_msec() - _tried < AGAIN:
		return
	check(tree)


static func check(tree: SceneTree) -> void:
	if _busy:
		return
	_busy = true
	_tried = Time.get_ticks_msec()
	said = "CHECKING..."
	var http := HTTPRequest.new()
	http.timeout = 10.0
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		_busy = false
		_answer(JSON.parse_string(body.get_string_from_utf8()) if result == OK and code == 200 else null))
	http.ready.connect(func() -> void:
		if http.request(LATEST, ["User-Agent: GeoKart", "Accept: application/vnd.github+json"]) != OK:
			http.queue_free()
			_busy = false
			_answer(null))
	tree.root.add_child.call_deferred(http)


static func _answer(told: Variant) -> void:
	if not told is Dictionary or not told.get("tag_name") is String or not told.get("html_url") is String:
		said = "COULDN'T CHECK. ARE YOU ONLINE?"
		return
	var config := ConfigFile.new()
	config.load(SETTINGS)
	config.set_value("updates", "asked", int(Time.get_unix_time_from_system()))
	config.set_value("updates", "version", told["tag_name"])
	config.set_value("updates", "page", told["html_url"])
	config.save(SETTINGS)
	_consider(told["tag_name"], told["html_url"])
	said = "VERSION %s IS OUT!" % newer if newer != "" else "YOU HAVE THE LATEST"


static func get_it() -> void:
	OS.shell_open(_page)


static func _consider(tag: String, page: String) -> void:
	var is_newer := later(tag, version()) and page.begins_with("https://github.com/")
	newer = tag.trim_prefix("v").left(12) if is_newer else ""
	_page = page if is_newer else ""


## Whether one version comes after another, such as v0.10.0 after 0.9.2.
static func later(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").get_slice("-", 0).split(".")
	var y := b.trim_prefix("v").get_slice("-", 0).split(".")
	for i in 3:
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return p > q
	return false
