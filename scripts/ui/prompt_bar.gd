extends HBoxContainer
## Prompt bar (P1-05): the verbs a menu accepts, at the bottom of the screen. Each entry is a keycap plus a verb.
## The keycap follows the device in the player's hands: a pad label (Gamepad.glyph) once a pad was used last, the
## keyboard key otherwise. The bar re-labels itself on Gamepad.device_changed and hides on phones, where the on-screen
## buttons take over.
##   var bar := load("res://scripts/ui/prompt_bar.gd").new()
##   bar.set_verbs([{"action": "ui_accept", "key": "Enter", "text": "Select"}, {"action": "ui_cancel", "key": "Esc", "text": "Back"}])

const GFX := preload("res://scripts/systems/graphics_settings.gd")
const UI := preload("res://scripts/ui/chilla_ui.gd")
const Pad := preload("res://scripts/systems/gamepad.gd")

var _verbs: Array = []   # [{action, key, text}]
var _pad_hooked := false


func _ready() -> void:
	add_theme_constant_override("separation", 26)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hook_device()
	_rebuild()


## Verbs are shown left to right (right to left under Urdu, through the container's layout direction).
func set_verbs(verbs: Array) -> void:
	_verbs = verbs.duplicate(true)
	_rebuild()


## The verbs currently shown, for tests and for the menus that check what they offer.
func verb_count() -> int:
	return _verbs.size()


func glyph_texts() -> Array:
	var out: Array = []
	for keycap in find_children("*", "PanelContainer", true, false):
		if keycap.has_meta("glyph"):
			out.append(String(keycap.get_meta("glyph")))
	return out


func _hook_device() -> void:
	if _pad_hooked:
		return
	var a := get_node_or_null("/root/A11y")
	var pad: Node = a.get_node_or_null("Gamepad") if a != null else null
	if pad != null and pad.has_signal("device_changed") and not pad.is_connected("device_changed", _on_device):
		pad.connect("device_changed", _on_device)
		_pad_hooked = true


func _on_device(_using_pad: bool) -> void:
	_rebuild()


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	visible = not GFX.is_mobile() and not _verbs.is_empty()
	for v: Dictionary in _verbs:
		var glyph := Pad.glyph(String(v.get("action", "")), String(v.get("key", "")))
		add_child(_verb_pair(glyph, String(v.get("text", ""))))


func _verb_pair(glyph: String, verb: String) -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 8)
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", UI.flat(Color(0.06, 0.05, 0.05, 0.9), UI.LINE, 1, Vector2(8, 2)))
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.set_meta("glyph", glyph)
	var key := UI.label(glyph, 13, UI.BONE)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_child(key)
	pair.add_child(cap)
	pair.add_child(UI.label(verb, 14, UI.DIM))
	return pair
