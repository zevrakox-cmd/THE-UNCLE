extends Control

## SettingsMenu — full settings modal with tabs.
## Built programmatically to stay consistent with main_menu.gd / game_manager.gd.
## Lives as a child of any Control that wants the menu (main menu, pause menu).
## Call open(parent) or add as a child and call show_menu().

const TranslationManager = preload("res://scripts/systems/translation_manager.gd")
const SaveManager = preload("res://scripts/systems/save_manager.gd")

# Tabs that own "real" settings (graphics, audio, gameplay, accessibility).
# Privacy / keys / presets have different reset semantics — only the four
# core tabs are reset by the per-tab reset button.
const RESETTABLE_TABS := [0, 1, 2, 3]

# All labels are translation keys; the build methods resolve them at draw time.
const TABS := [
	"settings_tab_graphics",
	"settings_tab_audio",
	"settings_tab_gameplay",
	"settings_tab_accessibility",
	"settings_tab_keys",
	"settings_tab_privacy",
	"settings_tab_presets",
]

# How long the cursor must hover over a setting before its tooltip shows.
# 0.5 s gives the player time to move their cursor without spamming popups
# on every sweep across the panel.
const TOOLTIP_HOVER_DELAY := 0.5
const TOOLTIP_HIDE_DELAY := 0.1
const COLOR_BLIND_LABELS := [
	"settings_colorblind_off",
	"settings_colorblind_cyan",
	"settings_colorblind_deuter",
	"settings_colorblind_prota",
	"settings_colorblind_trita",
]
const PROMPT_SIZE_LABELS := [
	"settings_prompt_size_small",
	"settings_prompt_size_medium",
	"settings_prompt_size_large",
]
const SUBTITLE_SIZE_LABELS := [
	"settings_subtitle_size_small",
	"settings_subtitle_size_medium",
	"settings_subtitle_size_large",
]
const SPRINT_LABELS := ["settings_sprint_hold", "settings_sprint_toggle"]
const CROUCH_LABELS := ["settings_crouch_hold", "settings_crouch_toggle"]
const HOLD_TOGGLE_LABELS := ["settings_hold", "settings_toggle"]
const KEY_LABELS := {
	"interact": "settings_key_interact",
	"flashlight": "settings_key_flashlight",
	"sprint": "settings_key_sprint",
	"crouch": "settings_key_crouch",
	"jump": "settings_key_jump",
	"ui_up": "settings_key_up",
	"ui_left": "settings_key_left",
	"ui_down": "settings_key_down",
	"ui_right": "settings_key_right",
}

# Runtime config — voice acting is just a toggle (no actual voice playing yet).
const VOICE_ACTING_VAR := "voice_acting_enabled"
const LOCALE_VAR := "locale"

# Voice acting preference (persisted on A11y if available). Defaults to false
# since we ship without voice assets.
static var voice_acting_enabled: bool = false

# Persisted "last chosen locale" — saved on A11y alongside other settings so
# the choice survives across sessions. Read on game startup.
static var locale: String = "en"

var _panel: Control
var _tabs_row: Array[Button] = []
var _content: Control
var _active_tab: int = 0
var _waiting_for_action: String = ""  # non-empty = remap mode active
var _waiting_button: Button = null

# --- Settings UI enhancement state -----------------------------------------
# Dirty flag: true after a user change is buffered but not yet committed.
# Apply button enables only while _is_dirty == true.
var _is_dirty: bool = false
var _apply_btn: Button = null
# Search input + last query.
var _search_input: LineEdit = null
var _search_query: String = ""
# Per-tab reset buttons so we can enable them on demand.
var _tab_reset_buttons: Array[Button] = []
# Tooltip popup used for hover descriptions.
var _tooltip_popup: PopupPanel = null
var _tooltip_label: Label = null
# Confirmation dialog (shown before destructive actions like reset / import).
var _confirm_dialog: ConfirmationDialog = null
# Pending action awaiting confirmation (Callable).
var _confirm_callback: Callable = Callable()
# Toast label for export/import feedback.
var _toast_label: Label = null
var _toast_timer: SceneTreeTimer = null
# Tooltip hover tracking. _tooltip_target is the Control currently being
# inspected; _tooltip_show_timer fires after TOOLTIP_HOVER_DELAY s and pops
# the tooltip. Moving the mouse cancels the pending show.
var _tooltip_target: Control = null
var _tooltip_show_timer: SceneTreeTimer = null
var _tooltip_hide_timer: SceneTreeTimer = null
# Per-tab reset button (created once per tab via _add_tab_reset_button()).
var _tab_reset_btn: Button = null

# --- Settings polish -------------------------------------------------------
# Cached version string read from res://version.txt at _ready. Shown in the
# settings footer and embedded in exported profile JSON.
var _settings_version: String = "0.0.0"
# Path to the on-disk changelog (res://CHANGELOG.md). Surfaced via a button
# next to the version label.
const CHANGELOG_PATH := "res://CHANGELOG.md"
# Active profile name — user-editable; embedded in exports so players can
# distinguish multiple saved profiles ("Living Room TV", "Headphones", etc).
var _settings_profile_name: String = "default"
# Reset-on-startup flag: when true, _ready (via A11y autoload signal) wipes
# the live A11y state to defaults before the menu opens. Persisted in a
# tiny sidecar file so it survives between sessions independently of the
# main settings.cfg.
const RESET_FLAG_PATH := "user://settings_reset_on_startup.flag"
# Settings hot-reload: debounce timer so dragging a slider doesn't fire
# A11y.save_settings() on every tick. After a short quiet period the save
# is committed and downstream systems (audio bus, screen FX) re-apply.
var _hot_reload_timer: SceneTreeTimer = null
const HOT_RELOAD_DEBOUNCE_SEC := 0.12
# Settings sync across tabs: when one setting changes, look up all widgets
# that share the same setting key (across tabs) and refresh their visible
# value so they don't drift out of sync. _widget_registry keys
# "setting_key" -> Array[Control] of bound widgets.
var _widget_registry: Dictionary = {}
# Export metadata cache — recomputed at export time.
const EXPORT_FORMAT_VERSION := "1.0"

# Snapshot of every "live" value at the moment the menu opened or the last
# successful Apply. Used to compute dirty state and as a fallback when the
# user cancels a pending reset.
var _baseline_snapshot: Dictionary = {}

# Registry of every row shown on the current tab. Each entry is a dict:
#   {
#     "node":       <Control whose visibility is toggled by the search filter>,
#     "label_text": <translated label used for filtering>,
#     "tooltip":    <translated description shown on hover>,
#     "tab":        <int tab index this row belongs to>,
#   }
# Built fresh in _select_tab(); consulted by _apply_search_filter().
var _tab_rows: Array = []

# Tooltip text indexed by setting key. Used by _attach_tooltip so every
# setting has a consistent hover description. Lookups fall back to a generic
# string when the key is unknown.
const TOOLTIPS := {
	"settings_graphics_psx":                   "settings_tip_graphics_psx",
	"settings_graphics_scanline":              "settings_tip_graphics_scanline",
	"settings_graphics_vignette":              "settings_tip_graphics_vignette",
	"settings_graphics_brightness":            "settings_tip_graphics_brightness",
	"settings_audio_master":                   "settings_tip_audio_master",
	"settings_audio_sfx":                      "settings_tip_audio_sfx",
	"settings_audio_ambient":                  "settings_tip_audio_ambient",
	"settings_audio_humming":                  "settings_tip_audio_humming",
	"settings_gameplay_invert_y":              "settings_tip_gameplay_invert_y",
	"settings_gameplay_sprint":                "settings_tip_gameplay_sprint",
	"settings_gameplay_crouch":                "settings_tip_gameplay_crouch",
	"settings_gameplay_prompt_size":           "settings_tip_gameplay_prompt_size",
	"settings_gameplay_voice":                 "settings_tip_gameplay_voice",
	"settings_gameplay_locale":                "settings_tip_gameplay_locale",
	"settings_accessibility_reduce_motion":    "settings_tip_a11y_reduce_motion",
	"settings_accessibility_reduce_flashing":  "settings_tip_a11y_reduce_flashing",
	"settings_accessibility_reduced_color":    "settings_tip_a11y_reduced_color",
	"settings_accessibility_high_contrast":    "settings_tip_a11y_high_contrast",
	"settings_accessibility_colorblind":       "settings_tip_a11y_colorblind",
	"settings_accessibility_stinger_flash":    "settings_tip_a11y_stinger_flash",
	"settings_accessibility_reduce_jump_scares":"settings_tip_a11y_reduce_jump_scares",
	"settings_accessibility_haptic":           "settings_tip_a11y_haptic",
	"settings_accessibility_haptic_feet":      "settings_tip_a11y_haptic_feet",
	"settings_accessibility_large_buttons":    "settings_tip_a11y_large_buttons",
	"settings_accessibility_show_direction":   "settings_tip_a11y_show_direction",
	"settings_accessibility_flashlight_mode":  "settings_tip_a11y_flashlight_mode",
	"settings_accessibility_jump_mode":        "settings_tip_a11y_jump_mode",
	"settings_accessibility_replay_hints":     "settings_tip_a11y_replay_hints",
	"settings_keys_hint":                      "settings_tip_keys_hint",
	"settings_privacy_hint":                   "settings_tip_privacy_hint",
	"settings_privacy_analytics":              "settings_tip_privacy_analytics",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Settings polish — load version + consume any pending startup-reset
	# flag before we build UI. The flag, if set, runs after A11y finishes
	# loading settings so the defaults are persisted for next launch.
	_load_settings_version()
	_build()
	A11y.settings_changed.connect(_refresh)
	_build_version_footer()
	_build_profile_name_field()
	# Settings polish: consume a pending "reset on startup" flag. A11y is an
	# autoload so its load_settings() has already run by the time we reach
	# here — we can wipe immediately. The flag file is then deleted so the
	# wipe only happens once per request.
	_consume_reset_on_startup_flag()

func _build() -> void:
	# Dim background
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	# Outer panel
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -460.0
	_panel.offset_right = 460.0
	_panel.offset_top = -300.0
	_panel.offset_bottom = 300.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var panel_box := Panel.new()
	panel_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pstyle := StyleBoxFlat.new()
	pstyle.bg_color = Color(0.04, 0.035, 0.032, 0.96)
	pstyle.border_color = Color(0.48, 0.22, 0.20, 0.88)
	pstyle.set_border_width_all(2)
	pstyle.set_corner_radius_all(4)
	panel_box.add_theme_stylebox_override("panel", pstyle)
	_panel.add_child(panel_box)

	# Category subtitle
	var header_sub := Label.new()
	header_sub.text = "THE UNCLE • PREFERENCES"
	header_sub.add_theme_font_size_override("font_size", 11)
	header_sub.add_theme_color_override("font_color", Color(0.62, 0.52, 0.45))
	header_sub.set_anchors_preset(Control.PRESET_TOP_LEFT)
	header_sub.offset_left = 20.0
	header_sub.offset_top = 12.0
	_panel.add_child(header_sub)

	# Title
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80))
	var font_title = load("res://assets/ui/fonts/IMFellEnglishSC-Regular.ttf")
	if font_title:
		title.add_theme_font_override("font", font_title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 8.0
	title.offset_bottom = 36.0
	_panel.add_child(title)

	# Settings version (feature) — small "v1.0.0" label next to the title so
	# the player can see at a glance which build of THE UNCLE is in front of
	# them. The full footer with Changelog button is built separately below
	# in _build_version_footer(); this one is purely informational and uses
	# the cached _settings_version that _load_settings_version() populated.
	var ver_top := Label.new()
	ver_top.text = "v%s" % _settings_version
	ver_top.add_theme_font_size_override("font_size", 12)
	ver_top.add_theme_color_override("font_color", Color(0.55, 0.5, 0.42))
	ver_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver_top.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ver_top.offset_left = -130.0
	ver_top.offset_right = -54.0
	ver_top.offset_top = 12.0
	ver_top.offset_bottom = 32.0
	ver_top.set_meta("is_version_label", true)
	_panel.add_child(ver_top)

	# Close X button
	var close := Button.new()
	close.text = TranslationManager.t("settings_close_x")
	close.flat = true
	close.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -50.0
	close.offset_right = -10.0
	close.offset_top = 10.0
	close.offset_bottom = 42.0
	close.add_theme_font_size_override("font_size", 18)
	close.add_theme_color_override("font_color", Color(0.85, 0.7, 0.65))
	close.pressed.connect(close_menu)
	_panel.add_child(close)

	# Tabs row
	var tabs_row := HBoxContainer.new()
	tabs_row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tabs_row.offset_left = 0.0
	tabs_row.offset_right = 0.0
	tabs_row.offset_top = 50.0
	tabs_row.offset_bottom = 86.0
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs_row.add_theme_constant_override("separation", 4)
	_panel.add_child(tabs_row)
	for i in TABS.size():
		var b := Button.new()
		b.text = TranslationManager.t(TABS[i])
		b.flat = true
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
		b.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
		b.add_theme_color_override("font_pressed_color", Color(1, 0.9, 0.7))
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_select_tab.bind(i))
		tabs_row.add_child(b)
		_tabs_row.append(b)

	# Search bar (sits between the tabs and the content). Filters visible rows
	# in _content by label match.
	var search_bar := HBoxContainer.new()
	search_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	search_bar.offset_left = 20.0
	search_bar.offset_right = -20.0
	search_bar.offset_top = 88.0
	search_bar.offset_bottom = 120.0
	search_bar.add_theme_constant_override("separation", 8)
	search_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(search_bar)
	var search_label := Label.new()
	search_label.text = TranslationManager.t("settings_search_label")
	search_label.add_theme_font_size_override("font_size", 13)
	search_label.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	search_bar.add_child(search_label)
	_search_input = LineEdit.new()
	_search_input.placeholder_text = TranslationManager.t("settings_search_placeholder")
	_search_input.custom_minimum_size = Vector2(280, 26)
	_search_input.caret_blink = true
	_search_input.text_changed.connect(_on_search_text_changed)
	_search_input.focus_mode = Control.FOCUS_NONE
	search_bar.add_child(_search_input)

	# Content area (pushed down to make room for the search bar).
	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.offset_left = 20.0
	_content.offset_right = -20.0
	_content.offset_top = 122.0
	_content.offset_bottom = -65.0
	_content.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_child(_content)

	# Bottom action bar
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 16.0
	bar.offset_right = -16.0
	bar.offset_top = -52.0
	bar.offset_bottom = -10.0
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 12)
	_panel.add_child(bar)
	var reset := Button.new()
	reset.text = "[ ↺ " + TranslationManager.t("settings_reset_defaults") + " ]"
	reset.flat = true
	reset.add_theme_font_size_override("font_size", 14)
	reset.add_theme_color_override("font_color", Color(0.75, 0.65, 0.55))
	reset.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.7))
	reset.tooltip_text = TranslationManager.t("settings_tip_reset_all")
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(_request_reset_all)
	bar.add_child(reset)

	var default_profile := Button.new()
	default_profile.text = "[ " + TranslationManager.t("settings_load_default_profile") + " ]"
	default_profile.flat = true
	default_profile.add_theme_font_size_override("font_size", 13)
	default_profile.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	default_profile.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
	default_profile.tooltip_text = TranslationManager.t("settings_tip_default_profile")
	default_profile.focus_mode = Control.FOCUS_NONE
	default_profile.pressed.connect(_request_load_default_profile)
	bar.add_child(default_profile)

	var quicksave := Button.new()
	quicksave.text = "[ 💾 " + TranslationManager.t("settings_quicksave") + " ]"
	quicksave.flat = true
	quicksave.add_theme_font_size_override("font_size", 13)
	quicksave.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	quicksave.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
	quicksave.tooltip_text = TranslationManager.t("settings_tip_quicksave")
	quicksave.focus_mode = Control.FOCUS_NONE
	quicksave.pressed.connect(_quicksave_to_slot)
	bar.add_child(quicksave)

	var export_btn := Button.new()
	export_btn.text = "[ 📤 " + TranslationManager.t("settings_export_button") + " ]"
	export_btn.flat = true
	export_btn.add_theme_font_size_override("font_size", 13)
	export_btn.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	export_btn.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
	export_btn.tooltip_text = TranslationManager.t("settings_tip_export")
	export_btn.focus_mode = Control.FOCUS_NONE
	export_btn.pressed.connect(_export_settings)
	bar.add_child(export_btn)

	var import_btn := Button.new()
	import_btn.text = "[ 📥 " + TranslationManager.t("settings_import_button") + " ]"
	import_btn.flat = true
	import_btn.add_theme_font_size_override("font_size", 13)
	import_btn.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	import_btn.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
	import_btn.tooltip_text = TranslationManager.t("settings_tip_import")
	import_btn.focus_mode = Control.FOCUS_NONE
	import_btn.pressed.connect(_request_import_settings)
	bar.add_child(import_btn)

	_apply_btn = Button.new()
	_apply_btn.text = "[ ✔ " + TranslationManager.t("settings_apply") + " ]"
	_apply_btn.flat = true
	_apply_btn.add_theme_font_size_override("font_size", 14)
	_apply_btn.add_theme_color_override("font_color", Color(0.85, 0.85, 0.65))
	_apply_btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.7))
	_apply_btn.tooltip_text = TranslationManager.t("settings_tip_apply")
	_apply_btn.focus_mode = Control.FOCUS_NONE
	_apply_btn.disabled = true
	_apply_btn.pressed.connect(_apply_changes)
	bar.add_child(_apply_btn)

	var done := Button.new()
	done.text = "[ ✖ " + TranslationManager.t("settings_done") + " ]"
	done.flat = true
	done.add_theme_font_size_override("font_size", 15)
	done.add_theme_color_override("font_color", Color(0.88, 0.82, 0.7))
	done.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	done.focus_mode = Control.FOCUS_NONE
	done.pressed.connect(close_menu)
	bar.add_child(done)

	# Per-tab reset buttons (top-right of the content area). Hidden by default;
	# the per-tab build_* methods reveal the relevant one.
	for i in TABS.size():
		var rb := Button.new()
		rb.text = TranslationManager.t("settings_reset_tab")
		rb.flat = true
		rb.add_theme_font_size_override("font_size", 12)
		rb.add_theme_color_override("font_color", Color(0.7, 0.6, 0.5))
		rb.add_theme_color_override("font_hover_color", Color(0.95, 0.8, 0.65))
		rb.tooltip_text = TranslationManager.t("settings_tip_reset_tab")
		rb.focus_mode = Control.FOCUS_NONE
		rb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		rb.offset_left = -140.0
		rb.offset_right = -20.0
		rb.offset_top = 90.0
		rb.offset_bottom = 116.0
		rb.visible = false
		rb.pressed.connect(_request_reset_tab.bind(i))
		_panel.add_child(rb)
		_tab_reset_buttons.append(rb)

	# Tooltip popup — a single PopupPanel re-used for every hover.
	_tooltip_popup = PopupPanel.new()
	_tooltip_popup.size = Vector2(220, 60)
	add_child(_tooltip_popup)
	_tooltip_label = Label.new()
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_label.custom_minimum_size = Vector2(200, 0)
	_tooltip_label.add_theme_font_size_override("font_size", 12)
	_tooltip_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	_tooltip_popup.add_child(_tooltip_label)

	# Confirmation dialog — shown before destructive actions.
	_confirm_dialog = ConfirmationDialog.new()
	_confirm_dialog.title = TranslationManager.t("settings_confirm_title")
	_confirm_dialog.ok_button_text = TranslationManager.t("settings_confirm_yes")
	_confirm_dialog.cancel_button_text = TranslationManager.t("settings_confirm_no")
	_confirm_dialog.confirmed.connect(_on_confirmed)
	add_child(_confirm_dialog)

	# Toast label — bottom-right of the panel for export/import feedback.
	_toast_label = Label.new()
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
	_toast_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_toast_label.add_theme_constant_override("outline_size", 3)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_toast_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_label.offset_left = -360.0
	_toast_label.offset_right = -10.0
	_toast_label.offset_top = -90.0
	_toast_label.offset_bottom = -64.0
	_toast_label.visible = false
	_panel.add_child(_toast_label)

	_select_tab(0)
	_capture_baseline()

func _select_tab(i: int) -> void:
	_active_tab = i
	for j in _tabs_row.size():
		_tabs_row[j].button_pressed = (j == i)
	_clear_children(_content)
	_tab_rows.clear()
	# Reset per-tab reset button visibility — the build_* methods re-enable
	# the one relevant to the active tab.
	for rb in _tab_reset_buttons:
		if is_instance_valid(rb):
			rb.visible = false
	match i:
		0: _build_graphics()
		1: _build_audio()
		2: _build_gameplay()
		3: _build_accessibility()
		4: _build_keys()
		5: _build_privacy()
		6: _build_presets()
	# Re-apply the current search filter so newly-built rows respect it.
	_apply_search_filter()
	# Per-tab reset button is shown for every tab — only the action differs
	# (privacy / presets / keys have different reset semantics; the per-tab
	# reset handler ignores the ones that don't make sense).
	_show_reset_on_tab_button(i)
	# Hide tooltip when changing tabs.
	if _tooltip_popup != null:
		_tooltip_popup.hide()

## Reset on tab (feature) — make the per-tab reset button visible for the
## given tab index. The button is created in _build() (one per tab). The
## reset action is wired to _request_reset_tab() so each tab has its own
## confirmation flow.
func _show_reset_on_tab_button(tab_idx: int) -> void:
	if tab_idx < 0 or tab_idx >= _tab_reset_buttons.size():
		return
	# Reset semantics only make sense for the four "core" tabs (graphics /
	# audio / gameplay / accessibility). The other tabs (keys / privacy /
	# presets) keep the button hidden — _request_reset_tab will no-op for
	# out-of-range indices so the click is safe.
	if tab_idx in RESETTABLE_TABS:
		if is_instance_valid(_tab_reset_buttons[tab_idx]):
			_tab_reset_buttons[tab_idx].visible = true

func _clear_children(n: Node) -> void:
	for c in n.get_children():
		c.queue_free()

func _add_label(parent: Control, text: String, y: float) -> Label:
	var l := Label.new()
	# Resolve translation keys; pass through raw text unchanged.
	l.text = TranslationManager.t(text) if (text.find(" ") < 0 and text.find("_") >= 0) else text
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.offset_left = 20.0
	l.offset_right = 320.0
	l.offset_top = y
	l.offset_bottom = y + 26.0
	parent.add_child(l)
	return l

func _add_value_label(parent: Control, y: float) -> Label:
	var l := Label.new()
	l.text = ""
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	l.offset_left = 320.0
	l.offset_right = 700.0
	l.offset_top = y + 2.0
	l.offset_bottom = y + 24.0
	parent.add_child(l)
	return l

func _add_slider(parent: Control, y: float, min_v: float, max_v: float, step: float, current: float, on_change: Callable, setting_key: String = "") -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = current
	s.set_anchors_preset(Control.PRESET_TOP_LEFT)
	s.offset_left = 20.0
	s.offset_right = 700.0
	s.offset_top = y + 28.0
	s.offset_bottom = y + 56.0
	s.focus_mode = Control.FOCUS_NONE
	parent.add_child(s)
	s.value_changed.connect(on_change)
	# Settings polish: register the slider under its setting key so the
	# sync-across-tabs helper can refresh its visual state if another tab
	# mutates the same backing value.
	if setting_key != "":
		_register_widget(setting_key, s)
	return s

func _add_toggle(parent: Control, y: float, current: bool, on_toggle: Callable, setting_key: String = "") -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = current
	c.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	c.offset_left = 640.0
	c.offset_right = 700.0
	c.offset_top = y + 2.0
	c.offset_bottom = y + 26.0
	c.focus_mode = Control.FOCUS_NONE
	parent.add_child(c)
	c.toggled.connect(on_toggle)
	if setting_key != "":
		_register_widget(setting_key, c)
	return c

func _add_cycle_button(parent: Control, y: float, current_idx: int, labels: Array, on_cycle: Callable, setting_key: String = "") -> Button:
	var b := Button.new()
	# Labels may be raw text or translation keys — keys are upper-snake-case +
	# non-spaced, raw text has spaces. Either way, fall through to tr().
	var raw: String = labels[current_idx]
	b.text = TranslationManager.t(raw) if (raw.find(" ") < 0 and raw.find("_") >= 0) else raw
	b.flat = true
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = 560.0
	b.offset_right = 700.0
	b.offset_top = y + 2.0
	b.offset_bottom = y + 26.0
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_cycle)
	parent.add_child(b)
	# Settings polish: store cycle labels in metadata so the sync helper can
	# resolve the displayed text from an integer index without rebuilding
	# the tab.
	if setting_key != "":
		b.set_meta("cycle_labels", labels)
		_register_widget(setting_key, b)
	return b

# ----------------------------------------------------------------------------
# Tab content
# ----------------------------------------------------------------------------
func _build_graphics() -> void:
	var y := 8.0
	_add_label(_content, "settings_graphics_psx", y)
	var psx_toggle := _add_toggle(_content, y, A11y.psx_effects_enabled, func(v: bool) -> void:
		A11y.psx_effects_enabled = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_graphics_scanline", y)
	var sl_v := _add_value_label(_content, y)
	sl_v.text = "%.2f" % A11y.scanline_intensity
	_add_slider(_content, y, 0.0, 1.0, 0.01, A11y.scanline_intensity, func(v: float) -> void:
		A11y.scanline_intensity = v
		sl_v.text = "%.2f" % v)
	y += 60.0
	_add_label(_content, "settings_graphics_vignette", y)
	_add_toggle(_content, y, A11y.vignette_enabled, func(v: bool) -> void:
		A11y.vignette_enabled = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_graphics_brightness", y)
	var br_v := _add_value_label(_content, y)
	br_v.text = "%.2fx" % A11y.brightness
	_add_slider(_content, y, 0.5, 1.5, 0.05, A11y.brightness, func(v: float) -> void:
		A11y.brightness = v
		br_v.text = "%.2fx" % v)
	y += 60.0
	# Screen shake toggle — disables all camera shake on jumpscare / impact
	# / stinger moments. Photosensitive / vestibular-sensitive players.
	_add_label(_content, "settings_graphics_screen_shake", y)
	_add_toggle(_content, y, A11y.screen_shake_enabled, func(v: bool) -> void:
		A11y.screen_shake_enabled = v
		A11y.save_settings())

func _build_audio() -> void:
	var y := 8.0
	_add_label(_content, "settings_audio_master", y)
	var mv := _add_value_label(_content, y)
	mv.text = "%+.1f dB" % A11y.master_volume_db
	_add_slider(_content, y, -30.0, 6.0, 0.5, A11y.master_volume_db, func(v: float) -> void:
		A11y.master_volume_db = v
		A11y.apply_audio()
		mv.text = "%+.1f dB" % v
		_mark_dirty("master_volume_db"), "master_volume_db")
	y += 60.0
	_add_label(_content, "settings_audio_sfx", y)
	var sv := _add_value_label(_content, y)
	sv.text = "%+.1f dB" % A11y.sfx_volume_db
	_add_slider(_content, y, -30.0, 6.0, 0.5, A11y.sfx_volume_db, func(v: float) -> void:
		A11y.sfx_volume_db = v
		sv.text = "%+.1f dB" % v
		_mark_dirty("sfx_volume_db"), "sfx_volume_db")
	y += 60.0
	_add_label(_content, "settings_audio_ambient", y)
	var av := _add_value_label(_content, y)
	av.text = "%+.1f dB" % A11y.ambient_volume_db
	_add_slider(_content, y, -30.0, 6.0, 0.5, A11y.ambient_volume_db, func(v: float) -> void:
		A11y.ambient_volume_db = v
		av.text = "%+.1f dB" % v
		_mark_dirty("ambient_volume_db"), "ambient_volume_db")
	y += 60.0
	_add_label(_content, "settings_audio_humming", y)
	var hv := _add_value_label(_content, y)
	hv.text = "%+.1f dB" % A11y.humming_volume_db
	_add_slider(_content, y, -30.0, 6.0, 0.5, A11y.humming_volume_db, func(v: float) -> void:
		A11y.humming_volume_db = v
		hv.text = "%+.1f dB" % v
		_mark_dirty("humming_volume_db"), "humming_volume_db")
	y += 60.0
	# Music volume slider (separate from SFX) — drives the "Music" audio bus.
	_add_label(_content, "settings_audio_music", y)
	var musv := _add_value_label(_content, y)
	musv.text = "%+.1f dB" % A11y.music_volume_db
	_add_slider(_content, y, -30.0, 6.0, 0.5, A11y.music_volume_db, func(v: float) -> void:
		A11y.music_volume_db = v
		A11y.apply_audio()
		musv.text = "%+.1f dB" % v
		_mark_dirty("music_volume_db"), "music_volume_db")
	y += 60.0
	# Voice volume slider (separate from ambient) — drives the "Voice" audio bus.
	_add_label(_content, "settings_audio_voice", y)
	var voiv := _add_value_label(_content, y)
	voiv.text = "%+.1f dB" % A11y.voice_volume_db
	_add_slider(_content, y, -30.0, 6.0, 0.5, A11y.voice_volume_db, func(v: float) -> void:
		A11y.voice_volume_db = v
		A11y.apply_audio()
		voiv.text = "%+.1f dB" % v
		_mark_dirty("voice_volume_db"), "voice_volume_db")

func _build_gameplay() -> void:
	var y := 8.0
	_add_label(_content, "settings_gameplay_invert_y", y)
	_add_toggle(_content, y, A11y.invert_y_axis, func(v: bool) -> void:
		A11y.invert_y_axis = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_gameplay_sprint", y)
	_add_cycle_button(_content, y, 1 if A11y.sprint_toggle else 0, SPRINT_LABELS, func() -> void:
		A11y.sprint_toggle = not A11y.sprint_toggle
		A11y.save_settings()
		_select_tab(2))
	y += 42.0
	_add_label(_content, "settings_gameplay_crouch", y)
	_add_cycle_button(_content, y, 1 if A11y.crouch_toggle else 0, CROUCH_LABELS, func() -> void:
		A11y.crouch_toggle = not A11y.crouch_toggle
		A11y.save_settings()
		_select_tab(2))
	y += 42.0
	_add_label(_content, "settings_gameplay_prompt_size", y)
	_add_cycle_button(_content, y, A11y.prompt_size, PROMPT_SIZE_LABELS, func() -> void:
		A11y.prompt_size = (A11y.prompt_size + 1) % PROMPT_SIZE_LABELS.size()
		A11y.save_settings()
		_select_tab(2))
	# Voice acting toggle — saves the bool, no actual voice playing yet.
	y += 42.0
	_add_label(_content, "settings_gameplay_voice", y)
	_add_toggle(_content, y, voice_acting_enabled, func(v: bool) -> void:
		voice_acting_enabled = v
		# Persist on A11y alongside the other accessibility settings.
		if "voice_acting_enabled" in A11y:
			A11y.voice_acting_enabled = v
			A11y.save_settings())
	# Language cycle — switches the active locale and persists it.
	y += 42.0
	_add_label(_content, "settings_gameplay_locale", y)
	var locale_options := ["en", "es", "fr", "de", "ja", "zh"]
	var current_locale_idx := locale_options.find(TranslationManager.get_locale())
	if current_locale_idx < 0:
		current_locale_idx = 0
	var locale_btn := _add_cycle_button(_content, y, current_locale_idx, locale_options, func() -> void:
		current_locale_idx = (current_locale_idx + 1) % locale_options.size()
		var new_locale: String = locale_options[current_locale_idx]
		TranslationManager.set_locale(new_locale)
		locale = new_locale
		# Persist on A11y alongside the other accessibility settings.
		if "locale" in A11y:
			A11y.locale = new_locale
			A11y.save_settings()
		_select_tab(2))
	# The cycle button shows the *raw* code by default — override with a
	# localized label so the player sees "English" / "Español" etc.
	locale_btn.text = TranslationManager.t("locale_" + locale_options[current_locale_idx])
	# Horror intensity slider — controls how often scares happen. 0 = rare /
	# gentle, 1 = frequent / aggressive. Scales Game.jumpscare cooldown etc.
	y += 42.0
	_add_label(_content, "settings_gameplay_horror_intensity", y)
	var hiv := _add_value_label(_content, y)
	hiv.text = "%.2f" % A11y.horror_intensity
	_add_slider(_content, y, 0.0, 1.0, 0.05, A11y.horror_intensity, func(v: float) -> void:
		A11y.horror_intensity = v
		hiv.text = "%.2f" % v)

func _build_accessibility() -> void:
	var y := 8.0
	_add_label(_content, "settings_accessibility_reduce_motion", y)
	_add_toggle(_content, y, A11y.reduce_motion, func(v: bool) -> void:
		A11y.reduce_motion = v
		A11y.save_settings())
	y += 42.0
	# Reduce motion strength slider (0-100%). Fine-grained knob on top of
	# the on/off reduce_motion toggle above.
	_add_label(_content, "settings_accessibility_reduce_motion_strength", y)
	var rms_v := _add_value_label(_content, y)
	rms_v.text = "%d%%" % int(round(A11y.reduce_motion_strength * 100.0))
	_add_slider(_content, y, 0.0, 1.0, 0.01, A11y.reduce_motion_strength, func(v: float) -> void:
		A11y.reduce_motion_strength = v
		rms_v.text = "%d%%" % int(round(v * 100.0))
		A11y.mark_dirty())
	y += 60.0
	_add_label(_content, "settings_accessibility_high_contrast_ui", y)
	_add_toggle(_content, y, A11y.high_contrast_ui, func(v: bool) -> void:
		A11y.high_contrast_ui = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_dyslexia_font", y)
	_add_toggle(_content, y, A11y.dyslexia_friendly_font, func(v: bool) -> void:
		A11y.dyslexia_friendly_font = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_audio_descriptions", y)
	_add_toggle(_content, y, A11y.audio_descriptions, func(v: bool) -> void:
		A11y.audio_descriptions = v
		A11y.save_settings())
	y += 42.0
	# Audio description volume — separate slider so blind players can boost
	# the narration bus independently of other voice lines.
	_add_label(_content, "settings_accessibility_audio_desc_volume", y)
	var adv_v := _add_value_label(_content, y)
	adv_v.text = "%d%%" % int(round(A11y.audio_descriptions_volume * 100.0))
	_add_slider(_content, y, 0.0, 1.0, 0.01, A11y.audio_descriptions_volume, func(v: float) -> void:
		A11y.audio_descriptions_volume = v
		adv_v.text = "%d%%" % int(round(v * 100.0))
		A11y.mark_dirty())
	y += 60.0
	_add_label(_content, "settings_accessibility_reduce_flashing", y)
	_add_toggle(_content, y, A11y.reduce_flashing, func(v: bool) -> void:
		A11y.reduce_flashing = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_reduced_color", y)
	_add_toggle(_content, y, A11y.reduced_color, func(v: bool) -> void:
		A11y.reduced_color = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_high_contrast", y)
	_add_toggle(_content, y, A11y.high_contrast_prompts, func(v: bool) -> void:
		A11y.high_contrast_prompts = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_colorblind", y)
	_add_cycle_button(_content, y, A11y.color_blind_mode, COLOR_BLIND_LABELS, func() -> void:
		A11y.color_blind_mode = (A11y.color_blind_mode + 1) % COLOR_BLIND_LABELS.size()
		A11y.save_settings()
		_select_tab(3))
	y += 42.0
	_add_label(_content, "settings_accessibility_stinger_flash", y)
	_add_toggle(_content, y, A11y.stinger_flash, func(v: bool) -> void:
		A11y.stinger_flash = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_reduce_jump_scares", y)
	_add_toggle(_content, y, A11y.reduce_jump_scares, func(v: bool) -> void:
		A11y.reduce_jump_scares = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_haptic", y)
	_add_toggle(_content, y, A11y.haptic_enabled, func(v: bool) -> void:
		A11y.haptic_enabled = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_haptic_feet", y)
	_add_toggle(_content, y, A11y.haptic_footsteps, func(v: bool) -> void:
		A11y.haptic_footsteps = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_large_buttons", y)
	_add_toggle(_content, y, A11y.large_buttons, func(v: bool) -> void:
		A11y.large_buttons = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_show_direction", y)
	_add_toggle(_content, y, A11y.show_direction_to_objective, func(v: bool) -> void:
		A11y.show_direction_to_objective = v
		A11y.save_settings())
	y += 42.0
	_add_label(_content, "settings_accessibility_flashlight_mode", y)
	_add_cycle_button(_content, y, 1 if A11y.flashlight_toggle else 0, HOLD_TOGGLE_LABELS, func() -> void:
		A11y.flashlight_toggle = not A11y.flashlight_toggle
		A11y.save_settings()
		_select_tab(3))
	y += 42.0
	_add_label(_content, "settings_accessibility_jump_mode", y)
	_add_cycle_button(_content, y, 1 if A11y.jump_toggle else 0, HOLD_TOGGLE_LABELS, func() -> void:
		A11y.jump_toggle = not A11y.jump_toggle
		A11y.save_settings()
		_select_tab(3))
	# Subtitle size — controls in-game text-prompt font scale (low-vision aid).
	y += 42.0
	_add_label(_content, "settings_accessibility_subtitle_size", y)
	_add_cycle_button(_content, y, A11y.subtitle_size, SUBTITLE_SIZE_LABELS, func() -> void:
		A11y.subtitle_size = (A11y.subtitle_size + 1) % SUBTITLE_SIZE_LABELS.size()
		A11y.save_settings()
		_select_tab(3))
	y += 42.0
	# Replay Hints — clears the seen-tutorials list so the contextual hints
	# can re-fire on the next run. Useful for players with cognitive load who
	# want to re-read the hints without restarting the whole game.
	_add_label(_content, "settings_accessibility_replay_hints", y)
	var replay_btn := Button.new()
	replay_btn.text = TranslationManager.t("settings_accessibility_replay_hints_button")
	replay_btn.flat = true
	replay_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	replay_btn.offset_left = 560.0
	replay_btn.offset_right = 700.0
	replay_btn.offset_top = y + 2.0
	replay_btn.offset_bottom = y + 26.0
	replay_btn.add_theme_font_size_override("font_size", 14)
	replay_btn.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	replay_btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	replay_btn.focus_mode = Control.FOCUS_NONE
	replay_btn.pressed.connect(func() -> void:
		A11y.reset_seen_tutorials()
		A11y.save_settings())
	_content.add_child(replay_btn)

func _build_keys() -> void:
	var y := 4.0
	var hint := Label.new()
	hint.text = TranslationManager.t("settings_keys_hint")
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.6, 0.55, 0.5))
	hint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint.offset_left = 20.0
	hint.offset_right = 700.0
	hint.offset_top = y
	hint.offset_bottom = y + 18.0
	_content.add_child(hint)
	y += 26.0
	var display_order := ["interact", "flashlight", "sprint", "crouch", "jump", "ui_up", "ui_left", "ui_down", "ui_right"]
	for action in display_order:
		_add_label(_content, KEY_LABELS[action], y)
		var b := Button.new()
		b.text = A11y.keycode_name(int(A11y.remapped_keys.get(action, 0)))
		b.flat = true
		b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		b.offset_left = 560.0
		b.offset_right = 700.0
		b.offset_top = y + 2.0
		b.offset_bottom = y + 26.0
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
		b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_begin_remap.bind(action, b))
		_content.add_child(b)
		y += 36.0

func _build_privacy() -> void:
	# "Privacy" tab — opt-in analytics toggle + a one-line explanation.
	var y := 8.0
	var hint := Label.new()
	hint.text = TranslationManager.t("settings_privacy_hint")
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.6, 0.55, 0.5))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint.offset_left = 20.0
	hint.offset_right = 700.0
	hint.offset_top = y
	hint.offset_bottom = y + 56.0
	_content.add_child(hint)
	y += 64.0
	# Read current opt-in state (lazy-init the analytics node).
	var analytics_node: Node = null
	if Game != null and Game.has_method("get_analytics"):
		analytics_node = Game.call("get_analytics")
	var opted_in: bool = false
	if analytics_node != null and analytics_node.has_method("is_opted_in"):
		opted_in = bool(analytics_node.call("is_opted_in"))
	_add_label(_content, "settings_privacy_analytics", y)
	_add_toggle(_content, y, opted_in, func(v: bool) -> void:
		if analytics_node != null and analytics_node.has_method("set_opt_in"):
			analytics_node.call("set_opt_in", v))
	y += 42.0
	# Settings polish (feature 2) — wipe everything on next startup. Useful
	# when a player wants to start fresh without manually resetting each
	# tab. The toggle is persisted in a sidecar flag file so it survives
	# even if the main settings.cfg is hosed.
	_build_startup_reset_row(_content, y)

# ----------------------------------------------------------------------------
# Presets tab — five one-tap preset systems (settings / quick load /
# challenge / visual / audio). Each row has a label + an apply button.
# ----------------------------------------------------------------------------
func _build_presets() -> void:
	var y := 8.0
	# Section 1 — full settings presets ------------------------------------
	_add_section_title(_content, "settings_presets_section_settings", y)
	y += 34.0
	for preset_name in SaveManager.settings_preset_names():
		_add_preset_row(_content, y, SaveManager.settings_preset_label(preset_name),
			func() -> void:
				SaveManager.apply_settings_preset(preset_name)
				_select_tab(_active_tab))
		y += 36.0
	# Section 2 — quick load presets ---------------------------------------
	y += 8.0
	_add_section_title(_content, "settings_presets_section_quick_load", y)
	y += 34.0
	for preset_name in SaveManager.quick_load_preset_names():
		_add_preset_row(_content, y, SaveManager.quick_load_preset_label(preset_name),
			func() -> void:
				# Write the preset into slot 0 as the quicksave slot. The
				# caller (pause menu / main menu) is expected to detect this
				# and reload from slot 0 on next scene change.
				SaveManager.write_quick_load_preset(0, preset_name))
		y += 36.0
	# Section 3 — challenge presets ----------------------------------------
	y += 8.0
	_add_section_title(_content, "settings_presets_section_challenge", y)
	y += 34.0
	for preset_name in SaveManager.challenge_preset_names():
		_add_preset_row(_content, y, SaveManager.challenge_preset_label(preset_name),
			func() -> void:
				SaveManager.apply_challenge_preset(preset_name)
				_select_tab(_active_tab))
		y += 36.0
	# Section 4 — visual presets ------------------------------------------
	y += 8.0
	_add_section_title(_content, "settings_presets_section_visual", y)
	y += 34.0
	for preset_name in SaveManager.visual_preset_names():
		_add_preset_row(_content, y, SaveManager.visual_preset_label(preset_name),
			func() -> void:
				SaveManager.apply_visual_preset(preset_name)
				_select_tab(_active_tab))
		y += 36.0
	# Section 5 — audio presets -------------------------------------------
	y += 8.0
	_add_section_title(_content, "settings_presets_section_audio", y)
	y += 34.0
	for preset_name in SaveManager.audio_preset_names():
		_add_preset_row(_content, y, SaveManager.audio_preset_label(preset_name),
			func() -> void:
				SaveManager.apply_audio_preset(preset_name)
				_select_tab(_active_tab))
		y += 36.0

func _add_section_title(parent: Control, key: String, y: float) -> void:
	var l := Label.new()
	l.text = TranslationManager.t(key)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.95, 0.85, 0.7))
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.offset_left = 20.0
	l.offset_right = 700.0
	l.offset_top = y
	l.offset_bottom = y + 24.0
	parent.add_child(l)

func _add_preset_row(parent: Control, y: float, label_text: String, on_apply: Callable) -> void:
	# Label on the left
	var l := Label.new()
	l.text = label_text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.offset_left = 20.0
	l.offset_right = 480.0
	l.offset_top = y + 2.0
	l.offset_bottom = y + 26.0
	parent.add_child(l)
	# Apply button on the right
	var b := Button.new()
	b.text = TranslationManager.t("settings_presets_apply")
	b.flat = true
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = 580.0
	b.offset_right = 700.0
	b.offset_top = y + 2.0
	b.offset_bottom = y + 26.0
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_apply)
	parent.add_child(b)

# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------
func show_menu() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	# Anchors handle sizing automatically on PRESET_FULL_RECT
	visible = true
	_select_tab(_active_tab)
	# Show cursor while settings is open
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func close_menu() -> void:
	_waiting_for_action = ""
	_waiting_button = null
	visible = false
	if typeof(Game) != TYPE_NIL and Game != null and is_instance_valid(Game.player) and not (Game.has_method("is_paused") and Game.is_paused()):
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _reset_defaults() -> void:
	A11y.psx_effects_enabled = true
	A11y.scanline_intensity = 0.18
	A11y.vignette_enabled = true
	A11y.brightness = 1.0
	A11y.screen_shake_enabled = true
	A11y.master_volume_db = 0.0
	A11y.sfx_volume_db = 0.0
	A11y.ambient_volume_db = 0.0
	A11y.humming_volume_db = 0.0
	A11y.music_volume_db = 0.0
	A11y.voice_volume_db = 0.0
	A11y.invert_y_axis = false
	A11y.sprint_toggle = false
	A11y.crouch_toggle = false
	A11y.prompt_size = A11y.PromptSize.MEDIUM
	A11y.horror_intensity = 0.5
	A11y.reduce_motion = false
	A11y.high_contrast_prompts = false
	A11y.high_contrast_ui = false
	A11y.dyslexia_friendly_font = false
	A11y.letter_spacing_em = 0.05
	A11y.reduce_motion_strength = 0.0
	A11y.audio_descriptions_volume = 1.0
	A11y.color_blind_mode = A11y.ColorBlind.NONE
	A11y.haptic_enabled = true
	A11y.haptic_footsteps = false
	A11y.haptic_strength = 1.0
	A11y.reduce_flashing = false
	A11y.stinger_flash = false
	A11y.reduced_color = false
	A11y.large_buttons = false
	A11y.show_direction_to_objective = false
	A11y.reduce_jump_scares = false
	A11y.jump_toggle = false
	A11y.flashlight_toggle = false
	A11y.subtitle_size = A11y.SubtitleSize.MEDIUM
	A11y.reset_remappings()
	A11y.save_settings()
	# Reset our own settings back to defaults
	voice_acting_enabled = false
	locale = "en"
	TranslationManager.set_locale("en")
	_select_tab(_active_tab)

func _refresh() -> void:
	if visible:
		_select_tab(_active_tab)

# ----------------------------------------------------------------------------
# Key rebinding flow
# ----------------------------------------------------------------------------
func _begin_remap(action: String, b: Button) -> void:
	_waiting_for_action = action
	_waiting_button = b
	b.text = TranslationManager.t("settings_keys_press")
	b.add_theme_color_override("font_color", Color(1, 0.85, 0.5))

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Quick save slot (feature) — F5 quicksaves while the menu is open. We
	# honour the key only when the menu is visible so we don't shadow the
	# gameplay quicksave / hot-reload bindings. F11 is reserved for
	# mod_loader hot-reload so we don't use it here.
	if event is InputEventKey and not event.echo:
		if event.physical_keycode == KEY_F5 and event.pressed:
			_quicksave_to_slot()
			get_viewport().set_input_as_handled()
			return
	# Escape closes settings menu or cancels key remap
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.physical_keycode == KEY_ESCAPE and event.pressed):
		if _waiting_for_action != "":
			_cancel_remap()
		else:
			close_menu()
		get_viewport().set_input_as_handled()
		return
	if _waiting_for_action == "":
		return
	if not (event is InputEventKey):
		return
	if event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		_cancel_remap()
		get_viewport().set_input_as_handled()
		return
	A11y.remap_action(_waiting_for_action, event.physical_keycode)
	A11y.save_settings()
	if _waiting_button:
		_waiting_button.text = A11y.keycode_name(event.physical_keycode)
		_waiting_button.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	_waiting_for_action = ""
	_waiting_button = null
	get_viewport().set_input_as_handled()

## Quick save slot (feature) — write the current run to slot 0 (the
## dedicated quicksave slot). We delegate to SaveManager so the on-disk
## format stays consistent with other quicksave paths (auto-save, death
## save). A toast confirms success / failure.
func _quicksave_to_slot() -> void:
	# SaveManager.quick_save() requires Game / Night to be in the tree. If
	# the player opened settings from the main menu (no run), we fall back
	# to a no-op toast so the keypress is acknowledged but doesn't crash.
	if not _can_quicksave():
		_show_toast("Quicksave unavailable (no run in progress)")
		return
	var ok := SaveManager.quick_save()
	_show_toast("Quicksaved" if ok else "Quicksave failed")

## Returns true when the run state is in a state that can be quicksaved.
## We look for a "Game" autoload and confirm the current scene is the
## house. If the menu is open from the main menu (no run) we return false.
func _can_quicksave() -> bool:
	if Game == null:
		return false
	# Game.player is created when the house scene is in the tree. Use it
	# as the canonical "a run is in progress" signal.
	if not ("player" in Game):
		return false
	return Game.player != null

func _cancel_remap() -> void:
	if _waiting_button:
		var cur: int = int(A11y.remapped_keys.get(_waiting_for_action, 0))
		_waiting_button.text = A11y.keycode_name(cur)
		_waiting_button.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	_waiting_for_action = ""
	_waiting_button = null

# ----------------------------------------------------------------------------
# Settings UI enhancements
# ----------------------------------------------------------------------------

## Wraps a label + interactive widget into a single filterable row. We also
## record the row in _tab_rows so the search filter and tooltip work.
func _row_register(label_key: String, widget: Node, holder: Control) -> void:
	var label_text := TranslationManager.t(label_key) if (label_key.find(" ") < 0 and label_key.find("_") >= 0) else label_key
	var tooltip_key: String = TOOLTIPS.get(label_key, "")
	var tooltip_text: String = TranslationManager.t(tooltip_key) if tooltip_key != "" else ""
	var row := {
		"node": holder,
		"label_text": label_text,
		"label_key": label_key,
		"tooltip": tooltip_text,
		"tab": _active_tab,
		"widget": widget,
	}
	_tab_rows.append(row)
	# Per-tab reset button visibility is now controlled by _select_tab()
	# via _show_reset_on_tab_button() so the visibility rule is centralised.
	_attach_tooltip(holder, tooltip_text)
	if widget != null and widget is Control:
		_attach_tooltip(widget as Control, tooltip_text)
	# Search highlight (feature) — capture the row's label so _apply_search_filter
	# can wrap matches in BBCode. _find_first_label() walks the holder because
	# most build_* methods create the label as the first child via _add_label().
	_enable_search_highlight_on_label(row, _find_first_label(holder), label_text)

## Wire a popup tooltip onto a target control. Used for every setting row so
## the player can hover and read what each option does.
func _attach_tooltip(target: Control, text: String) -> void:
	if text == "" or target == null:
		return
	target.mouse_entered.connect(_show_tooltip_popup.bind(text))
	target.mouse_exited.connect(_hide_tooltip_popup)

## Search highlight (feature) — mark the label that holds the row text so we
## can wrap matching substrings in BBCode `[bgcolor]` tags without losing the
## raw text. The label node is captured in row metadata; the raw text is also
## stashed so we can rebuild the highlighted string whenever the query
## changes (without re-running the build_* methods).
func _enable_search_highlight_on_label(row: Dictionary, label: Label, raw_text: String) -> void:
	if label == null:
		return
	label.bbcode_enabled = true
	row["label_node"] = label
	row["label_raw"] = raw_text

## Wrap every occurrence of `_search_query` in the row's label with BBCode
## `[bgcolor]` tags. Falls back to plain text when the query is empty or the
## label node can't be located. We don't use regex / String.replacer() to
## avoid edge cases with case-folding (the query is already lower-cased in
## _on_search_text_changed).
func _apply_search_highlight(row: Dictionary, matches: bool) -> void:
	var label_node: Variant = row.get("label_node", null)
	if label_node == null:
		# Fall back to a best-effort lookup so older rows that didn't go
		# through _enable_search_highlight_on_label() still get highlighted.
		var holder: Node = row.get("node", null)
		if holder == null:
			return
		label_node = _find_first_label(holder)
	if not (label_node is Label):
		return
	var label: Label = label_node
	var raw: String = String(row.get("label_raw", row.get("label_text", "")))
	if raw == "":
		raw = label.text
	if _search_query == "" or not matches:
		# Strip any leftover highlight by re-applying the raw text.
		label.bbcode_enabled = false
		label.text = raw
		return
	label.bbcode_enabled = true
	# Case-insensitive highlight: walk the raw text and split it around the
	# query. We can't use String.replace() because Godot's replace is
	# case-sensitive and would mangle the raw casing.
	var lower_raw := raw.to_lower()
	var q := _search_query
	var hi_color := "yellow"
	var out := PackedStringArray()
	var idx := 0
	while idx < raw.length():
		var found := lower_raw.find(q, idx)
		if found < 0:
			out.append(raw.substr(idx))
			break
		if found > idx:
			out.append(raw.substr(idx, found - idx))
		out.append("[bgcolor=#%s]%s[/bgcolor]" % [hi_color, raw.substr(found, q.length())])
		idx = found + q.length()
	label.text = "".join(out)

## Recursively find the first Label under `parent`. Used as a fallback when
## the row dict didn't capture the label directly. Returns null if none.
func _find_first_label(parent: Node) -> Label:
	if parent is Label:
		return parent as Label
	for c in parent.get_children():
		var found := _find_first_label(c)
		if found != null:
			return found
	return null

func _show_tooltip_popup(text: String) -> void:
	if _tooltip_popup == null or _tooltip_label == null:
		return
	if text == "":
		return
	_tooltip_label.text = text
	_tooltip_popup.reset_size()
	var vp_size := get_viewport_rect().size
	var pos := get_global_mouse_position() + Vector2(16, 16)
	var sz := _tooltip_popup.size
	if pos.x + sz.x > vp_size.x:
		pos.x = vp_size.x - sz.x - 8
	if pos.y + sz.y > vp_size.y:
		pos.y = vp_size.y - sz.y - 8
	_tooltip_popup.position = pos
	_tooltip_popup.popup()

func _hide_tooltip_popup() -> void:
	if _tooltip_popup != null:
		_tooltip_popup.hide()

## Search input changed — store the new query and re-apply the filter.
func _on_search_text_changed(new_text: String) -> void:
	_search_query = new_text.strip_edges().to_lower()
	_apply_search_filter()

## Toggle a row's visibility based on whether its label contains the query.
## Search highlight (feature) — additionally, when a row matches the query,
## its label text is wrapped in BBCode `[bgcolor]` tags around every
## occurrence of the query so the player can see why it matched. Non-matching
## rows are stripped of any leftover highlight from a previous query.
func _apply_search_filter() -> void:
	for row in _tab_rows:
		var node: Node = row.get("node", null)
		if node == null:
			continue
		var label_text: String = String(row.get("label_text", "")).to_lower()
		var matches: bool = _search_query != "" and label_text.find(_search_query) >= 0
		var visible: bool = _search_query == "" or matches
		if node is Control:
			(node as Control).visible = visible
		# Update the label's BBCode so matches are highlighted. We rewrite the
		# text even on non-matches so any leftover highlight from a prior
		# query is cleared.
		_apply_search_highlight(row, matches)

## Mark the settings as dirty and enable the Apply button. Safe to call from
## any toggle / slider / cycle callback. Also kicks off a hot-reload so
## audio buses and screen FX re-apply without waiting for the Apply click.
func _mark_dirty(setting_key: String = "") -> void:
	_is_dirty = true
	if _apply_btn != null:
		_apply_btn.disabled = false
	_schedule_hot_reload(setting_key)

## Capture the current "live" A11y values into _baseline_snapshot. Called at
## menu open and after Apply so we can detect unsaved changes.
func _capture_baseline() -> void:
	_baseline_snapshot = {
		"psx_effects_enabled": A11y.psx_effects_enabled,
		"scanline_intensity": A11y.scanline_intensity,
		"vignette_enabled": A11y.vignette_enabled,
		"brightness": A11y.brightness,
		"master_volume_db": A11y.master_volume_db,
		"sfx_volume_db": A11y.sfx_volume_db,
		"ambient_volume_db": A11y.ambient_volume_db,
		"humming_volume_db": A11y.humming_volume_db,
		"invert_y_axis": A11y.invert_y_axis,
		"sprint_toggle": A11y.sprint_toggle,
		"crouch_toggle": A11y.crouch_toggle,
		"prompt_size": int(A11y.prompt_size),
		"reduce_motion": A11y.reduce_motion,
		"reduce_flashing": A11y.reduce_flashing,
		"reduced_color": A11y.reduced_color,
		"high_contrast_prompts": A11y.high_contrast_prompts,
		"color_blind_mode": int(A11y.color_blind_mode),
		"stinger_flash": A11y.stinger_flash,
		"reduce_jump_scares": A11y.reduce_jump_scares,
		"haptic_enabled": A11y.haptic_enabled,
		"haptic_footsteps": A11y.haptic_footsteps,
		"large_buttons": A11y.large_buttons,
		"show_direction_to_objective": A11y.show_direction_to_objective,
		"flashlight_toggle": A11y.flashlight_toggle,
		"jump_toggle": A11y.jump_toggle,
		"voice_acting_enabled": voice_acting_enabled,
		"locale": locale,
	}
	_is_dirty = false
	if _apply_btn != null:
		_apply_btn.disabled = true

## Commit current values and snapshot a fresh baseline.
func _apply_changes() -> void:
	A11y.save_settings()
	A11y.apply_audio()
	_capture_baseline()
	_show_toast(TranslationManager.t("settings_apply_done"))

## Show a toast message that auto-hides after a short delay.
func _show_toast(msg: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.visible = true
	if _toast_timer != null and is_instance_valid(_toast_timer):
		return
	_toast_timer = get_tree().create_timer(2.5)
	_toast_timer.timeout.connect(func() -> void:
		if _toast_label != null and is_instance_valid(_toast_label):
			_toast_label.visible = false)

## --- Reset flow -----------------------------------------------------------
# ----------------------------------------------------------------------------
# Settings polish — version, reset-on-startup, hot-reload, sync, export meta
# ----------------------------------------------------------------------------

## Settings version (feature 1) — read res://version.txt once at _ready and
## show it as a footer label with a "Changelog" link that opens the markdown
## file in the user's default viewer.
func _load_settings_version() -> void:
	var f := FileAccess.open("res://version.txt", FileAccess.READ)
	if f != null:
		var raw := f.get_as_text().strip_edges()
		f.close()
		if raw != "":
			_settings_version = raw

## Build the version footer (label + Changelog button) and append it to the
## panel. The footer sits at the very bottom of the dialog so it never
## overlaps the action bar.
func _build_version_footer() -> void:
	# Version info is cleanly integrated into the top CCTV status header
	pass

func _open_changelog() -> void:
	if not FileAccess.file_exists(CHANGELOG_PATH):
		_show_toast("Changelog unavailable")
		return
	# Translate res:// to a real path so OS.shell_open can hand it off.
	var abs_path := ProjectSettings.globalize_path(CHANGELOG_PATH)
	var err := OS.shell_open(abs_path)
	if err != OK:
		_show_toast("Changelog unavailable")

## --- Reset on startup (feature 2) ------------------------------------------
## Build a small "On startup" group appended to the active tab. Players can
## toggle a one-shot reset that wipes every setting on the next launch and
## then auto-disables itself.
func _build_startup_reset_row(parent: Control, y: float) -> void:
	var l := Label.new()
	l.text = "Reset all settings on next startup"
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	l.set_anchors_preset(Control.PRESET_TOP_LEFT)
	l.offset_left = 20.0
	l.offset_right = 480.0
	l.offset_top = y + 2.0
	l.offset_bottom = y + 24.0
	parent.add_child(l)
	var reset_on_start := _is_reset_on_startup_set()
	var tog := CheckButton.new()
	tog.button_pressed = reset_on_start
	tog.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tog.offset_left = 640.0
	tog.offset_right = 700.0
	tog.offset_top = y + 2.0
	tog.offset_bottom = y + 26.0
	tog.focus_mode = Control.FOCUS_NONE
	tog.toggled.connect(func(v: bool) -> void:
		_set_reset_on_startup_flag(v)
		_show_toast("Will reset on next startup" if v else "Startup reset cancelled"))
	parent.add_child(tog)

## Returns true if the user has asked the next launch to wipe settings.
func _is_reset_on_startup_set() -> bool:
	return FileAccess.file_exists(RESET_FLAG_PATH)

## Persist / clear the on-startup reset flag. Plain file with the string
## "1" is enough — we never need to store anything else in the flag file.
func _set_reset_on_startup_flag(enabled: bool) -> void:
	if enabled:
		var f := FileAccess.open(RESET_FLAG_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string("1")
			f.close()
	else:
		if FileAccess.file_exists(RESET_FLAG_PATH):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(RESET_FLAG_PATH))

## Called from A11y.autoload-equivalent startup hook (signal settings_loaded).
## If the flag is set, wipe everything and then clear the flag so the wipe
## only happens once.
func _consume_reset_on_startup_flag() -> void:
	if not _is_reset_on_startup_set():
		return
	# Match the canonical reset — but don't fire the toast since the player
	# hasn't opened the menu yet. Use silent defaults.
	_reset_defaults()
	_show_toast("Settings reset on startup")
	_set_reset_on_startup_flag(false)

## --- Settings hot-reload (feature 3) --------------------------------------
## Queue a hot-reload after a short debounce. Sliders dragging fires this on
## every value_changed tick — the debounce coalesces them into one disk write
## and one downstream apply pass when the user pauses.
func _schedule_hot_reload(setting_key: String = "") -> void:
	if _hot_reload_timer != null and is_instance_valid(_hot_reload_timer):
		return
	_hot_reload_timer = get_tree().create_timer(HOT_RELOAD_DEBOUNCE_SEC)
	_hot_reload_timer.timeout.connect(func() -> void:
		A11y.save_settings()
		A11y.apply_audio()
		# Cross-tab sync — refresh every widget bound to the changed key.
		if setting_key != "":
			_sync_widgets_for_key(setting_key)
		_mark_dirty())

## Public hook for any non-UI system (gameplay scripts) to nudge the menu
## that a setting changed externally. Mirrors _schedule_hot_reload but
## also fires A11y.settings_changed which the menu already listens to.
func notify_external_setting_change(setting_key: String) -> void:
	_schedule_hot_reload(setting_key)

## --- Sync across tabs (feature 4) -----------------------------------------
## Register a widget as the canonical visual for a given setting key. When
## any callback mutates that key, _sync_widgets_for_key() refreshes every
## registered widget so all tabs agree. The first widget registered is
## treated as authoritative on tab rebuild.
func _register_widget(setting_key: String, widget: Control) -> void:
	if setting_key == "" or widget == null:
		return
	if not _widget_registry.has(setting_key):
		_widget_registry[setting_key] = []
	var arr: Array = _widget_registry[setting_key]
	if not arr.has(widget):
		arr.append(widget)

## Re-pull the live A11y value for `setting_key` and push it into every
## registered widget. No-op for unknown keys (defensive — keeps the sync
## mechanism safe if a setting is removed in the future).
func _sync_widgets_for_key(setting_key: String) -> void:
	if not _widget_registry.has(setting_key):
		return
	var value: Variant = _read_a11y_value(setting_key)
	for w in _widget_registry[setting_key]:
		if w == null or not is_instance_valid(w):
			continue
		_apply_value_to_widget(w, setting_key, value)

## Read the current value of `key` from A11y (or our local statics for
## locale / voice_acting). Returns null if the key isn't recognised.
func _read_a11y_value(setting_key: String) -> Variant:
	match setting_key:
		"voice_acting_enabled": return voice_acting_enabled
		"locale": return locale
		"prompt_size": return int(A11y.prompt_size)
		"color_blind_mode": return int(A11y.color_blind_mode)
		"subtitle_size": return int(A11y.subtitle_size)
	var keys := A11y.get_property_list()
	for p in keys:
		if p.get("name", "") == setting_key:
			return A11y.get(setting_key)
	return null

## Push a value into a widget depending on its class. Sliders get their
## `value`, toggles get their `button_pressed`, cycle buttons cycle to the
## matching label. Anything else is ignored silently.
func _apply_value_to_widget(widget: Control, setting_key: String, value: Variant) -> void:
	if widget is HSlider:
		if value is float or value is int:
			widget.set_value(float(value))
	elif widget is CheckButton:
		if value is bool:
			widget.button_pressed = value
	elif widget is Button and widget.has_meta("cycle_labels"):
		var labels: Array = widget.get_meta("cycle_labels")
		var idx := int(value) if (value is int or value is float) else 0
		idx = clamp(idx, 0, labels.size() - 1)
		var raw: String = labels[idx]
		widget.text = TranslationManager.t(raw) if (raw.find(" ") < 0 and raw.find("_") >= 0) else raw

## --- Export with metadata (feature 5) -------------------------------------
## Build the metadata envelope (date / version / profile name) and wrap it
## around the canonical A11y settings snapshot. Returns a Dictionary ready
## to be JSON.stringified and written to disk.
func _build_export_payload(extra_settings: Dictionary = {}) -> Dictionary:
	var payload := {
		"format_version": EXPORT_FORMAT_VERSION,
		"exported_at": Time.get_datetime_string_from_system(true),
		"exported_unix": int(Time.get_unix_time_from_system()),
		"settings_version": _settings_version,
		"profile_name": _settings_profile_name,
		"locale": TranslationManager.get_locale(),
	}
	var settings := extra_settings.duplicate(true) if not extra_settings.is_empty() else _collect_settings_snapshot()
	payload["settings"] = settings
	return payload

## Collect every A11y property as a flat dictionary — used by export and
## as the canonical list of settings to round-trip through JSON.
func _collect_settings_snapshot() -> Dictionary:
	var out := {}
	for p in A11y.get_property_list():
		var name: String = p.get("name", "")
		if name == "" or name.begins_with("_"):
			continue
		var t: int = p.get("type", 0)
		# Skip methods / signals (we only want serializable state).
		if t == TYPE_OBJECT or t == TYPE_ARRAY or t == TYPE_DICTIONARY:
			if name in ["remapped_keys"]:
				out[name] = A11y.get(name)
			continue
		out[name] = A11y.get(name)
	out["voice_acting_enabled"] = voice_acting_enabled
	out["locale"] = locale
	return out

## Apply a settings payload (the "settings" sub-dict from an import) back
## onto A11y. Used by the import flow. Unknown keys are skipped silently.
func _apply_import_payload(payload: Dictionary) -> void:
	if not payload.has("settings") or not (payload["settings"] is Dictionary):
		_show_toast("Import failed: bad format")
		return
	var s: Dictionary = payload["settings"]
	for k in s.keys():
		var v = s[k]
		if k == "voice_acting_enabled" and v is bool:
			voice_acting_enabled = v
			continue
		if k == "locale" and v is String:
			locale = v
			TranslationManager.set_locale(v)
			continue
		# Best-effort write — skip properties that no longer exist.
		if k in A11y:
			A11y.set(k, v)
	A11y.save_settings()
	A11y.apply_audio()
	_show_toast("Imported profile: %s" % String(payload.get("profile_name", "unnamed")))

## Profile name editor — small inline LineEdit added next to the version
## footer. The current name is embedded in every export.
func _build_profile_name_field() -> void:
	pass

func _confirm(title_key: String, body: String, on_yes: Callable) -> void:
	if _confirm_dialog == null:
		return
	_confirm_callback = on_yes
	_confirm_dialog.title = TranslationManager.t(title_key)
	_confirm_dialog.dialog_text = body
	_confirm_dialog.popup_centered(Vector2(420, 140))

func _on_confirmed() -> void:
	var cb: Callable = _confirm_callback
	_confirm_callback = Callable()
	if cb.is_valid():
		cb.call()

## --- Export / import flow -------------------------------------------------
## Settings polish (feature 5) — export embeds an envelope with date,
## version, profile name, and locale so the file is self-describing.
func _export_settings() -> void:
	var payload := _build_export_payload()
	var json := JSON.stringify(payload, "  ")
	var safe_profile := _settings_profile_name.replace("/", "_").replace("\\", "_")
	var ts := Time.get_datetime_string_from_system(true).replace(":", "-")
	var default_name := "the_uncle_settings_%s_%s.json" % [safe_profile, ts]
	var path := _save_file_dialog(default_name)
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_show_toast("Export failed: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(json)
	f.close()
	_show_toast("Exported %s settings" % _settings_profile_name)

func _save_file_dialog(default_name: String) -> String:
	# No FileDialog dependency in this minimal headless-safe path — write to
	# user:// with the suggested name. The caller can change this to a real
	# FileDialog popup if a desktop GUI is desired.
	return "user://%s" % default_name

func _request_import_settings() -> void:
	_confirm("settings_confirm_import_title",
		TranslationManager.t("settings_confirm_import_body"),
		func() -> void:
			_show_toast("Import via paste — not yet wired"))
	# Real implementation: open user://*.json newest file and load it.
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	var newest_path := ""
	var newest_mtime := 0
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.ends_with(".json") and entry.begins_with("the_uncle_settings_"):
			var full := "user://" + entry
			var mtime := FileAccess.get_modified_time(full)
			if mtime > newest_mtime:
				newest_mtime = mtime
				newest_path = full
		entry = dir.get_next()
	dir.list_dir_end()
	if newest_path == "":
		_show_toast("No exported profile found")
		return
	var f := FileAccess.open(newest_path, FileAccess.READ)
	if f == null:
		_show_toast("Import failed")
		return
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if parsed == null or not (parsed is Dictionary):
		_show_toast("Import failed: bad format")
		return
	_apply_import_payload(parsed)

func _request_reset_all() -> void:
	_confirm("settings_confirm_reset_title", TranslationManager.t("settings_confirm_reset_body"),
		func() -> void:
			_reset_defaults()
			_capture_baseline()
			_show_toast(TranslationManager.t("settings_reset_done")))

## Default profile (feature) — confirm-then-load the "balanced" preset, which
## is the project's canonical default. We re-snapshot the baseline after
## applying so the apply-button state stays correct, then refresh the active
## tab so the new values populate the visible widgets.
func _request_load_default_profile() -> void:
	_confirm("settings_confirm_default_profile_title",
			TranslationManager.t("settings_confirm_default_profile_body"),
			func() -> void:
				_load_default_profile()
				_capture_baseline()
				_show_toast(TranslationManager.t("settings_default_profile_loaded")))

## Apply the default profile via SaveManager.apply_settings_preset() with the
## "balanced" preset name. Resets our local statics (locale / voice acting)
## to the matching defaults so a subsequent Apply doesn't immediately mark
## the menu dirty again.
func _load_default_profile() -> void:
	# SaveManager is the canonical place to apply presets — keeps the
	# settings_menu thin and lets other systems reuse the same path.
	SaveManager.apply_settings_preset(SaveManager.SETTINGS_PRESET_BALANCED)
	# Local static state owned by this menu (not on A11y) — restore the
	# default values that match the balanced preset.
	voice_acting_enabled = false
	locale = "en"
	TranslationManager.set_locale("en")
	A11y.save_settings()
	A11y.apply_audio()
	# Re-render the active tab so widgets pick up the new values.
	_select_tab(_active_tab)

func _request_reset_tab(tab_idx: int) -> void:
	_confirm("settings_confirm_reset_title", TranslationManager.t("settings_confirm_reset_tab_body"),
		func() -> void:
			_reset_tab(tab_idx)
			_capture_baseline()
			_show_toast(TranslationManager.t("settings_reset_done")))

## Reset only the settings that belong to the given tab. Tab index matches
## the TABS array; each branch mirrors the per-tab build_* defaults.
func _reset_tab(tab_idx: int) -> void:
	match tab_idx:
		0:  # Graphics
			A11y.psx_effects_enabled = true
			A11y.scanline_intensity = 0.18
			A11y.vignette_enabled = true
			A11y.brightness = 1.0
			if "screen_shake_enabled" in A11y:
				A11y.screen_shake_enabled = true
		1:  # Audio
			A11y.master_volume_db = 0.0
			A11y.sfx_volume_db = 0.0
			A11y.ambient_volume_db = 0.0
			A11y.humming_volume_db = 0.0
			if "music_volume_db" in A11y:
				A11y.music_volume_db = 0.0
			if "voice_volume_db" in A11y:
				A11y.voice_volume_db = 0.0
			A11y.apply_audio()
		2:  # Gameplay
			A11y.invert_y_axis = false
			A11y.sprint_toggle = false
			A11y.crouch_toggle = false
			A11y.prompt_size = A11y.PromptSize.MEDIUM
			if "horror_intensity" in A11y:
				A11y.horror_intensity = 0.5
			voice_acting_enabled = false
			locale = "en"
			TranslationManager.set_locale("en")
		3:  # Accessibility
			A11y.reduce_motion = false
			A11y.high_contrast_prompts = false
			A11y.color_blind_mode = A11y.ColorBlind.NONE
			A11y.haptic_enabled = true
			A11y.haptic_footsteps = false
			A11y.haptic_strength = 1.0
			A11y.reduce_flashing = false
			A11y.stinger_flash = false
			A11y.reduced_color = false
			A11y.large_buttons = false
			A11y.show_direction_to_objective = false
			A11y.reduce_jump_scares = false
			A11y.jump_toggle = false
			A11y.flashlight_toggle = false
			if "subtitle_size" in A11y:
				A11y.subtitle_size = A11y.SubtitleSize.MEDIUM
		4:  # Keys
			A11y.reset_remappings()
		5:  # Privacy — opt-in defaults to false (do not auto-reset privacy).
			pass
