extends RefCounted
## One Back path for the menus (P1-05). Screens open on top of each other and are kept in a stack. Back (Esc, the pad's
## B, Android Back: all of them ui_cancel) closes the top screen, and focus returns to the control that opened it.
## Closing a screen that is not on top only removes it from the stack, so focus stays where the player is.
##   var router := load("res://scripts/ui/screen_router.gd").new()
##   router.push(overlay, button_that_opened_it, hide_callable)   # hide_callable is optional (default: visible = false)
##   router.back()                                                  # from _unhandled_input on ui_cancel
## Transitions: a push fades the screen in and a pop fades it out (160-200 ms). With Reduce Motion on, both are a cut.
## A screen that is fading out takes no input; its hide runs when the fade ends, then focus goes to the opener.
## While a screen fades out, Back is still consumed (back() returns true and closes nothing), so one press never closes
## twice and never reaches the game underneath (the pause toggle). A push of a screen that is still fading out ends that
## fade at once (its hide runs, the mouse comes back) and then opens it again.

const FADE_IN := 0.18    # seconds
const FADE_OUT := 0.16

var _stack: Array = []   # [{screen, opener, hide}], bottom first
var _leaving: Array = []  # [{screen, opener, hide, mouse}]: screens fading out after pop(), oldest first


func push(screen: Control, opener: Control = null, hide: Callable = Callable()) -> void:
	if screen == null or _index_of(screen) >= 0:
		return
	# P1-05 edge: this screen is still fading out from pop(). Finish that pop now, so its hide runs and its mouse
	# comes back, and the new push is not undone by the old fade (its tween is killed in _kill below).
	_cancel_leave(screen)
	_stack.append({"screen": screen, "opener": opener, "hide": hide})
	screen.visible = true
	_set_live(screen, true)
	var base := _base_alpha(screen)
	_kill(screen)
	if _reduce_motion() or not screen.is_inside_tree():
		screen.modulate.a = base
		return
	screen.modulate.a = 0.0
	var tw := screen.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(screen, "modulate:a", base, FADE_IN)
	screen.set_meta("router_tween", tw)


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
	var opener := entry["opener"] as Control
	if not is_instance_valid(sc) or _reduce_motion() or not sc.is_inside_tree():
		if is_instance_valid(sc):
			_kill(sc)
		_hide(sc, hide)
		_focus_opener(opener, was_top)
		return true
	# leaving: no input and no clicks while the screen fades out
	_set_live(sc, false)
	var mouse_before := sc.mouse_filter
	sc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill(sc)
	_leaving.append({"screen": sc, "opener": opener, "hide": hide, "mouse": mouse_before})
	var tw := sc.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(sc, "modulate:a", 0.0, FADE_OUT)
	tw.tween_callback(func() -> void:
		_finish_leave(sc, was_top))
	sc.set_meta("router_tween", tw)
	return true


## The one Back action: closes the top screen. Returns true when a screen was closed, or when a screen is still fading
## out (the press is used up, so the caller consumes the event and nothing closes twice).
func back() -> bool:
	# Prune freed screens first, so a stale fade never swallows Back forever.
	_leaving = _leaving.filter(func(e: Dictionary) -> bool: return is_instance_valid(e["screen"]))
	# A screen is still fading out: consume this press and close nothing else (no double close).
	if not _leaving.is_empty():
		return true
	if _stack.is_empty():
		return false
	return pop()


## Drop a screen from the stack without hiding it (for a screen that closed itself).
func forget(screen: Control) -> void:
	var idx := _index_of(screen)
	if idx >= 0:
		_stack.remove_at(idx)


## The fade-out ended: hide the screen, give its mouse back, run its hide and send focus to the opener.
func _finish_leave(sc: Control, was_top: bool) -> void:
	var entry: Dictionary = _take_leave(sc)
	if entry.is_empty() or not is_instance_valid(sc):
		return
	sc.mouse_filter = int(entry["mouse"])
	sc.modulate.a = _base_alpha(sc)
	_hide(sc, entry["hide"])
	_set_live(sc, true)   # input is back for the next time it is shown
	_focus_opener(entry["opener"], was_top)


## A push of a screen that is still fading out: end that fade now (hide runs, mouse comes back), without moving focus.
func _cancel_leave(screen: Control) -> void:
	var entry: Dictionary = _take_leave(screen)
	if entry.is_empty():
		return
	_kill(screen)
	if is_instance_valid(screen):
		screen.mouse_filter = int(entry["mouse"])
		screen.modulate.a = _base_alpha(screen)
	_hide(screen, entry["hide"])


func _take_leave(sc: Control) -> Dictionary:
	for i in _leaving.size():
		if _leaving[i]["screen"] == sc:
			var entry: Dictionary = _leaving[i]
			_leaving.remove_at(i)
			return entry
	return {}


func _hide(sc: Control, hide: Callable) -> void:
	if hide.is_valid():
		hide.call()
	elif is_instance_valid(sc):
		sc.visible = false


func _focus_opener(opener: Control, was_top: bool) -> void:
	if was_top and is_instance_valid(opener) and opener.is_visible_in_tree() and opener.focus_mode != Control.FOCUS_NONE:
		opener.grab_focus()


func _index_of(screen: Control) -> int:
	for i in _stack.size():
		if _stack[i]["screen"] == screen:
			return i
	return -1


## The alpha a screen rests at (remembered before any fade touches it).
func _base_alpha(sc: Control) -> float:
	if not sc.has_meta("router_base"):
		sc.set_meta("router_base", sc.modulate.a)
	return float(sc.get_meta("router_base"))


func _kill(sc: Control) -> void:
	if sc.has_meta("router_tween"):
		var old: Variant = sc.get_meta("router_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		sc.remove_meta("router_tween")


## A screen that fades out must not take Esc or pad input while it does (Settings reads input in _input).
func _set_live(sc: Control, live: bool) -> void:
	sc.set_process_input(live)
	sc.set_process_unhandled_input(live)


## Reduce Motion (the bool, or the strength past one half) turns the fades into cuts.
func _reduce_motion() -> bool:
	var loop := Engine.get_main_loop()
	if not (loop is SceneTree):
		return false
	var a11y := (loop as SceneTree).root.get_node_or_null("A11y")
	if a11y == null:
		return false
	var strength: Variant = a11y.get("reduce_motion_strength")
	return bool(a11y.get("reduce_motion")) or ((strength is float or strength is int) and float(strength) > 0.5)
