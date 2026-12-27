class_name WebKeys
## Typing on a phone in a browser, which doesn't say how tall its keyboard is.

const CLEAR := 130.0        ## how far down the screen a text box can be and still be seen

static var _open := false   ## the keyboard has come up for the box being typed in


## How far to raise a page so this box stays above the keyboard. Lets go of the box once the keyboard has been
## put away, because otherwise tapping it again wouldn't bring the keyboard back.
static func lift(box: LineEdit) -> float:
	if box == null:
		_open = false
		return 0.0
	var typing := bool(JavaScriptBridge.eval("!!document.activeElement && ['INPUT', 'TEXTAREA'].includes(document.activeElement.tagName)", true))
	if _open and not typing:
		_open = false
		box.release_focus()
		return 0.0
	_open = typing
	return maxf(box.position.y + box.size.y / 2.0 - CLEAR, 0.0) if typing else 0.0
