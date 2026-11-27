extends Control
signal closed
## Settings (Chilla-style rebuild). Same public API as the old menu: show_menu() / close_menu(); built with
## `load("res://scripts/ui/settings_menu.gd").new()` by the main menu and the pause menu.
## Tabs: DISPLAY, AUDIO, GAMEPLAY, ACCESS, CONTROLS. Everything is stored through the A11y autoload.

const UI := preload("res://scripts/ui/chilla_ui.gd")
const GFX := preload("res://scripts/systems/graphics_settings.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const Prefs := preload("res://scripts/ui/mobile/extra_prefs.gd")
const MC := preload("res://scripts/ui/mobile_controls.gd")
var _row_h := 44.0      # touch-sized rows; grows to 48 dp on phones
var _dp := 1.0
const LABEL_W := 300.0   # label column; the value column starts right after it
const CALIBRATION_GREY := 0.045   # symbol level at 100 % brightness: barely visible on black
const TABS := ["DISPLAY", "AUDIO", "GAMEPLAY", "ACCESS", "CONTROLS", "LANGUAGE"]
const ACTION_NAMES := {
	"ui_up": "Move forward", "ui_down": "Move back", "ui_left": "Move left", "ui_right": "Move right",
	"sprint": "Sprint", "crouch": "Crouch", "interact": "Interact", "flashlight": "Flashlight",
	"throw": "Throw item", "drop": "Drop item", "jump": "Jump",
	"hold_breath": "Hold breath (hiding)", "quick_turn": "Quick turn", "lean_left": "Lean left", "lean_right": "Lean right",
}

var _tab: int = 0
var _tab_buttons: Array[Button] = []
var _content: VBoxContainer
var _wait_action: String = ""
var _wait_button: Button = null
var _video: Dictionary = {}
var _panel: PanelContainer
var _return_focus: Control
var _outside_focus: Dictionary = {}


func _a11y() -> Node:
	return get_node_or_null("/root/A11y")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 200
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_video = UI.load_video()
	_build()
	get_viewport().size_changed.connect(_on_resize)


func _on_resize() -> void:
	_fit_panel()
	call_deferred("_rebuild_localized")


func _build() -> void:
	# [20 Nov] capped: at the phone's ~1.7 dp per canvas unit the rows took 11 % of the screen height ("everything too big")
	_dp = minf(MC.dp_scale(get_viewport().get_visible_rect().size, bool(get_meta("qa_touch", false))), 1.2)
	_row_h = maxf(44.0, 48.0 * _dp)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.97)   # the pause title must not ghost through behind the panel
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	_panel = panel
	_fit_panel()
	panel.add_theme_stylebox_override("panel", UI.flat(UI.PANEL, UI.LINE, 2, Vector2(30, 22)))
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	var head := HBoxContainer.new()
	root.add_child(head)
	var phone := GFX.is_mobile() or _dp > 1.01
	var title := UI.label("SETTINGS", 26 if phone else 40, UI.BONE, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var back_top := UI.button("BACK", int(18 * _dp), false)
	back_top.custom_minimum_size.y = _row_h
	back_top.pressed.connect(close_menu)
	head.add_child(back_top)
	root.add_child(UI.divider())

	# on a phone the tabs stay ONE row (swipe it sideways) so the list below keeps most of the screen
	var tabs: Container = HBoxContainer.new() if phone else HFlowContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	if phone:
		var tab_scroll := ScrollContainer.new()
		tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tab_scroll.custom_minimum_size.y = _row_h + 6.0
		tab_scroll.scroll_deadzone = 12
		root.add_child(tab_scroll)
		tab_scroll.add_child(tabs)
	else:
		root.add_child(tabs)
	for i in TABS.size():
		var tb := UI.button(TABS[i], 18 if _dp > 1.01 else 16, false)
		tb.custom_minimum_size = Vector2(maxf(96.0, 88.0 * _dp), _row_h)
		tb.pressed.connect(_select_tab.bind(i))
		if phone:
			tb.mouse_filter = Control.MOUSE_FILTER_PASS
		tabs.add_child(tb)
		_tab_buttons.append(tb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12   # a finger that moves more than this scrolls instead of pressing the row under it
	root.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 4)
	scroll.add_child(_content)

	root.add_child(UI.divider())
	var foot := HBoxContainer.new()
	root.add_child(foot)
	var reset := UI.button("RESET TO DEFAULTS", int(16 * _dp))
	reset.custom_minimum_size.y = _row_h
	reset.pressed.connect(_on_reset)
	foot.add_child(reset)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var done := UI.button("DONE", int(20 * _dp), false)
	done.custom_minimum_size.y = _row_h
	done.pressed.connect(close_menu)
	foot.add_child(done)

	add_child(UI.scanlines(0.18))


func _select_tab(i: int) -> void:
	_cancel_wait()
	_tab = i
	_fill()


func _fill() -> void:
	for c in _content.get_children():
		c.queue_free()
	for i in _tab_buttons.size():
		var active := i == _tab
		_tab_buttons[i].add_theme_color_override("font_color", UI.BLOOD_HI if active else UI.DIM)
	var a := _a11y()
	if a == null:
		_content.add_child(UI.label("Settings service unavailable.", int(16 * _dp), UI.DIM))
		return
	_pass_touch.call_deferred()
	match _tab:
		0: _tab_display(a)
		1: _tab_audio(a)
		2: _tab_gameplay(a)
		3: _tab_access(a)
		4: _tab_controls(a)
		5: _tab_language(a)


# ---- tabs -----------------------------------------------------------------------------------------------------
func _tab_display(a: Node) -> void:
	var G := GFX
	var g: Dictionary = G.load_cfg()
	_toggle("PSX look", "Low-resolution 3D, dither, grain and wobble.", a.psx_effects_enabled, func(v):
		_put(a, "psx_effects_enabled", v)
		GFX.apply_scale(get_tree())
		Prefs.apply_grain(get_tree()))
	_option("PSX strength", G.PSX_LEVELS, G.psx_level(), func(i):
		G.set_option("psx", i, get_tree())
		_fill())
	_toggle("Film grain", "Moving noise over the picture.", Prefs.get_bool("film_grain_enabled"), func(v):
		Prefs.set_pref("film_grain_enabled", v)
		Prefs.apply_grain(get_tree()))
	_toggle("Head-bob", "The camera dips with each step.", Prefs.get_bool("head_bob_enabled"), func(v): Prefs.set_pref("head_bob_enabled", v))
	var bright := _slider("Brightness", "Raise if the night is too dark.", a.brightness * 100.0, 50.0, 150.0, func(v):
		_put(a, "brightness", v / 100.0)
		GFX.apply_display_look(get_tree()), "%")
	_brightness_calibration(bright)
	if not G.is_mobile():   # window mode / resolution / vsync are PC settings; a phone is always full screen
		_option("Window mode", G.WINDOW_MODES, int(g["window_mode"]), func(i): G.set_option("window_mode", i, get_tree()))
		_option("Resolution", G.RESOLUTIONS.map(func(v: Vector2i) -> String: return "%dx%d" % [v.x, v.y]), int(g["resolution"]), func(i): G.set_option("resolution", i, get_tree()))
		_toggle("VSync", "Syncs frames to the monitor (no tearing).", bool(g["vsync"]), func(v): G.set_option("vsync", v, get_tree()))
	_option("Frame-rate cap", ["30 (battery saver)", "60", "Max"], clampi(int(g.get("fps_cap", 1 if G.is_mobile() else 2)), 0, 2), func(i):
		G.set_option("fps_cap", i, get_tree()),
		"Lower saves battery and heat. Max uses everything the device can give.")
	_option("View distance", G.VIEW_DISTANCES, G.view_distance_index(), func(i):
		G.set_option("view", i, get_tree()),
		"How far you can see before the fog. Nearer is faster on phones. Applies at the next load.")
	_option("Tree distance", G.TREE_DISTANCES, G.tree_distance_index(), func(i):
		G.set_option("trees", i, get_tree()),
		"How far the forest is drawn inside the view distance. Applies at the next load.")
	_option("Quality preset", G.PRESETS, int(g["preset"]), func(i):
		G.set_option("preset", i, get_tree())
		_fill())
	_option("Shadow quality", G.SHADOWS, int(g["shadows"]), func(i):
		G.set_option("shadows", i, get_tree())
		_fill())
	_option("Anti-aliasing", G.AA, int(g["aa"]), func(i):
		G.set_option("aa", i, get_tree())
		_fill())
	_option("Texture filtering", G.TEXTURES, int(g["tex"]), func(i):
		G.set_option("tex", i, get_tree())
		_fill())
	_option("Render scale", G.SCALES.map(func(v: int) -> String: return "%d%%" % v), int(g["scale"]), func(i):
		G.set_option("scale", i, get_tree())
		_fill())
	_slider("Scanlines", "CRT lines over the picture.", a.scanline_intensity * 100.0, 0.0, 60.0, func(v):
		_put(a, "scanline_intensity", v / 100.0)
		GFX.apply_display_look(get_tree()), "%")
	_toggle("Vignette", "Darkened screen edges.", a.vignette_enabled, func(v):
		_put(a, "vignette_enabled", v)
		GFX.apply_display_look(get_tree()))


## A near-black symbol on black whose level follows the Brightness slider (the world pass does not touch the UI).
func _brightness_calibration(slider: HSlider) -> void:
	var row := _row()
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(LABEL_W, 64)
	box.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 1), UI.LINE, 1, Vector2(0, 0)))
	row.add_child(box)
	var holder := CenterContainer.new()
	box.add_child(holder)
	var symbol := ColorRect.new()
	symbol.custom_minimum_size = Vector2(26, 26)
	symbol.pivot_offset = Vector2(13, 13)
	symbol.rotation = PI / 4.0
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(symbol)
	var hint := UI.label("Adjust until the symbol is barely visible", int(13 * _dp), UI.DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 240
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)
	var paint := func(v: float) -> void:
		var level := clampf(CALIBRATION_GREY * v / 100.0, 0.0, 1.0)
		symbol.color = Color(level, level, level)
	paint.call(slider.value)
	slider.value_changed.connect(paint)


func _tab_audio(a: Node) -> void:
	_slider("Master", "", _db_pct(a.master_volume_db), 0.0, 100.0, func(v): _vol(a, "master_volume_db", "Master", v), "%")
	_slider("Music", "", _db_pct(a.music_volume_db), 0.0, 100.0, func(v): _vol(a, "music_volume_db", "Music", v), "%")
	_slider("Effects", "", _db_pct(a.sfx_volume_db), 0.0, 100.0, func(v): _vol(a, "sfx_volume_db", "SFX", v), "%")
	var dialogue_muted := not bool(a.get("voices_on"))
	var dialogue_hint := "Spoken dialogue is off. Change it under Language." if dialogue_muted else ""
	_slider("Dialogue volume", dialogue_hint, _db_pct(a.voice_volume_db), 0.0, 100.0, func(v): _vol(a, "voice_volume_db", "Voice", v), "%")
	if dialogue_muted:
		var language_button := UI.button("Open Language", int(17 * _dp), false)
		language_button.custom_minimum_size.y = _row_h
		language_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		language_button.pressed.connect(_open_language_tab)
		_content.add_child(language_button)
	_slider("Ambience", "", _db_pct(a.ambient_volume_db), 0.0, 100.0, func(v): _vol(a, "ambient_volume_db", "Ambient", v), "%")


func _tab_gameplay(a: Node) -> void:
	if not GFX.is_mobile():
		_slider("Mouse sensitivity", "Camera look speed.", a.mouse_look_sensitivity * 100.0, 25.0, 250.0, func(v): _put(a, "mouse_look_sensitivity", v / 100.0), "%")
	_toggle("Invert look (Y)", "", a.invert_y_axis, func(v): _put(a, "invert_y_axis", v))
	_toggle("Toggle sprint", "Press once instead of holding.", a.sprint_toggle, func(v): _put(a, "sprint_toggle", v))
	_toggle("Toggle crouch", "Press once instead of holding.", a.crouch_toggle, func(v): _put(a, "crouch_toggle", v))
	_toggle("Toggle flashlight", "", a.flashlight_toggle, func(v): _put(a, "flashlight_toggle", v))
	_fov_row(a)
	_slider("Scare frequency", "How often random scares fire.", a.horror_intensity * 100.0, 0.0, 100.0, func(v): _put(a, "horror_intensity", v / 100.0), "%")


## Field of view: 60-95 degrees; the lowest notch is "Default" (A11y.fov_deg = 0, the game's own). Applied to the player at once.
func _fov_row(a: Node) -> void:
	var row := _row()
	row.add_child(_row_label("Field of view", "Wider shows more of the room; Default is how the game was made."))
	var s := HSlider.new()
	s.custom_minimum_size = Vector2(260, _row_h)
	s.min_value = 59.0
	s.max_value = 95.0
	s.step = 1.0
	var cur := float(a.get("fov_deg"))
	s.value = 59.0 if cur < 1.0 else clampf(cur, 60.0, 95.0)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_stylebox_override("slider", UI.flat(UI.LINE, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	s.add_theme_stylebox_override("grabber_area", UI.flat(UI.BLOOD, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	s.add_theme_stylebox_override("grabber_area_highlight", UI.flat(UI.BLOOD_HI, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	row.add_child(s)
	var val := UI.label("", int(16 * _dp), UI.BONE)
	val.custom_minimum_size = Vector2(96, 0)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(val)
	var show := func(v: float) -> void:
		val.text = I18N.t("Default") if v < 60.0 else "%d°" % int(v)
	show.call(s.value)
	s.value_changed.connect(func(v: float) -> void:
		show.call(v)
		_put(a, "fov_deg", 0.0 if v < 60.0 else v)
		var g := get_node_or_null("/root/Game")
		if g != null and g.get("player") != null and is_instance_valid(g.get("player")):
			(g.get("player") as Object).call("apply_fov_setting"))


func _tab_access(a: Node) -> void:
	_toggle("Reduce gore", "Turns off blood splatter, trails and gore effects.", bool(a.get("reduce_gore")), func(v): _put(a, "reduce_gore", v))
	_toggle("Reduce motion", "", a.reduce_motion, func(v): _put(a, "reduce_motion", v))
	_toggle("Reduce flashing", "Caps sudden screen flashes.", a.reduce_flashing, func(v): _put(a, "reduce_flashing", v))
	_toggle("Reduce jump scares", "", a.reduce_jump_scares, func(v): _put(a, "reduce_jump_scares", v))
	_toggle("Screen shake", "", a.screen_shake_enabled, func(v): _put(a, "screen_shake_enabled", v))
	_toggle("High-contrast prompts", "", a.high_contrast_prompts, func(v): _put(a, "high_contrast_prompts", v))
	_option("Subtitle size", ["Small", "Medium", "Large"], int(a.subtitle_size), func(i): _put(a, "subtitle_size", i))
	_option("Prompt size", ["Small", "Medium", "Large"], int(a.prompt_size), func(i): _put(a, "prompt_size", i))
	_option("Colour-blind mode", ["Off", "Cyan", "Deuteranopia", "Protanopia", "Tritanopia"], int(a.color_blind_mode), func(i): _put(a, "color_blind_mode", i))


func _tab_controls(a: Node) -> void:
	if GFX.is_mobile() or bool(get_meta("qa_touch", false)):
		_toggle("Large buttons", "Larger touch targets.", a.large_buttons, func(v): _put(a, "large_buttons", v))
		_toggle("Haptics", "Vibration feedback.", a.haptic_enabled, func(v): _put(a, "haptic_enabled", v))
		_slider("Touch sensitivity", "Camera look speed.", a.touch_look_sensitivity * 100.0, 25.0, 250.0, func(v): _put(a, "touch_look_sensitivity", v / 100.0), "%")
		_toggle("Gyro look", "Rotate the phone to fine-tune your aim.", a.gyro_look, func(v): _put(a, "gyro_look", v))
		_option("Controls layout", ["Right-handed", "Left-handed"], 1 if Prefs.get_bool("touch_left_handed") else 0, func(i): Prefs.set_pref("touch_left_handed", i == 1))
		return
	_content.add_child(UI.label("Q/E lean when not throwing or interacting. Controller: LB + right stick to lean. Double-tap back to turn around.", int(14.0 * _dp), UI.DIM))
	_option("Controls layout", ["Right-handed", "Left-handed"], 1 if Prefs.get_bool("touch_left_handed") else 0,
		func(i): Prefs.set_pref("touch_left_handed", i == 1), "Touch screens: which thumb gets the buttons.")
	_content.add_child(UI.label("Click a binding, then press the new key. Esc cancels.", int(14 * _dp), UI.DIM))
	var remapped: Dictionary = a.remapped_keys if a.get("remapped_keys") != null else {}
	for action in ACTION_NAMES.keys():
		if not remapped.has(action):
			continue
		var row := _row()
		row.add_child(_row_label(ACTION_NAMES[action], ""))
		var b := UI.button(_key_text(a, action), int(16 * _dp), false)
		b.custom_minimum_size = Vector2(220, _row_h)
		b.pressed.connect(_begin_wait.bind(action, b))
		row.add_child(b)


func _open_language_tab() -> void:
	var language_tab := TABS.find("LANGUAGE")
	if language_tab < 0 or language_tab >= _tab_buttons.size():
		return
	_select_tab(language_tab)
	var language_tab_button := _tab_buttons[language_tab]
	var tab_scroll := language_tab_button.get_parent().get_parent() as ScrollContainer
	if tab_scroll != null:
		tab_scroll.ensure_control_visible(language_tab_button)
	language_tab_button.grab_focus()


func _tab_language(a: Node) -> void:
	_content.add_child(UI.label("Menus and objectives change the next time a menu or scene opens. Voices and subtitles change at once.", int(14 * _dp), UI.DIM))
	var langs := ["en", "ur"]
	_option("UI language", ["English", "Urdu"], maxi(0, langs.find(a.ui_language)), func(i): _put(a, "ui_language", langs[i]))
	var voice_i := (1 + maxi(0, langs.find(a.voice_language))) if bool(a.get("voices_on")) else 0
	var pick_voice := func(i: int) -> void:
		_put(a, "voices_on", i > 0)
		if i > 0:
			_put(a, "voice_language", langs[i - 1])
	_option("Spoken language", ["Off - text only", "English", "Urdu"], voice_i, pick_voice,
		"Choose English or Urdu for spoken dialogue, or Off to read it as text.")
	var subs := ["en", "ur", "off"]
	_option("Subtitles", ["English", "Urdu", "Off"], maxi(0, subs.find(a.subtitle_language)), func(i): _put(a, "subtitle_language", subs[i]),
		"With the voices off, the dialogue text is always shown.")


# ---- row builders ---------------------------------------------------------------------------------------------
## One settings row: fixed-width label column, then the value right beside it (not pushed to the far edge).
func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = _row_h
	row.add_theme_constant_override("separation", 18)
	_content.add_child(row)
	return row


func _row_label(title: String, desc: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = LABEL_W
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	var shown := I18N.t(title)
	v.add_child(UI.label(shown if I18N.is_ur_ui() else shown.to_upper(), int(17 * _dp), UI.BONE))
	if desc != "":
		var description := UI.label(desc, int(13 * _dp), UI.DIM)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.custom_minimum_size.x = LABEL_W
		v.add_child(description)
	return v


func _toggle(title: String, desc: String, value: bool, cb: Callable) -> void:
	var row := _row()
	row.add_child(_row_label(title, desc))
	var b := UI.button("", int(17 * _dp), false)
	b.custom_minimum_size = Vector2(120, _row_h)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.text = I18N.t("ON") if value else I18N.t("OFF")
	b.add_theme_color_override("font_color", UI.BLOOD_HI if value else UI.DIM)
	b.pressed.connect(func() -> void:
		value = not value
		b.text = I18N.t("ON") if value else I18N.t("OFF")
		b.add_theme_color_override("font_color", UI.BLOOD_HI if value else UI.DIM)
		cb.call(value))
	row.add_child(b)


func _slider(title: String, desc: String, value: float, lo: float, hi: float, cb: Callable, unit: String = "") -> HSlider:
	var row := _row()
	row.add_child(_row_label(title, desc))
	var s := HSlider.new()
	s.custom_minimum_size = Vector2(260, _row_h)
	s.min_value = lo
	s.max_value = hi
	s.step = 1.0
	s.value = clampf(value, lo, hi)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.add_theme_stylebox_override("slider", UI.flat(UI.LINE, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	s.add_theme_stylebox_override("grabber_area", UI.flat(UI.BLOOD, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	s.add_theme_stylebox_override("grabber_area_highlight", UI.flat(UI.BLOOD_HI, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	row.add_child(s)
	var val := UI.label("%d%s" % [int(s.value), unit], int(16 * _dp), UI.BONE)
	val.custom_minimum_size = Vector2(64, 0)
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(val)
	s.value_changed.connect(func(v: float) -> void:
		val.text = "%d%s" % [int(v), unit]
		cb.call(v))
	return s


func _option(title: String, options: Array, current: int, cb: Callable, desc: String = "") -> void:
	var row := _row()
	row.add_child(_row_label(title, desc))
	var idx := current
	var b := UI.button("", int(17 * _dp), false)
	b.custom_minimum_size = Vector2(220, _row_h)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.text = "< %s >" % I18N.t(String(options[clampi(idx, 0, options.size() - 1)])).to_upper()
	b.pressed.connect(func() -> void:
		idx = (idx + 1) % options.size()
		b.text = "< %s >" % I18N.t(String(options[idx])).to_upper()
		cb.call(idx))
	row.add_child(b)


# ---- state helpers --------------------------------------------------------------------------------------------
func _put(a: Node, prop: String, value: Variant) -> void:
	a.set(prop, value)
	a.mark_dirty()
	if prop == "ui_language":
		call_deferred("_rebuild_localized")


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


func _begin_wait(action: String, b: Button) -> void:
	_cancel_wait()
	_wait_action = action
	_wait_button = b
	b.text = I18N.t("PRESS A KEY...")


func _cancel_wait() -> void:
	if _wait_button != null and is_instance_valid(_wait_button) and _wait_action != "":
		var a := _a11y()
		if a != null:
			_wait_button.text = _key_text(a, _wait_action)
	_wait_action = ""
	_wait_button = null


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _wait_action != "":
			_cancel_wait()
		else:
			close_menu()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			if _wait_action != "":
				_cancel_wait()
			else:
				close_menu()
			get_viewport().set_input_as_handled()
			return
		if _wait_action != "":
			var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
			var a := _a11y()
			if a != null:
				a.remap_action(_wait_action, code)
				a.mark_dirty()
				if _wait_button != null:
					_wait_button.text = a.keycode_name(code)
			_wait_action = ""
			_wait_button = null
			get_viewport().set_input_as_handled()


func _on_reset() -> void:
	_cancel_wait()
	var a := _a11y()
	if a != null:
		a.reset_to_defaults()
		a.reset_remappings()
		a.save_settings()
	Prefs.reset()
	Prefs.apply_grain(get_tree())
	GFX.reset_to_defaults(get_tree())
	_rebuild_localized()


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
	for b in _tab_buttons:
		b.grab_focus()
		break


func close_menu() -> void:
	_cancel_wait()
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
	if GFX.is_mobile() or _dp > 1.01:
		# a phone: the whole screen (minus the notch margin), not a 860x640 box
		var full := get_viewport_rect().size - Vector2(24, 12)
		_panel.custom_minimum_size = full
		return
	var available := get_viewport_rect().size - Vector2(32, 32)
	_panel.custom_minimum_size = Vector2(minf(860, available.x), minf(640, available.y))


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
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_tab_buttons.clear()
	layout_direction = Control.LAYOUT_DIRECTION_RTL if I18N.is_ur_ui() else Control.LAYOUT_DIRECTION_LTR
	_build()
	_fill()
	if not _tab_buttons.is_empty():
		_tab_buttons[_tab].grab_focus()
