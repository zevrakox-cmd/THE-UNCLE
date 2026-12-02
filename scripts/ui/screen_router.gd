extends RefCounted
## One Back path for the menus (P1-05). Screens open on top of each other and are kept in a stack. Back (Esc, the pad's
## B, Android Back: all of them ui_cancel) closes the top screen, and focus returns to the control that opened it.
## Closing a screen that is not on top only removes it from the stack, so focus stays where the player is.
##   var router := load("res://scripts/ui/screen_router.gd").new()
##   router.push(overlay, button_that_opened_it, hide_callable)   # hide_callable is optional (default: visible = false)
##   router.back()                                                  # from _unhandled_input on ui_cancel

var _stack: Array = []   # [{screen, opener, hide}], bottom first


func push(screen: Control, opener: Control = null, hide: Callable = Callable()) -> void:
	if screen == null or _index_of(screen) >= 0:
		return
	_stack.append({"screen": screen, "opener": opener, "hide": hide})
	screen.visible = true


func depth() -> int:
	return _stack.size()


func is_open(screen: Control) -> bool:
	return _index_of(screen) >= 0


## The screen on top, or null when the menu is at its root.
func top() -> Control:
	if _stack.is_empty():
		return null
	return _stack.back()["screen"] as Control


## Close one screen (the top one when none is given). Returns false when nothing was open.
func pop(screen: Control = null) -> bool:
	if _stack.is_empty():
		return false
	var idx := _stack.size() - 1 if screen == null else _index_of(screen)
	if idx < 0:
		return false
	var was_top := idx == _stack.size() - 1
	var entry: Dictionary = _stack[idx]
	_stack.remove_at(idx)
	var sc := entry["screen"] as Control
	var hide: Callable = entry["hide"]
	if hide.is_valid():
		hide.call()
	elif is_instance_valid(sc):
		sc.visible = false
	var opener := entry["opener"] as Control
	if was_top and is_instance_valid(opener) and opener.is_visible_in_tree() and opener.focus_mode != Control.FOCUS_NONE:
		opener.grab_focus()
	return true


## The one Back action: closes the top screen. Returns true when a screen was closed (the caller then consumes the event).
func back() -> bool:
	return pop()


## Drop a screen from the stack without hiding it (for a screen that closed itself).
func forget(screen: Control) -> void:
	var idx := _index_of(screen)
	if idx >= 0:
		_stack.remove_at(idx)


func _index_of(screen: Control) -> int:
	for i in _stack.size():
		if _stack[i]["screen"] == screen:
			return i
	return -1
