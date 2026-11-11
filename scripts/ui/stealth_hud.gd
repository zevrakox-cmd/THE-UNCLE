extends CanvasLayer
## Stealth HUD (bottom-left): how visible the player is right now, and whether the Uncle is hunting.
## Reads player.get_stealth_visibility() (0 hidden .. 1.25 sprinting) and the Guest's state.

const UI := preload("res://scripts/ui/chilla_ui.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
var player: Node
var _bar: ColorRect
var _bar_bg: ColorRect
var _text: Label
var _hunt: Label


func setup(p: Node) -> void:
	player = p
	layer = 55
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.position = Vector2(28, -86)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate = Color(1, 1, 1, 0.55)   # slightly transparent so it never competes with the scene
	add_child(box)
	_text = UI.label("EXPOSED", 15, UI.BONE)
	box.add_child(_text)
	_bar_bg = ColorRect.new()
	_bar_bg.color = Color(0.12, 0.11, 0.11, 0.9)
	_bar_bg.position = Vector2(0, 24)
	_bar_bg.size = Vector2(150, 6)
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_bar_bg)
	_bar = ColorRect.new()
	_bar.color = UI.BLOOD
	_bar.position = Vector2(0, 24)
	_bar.size = Vector2(150, 6)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_bar)
	_hunt = UI.label("", 15, UI.BLOOD_HI)
	_hunt.position = Vector2(0, 36)
	box.add_child(_hunt)


func _process(_delta: float) -> void:
	if player == null or not is_instance_valid(player) or not player.has_method("get_stealth_visibility"):
		return
	var v: float = float(player.call("get_stealth_visibility"))
	_bar.size.x = 150.0 * clampf(v / 1.25, 0.0, 1.0)
	var label := "HIDDEN" if v <= 0.0 else ("QUIET" if v < 0.5 else ("SNEAKING" if v < 0.9 else ("EXPOSED" if v < 1.1 else "LOUD")))
	_text.text = I18N.t(label)
	_text.add_theme_color_override("font_color", UI.DIM if v <= 0.0 else (UI.BONE if v < 0.9 else UI.BLOOD_HI))
	var hunted := false
	for g in get_tree().get_nodes_in_group("guest"):
		if "state" in g and int(g.get("state")) == 2:
			hunted = true
			break
	_hunt.text = I18N.t("HE SEES YOU") if hunted else ""
