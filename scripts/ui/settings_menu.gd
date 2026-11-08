extends Control

## SettingsMenu — Clean, Responsive 5-Section Settings Interface for "The Uncle"
## Built entirely with Godot Control and Container systems for perfect responsiveness.
## Sections:
##   0: Graphics (PSX shader, scanlines, vignette, brightness, display mode)
##   1: Audio (Master, SFX, Ambient, Music, Humming)
##   2: Gameplay (Invert Y, Sprint hold/toggle, Crouch hold/toggle, Prompt size, Horror intensity)
##   3: Controls (Full key remapping for movement, interact, flashlight, crouch, sprint, jump)
##   4: Accessibility (Reduce motion, reduce flashing, screen shake, high contrast, colorblind mode, subtitle size)

const AccessibilityScript = preload("res://scripts/ui/accessibility.gd")
const TranslationManager = preload("res://scripts/systems/translation_manager.gd")
const SaveManager = preload("res://scripts/systems/save_manager.gd")

const FONT_TITLE := "res://assets/ui/fonts/IMFellEnglishSC-Regular.ttf"
const FONT_UI := "res://assets/ui/fonts/Inter-Variable.ttf"

# Legacy compatibility variables
static var voice_acting_enabled: bool = false
static var locale: String = "en"

enum TabIndex {
	GRAPHICS = 0,
	AUDIO = 1,
	GAMEPLAY = 2,
	CONTROLS = 3,
	ACCESSIBILITY = 4
}

const TAB_NAMES := [
	"Graphics",
	"Audio",
	"Gameplay",
	"Controls",
	"Accessibility"
]

const CORE_ACTIONS := {
	"interact": "Interact / Inspect",
	"flashlight": "Flashlight Toggle",
	"sprint": "Sprint / Fast Move",
	"crouch": "Crouch / Duck",
	"jump": "Jump / Step Over",
	"ui_up": "Move Forward",
	"ui_down": "Move Backward",
	"ui_left": "Move Left (Strafe)",
	"ui_right": "Move Right (Strafe)"
}

var _f_title: Font = null
var _f_ui: Font = null

var _panel_container: PanelContainer = null
var _tabs_container: HBoxContainer = null
var _tab_buttons: Array[Button] = []
var _content_scroll: ScrollContainer = null
var _content_vbox: VBoxContainer = null
var _active_tab: int = TabIndex.GRAPHICS

# Key remapping state
var _waiting_for_action: String = ""
var _waiting_button: Button = null

# Live UI references for sync
var _control_widgets: Dictionary = {}


func _get_a11y() -> Node:
	return get_node_or_null("/root/A11y")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	_load_fonts()
	_build_ui()

	var a11y = _get_a11y()
	if a11y != null:
		if not a11y.settings_changed.is_connected(_on_a11y_settings_changed):
			a11y.settings_changed.connect(_on_a11y_settings_changed)


func _load_fonts() -> void:
	if ResourceLoader.exists(FONT_TITLE):
		_f_title = load(FONT_TITLE)
	if ResourceLoader.exists(FONT_UI):
		_f_ui = load(FONT_UI)


func _build_ui() -> void:
	for c in get_children():
		c.queue_free()

	# 1. Dark high-opacity backdrop so main menu doesn't bleed through
	var dim := ColorRect.new()
	dim.name = "BackdropDim"
	dim.color = Color(0.012, 0.012, 0.015, 0.96)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			if _waiting_for_action != "":
				_cancel_remap()
			else:
				close_menu())
	add_child(dim)

	# 2. Main Centered Responsive Dialog Container
	var center_wrap := CenterContainer.new()
	center_wrap.name = "CenterWrap"
	center_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_wrap)

	_panel_container = PanelContainer.new()
	_panel_container.name = "DialogPanel"
	_panel_container.custom_minimum_size = Vector2(800.0, 530.0)
	_panel_container.mouse_filter = Control.MOUSE_FILTER_STOP

	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.06, 0.05, 0.05, 0.98)
	pstyle.border_color = Color(0.55, 0.22, 0.16)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(6)
	pstyle.content_margin_left = 28.0
	pstyle.content_margin_right = 28.0
	pstyle.content_margin_top = 22.0
	pstyle.content_margin_bottom = 20.0
	_panel_container.add_theme_stylebox_override("panel", pstyle)
	center_wrap.add_child(_panel_container)

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "MainVBox"
	main_vbox.add_theme_constant_override("separation", 14)
	_panel_container.add_child(main_vbox)

	# --- Header Bar (Title, Subtitle, Close Button) ---
	var header_bar := HBoxContainer.new()
	header_bar.name = "HeaderBar"
	main_vbox.add_child(header_bar)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header_bar.add_child(title_col)

	var subhead := Label.new()
	subhead.text = "THE UNCLE • PREFERENCES"
	if _f_ui: subhead.add_theme_font_override("font", _f_ui)
	subhead.add_theme_font_size_override("font_size", 11)
	subhead.add_theme_color_override("font_color", Color(0.65, 0.55, 0.45))
	title_col.add_child(subhead)

	var title := Label.new()
	title.text = "SETTINGS"
	if _f_title: title.add_theme_font_override("font", _f_title)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80))
	title_col.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.flat = true
	close_btn.custom_minimum_size = Vector2(36.0, 36.0)
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.add_theme_color_override("font_color", Color(0.85, 0.70, 0.65))
	close_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.35, 0.25))
	close_btn.pressed.connect(close_menu)
	header_bar.add_child(close_btn)

	# --- Divider ---
	var div1 := HSeparator.new()
	div1.modulate = Color(0.5, 0.45, 0.4, 0.35)
	main_vbox.add_child(div1)

	# --- 5 Tab Buttons Bar ---
	_tabs_container = HBoxContainer.new()
	_tabs_container.name = "TabsBar"
	_tabs_container.alignment = BoxContainer.ALIGNMENT_CENTER
	_tabs_container.add_theme_constant_override("separation", 10)
	main_vbox.add_child(_tabs_container)

	_tab_buttons.clear()
	for i in range(TAB_NAMES.size()):
		var t_btn := Button.new()
		t_btn.name = "Tab_" + TAB_NAMES[i]
		t_btn.text = TAB_NAMES[i]
		t_btn.flat = true
		t_btn.toggle_mode = true
		t_btn.button_pressed = (i == _active_tab)
		t_btn.custom_minimum_size = Vector2(130.0, 34.0)
		if _f_ui: t_btn.add_theme_font_override("font", _f_ui)
		t_btn.add_theme_font_size_override("font_size", 14)
		t_btn.pressed.connect(_on_tab_pressed.bind(i))
		_tabs_container.add_child(t_btn)
		_tab_buttons.append(t_btn)

	_update_tab_button_styles()

	# --- Divider ---
	var div2 := HSeparator.new()
	div2.modulate = Color(0.5, 0.45, 0.4, 0.3)
	main_vbox.add_child(div2)

	# --- Scrollable Content Container ---
	_content_scroll = ScrollContainer.new()
	_content_scroll.name = "ContentScroll"
	_content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(_content_scroll)

	_content_vbox = VBoxContainer.new()
	_content_vbox.name = "ContentVBox"
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 16)
	_content_scroll.add_child(_content_vbox)

	# --- Divider ---
	var div3 := HSeparator.new()
	div3.modulate = Color(0.5, 0.45, 0.4, 0.35)
	main_vbox.add_child(div3)

	# --- Footer Action Bar ---
	var footer_bar := HBoxContainer.new()
	footer_bar.name = "FooterBar"
	main_vbox.add_child(footer_bar)

	var reset_btn := Button.new()
	reset_btn.name = "ResetButton"
	reset_btn.text = "Reset to Defaults"
	reset_btn.flat = true
	if _f_ui: reset_btn.add_theme_font_override("font", _f_ui)
	reset_btn.add_theme_font_size_override("font_size", 13)
	reset_btn.add_theme_color_override("font_color", Color(0.75, 0.45, 0.40))
	reset_btn.add_theme_color_override("font_hover_color", Color(0.95, 0.35, 0.28))
	reset_btn.pressed.connect(_on_reset_pressed)
	footer_bar.add_child(reset_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_bar.add_child(spacer)

	var apply_btn := Button.new()
	apply_btn.name = "ApplyButton"
	apply_btn.text = "Save & Close"
	apply_btn.custom_minimum_size = Vector2(140.0, 36.0)
	if _f_ui: apply_btn.add_theme_font_override("font", _f_ui)
	apply_btn.add_theme_font_size_override("font_size", 14)
	apply_btn.pressed.connect(close_menu)
	footer_bar.add_child(apply_btn)

	_populate_active_tab()


func _on_tab_pressed(tab_idx: int) -> void:
	if _waiting_for_action != "":
		_cancel_remap()
	_active_tab = tab_idx
	_update_tab_button_styles()
	_populate_active_tab()


func _update_tab_button_styles() -> void:
	for i in range(_tab_buttons.size()):
		var b := _tab_buttons[i]
		var is_active := (i == _active_tab)
		b.button_pressed = is_active
		if is_active:
			b.add_theme_color_override("font_color", Color(1.0, 0.90, 0.72))
			b.add_theme_color_override("font_pressed_color", Color(1.0, 0.90, 0.72))
		else:
			b.add_theme_color_override("font_color", Color(0.65, 0.60, 0.52))
			b.add_theme_color_override("font_hover_color", Color(0.85, 0.80, 0.70))


func _populate_active_tab() -> void:
	if _content_vbox == null:
		return
	for c in _content_vbox.get_children():
		c.queue_free()
	_control_widgets.clear()

	match _active_tab:
		TabIndex.GRAPHICS:
			_build_graphics_tab()
		TabIndex.AUDIO:
			_build_audio_tab()
		TabIndex.GAMEPLAY:
			_build_gameplay_tab()
		TabIndex.CONTROLS:
			_build_controls_tab()
		TabIndex.ACCESSIBILITY:
			_build_accessibility_tab()


# ---------------------------------------------------------------------------
# TAB 0: GRAPHICS
# ---------------------------------------------------------------------------
func _build_graphics_tab() -> void:
	var a11y = _get_a11y()
	var psx_on: bool = a11y.psx_effects_enabled if a11y else false
	var scan_val: float = a11y.scanline_intensity if a11y else 0.18
	var vig_on: bool = a11y.vignette_enabled if a11y else true
	var bright_val: float = a11y.brightness if a11y else 1.0

	_add_toggle_row("psx_effects", "PSX Retro CRT Shader", "Pixelation, vertex wobble and vintage horror rendering", psx_on, func(v: bool):
		var a = _get_a11y()
		if a:
			a.psx_effects_enabled = v
			a.save_settings())

	_add_slider_row("scanlines", "Scanline Intensity", "Authentic CRT phosphor line strength", scan_val, 0.0, 1.0, 0.05, func(v: float):
		var a = _get_a11y()
		if a:
			a.scanline_intensity = v
			a.save_settings())

	_add_toggle_row("vignette", "Vignette & Lens Shadow", "Darkened screen edges for claustrophobic dread", vig_on, func(v: bool):
		var a = _get_a11y()
		if a:
			a.vignette_enabled = v
			a.save_settings())

	_add_slider_row("brightness", "Screen Brightness", "Adjust ambient visibility without breaking horror shadows", bright_val, 0.5, 1.8, 0.05, func(v: float):
		var a = _get_a11y()
		if a:
			a.brightness = v
			a.save_settings())

	# Window / Display mode
	var cur_mode = DisplayServer.window_get_mode()
	var mode_idx := 0
	if cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or cur_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		mode_idx = 1
	_add_option_row("display_mode", "Display Mode", "Toggle between Windowed and Fullscreen display", ["Windowed (1280x720)", "Fullscreen"], mode_idx, func(idx: int):
		if idx == 1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED))


# ---------------------------------------------------------------------------
# TAB 1: AUDIO
# ---------------------------------------------------------------------------
func _build_audio_tab() -> void:
	var a11y = _get_a11y()
	var m_db: float = a11y.master_volume_db if a11y else 0.0
	var s_db: float = a11y.sfx_volume_db if a11y else 0.0
	var a_db: float = a11y.ambient_volume_db if a11y else 0.0
	var mu_db: float = a11y.music_volume_db if a11y else 0.0
	var h_db: float = a11y.humming_volume_db if a11y else 0.0

	_add_slider_row("master_vol", "Master Volume", "Overall game loudness", _db_to_pct(m_db), 0.0, 100.0, 1.0, func(pct: float):
		var a = _get_a11y()
		if a:
			a.master_volume_db = _pct_to_db(pct)
			_apply_audio_bus("Master", a.master_volume_db)
			a.save_settings(), "%")

	_add_slider_row("sfx_vol", "Sound Effects (SFX)", "Footsteps, doors, floorboards and object interactions", _db_to_pct(s_db), 0.0, 100.0, 1.0, func(pct: float):
		var a = _get_a11y()
		if a:
			a.sfx_volume_db = _pct_to_db(pct)
			_apply_audio_bus("SFX", a.sfx_volume_db)
			a.save_settings(), "%")

	_add_slider_row("ambient_vol", "Ambient Atmosphere", "Colony wind, house settling and room tone", _db_to_pct(a_db), 0.0, 100.0, 1.0, func(pct: float):
		var a = _get_a11y()
		if a:
			a.ambient_volume_db = _pct_to_db(pct)
			_apply_audio_bus("Ambient", a.ambient_volume_db)
			a.save_settings(), "%")

	_add_slider_row("music_vol", "Music & Tension Score", "Psychological horror drone and cinematic cues", _db_to_pct(mu_db), 0.0, 100.0, 1.0, func(pct: float):
		var a = _get_a11y()
		if a:
			a.music_volume_db = _pct_to_db(pct)
			_apply_audio_bus("Music", a.music_volume_db)
			a.save_settings(), "%")

	_add_slider_row("humming_vol", "Subconscious Humming", "Uncle Nadeem's distant domestic humming", _db_to_pct(h_db), 0.0, 100.0, 1.0, func(pct: float):
		var a = _get_a11y()
		if a:
			a.humming_volume_db = _pct_to_db(pct)
			_apply_audio_bus("Humming", a.humming_volume_db)
			a.save_settings(), "%")


# ---------------------------------------------------------------------------
# TAB 2: GAMEPLAY
# ---------------------------------------------------------------------------
func _build_gameplay_tab() -> void:
	var a11y = _get_a11y()
	var inv_y: bool = a11y.invert_y_axis if a11y else false
	var spr_toggle: bool = a11y.sprint_toggle if a11y else false
	var cr_toggle: bool = a11y.crouch_toggle if a11y else false
	var p_size: int = int(a11y.prompt_size) if a11y else 1
	var h_int: float = (a11y.horror_intensity * 100.0) if a11y else 50.0

	_add_toggle_row("invert_y", "Invert Look Y-Axis", "Invert vertical mouse pitch camera control", inv_y, func(v: bool):
		var a = _get_a11y()
		if a:
			a.invert_y_axis = v
			a.save_settings())

	_add_option_row("sprint_mode", "Sprint Behavior", "Choose between holding or toggling sprint", ["Hold to Sprint", "Toggle Sprint"], 1 if spr_toggle else 0, func(idx: int):
		var a = _get_a11y()
		if a:
			a.sprint_toggle = (idx == 1)
			a.save_settings())

	_add_option_row("crouch_mode", "Crouch Behavior", "Choose between holding or toggling crouch", ["Hold to Crouch", "Toggle Crouch"], 1 if cr_toggle else 0, func(idx: int):
		var a = _get_a11y()
		if a:
			a.crouch_toggle = (idx == 1)
			a.save_settings())

	_add_option_row("prompt_size", "Interaction Prompt Size", "Size of on-screen button prompts for doors and pickups", ["Small", "Medium (Default)", "Large"], p_size, func(idx: int):
		var a = _get_a11y()
		if a:
			a.prompt_size = idx
			a.save_settings())

	_add_slider_row("horror_intensity", "Horror Intensity", "Frequency of atmospheric events and jump scares", h_int, 0.0, 100.0, 5.0, func(v: float):
		var a = _get_a11y()
		if a:
			a.horror_intensity = v / 100.0
			a.save_settings(), "%")


# ---------------------------------------------------------------------------
# TAB 3: CONTROLS
# ---------------------------------------------------------------------------
func _build_controls_tab() -> void:
	var info_lbl := Label.new()
	info_lbl.text = "Click any binding button below to remap that action. Press Escape to cancel."
	if _f_ui: info_lbl.add_theme_font_override("font", _f_ui)
	info_lbl.add_theme_font_size_override("font_size", 12)
	info_lbl.add_theme_color_override("font_color", Color(0.72, 0.65, 0.55))
	_content_vbox.add_child(info_lbl)

	for action in CORE_ACTIONS.keys():
		_add_key_remap_row(action, CORE_ACTIONS[action])


# ---------------------------------------------------------------------------
# TAB 4: ACCESSIBILITY
# ---------------------------------------------------------------------------
func _build_accessibility_tab() -> void:
	var a11y = _get_a11y()
	var red_mot: bool = a11y.reduce_motion if a11y else false
	var red_fl: bool = a11y.reduce_flashing if a11y else false
	var scr_sh: bool = a11y.screen_shake_enabled if a11y else true
	var hi_con: bool = a11y.high_contrast_prompts if a11y else false
	var cb_mode: int = int(a11y.color_blind_mode) if a11y else 0
	var red_sc: bool = a11y.reduce_jump_scares if a11y else false
	var sub_sz: int = int(a11y.subtitle_size) if a11y else 1

	_add_toggle_row("reduce_motion", "Reduce Camera Motion", "Minimize head bobbing and intense camera sway", red_mot, func(v: bool):
		var a = _get_a11y()
		if a:
			a.reduce_motion = v
			a.save_settings())

	_add_toggle_row("reduce_flashing", "Reduce Screen Flashes", "Cap sudden light flashes for photosensitive comfort", red_fl, func(v: bool):
		var a = _get_a11y()
		if a:
			a.reduce_flashing = v
			a.save_settings())

	_add_toggle_row("screen_shake", "Screen Shake Effects", "Enable camera impact vibration on dramatic events", scr_sh, func(v: bool):
		var a = _get_a11y()
		if a:
			a.screen_shake_enabled = v
			a.save_settings())

	_add_toggle_row("high_contrast", "High Contrast Prompts", "Add solid background borders behind all interaction text", hi_con, func(v: bool):
		var a = _get_a11y()
		if a:
			a.high_contrast_prompts = v
			a.save_settings())

	_add_option_row("colorblind", "Color Vision Filter", "Post-processing color adaptation", ["None", "Cyan", "Deuteranopia", "Protanopia", "Tritanopia"], cb_mode, func(idx: int):
		var a = _get_a11y()
		if a:
			a.color_blind_mode = idx
			a.save_settings())

	_add_toggle_row("reduce_scares", "Mute Extreme Jump Scares", "Soften sudden audio peaks and extreme stinger moments", red_sc, func(v: bool):
		var a = _get_a11y()
		if a:
			a.reduce_jump_scares = v
			a.save_settings())

	_add_option_row("sub_size", "Dialogue & Subtitle Size", "Display scale of spoken subtitles and inner thoughts", ["Small (14pt)", "Medium (18pt)", "Large (22pt)"], sub_sz, func(idx: int):
		var a = _get_a11y()
		if a:
			a.subtitle_size = idx
			a.save_settings())


# ---------------------------------------------------------------------------
# MODULAR ROW BUILDERS
# ---------------------------------------------------------------------------
func _add_toggle_row(id: String, label_text: String, desc_text: String, current_val: bool, on_changed: Callable) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + id
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	row.add_child(text_col)

	var lbl := Label.new()
	lbl.text = label_text
	if _f_ui: lbl.add_theme_font_override("font", _f_ui)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 0.80))
	text_col.add_child(lbl)

	if desc_text != "":
		var sub := Label.new()
		sub.text = desc_text
		if _f_ui: sub.add_theme_font_override("font", _f_ui)
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color(0.60, 0.55, 0.48))
		text_col.add_child(sub)

	var check := CheckBox.new()
	check.button_pressed = current_val
	check.custom_minimum_size = Vector2(40.0, 32.0)
	check.toggled.connect(on_changed)
	row.add_child(check)
	_control_widgets[id] = check


func _add_slider_row(id: String, label_text: String, desc_text: String, current_val: float, min_val: float, max_val: float, step: float, on_changed: Callable, unit: String = "") -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + id
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	row.add_child(text_col)

	var lbl := Label.new()
	lbl.text = label_text
	if _f_ui: lbl.add_theme_font_override("font", _f_ui)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 0.80))
	text_col.add_child(lbl)

	if desc_text != "":
		var sub := Label.new()
		sub.text = desc_text
		if _f_ui: sub.add_theme_font_override("font", _f_ui)
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color(0.60, 0.55, 0.48))
		text_col.add_child(sub)

	var control_col := HBoxContainer.new()
	control_col.add_theme_constant_override("separation", 10)
	row.add_child(control_col)

	var slider := HSlider.new()
	slider.min_value = min_val
	slider.max_value = max_val
	slider.step = step
	slider.value = current_val
	slider.custom_minimum_size = Vector2(180.0, 24.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control_col.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(46.0, 0.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _f_ui: val_lbl.add_theme_font_override("font", _f_ui)
	val_lbl.add_theme_font_size_override("font_size", 13)
	val_lbl.add_theme_color_override("font_color", Color(0.85, 0.78, 0.65))
	val_lbl.text = str(int(current_val)) + unit if unit != "" else ("%.2f" % current_val)
	control_col.add_child(val_lbl)

	slider.value_changed.connect(func(v: float):
		val_lbl.text = str(int(v)) + unit if unit != "" else ("%.2f" % v)
		on_changed.call(v))

	_control_widgets[id] = slider


func _add_option_row(id: String, label_text: String, desc_text: String, options: Array, current_idx: int, on_selected: Callable) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + id
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	row.add_child(text_col)

	var lbl := Label.new()
	lbl.text = label_text
	if _f_ui: lbl.add_theme_font_override("font", _f_ui)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 0.80))
	text_col.add_child(lbl)

	if desc_text != "":
		var sub := Label.new()
		sub.text = desc_text
		if _f_ui: sub.add_theme_font_override("font", _f_ui)
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color(0.60, 0.55, 0.48))
		text_col.add_child(sub)

	var opt_btn := OptionButton.new()
	opt_btn.custom_minimum_size = Vector2(180.0, 32.0)
	if _f_ui: opt_btn.add_theme_font_override("font", _f_ui)
	opt_btn.add_theme_font_size_override("font_size", 13)
	for i in range(options.size()):
		opt_btn.add_item(options[i], i)
	opt_btn.selected = current_idx
	opt_btn.item_selected.connect(on_selected)
	row.add_child(opt_btn)
	_control_widgets[id] = opt_btn


func _add_key_remap_row(action: String, display_name: String) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_Key_" + action
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_child(row)

	var lbl := Label.new()
	lbl.text = display_name
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _f_ui: lbl.add_theme_font_override("font", _f_ui)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.76))
	row.add_child(lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(160.0, 32.0)
	var a11y = _get_a11y()
	var cur_key: int = int(a11y.remapped_keys.get(action, 0)) if (a11y and a11y.get("remapped_keys")) else 0
	btn.text = a11y.keycode_name(cur_key) if (a11y and cur_key != 0) else _get_action_default_key_name(action)
	if _f_ui: btn.add_theme_font_override("font", _f_ui)
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(0.95, 0.88, 0.70))
	btn.pressed.connect(_begin_remap.bind(action, btn))
	row.add_child(btn)
	_control_widgets["key_" + action] = btn


func _get_action_default_key_name(action: String) -> String:
	var events = InputMap.action_get_events(action)
	for ev in events:
		if ev is InputEventKey:
			return OS.get_keycode_string(ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode)
	return "Unassigned"


# ---------------------------------------------------------------------------
# KEY REMAPPING LOGIC
# ---------------------------------------------------------------------------
func _begin_remap(action: String, b: Button) -> void:
	_waiting_for_action = action
	_waiting_button = b
	b.text = "[ Press Any Key... ]"
	b.add_theme_color_override("font_color", Color(1.0, 0.40, 0.25))


func _cancel_remap() -> void:
	if _waiting_button and _waiting_for_action != "":
		var a11y = _get_a11y()
		var cur_key: int = int(a11y.remapped_keys.get(_waiting_for_action, 0)) if (a11y and a11y.get("remapped_keys")) else 0
		_waiting_button.text = a11y.keycode_name(cur_key) if (a11y and cur_key != 0) else _get_action_default_key_name(_waiting_for_action)
		_waiting_button.add_theme_color_override("font_color", Color(0.95, 0.88, 0.70))
	_waiting_for_action = ""
	_waiting_button = null


func _input(event: InputEvent) -> void:
	if not visible:
		return

	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.physical_keycode == KEY_ESCAPE and event.pressed):
		if _waiting_for_action != "":
			_cancel_remap()
		else:
			close_menu()
		get_viewport().set_input_as_handled()
		return

	if _waiting_for_action == "":
		return

	if event is InputEventKey and event.pressed:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		var a11y = _get_a11y()
		if a11y != null:
			a11y.remap_action(_waiting_for_action, code)
			a11y.save_settings()
			if _waiting_button:
				_waiting_button.text = a11y.keycode_name(code)
				_waiting_button.add_theme_color_override("font_color", Color(0.95, 0.88, 0.70))
		_waiting_for_action = ""
		_waiting_button = null
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# HELPERS & RESET
# ---------------------------------------------------------------------------
func _db_to_pct(db: float) -> float:
	return clamp(db_to_linear(db) * 100.0, 0.0, 100.0)


func _pct_to_db(pct: float) -> float:
	if pct <= 0.001:
		return -80.0
	return linear_to_db(pct / 100.0)


func _apply_audio_bus(bus_name: String, db: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx != -1:
		AudioServer.set_bus_volume_db(idx, db)


func _on_reset_pressed() -> void:
	if _waiting_for_action != "":
		_cancel_remap()
	var a11y = _get_a11y()
	if a11y != null:
		a11y.reset_to_defaults()
		a11y.reset_remappings()
		a11y.save_settings()
	_populate_active_tab()


func _on_a11y_settings_changed() -> void:
	if visible:
		_populate_active_tab()


# ---------------------------------------------------------------------------
# PUBLIC API
# ---------------------------------------------------------------------------
func show_menu() -> void:
	visible = true
	_active_tab = TabIndex.GRAPHICS
	_update_tab_button_styles()
	_populate_active_tab()


func close_menu() -> void:
	if _waiting_for_action != "":
		_cancel_remap()
	visible = false
	var a11y = _get_a11y()
	if a11y != null:
		a11y.save_settings()
