extends Control
signal closed
## Settings v2 (P1-06, "Ink and Lamplight", research 05 section 4). Six categories: Display, Graphics, Audio, Controls,
## Accessibility, Language. On a wide landscape screen (1000 px or more) the list takes 7/12 of the width and a note pane
## 5/12: the purpose of the focused row, its live value, "Default: X" and, on Graphics, the cost dots. On a phone the note
## sits inline under the focused row. Every row is one focusable panel (the row is the focus target, with a warm wash).
## Steppers go both ways: left/right (held keys repeat), Enter, and a tap on the left or right half of the value.
## Public API, used by the main menu, the pause menu and the C1 harness: show_menu(), close_menu(), signal closed,
## _select_tab(i) and _tab_buttons (the category buttons, at least 48 dp tall on phones).

const UI := preload("res://scripts/ui/chilla_ui.gd")
const GFX := preload("res://scripts/systems/graphics_settings.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const Prefs := preload("res://scripts/ui/mobile/extra_prefs.gd")
const MC := preload("res://scripts/ui/mobile_controls.gd")
const PromptBar := preload("res://scripts/ui/prompt_bar.gd")
const PhotoSafety := preload("res://scripts/ui/photo_safety_screen.gd")
const SCHEMA_PATH := "res://data/settings_schema.json"
const WIDE_PX := 1000.0
const CALIBRATION_GREY := 0.045   # symbol level at 100 % brightness: barely visible on black
const CATEGORIES := ["display", "graphics", "audio", "controls", "access", "language"]
const CATEGORY_LABELS := {"display": "DISPLAY", "graphics": "GRAPHICS", "audio": "AUDIO", "controls": "CONTROLS",
		"access": "ACCESSIBILITY", "language": "LANGUAGE"}
const ACTION_NAMES := {
	"ui_up": "Move forward", "ui_down": "Move back", "ui_left": "Move left", "ui_right": "Move right",
	"sprint": "Sprint", "crouch": "Crouch", "interact": "Interact", "flashlight": "Flashlight",
	"throw": "Throw item", "drop": "Drop item", "jump": "Jump",
	"hold_breath": "Hold breath (hiding)", "quick_turn": "Quick turn", "lean_left": "Lean left", "lean_right": "Lean right",
}
const ARROW_L := "‹"   # U+2039: Inter has it; U+25C2 / U+25B8 (the old ◂ ▸) are not in Inter-Variable.ttf
const ARROW_R := "›"   # U+203A
const KEEP_SECONDS := 10   # P1-06: a window or resolution change reverts unless kept within this many seconds
## P1-06 comfort presets: each sets a few accessibility options. The confirm lists every change before it applies.
const COMFORT_PRESETS := {
	"calm": {"title": "Calm preset", "changes": [
		["reduce_motion", true], ["screen_shake_enabled", false], ["reduce_flashing", true],
		["reduce_jump_scares", true], ["reduce_gore", true]]},
	"readable": {"title": "Readable preset", "changes": [
		["high_contrast_prompts", true], ["subtitle_size", 2], ["prompt_size", 2]]},
}
const PRESET_LABELS := {
	"reduce_motion": "Reduce motion", "screen_shake_enabled": "Screen shake", "reduce_flashing": "Reduce flashing",
	"reduce_jump_scares": "Reduce jump scares", "reduce_gore": "Reduce gore",
	"high_contrast_prompts": "High-contrast prompts", "subtitle_size": "Subtitle size", "prompt_size": "Prompt size",
}
const PAD_ACTIONS := ["interact", "jump", "sprint", "crouch", "drop"]   # the same list as A11y.PAD_REMAP_ACTIONS
const DOT_ON := "●"
const DOT_OFF := "○"
static var _schema_cache: Dictionary = {}

var _dp := 1.0
var _row_h := 44.0
var _tab: int = 0
var _tab_buttons: Array[Button] = []
var _content: VBoxContainer
var _body: HBoxContainer
var _note_pane: VBoxContainer
var _note_purpose: Label
var _note_now: Label
var _note_default: Label
var _note_cost: Label
var _dim: ColorRect
var _panel: MarginContainer
var _prompt: PromptBar
var _active_row: Control = null
var _quiet := false          # true while a reset runs its callbacks: one rebuild at the end, not one per row
var _confirm: Control = null
var _photo = null   # the P1-17 check, opened from Accessibility
var _wait_action: String = ""
var _wait_button: Label = null
var _return_focus: Control
var _outside_focus: Dictionary = {}
var back_handler: Callable = Callable()   # set by the pause menu: its router closes the top screen; returns true if it did
var _confirm_first: Control = null         # the first button of the open confirm: a pad press with nothing focused lands here


func _a11y() -> Node:
	return get_node_or_null("/root/A11y")


## The row table from data/settings_schema.json: one entry per row id with its note-pane purpose and cost.
static func schema_rows() -> Dictionary:
	if _schema_cache.is_empty():
		var f := FileAccess.open(SCHEMA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				var rows: Variant = (parsed as Dictionary).get("rows", {})
				if rows is Dictionary:
					_schema_cache = rows
	return _schema_cache


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 200
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	get_viewport().size_changed.connect(_on_resize)


func _on_resize() -> void:
	_fit_panel()
	call_deferred("_rebuild_localized")


func _is_phone() -> bool:
	return GFX.is_mobile() or _dp > 1.01


func _is_wide() -> bool:
	return not _is_phone() and get_viewport_rect().size.x >= WIDE_PX


func _build() -> void:
	# [20 Nov] capped: at the phone's ~1.7 dp per canvas unit the rows took 11 % of the screen height ("everything too big")
	_dp = minf(MC.dp_scale(get_viewport().get_visible_rect().size, bool(get_meta("qa_touch", false))), 1.2)
	_row_h = maxf(44.0, 48.0 * _dp)
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.97)   # the pause title must not ghost through behind the list
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	# P1-06: no box. The screen is the page: heading, category strip, list and note, footer and prompt bar.
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	_panel = margin
	_fit_panel()
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var phone := _is_phone()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	root.add_child(head)
	# Back sits on the reading-start side of the heading (left in English, right in Urdu, by layout direction)
	var back := UI.button("BACK", int(18 * _dp), true)
	back.custom_minimum_size = Vector2(maxf(96.0, 96.0 * _dp), _row_h)
	back.pressed.connect(close_menu)
	head.add_child(back)
	var title := UI.label("SETTINGS", 26 if phone else 36, UI.BONE, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	# category strip: one row; on a phone it scrolls sideways and stays sticky under the heading
	var strip: HBoxContainer = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 22)
	if phone:
		var tab_scroll := ScrollContainer.new()
		tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tab_scroll.custom_minimum_size.y = _row_h + 6.0
		tab_scroll.scroll_deadzone = 12
		root.add_child(tab_scroll)
		tab_scroll.add_child(strip)
	else:
		root.add_child(strip)
	for i in CATEGORIES.size():
		var tb := UI.button(String(CATEGORY_LABELS[CATEGORIES[i]]), int(16 * _dp), false)
		tb.custom_minimum_size = Vector2(maxf(120.0, 128.0 * _dp), _row_h)
		tb.pressed.connect(_select_tab.bind(i))
		if phone:
			tb.mouse_filter = Control.MOUSE_FILTER_PASS
		strip.add_child(tb)
		_tab_buttons.append(tb)
	root.add_child(UI.divider())

	# body: the list on 7/12, the note pane on 5/12 (the pane is hidden on phones and narrow screens)
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 32)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_body)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 7.0
	_body.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12   # a finger that moves more than this scrolls instead of pressing the row under it
	left.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	scroll.add_child(_content)

	_note_pane = VBoxContainer.new()
	_note_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_pane.size_flags_stretch_ratio = 5.0
	_note_pane.add_theme_constant_override("separation", 10)
	_body.add_child(_note_pane)
	_note_purpose = UI.label("", 16, Color(UI.BONE, 0.86))
	_note_purpose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_pane.add_child(_note_purpose)
	_note_now = UI.label("", 16, UI.BONE)
	_note_pane.add_child(_note_now)
	_note_default = UI.label("", 14, UI.DIM)
	_note_default.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_pane.add_child(_note_default)
	_note_cost = UI.label("", 14, UI.DIM)
	_note_pane.add_child(_note_cost)

	root.add_child(UI.divider())
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	root.add_child(foot)
	var reset_tab := UI.button("RESET THIS TAB", int(15 * _dp))
	reset_tab.custom_minimum_size.y = _row_h
	reset_tab.pressed.connect(_ask_reset_tab)
	foot.add_child(reset_tab)
	var reset_all := UI.button("RESET EVERYTHING", int(15 * _dp))
	reset_all.custom_minimum_size.y = _row_h
	reset_all.pressed.connect(_ask_reset_all)
	foot.add_child(reset_all)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var done := UI.button("DONE", int(20 * _dp), false)
	done.custom_minimum_size.y = _row_h
	done.pressed.connect(close_menu)
	foot.add_child(done)

	_prompt = PromptBar.new()
	root.add_child(_prompt)
	_prompt.set_verbs([
		{"action": "ui_accept", "key": "Enter", "text": "Choose"},
		{"action": "menu_change", "key": "←→", "text": "Change"},
		{"action": "menu_tab_prev", "key": "Q  E", "text": "Category"},
		{"action": "menu_reset", "key": "R", "text": "Reset tab"},
		{"action": "ui_cancel", "key": "Esc", "text": "Back"},
	])
	_apply_layout()


func _select_tab(i: int) -> void:
	_cancel_wait()
	_tab = clampi(i, 0, CATEGORIES.size() - 1)
	_fill()


func _switch_cat(d: int) -> void:
	_select_tab(posmod(_tab + d, CATEGORIES.size()))
	if not _tab_buttons.is_empty():
		_tab_buttons[_tab].grab_focus()


func _fill(focus_id: String = "") -> void:
	var focus_now := get_viewport().gui_get_focus_owner()
	var had_focus_in_list := focus_now != null and _content.is_ancestor_of(focus_now)
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_active_row = null
	_note_clear()
	for i in _tab_buttons.size():
		_tab_buttons[i].add_theme_color_override("font_color", UI.BLOOD_HI if i == _tab else UI.DIM)
	var a := _a11y()
	if a == null:
		_content.add_child(UI.label("Settings service unavailable.", int(16 * _dp), UI.DIM))
		return
	_pass_touch.call_deferred()
	match CATEGORIES[_tab]:
		"display": _tab_display(a)
		"graphics": _tab_graphics(a)
		"audio": _tab_audio(a)
		"controls": _tab_controls(a)
		"access": _tab_access(a)
		"language": _tab_language(a)
	if focus_id != "":
		_focus_row(focus_id)
	elif had_focus_in_list and not _tab_buttons.is_empty():
		_tab_buttons[_tab].call_deferred("grab_focus")


func _focus_row(id: String) -> void:
	var r := _content.find_child("Row_" + id, false, false) as Control
	if r != null and r.focus_mode != Control.FOCUS_NONE:
		r.call_deferred("grab_focus")


# ---- tabs -----------------------------------------------------------------------------------------------------------
func _tab_display(a: Node) -> void:
	var g: Dictionary = GFX.load_cfg()
	var dflt: Dictionary = GFX._defaults()
	_header("View")
	_toggle("head_bob", "Head bob", Prefs.get_bool("head_bob_enabled"), true, func(v: bool) -> void:
		Prefs.set_pref("head_bob_enabled", v))
	_header("Picture")
	var on_bright := func(v: float) -> void:
		_put(a, "brightness", v / 100.0)
		GFX.apply_display_look(get_tree())
	var bright := _slider("brightness", "Brightness", float(a.brightness) * 100.0, 50.0, 150.0, 5.0, 100.0, "%", on_bright)
	_brightness_calibration(bright.get_parent() as HBoxContainer, bright)
	var on_fov := func(v: float) -> void:
		_put(a, "fov_deg", 0.0 if v < 60.0 else v)
		var game := get_node_or_null("/root/Game")
		if game != null and game.get("player") != null and is_instance_valid(game.get("player")):
			(game.get("player") as Object).call("apply_fov_setting")
	var fov_now := float(a.get("fov_deg"))
	var fov_start := 59.0 if fov_now < 1.0 else clampf(fov_now, 60.0, 95.0)
	var fov_fmt := func(v: float) -> String:
		return I18N.t("Default") if v < 60.0 else "%d°" % int(v)
	_slider("fov", "Field of view", fov_start, 59.0, 95.0, 1.0, 59.0, "", on_fov, fov_fmt, "game's own")
	if not GFX.is_mobile():   # window mode / resolution / vsync are PC settings; a phone is always full screen
		_header("Window")
		_stepper("window_mode", "Window mode", GFX.WINDOW_MODES, _seq(GFX.WINDOW_MODES.size()), int(g["window_mode"]),
				int(dflt["window_mode"]), func(v: int) -> void: _display_change("window_mode", v))
		var res_labels: Array = []
		for v: Vector2i in GFX.RESOLUTIONS:
			res_labels.append("%dx%d" % [v.x, v.y])
		_stepper("resolution", "Resolution", res_labels, _seq(res_labels.size()), int(g["resolution"]), int(dflt["resolution"]),
				func(v: int) -> void: _display_change("resolution", v))
		_toggle("vsync", "VSync", bool(g["vsync"]), bool(dflt["vsync"]), func(v: bool) -> void: GFX.set_option("vsync", v, get_tree()))


func _tab_graphics(_a: Node) -> void:
	var g: Dictionary = GFX.load_cfg()
	var dflt: Dictionary = GFX._defaults()
	_header("Preset")
	_stepper("preset", "Quality preset", GFX.PRESETS, [0, 1, 2, 3, 4], int(g["preset"]), int(dflt["preset"]),
			func(v: int) -> void:
				GFX.set_option("preset", v, get_tree())
				_refill("preset"))
	_info(GFX.recommendation_text())   # "Recommended: Medium (...)" by the preset row
	_header("Detail")
	_gfx_option("shadows", "Shadow quality", GFX.SHADOWS, _seq(GFX.SHADOWS.size()), "shadows", int(g["shadows"]), int(dflt["shadows"]))
	_gfx_option("aa", "Anti-aliasing", GFX.AA, _seq(GFX.AA.size()), "aa", int(g["aa"]), int(dflt["aa"]))
	_gfx_option("tex", "Texture filtering", GFX.TEXTURES, _seq(GFX.TEXTURES.size()), "tex", int(g["tex"]), int(dflt["tex"]))
	var scale_labels: Array = []
	for s: int in GFX.SCALES:
		scale_labels.append("%d%%" % s)
	_gfx_option("scale", "Render scale", scale_labels, _seq(scale_labels.size()), "scale", int(g["scale"]), int(dflt["scale"]))
	_gfx_option("view", "View distance", GFX.VIEW_DISTANCES, _seq(GFX.VIEW_DISTANCES.size()), "view",
			GFX.view_distance_index(), int(dflt["view"]))
	_gfx_option("trees", "Tree distance", GFX.TREE_DISTANCES, _seq(GFX.TREE_DISTANCES.size()), "trees",
			GFX.tree_distance_index(), int(dflt["trees"]))
	# frame-rate cap: an explicit option <-> index map. Index 3 (40) exists only on a 120 Hz screen (GFX.supports_40).
	var fps_labels: Array = ["30 (battery saver)", "60", "Max"]
	var fps_values: Array = [0, 1, 2]
	if GFX.supports_40():
		fps_labels.append("40")
		fps_values.append(3)
	var fps_default := GFX.default_fps_cap_index(GFX.is_mobile())
	var fps_now := int(g.get("fps_cap", fps_default))
	if not fps_values.has(fps_now):
		fps_now = 0   # a saved "40" on a screen that cannot show it falls back to the 30 option, as GFX.fps_cap_for does
	_header("Frame rate")
	_gfx_option("fps_cap", "Frame-rate cap", fps_labels, fps_values, "fps_cap", fps_now, fps_default)


## One Graphics option: a stepper that writes one key of GFX and rebuilds the tab (the preset then reads "Custom").
func _gfx_option(id: String, title: String, labels: Array, values: Array, key: String, current: Variant, default_value: Variant) -> void:
	_stepper(id, title, labels, values, current, default_value, func(v: Variant) -> void:
		GFX.set_option(key, v, get_tree())
		_refill(id))


func _tab_audio(a: Node) -> void:
	_slider("master", "Master", _db_pct(a.master_volume_db), 0.0, 100.0, 5.0, 100.0, "%", _vol_cb(a, "master_volume_db", "Master"))
	_slider("music", "Music", _db_pct(a.music_volume_db), 0.0, 100.0, 5.0, 100.0, "%", _vol_cb(a, "music_volume_db", "Music"))
	_slider("sfx", "Effects", _db_pct(a.sfx_volume_db), 0.0, 100.0, 5.0, 100.0, "%", _vol_cb(a, "sfx_volume_db", "SFX"))
	var dialogue_muted := not bool(a.get("voices_on"))
	_slider("voice", "Dialogue volume", _db_pct(a.voice_volume_db), 0.0, 100.0, 5.0, 100.0, "%", _vol_cb(a, "voice_volume_db", "Voice"))
	if dialogue_muted:
		_info("Spoken dialogue is off. Change it under Language.")
		var language_button := UI.button("Open Language", int(17 * _dp), false)
		language_button.custom_minimum_size.y = _row_h
		language_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		language_button.pressed.connect(_open_language_tab)
		_content.add_child(language_button)
	_slider("ambience", "Ambience", _db_pct(a.ambient_volume_db), 0.0, 100.0, 5.0, 100.0, "%", _vol_cb(a, "ambient_volume_db", "Ambient"))
	# Extra output delay for Bluetooth or other slow outputs: 0-300 ms in 10 ms steps, applied by Audio.
	# Untyped on purpose: a typed Node fails static analysis on the audio_manager methods.
	var audio_node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Audio")
	var has_latency: bool = audio_node != null and audio_node.has_method("get_output_latency_ms") and audio_node.has_method("set_output_latency_ms")
	var latency_values: Array = []
	var latency_labels: Array = []
	for ms in range(0, 301, 10):
		latency_values.append(ms)
		latency_labels.append("%d ms" % ms)
	var latency_now: int = audio_node.get_output_latency_ms() if has_latency else 0
	_stepper("output_latency", "Output latency", latency_labels, latency_values, latency_now, 0,
			func(v: int) -> void:
				if has_latency:
					audio_node.set_output_latency_ms(v))


func _tab_controls(a: Node) -> void:
	if GFX.is_mobile() or bool(get_meta("qa_touch", false)):
		_toggle("large_buttons", "Large buttons", bool(a.large_buttons), false, _set_cb(a, "large_buttons"))
		_toggle("haptics", "Haptics", bool(a.haptic_enabled), true, _set_cb(a, "haptic_enabled"))
		_slider("touch_sens", "Touch sensitivity", float(a.touch_look_sensitivity) * 100.0, 25.0, 250.0, 5.0, 100.0, "%",
				func(v: float) -> void: _put(a, "touch_look_sensitivity", v / 100.0))
		_toggle("gyro", "Gyro look", bool(a.gyro_look), false, _set_cb(a, "gyro_look"))
		_stepper("layout", "Controls layout", ["Right-handed", "Left-handed"], [0, 1],
				1 if Prefs.get_bool("touch_left_handed") else 0, 0, func(v: int) -> void: Prefs.set_pref("touch_left_handed", v == 1))
		return
	_header("Look")
	_slider("mouse", "Mouse sensitivity", float(a.mouse_look_sensitivity) * 100.0, 25.0, 250.0, 5.0, 100.0, "%",
			func(v: float) -> void: _put(a, "mouse_look_sensitivity", v / 100.0))
	_toggle("invert", "Invert look (Y)", bool(a.invert_y_axis), false, _set_cb(a, "invert_y_axis"))
	_toggle("toggle_sprint", "Toggle sprint", bool(a.sprint_toggle), false, _set_cb(a, "sprint_toggle"))
	_toggle("toggle_crouch", "Toggle crouch", bool(a.crouch_toggle), false, _set_cb(a, "crouch_toggle"))
	_toggle("toggle_flash", "Toggle flashlight", bool(a.flashlight_toggle), true, _set_cb(a, "flashlight_toggle"))
	_stepper("layout", "Controls layout", ["Right-handed", "Left-handed"], [0, 1],
			1 if Prefs.get_bool("touch_left_handed") else 0, 0, func(v: int) -> void: Prefs.set_pref("touch_left_handed", v == 1))
	_info("Q and E lean when not throwing or interacting. Controller: LB with the right stick leans. Double-tap back to turn around.")
	_header("Keys")
	_info("Click a key, then press the new one. Esc cancels.")
	var remapped: Dictionary = a.remapped_keys if a.get("remapped_keys") != null else {}
	for action: String in ACTION_NAMES.keys():
		if not remapped.has(action):
			continue
		var row := _action("remap_" + action, String(ACTION_NAMES[action]), _key_text(a, action),
				_default_key_text(a, action), Callable())
		var lbl := row.get_meta("value") as Label
		row.set_meta("activate", Callable(self, "_begin_wait").bind(action, lbl))

	_header("Controller")
	_info("Click a button, then press the new one. A button already in use swaps with the other action. B or Esc cancels.")
	if Input.get_connected_joypads().is_empty():
		_info("No controller is connected. Connect one to remap these buttons.")
	for action: String in PAD_ACTIONS:
		var pad_row := _action("padmap_" + action, String(ACTION_NAMES[action]), _pad_text(a, action),
				a.pad_button_name(a.pad_default_button(action)), Callable())
		var pad_lbl := pad_row.get_meta("value") as Label
		pad_row.set_meta("activate", Callable(self, "_begin_pad_wait").bind(action, pad_lbl))


func _tab_access(a: Node) -> void:
	_header("Motion and light")
	_toggle("reduce_gore", "Reduce gore", bool(a.get("reduce_gore")), false, _set_cb(a, "reduce_gore"))
	_toggle("reduce_motion", "Reduce motion", bool(a.reduce_motion), false, _set_cb(a, "reduce_motion"))
	_toggle("reduce_flashing", "Reduce flashing", bool(a.reduce_flashing), false, _set_cb(a, "reduce_flashing"))
	_toggle("reduce_jumpscare", "Reduce jump scares", bool(a.reduce_jump_scares), false, _set_cb(a, "reduce_jump_scares"))
	_toggle("screen_shake", "Screen shake", bool(a.screen_shake_enabled), true, _set_cb(a, "screen_shake_enabled"))
	_header("Readability")

	_slider("subtitle_bg", "Subtitle background", float(a.subtitle_bg_alpha) * 100.0, 0.0, 100.0, 10.0, 60.0, "%",
			func(v: float) -> void: _put(a, "subtitle_bg_alpha", v / 100.0))
	_slider("ui_text_scale", "Text size", float(a.ui_text_scale) * 100.0, 85.0, 140.0, 5.0, 100.0, "%",
			func(v: float) -> void: _put(a, "ui_text_scale", v / 100.0))
	_toggle("sound_captions", "Sound captions", bool(a.sound_captions), false, _set_cb(a, "sound_captions"))
	_toggle("high_contrast", "High-contrast prompts", bool(a.high_contrast_prompts), false, _set_cb(a, "high_contrast_prompts"))
	var sizes := ["Small", "Medium", "Large"]
	_stepper("subtitle_size", "Subtitle size", sizes, [0, 1, 2], int(a.subtitle_size), 1, _set_cb(a, "subtitle_size"))
	_stepper("prompt_size", "Prompt size", sizes, [0, 1, 2], int(a.prompt_size), 1, _set_cb(a, "prompt_size"))
	_stepper("colorblind", "Colour-blind mode", ["Off", "Cyan", "Deuteranopia", "Protanopia", "Tritanopia"], _seq(5),
			int(a.color_blind_mode), 0, _set_cb(a, "color_blind_mode"))
	_header("Scares")
	_slider("scare_freq", "Scare frequency", float(a.horror_intensity) * 100.0, 0.0, 100.0, 5.0, 50.0, "%",
			func(v: float) -> void: _put(a, "horror_intensity", v / 100.0))
	_action("photo_check", "Photosensitivity check", "Open", "Shown once on first launch", func() -> void: _open_photo())
	_header("Comfort presets")
	_action("comfort_calm", "Calm preset", "Review", "Not applied", func() -> void: _ask_preset("calm"))
	_action("comfort_readable", "Readable preset", "Review", "Not applied", func() -> void: _ask_preset("readable"))
	_info("A preset lists every change before it applies. Nothing changes until you confirm.")


func _tab_language(a: Node) -> void:
	_info("Menus and objectives change the next time a menu or scene opens. Voices and subtitles change at once.")
	var langs := ["en", "ur"]
	_stepper("ui_lang", "UI language", ["English", "Urdu"], langs, String(a.ui_language), "en",
			func(v: String) -> void: _put(a, "ui_language", v))
	var voice_i := (1 + maxi(0, langs.find(String(a.voice_language)))) if bool(a.get("voices_on")) else 0
	_stepper("spoken_lang", "Spoken language", ["Off - text only", "English", "Urdu"], [0, 1, 2], voice_i, 0, func(i: int) -> void:
		_put(a, "voices_on", i > 0)
		if i > 0:
			_put(a, "voice_language", langs[i - 1]))
	var subs := ["en", "ur", "off"]
	_stepper("subtitles", "Subtitles", ["English", "Urdu", "Off"], subs, String(a.subtitle_language), "en",
			func(v: String) -> void: _put(a, "subtitle_language", v))

	_header("Urdu text")
	_slider("urdu_ui", "Urdu menu text", float(a.urdu_ui_multiplier) * 100.0, 100.0, 150.0, 5.0, 120.0, "%",
			func(v: float) -> void: _put(a, "urdu_ui_multiplier", v / 100.0))
	_slider("urdu_sub", "Urdu subtitle text", float(a.urdu_subtitle_multiplier) * 100.0, 100.0, 160.0, 5.0, 135.0, "%",
			func(v: float) -> void: _put(a, "urdu_subtitle_multiplier", v / 100.0))


# ---- row builders -----------------------------------------------------------------------------------------------------
## One settings row. The panel is the focus target; its line holds the title, then the control (added by the caller).
func _row(id: String, title: String, default_text: String) -> PanelContainer:
	# each key to rebind is its own row (remap_<action>) but shares one schema entry
	var schema_id := "remap" if id.begins_with("remap_") else ("padmap" if id.begins_with("padmap_") else id)
	var entry: Dictionary = schema_rows().get(schema_id, {})
	var p := PanelContainer.new()
	p.name = "Row_" + id
	p.focus_mode = Control.FOCUS_ALL
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.custom_minimum_size.y = _row_h
	if I18N.is_ur_ui():   # Urdu rows get the configurable taller minimum height
		p.custom_minimum_size.y = maxf(_row_h, _a11y().urdu_min_button_height(_row_h))
	p.add_theme_stylebox_override("panel", _row_style(false))
	p.set_meta("row_id", id)
	p.set_meta("desc", String(entry.get("desc", "")))
	p.set_meta("default_text", default_text)
	p.set_meta("cost", entry.get("cost", {}))
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(inner)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(line)
	var lab := UI.label(title, int(18 * _dp), UI.BONE)
	lab.custom_minimum_size.x = 200.0
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(lab)
	var inline := UI.label("", int(15 * _dp), UI.DIM)
	inline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inline.visible = false
	inner.add_child(inline)
	p.set_meta("line", line)
	p.set_meta("inline", inline)
	p.focus_entered.connect(_on_row_focus.bind(p, true))
	p.focus_exited.connect(_on_row_focus.bind(p, false))
	p.mouse_entered.connect(func() -> void:
		if is_instance_valid(p) and p.focus_mode != Control.FOCUS_NONE and not p.has_focus():
			p.grab_focus())
	p.gui_input.connect(_on_row_input.bind(p))
	_content.add_child(p)
	return p


func _line(row: Control) -> HBoxContainer:
	return row.get_meta("line") as HBoxContainer


func _row_style(on: bool) -> StyleBoxFlat:
	var rtl := I18N.is_ur_ui()
	var red := Color("#9b2d22")
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(red, 0.10) if on else Color(0, 0, 0, 0)
	sb.border_color = red if on else Color(UI.LINE, 0.4)
	sb.set_corner_radius_all(0)
	sb.set_border_width_all(0)
	sb.border_width_bottom = 1
	if on:
		sb.set_border_width(SIDE_RIGHT if rtl else SIDE_LEFT, 2)   # the red rule sits on the reading-start side
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	var step_in := 22.0 if on else 14.0   # the focused row steps in 8 px, as the title menu does
	if rtl:
		sb.content_margin_right = step_in
	else:
		sb.content_margin_left = step_in
	return sb


func _on_row_focus(row: Control, on: bool) -> void:
	if not is_instance_valid(row):
		return
	row.add_theme_stylebox_override("panel", _row_style(on))
	var inline := row.get_meta("inline") as Label
	if inline != null:
		inline.visible = on and _is_phone()
	if on:
		_active_row = row
		_note(row)


func _on_row_input(ev: InputEvent, row: Control) -> void:
	if ev.is_action_pressed("ui_left", true) and row.has_meta("step"):
		_call_meta(row, "step", -1)
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("ui_right", true) and row.has_meta("step"):
		_call_meta(row, "step", 1)
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("ui_accept") and not ev.is_echo() and row.has_meta("activate"):
		_call_meta(row, "activate")
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		row.grab_focus()


func _call_meta(row: Control, key: String, arg: Variant = null) -> void:
	if not row.has_meta(key):
		return
	var c: Callable = row.get_meta(key)
	if not c.is_valid():
		return
	if arg == null:
		c.call()
	else:
		c.call(arg)


## A stepper: "◂ value ▸" with pips for five choices or fewer. Left/right and tap halves step; Enter steps forward and wraps.
func _stepper(id: String, title: String, labels: Array, values: Array, current: Variant, default_value: Variant, cb: Callable) -> PanelContainer:
	var dflt_i := values.find(default_value)
	var default_label := String(labels[dflt_i]) if dflt_i >= 0 and dflt_i < labels.size() else str(default_value)
	var row := _row(id, title, default_label)
	var state := {"i": maxi(0, values.find(current))}
	var val := UI.label("", int(18 * _dp), UI.BONE)
	val.mouse_filter = Control.MOUSE_FILTER_STOP
	val.custom_minimum_size = Vector2(220.0, _row_h)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line(row).add_child(val)
	var refresh := func() -> void:
		var i: int = state["i"]
		var shown := I18N.t(String(labels[i]))
		var text := "%s  %s  %s" % [ARROW_L, shown, ARROW_R]
		if labels.size() <= 5:
			var pips := ""
			for k in labels.size():
				pips += DOT_ON if k == i else DOT_OFF
			text += "   " + pips
		val.text = text
		row.set_meta("now", shown)
	var apply := func(new_i: int) -> void:
		var ni := clampi(new_i, 0, labels.size() - 1)
		state["i"] = ni
		refresh.call()
		cb.call(values[ni])
		_note_if_active(row)
	refresh.call()
	val.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			row.grab_focus()
			var left := (ev as InputEventMouseButton).position.x < val.size.x * 0.5
			if I18N.is_ur_ui():
				left = not left
			apply.call(int(state["i"]) + (-1 if left else 1)))
	row.set_meta("step", func(dir: int) -> void: apply.call(int(state["i"]) + dir))
	row.set_meta("activate", func() -> void: apply.call((int(state["i"]) + 1) % labels.size()))
	row.set_meta("reset", func() -> void: apply.call(maxi(0, dflt_i)))
	return row


## A slider: track plus value; left/right move it by `coarse`. `fmt` formats the value; `default_text` overrides the default line.
func _slider(id: String, title: String, value: float, lo: float, hi: float, coarse: float, default_value: float, unit: String,
		cb: Callable, fmt: Callable = Callable(), default_text: String = "") -> HSlider:
	var shown_default := default_text if default_text != "" else _fmt_slider(default_value, unit, fmt)
	var row := _row(id, title, shown_default)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1.0
	s.value = clampf(value, lo, hi)
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(160.0, _row_h)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_stylebox_override("slider", UI.flat(UI.LINE, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	s.add_theme_stylebox_override("grabber_area", UI.flat(UI.BLOOD, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	s.add_theme_stylebox_override("grabber_area_highlight", UI.flat(UI.BLOOD_HI, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	_line(row).add_child(s)
	var val := UI.label(_fmt_slider(s.value, unit, fmt), int(18 * _dp), UI.BONE)
	_size_label(val, int(18 * _dp))
	val.custom_minimum_size = Vector2(88.0, 0.0)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_line(row).add_child(val)
	row.set_meta("now", val.text)
	s.value_changed.connect(func(v: float) -> void:
		val.text = _fmt_slider(v, unit, fmt)
		row.set_meta("now", val.text)
		cb.call(v)
		_note_if_active(row))
	row.set_meta("step", func(dir: int) -> void: s.value = s.value + float(dir) * coarse)
	row.set_meta("reset", func() -> void: s.value = default_value)
	return s


## Sets a menu label's size from the accessibility text scale and the Urdu menu multiplier. UI.label() sets its own
## Urdu size first, so this runs after it and wins.
func _size_label(l: Label, base_px: int) -> void:
	var a := _a11y()
	if a == null:
		return
	l.add_theme_font_size_override("font_size", a.font_size_for(base_px, "ui", I18N.is_ur_ui()))


func _fmt_slider(v: float, unit: String, fmt: Callable) -> String:
	if fmt.is_valid():
		return String(fmt.call(v))
	return "%d%s" % [int(v), unit]


func _toggle(id: String, title: String, value: bool, default_value: bool, cb: Callable) -> PanelContainer:
	return _stepper(id, title, ["OFF", "ON"], [false, true], value, default_value, cb)


## A row that opens something (the photo check, a key to rebind). Its value text is row meta "value".
func _action(id: String, title: String, value_text: String, default_text: String, cb: Callable) -> PanelContainer:
	var row := _row(id, title, default_text)
	var val := UI.label(value_text, int(17 * _dp), UI.BONE)
	val.mouse_filter = Control.MOUSE_FILTER_STOP
	val.custom_minimum_size = Vector2(220.0, _row_h)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line(row).add_child(val)
	row.set_meta("value", val)
	row.set_meta("now", value_text)
	if cb.is_valid():
		row.set_meta("activate", cb)
	val.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			row.grab_focus()
			_call_meta(row, "activate"))
	return row


func _info(text: String) -> void:
	var l := UI.label(text, int(14 * _dp), UI.DIM)
	_size_label(l, int(14 * _dp))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content.add_child(l)


## P1-06: a section heading inside a long tab. Not a row: it takes no focus, so the focus walk skips it.
func _header(text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 8.0 * _dp)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(gap)
	var l := UI.label(text.to_upper(), int(14 * _dp), UI.BLOOD_HI)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("section", true)
	_content.add_child(l)


func _seq(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(i)
	return out


## Rebuild the tab after a value that changes other rows (the preset, a detail option), keeping focus on the row that changed.
func _refill(focus_id: String) -> void:
	if _quiet:
		return
	_fill(focus_id)


# ---- note pane --------------------------------------------------------------------------------------------------------
func _note(row: Control) -> void:
	if not is_instance_valid(row):
		return
	var now := String(row.get_meta("now", ""))
	var purpose := I18N.t(String(row.get_meta("desc", "")))
	var dflt := I18N.t("Default") + ": " + I18N.t(String(row.get_meta("default_text", "")))
	var cost := _cost_text(row.get_meta("cost", {}))
	var now_line := (I18N.t("Now") + ": " + now) if now != "" else ""
	_note_purpose.text = purpose
	_note_now.text = now_line
	_note_default.text = dflt
	_note_cost.text = cost
	_note_cost.visible = cost != ""
	var inline := row.get_meta("inline") as Label
	if inline != null:
		var text := purpose
		if now_line != "":
			text += "\n" + now_line
		text += "\n" + dflt
		if cost != "":
			text += "\n" + cost
		inline.text = text


func _note_if_active(row: Control) -> void:
	if is_instance_valid(row) and is_instance_valid(_active_row) and row == _active_row:
		_note(row)


func _note_clear() -> void:
	if _note_purpose == null:
		return
	_note_purpose.text = ""
	_note_now.text = ""
	_note_default.text = ""
	_note_cost.text = ""
	_note_cost.visible = false


func _cost_text(cost: Variant) -> String:
	if not (cost is Dictionary) or (cost as Dictionary).is_empty():
		return ""
	var c := cost as Dictionary
	return "%s: GPU %s  %s %s" % [I18N.t("Cost"), _dots(int(c.get("gpu", 0))), I18N.t("Battery"), _dots(int(c.get("battery", 0)))]


func _dots(n: int) -> String:
	var s := ""
	for k in 3:
		s += DOT_ON if k < n else DOT_OFF
	return s


## The calibration square sits at the end of the brightness row and follows the slider.
func _brightness_calibration(line: HBoxContainer, slider: HSlider) -> void:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(96.0, 52.0)
	box.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 1), UI.LINE, 1, Vector2(0, 0)))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(box)
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(holder)
	var symbol := ColorRect.new()
	symbol.custom_minimum_size = Vector2(22, 22)
	symbol.pivot_offset = Vector2(11, 11)
	symbol.rotation = PI / 4.0
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(symbol)
	var paint := func(v: float) -> void:
		var level := clampf(CALIBRATION_GREY * v / 100.0, 0.0, 1.0)
		symbol.color = Color(level, level, level)
	paint.call(slider.value)
	slider.value_changed.connect(paint)


# ---- helpers ----------------------------------------------------------------------------------------------------------
func _put(a: Node, prop: String, value: Variant) -> void:
	a.set(prop, value)
	a.mark_dirty()
	if prop == "ui_language":
		call_deferred("_rebuild_localized")


func _set_cb(a: Node, prop: String) -> Callable:
	return func(v: Variant) -> void: _put(a, prop, v)


func _vol_cb(a: Node, prop: String, bus: String) -> Callable:
	return func(v: float) -> void: _vol(a, prop, bus, v)


func _vol(a: Node, prop: String, _bus: String, pct: float) -> void:
	var db := -80.0 if pct <= 0.5 else linear_to_db(pct / 100.0)
	a.set(prop, db)
	a.apply_audio()
	a.mark_dirty()


func _db_pct(db: float) -> float:
	return clampf(db_to_linear(db) * 100.0, 0.0, 100.0)


func _key_text(a: Node, action: String) -> String:
	var code := int(a.remapped_keys.get(action, 0))
	if code > 0:
		return a.keycode_name(code)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string(ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode)
	return "Unassigned"


func _default_key_text(a: Node, action: String) -> String:
	var consts: Dictionary = (a.get_script() as GDScript).get_script_constant_map()
	var defaults: Dictionary = consts.get("DEFAULT_KEYCODES", {})
	var code := int(defaults.get(action, 0))
	if code > 0:
		return String(a.keycode_name(code))
	return "Unassigned"


func _begin_wait(action: String, b: Label) -> void:
	_cancel_wait()
	_wait_action = action
	_wait_button = b
	b.text = I18N.t("PRESS A KEY...")


func _cancel_wait() -> void:
	if _wait_button != null and is_instance_valid(_wait_button) and _wait_action != "":
		var a := _a11y()
		if a != null:
			if _wait_action.begins_with("pad:"):
				_wait_button.text = a.pad_button_name(a.pad_button_for(_wait_action.substr(4)))
			else:
				_wait_button.text = _key_text(a, _wait_action)
	_wait_action = ""
	_wait_button = null


func _begin_pad_wait(action: String, b: Label) -> void:
	_cancel_wait()
	_wait_action = "pad:" + action
	_wait_button = b
	b.text = I18N.t("PRESS A BUTTON...")


## The captured pad button goes to the action. A button another action uses swaps with it, and the rows are rebuilt.
func _finish_pad_wait(button: int) -> void:
	var action := _wait_action.substr(4)
	_wait_action = ""
	_wait_button = null
	var a := _a11y()
	if a == null:
		return
	a.remap_pad_action(action, button)
	_refill("padmap_" + action)


func _pad_text(a: Node, action: String) -> String:
	return a.pad_button_name(a.pad_button_for(action))


func _open_language_tab() -> void:
	var language_tab := CATEGORIES.find("language")
	if language_tab < 0 or language_tab >= _tab_buttons.size():
		return
	_select_tab(language_tab)
	var language_tab_button := _tab_buttons[language_tab]
	var tab_scroll := language_tab_button.get_parent().get_parent() as ScrollContainer
	if tab_scroll != null:
		tab_scroll.ensure_control_visible(language_tab_button)
	language_tab_button.grab_focus()


func _open_photo() -> void:
	if _photo != null:
		return
	_photo = PhotoSafety.new()
	add_child(_photo)
	_photo.done.connect(_close_photo)


func _close_photo() -> void:
	if _photo != null and is_instance_valid(_photo):
		_photo.queue_free()
	_photo = null
	_focus_row("photo_check")


# ---- input ------------------------------------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _confirm != null:
		if event.is_action_pressed("ui_cancel") and not event.is_echo():
			if _confirm.has_meta("keep_key"):
				_finish_keep(false)   # Esc on the Keep confirm reverts the change at once
			else:
				_close_confirm()
			get_viewport().set_input_as_handled()
		elif _confirm_first != null and get_viewport().gui_get_focus_owner() == null and _is_nav(event):
			_confirm_first.grab_focus()   # nothing is focused in a fresh preset confirm: the first move focuses Cancel
			get_viewport().set_input_as_handled()
		return
	if _photo != null:
		return

	if _wait_action.begins_with("pad:"):
		if event is InputEventJoypadButton and event.is_pressed():
			var pb := (event as InputEventJoypadButton).button_index
			if pb == JOY_BUTTON_B:
				_cancel_wait()
			else:
				_finish_pad_wait(pb)
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.is_pressed() and not event.is_echo():
			if (event as InputEventKey).physical_keycode == KEY_ESCAPE:
				_cancel_wait()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _wait_action != "":
			_cancel_wait()
		else:
			_request_back()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_ESCAPE:
			if _wait_action != "":
				_cancel_wait()
			else:
				_request_back()
			get_viewport().set_input_as_handled()
			return
		if _wait_action != "":
			var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
			var a := _a11y()
			if a != null:
				a.remap_action(_wait_action, code)
				a.mark_dirty()
				if _wait_button != null:
					_wait_button.text = a.keycode_name(code)
			_wait_action = ""
			_wait_button = null
			get_viewport().set_input_as_handled()
			return
		if key.physical_keycode == KEY_Q:
			_switch_cat(-1)
			get_viewport().set_input_as_handled()
		elif key.physical_keycode == KEY_E:
			_switch_cat(1)
			get_viewport().set_input_as_handled()
		elif key.physical_keycode == KEY_R:
			_ask_reset_tab()
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and _wait_action == "":
		var button := (event as InputEventJoypadButton).button_index
		if button == JOY_BUTTON_LEFT_SHOULDER:
			_switch_cat(-1)
			get_viewport().set_input_as_handled()
		elif button == JOY_BUTTON_RIGHT_SHOULDER:
			_switch_cat(1)
			get_viewport().set_input_as_handled()
		elif button == JOY_BUTTON_Y:
			_ask_reset_tab()
			get_viewport().set_input_as_handled()


# ---- resets and confirmations -----------------------------------------------------------------------------------------
func _ask_reset_tab() -> void:
	_ask("Reset this tab to its defaults?", "RESET", Callable(self, "_reset_tab"))


func _ask_reset_all() -> void:
	_ask("Reset every setting to its default?", "RESET", Callable(self, "_on_reset"))


## Reset this tab: each row's own reset runs once, then the tab is rebuilt a single time.
func _reset_tab() -> void:
	var resets: Array[Callable] = []
	for row in _content.get_children():
		if row is Control and row.has_meta("reset"):
			resets.append(row.get_meta("reset"))
	_quiet = true
	for c in resets:
		c.call()
	_quiet = false
	_fill()


## Back for this screen: the pause menu's router closes it when it opened it through there; otherwise it just closes.
func _request_back() -> void:
	if back_handler.is_valid() and bool(back_handler.call()):
		return
	close_menu()


func _is_nav(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_left") \
			or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev")


## A confirmation with Cancel focused. Enter on Cancel, or Esc, keeps the settings.
func _ask(question: String, ok_text: String, on_ok: Callable) -> void:
	_ask_lines(PackedStringArray([I18N.t(question)]), ok_text, on_ok, true)


## The confirm box for a list of lines (already translated). With focus_default false, nothing is focused when it
## opens: a pad press (any direction or Select) moves focus onto Cancel, so Enter alone can never apply the change.
func _ask_lines(lines: PackedStringArray, ok_text: String, on_ok: Callable, focus_default: bool) -> void:
	if _confirm != null:
		return
	var o := Control.new()
	o.name = "Confirm"
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	o.z_index = 230
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(minf(640.0, get_viewport_rect().size.x - 64.0), 0.0)
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var title := UI.label("", 22, UI.BONE, true)
	title.text = "\n".join(lines)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var cancel := UI.button("CANCEL", 20)
	cancel.custom_minimum_size.y = _row_h
	cancel.pressed.connect(_close_confirm)
	row.add_child(cancel)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var ok := UI.button(ok_text, 20, false)
	ok.custom_minimum_size.y = _row_h
	ok.add_theme_color_override("font_color", UI.BLOOD_HI)
	ok.pressed.connect(func() -> void:
		_close_confirm()
		if on_ok.is_valid():
			on_ok.call())
	row.add_child(ok)
	add_child(o)
	_confirm = o
	_confirm_first = cancel
	if focus_default:
		cancel.call_deferred("grab_focus")
	else:
		# the list keeps focus underneath otherwise; release it so nothing in the dialog is focused yet
		get_viewport().gui_release_focus()


## P1-06: a window or resolution change is applied now and kept only if the player confirms within KEEP_SECONDS.
## Otherwise it reverts. Esc reverts at once; Keep is focused (Enter keeps). Closing the menu reverts too.
func _display_change(key: String, v: int) -> void:
	var before := int(GFX.load_cfg().get(key, v))
	GFX.set_option(key, v, get_tree())
	if before != v:
		_ask_keep(key, before)


func _ask_keep(key: String, before: int) -> void:
	if _confirm != null:
		# another confirm is up (it should not be possible): put the value back rather than leave an unconfirmed change
		GFX.set_option(key, before, get_tree())
		return
	var o := Control.new()
	o.name = "KeepConfirm"
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	o.z_index = 230
	o.set_meta("keep_key", key)
	o.set_meta("keep_before", before)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(minf(640.0, get_viewport_rect().size.x - 64.0), 0.0)
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)
	var title := UI.label("", 22, UI.BONE, true)
	title.name = "KeepTitle"
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	var revert := UI.button("REVERT", 20)
	revert.custom_minimum_size.y = _row_h
	revert.pressed.connect(func() -> void: _finish_keep(false))
	row.add_child(revert)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var keep := UI.button("KEEP", 20, false)
	keep.custom_minimum_size.y = _row_h
	keep.add_theme_color_override("font_color", UI.BLOOD_HI)
	keep.pressed.connect(func() -> void: _finish_keep(true))
	row.add_child(keep)
	add_child(o)
	_confirm = o
	_confirm_first = revert
	var left := [KEEP_SECONDS]
	title.text = _keep_text(left[0])
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	o.add_child(timer)
	timer.timeout.connect(func() -> void:
		left[0] -= 1
		if left[0] <= 0:
			_finish_keep(false)
		elif is_instance_valid(title):
			title.text = _keep_text(left[0]))
	timer.start()
	o.set_meta("keep_btn", keep)
	keep.call_deferred("grab_focus")


func _keep_text(seconds: int) -> String:
	return I18N.tf("Keep these settings? %d s", [seconds])


## Ends the Keep confirm. Keeping leaves the change; anything else puts the saved value back and rebuilds the tab.
func _finish_keep(keep: bool) -> void:
	if _confirm == null or not is_instance_valid(_confirm) or not _confirm.has_meta("keep_key"):
		return
	var key := String(_confirm.get_meta("keep_key"))
	var before := int(_confirm.get_meta("keep_before"))
	_close_confirm()
	if not keep:
		GFX.set_option(key, before, get_tree())
	_refill(key)


## P1-06: a comfort preset. The confirm lists each change ("Reduce motion: OFF -> ON"); no button is focused until
## the player moves. Changes that would not change anything are left out.
func _ask_preset(key: String) -> void:
	var a := _a11y()
	if a == null or not COMFORT_PRESETS.has(key):
		return
	var preset: Dictionary = COMFORT_PRESETS[key]
	var changes: Array = []
	var lines := PackedStringArray()
	lines.append(I18N.tf("Apply the %s? These settings change:", [I18N.t(String(preset["title"]))]))
	for change: Array in preset["changes"]:
		var prop := String(change[0])
		var new_value: Variant = change[1]
		var old_value: Variant = a.get(prop)
		if old_value == new_value:
			continue
		changes.append([prop, new_value])
		lines.append(I18N.tf("%s: %s -> %s", [I18N.t(String(PRESET_LABELS.get(prop, prop))),
				_preset_value_text(prop, old_value), _preset_value_text(prop, new_value)]))
	if changes.is_empty():
		lines.append(I18N.t("Nothing would change. Your settings already match this preset."))
	_ask_lines(lines, "APPLY", Callable(self, "_apply_preset").bind(key, changes), false)


func _preset_value_text(prop: String, v: Variant) -> String:
	if v is bool:
		return I18N.t("ON") if v else I18N.t("OFF")
	var sizes := ["Small", "Medium", "Large"]
	return I18N.t(sizes[clampi(int(v), 0, sizes.size() - 1)])


func _apply_preset(key: String, changes: Array) -> void:
	var a := _a11y()
	if a == null:
		return
	for change: Array in changes:
		_put(a, String(change[0]), change[1])
	_refill("comfort_" + key)


func _close_confirm() -> void:
	if _confirm != null and is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null
	if not _tab_buttons.is_empty():
		_tab_buttons[_tab].call_deferred("grab_focus")


func _on_reset() -> void:
	_cancel_wait()
	var a := _a11y()
	if a != null:
		a.reset_to_defaults()
		a.reset_remappings()
		a.save_settings()
	Prefs.reset()
	GFX.reset_to_defaults(get_tree())
	_rebuild_localized()


# ---- open and close ---------------------------------------------------------------------------------------------------
func show_menu() -> void:
	if visible:
		return
	_return_focus = get_viewport().gui_get_focus_owner()
	_outside_focus.clear()
	for node in get_tree().root.find_children("*", "Control", true, false):
		var control := node as Control
		if not is_ancestor_of(control) and control != self and control.focus_mode != Control.FOCUS_NONE:
			_outside_focus[control] = control.focus_mode
			control.focus_mode = Control.FOCUS_NONE
	visible = true
	layout_direction = Control.LAYOUT_DIRECTION_RTL if I18N.is_ur_ui() else Control.LAYOUT_DIRECTION_LTR
	_set_objective_hud(false)
	_fit_panel()
	_tab = 0
	_fill()
	if not _tab_buttons.is_empty():
		_tab_buttons[0].grab_focus()


func close_menu() -> void:
	_cancel_wait()
	if _confirm != null and is_instance_valid(_confirm) and _confirm.has_meta("keep_key"):
		_finish_keep(false)   # leaving during the Keep confirm is not a keep: the change reverts
	if _confirm != null and is_instance_valid(_confirm):
		_confirm.queue_free()
	_confirm = null
	_confirm_first = null
	if _photo != null and is_instance_valid(_photo):
		_photo.queue_free()
	_photo = null
	visible = false
	_set_objective_hud(true)
	for control: Control in _outside_focus:
		if is_instance_valid(control):
			control.focus_mode = _outside_focus[control]
	_outside_focus.clear()
	if is_instance_valid(_return_focus) and _return_focus.is_visible_in_tree():
		_return_focus.grab_focus()
	var a := _a11y()
	if a != null:
		a.flush()
	closed.emit()


func _fit_panel() -> void:
	if _panel == null or not is_inside_tree():
		return
	var phone := _is_phone()
	_panel.add_theme_constant_override("margin_left", 16 if phone else 48)
	_panel.add_theme_constant_override("margin_right", 16 if phone else 48)
	_panel.add_theme_constant_override("margin_top", 10 if phone else 26)
	_panel.add_theme_constant_override("margin_bottom", 12 if phone else 22)
	_apply_layout()


## The note pane is shown only in the wide landscape layout; on phones the note sits inline under the focused row.
func _apply_layout() -> void:
	if _note_pane == null:
		return
	var wide := _is_wide()
	_note_pane.visible = wide
	if _dim != null:
		_dim.color = Color(0, 0, 0, 0.97)


## Touch scrolling: buttons, sliders and pickers normally swallow the finger, so a swipe that starts on a row never
## scrolled the list (the phone report: "I can't scroll the settings"). PASS lets the ScrollContainer see the drag; past
## its deadzone it scrolls and cancels the press. Taps still work.
func _pass_touch() -> void:
	if _content == null:
		return
	for n in _content.find_children("*", "Control", true, false):
		var c := n as Control
		if c.mouse_filter == Control.MOUSE_FILTER_STOP:
			c.mouse_filter = Control.MOUSE_FILTER_PASS


## The objective HUD lives on a higher CanvasLayer than this panel's dim, so it would
## ghost through the top-left corner; the pause menu hides it the same way.
func _set_objective_hud(show: bool) -> void:
	var d := get_tree().get_first_node_in_group("story_director")
	if d == null:
		return
	var oc: Variant = d.get("_obj_container")
	if not (oc is CanvasItem):
		return
	var pause_open := false
	var g := get_node_or_null("/root/Game")
	if g != null:
		var pp: Variant = g.get("_pause_panel")
		pause_open = pp is Control and (pp as Control).visible
	(oc as CanvasItem).visible = show and not pause_open


func _rebuild_localized() -> void:
	# A Keep confirm survives the rebuild: the window change that opened it resizes this screen, and the rebuild runs then.
	var keep_box: Control = _confirm if _confirm != null and is_instance_valid(_confirm) and _confirm.has_meta("keep_key") else null
	for child in get_children():
		if child == keep_box:
			continue
		remove_child(child)
		child.queue_free()
	_tab_buttons.clear()
	if keep_box == null:
		_confirm = null
		_confirm_first = null
	_photo = null
	_wait_action = ""
	_wait_button = null
	layout_direction = Control.LAYOUT_DIRECTION_RTL if I18N.is_ur_ui() else Control.LAYOUT_DIRECTION_LTR
	_build()
	_fill()
	if keep_box != null and keep_box.has_meta("keep_btn"):
		(keep_box.get_meta("keep_btn") as Control).call_deferred("grab_focus")
	elif not _tab_buttons.is_empty():
		_tab_buttons[_tab].grab_focus()
