class_name WebPage
extends RefCounted
## The game's side of web/shell.html. Everywhere but in a browser it does nothing.

static var asking := false  ## the typing sheet is open, so a resize is only the keyboard

static var _page: JavaScriptObject
static var _leaving: JavaScriptObject  # the page holds no reference of its own
static var _answer: JavaScriptObject


static func page() -> JavaScriptObject:
	if _page == null and OS.has_feature("web"):
		_page = JavaScriptBridge.get_interface("snek")
	return _page


## `save` runs when the page is hidden or closed. The page then gives the engine one last frame,
## which is when files reach the browser's storage.
static func on_leave(save: Callable) -> void:
	if page() == null:
		return
	_leaving = JavaScriptBridge.create_callback(func(_args: Array) -> void: save.call())
	_page.listen(_leaving)


## Whether text is typed into the page's own field, which a phone keyboard cannot cover.
static func types() -> bool:
	return page() != null and DisplayServer.is_touchscreen_available()


## `answer` receives the text, and is not called after Cancel. `done` always runs last.
static func ask(title: String, text: String, limit: int, lines: bool, button: String, answer: Callable, done: Callable) -> void:
	asking = true
	_answer = JavaScriptBridge.create_callback(func(args: Array) -> void:
		asking = false
		if args[0] != null:
			answer.call(str(args[0]))
		done.call())
	_page.ask(title, text, limit, lines, button, _answer)


## Returns whether the text really reached the clipboard.
static func copy(text: String) -> bool:
	if page():
		return _page.copy(text)
	DisplayServer.clipboard_set(text)
	return true


## False in private windows and wherever the browser refuses storage to the page.
static func keeps_saves() -> bool:
	return page() == null or OS.is_userfs_persistent()
