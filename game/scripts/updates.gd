class_name Updates
extends RefCounted
## Asks GitHub once a day whether there's a newer version. Only the released Android app does this, and all
## it sends is the question. Getting the update is up to the player.

const LATEST := "https://api.github.com/repos/amruthwo/GeoKart/releases/latest"
const SETTINGS := "user://settings.cfg"
const DAY := 86400

static var newer := ""       ## the newer version, or ""
static var _page := ""
static var _asked := false


static func look(tree: SceneTree, found: Callable) -> void:
	if _asked or not OS.has_feature("public") or OS.get_name() != "Android":
		return
	_asked = true
	var saved := ConfigFile.new()
	saved.load(SETTINGS)
	_consider(saved.get_value("updates", "version", ""), saved.get_value("updates", "page", ""))
	if newer != "":
		found.call_deferred()
	if absf(Time.get_unix_time_from_system() - float(saved.get_value("updates", "asked", 0))) < DAY:
		return
	var http := HTTPRequest.new()
	http.timeout = 10.0
	http.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(http)
	await http.ready
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		if result != OK or code != 200:
			return
		var said: Variant = JSON.parse_string(body.get_string_from_utf8())
		if not said is Dictionary or not said.get("tag_name") is String or not said.get("html_url") is String:
			return
		var config := ConfigFile.new()
		config.load(SETTINGS)
		config.set_value("updates", "asked", int(Time.get_unix_time_from_system()))
		config.set_value("updates", "version", said["tag_name"])
		config.set_value("updates", "page", said["html_url"])
		config.save(SETTINGS)
		var before := newer
		_consider(said["tag_name"], said["html_url"])
		if newer != before:
			found.call())
	http.request(LATEST, ["User-Agent: GeoKart", "Accept: application/vnd.github+json"])


static func get_it() -> void:
	OS.shell_open(_page)


static func _consider(tag: String, page: String) -> void:
	var is_newer := later(tag, ProjectSettings.get_setting("application/config/version", "0")) and page.begins_with("https://github.com/")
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
