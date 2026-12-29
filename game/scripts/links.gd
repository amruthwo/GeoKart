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


## Hands over what was copied. In a browser that takes a tap on a button of the page's own.
static func paste(then: Callable) -> void:
	if not OS.has_feature("web"):
		then.call(DisplayServer.clipboard_get())
		return
	_wants = then
	if _back == null:
		_back = JavaScriptBridge.create_callback(func(got: Array) -> void:
			if _wants.is_valid() and not got.is_empty():
				_wants.call_deferred(str(got[0])))
	var page: Variant = JavaScriptBridge.get_interface("GEOKART_LINKS")
	if page:
		page.paste(_back)
