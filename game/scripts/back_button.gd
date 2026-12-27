class_name BackButton
extends RefCounted
## Android's back button and back swipe. From Android 16 on, apps made for it have to ask to hear about them,
## which Godot 4.7 doesn't do: the game would just close.

static var _hook: Variant = null
static var _last := -1000


static func listen() -> void:
	if _hook != null or OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") or int(OS.get_version().get_slice(".", 0)) < 16:
		return
	var java: Object = Engine.get_singleton("JavaClassWrapper")
	var activity: Variant = Engine.get_singleton("AndroidRuntime").getActivity()
	if activity == null:
		return
	_hook = java.create_sam_callback("android.window.OnBackInvokedCallback", _pressed)
	if _hook != null:
		activity.getOnBackInvokedDispatcher().registerOnBackInvokedCallback(0, _hook)
	if java.get_exception() != null:
		push_warning("The back button can't be heard")


## Comes from Android's own thread.
static func _pressed() -> void:
	_tell.call_deferred()


static func _tell() -> void:
	if Time.get_ticks_msec() - _last < 250:
		return
	_last = Time.get_ticks_msec()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
