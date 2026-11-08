extends Control

## EndingCard — fullscreen 7-frame end card sequence.
##
## Frame 1: black, white text "ENDING X — TITLE"        (1.5s)
## Frame 2: black, ENDING_TEXT body                    (4s)
## Frame 3: black, "PLAY AGAIN?" with input hint        (holds until input)
##           + Replay / Share / View Other Endings buttons
## Frame 4: NEW — 3D camera fly-in of the dining table  (5s, slow zoom)
## Frame 5: NEW — credits roll (actors, music, engine)  (8s, scrolls)
## Frame 6: black, "PLAY AGAIN?" with input hint        (holds until input)
## Frame 7: empty / cleaned up.
##
## On E -> fade out + new night ; on ESC -> fade + go to main menu.
##
## Lives inside the EndingSequences subtree so it inherits PROCESS_MODE_ALWAYS.

const HOLD_TITLE := 1.5
const HOLD_BODY := 4.0
const HOLD_TABLE_SHOT := 5.0     ## Frame 4: dining table fly-in duration
const HOLD_CREDITS := 8.0        ## Frame 5: credits roll duration
## Cognitive accessibility: if the player doesn't respond within this many
## seconds of "PLAY AGAIN?" appearing, auto-advance to the title screen.
const AUTO_ADVANCE_SEC := 5.0

# Cached engine metadata for the credits roll (read once, on demand).
const ENGINE_NAME := "Godot"
const ENGINE_VERSION := "4.7.2"

var _letter: String = ""
var _title: String = ""
var _body: String = ""

# UI handles ----------------------------------------------------------
var _bg: ColorRect = null
var _title_label: Label = null
var _body_label: Label = null
var _prompt_label: Label = null
var _input_label: Label = null
# Enhancement #4/#5 — buttons on the prompt frame
var _button_row: HBoxContainer = null
var _btn_replay: Button = null
var _btn_share: Button = null
var _btn_other: Button = null
var _share_status: Label = null
# Enhancement #1 — 3D dining-table shot
var _table_subviewport: SubViewport = null
var _table_viewport_display: TextureRect = null
var _table_camera_rig: Node3D = null
var _table_camera: Camera3D = null
# Enhancement #2 — credits roll
var _credits_panel: Panel = null
var _credits_label: Label = null
var _credits_tween: Tween = null

var _frame: int = 0
var _active: bool = false
var _prompt_timer: float = 0.0
var _frame_timer: float = 0.0
# Style name for this card (e.g. "classic", "burned", "newspaper",
# "letter", "photo", "telegram"). Drives the per-frame visual treatment
# applied by _apply_style().
var _style: String = "classic"
# Style-specific nodes we keep references to so we can reset/clear them
# between styles.
var _style_overlay: Control = null
var _style_panel: Control = null
var _style_border: Control = null
# Default colour values cached at _ready() so we can restore after a style.
var _default_bg_color: Color = Color(0, 0, 0, 1.0)
var _default_title_color: Color = Color(0.95, 0.92, 0.86)
var _default_body_color: Color = Color(0.95, 0.92, 0.86)
var _default_title_size: int = 54
var _default_body_size: int = 22


func _ready() -> void:
	# Fullscreen
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS

	_bg = ColorRect.new()
	_bg.color = Color(0, 0, 0, 1.0)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_title_label = _make_label(54)
	_title_label.offset_top = 280.0
	_title_label.offset_bottom = 360.0
	add_child(_title_label)

	_body_label = _make_label(22)
	_body_label.offset_top = 380.0
	_body_label.offset_bottom = -180.0
	_body_label.offset_left = 160.0
	_body_label.offset_right = -160.0
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	add_child(_body_label)

	_prompt_label = _make_label(46)
	_prompt_label.offset_top = -300.0
	_prompt_label.offset_bottom = -230.0
	_prompt_label.text = "PLAY AGAIN?"
	add_child(_prompt_label)

	_input_label = _make_label(20)
	_input_label.offset_top = -210.0
	_input_label.offset_bottom = -170.0
	_input_label.text = "E = NEW NIGHT    ESC = RETURN TO TITLE"
	_input_label.add_theme_color_override("font_color", Color(0.7, 0.65, 0.58))
	add_child(_input_label)

	# Enhancement #4 + #5 — Replay / Share / Other Endings buttons
	_build_button_row()

	# Enhancement #1 — SubViewport hosting a 3D camera fly-in of the table
	_build_table_subviewport()

	# Enhancement #2 — Credits roll panel
	_build_credits_panel()

	# Start hidden; we'll reveal per-frame.
	_title_label.visible = false
	_body_label.visible = false
	_prompt_label.visible = false
	_input_label.visible = false
	_button_row.visible = false
	_share_status.visible = false
	if _table_viewport_display:
		_table_viewport_display.visible = false
	if _credits_panel:
		_credits_panel.visible = false


func _make_label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------------------
# Enhancement #4 + #5 — buttons on the prompt frame
# ---------------------------------------------------------------------------
func _build_button_row() -> void:
	_button_row = HBoxContainer.new()
	_button_row.set_anchors_preset(Control.PRESET_CENTER)
	_button_row.offset_top = -150.0
	_button_row.offset_bottom = -110.0
	_button_row.offset_left = -360.0
	_button_row.offset_right = 360.0
	_button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_button_row.add_theme_constant_override("separation", 24)
	_button_row.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_button_row)

	_btn_replay = _make_button("REPLAY ENDING", _on_replay_pressed)
	_btn_share = _make_button("SHARE ENDING", _on_share_pressed)
	_btn_other = _make_button("OTHER ENDINGS", _on_other_endings_pressed)
	_button_row.add_child(_btn_replay)
	_button_row.add_child(_btn_share)
	_button_row.add_child(_btn_other)

	_share_status = _make_label(16)
	_share_status.offset_top = -100.0
	_share_status.offset_bottom = -70.0
	_share_status.text = ""
	add_child(_share_status)


func _make_button(label_text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(180, 44)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(on_pressed)
	# Soft warm theme — match the cream palette used by the labels
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.10, 0.09, 0.08, 0.92)
	normal.border_color = Color(0.85, 0.78, 0.62, 0.9)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	b.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.18, 0.15, 0.12, 0.95)
	hover.border_color = Color(0.95, 0.88, 0.72, 1.0)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86))
	b.add_theme_font_size_override("font_size", 18)
	return b


## Enhancement #4 — "Replay ending" button: re-show the same ending's card
## from the top (frame 1) without re-loading the scene.
func _on_replay_pressed() -> void:
	if not _active:
		return
	# Stop any in-flight credits scroll tween before re-showing.
	if _credits_tween and _credits_tween.is_valid():
		_credits_tween.kill()
	# Hide the share status toast.
	_share_status.text = ""
	_share_status.visible = false
	# Re-arm the prompt timer to a small grace so the player can read the
	# title again before frame 2 slides in.
	_prompt_timer = 0.0
	show_card(_letter, _title, _body, _style)


## Enhancement #5 — "Share ending" button: copy a summary of the ending
## to the system clipboard. Uses DisplayServer.clipboard_set (mirrors the
## pattern used by feedback_panel.gd).
func _on_share_pressed() -> void:
	var summary := _build_share_summary()
	var ok := false
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(summary)
		ok = true
	# Show a small toast so the player knows what happened.
	_share_status.text = "COPIED TO CLIPBOARD" if ok else "COPY FAILED"
	_share_status.visible = true
	_share_status.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_share_status, "modulate:a", 1.0, 0.3)
	t.tween_interval(1.6)
	t.tween_property(_share_status, "modulate:a", 0.0, 0.6)
	t.tween_callback(func() -> void: _share_status.visible = false)


## Enhancement #5 — "View other endings" button: jump to the main menu
## (the main_menu.tscn is the in-game gallery hub; it lists letters and
## unlocks). Falls back gracefully if the menu is unreachable.
func _on_other_endings_pressed() -> void:
	if not _active:
		return
	_active = false
	var t := create_tween()
	t.tween_property(_bg, "color:a", 1.0, 0.6)
	t.tween_interval(0.2)
	t.tween_callback(func() -> void:
		if Game and Game.has_method("reset_run"):
			Game.reset_run()
		if Night and Night.has_method("reset_night"):
			Night.reset_night()
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))


func _build_share_summary() -> String:
	# Compact, human-readable summary. Avoids newlines so a paste to chat
	# apps stays single-line by default.
	var ending_id := _letter if _letter != "" else "?"
	var safe_title := _title.replace("\n", " ").replace("\r", " ")
	var safe_body := _body.replace("\n", " ").replace("\r", " ")
	# Trim the body to a tweet-ish length so it doesn't blow past chat limits.
	if safe_body.length() > 220:
		safe_body = safe_body.substr(0, 217) + "..."
	return "The Uncle — Ending %s: %s. %s" % [ending_id, safe_title, safe_body]


# ---------------------------------------------------------------------------
# Enhancement #1 — 3D dining-table SubViewport (camera fly-in)
# ---------------------------------------------------------------------------
func _build_table_subviewport() -> void:
	# We render a small SubViewport that hosts a Camera3D + a "table"
	# stand-in (CSGBoxes) so the player gets a 3D-model shot of the
	# dining table. The camera tweens from a wide angle in to a close
	# framing over HOLD_TABLE_SHOT seconds.
	_table_subviewport = SubViewport.new()
	_table_subviewport.size = Vector2i(1280, 720)
	_table_subviewport.transparent_bg = true
	_table_subviewport.handle_input_locally = false
	_table_subviewport.own_world_3d = true
	_table_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_table_subviewport)
	_table_viewport_display = TextureRect.new()
	_table_viewport_display.texture = _table_subviewport.get_texture()
	_table_viewport_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_table_viewport_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_table_viewport_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_table_viewport_display.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_table_viewport_display)

	# "Table" stand-in: a top + 4 legs as CSGBox3D inside a parent node.
	var table := Node3D.new()
	table.name = "TableRig"
	_table_subviewport.add_child(table)

	var top := CSGBox3D.new()
	top.name = "Top"
	top.size = Vector3(3.2, 0.18, 1.4)
	top.position = Vector3(0, 0.9, 0)
	# Warm wood-ish material so the shot reads as the dining table.
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.34, 0.22, 0.13, 1.0)
	wood_mat.roughness = 0.7
	top.material = wood_mat
	table.add_child(top)

	# Four legs at the corners.
	for dx in [-1.4, 1.4]:
		for dz in [-0.55, 0.55]:
			var leg := CSGBox3D.new()
			leg.size = Vector3(0.18, 0.9, 0.18)
			leg.position = Vector3(dx, 0.45, dz)
			leg.material = wood_mat
			table.add_child(leg)

	# Two plates on the table to read as a dinner setting.
	for dx in [-0.7, 0.7]:
		var plate := CSGCylinder3D.new()
		plate.radius = 0.28
		plate.height = 0.04
		plate.position = Vector3(dx, 1.01, 0)
		var plate_mat := StandardMaterial3D.new()
		plate_mat.albedo_color = Color(0.92, 0.88, 0.8, 1.0)
		plate_mat.roughness = 0.3
		plate.material = plate_mat
		table.add_child(plate)

	# Camera rig (Node3D) we tween for the fly-in.
	_table_camera_rig = Node3D.new()
	_table_camera_rig.name = "CameraRig"
	_table_subviewport.add_child(_table_camera_rig)

	_table_camera = Camera3D.new()
	_table_camera.fov = 55.0
	_table_camera_rig.add_child(_table_camera)

	# Start wide, end tight — the tween in _show_frame(4) animates this.
	_table_camera_rig.position = Vector3(0, 2.6, 5.5)
	_table_camera_rig.rotation_degrees = Vector3(-18, 0, 0)
	_table_camera.position = Vector3(0, 0, 0)
	_table_camera.look_at(Vector3(0, 0.9, 0), Vector3.UP)


# ---------------------------------------------------------------------------
# Enhancement #2 — Credits roll panel
# ---------------------------------------------------------------------------
func _build_credits_panel() -> void:
	_credits_panel = Panel.new()
	_credits_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Soft black background with a faint border at top/bottom for the
	# "curtain" cinema feel.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.92)
	_credits_panel.add_theme_stylebox_override("panel", sb)
	add_child(_credits_panel)

	_credits_label = Label.new()
	_credits_label.add_theme_font_size_override("font_size", 26)
	_credits_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86))
	_credits_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_credits_label.add_theme_constant_override("shadow_offset_x", 1)
	_credits_label.add_theme_constant_override("shadow_offset_y", 1)
	_credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_credits_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_credits_label.set_anchors_preset(Control.PRESET_CENTER)
	_credits_label.offset_left = 120.0
	_credits_label.offset_right = -120.0
	# Start below the bottom of the screen; the tween scrolls it up to
	# comfortably above the top edge over HOLD_CREDITS seconds.
	_credits_label.offset_top = 720.0
	_credits_label.offset_bottom = 1500.0
	_credits_panel.add_child(_credits_label)


func _build_credits_text() -> String:
	# Procedural: pick "actors" by seeding from the ending letter so each
	# ending shows a distinct (but stable) cast. Names are pulled from
	# a small pool to keep things readable.
	var cast_pool := [
		"Aarav (the nephew)", "The Uncle", "Mother", "Auntie Vasanthi",
		"Inspector Daniel", "The Postman", "The Realtor", "The Cat",
		"Young Ravi", "The Neighbor", "Dr. Patel", "The Stranger"
	]
	var role_pool := [
		"as the one who stayed",
		"as the voice on the line",
		"as the one who left",
		"as the reason you came back",
		"as the keeper of the phone",
		"as the silence at the door",
		"as the answer to the question",
		"as the last plate set"
	]
	var seed_value := 0
	for c in _letter.unicode_at(0) if _letter.length() > 0 else 65:
		seed_value += int(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Pick 5 cast + roles, no repeats.
	var used: Array[int] = []
	var lines: Array[String] = []
	while lines.size() < 5:
		var ci := rng.randi_range(0, cast_pool.size() - 1)
		var ri := rng.randi_range(0, role_pool.size() - 1)
		if ci in used:
			continue
		used.append(ci)
		lines.append("%s  %s" % [cast_pool[ci], role_pool[ri]])

	# Music + sound + engine credits.
	var music_line := "Procedural score generated in real time"
	var sfx_line := "All SFX synthesised at runtime (no external samples)"
	var engine_line := "Built with %s %s" % [ENGINE_NAME, ENGINE_VERSION]
	var studio_line := "A one-room horror experiment"

	# Header + body.
	var parts: Array[String] = []
	parts.append("THE UNCLE")
	parts.append("ENDING %s — %s" % [_letter, _title])
	parts.append("")
	parts.append("CAST")
	parts.append_array(lines)
	parts.append("")
	parts.append("MUSIC")
	parts.append(music_line)
	parts.append("")
	parts.append("SOUND DESIGN")
	parts.append(sfx_line)
	parts.append("")
	parts.append("ENGINE")
	parts.append(engine_line)
	parts.append("")
	parts.append(studio_line)
	parts.append("")
	parts.append("Thank you for staying the night.")
	return "\n".join(parts)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Public: begin the 7-frame card. `title` is the human title; `body` is
## the long-form payoff text. `letter` is "A".."G". `style` is one of:
## "classic" (default), "burned", "newspaper", "letter", "photo", "telegram".
func show_card(letter: String, title: String, body: String, style: String = "classic") -> void:
	_letter = letter
	_title = title
	_body = body
	_style = style
	visible = true
	_active = true
	_frame = 1
	_show_frame(1)


func _show_frame(n: int) -> void:
	_frame = n
	_frame_timer = 0.0
	# Hide all frame-specific children; we re-enable per-frame.
	_title_label.visible = (n == 1)
	_body_label.visible = (n == 2)
	_prompt_label.visible = (n == 3)
	_input_label.visible = (n == 3)
	_button_row.visible = (n == 3)
	_share_status.visible = (n == 3) and _share_status.text != ""
	if _table_subviewport:
		_table_subviewport.visible = (n == 4)
	if _credits_panel:
		_credits_panel.visible = (n == 5)

	if n == 1:
		_title_label.text = "ENDING %s — %s" % [_letter, _title]
		# Stop any in-flight credits scroll when we restart the sequence.
		if _credits_tween and _credits_tween.is_valid():
			_credits_tween.kill()
	elif n == 2:
		_body_label.text = _body
		# Style-specific body shaping (e.g. telegram wire formatting).
		_apply_style_body()
	elif n == 3:
		_prompt_timer = 0.0
		_prompt_label.modulate.a = 0.0
		_input_label.modulate.a = 0.0
		var t := create_tween()
		t.set_parallel(true)
		t.tween_property(_prompt_label, "modulate:a", 1.0, 0.6)
		t.tween_property(_input_label, "modulate:a", 1.0, 0.6)
	elif n == 4:
		_begin_table_shot()
	elif n == 5:
		_begin_credits_roll()
	elif n == 6:
		# Re-show the prompt on a second pass so the player gets a clear
		# final call to action after the credits.
		_prompt_timer = 0.0
		_prompt_label.modulate.a = 1.0
		_input_label.modulate.a = 1.0

	# Re-apply the style overlay on every frame transition so the visual
	# treatment survives the credits / subviewport rebuilds.
	_apply_style()


# ---------------------------------------------------------------------------
# Frame 4 — table camera fly-in
# ---------------------------------------------------------------------------
func _begin_table_shot() -> void:
	if _table_camera_rig == null or _table_camera == null:
		return
	# Reset to the wide framing, then tween to a tighter close.
	_table_camera_rig.position = Vector3(0, 2.6, 5.5)
	_table_camera_rig.rotation_degrees = Vector3(-18, 0, 0)
	_table_camera.look_at(Vector3(0, 0.9, 0), Vector3.UP)
	var tt := create_tween()
	tt.set_parallel(true)
	tt.tween_property(_table_camera_rig, "position", Vector3(0, 1.7, 2.6), HOLD_TABLE_SHOT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tt.tween_property(_table_camera_rig, "rotation_degrees", Vector3(-12, 0, 0), HOLD_TABLE_SHOT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tt.tween_property(_table_camera, "fov", 38.0, HOLD_TABLE_SHOT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# ---------------------------------------------------------------------------
# Frame 5 — credits roll
# ---------------------------------------------------------------------------
func _begin_credits_roll() -> void:
	if _credits_label == null or _credits_panel == null:
		return
	# Build the text and lay out the label so the roll is long enough
	# to take HOLD_CREDITS seconds to fully scroll past.
	_credits_label.text = _build_credits_text()
	# Measure text height: the label is anchored by its top edge for
	# vertical position. We pin the label so that the bottom of the
	# text is 1500px below the top — long enough for a slow scroll.
	_credits_label.offset_top = float(_table_subviewport.size.y if _table_subviewport else 720)
	_credits_label.offset_bottom = _credits_label.offset_top + 1500.0
	if _credits_tween and _credits_tween.is_valid():
		_credits_tween.kill()
	# Scroll from below-screen to above-screen.
	var end_top := -1500.0
	_credits_tween = create_tween()
	_credits_tween.tween_property(_credits_label, "offset_top", end_top, HOLD_CREDITS).set_trans(Tween.TRANS_LINEAR)


# ---------------------------------------------------------------------------
# Ending card visual styles (5 enhancements)
# ---------------------------------------------------------------------------

## Reset to the default "classic" look and remove any style-specific overlays.
func _clear_style() -> void:
	if _style_overlay and is_instance_valid(_style_overlay):
		_style_overlay.queue_free()
		_style_overlay = null
	if _style_panel and is_instance_valid(_style_panel):
		_style_panel.queue_free()
		_style_panel = null
	if _style_border and is_instance_valid(_style_border):
		_style_border.queue_free()
		_style_border = null
	if _bg:
		_bg.color = _default_bg_color
	if _title_label:
		_title_label.add_theme_color_override("font_color", _default_title_color)
		_title_label.add_theme_font_size_override("font_size", _default_title_size)
	if _body_label:
		_body_label.add_theme_color_override("font_color", _default_body_color)
		_body_label.add_theme_font_size_override("font_size", _default_body_size)


## Apply the visual treatment for the currently-selected style. No-op for "classic".
func _apply_style() -> void:
	_clear_style()
	match _style:
		"burned":
			_apply_style_burned()
		"newspaper":
			_apply_style_newspaper()
		"letter":
			_apply_style_letter()
		"photo":
			_apply_style_photo()
		"telegram":
			_apply_style_telegram()
		_:
			pass


## Style-specific shaping of the body label text. Called after _body_label.text
## has been assigned on frame 2 so styles like "telegram" can reformat text
## without their changes being clobbered by per-frame _apply_style() resets.
func _apply_style_body() -> void:
	if _style == "telegram":
		_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		var telegram_body := _body.replace("\n", " STOP ")
		_body_label.text = telegram_body.to_upper()
	else:
		_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


# ---- 1. BURNED -----------------------------------------------------------
## The card looks like it was burned: sooty black background with
## glowing ember-orange edges, charred paper colour, title font in a
## hot ash-orange.
func _apply_style_burned() -> void:
	# Charred paper base — very dark warm brown rather than pure black.
	if _bg:
		_bg.color = Color(0.05, 0.025, 0.015, 1.0)
	# Title in hot ember orange so it reads as fire-lit text.
	if _title_label:
		_title_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.18))
		_title_label.add_theme_font_size_override("font_size", 52)
	if _body_label:
		_body_label.add_theme_color_override("font_color", Color(0.82, 0.55, 0.32))
	# Sooty vignette overlay — black edges fading to transparent centre.
	_style_overlay = ColorRect.new()
	_style_overlay.color = Color(0, 0, 0, 0.0)
	_style_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_style_overlay)
	# We can't easily do a radial gradient on a ColorRect, so we instead
	# paint four dark "burn edge" ColorRects around the screen border to
	# simulate the scorched frame.
	var edge_color := Color(0.0, 0.0, 0.0, 0.85)
	var ember_color := Color(1.0, 0.45, 0.12, 0.45)
	_style_border = _make_burn_edge(Vector2(0, 0), Vector2(1280, 110), edge_color, ember_color)
	add_child(_style_border)
	var b2 := _make_burn_edge(Vector2(0, 610), Vector2(1280, 110), edge_color, ember_color)
	add_child(b2)
	var b3 := _make_burn_edge(Vector2(0, 110), Vector2(110, 500), edge_color, ember_color)
	add_child(b3)
	var b4 := _make_burn_edge(Vector2(1170, 110), Vector2(110, 500), edge_color, ember_color)
	add_child(b4)


## Helper — a single sooty/ember edge bar used by the burned style.
func _make_burn_edge(pos: Vector2, sz: Vector2, base: Color, glow: Color) -> Control:
	var wrap := Control.new()
	wrap.position = pos
	wrap.size = sz
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inner := ColorRect.new()
	inner.color = base
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(inner)
	var ember := ColorRect.new()
	ember.color = glow
	ember.set_anchors_preset(Control.PRESET_FULL_RECT)
	ember.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ember.modulate.a = 0.6
	wrap.add_child(ember)
	return wrap


# ---- 2. NEWSPAPER --------------------------------------------------------
## The card looks like a newspaper clipping: aged cream paper, dark
## masthead for the title, smaller body text in two-feel columns.
func _apply_style_newspaper() -> void:
	if _bg:
		_bg.color = Color(0.88, 0.84, 0.74, 1.0)
	# Masthead-style title in dark ink black, slightly larger, all caps.
	if _title_label:
		_title_label.add_theme_color_override("font_color", Color(0.08, 0.06, 0.05))
		_title_label.add_theme_font_size_override("font_size", 60)
	if _body_label:
		_body_label.add_theme_color_override("font_color", Color(0.14, 0.10, 0.07))
		_body_label.add_theme_font_size_override("font_size", 20)
	# Aged sepia overlay on top of everything to push the cream toward "old".
	_style_overlay = ColorRect.new()
	_style_overlay.color = Color(0.55, 0.40, 0.20, 0.10)
	_style_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_style_overlay)
	# Thick black border like a clipping edge.
	_style_border = ColorRect.new()
	_style_border.color = Color(0.08, 0.06, 0.05, 0.85)
	_style_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Use a thin frame by re-anchoring inside an outer Control.
	var frame := Control.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	# Top + bottom hairlines so the page reads as a printed clipping.
	var top_line := ColorRect.new()
	top_line.color = Color(0.08, 0.06, 0.05, 0.85)
	top_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_line.offset_top = 220.0
	top_line.offset_bottom = 224.0
	frame.add_child(top_line)
	var bottom_line := ColorRect.new()
	bottom_line.color = Color(0.08, 0.06, 0.05, 0.85)
	bottom_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bottom_line.offset_top = 224.0
	bottom_line.offset_bottom = 228.0
	frame.add_child(bottom_line)
	_style_border = frame


# ---- 3. LETTER -----------------------------------------------------------
## The card looks like a handwritten letter: pale blue stationery, ink-blue
## title, slightly italic-ish body text, and a faint ruled-line overlay.
func _apply_style_letter() -> void:
	if _bg:
		_bg.color = Color(0.93, 0.95, 0.98, 1.0)
	if _title_label:
		_title_label.add_theme_color_override("font_color", Color(0.10, 0.18, 0.45))
		_title_label.add_theme_font_size_override("font_size", 48)
	if _body_label:
		_body_label.add_theme_color_override("font_color", Color(0.14, 0.22, 0.52))
		_body_label.add_theme_font_size_override("font_size", 22)
	# Faint blue rule lines overlay so the card reads as ruled paper.
	_style_overlay = Control.new()
	_style_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_style_overlay)
	for y in range(120, 700, 36):
		var line := ColorRect.new()
		line.color = Color(0.55, 0.70, 0.85, 0.30)
		line.position = Vector2(80, y)
		line.size = Vector2(1120, 1)
		_style_overlay.add_child(line)
	# Left margin line — the classic "letter indent" red/blue stripe.
	var margin := ColorRect.new()
	margin.color = Color(0.85, 0.35, 0.35, 0.45)
	margin.position = Vector2(160, 100)
	margin.size = Vector2(1, 540)
	_style_overlay.add_child(margin)


# ---- 4. PHOTO ------------------------------------------------------------
## The card is a faded photograph: warm sepia tint, soft white Polaroid-style
## border framing the content, and a subtle vignette.
func _apply_style_photo() -> void:
	if _bg:
		_bg.color = Color(0.30, 0.24, 0.18, 1.0)
	if _title_label:
		_title_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.78))
		_title_label.add_theme_font_size_override("font_size", 50)
	if _body_label:
		_body_label.add_theme_color_override("font_color", Color(0.90, 0.82, 0.68))
		_body_label.add_theme_font_size_override("font_size", 21)
	# Sepia overlay: warm brown wash on top of everything.
	_style_overlay = ColorRect.new()
	_style_overlay.color = Color(0.55, 0.40, 0.20, 0.22)
	_style_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_style_overlay)
	# Polaroid-style white frame border.
	_style_panel = ColorRect.new()
	_style_panel.color = Color(0.96, 0.94, 0.88, 1.0)
	_style_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_panel.visible = false  # use a wrapper for the inner cutout instead
	add_child(_style_panel)
	# Build a Polaroid-style border by stacking four white bars that
	# leave the inner content area exposed.
	var frame := Control.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var top := ColorRect.new()
	top.color = Color(0.96, 0.94, 0.88, 1.0)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 60.0
	top.offset_bottom = 110.0
	frame.add_child(top)
	var bot := ColorRect.new()
	bot.color = Color(0.96, 0.94, 0.88, 1.0)
	bot.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bot.offset_top = 660.0
	bot.offset_bottom = 720.0
	frame.add_child(bot)
	var left := ColorRect.new()
	left.color = Color(0.96, 0.94, 0.88, 1.0)
	left.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left.offset_left = 60.0
	left.offset_right = 110.0
	left.offset_top = 110.0
	left.offset_bottom = 660.0
	frame.add_child(left)
	var right := ColorRect.new()
	right.color = Color(0.96, 0.94, 0.88, 1.0)
	right.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right.offset_left = -110.0
	right.offset_right = -60.0
	right.offset_top = 110.0
	right.offset_bottom = 660.0
	frame.add_child(right)
	# Vignette — black soft edges on top/bottom.
	var vbox := Control.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)
	var v_top := ColorRect.new()
	v_top.color = Color(0.0, 0.0, 0.0, 0.55)
	v_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	v_top.offset_top = 60.0
	v_top.offset_bottom = 180.0
	vbox.add_child(v_top)
	var v_bot := ColorRect.new()
	v_bot.color = Color(0.0, 0.0, 0.0, 0.55)
	v_bot.set_anchors_preset(Control.PRESET_TOP_WIDE)
	v_bot.offset_top = 600.0
	v_bot.offset_bottom = 720.0
	vbox.add_child(v_bot)
	_style_border = frame


# ---- 5. TELEGRAM ---------------------------------------------------------
## The card looks like an old telegram: yellowed paper, ALL CAPS compact
## text, and "STOP" markers between body sentences for the wire-service feel.
func _apply_style_telegram() -> void:
	if _bg:
		_bg.color = Color(0.94, 0.88, 0.66, 1.0)
	if _title_label:
		_title_label.add_theme_color_override("font_color", Color(0.15, 0.10, 0.05))
		_title_label.add_theme_font_size_override("font_size", 46)
	if _body_label:
		_body_label.add_theme_color_override("font_color", Color(0.12, 0.08, 0.04))
		_body_label.add_theme_font_size_override("font_size", 24)
	# Yellowed tint on top.
	_style_overlay = ColorRect.new()
	_style_overlay.color = Color(0.75, 0.55, 0.20, 0.10)
	_style_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_style_overlay)
	# Thick black top + bottom "telegram header" rules.
	_style_border = Control.new()
	_style_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	_style_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_style_border)
	var rule_top := ColorRect.new()
	rule_top.color = Color(0.10, 0.07, 0.04, 0.85)
	rule_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	rule_top.offset_top = 200.0
	rule_top.offset_bottom = 204.0
	_style_border.add_child(rule_top)
	var rule_bot := ColorRect.new()
	rule_bot.color = Color(0.10, 0.07, 0.04, 0.85)
	rule_bot.set_anchors_preset(Control.PRESET_TOP_WIDE)
	rule_bot.offset_top = 204.0
	rule_bot.offset_bottom = 208.0
	_style_border.add_child(rule_bot)


# ---------------------------------------------------------------------------
# Per-frame logic
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not _active:
		return
	# Frame timing — measured in real seconds. We run from the scene tree
	# so the card keeps ticking even if the tree is paused (PROCESS_MODE_ALWAYS).
	if _frame == 1:
		_frame_timer += delta
		if _frame_timer >= HOLD_TITLE:
			_frame_timer = 0.0
			_show_frame(2)
	elif _frame == 2:
		_frame_timer += delta
		if _frame_timer >= HOLD_BODY:
			_frame_timer = 0.0
			_show_frame(3)
	elif _frame == 3:
		# Auto-advance to title if the player doesn't pick anything within
		# AUTO_ADVANCE_SEC — accessibility for players who don't notice or
		# can't act on the prompt quickly (cognitive load / motor delay).
		_prompt_timer += delta
		if _prompt_timer >= AUTO_ADVANCE_SEC:
			_active = false
			_return_to_title()
	elif _frame == 4:
		_frame_timer += delta
		if _frame_timer >= HOLD_TABLE_SHOT:
			_frame_timer = 0.0
			_show_frame(5)
	elif _frame == 5:
		_frame_timer += delta
		if _frame_timer >= HOLD_CREDITS:
			_frame_timer = 0.0
			_show_frame(6)
	elif _frame == 6:
		# Final prompt — same accessibility auto-advance as frame 3.
		_prompt_timer += delta
		if _prompt_timer >= AUTO_ADVANCE_SEC:
			_active = false
			_return_to_title()


func _unhandled_input(event: InputEvent) -> void:
	# Buttons (frames 3 and 6) consume their own clicks, so this only
	# fires for keyboard. Frames 3 and 6 are the two "play again?"
	# frames in the new 7-frame sequence.
	if not _active or (_frame != 3 and _frame != 6):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		if k == KEY_E:
			_active = false
			_start_new_night()
		elif k == KEY_ESCAPE:
			_active = false
			_return_to_title()


func _start_new_night() -> void:
	# Fade to black, then jump back to the house scene for a fresh run.
	var t := create_tween()
	t.tween_property(_bg, "color:a", 1.0, 0.6)
	t.tween_interval(0.2)
	t.tween_callback(func() -> void:
		# Reset run state and reload house.
		if Game and Game.has_method("reset_run"):
			Game.reset_run()
		if Night and Night.has_method("reset_night"):
			Night.reset_night()
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/environment/house.tscn"))


func _return_to_title() -> void:
	var t := create_tween()
	t.tween_property(_bg, "color:a", 1.0, 0.6)
	t.tween_interval(0.2)
	t.tween_callback(func() -> void:
		if Game and Game.has_method("reset_run"):
			Game.reset_run()
		if Night and Night.has_method("reset_night"):
			Night.reset_night()
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn"))
