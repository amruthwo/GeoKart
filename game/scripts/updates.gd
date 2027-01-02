class_name Updates
extends RefCounted
## Asks GitHub whether there's a newer version: when the released Android app opens or comes back, at most once
## an hour, or whenever the player presses the button. All it sends is the question. When the player wants the update,
## the game downloads it and hands it to Android, which asks once more and checks that it comes from us.

const LATEST := "https://api.github.com/repos/amruthwo/GeoKart/releases/latest"
const SETTINGS := "user://settings.cfg"
const FILES := "https://github.com/amruthwo/GeoKart/releases/download/"
const FOLDER := "user://update"
const HOUR := 3600
const AGAIN := 300000        ## milliseconds before trying again by itself after failing

static var newer := ""       ## the newer version, or ""
static var _page := ""
static var said := ""        ## how the last check went, for the settings page
static var _busy := false
static var _tried := -AGAIN
static var _file := {}       ## the new version's file: where it is, its size and its checksum
static var _http: HTTPRequest
static var _checking := false
static var _ready := false   ## downloaded and checked
static var _fresh := false   ## it's being checked right after the download, so the player is waiting for it
static var _done := -AGAIN    ## when that was over
static var _failed := 0
static var _java: Variant = null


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
	_consider(saved.get_value("updates", "version", ""), saved.get_value("updates", "page", ""), saved.get_value("updates", "file", {}))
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
	var file := _find_file(told.get("assets"))
	config.set_value("updates", "file", file)
	config.save(SETTINGS)
	_consider(told["tag_name"], told["html_url"], file)
	said = "YOU HAVE THE LATEST" if newer == "" else "VERSION %s IS OUT!" % newer + (" %d MB" % roundi(_file["size"] / 1e6) if can_install() else "")


## The app among a release's files, or {}.
static func _find_file(files: Variant) -> Dictionary:
	if files is Array:
		for f: Variant in files:
			if f is Dictionary and str(f.get("name")).ends_with(".apk"):
				var file := {"at": str(f.get("browser_download_url")), "size": int(f.get("size", 0)), "sum": str(f.get("digest")).trim_prefix("sha256:")}
				if _sound(file):
					return file
	return {}


static func _sound(file: Variant) -> bool:
	return file is Dictionary and str(file.get("at")).begins_with(FILES) and str(file.get("sum")).length() == 64 and int(file.get("size", 0)) > 0


static func _consider(tag: String, page: String, file: Variant = {}) -> void:
	var is_newer := later(tag, version()) and page.begins_with("https://github.com/")
	var was := newer
	newer = tag.trim_prefix("v").left(12) if is_newer else ""
	_page = page if is_newer else ""
	if _http or _checking:
		return
	_file = file if is_newer and _sound(file) else {}
	if newer != was:
		_failed = 0
	_ready = not _file.is_empty() and _has_it()
	if not _ready:
		_tidy_up()


# --- Getting it
## Whether the game can do it all by itself. Otherwise the button opens the page with the download.
static func can_install() -> bool:
	return not _file.is_empty() and _failed < 2 and OS.has_feature("public") and _helper() != null


static func _helper() -> Variant:
	if _java == null and OS.get_name() == "Android" and Engine.has_singleton("JavaClassWrapper"):
		_java = Engine.get_singleton("JavaClassWrapper").wrap("io.github.amruthwo.geokart.Updater")
	return _java


## What the button says while there's a newer version.
static func words() -> String:
	if _http:
		return "DOWNLOADING %d%%" % mini(roundi(100.0 * _http.get_downloaded_bytes() / _file["size"]), 99)
	if _checking:
		return "CHECKING..."
	return ("INSTALL " if _ready else "GET VERSION ") + newer


static func get_it(tree: SceneTree) -> void:
	if _http or _checking:
		return
	if not can_install():
		OS.shell_open(_page)
	elif _ready:
		_look_over(tree)
	else:
		_download(tree)


## True once, right after a download. Someone who went racing meanwhile finds the button instead.
static func arrived() -> bool:
	var now := Time.get_ticks_msec() - _done < 2000
	_done = -AGAIN
	return now


static func _path() -> String:
	return FOLDER.path_join("GeoKart-%s.apk" % newer.validate_filename())


static func _has_it() -> bool:
	var file := FileAccess.open(_path(), FileAccess.READ) if FileAccess.file_exists(_path()) else null
	return file != null and file.get_length() == int(_file["size"])


static func _tidy_up() -> void:
	for old in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else PackedStringArray():
		DirAccess.remove_absolute(FOLDER.path_join(old))


static func _download(tree: SceneTree) -> void:
	_tidy_up()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	said = "DOWNLOADING %d MB..." % roundi(_file["size"] / 1e6)
	_http = HTTPRequest.new()
	_http.process_mode = Node.PROCESS_MODE_ALWAYS
	_http.use_threads = true
	_http.download_chunk_size = 1 << 18
	_http.body_size_limit = int(_file["size"]) + 1
	_http.download_file = _path()
	_http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
		_http.queue_free()
		_http = null
		if result == HTTPRequest.RESULT_SUCCESS and code == 200 and _has_it():
			_fresh = true
			_look_over(tree)
		else:
			_give_up())
	_http.ready.connect(func() -> void:
		if _http.request(_file["at"], ["User-Agent: GeoKart"]) != OK:
			_http.queue_free()
			_http = null
			_give_up())
	tree.root.add_child.call_deferred(_http)


## Checks a file that's here, away from the game's own thread because it takes a moment. Then Android gets it.
static func _look_over(tree: SceneTree) -> void:
	_checking = true
	var path := _path()
	var sum: String = _file["sum"]
	var task := WorkerThreadPool.add_task(func() -> void:
		var fine := FileAccess.get_sha256(path) == sum
		_looked_over.call_deferred(fine))
	# Someone has to wait for it, or its memory stays taken.
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)


static func _looked_over(fine: bool) -> void:
	_checking = false
	if not fine:
		_fresh = false
		_give_up()
		return
	_ready = true
	said = "READY TO INSTALL"
	if _fresh:
		_fresh = false
		_done = Time.get_ticks_msec()
	else:
		install()


## Android asks the player whether to install it, and the first time also whether GeoKart may do that.
static func install() -> void:
	if not _helper().install(LowerScreen._activity(), ProjectSettings.globalize_path(_path())):
		_failed = 2
		_give_up()


static func _give_up() -> void:
	_ready = false
	_failed += 1
	_tidy_up()
	said = "THAT DIDN'T WORK. TRY AGAIN" if _failed < 2 else "GET IT FROM THE WEBSITE INSTEAD"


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
