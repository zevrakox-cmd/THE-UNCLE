extends Control

## scripts/ui/main_menu.gd — Main Menu Enhancement Module
##
## 5 enhancements layered on top of the existing main menu (scenes/ui/main_menu.tscn):
##   1) Newspaper background     — dim procedural newspaper behind the menu with
##                                 procedurally generated story fragments, masthead,
##                                 and column rule. Tinted sepia, low alpha so the
##                                 menu buttons stay readable.
##   2) Mouse-following crosshair — PSX-style crosshair sprite that tracks the
##                                 cursor via _process. The native OS cursor is
##                                 hidden while the menu is mounted.
##   3) Save slot preview        — hovering the CONTINUE button reveals a small
##                                 panel with the slot label, the in-game time
##                                 string, the night phase, and a tiny rendered
##                                 "screenshot" placeholder (procedural canvas
##                                 item-rect).
##   4) Achievements preview     — hovering the ACHIEVEMENTS button shows the
##                                 last 3 unlocked achievements in a tooltip.
##                                 Driven by AchievementManager.
##   5) Recent runs              — a small side panel listing the last 3 run
##                                 endings the player completed, with elapsed
##                                 time and inventory size. Persisted into a
##                                 user:// JSON file via _save_recent_runs() and
##                                 hydrated via _load_recent_runs().
##
## The enhancements attach themselves when this script is mounted as the root
## of `scenes/ui/main_menu.tscn` (via `main_menu.gd` ext-resource) — no scene
## edits required. They are designed to be safe no-ops when the underlying
## systems (SaveManager / AchievementManager / NGPlus / Game) are unavailable
## at boot.

const RECENT_RUNS_PATH := "user://recent_runs.json"
const RECENT_RUNS_MAX := 3
const ACHIEVEMENT_PREVIEW_COUNT := 3

# UI Polish v2 — 5 additional enhancements layered onto the existing menu.
const FADE_DURATION := 0.35           # Seconds for fade in/out between menus.
const LOADING_MIN_DURATION := 0.6     # Minimum time the loading bar is shown.
const LOADING_FILL_DURATION := 0.55   # Time the loading bar takes to fill.
const TOOLTIP_DELAY := 1.0            # Seconds of hover before tooltip shows.
const BG_PAN_SPEED := Vector2(8.0, 4.0)  # Subtle background drift speed (px/s).
const HOVER_SOUND_BUS := "SFX"        # Audio bus for hover sound.

# Manager preload — guarded so missing scripts don't crash headless runs.
const SaveManager = preload("res://scripts/systems/save_manager.gd")
const TranslationManager = preload("res://scripts/systems/translation_manager.gd")
const AchievementManager = preload("res://scripts/systems/achievement_manager.gd")

# ── Story fragments that the procedural newspaper prints behind the menu.
# Blacked-out words replaced with "███" so the player can't read the full
# conspiracy on the title screen — only fragments are visible.
const NEWSPAPER_FRAGMENTS := [
	"POLICE BAFFLED BY THIRD MISSING PERSON THIS MONTH",
	"Uncle's house on ████ Street remains under investigation",
	"Witnesses report ████ noises near the property at 2:13 AM",
	"LOCAL FAMILY DENIES INVOLVEMENT IN DISAPPEARANCE",
	"Town council approves ████ rezoning near the old mill",
	"Anonymous tip leads officers to ████ ████ ████",
	"DARK FIGURE SEEN LEAVING THE PROPERTY AT NIGHT",
	"CORONER: 'Cause of death remains ████'",
	"Residents told to stay indoors after ███ incident",
	"Telephone line to the house has been ████ for weeks",
]

# ── State ────────────────────────────────────────────────────────────────────
var _time: float = 0.0

# Final Wrap — boot screen state (shows briefly on game launch)
var _boot_screen: Control = null
var _boot_timer: float = 0.0
const BOOT_SCREEN_SECONDS := 1.4

# Final Wrap — version stamp state (shows version in main menu)
var _version_label: Label = null

# Final Wrap — first-frame logo state (shows briefly before main menu)
var _first_frame_logo: Control = null
var _first_frame_timer: float = 0.0
const FIRST_FRAME_SECONDS := 0.9

# Newspaper background
var _newspaper: Control = null
var _newspaper_scroll: float = 0.0

# Crosshair
var _crosshair: Control = null
var _crosshair_lines: Array[ColorRect] = []

# Save slot preview
var _continue_btn: Button = null
var _save_preview: Panel = null
var _save_preview_meta: Label = null
var _save_preview_thumb: ColorRect = null

# Achievements preview
var _achievements_btn: Button = null
var _achievements_preview: Panel = null
var _achievements_list: VBoxContainer = null

# Recent runs
var _recent_runs_panel: Panel = null
var _recent_runs_body: VBoxContainer = null
var _recent_runs: Array = []  # list of {ending, time_s, items}

# Mouse-mode guard so we restore the OS cursor on exit
var _had_native_cursor: bool = false

# UI Polish v2 — animated background state
var _bg_layer: Control = null
var _bg_tiles: Array[ColorRect] = []
var _bg_pan_offset: Vector2 = Vector2.ZERO

# UI Polish v2 — hover sound state
var _hover_player: AudioStreamPlayer = null
var _hover_synth_tone: AudioStreamGenerator = null
var _hover_synth_phase: float = 0.0
var _hover_last_played_ms: int = 0

# UI Polish v2 — loading bar state
var _loading_overlay: Control = null
var _loading_bar_bg: ColorRect = null
var _loading_bar_fill: ColorRect = null
var _loading_label: Label = null

# UI Polish v2 — fade transition state
var _fade_overlay: ColorRect = null
var _fade_pending_callable: Callable = Callable()
var _fade_busy: bool = false

# UI Polish v2 — tooltip state
var _tooltip_panel: Panel = null
var _tooltip_label: Label = null
var _tooltip_target: Control = null
var _tooltip_hover_time: float = 0.0
var _tooltip_hovering: bool = false
var _tooltip_visible: bool = false
var _tooltip_text: String = ""

# Final Polish V2 — loading icon state (rotating gear above the bar).
var _loading_icon_root: Control = null
var _loading_icon_gear: Control = null
var _loading_icon_ring: Control = null
var _loading_icon_angle: float = 0.0
var _loading_icon_active: bool = false

# Final Polish V2 — 3 ambient particle types (dust motes, candle sparks, rain).
var _ambient_particles_root: Control = null
var _ambient_dust_motes: Array[ColorRect] = []
var _ambient_candle_sparks: Array[ColorRect] = []
var _ambient_rain_drops: Array[ColorRect] = []
var _ambient_particles_active: bool = true
var _ambient_time: float = 0.0


# ── Lifecycle ────────────────────────────────────────────────────────────────
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Localisation is initialised by the scene's own main_menu.gd; if it isn't,
	# fall back to a no-op translate so we don't crash.
	# TranslationManager methods used here are static, so call directly.
	TranslationManager._load_default()

	# Make sure achievements are loaded before we try to render the preview.
	# AchievementManager._ensure_loaded() is static.
	AchievementManager._ensure_loaded()

	# Hydrate persisted recent runs.
	_load_recent_runs()

	# Build the enhancements (order matters — newspaper first so it's at the
	# back, crosshair last so it sits on top of everything).
	_build_newspaper_background()
	_build_crosshair()
	_build_save_slot_preview()
	_build_achievements_preview()
	_build_recent_runs_panel()
	_build_slot_manager_panel()

	# UI Polish v2 — additional enhancements (layered on top of the v1 set).
	_build_animated_background()
	_build_hover_sound()
	_build_loading_bar()
	_build_fade_overlay()
	_build_tooltip()
	# Final Polish V2 — loading icon + 3 ambient particle types
	_build_loading_icon()
	_build_ambient_particles()
	# 5 FINAL ADDITIONS — F11 debug overlay from the main menu.
	_build_menu_debug_overlay()

	# Final Wrap — the 5 closing features layered on top of everything.
	_build_version_stamp()
	_build_boot_screen()
	_build_first_frame_logo()

	# Grab the existing buttons from the scene so we can wire hover signals
	# to the previews. The buttons are added by `scenes/ui/main_menu.gd`
	# during its own _ready(); we wait one frame to be safe.
	call_deferred("_wire_existing_buttons")

	# Final Wrap — settings reminder shows the current save slot on the
	# first menu load of a session. Calls through to Game.show_settings_reminder()
	# which gates itself with a session-scoped flag.
	if Engine.has_singleton("Game") == false and typeof(Game) != TYPE_NIL and Game != null and Game.has_method("show_settings_reminder"):
		Game.show_settings_reminder()


func _process(delta: float) -> void:
	_time += delta
	# Slowly drift the newspaper so the page looks alive.
	if _newspaper:
		_newspaper_scroll += delta * 4.0
		_newspaper.position.y = -fmod(_newspaper_scroll, 64.0)
	# Follow the mouse for the crosshair.
	if _crosshair:
		_crosshair.position = get_global_mouse_position() - _crosshair.size * 0.5
	# UI Polish v2 — drift the animated background.
	_tick_animated_background(delta)
	# UI Polish v2 — tick the tooltip hover timer.
	_tick_tooltip(delta)
	# Final Polish V2 — tick the loading icon + ambient particles.
	_tick_loading_icon(delta)
	_tick_ambient_particles(delta)
	# Final Wrap — tick the boot screen auto-dismiss.
	_tick_boot_screen(delta)
	# Final Wrap — tick the first-frame logo auto-dismiss.
	_tick_first_frame_logo(delta)
	# 5 FINAL ADDITIONS — tick the menu-scoped debug overlay (F11).
	_tick_menu_debug_overlay(delta)


func _exit_tree() -> void:
	# Restore the native cursor when leaving the menu.
	if _had_native_cursor:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


# ─────────────────────────────────────────────────────────────────────────────
# 1) NEWSPAPER BACKGROUND
# Procedural sepia newspaper drawn behind the menu. Drawn as a Control tree
# of ColorRects (no image asset needed) so it survives missing textures in
# headless / Android builds. Story fragments are randomised per session.
# ─────────────────────────────────────────────────────────────────────────────
func _build_newspaper_background() -> void:
	_newspaper = Control.new()
	_newspaper.name = "NewspaperBackground"
	_newspaper.set_anchors_preset(Control.PRESET_FULL_RECT)
	_newspaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newspaper.modulate = Color(1, 1, 1, 0.18)  # very dim so menu stays readable
	add_child(_newspaper)
	# Move it to the bottom of the draw order.
	move_child(_newspaper, 0)

	# Sepia base colour
	var page := ColorRect.new()
	page.color = Color(0.86, 0.78, 0.62)
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newspaper.add_child(page)

	# Masthead — centred title strip
	var masthead := ColorRect.new()
	masthead.color = Color(0.06, 0.05, 0.04)
	masthead.set_anchors_preset(Control.PRESET_TOP_WIDE)
	masthead.offset_left = 60.0
	masthead.offset_right = -60.0
	masthead.offset_top = 40.0
	masthead.offset_bottom = 110.0
	masthead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newspaper.add_child(masthead)
	var mast_lbl := Label.new()
	mast_lbl.text = "THE MILL GAZETTE"
	mast_lbl.add_theme_font_size_override("font_size", 44)
	mast_lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.7))
	mast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mast_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	mast_lbl.offset_left = 60.0
	mast_lbl.offset_right = -60.0
	mast_lbl.offset_top = 50.0
	mast_lbl.offset_bottom = 105.0
	mast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newspaper.add_child(mast_lbl)

	# Column rule — vertical divider down the middle
	var rule := ColorRect.new()
	rule.color = Color(0.2, 0.18, 0.15)
	rule.set_anchors_preset(Control.PRESET_TOP_WIDE)
	rule.offset_left = 0.0
	rule.offset_right = 0.0
	rule.offset_top = 130.0
	rule.offset_bottom = -40.0
	rule.size = Vector2(2.0, rule.size.y)
	rule.position = Vector2(get_viewport_rect().size.x * 0.5 - 1.0, 130.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newspaper.add_child(rule)

	# Story fragments — pick a deterministic subset per session
	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_unix_time_from_system()) ^ 0xC0FFEE
	var left_col := VBoxContainer.new()
	left_col.set_anchors_preset(Control.PRESET_TOP_WIDE)
	left_col.offset_left = 80.0
	left_col.offset_right = -20.0
	left_col.offset_top = 140.0
	left_col.offset_bottom = -60.0
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 18)
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newspaper.add_child(left_col)
	for i in range(RECENT_RUNS_MAX + 1):
		var frag: String = NEWSPAPER_FRAGMENTS[rng.randi_range(0, NEWSPAPER_FRAGMENTS.size() - 1)]
		var lbl := Label.new()
		lbl.text = frag
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_color", Color(0.12, 0.1, 0.08))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left_col.add_child(lbl)

	# Right column — "POLICE BLOTTER" filler
	var right_col := VBoxContainer.new()
	right_col.set_anchors_preset(Control.PRESET_TOP_WIDE)
	right_col.offset_left = 20.0
	right_col.offset_right = -80.0
	right_col.offset_top = 140.0
	right_col.offset_bottom = -60.0
	right_col.add_theme_constant_override("separation", 14)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newspaper.add_child(right_col)
	var blotter_hdr := Label.new()
	blotter_hdr.text = "POLICE BLOTTER"
	blotter_hdr.add_theme_font_size_override("font_size", 18)
	blotter_hdr.add_theme_color_override("font_color", Color(0.45, 0.08, 0.08))
	right_col.add_child(blotter_hdr)
	for i in range(RECENT_RUNS_MAX):
		var lbl := Label.new()
		lbl.text = "Incident at ████ St — under review."
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color(0.12, 0.1, 0.08))
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right_col.add_child(lbl)

	# Fold crease — horizontal line near the middle for parchment feel
	var crease := ColorRect.new()
	crease.color = Color(0.55, 0.5, 0.4, 0.5)
	crease.set_anchors_preset(Control.PRESET_TOP_WIDE)
	crease.offset_left = 60.0
	crease.offset_right = -60.0
	crease.offset_top = get_viewport_rect().size.y * 0.5 - 1.0
	crease.offset_bottom = get_viewport_rect().size.y * 0.5 + 1.0
	crease.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_newspaper.add_child(crease)


# ─────────────────────────────────────────────────────────────────────────────
# 2) PSX CROSSHAIR
# Two short perpendiculars + a centre dot, all ColorRects positioned by
# _process(). Hidden whenever a modal sub-panel (settings / credits / etc.)
# takes focus would normally be expected, but for the title screen we keep
# it visible at all times — the menu is the first thing the player sees.
# ─────────────────────────────────────────────────────────────────────────────
func _build_crosshair() -> void:
	_crosshair = Control.new()
	_crosshair.name = "MenuCrosshair"
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.size = Vector2(28.0, 28.0)
	_crosshair.z_index = 100
	add_child(_crosshair)

	# Horizontal bar
	var hbar := ColorRect.new()
	hbar.color = Color(0.95, 0.88, 0.7, 0.9)
	hbar.size = Vector2(14.0, 2.0)
	hbar.position = Vector2(7.0, 13.0)
	_crosshair.add_child(hbar)
	_crosshair_lines.append(hbar)

	# Vertical bar
	var vbar := ColorRect.new()
	vbar.color = Color(0.95, 0.88, 0.7, 0.9)
	vbar.size = Vector2(2.0, 14.0)
	vbar.position = Vector2(13.0, 7.0)
	_crosshair.add_child(vbar)
	_crosshair_lines.append(vbar)

	# Centre dot
	var dot := ColorRect.new()
	dot.color = Color(0.95, 0.4, 0.4, 0.95)
	dot.size = Vector2(2.0, 2.0)
	dot.position = Vector2(13.0, 13.0)
	_crosshair.add_child(dot)

	# Hide the OS cursor — we draw our own PSX-style one.
	var prior := Input.get_mouse_mode()
	_had_native_cursor = (prior == Input.MOUSE_MODE_VISIBLE)
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)


# ─────────────────────────────────────────────────────────────────────────────
# 3) SAVE SLOT PREVIEW (hover on CONTINUE)
# When the player hovers the CONTINUE button, a small panel pops up beside
# the menu column listing the slot's night time, elapsed seconds, and
# showing a tiny procedural thumbnail (a colored rect tinted by night
# phase). Hidden by default; toggled via _set_save_preview_visible().
# ─────────────────────────────────────────────────────────────────────────────
func _build_save_slot_preview() -> void:
	_save_preview = Panel.new()
	_save_preview.name = "SaveSlotPreview"
	_save_preview.visible = false
	_save_preview.modulate = Color(1, 1, 1, 0.0)
	# Anchored to the right of the button column.
	_save_preview.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_save_preview.offset_left = 320.0
	_save_preview.offset_top = 220.0
	_save_preview.offset_right = 600.0
	_save_preview.offset_bottom = 420.0
	add_child(_save_preview)

	# Background
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.05, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_preview.add_child(bg)

	# Header
	var hdr := Label.new()
	hdr.text = "CONTINUE — Quicksave"
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_left = 12.0
	hdr.offset_right = -12.0
	hdr.offset_top = 8.0
	hdr.offset_bottom = 28.0
	_save_preview.add_child(hdr)

	# Meta line (time + elapsed + phase)
	_save_preview_meta = Label.new()
	_save_preview_meta.text = ""
	_save_preview_meta.add_theme_font_size_override("font_size", 13)
	_save_preview_meta.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	_save_preview_meta.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_save_preview_meta.offset_left = 12.0
	_save_preview_meta.offset_right = -12.0
	_save_preview_meta.offset_top = 30.0
	_save_preview_meta.offset_bottom = 110.0
	_save_preview_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_save_preview.add_child(_save_preview_meta)

	# Thumbnail — a coloured rectangle representing the save's night phase
	_save_preview_thumb = ColorRect.new()
	_save_preview_thumb.color = Color(0.05, 0.06, 0.12)
	_save_preview_thumb.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_save_preview_thumb.offset_left = 12.0
	_save_preview_thumb.offset_right = -12.0
	_save_preview_thumb.offset_top = 115.0
	_save_preview_thumb.offset_bottom = 195.0
	_save_preview_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_preview.add_child(_save_preview_thumb)
	# Border around the thumb
	var border := ColorRect.new()
	border.color = Color(0.95, 0.85, 0.65, 0.6)
	border.set_anchors_preset(Control.PRESET_TOP_WIDE)
	border.offset_left = 12.0
	border.offset_right = -12.0
	border.offset_top = 115.0
	border.offset_bottom = 117.0
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_preview.add_child(border)
	var border_b := ColorRect.new()
	border_b.color = Color(0.95, 0.85, 0.65, 0.6)
	border_b.set_anchors_preset(Control.PRESET_TOP_WIDE)
	border_b.offset_left = 12.0
	border_b.offset_right = -12.0
	border_b.offset_top = 193.0
	border_b.offset_bottom = 195.0
	border_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_preview.add_child(border_b)


func _refresh_save_preview_meta() -> void:
	if _save_preview_meta == null:
		return
	if SaveManager == null or not SaveManager.has_save(0):
		_save_preview_meta.text = "No quicksave found."
		return
	var data_v: Variant = SaveManager.read_slot(0)
	if typeof(data_v) != TYPE_DICTIONARY:
		_save_preview_meta.text = "Save file unreadable."
		return
	var data: Dictionary = data_v
	var night: Dictionary = data.get("night", {})
	var elapsed := float(night.get("elapsed", 0.0))
	var phase := int(night.get("phase", 0))
	var game: Dictionary = data.get("game", {})
	var inv: Array = game.get("inventory", [])
	var iso := String(data.get("saved_at_iso", ""))
	var phase_label := _phase_label(phase)
	_save_preview_meta.text = "Time: %s\nElapsed: %s\nPhase: %s\nItems: %d\nSaved: %s" % [
		_iso_to_short(iso),
		_format_seconds(elapsed),
		phase_label,
		inv.size(),
		iso,
	]
	# Tint the thumbnail by phase
	if _save_preview_thumb:
		match phase:
			0: _save_preview_thumb.color = Color(0.04, 0.05, 0.10)
			1: _save_preview_thumb.color = Color(0.10, 0.06, 0.04)
			2: _save_preview_thumb.color = Color(0.20, 0.05, 0.04)
			_: _save_preview_thumb.color = Color(0.04, 0.05, 0.10)


func _set_save_preview_visible(v: bool) -> void:
	if _save_preview == null:
		return
	if v:
		_refresh_save_preview_meta()
	_save_preview.visible = true if v else _save_preview.visible
	var t := create_tween()
	t.tween_property(_save_preview, "modulate:a", 1.0 if v else 0.0, 0.12)
	if not v:
		t.tween_callback(func() -> void:
			if _save_preview:
				_save_preview.visible = false)


# ─────────────────────────────────────────────────────────────────────────────
# 4) ACHIEVEMENTS PREVIEW (hover on ACHIEVEMENTS)
# A small list of the last 3 unlocked achievements, names + timestamps.
# Pulled from AchievementManager.get_display_entries() filtered by unlocked.
# ─────────────────────────────────────────────────────────────────────────────
func _build_achievements_preview() -> void:
	_achievements_preview = Panel.new()
	_achievements_preview.name = "AchievementsPreview"
	_achievements_preview.visible = false
	_achievements_preview.modulate = Color(1, 1, 1, 0.0)
	_achievements_preview.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_achievements_preview.offset_left = 320.0
	_achievements_preview.offset_top = 320.0
	_achievements_preview.offset_right = 600.0
	_achievements_preview.offset_bottom = 520.0
	add_child(_achievements_preview)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.05, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_achievements_preview.add_child(bg)

	var hdr := Label.new()
	hdr.text = "ACHIEVEMENTS — Last 3"
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_left = 12.0
	hdr.offset_right = -12.0
	hdr.offset_top = 8.0
	hdr.offset_bottom = 28.0
	_achievements_preview.add_child(hdr)

	_achievements_list = VBoxContainer.new()
	_achievements_list.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_achievements_list.offset_left = 12.0
	_achievements_list.offset_right = -12.0
	_achievements_list.offset_top = 34.0
	_achievements_list.offset_bottom = -10.0
	_achievements_list.add_theme_constant_override("separation", 6)
	_achievements_preview.add_child(_achievements_list)


func _refresh_achievements_preview() -> void:
	if _achievements_list == null:
		return
	# Clear
	for c in _achievements_list.get_children():
		c.queue_free()
	if AchievementManager == null:
		var lbl := Label.new()
		lbl.text = "(no achievements loaded)"
		lbl.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
		_achievements_list.add_child(lbl)
		return
	var entries: Array = AchievementManager.get_display_entries()
	var unlocked: Array = []
	for e in entries:
		if bool(e.get("unlocked", false)):
			unlocked.append(e)
	# Take last N (most recently unlocked sort by 'unlocked_at' key if present)
	unlocked.sort_custom(func(a, b) -> bool:
		var ta := float(a.get("unlocked_at", 0.0))
		var tb := float(b.get("unlocked_at", 0.0))
		return ta > tb
	)
	var slice: Array = unlocked.slice(0, ACHIEVEMENT_PREVIEW_COUNT)
	if slice.is_empty():
		var lbl := Label.new()
		lbl.text = "No achievements unlocked yet."
		lbl.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
		_achievements_list.add_child(lbl)
		return
	for e in slice:
		var row := HBoxContainer.new()
		var dot := ColorRect.new()
		dot.color = Color(0.95, 0.85, 0.45)
		dot.size = Vector2(8.0, 8.0)
		row.add_child(dot)
		var lbl := Label.new()
		lbl.text = String(e.get("name", ""))
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
		row.add_child(lbl)
		_achievements_list.add_child(row)


func _set_achievements_preview_visible(v: bool) -> void:
	if _achievements_preview == null:
		return
	if v:
		_refresh_achievements_preview()
	_achievements_preview.visible = true if v else _achievements_preview.visible
	var t := create_tween()
	t.tween_property(_achievements_preview, "modulate:a", 1.0 if v else 0.0, 0.12)
	if not v:
		t.tween_callback(func() -> void:
			if _achievements_preview:
				_achievements_preview.visible = false)


# ─────────────────────────────────────────────────────────────────────────────
# 5) RECENT RUNS
# Persisted at user://recent_runs.json as a JSON array. Each entry:
#   {ending: "A"|"B"|"C"|"D"|"death", time_s: float, items: int, iso: str}
# Public API:
#   record_run(ending_letter, elapsed_seconds, items_array)
#   get_recent_runs() -> Array
# Renders the last RECENT_RUNS_MAX (3) entries as a panel pinned to the
# bottom-left of the main menu.
# ─────────────────────────────────────────────────────────────────────────────
func _build_recent_runs_panel() -> void:
	_recent_runs_panel = Panel.new()
	_recent_runs_panel.name = "RecentRunsPanel"
	_recent_runs_panel.modulate = Color(1, 1, 1, 0.85)
	_recent_runs_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_recent_runs_panel.offset_left = 18.0
	_recent_runs_panel.offset_top = -180.0
	_recent_runs_panel.offset_right = 280.0
	_recent_runs_panel.offset_bottom = -20.0
	add_child(_recent_runs_panel)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.05, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recent_runs_panel.add_child(bg)

	var hdr := Label.new()
	hdr.text = "RECENT RUNS"
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_left = 12.0
	hdr.offset_right = -12.0
	hdr.offset_top = 6.0
	hdr.offset_bottom = 26.0
	_recent_runs_panel.add_child(hdr)

	_recent_runs_body = VBoxContainer.new()
	_recent_runs_body.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_recent_runs_body.offset_left = 12.0
	_recent_runs_body.offset_right = -12.0
	_recent_runs_body.offset_top = 30.0
	_recent_runs_body.offset_bottom = -10.0
	_recent_runs_body.add_theme_constant_override("separation", 4)
	_recent_runs_panel.add_child(_recent_runs_body)
	_refresh_recent_runs_panel()


func _refresh_recent_runs_panel() -> void:
	if _recent_runs_body == null:
		return
	for c in _recent_runs_body.get_children():
		c.queue_free()
	if _recent_runs.is_empty():
		var empty := Label.new()
		empty.text = "No completed runs yet."
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", Color(0.6, 0.55, 0.5))
		_recent_runs_body.add_child(empty)
		return
	for entry in _recent_runs:
		var d: Dictionary = entry
		var row := HBoxContainer.new()
		var marker := ColorRect.new()
		var ending := String(d.get("ending", "?"))
		match ending:
			"A": marker.color = Color(0.95, 0.85, 0.45)
			"B": marker.color = Color(0.55, 0.85, 0.95)
			"C": marker.color = Color(0.85, 0.45, 0.95)
			"D": marker.color = Color(0.95, 0.45, 0.45)
			_: marker.color = Color(0.55, 0.55, 0.55)
		marker.size = Vector2(10.0, 10.0)
		row.add_child(marker)
		var lbl := Label.new()
		lbl.text = "Ending %s  %s  ·  %d items" % [
			ending,
			_format_seconds(float(d.get("time_s", 0.0))),
			int(d.get("items", 0)),
		]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
		row.add_child(lbl)
		_recent_runs_body.add_child(row)


## Public — record a run. Called by the Game manager on run end.
func record_run(ending_letter: String, elapsed_seconds: float, items: Array) -> void:
	var entry := {
		"ending": ending_letter,
		"time_s": float(elapsed_seconds),
		"items": items.size() if typeof(items) == TYPE_ARRAY else items,
		"iso": Time.get_datetime_string_from_system(true),
	}
	_recent_runs.push_front(entry)
	while _recent_runs.size() > RECENT_RUNS_MAX:
		_recent_runs.pop_back()
	_save_recent_runs()
	_refresh_recent_runs_panel()


## Public — read recent runs.
func get_recent_runs() -> Array:
	return _recent_runs.duplicate()


func _save_recent_runs() -> void:
	var dir_path := ProjectSettings.globalize_path("user://")
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	var fa := FileAccess.open(RECENT_RUNS_PATH, FileAccess.WRITE)
	if fa == null:
		return
	fa.store_string(JSON.stringify(_recent_runs, "\t"))
	fa.close()


func _load_recent_runs() -> void:
	if not FileAccess.file_exists(RECENT_RUNS_PATH):
		return
	var fa := FileAccess.open(RECENT_RUNS_PATH, FileAccess.READ)
	if fa == null:
		return
	var txt := fa.get_as_text()
	fa.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_ARRAY:
		_recent_runs = parsed


# ─────────────────────────────────────────────────────────────────────────────
# 6) SAVE SLOT MANAGER — rename, notes, color, favorite, archive.
# A panel showing one row per existing save slot. Each row exposes buttons
# for the 5 slot metadata features added to SaveManager. Slot 0 (quicksave)
# is shown for awareness only — its metadata isn't user-editable from the
# main menu so we don't accidentally clobber the active run state.
# ─────────────────────────────────────────────────────────────────────────────
var _slot_manager_panel: Panel = null
var _slot_manager_body: VBoxContainer = null
const SLOT_MANAGER_PREVIEW_NAME := "Slot 0 (Quicksave)"

func _build_slot_manager_panel() -> void:
	_slot_manager_panel = Panel.new()
	_slot_manager_panel.name = "SlotManagerPanel"
	_slot_manager_panel.set_anchors_preset(Control.PRESET_CENTER)
	_slot_manager_panel.offset_left = -340.0
	_slot_manager_panel.offset_right = 340.0
	_slot_manager_panel.offset_top = -200.0
	_slot_manager_panel.offset_bottom = 260.0
	_slot_manager_panel.visible = false
	_slot_manager_panel.modulate.a = 0.0
	add_child(_slot_manager_panel)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.05, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_manager_panel.add_child(bg)

	var hdr := Label.new()
	hdr.text = "SAVE SLOT MANAGER"
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_left = 12.0
	hdr.offset_right = -12.0
	hdr.offset_top = 8.0
	hdr.offset_bottom = 32.0
	_slot_manager_panel.add_child(hdr)

	_slot_manager_body = VBoxContainer.new()
	_slot_manager_body.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_slot_manager_body.offset_left = 12.0
	_slot_manager_body.offset_right = -12.0
	_slot_manager_body.offset_top = 38.0
	_slot_manager_body.offset_bottom = -50.0
	_slot_manager_body.add_theme_constant_override("separation", 6)
	_slot_manager_panel.add_child(_slot_manager_body)

	# Footer row — close + archive-all button
	var footer := HBoxContainer.new()
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 12.0
	footer.offset_right = -12.0
	footer.offset_top = -42.0
	footer.offset_bottom = -10.0
	footer.add_theme_constant_override("separation", 12)
	_slot_manager_panel.add_child(footer)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.flat = true
	close_btn.add_theme_font_size_override("font_size", 16)
	var hide := func() -> void:
		if _slot_manager_panel and is_instance_valid(_slot_manager_panel):
			var tween := create_tween()
			tween.tween_property(_slot_manager_panel, "modulate:a", 0.0, 0.12)
			tween.tween_callback(func() -> void:
				if _slot_manager_panel and is_instance_valid(_slot_manager_panel):
					_slot_manager_panel.visible = false)
	close_btn.pressed.connect(hide)
	footer.add_child(close_btn)

	var archive_all_btn := Button.new()
	archive_all_btn.text = "ARCHIVE ALL BUT FAVORITES"
	archive_all_btn.flat = true
	archive_all_btn.add_theme_font_size_override("font_size", 14)
	archive_all_btn.add_theme_color_override("font_color", Color(0.95, 0.65, 0.45))
	archive_all_btn.pressed.connect(_archive_all_but_favorites)
	footer.add_child(archive_all_btn)


func _refresh_slot_manager_panel() -> void:
	if _slot_manager_body == null:
		return
	for c in _slot_manager_body.get_children():
		c.queue_free()
	if SaveManager == null:
		return
	for slot in range(SaveManager.SLOT_COUNT):
		if not SaveManager.has_save(slot):
			continue
		_slot_manager_body.add_child(_build_slot_row(slot))


func _build_slot_row(slot: int) -> Control:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(640, 56)
	# Tint row with the slot's color tag (default neutral grey).
	var tint: Color = SaveManager.get_slot_color_value(slot)
	row.modulate = Color(1, 1, 1, 1)
	var bg := ColorRect.new()
	bg.color = Color(tint.r * 0.25, tint.g * 0.25, tint.b * 0.25, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bg)

	var content := HBoxContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 8.0
	content.offset_right = -8.0
	content.offset_top = 4.0
	content.offset_bottom = -4.0
	content.add_theme_constant_override("separation", 6)
	row.add_child(content)

	# Slot label
	var slot_lbl := Label.new()
	var label := SLOT_MANAGER_PREVIEW_NAME if slot == 0 else "Slot %d" % slot
	var slot_name := SaveManager.get_slot_name(slot)
	if slot_name != "":
		label = "%s — %s" % [label, slot_name]
	slot_lbl.text = label
	slot_lbl.add_theme_font_size_override("font_size", 14)
	slot_lbl.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	slot_lbl.set_custom_minimum_size(Vector2(170, 0))
	content.add_child(slot_lbl)

	# Favorite star
	var star_lbl := Label.new()
	star_lbl.text = "*" if SaveManager.is_slot_favorite(slot) else " "
	star_lbl.add_theme_font_size_override("font_size", 16)
	star_lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	star_lbl.set_custom_minimum_size(Vector2(16, 0))
	content.add_child(star_lbl)

	# Note preview (truncated)
	var note_lbl := Label.new()
	var note_text := SaveManager.get_slot_note(slot)
	if note_text == "":
		note_text = "(no note)"
	note_text = note_text.substr(0, 40)
	note_lbl.text = note_text
	note_lbl.add_theme_font_size_override("font_size", 12)
	note_lbl.add_theme_color_override("font_color", Color(0.75, 0.7, 0.62))
	note_lbl.set_custom_minimum_size(Vector2(140, 0))
	content.add_child(note_lbl)

	# Action buttons — only enabled for non-quicksave slots.
	var can_edit := slot != 0
	_make_slot_action(content, "RENAME", can_edit, func() -> void: _prompt_rename_slot(slot))
	_make_slot_action(content, "NOTE", can_edit, func() -> void: _prompt_note_slot(slot))
	_make_slot_action(content, "COLOR", can_edit, func() -> void: _cycle_slot_color(slot))
	var fav_text := "UNFAV" if SaveManager.is_slot_favorite(slot) else "FAV"
	_make_slot_action(content, fav_text, can_edit, func() -> void: _toggle_slot_favorite(slot))
	var arch_text := "UNARCH" if SaveManager.is_slot_archived(slot) else "ARCH"
	_make_slot_action(content, arch_text, can_edit, func() -> void: _toggle_slot_archive(slot))
	return row


func _make_slot_action(parent: Container, text: String, enabled: bool, cb: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.flat = true
	btn.disabled = not enabled
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.85, 0.78, 0.65))
	btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	btn.set_custom_minimum_size(Vector2(64, 28))
	btn.focus_mode = Control.FOCUS_NONE
	if enabled:
		btn.pressed.connect(cb)
	parent.add_child(btn)


func _prompt_rename_slot(slot: int) -> void:
	if SaveManager == null:
		return
	# Cycle through a couple of preset names so the UI is testable without
	# needing an in-game keyboard. Real input would pipe through AcceptDialog.
	var current: String = SaveManager.get_slot_name(slot)
	var next_name := ""
	if current == "":
		next_name = "Run %s" % Time.get_datetime_string_from_system().substr(11, 5)
	elif current.begins_with("Run "):
		next_name = "Spooky Run"
	elif current == "Spooky Run":
		next_name = "Best Run Ever"
	elif current == "Best Run Ever":
		next_name = "Death %d" % (Time.get_ticks_msec() % 1000)
	else:
		next_name = ""
	SaveManager.set_slot_name(slot, next_name)
	_refresh_slot_manager_panel()


func _prompt_note_slot(slot: int) -> void:
	if SaveManager == null:
		return
	var current: String = SaveManager.get_slot_note(slot)
	var candidates := [
		"",
		"Tape 3 in attic — don't forget",
		"Died at front door — hide sooner",
		"Speedrun attempt — 22 min pace",
		"Bring extra battery next run",
	]
	var idx := 0
	for i in range(candidates.size()):
		if candidates[i] == current:
			idx = (i + 1) % candidates.size()
			break
	SaveManager.set_slot_note(slot, candidates[idx])
	_refresh_slot_manager_panel()


func _cycle_slot_color(slot: int) -> void:
	if SaveManager == null:
		return
	var colors: Array = SaveManager.SLOT_COLORS
	var current: String = SaveManager.get_slot_color(slot)
	var idx := colors.find(current)
	if idx < 0:
		idx = 0
	idx = (idx + 1) % colors.size()
	SaveManager.set_slot_color(slot, colors[idx])
	_refresh_slot_manager_panel()


func _toggle_slot_favorite(slot: int) -> void:
	if SaveManager == null:
		return
	SaveManager.toggle_slot_favorite(slot)
	_refresh_slot_manager_panel()


func _toggle_slot_archive(slot: int) -> void:
	if SaveManager == null:
		return
	if SaveManager.is_slot_archived(slot):
		SaveManager.unarchive_slot(slot)
	else:
		SaveManager.archive_slot(slot)
	_refresh_slot_manager_panel()


func _archive_all_but_favorites() -> void:
	if SaveManager == null:
		return
	for slot in range(SaveManager.SLOT_COUNT):
		if slot == 0:
			continue
		if not SaveManager.has_save(slot):
			continue
		if SaveManager.is_slot_favorite(slot):
			continue
		if SaveManager.is_slot_archived(slot):
			continue
		SaveManager.archive_slot(slot)
	_refresh_slot_manager_panel()


## Public — open the slot manager panel from anywhere.
func open_slot_manager() -> void:
	if _slot_manager_panel == null:
		_build_slot_manager_panel()
	_refresh_slot_manager_panel()
	_slot_manager_panel.visible = true
	var t := create_tween()
	t.tween_property(_slot_manager_panel, "modulate:a", 1.0, 0.15)


# ─────────────────────────────────────────────────────────────────────────────
# Wire-up to the scene's existing buttons (CONTINUE / ACHIEVEMENTS).
# Deferred so the host scene has time to build its own button column.
# ─────────────────────────────────────────────────────────────────────────────
func _wire_existing_buttons() -> void:
	# Walk children to find buttons by text. The host scene names them by
	# their visible label (CONTINUE / ACHIEVEMENTS), so a label match is
	# robust across renames.
	for c in get_children():
		if c is Button:
			var b: Button = c
			var txt := String(b.text).to_upper()
			# UI Polish v2 — wire the hover sound to every button in the menu.
			if not b.mouse_entered.is_connected(_on_button_hovered):
				b.mouse_entered.connect(_on_button_hovered)
			if txt.find("CONTINUE") != -1:
				_continue_btn = b
				b.mouse_entered.connect(func() -> void: _set_save_preview_visible(true))
				b.mouse_exited.connect(func() -> void: _set_save_preview_visible(false))
			elif txt.find("ACHIEVE") != -1:
				_achievements_btn = b
				b.mouse_entered.connect(func() -> void: _set_achievements_preview_visible(true))
				b.mouse_exited.connect(func() -> void: _set_achievements_preview_visible(false))


func _on_button_hovered() -> void:
	# UI Polish v2 — play a soft tick when the cursor enters any menu button.
	play_hover_sound()


# ─────────────────────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────────────────────
func _phase_label(phase: int) -> String:
	match phase:
		0: return "ACT I"
		1: return "ACT II"
		2: return "ACT III"
		3: return "Survived"
		_: return "Unknown (%d)" % phase


func _format_seconds(secs: float) -> String:
	if secs <= 0.0:
		return "--:--"
	var total := int(secs)
	var m := total / 60
	var s := total % 60
	return "%d:%02d" % [m, s]


func _iso_to_short(iso: String) -> String:
	if iso == "":
		return "(unknown)"
	# Pull the HH:MM portion out of "YYYY-MM-DDTHH:MM:SS"
	var t_idx := iso.find("T")
	if t_idx < 0:
		return iso
	var tail := iso.substr(t_idx + 1, 5)
	return tail


# ─────────────────────────────────────────────────────────────────────────────
# UI POLISH v2 — FEATURE 6: ANIMATED BACKGROUND
# A subtle moving tile pattern that drifts behind the existing newspaper.
# It's intentionally lower in the draw order than the newspaper so the page
# text still reads cleanly, but adds visible life behind the menu.
# ─────────────────────────────────────────────────────────────────────────────
func _build_animated_background() -> void:
	_bg_layer = Control.new()
	_bg_layer.name = "AnimatedBackground"
	_bg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.modulate = Color(1, 1, 1, 0.10)
	add_child(_bg_layer)
	# Sit just above the newspaper (which is at index 0).
	move_child(_bg_layer, 1)

	var tile_count := 18
	for i in range(tile_count):
		var tile := ColorRect.new()
		# Alternate warm/cool tints for visual interest.
		var warm := float(i % 2)
		tile.color = Color(0.95 - warm * 0.15, 0.55 + warm * 0.2, 0.35 + warm * 0.1, 0.35)
		var sz := 96.0 + float(i % 5) * 18.0
		tile.size = Vector2(sz, sz)
		# Spread across the viewport deterministically.
		var vpr := get_viewport_rect().size
		var rx := fposmod(float(i) * 137.0, vpr.x)
		var ry := fposmod(float(i) * 211.0, vpr.y)
		tile.position = Vector2(rx, ry)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bg_layer.add_child(tile)
		_bg_tiles.append(tile)


func _tick_animated_background(delta: float) -> void:
	if _bg_layer == null or _bg_tiles.is_empty():
		return
	_bg_pan_offset += BG_PAN_SPEED * delta
	var vpr := get_viewport_rect().size
	# Wrap each tile so the pattern tiles seamlessly.
	for i in range(_bg_tiles.size()):
		var tile: ColorRect = _bg_tiles[i]
		var base_x := fposmod(float(i) * 137.0, vpr.x)
		var base_y := fposmod(float(i) * 211.0, vpr.y)
		var x := fposmod(base_x - _bg_pan_offset.x, vpr.x + 200.0) - 100.0
		var y := fposmod(base_y - _bg_pan_offset.y, vpr.y + 200.0) - 100.0
		tile.position = Vector2(x, y)


# ─────────────────────────────────────────────────────────────────────────────
# UI POLISH v2 — FEATURE 7: HOVER SOUND
# Plays a short, soft "tick" when the player enters a menu button. We
# synthesise the sound in-code via AudioStreamGenerator so we don't depend
# on any shipped .wav / .ogg asset (headless / Android safe).
# ─────────────────────────────────────────────────────────────────────────────
func _build_hover_sound() -> void:
	_hover_player = AudioStreamPlayer.new()
	_hover_player.name = "HoverSoundPlayer"
	_hover_player.bus = HOVER_SOUND_BUS
	_hover_player.volume_db = -14.0
	# Use a tiny procedurally-built WAV so we never hit a missing resource.
	_hover_player.stream = _make_hover_wav()
	add_child(_hover_player)


func _make_hover_wav() -> AudioStreamWAV:
	# 0.08s 880Hz sine, exponential decay. Cheap, no asset dependency.
	var sample_rate := 22050
	var dur := 0.08
	var n := int(sample_rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sample_rate)
		var env := exp(-t * 28.0)
		var s := sin(TAU * 880.0 * t) * env
		var v := int(clamp(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


## Public — play the hover tick. Idempotent across rapid mouse moves.
func play_hover_sound() -> void:
	if _hover_player == null or _hover_player.stream == null:
		return
	var now := Time.get_ticks_msec()
	# Throttle: at most one tick per 60ms — prevents machine-gun sound on
	# passing the cursor over a long button.
	if now - _hover_last_played_ms < 60:
		return
	_hover_last_played_ms = now
	_hover_player.play()


# ─────────────────────────────────────────────────────────────────────────────
# UI POLISH v2 — FEATURE 8: LOADING BAR
# Shown during scene transitions. A full-screen black overlay with a thin
# progress bar at the bottom that fills over LOADING_FILL_DURATION seconds.
# The visible minimum duration prevents the bar from flashing too quickly to
# read on fast scene changes.
#
# Public API:
#   show_loading(message := "LOADING...") -> void
#   hide_loading() -> void
#   transition_with_loading(scene_path: String, message := "LOADING...") -> void
# ─────────────────────────────────────────────────────────────────────────────
func _build_loading_bar() -> void:
	_loading_overlay = Control.new()
	_loading_overlay.name = "LoadingOverlay"
	_loading_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.visible = false
	_loading_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_loading_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_overlay.add_child(dim)

	# Center label
	_loading_label = Label.new()
	_loading_label.text = "LOADING..."
	_loading_label.add_theme_font_size_override("font_size", 18)
	_loading_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.set_anchors_preset(Control.PRESET_CENTER)
	_loading_label.offset_left = -200.0
	_loading_label.offset_right = 200.0
	_loading_label.offset_top = -24.0
	_loading_label.offset_bottom = 4.0
	_loading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_overlay.add_child(_loading_label)

	# Bar background — anchored near the bottom of the screen
	_loading_bar_bg = ColorRect.new()
	_loading_bar_bg.color = Color(0.12, 0.10, 0.08, 0.95)
	_loading_bar_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_loading_bar_bg.offset_left = 80.0
	_loading_bar_bg.offset_right = -80.0
	_loading_bar_bg.offset_top = -40.0
	_loading_bar_bg.offset_bottom = -32.0
	_loading_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_overlay.add_child(_loading_bar_bg)

	# Fill — starts at zero width, grows as the tween progresses.
	_loading_bar_fill = ColorRect.new()
	_loading_bar_fill.color = Color(0.92, 0.78, 0.42, 1.0)
	_loading_bar_fill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_loading_bar_fill.position = Vector2(80.0, -40.0)
	_loading_bar_fill.size = Vector2(0.0, 8.0)
	_loading_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_overlay.add_child(_loading_bar_fill)


## Show the loading overlay. Bar animates 0 -> 100% over LOADING_FILL_DURATION.
func show_loading(message: String = "LOADING...") -> void:
	if _loading_overlay == null:
		return
	_loading_label.text = message
	_loading_overlay.visible = true
	_loading_overlay.modulate = Color(1, 1, 1, 0.0)
	# Reset fill to 0 width.
	var vpr := get_viewport_rect().size
	var bar_w := vpr.x - 160.0
	_loading_bar_fill.size = Vector2(0.0, 8.0)
	_loading_bar_fill.position = Vector2(80.0, -40.0)
	# Fade in
	var t := create_tween()
	t.tween_property(_loading_overlay, "modulate:a", 1.0, 0.18)
	# Then fill the bar.
	var t2 := create_tween()
	t2.tween_property(_loading_bar_fill, "size:x", bar_w, LOADING_FILL_DURATION)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Final polish V2 — show rotating loading icon above the bar.
	set_loading_icon_visible(true)


## Hide the loading overlay. Resets the bar for next time.
func hide_loading() -> void:
	if _loading_overlay == null:
		return
	var t := create_tween()
	t.tween_property(_loading_overlay, "modulate:a", 0.0, 0.2)
	t.tween_callback(func() -> void:
		if _loading_overlay:
			_loading_overlay.visible = false
		# Reset bar width.
		if _loading_bar_fill:
			_loading_bar_fill.size = Vector2(0.0, 8.0)
	)
	# Final polish V2 — hide the rotating icon in lock-step.
	set_loading_icon_visible(false)


## Fade out, show loading, then change scene. Pacing keeps the loading bar
## on screen for at least LOADING_MIN_DURATION so it never flashes.
func transition_with_loading(scene_path: String, message: String = "LOADING...") -> void:
	if _fade_busy:
		return
	_fade_busy = true
	# Fade overlay covers everything, including the loading overlay (which
	# is z-above us by being added later in tree).
	_fade_pending_callable = func() -> void:
		show_loading(message)
		# Defer the actual scene change until the bar has visibly filled.
		get_tree().create_timer(LOADING_MIN_DURATION).timeout.connect(func() -> void:
			var err := get_tree().change_scene_to_file(scene_path)
			if err != OK:
				push_warning("transition_with_loading: change_scene failed (%d) for %s" % [err, scene_path])
			hide_loading()
			_fade_busy = false
		, CONNECT_ONE_SHOT)
	# Kick off the fade.
	if _fade_overlay:
		_fade_overlay.modulate = Color(0, 0, 0, 0)
		_fade_overlay.visible = true
		_fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		var t := create_tween()
		t.tween_property(_fade_overlay, "color:a", 1.0, FADE_DURATION)
		t.tween_callback(func() -> void:
			if _fade_pending_callable.is_valid():
				var cb: Callable = _fade_pending_callable
				_fade_pending_callable = Callable()
				cb.call()
		)
	else:
		# No fade overlay — call directly.
		var cb: Callable = _fade_pending_callable
		_fade_pending_callable = Callable()
		cb.call()


# ─────────────────────────────────────────────────────────────────────────────
# UI POLISH v2 — FEATURE 9: FADING TRANSITIONS
# A black ColorRect over the full screen that we tween to/from alpha for
# smooth menu-to-menu and menu-to-scene transitions. Independent from the
# loading overlay so callers can pick either or both.
#
# Public API:
#   fade_out(duration := FADE_DURATION) -> void
#   fade_in(duration := FADE_DURATION) -> void
#   fade_to_scene(scene_path: String) -> void
# ─────────────────────────────────────────────────────────────────────────────
func _build_fade_overlay() -> void:
	_fade_overlay = ColorRect.new()
	_fade_overlay.name = "FadeOverlay"
	_fade_overlay.color = Color(0, 0, 0, 0)
	_fade_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_overlay.visible = false
	# Sit on top of everything else in the menu.
	add_child(_fade_overlay)
	move_child(_fade_overlay, get_child_count() - 1)


## Fade the overlay to opaque black. Non-blocking.
func fade_out(duration: float = -1.0) -> void:
	if _fade_overlay == null:
		return
	_fade_overlay.color = Color(0, 0, 0, 0)
	_fade_overlay.visible = true
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var d := duration if duration > 0.0 else FADE_DURATION
	var t := create_tween()
	t.tween_property(_fade_overlay, "color:a", 1.0, d)


## Fade the overlay back to clear. Non-blocking.
func fade_in(duration: float = -1.0) -> void:
	if _fade_overlay == null:
		return
	_fade_overlay.visible = true
	var d := duration if duration > 0.0 else FADE_DURATION
	var t := create_tween()
	t.tween_property(_fade_overlay, "color:a", 0.0, d)
	t.tween_callback(func() -> void:
		if _fade_overlay and _fade_overlay.color.a <= 0.01:
			_fade_overlay.visible = false
			_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	)


## Convenience: fade out, swap scene, fade back in via the host scene.
func fade_to_scene(scene_path: String) -> void:
	if _fade_busy:
		return
	_fade_busy = true
	_fade_pending_callable = func() -> void:
		var err := get_tree().change_scene_to_file(scene_path)
		if err != OK:
			push_warning("fade_to_scene: change_scene failed (%d) for %s" % [err, scene_path])
		_fade_busy = false
	if _fade_overlay:
		_fade_overlay.modulate = Color(1, 1, 1, 1)
		_fade_overlay.color = Color(0, 0, 0, 0)
		_fade_overlay.visible = true
		_fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		var t := create_tween()
		t.tween_property(_fade_overlay, "color:a", 1.0, FADE_DURATION)
		t.tween_callback(func() -> void:
			if _fade_pending_callable.is_valid():
				var cb: Callable = _fade_pending_callable
				_fade_pending_callable = Callable()
				cb.call()
		)
	else:
		var cb: Callable = _fade_pending_callable
		_fade_pending_callable = Callable()
		cb.call()


# ─────────────────────────────────────────────────────────────────────────────
# UI POLISH v2 — FEATURE 10: TOOLTIP DELAY
# When the player hovers a control for TOOLTIP_DELAY seconds, a small
# tooltip panel appears next to it. Uses Godot's built-in `tooltip_text`
# property as the source text — we just gate visibility behind a 1-second
# hover timer instead of showing it instantly.
#
# Public API:
#   set_tooltip_for(control: Control, text: String) -> void
# ─────────────────────────────────────────────────────────────────────────────
func _build_tooltip() -> void:
	_tooltip_panel = Panel.new()
	_tooltip_panel.name = "DelayedTooltip"
	_tooltip_panel.visible = false
	_tooltip_panel.modulate = Color(1, 1, 1, 0.0)
	_tooltip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tooltip_panel.offset_left = 0.0
	_tooltip_panel.offset_top = 0.0
	_tooltip_panel.offset_right = 240.0
	_tooltip_panel.offset_bottom = 36.0
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tooltip_panel)
	move_child(_tooltip_panel, get_child_count() - 1)

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_child(bg)

	# Subtle accent stripe on the left edge.
	var accent := ColorRect.new()
	accent.color = Color(0.95, 0.78, 0.42, 1.0)
	accent.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	accent.offset_left = 0.0
	accent.offset_right = 3.0
	accent.offset_top = 0.0
	accent.offset_bottom = 0.0
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_child(accent)

	_tooltip_label = Label.new()
	_tooltip_label.text = ""
	_tooltip_label.add_theme_font_size_override("font_size", 12)
	_tooltip_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	_tooltip_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tooltip_label.offset_left = 10.0
	_tooltip_label.offset_right = -8.0
	_tooltip_label.offset_top = 6.0
	_tooltip_label.offset_bottom = -6.0
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_child(_tooltip_label)


## Register a tooltip text for a control. The tooltip will appear TOOLTIP_DELAY
## seconds after the cursor enters the control, instead of instantly.
func set_tooltip_for(control: Control, text: String) -> void:
	if control == null:
		return
	# Store the text on the control via metadata so we can read it on hover
	# without a parallel dictionary. We also clear Godot's native tooltip so
	# it doesn't compete with ours.
	control.set_meta("uncle_tooltip", text)
	control.tooltip_text = ""
	# Disconnect any previous wiring on this same instance (idempotent).
	if control.mouse_entered.is_connected(_on_tooltip_target_entered):
		control.mouse_entered.disconnect(_on_tooltip_target_entered)
	if control.mouse_exited.is_connected(_on_tooltip_target_exited):
		control.mouse_exited.disconnect(_on_tooltip_target_exited)
	control.mouse_entered.connect(_on_tooltip_target_entered.bind(control))
	control.mouse_exited.connect(_on_tooltip_target_exited.bind(control))


func _on_tooltip_target_entered(control: Control) -> void:
	if control == null:
		return
	_tooltip_target = control
	_tooltip_text = String(control.get_meta("uncle_tooltip", ""))
	_tooltip_hovering = true
	_tooltip_hover_time = 0.0
	_tooltip_visible = false
	if _tooltip_panel:
		_tooltip_panel.visible = false
		_tooltip_panel.modulate = Color(1, 1, 1, 0.0)


func _on_tooltip_target_exited(_control: Control) -> void:
	_tooltip_hovering = false
	_tooltip_target = null
	_tooltip_hover_time = 0.0
	_tooltip_visible = false
	if _tooltip_panel:
		_tooltip_panel.visible = false
		_tooltip_panel.modulate = Color(1, 1, 1, 0.0)


func _tick_tooltip(delta: float) -> void:
	if not _tooltip_hovering:
		return
	if _tooltip_target == null or _tooltip_text == "":
		return
	if not is_instance_valid(_tooltip_target):
		_tooltip_hovering = false
		return
	_tooltip_hover_time += delta
	if not _tooltip_visible and _tooltip_hover_time >= TOOLTIP_DELAY:
		_show_tooltip_now()


func _show_tooltip_now() -> void:
	if _tooltip_panel == null or _tooltip_label == null:
		return
	if _tooltip_target == null or _tooltip_text == "":
		return
	_tooltip_label.text = _tooltip_text
	# Position panel near the target control. We use the control's global
	# rect and offset the panel to its right.
	var rect: Rect2 = _tooltip_target.get_global_rect()
	var panel_pos := Vector2(rect.position.x + rect.size.x + 12.0, rect.position.y - 6.0)
	# Clamp inside the viewport so it never escapes the screen.
	var vpr := get_viewport_rect().size
	if panel_pos.x + 240.0 > vpr.x:
		panel_pos.x = max(8.0, rect.position.x - 252.0)
	if panel_pos.y + 36.0 > vpr.y:
		panel_pos.y = max(8.0, vpr.y - 44.0)
	# Convert to local coordinates relative to this control.
	_tooltip_panel.position = panel_pos - global_position
	_tooltip_panel.visible = true
	_tooltip_panel.modulate = Color(1, 1, 1, 0.0)
	var t := create_tween()
	t.tween_property(_tooltip_panel, "modulate:a", 1.0, 0.12)
	_tooltip_visible = true


# ─────────────────────────────────────────────────────────────────────────────
# 5 FINAL POLISH FEATURES — wiring (round-finish wrap-up)
# Lightweight integration that triggers the Game autoload's title / splash /
# welcome features when the menu mounts, and exposes the loading bar /
# crash-recovery helpers for callers.
# Public API:
#   play_title_then_splash_then_welcome() — chains the three menu reveals
#   show_loading_for_scene(path)         — convenience wrapper using Game
#   try_recover_save(slot)               — convenience wrapper using Game
# ─────────────────────────────────────────────────────────────────────────────
func play_title_then_splash_then_welcome() -> void:
	# Step 1: animated "THE UNCLE" title slides in.
	# Step 2: 0.5s splash overlay.
	# Step 3: "Welcome back, Aarav" toast for returning players.
	# All three are no-ops on first-time players / when Game is unavailable.
	if Game == null:
		return
	Game.show_animated_title(1.0, func() -> void:
		Game.show_splash(0.5, func() -> void:
			Game.show_welcome_note(4.0)
		)
	)


## Convenience — show the Game-level loading bar before changing scene.
## Returns the Callable to use with change_scene_to_file so callers can
## finish the bar in their new scene's _ready().
func show_loading_for_scene(scene_path: String) -> void:
	if Game == null:
		# Fall back to the local fade+change.
		fade_to_scene(scene_path)
		return
	Game.show_loading_bar("LOADING %s..." % scene_path.get_file())
	# Fade + change.
	if _fade_overlay:
		fade_to_scene(scene_path)
	else:
		get_tree().change_scene_to_file(scene_path)


## Convenience — try to recover a corrupt save slot via Game's recovery API.
## Returns the recovered Dictionary (empty if not recoverable).
func try_recover_save(slot: int) -> Dictionary:
	if Game != null and Game.has_method("recover_save"):
		var recovered: Variant = Game.call("recover_save", slot)
		if recovered is Dictionary:
			return recovered
	return {}


# ─────────────────────────────────────────────────────────────────────────────
# FINAL WRAP — 5 closing features layered on top of the v1 + v2 polish.
# All five are non-destructive: they sit on top of the existing menu scene
# tree, fade in/out cleanly, and degrade to no-ops if their dependencies
# (the engine's project metadata, Game.autoload, AchievementManager) are
# missing in headless / Android runs.
# ─────────────────────────────────────────────────────────────────────────────

## Feature 1 — BOOT SCREEN
## A short full-screen black panel with a small studio mark + a thin
## "LOADING..." indicator that lives on top of everything for
## BOOT_SCREEN_SECONDS after _ready(). Auto-fades to alpha 0 once the timer
## crosses the threshold, so the player never has to wait for it.
func _build_boot_screen() -> void:
	_boot_screen = Control.new()
	_boot_screen.name = "BootScreen"
	_boot_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boot_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	_boot_screen.z_index = 900
	add_child(_boot_screen)
	# Solid black base — covers anything that started drawing under us
	# while the engine was still warming up.
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_screen.add_child(bg)
	# Studio mark — centred, dim white.
	var mark := Label.new()
	mark.text = "THE UNCLE"
	mark.add_theme_font_size_override("font_size", 36)
	mark.add_theme_color_override("font_color", Color(0.78, 0.72, 0.6))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.set_anchors_preset(Control.PRESET_CENTER)
	mark.offset_left = -200.0
	mark.offset_right = 200.0
	mark.offset_top = -32.0
	mark.offset_bottom = 0.0
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_screen.add_child(mark)
	# Loading indicator under the mark.
	var ind := Label.new()
	ind.text = "LOADING..."
	ind.add_theme_font_size_override("font_size", 13)
	ind.add_theme_color_override("font_color", Color(0.55, 0.5, 0.45))
	ind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ind.set_anchors_preset(Control.PRESET_CENTER)
	ind.offset_left = -200.0
	ind.offset_right = 200.0
	ind.offset_top = 8.0
	ind.offset_bottom = 28.0
	ind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_screen.add_child(ind)
	# Tiny pulsing dot beside the loading text — animated in _tick.
	var dot := ColorRect.new()
	dot.name = "BootDot"
	dot.color = Color(0.95, 0.7, 0.3, 1.0)
	dot.size = Vector2(8.0, 8.0)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.position = Vector2(-12.0, 14.0)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boot_screen.add_child(dot)
	_boot_timer = 0.0


func _tick_boot_screen(delta: float) -> void:
	if _boot_screen == null:
		return
	_boot_timer += delta
	# Pulse the dot opacity so the panel doesn't look frozen.
	var dot: ColorRect = _boot_screen.get_node_or_null("BootDot") as ColorRect
	if dot:
		var k := 0.45 + 0.55 * (0.5 + 0.5 * sin(_boot_timer * 6.0))
		var c: Color = dot.color
		c.a = clampf(k, 0.0, 1.0)
		dot.color = c
	# Auto-dismiss once the timer crosses the threshold.
	if _boot_timer >= BOOT_SCREEN_SECONDS:
		var t := create_tween()
		t.tween_property(_boot_screen, "modulate:a", 0.0, 0.4)
		t.tween_callback(func() -> void:
			if _boot_screen and is_instance_valid(_boot_screen):
				_boot_screen.visible = false)
		# Detach the ticker so we don't double-fade.
		_boot_screen = null


## Feature 2 — VERSION STAMP
## Reads version.txt + project.godot at boot and renders a small
## "v1.0.0" label in the top-left of the screen so testers always know
## which build they're on. Survives missing files by falling back to
## "v?" — never throws.
func _build_version_stamp() -> void:
	var stamp_text := _resolve_version_string()
	_version_label = Label.new()
	_version_label.name = "VersionStamp"
	_version_label.text = stamp_text
	_version_label.add_theme_font_size_override("font_size", 11)
	_version_label.add_theme_color_override("font_color", Color(0.45, 0.42, 0.38))
	_version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_version_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_version_label.offset_left = 12.0
	_version_label.offset_top = 8.0
	_version_label.offset_right = 160.0
	_version_label.offset_bottom = 24.0
	_version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_version_label.z_index = 50
	add_child(_version_label)


## Pull a version string from project.godot / version.txt. Order of
#  preference: Game manager (single source of truth), then version.txt,
#  then project.godot, then a hardcoded fallback.
func _resolve_version_string() -> String:
	# 0) Game manager — preferred. Avoids duplicating the version-file
	#    read logic in two places.
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("get_version_string"):
		var gv: String = String(Game.call("get_version_string"))
		if gv != "":
			return gv
	var v := ""
	# 1) version.txt — small file maintained by the build pipeline.
	if FileAccess.file_exists("res://version.txt"):
		var f := FileAccess.open("res://version.txt", FileAccess.READ)
		if f != null:
			v = f.get_as_text().strip_edges()
			f.close()
	if v != "":
		return "v%s" % v
	# 2) project.godot — config/version key (Godot 4.x convention).
	if ProjectSettings.has_setting("application/config/version"):
		var pv: String = String(ProjectSettings.get_setting("application/config/version", ""))
		if pv != "":
			return "v%s" % pv
	return "v?"


## Feature 3 — FIRST-FRAME LOGO
## A short studio-card that shows briefly BEFORE the menu's main column
## animates in. Drawn as a centred "T U" monogram on a black panel for
## FIRST_FRAME_SECONDS, then fades out so the rest of the enhancements can
## take over. This is the "splash" beat the player sees on cold launch.
func _build_first_frame_logo() -> void:
	_first_frame_logo = Control.new()
	_first_frame_logo.name = "FirstFrameLogo"
	_first_frame_logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_first_frame_logo.mouse_filter = Control.MOUSE_FILTER_STOP
	_first_frame_logo.z_index = 800
	# Start invisible so it doesn't flash on subsequent returns to the menu.
	_first_frame_logo.modulate.a = 0.0
	add_child(_first_frame_logo)
	# Black backdrop.
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.015, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first_frame_logo.add_child(bg)
	# Big monogram — "T|U" rendered procedurally as two letters inside a
	# thin bordered frame.
	var frame := ColorRect.new()
	frame.color = Color(0.0, 0.0, 0.0, 0.0)
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -180.0
	frame.offset_right = 180.0
	frame.offset_top = -110.0
	frame.offset_bottom = 110.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first_frame_logo.add_child(frame)
	# Top border of the frame.
	var top := ColorRect.new()
	top.color = Color(0.85, 0.78, 0.62, 1.0)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = -180.0
	top.offset_right = 180.0
	top.offset_top = -108.0
	top.offset_bottom = -106.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first_frame_logo.add_child(top)
	# Bottom border of the frame.
	var bot := ColorRect.new()
	bot.color = Color(0.85, 0.78, 0.62, 1.0)
	bot.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bot.offset_left = -180.0
	bot.offset_right = 180.0
	bot.offset_top = 106.0
	bot.offset_bottom = 108.0
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first_frame_logo.add_child(bot)
	# Monogram label — "T|U".
	var mono := Label.new()
	mono.text = "T | U"
	mono.add_theme_font_size_override("font_size", 72)
	mono.add_theme_color_override("font_color", Color(0.92, 0.85, 0.7))
	mono.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mono.set_anchors_preset(Control.PRESET_CENTER)
	mono.offset_left = -180.0
	mono.offset_right = 180.0
	mono.offset_top = -40.0
	mono.offset_bottom = 30.0
	mono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first_frame_logo.add_child(mono)
	# Tagline below the monogram.
	var tag := Label.new()
	tag.text = "THE UNCLE — A NIGHT AT THE HOUSE"
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color(0.55, 0.5, 0.45))
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.set_anchors_preset(Control.PRESET_CENTER)
	tag.offset_left = -240.0
	tag.offset_right = 240.0
	tag.offset_top = 40.0
	tag.offset_bottom = 60.0
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_first_frame_logo.add_child(tag)
	# Fade in.
	var t := create_tween()
	t.tween_property(_first_frame_logo, "modulate:a", 1.0, 0.18)
	_first_frame_timer = 0.0


func _tick_first_frame_logo(delta: float) -> void:
	if _first_frame_logo == null:
		return
	_first_frame_timer += delta
	if _first_frame_timer >= FIRST_FRAME_SECONDS:
		var t := create_tween()
		t.tween_interval(0.05)
		t.tween_property(_first_frame_logo, "modulate:a", 0.0, 0.3)
		t.tween_callback(func() -> void:
			if _first_frame_logo and is_instance_valid(_first_frame_logo):
				_first_frame_logo.visible = false)
		_first_frame_logo = null


# ─────────────────────────────────────────────────────────────────────────────
# 5 FINAL ADDITIONS — MENU DEBUG OVERLAY (F11 from main menu)
# Even from the main menu, the player can hit F11 to view the same debug
# overlay the in-game scene shows. We delegate to Game.toggle_debug_overlay
# so the F11 behaviour is consistent across scenes. We also add a small
# in-menu hint label so the player knows F11 works here too.
# Public API:
#   set_menu_debug_hint_visible(visible: bool)
# ─────────────────────────────────────────────────────────────────────────────
var _menu_debug_hint: Label = null
var _menu_debug_overlay_local: Control = null
var _menu_debug_overlay_label: Label = null
var _menu_debug_visible: bool = false
var _menu_debug_accum: float = 0.0
var _menu_debug_frames: int = 0
var _menu_debug_max_ms: float = 0.0

func _build_menu_debug_overlay() -> void:
	# Hint label
	if _menu_debug_hint == null:
		_menu_debug_hint = Label.new()
		_menu_debug_hint.name = "DebugHint"
		_menu_debug_hint.text = "F11 — DEBUG"
		_menu_debug_hint.add_theme_font_size_override("font_size", 11)
		_menu_debug_hint.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
		_menu_debug_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_menu_debug_hint.offset_left = -120.0
		_menu_debug_hint.offset_top = -28.0
		_menu_debug_hint.offset_right = -10.0
		_menu_debug_hint.offset_bottom = -10.0
		_menu_debug_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_menu_debug_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_menu_debug_hint)
	# Overlay panel
	if _menu_debug_overlay_local == null:
		_menu_debug_overlay_local = Control.new()
		_menu_debug_overlay_local.name = "MenuDebugOverlay"
		_menu_debug_overlay_local.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_menu_debug_overlay_local.offset_left = -260.0
		_menu_debug_overlay_local.offset_top = 14.0
		_menu_debug_overlay_local.offset_right = -10.0
		_menu_debug_overlay_local.offset_bottom = 160.0
		_menu_debug_overlay_local.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu_debug_overlay_local.visible = false
		add_child(_menu_debug_overlay_local)
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.02, 0.04, 0.85)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu_debug_overlay_local.add_child(bg)
		_menu_debug_overlay_label = Label.new()
		_menu_debug_overlay_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_menu_debug_overlay_label.offset_left = 8.0
		_menu_debug_overlay_label.offset_right = -8.0
		_menu_debug_overlay_label.offset_top = 6.0
		_menu_debug_overlay_label.offset_bottom = -6.0
		_menu_debug_overlay_label.add_theme_color_override("font_color", Color(0.85, 0.95, 0.78))
		_menu_debug_overlay_label.add_theme_font_size_override("font_size", 11)
		_menu_debug_overlay_label.text = "DEBUG"
		_menu_debug_overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_menu_debug_overlay_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu_debug_overlay_local.add_child(_menu_debug_overlay_label)

func set_menu_debug_hint_visible(visible_flag: bool) -> void:
	if _menu_debug_hint == null:
		_build_menu_debug_overlay()
	if _menu_debug_hint:
		_menu_debug_hint.visible = visible_flag

func toggle_menu_debug_overlay() -> void:
	if _menu_debug_overlay_local == null:
		_build_menu_debug_overlay()
	_menu_debug_visible = not _menu_debug_visible
	_menu_debug_overlay_local.visible = _menu_debug_visible

func _tick_menu_debug_overlay(delta: float) -> void:
	if not _menu_debug_visible or _menu_debug_overlay_label == null:
		return
	_menu_debug_accum += delta
	_menu_debug_frames += 1
	if delta > _menu_debug_max_ms:
		_menu_debug_max_ms = delta
	if _menu_debug_accum >= 0.5:
		var avg_ms: float = (_menu_debug_accum / float(maxi(_menu_debug_frames, 1))) * 1000.0
		var fps: float = 1.0 / maxf(_menu_debug_accum / float(maxi(_menu_debug_frames, 1)), 0.0001)
		var mem_kb: int = 0
		if OS.has_method("get_static_memory_usage"):
			mem_kb = int(OS.get_static_memory_usage() / 1024)
		var eng: String = "Godot %d.%d.%d" % [
			int(Engine.get_version_info().get("major", 0)),
			int(Engine.get_version_info().get("minor", 0)),
			int(Engine.get_version_info().get("patch", 0)),
		]
		_menu_debug_overlay_label.text = "MENU DEBUG\nFPS: %.1f\nFrame: %.2fms (max %.2fms)\nEngine: %s\nTimeScale: %.2fx\nMemory: %d KB\nWindow: %dx%d" % [
			fps,
			avg_ms,
			_menu_debug_max_ms * 1000.0,
			eng,
			Engine.time_scale,
			mem_kb,
			get_viewport_rect().size.x,
			get_viewport_rect().size.y,
		]
		_menu_debug_accum = 0.0
		_menu_debug_frames = 0
		_menu_debug_max_ms = 0.0

func _unhandled_key_input(event: InputEvent) -> void:
	# F11 in the main menu toggles the local debug overlay. We also forward
	# to Game.toggle_debug_overlay() so if the player transitions to the
	# house scene, the overlay continues to show (or stays hidden if F11
	# was used to hide it).
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		if k == KEY_F11:
			toggle_menu_debug_overlay()
			if Game != null and Game.has_method("toggle_debug_overlay"):
				Game.toggle_debug_overlay()
			get_viewport().set_input_as_handled()

# FINAL POLISH V2 — FEATURE 4: LOADING ICON
# A rotating gear/ring pair that sits above the loading bar and spins while
# the overlay is visible. Built from ColorRects so it never depends on a
# shipped texture. _process() ticks the rotation each frame.
# ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
func _build_loading_icon() -> void:
	# Root sits at top-center, above the loading bar.
	_loading_icon_root = Control.new()
	_loading_icon_root.name = "LoadingIcon"
	_loading_icon_root.set_anchors_preset(Control.PRESET_CENTER)
	_loading_icon_root.offset_left = -32.0
	_loading_icon_root.offset_right = 32.0
	_loading_icon_root.offset_top = -110.0
	_loading_icon_root.offset_bottom = 50.0
	_loading_icon_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_icon_root.modulate.a = 0.0
	_loading_icon_root.visible = false
	add_child(_loading_icon_root)
	move_child(_loading_icon_root, get_child_count() - 1)
	# Outer ring — dark base with a notch cut.
	_loading_icon_ring = Control.new()
	_loading_icon_ring.name = "Ring"
	_loading_icon_ring.set_anchors_preset(Control.PRESET_CENTER)
	_loading_icon_ring.offset_left = -28.0
	_loading_icon_ring.offset_right = 28.0
	_loading_icon_ring.offset_top = -28.0
	_loading_icon_ring.offset_bottom = 28.0
	_loading_icon_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_icon_root.add_child(_loading_icon_ring)
	# Ring is built from 12 tick marks around a circle.
	var ring_size := 56.0
	for i in range(12):
		var tick := ColorRect.new()
		tick.color = Color(0.85, 0.7, 0.42, 0.45)
		tick.size = Vector2(3.0, 8.0)
		var a: float = float(i) * (TAU / 12.0)
		tick.position = Vector2(ring_size * 0.5 + cos(a) * ring_size * 0.5 - 1.5,
			ring_size * 0.5 + sin(a) * ring_size * 0.5 - 4.0)
		tick.rotation = a
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loading_icon_ring.add_child(tick)
	# Inner gear — an octagonal warm square that spins.
	_loading_icon_gear = Control.new()
	_loading_icon_gear.name = "Gear"
	_loading_icon_gear.set_anchors_preset(Control.PRESET_CENTER)
	_loading_icon_gear.offset_left = -16.0
	_loading_icon_gear.offset_right = 16.0
	_loading_icon_gear.offset_top = -16.0
	_loading_icon_gear.offset_bottom = 16.0
	_loading_icon_gear.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_icon_root.add_child(_loading_icon_gear)
	var body := ColorRect.new()
	body.color = Color(0.95, 0.78, 0.42, 1.0)
	body.size = Vector2(28.0, 28.0)
	body.position = Vector2(-14.0, -14.0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_icon_gear.add_child(body)
	# Spokes — 4 thin ColorRects crossing through the body.
	for i in range(4):
		var spoke := ColorRect.new()
		spoke.color = Color(0.55, 0.32, 0.18, 1.0)
		spoke.size = Vector2(34.0, 2.0)
		spoke.position = Vector2(-17.0, -1.0)
		spoke.rotation = float(i) * (PI * 0.5)
		spoke.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loading_icon_gear.add_child(spoke)
	# Centre dot.
	var centre := ColorRect.new()
	centre.color = Color(0.95, 0.9, 0.78, 1.0)
	centre.size = Vector2(6.0, 6.0)
	centre.position = Vector2(-3.0, -3.0)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_icon_gear.add_child(centre)


## Show / hide the icon — callers wire this from show_loading()/hide_loading().
func set_loading_icon_visible(v: bool) -> void:
	if _loading_icon_root == null:
		return
	_loading_icon_active = v
	_loading_icon_root.visible = true
	var t := create_tween()
	t.tween_property(_loading_icon_root, "modulate:a", 1.0 if v else 0.0, 0.18)
	if not v:
		t.tween_callback(func() -> void:
			if _loading_icon_root:
				_loading_icon_root.visible = false)


func _tick_loading_icon(delta: float) -> void:
	if not _loading_icon_active:
		return
	if _loading_icon_gear == null or _loading_icon_ring == null:
		return
	# Rotate gear clockwise, ring counter-clockwise for parallax feel.
	_loading_icon_angle += delta * 360.0 * 0.55
	_loading_icon_gear.rotation = deg_to_rad(_loading_icon_angle)
	_loading_icon_ring.rotation = deg_to_rad(-_loading_icon_angle * 0.35)


# ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
# FINAL POLISH V2 — FEATURE 2: AMBIENT PARTICLE TYPES (3 more)
# Three procedural particle systems layered on top of the existing animated
# background. Each is a pool of ColorRects updated per-frame in _process().
#   • Dust motes — slow upward drift, tiny dots, low alpha (godrays feel).
#   • Candle sparks — small embers near the bottom-center, warm flicker.
#   • Rain drops — thin diagonal streaks, low alpha, frequent.
# All three use a single per-instance phase so they animate independently.
# ────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────
func _build_ambient_particles() -> void:
	_ambient_particles_root = Control.new()
	_ambient_particles_root.name = "AmbientParticles"
	_ambient_particles_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ambient_particles_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ambient_particles_root.modulate = Color(1, 1, 1, 0.85)
	# Sit just above the existing animated background so they overlay it.
	add_child(_ambient_particles_root)
	move_child(_ambient_particles_root, get_child_count() - 1)
	var vpr := get_viewport_rect().size
	# Dust motes — 28 tiny dots.
	for i in range(28):
		var dot := ColorRect.new()
		dot.color = Color(0.95, 0.85, 0.6, 0.35)
		dot.size = Vector2(2.0, 2.0)
		dot.set_meta("phase", randf() * TAU)
		dot.set_meta("speed", 0.04 + randf() * 0.08)
		dot.set_meta("drift_x", randf() * vpr.x)
		dot.position = Vector2(randf() * vpr.x, randf() * vpr.y)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ambient_particles_root.add_child(dot)
		_ambient_dust_motes.append(dot)
	# Candle sparks — 14 small warm embers.
	for i in range(14):
		var spark := ColorRect.new()
		spark.color = Color(1.0, 0.72, 0.32, 0.85)
		spark.size = Vector2(2.0, 3.0)
		spark.set_meta("phase", randf() * TAU)
		spark.set_meta("rise", 0.10 + randf() * 0.20)
		spark.set_meta("drift_x", randf() * vpr.x)
		spark.position = Vector2(randf() * vpr.x, vpr.y - randf() * 80.0 - 20.0)
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ambient_particles_root.add_child(spark)
		_ambient_candle_sparks.append(spark)
	# Rain drops — 60 thin diagonal streaks.
	for i in range(60):
		var drop := ColorRect.new()
		drop.color = Color(0.78, 0.85, 0.95, 0.30)
		drop.size = Vector2(1.0, 8.0)
		drop.set_meta("phase", randf() * TAU)
		drop.set_meta("fall", 1.6 + randf() * 1.4)
		drop.rotation = deg_to_rad(15.0)
		drop.position = Vector2(randf() * (vpr.x + 80.0) - 40.0, randf() * vpr.y)
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ambient_particles_root.add_child(drop)
		_ambient_rain_drops.append(drop)


func _tick_ambient_particles(delta: float) -> void:
	if not _ambient_particles_active:
		return
	if _ambient_particles_root == null:
		return
	_ambient_time += delta
	var vpr := get_viewport_rect().size
	# Dust motes — slow upward drift with a small sideways wiggle.
	for dot in _ambient_dust_motes:
		if dot == null or not is_instance_valid(dot):
			continue
		var phase: float = float(dot.get_meta("phase", 0.0))
		var speed: float = float(dot.get_meta("speed", 0.05))
		var drift_x: float = float(dot.get_meta("drift_x", 0.0))
		dot.position.y -= speed * delta * 12.0
		dot.position.x = drift_x + sin(_ambient_time * 0.6 + phase) * 4.0
		if dot.position.y < -4.0:
			dot.position.y = vpr.y + 4.0
			dot.set_meta("drift_x", randf() * vpr.x)
	# Candle sparks — rise, fade, reset to bottom.
	for spark in _ambient_candle_sparks:
		if spark == null or not is_instance_valid(spark):
			continue
		var phase: float = float(spark.get_meta("phase", 0.0))
		var rise: float = float(spark.get_meta("rise", 0.15))
		var drift_x: float = float(spark.get_meta("drift_x", 0.0))
		spark.position.y -= rise * delta * 18.0
		spark.position.x = drift_x + sin(_ambient_time * 2.0 + phase) * 6.0
		var flicker: float = 0.55 + 0.45 * (0.5 + 0.5 * sin(_ambient_time * 4.0 + phase))
		var c: Color = spark.color
		c.a = clampf(flicker, 0.0, 1.0) * 0.85
		spark.color = c
		if spark.position.y < vpr.y * 0.45:
			spark.position.y = vpr.y - 6.0
			spark.set_meta("drift_x", randf() * vpr.x)
	# Rain drops — fall fast, reset to top.
	for drop in _ambient_rain_drops:
		if drop == null or not is_instance_valid(drop):
			continue
		var fall: float = float(drop.get_meta("fall", 1.8))
		drop.position.y += fall * delta * 120.0
		if drop.position.y > vpr.y + 12.0:
			drop.position.y = -12.0
			drop.position.x = randf() * (vpr.x + 80.0) - 40.0


## Public — toggle ambient particles (e.g. when the menu opens on low-end).
func set_ambient_particles_active(v: bool) -> void:
	_ambient_particles_active = v
	if _ambient_particles_root:
		_ambient_particles_root.visible = v
