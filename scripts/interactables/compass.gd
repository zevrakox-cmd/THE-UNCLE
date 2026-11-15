extends Interactable
const I18N := preload("res://scripts/systems/i18n.gd")

## A compass on the side table in the entry hall. When interacted, opens a
## small compass overlay that "points" toward the current story objective.
## The objective is determined at runtime by walking the act state — early
## game it points to the basement fuse box (where the player needs to go to
## restore lights), mid game to the car in the backyard (Act 4 escape), and
## late game to the upstairs bedroom (the respawn point).
##
## Mechanics:
##   * Renders a small floating overlay (top-right) with a rotating needle.
##   * The needle points toward the world position of the current objective.
##   * Each frame the overlay rotates to match the player's yaw so the needle
##     visually tracks the right direction relative to the player's facing.
##   * Closes on [E] or [Esc] (same input pattern as family_photo.gd).

const OBJECTIVE_BY_PHASE := {
	0: "fuse_box",     # ACT_1 — restore power in the basement
	1: "fuse_box",     # ACT_2 — still pointing at the fuse (if not done)
	2: "car",          # ACT_3 — escape
	3: "bedroom",      # ACT_4 — hide in your room
	4: "bedroom",
}

var _overlay: Control = null
var _needle: Control = null
var _poll: Timer = null
var _last_phase: int = -1

func _ready() -> void:
	super._ready()
	add_to_group("compass")
	prompt = "Use Compass"

func interact() -> void:
	_build_overlay()
	Game.set_meta("compass_close_pending", true)
	_install_close_poller()

func _get_objective_position() -> Vector3:
	# Look up the node matching the current phase's objective group.
	var phase_int: int = 0
	if Night != null:
		phase_int = int(Night.phase)
	var group: String = OBJECTIVE_BY_PHASE.get(phase_int, "fuse_box")
	var node := get_tree().get_first_node_in_group(group)
	if node == null:
		# Fallback — try common groups
		node = get_tree().get_first_node_in_group("fuse_box")
	if node == null:
		return Vector3.ZERO
	return (node as Node3D).global_position

func _get_objective_label() -> String:
	var phase_int: int = 0
	if Night != null:
		phase_int = int(Night.phase)
	match phase_int:
		0:
			return "BASEMENT — the fuse box"
		1:
			return "BASEMENT — restore the lights"
		2:
			return "BACKYARD — the car"
		3, 4:
			return "UPSTAIRS — your room"
		_:
			return "..."

# ------------------------------------------------------------------------------
# Overlay: a small floating compass in the top-right corner. The needle is a
# triangle that rotates around the disc center.
# ------------------------------------------------------------------------------
func _build_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = Control.new()
	_overlay.name = "CompassOverlay"
	_overlay.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_overlay.offset_left = -260.0
	_overlay.offset_right = -40.0
	_overlay.offset_top = 100.0
	_overlay.offset_bottom = 320.0
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game._ui.add_child(_overlay)
	# Brass disc background
	var disc := ColorRect.new()
	disc.color = Color(0.10, 0.08, 0.05, 0.95)
	disc.set_anchors_preset(Control.PRESET_FULL_RECT)
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(disc)
	# Outer brass
	var brass := ColorRect.new()
	brass.color = Color(0.55, 0.42, 0.18)
	brass.set_anchors_preset(Control.PRESET_FULL_RECT)
	brass.offset_left = -6.0
	brass.offset_right = 6.0
	brass.offset_top = -6.0
	brass.offset_bottom = 6.0
	brass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(brass)
	# Cardinal labels (N E S W) — small labels around the rim.
	var center := Vector2(_overlay.size.x * 0.5, _overlay.size.y * 0.5)
	for d in ["N", "E", "S", "W"]:
		var lbl := Label.new()
		lbl.text = d
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(0.85, 0.78, 0.55))
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.set_anchors_preset(Control.PRESET_CENTER)
		match d:
			"N":
				lbl.position = center + Vector2(-7, -65)
			"E":
				lbl.position = center + Vector2(60, -10)
			"S":
				lbl.position = center + Vector2(-7, 45)
			"W":
				lbl.position = center + Vector2(-75, -10)
		_overlay.add_child(lbl)
	# The needle — a small red triangle that we rotate.
	_needle = Control.new()
	_needle.name = "Needle"
	_needle.set_anchors_preset(Control.PRESET_CENTER)
	_needle.offset_left = -8.0
	_needle.offset_right = 8.0
	_needle.offset_top = -55.0
	_needle.offset_bottom = 55.0
	_needle.pivot_offset = Vector2(8, 55)
	_needle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_needle)
	var needle_vis := ColorRect.new()
	needle_vis.color = Color(0.85, 0.15, 0.15)
	needle_vis.set_anchors_preset(Control.PRESET_FULL_RECT)
	needle_vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_needle.add_child(needle_vis)
	# Title above the disc
	var title := Label.new()
	title.text = I18N.t("COMPASS")
	I18N.style_text(title, I18N.ui_lang(), title.get_theme_font_size("font_size"))
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.55))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 4.0
	title.offset_bottom = 24.0
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(title)
	# Objective label below
	var obj := Label.new()
	obj.name = "Objective"
	obj.text = _get_objective_label()
	obj.add_theme_font_size_override("font_size", 12)
	obj.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	obj.offset_top = -32.0
	obj.offset_bottom = -8.0
	obj.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(obj)
	# Fade in
	_overlay.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 1.0, 0.2)

func _process(_delta: float) -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	_update_needle_rotation()
	_update_objective_text()

func _update_needle_rotation() -> void:
	if _needle == null or Game == null or Game.player == null:
		return
	var target := _get_objective_position()
	if target == Vector3.ZERO:
		return
	var origin := Game.player.global_position
	var to := (target - origin)
	# Project onto XZ plane (top-down compass).
	var dx := to.x
	var dz := to.z
	var bearing_rad := atan2(dx, -dz)  # 0 = north
	# Subtract player yaw so the needle reads relative to where the player
	# is facing (north stays up on screen).
	var player_yaw: float = 0.0
	# player has a Camera3D child; we read its rotation_degrees.y
	for child in Game.player.get_children():
		if child is Camera3D:
			player_yaw = deg_to_rad((child as Camera3D).rotation_degrees.y)
			break
	# Final rotation: bearing - yaw. Positive rotation = clockwise on screen.
	var rot := bearing_rad - player_yaw
	_needle.rotation = rot

func _update_objective_text() -> void:
	if _overlay == null:
		return
	var phase_int: int = 0
	if Night != null:
		phase_int = int(Night.phase)
	if phase_int == _last_phase:
		return
	_last_phase = phase_int
	var obj := _overlay.get_node_or_null("Objective")
	if obj != null and obj is Label:
		(obj as Label).text = _get_objective_label()

func _install_close_poller() -> void:
	if _poll and is_instance_valid(_poll):
		return
	_poll = Timer.new()
	_poll.wait_time = 0.05
	_poll.one_shot = false
	_poll.autostart = true
	_poll.timeout.connect(_poll_close.bind(_poll))
	Game.add_child(_poll)

func _poll_close(poll: Timer) -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		poll.queue_free()
		if poll == _poll:
			_poll = null
		Game.set_meta("compass_close_pending", false)
		return
	if not Game.has_meta("compass_close_pending") or not Game.get_meta("compass_close_pending", false):
		poll.queue_free()
		if poll == _poll:
			_poll = null
		_overlay.queue_free()
		_overlay = null
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_cancel"):
		Game.set_meta("compass_close_pending", false)
		poll.queue_free()
		if poll == _poll:
			_poll = null
		var t := create_tween()
		t.tween_property(_overlay, "modulate:a", 0.0, 0.15)
		t.tween_callback(func() -> void:
			if _overlay and is_instance_valid(_overlay):
				_overlay.queue_free()
			_overlay = null
		)

func _dummy_close_brace_compass() -> void:
	pass
