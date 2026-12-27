class_name Diary
extends RefCounted
## In a browser: notes on tracks and memory, for finding out why a phone reloads the page. See tools/diary.js.

static var _wait := 0.0
static var _told: Variant = null


## Call every frame.
static func keep(dt: float, track: String, doing: String, seconds: float) -> void:
	_wait -= dt
	if _wait > 0.0 or not OS.has_feature("web"):
		return
	_wait = 3.0
	var graphics := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) + Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)
	JavaScriptBridge.eval("window.GEOKART_DIARY && GEOKART_DIARY.note(%s, %s, %.1f, %d)" % [JSON.stringify(track.left(24)), JSON.stringify(doing), seconds, int(graphics)], true)


## The visits before this one, newest first, each a title and lines about it.
static func told() -> Array:
	if _told == null:
		var got: Variant = JSON.parse_string(str(JavaScriptBridge.eval("window.GEOKART_DIARY ? JSON.stringify(GEOKART_DIARY.told()) : '[]'", true))) if OS.has_feature("web") else []
		_told = got if got is Array else []
	return _told
