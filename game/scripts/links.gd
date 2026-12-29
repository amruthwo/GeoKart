class_name Links
extends RefCounted
## Links that open the game, and getting messages in and out of it.

static var _java: Variant = null
static var _looked := false
static var _wants := Callable()
static var _back: Variant = null      ## the browser calls this, so it has to stay around


static func _helper() -> Variant:
	if not _looked:
		_looked = true
		if OS.get_name() == "Android" and Engine.has_singleton("JavaClassWrapper"):
			_java = Engine.get_singleton("JavaClassWrapper").wrap("io.github.amruthwo.geokart.Links")
	return _java


## The link that opened the game, once, or "".
static func take() -> String:
	if _helper() != null:
		return str(_helper().take(LowerScreen._activity()))
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("window.GEOKART_LINKS ? GEOKART_LINKS.take() : ''", true))
	return ""


## Whether sharing brings up a sheet of its own, so there's no need to say it was copied.
static func sheets() -> bool:
	return _helper() != null or OS.has_feature("web")


static func share(words: String) -> void:
	if _helper() != null:
		DisplayServer.clipboard_set(words)
		_helper().share(LowerScreen._activity(), words)
	elif OS.has_feature("web"):
		JavaScriptBridge.eval("window.GEOKART_LINKS && GEOKART_LINKS.share(%s)" % JSON.stringify(words), true)
	else:
		DisplayServer.clipboard_set(words)


## Sends a picture along with some words. Returns what to tell the player.
static func share_picture(picture: Image, words: String, file: String) -> String:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.GEOKART_LINKS && GEOKART_LINKS.card('%s', %s, %s)" % [Marshalls.raw_to_base64(picture.save_png_to_buffer()), JSON.stringify(words), JSON.stringify(file)], true)
		return ""
	if _helper() != null:
		# Only the last one is kept here. The one they sent has its own place.
		var cards := OS.get_user_data_dir() + "/cards"
		DirAccess.make_dir_recursive_absolute(cards)
		for old in DirAccess.get_files_at(cards):
			DirAccess.remove_absolute(cards.path_join(old))
		var at := cards.path_join(file)
		if picture.save_png(at) != OK or not _helper().sharePicture(LowerScreen._activity(), at, words):
			return "THE PICTURE COULDN'T BE SENT. TRY THE LINK"
		return ""
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if picture.save_png(folder.path_join(file)) != OK:
		return "THE PICTURE COULDN'T BE SAVED"
	return "SAVED WITH YOUR PICTURES AS " + file


## Lets the player pick a picture and hands over what the code in it says, or "" when there is none.
static func pick_picture(then: Callable) -> void:
	DisplayServer.file_dialog_show("PICK A GHOST CARD", "" if OS.get_name() == "Android" else OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Pictures;image/png,image/jpeg,image/webp"]), func(ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if ok and not paths.is_empty():
			then.call_deferred(read_picture(FileAccess.get_file_as_bytes(paths[0]))))


static func read_picture(bytes: PackedByteArray) -> String:
	if bytes.size() < 100 or bytes.size() > 40000000:
		return ""
	var picture := Image.new()
	var result := FAILED
	if bytes[0] == 0x89:
		result = picture.load_png_from_buffer(bytes)
	elif bytes[0] == 0xFF:
		result = picture.load_jpg_from_buffer(bytes)
	elif bytes.slice(0, 4).get_string_from_ascii() == "RIFF":
		result = picture.load_webp_from_buffer(bytes)
	return QrCode.read(picture) if result == OK and not picture.is_empty() else ""


## Hands over what was copied. In a browser that takes a tap on a button of the page's own.
static func paste(then: Callable, cards := false) -> void:
	if not OS.has_feature("web"):
		then.call(DisplayServer.clipboard_get())
		return
	_wants = then
	if _back == null:
		_back = JavaScriptBridge.create_callback(func(got: Array) -> void:
			if _wants.is_valid() and not got.is_empty():
				var words := str(got[0])
				# A picture comes as text, too.
				if words.begins_with("PICTURE:"):
					words = read_picture(Marshalls.base64_to_raw(words.trim_prefix("PICTURE:")))
				_wants.call_deferred(words))
	var page: Variant = JavaScriptBridge.get_interface("GEOKART_LINKS")
	if page:
		page.paste(_back, cards)
