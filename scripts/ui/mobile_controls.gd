extends CanvasLayer

const I18N := preload("res://scripts/systems/i18n.gd")
const UI := preload("res://scripts/ui/chilla_ui.gd")
const Prefs := preload("res://scripts/ui/mobile/extra_prefs.gd")

## MobileControls - Granny-style touch controls for Android/iOS (layout: docs/MOBILE_CONTROLS_RESEARCH.md §4).
## Shows only on touch devices; on desktop the script self-deletes (debug builds keep it with the `qa_touch` meta).
##
## Floating move stick on the left (push past 85 % to run), look-drag on the right, thumb cluster bottom-right.
## Sizes are in dp (1/160 inch). Buttons appear only while their action is possible; the primary button names what it
## will do (HIDE / OPEN / READ ...) and only exists while an interact prompt is on screen. Left-handed mirrors it all.

@export var joystick_radius: float = 100.0   # recomputed from STICK_BASE_DP on every layout
@export var look_sensitivity: float = 0.0025
@export var swipe_threshold: float = 32.0
@export var tap_max_duration: float = 0.35
@export var swipe_impulse_scale: float = 1.0
@export var gyro_sensitivity: float = 0.6
@export var gyro_smoothing: float = 0.18
@export var haptic_max_amplitude: float = 1.0
## Vertical look speed relative to horizontal (1.0 = equal). Read from A11y.touch_look_y_ratio when present.
var touch_look_y_ratio: float = DEFAULT_LOOK_Y_RATIO

const BASE_DPI := 160.0
## Height of the reference phone in dp (2400x1080 @ 420 dpi landscape); desktop QA builds emulate it.
const REFERENCE_HEIGHT_DP := 411.0
const SPRINT_TRAVEL := 0.85
const TIM := preload("res://scripts/ui/touch_input_maths.gd")
const HUD := preload("res://scripts/ui/hud_editor.gd")   # P3-01 layout overrides (touch_layout.cfg) and the editor
## Default vertical look ratio (P1-12). A11y.touch_look_y_ratio overrides it when that setting exists.
const DEFAULT_LOOK_Y_RATIO := 0.8
const TAP_SLOP_DP := 16.0
const STICK_BASE_DP := 132.0
const STICK_KNOB_DP := 56.0
const STICK_REST_DP := Vector2(119.0, 95.0)   # from the stick-side bottom corner
const STICK_ZONE := Vector2(0.38, 0.45)       # stick spawns where the thumb lands: x < 38 % W and y > 45 % H
const LOOK_ZONE_X := 0.40                     # look-drag: x > 40 % W (mirrored when left-handed)
const CENTRE_KEEP_OUT := 0.56                 # no button reaches closer to the screen middle than 56 % W
## action -> [centre in dp from the thumb-side bottom corner, visual diameter dp, hit diameter dp]
## [20 Nov] Granny / Evil Nun style (docs/research/MOBILE_HUD_REFERENCE.md): a thumb cluster in the bottom corner - USE big
## where the thumb rests, RUN and CROUCH on the bottom row, TORCH above; JUMP small on the inside; DROP / THROW appear only
## while holding something, HOLD BREATH / GUN / FIRE only when they apply, BAG near the top. Every button >= ~13 % of the
## screen height (the old 3x3 grid of 48-56 dp text discs was too small and always on).
const SLOTS := {
	"interact": [Vector2(104, 182), 92.0, 108.0],
	"sprint": [Vector2(104, 70), 74.0, 90.0],
	"crouch": [Vector2(236, 70), 74.0, 90.0],
	"flashlight": [Vector2(104, 286), 66.0, 82.0],
	"weapon_fire": [Vector2(236, 182), 82.0, 98.0],
	"hold_breath": [Vector2(236, 182), 74.0, 90.0],
	"weapon_toggle": [Vector2(236, 286), 58.0, 74.0],
	"jump": [Vector2(358, 70), 60.0, 76.0],
	"drop": [Vector2(358, 182), 62.0, 78.0],
	"throw": [Vector2(358, 286), 62.0, 78.0],
	"quick_turn": [Vector2(358, 182), 62.0, 78.0],
	"inventory": [Vector2(64, 362), 62.0, 78.0],
}
const PAUSE_SLOT := [Vector2(40, 34), 44.0, 56.0]   # from the top-left corner in both layouts (system corner)
# Column from the active edge, row from the safe bottom. Only mutually exclusive
# contextual actions share cells; preserve the authored thumb order.
const COMPACT_CELLS := {
	"interact": Vector2(0, 1), "sprint": Vector2(0, 0), "crouch": Vector2(1, 0),
	"flashlight": Vector2(0, 2), "weapon_fire": Vector2(1, 1), "hold_breath": Vector2(1, 1),
	"weapon_toggle": Vector2(1, 2), "jump": Vector2(2, 0), "drop": Vector2(2, 1),
	"throw": Vector2(2, 2), "quick_turn": Vector2(2, 1), "inventory": Vector2(0, 3),
}
const TOUCH_MIN_DP := 48.0
const TOUCH_GAP_DP := 6.0
const LABELS := {
	"interact": "USE", "flashlight": "TORCH", "weapon_fire": "FIRE", "weapon_toggle": "GUN", "crouch": "CROUCH",
	"hold_breath": "HOLD BREATH", "quick_turn": "TURN",
	"sprint": "RUN", "throw": "THROW", "jump": "JUMP", "drop": "DROP", "inventory": "BAG", "pause": "II",
}
## English prompt keyword -> label of the primary button (first match wins).
const VERBS := [
	["hide", "HIDE"], ["get out", "LEAVE"], ["leave", "LEAVE"], ["close", "CLOSE"], ["unlock", "OPEN"],
	["open", "OPEN"], ["read", "READ"], ["pick", "TAKE"], ["take", "TAKE"], ["grab", "TAKE"],
]

# --- Look / tap state ---------------------------------------------------------
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_start_time: float = 0.0
var _is_potential_tap: bool = false
var _last_swipe_impulse: Vector2 = Vector2.ZERO
var _swipe_impulse_decay: float = 4.0

# --- Gyroscope state ----------------------------------------------------------
var _gyro_enabled: bool = false
var _gyro_target: Vector2 = Vector2.ZERO
var _gyro_current: Vector2 = Vector2.ZERO

# --- UI nodes -----------------------------------------------------------------
var _stick_bg: Panel
var _stick_knob: Panel
var _btn_interact: Panel
var _btn_crouch: Panel
var _btn_light: Panel
var _btn_pause: Panel
var _right_zone: Control
var _buttons: Dictionary = {}    # action -> Panel
var _labels: Dictionary = {}     # action -> Label
var _hit_radius: Dictionary = {} # action -> px
var _touch_buttons: Array[Control] = []

# --- Touch ownership ----------------------------------------------------------
var _stick_id: int = -1
var _look_id: int = -1
var _stick_center: Vector2
var _stick_rest: Vector2
var _stick_dir: Vector2 = Vector2.ZERO
var _touch_actions: Dictionary = {}   # finger index -> action
var _owned_actions: Dictionary = {}
var _crouch_latched := false
var _run_latched := false
var _stick_sprint := false
var _large_buttons := false
var _left_handed := false
var _was_blocked := false
var _dp := 1.0                        # viewport units per dp
var _interact_verb := ""
var _cached_bag: Node = null
var _cached_prompt: Label = null
var _cached_gun: Node = null
var _cache_player: Node = null
var _cache_next: float = 0.0
var _show_interact := false
var _last_prompt_seen := "\u0001"
var _interact_pulse_tween: Tween = null
# P3-01 HUD editor state. Overrides are per handedness and loaded by _ensure_overrides().
var _layout_overrides: Dictionary = {}
var _overrides_hand := ""
var _stick_alpha := 1.0
var _editing := false
var _last_spots: Dictionary = {}
var _last_stick: Array = []
var _last_view := Vector2.ONE
var _last_safe := Rect2()


func _ready() -> void:
	# Only run on genuine mobile platforms (Android/iOS).
	# Desktop trackpads, touchscreens, or Wacom tablets must never load mobile controls!
	if OS.get_name() != "Android" and OS.get_name() != "iOS" and not (OS.is_debug_build() and bool(get_meta("qa_touch", false))):
		queue_free()
		return
	_read_prefs()
	_build_ui()
	add_to_group("touch_controls")
	get_tree().call_group.call_deferred("story_director", "_layout_hud")   # HUD moves clear of the pause button
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layout_touch_controls()
	get_viewport().size_changed.connect(_layout_touch_controls)
	_init_gyroscope()
	var a := _a11y()
	if a != null and a.has_signal("settings_changed"):
		a.settings_changed.connect(_on_a11y_changed)


func _a11y() -> Node:
	return get_node_or_null("/root/A11y")


func _read_prefs() -> void:
	var a := _a11y()
	_large_buttons = a != null and bool(a.get("large_buttons"))
	if a != null:
		_gyro_enabled = bool(a.get("gyro_look"))
		if not _gyro_enabled:
			_gyro_current = Vector2.ZERO
		if not bool(a.get("crouch_toggle")):
			_crouch_latched = false
		if not bool(a.get("sprint_toggle")):
			_run_latched = false
		look_sensitivity = 0.0025 * float(a.get("touch_look_sensitivity"))
		var yr: Variant = a.get("touch_look_y_ratio")
		if yr != null:
			touch_look_y_ratio = clampf(float(yr), 0.25, 1.5)
	_left_handed = Prefs.get_bool("touch_left_handed")


func _on_a11y_changed() -> void:
	var was := [_large_buttons, _left_handed]
	_read_prefs()
	if was != [_large_buttons, _left_handed]:
		_layout_touch_controls()
	else:
		_refresh_labels()


# ---------------------------------------------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------------------------------------------
func _circle_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(512)
	# [21 Nov] the developer: "the HUD buttons look low quality" - the faceted, aliased PS1 circle read as cheap on a
	# phone's sharp screen. Smooth, anti-aliased discs; the icons are 512 px vectors now (assets/ui/touch_icons/*.svg)
	sb.corner_detail = 24
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.2
	return sb


func _make_circle(node_name: String) -> Panel:
	var p := Panel.new()
	p.name = node_name
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _circle_style(Color(0.04, 0.035, 0.04, 0.55), Color(UI.BONE, 0.7)))
	add_child(p)
	return p


func _build_ui() -> void:
	_right_zone = Control.new()
	_right_zone.name = "RightZone"
	_right_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_right_zone)

	_stick_bg = _make_circle("StickBG")
	_stick_bg.add_theme_stylebox_override("panel", _circle_style(Color(0.04, 0.035, 0.04, 0.25), Color(UI.BONE, 0.30)))
	_stick_knob = _make_circle("StickKnob")
	_stick_knob.add_theme_stylebox_override("panel", _circle_style(Color(UI.BONE, 0.30), Color(UI.BONE, 0.65)))

	for action: String in SLOTS.keys() + ["pause"]:
		var b := _make_circle("Btn_" + action)
		b.set_meta("touch_action", action)
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_color_override("font_color", UI.BONE)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
		b.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# [20 Nov] icons, not words (Granny / Evil Nun style): white symbols in the game's bone colour; USE keeps a small
		# verb under its icon (OPEN / TAKE / HIDE ...). Icons: assets/ui/touch_icons (game-icons.net CC BY 3.0, Kenney CC0)
		var tex := _icon_tex(String(ICONS.get(action, "")))
		if tex != null:
			var ic := TextureRect.new()
			ic.name = "Icon"
			ic.texture = tex
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.modulate = Color(UI.BONE, 0.95)
			b.add_child(ic)
			ic.set_anchors_preset(Control.PRESET_FULL_RECT)
			var top := 0.2 if action == "interact" else 0.24
			var bottom := 0.36 if action == "interact" else 0.24
			ic.anchor_left = 0.24
			ic.anchor_right = 0.76
			ic.anchor_top = top
			ic.anchor_bottom = 1.0 - bottom
			if action == "interact":
				l.anchor_top = 0.62
				l.anchor_bottom = 0.9
			else:
				l.visible = false
		_buttons[action] = b
		_labels[action] = l
		_touch_buttons.append(b)
	_btn_interact = _buttons["interact"]
	_btn_crouch = _buttons["crouch"]
	_btn_light = _buttons["flashlight"]
	_btn_pause = _buttons["pause"]


func _refresh_labels() -> void:
	for action: String in _labels:
		var key: String = _interact_verb if action == "interact" and _interact_verb != "" else String(LABELS[action])
		_set_label(action, key)


const ICONS := {
	"interact": "use", "flashlight": "torch", "crouch": "crouch", "sprint": "run", "jump": "jump", "drop": "drop",
	"throw": "throw", "inventory": "bag", "hold_breath": "breath", "weapon_fire": "fire", "weapon_toggle": "gun",
	"quick_turn": "turn", "pause": "pause",
}

static func _icon_tex(base: String) -> Texture2D:
	if base == "":
		return null
	for ext in [".svg", ".png"]:
		var path: String = "res://assets/ui/touch_icons/" + base + String(ext)
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


func _set_label(action: String, key: String) -> void:
	var l: Label = _labels[action]
	l.text = I18N.t(key)
	var b: Panel = _buttons[action]
	if action == "interact":
		var ic := b.get_node_or_null("Icon") as TextureRect
		if ic != null:
			ic.texture = _icon_tex("hide" if key == "HIDE" else "use")
	var size_px := int(clampf(b.size.x * 0.20, 11.0, 30.0)) if b.size.x > 0.0 else 16
	if I18N.is_ur_ui():
		I18N.style_text(l, "ur", size_px)
	else:
		I18N.style_text(l, "en", size_px)
		var f := UI.font(UI.FONT_UI)
		if f != null:
			l.add_theme_font_override("font", f)


# ---------------------------------------------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------------------------------------------
func _dp_scale(view: Vector2) -> float:
	return dp_scale(view, true)


## Viewport units per dp. Real phones use the display dpi; desktop returns 1.0 unless
## `emulate` (the qa_touch harness treats the window as a 411 dp-tall phone).
static func dp_scale(view: Vector2, emulate: bool = false) -> float:
	if view.x <= 0.001 or view.y <= 0.001:
		return 1.0
	if not OS.has_feature("mobile"):
		return view.y / REFERENCE_HEIGHT_DP if emulate else 1.0
	var win := Vector2(DisplayServer.window_get_size())
	if win.x <= 0.0 or win.y <= 0.0:
		return 1.0
	var dpi := float(DisplayServer.screen_get_dpi())
	if dpi <= 0.0:
		dpi = BASE_DPI
	# canvas_items stretch: one viewport unit is px_per_unit physical pixels
	var px_per_unit := minf(win.x / view.x, win.y / view.y)
	if px_per_unit <= 0.001:
		return 1.0
	return dpi / BASE_DPI / px_per_unit


func _safe_margins(view: Vector2) -> Vector4:
	var m := Vector4.ZERO
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		if screen.x > 0 and screen.y > 0 and safe.size.x > 0 and safe.size.y > 0:
			m = Vector4(float(safe.position.x) / screen.x * view.x, float(safe.position.y) / screen.y * view.y,
				float(screen.x - safe.end.x) / screen.x * view.x, float(screen.y - safe.end.y) / screen.y * view.y)
	return m


func _place_circle(c: Control, centre: Vector2, diameter: float) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	c.size = Vector2.ONE * diameter
	c.position = centre - c.size * 0.5
	c.pivot_offset = c.size * 0.5


## Pure viewport geometry, shared by live layout and synthetic phone tests.
## Entries are [center, painted diameter, hit radius] in viewport units.
static func build_touch_layout(view: Vector2, m: Vector4, dp: float, large: bool, left: bool) -> Dictionary:
	var safe := Rect2(Vector2(m.x, m.y), Vector2(maxf(1.0, view.x - m.x - m.z), maxf(1.0, view.y - m.y - m.w)))
	var factor := 1.25 if large else 1.0
	var gap := TOUCH_GAP_DP * dp
	var edge := safe.position.x if left else safe.end.x
	var direction := 1.0 if left else -1.0
	var inner := minf(safe.end.x, view.x * (1.0 - CENTRE_KEEP_OUT)) if left else maxf(safe.position.x, view.x * CENTRE_KEEP_OUT)
	var lane := maxf(0.0, (inner - edge) * direction)
	var cap := minf(view.y * 0.24, minf(safe.size.x, safe.size.y))
	var pause_radius := minf(float(PAUSE_SLOT[2]) * dp * factor, cap) * 0.5
	var pause_offset: Vector2 = PAUSE_SLOT[0] * dp
	var pause_center := safe.position + Vector2(clampf(pause_offset.x, pause_radius, safe.size.x - pause_radius),
		clampf(pause_offset.y, pause_radius, safe.size.y - pause_radius))
	var result := {"pause": [pause_center, minf(float(PAUSE_SLOT[1]) * dp * factor, 2.0 * pause_radius), pause_radius]}
	# Pause occupies the top left; the Phone icon is up to 56dp plus its inset on the top right.
	var top := maxf(pause_center.y + pause_radius, safe.position.y + 70.0 * maxf(1.0, dp)) + gap
	var preferred_fits := top < safe.end.y
	for action: String in SLOTS:
		var slot: Array = SLOTS[action]
		var offset: Vector2 = slot[0] * dp   # Large affects diameter, not anchor.
		var center := Vector2(edge + direction * offset.x, safe.end.y - offset.y)
		var hit := minf(float(slot[2]) * dp * factor, cap) * 0.5
		result[action] = [center, minf(float(slot[1]) * dp * factor, hit * 2.0), hit]
		var travel: float = (center.x - edge) * direction
		if travel < hit or travel + hit > lane or center.y - hit < top or center.y + hit > safe.end.y:
			preferred_fits = false
	if preferred_fits:
		var actions: Array = SLOTS.keys()
		for i in range(actions.size()):
			for j in range(i + 1, actions.size()):
				if COMPACT_CELLS[actions[i]] == COMPACT_CELLS[actions[j]]:
					continue
				var a: Array = result[actions[i]]
				var b: Array = result[actions[j]]
				if (a[0] as Vector2).distance_to(b[0]) < float(a[2]) + float(b[2]) + gap:
					preferred_fits = false
					break
			if not preferred_fits:
				break
	if preferred_fits:
		return result
	# Pack together, not just BAG: independent clamping merged JUMP/CROUCH and
	# DROP/FIRE on compact screens. Gaps separate context-appropriate inputs.
	var height := maxf(0.0, safe.end.y - top)
	var pad := minf(gap, minf(lane / 8.0, height / 10.0))
	var fit := maxf(0.0, minf((lane - 4.0 * pad) / 3.0, (height - 5.0 * pad) / 4.0))
	var cell := minf(fit, minf(cap, 108.0 * dp * factor))
	if not large:
		cell = minf(cell, maxf(TOUCH_MIN_DP * dp, fit * 0.92))
	var stride := cell + pad
	var minimum := minf(TOUCH_MIN_DP * dp, cell)
	var edge_inset := pad + clampf((lane - 3.0 * cell - 4.0 * pad) * 0.5, 0.0, 40.0 * dp)
	for action: String in SLOTS:
		var slot: Array = SLOTS[action]
		var at: Vector2 = COMPACT_CELLS[action]
		var center := Vector2(edge + direction * (edge_inset + cell * 0.5 + at.x * stride),
			safe.end.y - pad - cell * 0.5 - at.y * stride)
		var diameter := clampf(cell * float(slot[2]) / 108.0, minimum, cell)
		result[action] = [center, diameter * float(slot[1]) / float(slot[2]), diameter * 0.5]
	return result


func _layout_touch_controls() -> void:
	if _stick_bg == null:
		return
	_reset_touch_input()
	var view := get_viewport().get_visible_rect().size
	var base_dp := _dp_scale(view)
	_dp = base_dp * (1.25 if _large_buttons else 1.0)
	var m := _safe_margins(view)
	var safe := Rect2(Vector2(m.x, m.y), Vector2(maxf(1.0, view.x - m.x - m.z), maxf(1.0, view.y - m.y - m.w)))
	var spots := build_touch_layout(view, m, base_dp, _large_buttons, _left_handed)
	_ensure_overrides()
	_last_spots = {}
	for action: String in _buttons:
		var ov: Dictionary = _layout_overrides.get(action, {})
		var slot: Array = HUD.apply_override(spots[action], ov, view, safe)   # P3-01: editor overrides, default if none
		_last_spots[action] = slot
		_hit_radius[action] = slot[2]
		_place_circle(_buttons[action], slot[0], slot[1])
		(_buttons[action] as Control).modulate.a = HUD.opacity_of(ov)
	# Look zone: the whole action-button side; buttons are hit-tested before it.
	_right_zone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_right_zone.anchor_left = 0.0 if _left_handed else LOOK_ZONE_X
	_right_zone.anchor_right = 1.0 - LOOK_ZONE_X if _left_handed else 1.0
	_right_zone.offset_left = 0.0
	_right_zone.offset_right = 0.0
	var rest := STICK_REST_DP * _dp
	var stick_def := [Vector2(view.x - m.z - rest.x if _left_handed else m.x + rest.x, view.y - m.w - rest.y),
			STICK_BASE_DP * _dp, 0.0]
	var stick_ov: Dictionary = _layout_overrides.get("stick", {})
	var stick: Array = HUD.apply_override(stick_def, stick_ov, view, safe)   # P3-01: rest point and size from the editor
	_last_stick = stick
	_stick_alpha = HUD.opacity_of(stick_ov)
	_stick_rest = stick[0]
	joystick_radius = float(stick[1]) * 0.5   # the deadzone and sprint travel are relative to the radius, so they follow
	_place_circle(_stick_knob, _stick_rest, STICK_KNOB_DP * _dp * (float(stick[1]) / float(stick_def[1])))
	_last_view = view
	_last_safe = safe
	_park_stick()
	_refresh_labels()
	get_tree().call_group.call_deferred("story_director", "_layout_hud")


# ---------------------------------------------------------------------------------------------------------------
# Per-frame state
# ---------------------------------------------------------------------------------------------------------------
## P3-01: loads the saved editor overrides for the current handedness when it changed (or after a reload).
func _ensure_overrides() -> void:
	var hand := "left" if _left_handed else "right"
	if hand != _overrides_hand:
		_overrides_hand = hand
		_layout_overrides = HUD.load_overrides(hand)


## P3-01 editor entry points. The editor drives these; it never touches the buttons directly.
func editor_snapshot() -> Dictionary:
	return {"spots": _last_spots, "stick": _last_stick, "view": _last_view, "safe": _last_safe, "dp": _dp,
		"hand": "left" if _left_handed else "right"}


func preview_layout_overrides(ov: Dictionary) -> void:
	_ensure_overrides()
	_layout_overrides = ov.duplicate(true)
	_layout_touch_controls()


## Re-reads touch_layout.cfg and re-lays out. Called after Done, Cancel or any exit from the editor.
func reload_layout_overrides() -> void:
	_overrides_hand = ""
	_layout_touch_controls()


func set_editing(on: bool) -> void:
	_editing = on
	if on:
		_reset_touch_input()


func _process(delta: float) -> void:
	if _stick_bg == null:
		return
	var p: Node = _game_player()
	if is_instance_valid(p):
		p.set("_mobile_controls_active", true)
	_cache_next -= delta
	if _cache_next <= 0.0 or p != _cache_player:
		_cache_next = 0.5
		_cache_player = p
		_cached_bag = get_tree().get_first_node_in_group("inventory_menu")
		_cached_prompt = _game_get("_prompt") as Label
		_cached_gun = p.get_node_or_null("GunSystem") if is_instance_valid(p) else null
	var blocked := get_tree().paused or _game_ui_open() or p == null or bool(p.get("cine_lock")) or not p.is_physics_processing() or _editing
	visible = not blocked
	if blocked:
		if not _was_blocked:
			_reset_touch_input()
		_was_blocked = true
		return
	_was_blocked = false
	_update_contextual(p)
	if _stick_id != -1 and p.has_method("_set_mobile_input"):
		p._set_mobile_input(_stick_dir)
	if A11y.crouch_toggle:
		_send_action("crouch", _crouch_latched)
	_apply_sprint()

	if _last_swipe_impulse.length_squared() > 0.0001:
		_apply_swipe_impulse(_last_swipe_impulse * delta)
		_last_swipe_impulse = _last_swipe_impulse.lerp(Vector2.ZERO, clampf(_swipe_impulse_decay * delta, 0.0, 1.0))
		if _last_swipe_impulse.length_squared() < 0.0001:
			_last_swipe_impulse = Vector2.ZERO
	if _gyro_enabled:
		_process_gyro_look(delta)


func _prompt_label() -> Label:
	return _cached_prompt if is_instance_valid(_cached_prompt) else null


func _prompt_visible() -> bool:
	var lbl := _prompt_label()
	return lbl != null and lbl.visible and lbl.text != ""


func _update_contextual(p: Node) -> void:
	var gun: Node = _cached_gun if is_instance_valid(_cached_gun) else null
	var raised := gun != null and bool(p.get("weapon_raised"))
	var holding := p.has_method("has_held_item") and bool(p.call("has_held_item"))
	var hidden := bool(p.get("hidden_in_spot"))
	# Seated players have no world prompt (standing is a story E handler), so the
	# Interact button must stay up or a touch player can never leave the chair.
	var seated := bool(p.get("seated"))
	var show_interact := _prompt_visible() or hidden or seated
	_show_interact = show_interact
	var want := {
		"hold_breath": hidden, "quick_turn": not hidden and not seated and not holding and float(Engine.get_meta("hunter_menace", 0.0)) > 35.0,
		"interact": show_interact, "flashlight": not hidden and not raised and bool(p.get("owns_flashlight")), "weapon_fire": raised and not hidden, "weapon_toggle": gun != null and not hidden,
		"throw": holding, "drop": holding, "crouch": true, "sprint": true, "jump": not hidden, "pause": true,
		"inventory": _bag_available(),
	}
	var layout_changed: bool = false
	for action: String in _buttons:
		var b: Panel = _buttons[action]
		var on := bool(want[action])
		if b.visible != on:
			layout_changed = true
			b.visible = on
			if not on:
				_drop_fingers_on(action)
	if layout_changed:
		get_tree().call_group.call_deferred("story_director", "_layout_hud")
	_update_interact(p, show_interact, hidden, seated)
	_tint_latch(_btn_crouch, _crouch_latched)
	_tint_latch(_buttons["sprint"], _run_latched or _stick_sprint)


func _bag_available() -> bool:
	return is_instance_valid(_cached_bag) and bool(_cached_bag.get("available"))


func _drop_fingers_on(action: String) -> void:
	for idx: int in _touch_actions.keys():
		if _touch_actions[idx] == action:
			_touch_actions.erase(idx)
	(_buttons[action] as Panel).scale = Vector2.ONE
	if action != "crouch" and action != "sprint":
		_send_action(action, false)


func _update_interact(p: Node, shown: bool, hidden: bool, seated: bool) -> void:
	if not shown:
		if _interact_pulse_tween != null and _interact_pulse_tween.is_valid():
			_interact_pulse_tween.kill()
		_interact_pulse_tween = null
		_last_prompt_seen = "\u0001"
		return
	var lbl := _prompt_label()
	var seen := ("hidden:" if hidden else "") + ("seated:" if seated else "") + (lbl.text if lbl != null else "")
	if seen != _last_prompt_seen:
		_last_prompt_seen = seen
		_interact_verb = _verb_for(p, hidden, seated)
		_set_label("interact", _interact_verb)
	if _interact_pulse_tween == null or not _interact_pulse_tween.is_valid():
		_interact_pulse_tween = create_tween().set_loops()
		var op := HUD.opacity_of(_layout_overrides.get("interact", {}))   # the pulse keeps the editor's opacity
		_interact_pulse_tween.tween_property(_btn_interact, "modulate:a", op, 0.5)
		_interact_pulse_tween.tween_property(_btn_interact, "modulate:a", op * 0.65, 0.5)


func _verb_for(p: Node, hidden: bool, seated: bool) -> String:
	if hidden:
		return "LEAVE"
	# The player's prompt is the untranslated English source; story prompts (seated, choices) only exist on the label.
	var text := String(p.call("get_interaction_prompt")) if p.has_method("get_interaction_prompt") else ""
	if text == "":
		var lbl := _prompt_label()
		text = lbl.text if lbl != null else ""
	if text == "" and seated:
		return "STAND"
	text = text.to_lower()
	for pair: Array in VERBS:
		if text.contains(String(pair[0])):
			return String(pair[1])
	return "USE"


func _tint_latch(b: Panel, on: bool) -> void:
	if bool(b.get_meta("latched", false)) == on:
		return
	b.set_meta("latched", on)
	var bg := Color(UI.BLOOD, 0.55) if on else Color(0.04, 0.035, 0.04, 0.42)
	b.add_theme_stylebox_override("panel", _circle_style(bg, Color(UI.BONE, 0.8 if on else 0.55)))


# ---------------------------------------------------------------------------------------------------------------
# Touch input
# ---------------------------------------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if _stick_bg == null or not visible:
		return
	if event is InputEventScreenTouch and event.canceled:
		_cancel_finger(event.index)
		return
	var ui_open: bool = _game_ui_open()
	if ui_open:
		if event is InputEventScreenTouch and not event.pressed:
			_touch_actions.erase(event.index)
			if event.index == _stick_id: _release_stick()
			if event.index == _look_id: _look_id = -1
		return
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)


# OS cancellation is not a completed tap. Drop only this finger's capture;
# another held button or a stick/look gesture must keep working independently.
func _cancel_finger(index: int) -> void:
	if _touch_actions.has(index):
		var action := String(_touch_actions[index])
		_touch_actions.erase(index)
		if not action in _touch_actions.values():
			if action == "pause":
				(_buttons[action] as Panel).scale = Vector2.ONE
			elif action == "sprint":
				_apply_sprint()
			else:
				_release_button(action)
	if _stick_id == index:
		_release_stick()
	if _look_id == index:
		_look_id = -1
		_is_potential_tap = false


func _button_at(pos: Vector2) -> String:
	var best := ""
	var best_d := INF
	for action: String in _buttons:
		var b: Panel = _buttons[action]
		if not b.is_visible_in_tree():
			continue
		var d := pos.distance_to(b.position + b.size * 0.5)
		if d <= float(_hit_radius.get(action, 0.0)) and d < best_d:
			best = action
			best_d = d
	return best


func _in_stick_zone(pos: Vector2) -> bool:
	var view := get_viewport().get_visible_rect().size
	var x_ok := pos.x > view.x * (1.0 - STICK_ZONE.x) if _left_handed else pos.x < view.x * STICK_ZONE.x
	return x_ok and pos.y > view.y * STICK_ZONE.y


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		# on-screen story buttons (the conversation SKIP): their tap is theirs, not a look-drag or a tap-to-interact
		for n in get_tree().get_nodes_in_group("touch_ui_block"):
			if n is Control and (n as Control).is_visible_in_tree() and (n as Control).get_global_rect().grow(8.0).has_point(event.position):
				return
		var action := _button_at(event.position)
		if action != "":
			_touch_actions[event.index] = action
			_press_button(action)
			return
		if _stick_id == -1 and _in_stick_zone(event.position):
			_stick_id = event.index
			_stick_center = _clamp_stick_centre(event.position)
			_place_circle(_stick_bg, _stick_center, joystick_radius * 2.0)
			_stick_bg.modulate.a = _stick_alpha
			_stick_knob.modulate.a = _stick_alpha
			_update_knob_pos(event.position)
		elif _look_id == -1 and _right_zone.get_global_rect().has_point(event.position):
			_look_id = event.index
			_touch_start_pos = event.position
			_touch_start_time = Time.get_ticks_msec() / 1000.0
			_is_potential_tap = _show_interact   # tap-to-interact follows the same contextual rule as the button
		return
	if _touch_actions.has(event.index):
		var action := String(_touch_actions[event.index])
		_touch_actions.erase(event.index)
		_release_button(action)
		return
	if event.index == _stick_id:
		_release_stick()
	if event.index == _look_id:
		var moved := (event.position - _touch_start_pos).length()
		var duration := Time.get_ticks_msec() / 1000.0 - _touch_start_time
		if _is_potential_tap and duration <= tap_max_duration and moved < TAP_SLOP_DP * _dp:
			if _try_tap_interact(event.position):
				trigger_haptic(HapticPreset.TAP)
		_look_id = -1
		_is_potential_tap = false


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == _stick_id:
		_update_knob_pos(event.position)
	elif event.index == _look_id:
		var player: Node = _game_player()
		if is_instance_valid(player) and player.has_method("apply_look_delta"):
			# look_delta_dp divides by dp so a centimetre of swipe turns the camera the same on every DPI; look_gain
			# re-bases the gain by the reference dp scale so the reference phone turns as it did in raw px.
			player.call("apply_look_delta", TIM.look_delta_dp(event.relative, _dp, touch_look_y_ratio), TIM.look_gain(look_sensitivity))
		if _is_potential_tap and (event.position - _touch_start_pos).length() > TAP_SLOP_DP * _dp:
			_is_potential_tap = false


func _press_button(action: String) -> void:
	match action:
		"pause":
			(_buttons[action] as Panel).scale = Vector2.ONE * 0.92   # it opens on release (see _release_button)
		"crouch":
			if A11y.crouch_toggle:
				_crouch_latched = not _crouch_latched
			_send_action("crouch", _crouch_latched if A11y.crouch_toggle else true)
			trigger_haptic(HapticPreset.LIGHT)
		"sprint":
			if A11y.sprint_toggle:
				_run_latched = not _run_latched
			_apply_sprint()
			trigger_haptic(HapticPreset.LIGHT)
		_:
			_send_action(action, true)
			haptic_for_action(action)
			(_buttons[action] as Panel).scale = Vector2.ONE * 0.92


func _release_button(action: String) -> void:
	if action == "pause":
		# [20 Nov] pause on finger UP: opened on DOWN, the same touch's release landed on the new menu's buttons
		(_buttons[action] as Panel).scale = Vector2.ONE
		_toggle_pause()
		return
	if (action == "crouch" and A11y.crouch_toggle) or (action == "sprint" and A11y.sprint_toggle):
		return
	(_buttons[action] as Panel).scale = Vector2.ONE
	if not action in _touch_actions.values():
		_send_action(action, false)


func _clamp_stick_centre(pos: Vector2) -> Vector2:
	var view := get_viewport().get_visible_rect().size
	var m := _safe_margins(view)
	var r := joystick_radius
	return Vector2(clampf(pos.x, m.x + r, view.x - m.z - r), clampf(pos.y, m.y + r, view.y - m.w - r))


func _update_knob_pos(touch_pos: Vector2) -> void:
	var rel := (touch_pos - _stick_center).limit_length(joystick_radius)
	_stick_knob.position = _stick_center + rel - _stick_knob.size * 0.5
	var raw := rel / joystick_radius
	_stick_dir = TIM.radial_deadzone(raw, TIM.STICK_DEADZONE)
	_stick_sprint = raw.length() > SPRINT_TRAVEL
	# Feed physics immediately even when rendering is slower than the fixed tick.
	var pl := _game_player()
	if is_instance_valid(pl):
		pl.call("_set_mobile_input", _stick_dir)
	_apply_sprint()


func _release_stick() -> void:
	_stick_id = -1
	_stick_dir = Vector2.ZERO
	_stick_sprint = false
	_run_latched = false   # RUN lasts until the thumb leaves the stick
	_park_stick()
	_apply_sprint()
	var pl := _game_player()
	if is_instance_valid(pl):
		pl.call("_set_mobile_input", Vector2.ZERO)


func _park_stick() -> void:
	_stick_center = _stick_rest
	_place_circle(_stick_bg, _stick_rest, joystick_radius * 2.0)
	_place_circle(_stick_knob, _stick_rest, _stick_knob.size.x)
	_stick_bg.modulate.a = 0.6 * _stick_alpha
	_stick_knob.modulate.a = 0.6 * _stick_alpha


func _apply_sprint() -> void:
	_send_action("sprint", _run_latched or _stick_sprint or "sprint" in _touch_actions.values())


func _toggle_pause() -> void:
	_reset_touch_input()
	var g := _game()
	if g != null and g.has_method("toggle_pause_overlay"):
		g.call("toggle_pause_overlay")
	else:
		get_tree().paused = not get_tree().paused
		if get_tree().paused:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	trigger_haptic(HapticPreset.PAUSE)


# ----------------------------------------------------------------------------
# Swipe impulse (kept for callers of add_swipe_impulse; drag-look itself has no flick)
# ----------------------------------------------------------------------------
func _apply_swipe_impulse(impulse: Vector2) -> void:
	var player: Node = _game_player()
	if not is_instance_valid(player):
		return
	var yaw: float = clamp(-impulse.x * look_sensitivity * 60.0, deg_to_rad(-25.0), deg_to_rad(25.0))
	var pitch: float = clamp(-impulse.y * look_sensitivity * 60.0, deg_to_rad(-15.0), deg_to_rad(15.0))
	if player.has_method("apply_look_delta"):
		player.call("apply_look_delta", Vector2(-yaw, -pitch), 1.0)


func add_swipe_impulse(impulse: Vector2) -> void:
	_last_swipe_impulse += impulse * swipe_impulse_scale


# ----------------------------------------------------------------------------
# Tap to interact
# ----------------------------------------------------------------------------
func _try_tap_interact(_screen_pos: Vector2) -> bool:
	var player: Node = _game_player()
	if player == null or _game_ui_open() or bool(player.get("cine_lock")):
		return false
	# Same range, enabled-state and wall/door occlusion as the real crosshair.
	var target: Object = player.call("_interact_target")
	if target == null:
		return false
	_send_action("interact", true)
	_release_tap_after_physics()
	return true


func _release_tap_after_physics() -> void:
	await get_tree().process_frame
	if is_instance_valid(self) and not "interact" in _touch_actions.values():
		_send_action("interact", false)


# ----------------------------------------------------------------------------
# Gyroscope aim (opt in)
# ----------------------------------------------------------------------------
func _init_gyroscope() -> void:
	if OS.get_name() != "Android" and OS.get_name() != "iOS":
		return
	if not OS.has_feature("mobile"):
		return
	# Opt in through set_gyroscope_enabled; a tilted phone must not drift by default.


func _process_gyro_look(delta: float) -> void:
	var angular_velocity: Vector3 = Input.get_gyroscope()
	if angular_velocity == Vector3.ZERO:
		return
	var orientation: int = DisplayServer.screen_get_orientation()
	var rates: Vector2 = Vector2(angular_velocity.y, angular_velocity.x)
	if orientation in [DisplayServer.SCREEN_LANDSCAPE, DisplayServer.SCREEN_SENSOR_LANDSCAPE]:
		rates = Vector2(-angular_velocity.x, angular_velocity.y)
	elif orientation == DisplayServer.SCREEN_REVERSE_LANDSCAPE:
		rates = Vector2(angular_velocity.x, -angular_velocity.y)
	_gyro_target = rates * gyro_sensitivity
	_gyro_current = _gyro_current.lerp(_gyro_target, 1.0 - exp(-delta / maxf(gyro_smoothing, 0.01)))
	if _gyro_current.length_squared() < 0.000001:
		return
	var player: Node = _game_player()
	if player != null and player.has_method("apply_look_delta"):
		player.call("apply_look_delta", _gyro_current * delta, 1.0)


func set_gyroscope_enabled(enabled: bool) -> void:
	_gyro_enabled = enabled
	if enabled:
		trigger_haptic(HapticPreset.SETTING_CHANGE)


func is_gyroscope_enabled() -> bool:
	return _gyro_enabled


# ----------------------------------------------------------------------------
# Haptic presets
# ----------------------------------------------------------------------------
enum HapticPreset {
	LIGHT,
	MEDIUM,
	HEAVY,
	TAP,
	PAUSE,
	FOOTSTEP,
	SETTING_CHANGE,
}


func trigger_haptic(preset: HapticPreset) -> void:
	if not OS.has_feature("mobile"):
		return
	var a := _a11y()
	if a != null and a.get("haptic_enabled") != null and not bool(a.get("haptic_enabled")):
		return
	var duration_ms: int
	var intensity: float
	match preset:
		HapticPreset.LIGHT:
			duration_ms = 10
			intensity = 0.3
		HapticPreset.MEDIUM:
			duration_ms = 20
			intensity = 0.6
		HapticPreset.HEAVY:
			duration_ms = 60
			intensity = clamp(haptic_max_amplitude, 0.0, 1.0)
		HapticPreset.TAP:
			duration_ms = 15
			intensity = 0.5
		HapticPreset.PAUSE:
			duration_ms = 30
			intensity = 0.7
		HapticPreset.FOOTSTEP:
			duration_ms = 8
			intensity = 0.25
		HapticPreset.SETTING_CHANGE:
			duration_ms = 12
			intensity = 0.4
		_:
			duration_ms = 10
			intensity = 0.3
	if a != null and a.get("haptic_strength") != null:
		intensity *= float(a.get("haptic_strength"))
	intensity = clamp(intensity, 0.0, haptic_max_amplitude)
	if OS.has_feature("android"):
		Input.vibrate_handheld(duration_ms, intensity)   # amplitude is 0..1
	else:
		Input.vibrate_handheld(duration_ms)


func haptic_for_action(action_name: String) -> void:
	match action_name:
		"interact", "flashlight", "jump":
			trigger_haptic(HapticPreset.MEDIUM)
		"sprint", "crouch":
			trigger_haptic(HapticPreset.LIGHT)
		_:
			trigger_haptic(HapticPreset.MEDIUM)


# ----------------------------------------------------------------------------
# Accessibility — Large Buttons
# ----------------------------------------------------------------------------
func _apply_large_buttons(large: bool) -> void:
	_large_buttons = large
	_layout_touch_controls()


func _send_action(action: String, pressed: bool) -> void:
	if not InputMap.has_action(action):
		return
	if bool(_owned_actions.get(action, false)) == pressed:
		return
	_owned_actions[action] = pressed
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event) # also reaches story E handlers while seated/hidden


func _reset_touch_input() -> void:
	for action: String in _owned_actions.keys():
		_send_action(action, false)
	_touch_actions.clear()
	_stick_id = -1
	_look_id = -1
	_stick_dir = Vector2.ZERO
	_stick_sprint = false
	_last_swipe_impulse = Vector2.ZERO
	for b: Control in _touch_buttons:
		b.scale = Vector2.ONE
	if _stick_knob != null and _stick_rest != Vector2.ZERO:
		_park_stick()
	var pl := _game_player()
	if is_instance_valid(pl):
		pl.call("_set_mobile_input", Vector2.ZERO)


## The single guarded route to the Game autoload. get_node_or_null keeps --script and headless loads working,
## where the autoload may not be registered.
func _game() -> Node:
	return get_node_or_null("/root/Game")


func _game_player() -> Node:
	var g := _game()
	return g.get("player") as Node if g != null else null


func _game_ui_open() -> bool:
	var g := _game()
	return g != null and g.has_method("is_ui_open") and bool(g.call("is_ui_open"))


func _game_get(prop: StringName) -> Variant:
	var g := _game()
	return g.get(prop) if g != null else null


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_reset_touch_input()


func _exit_tree() -> void:
	var pl := _game_player()
	if is_instance_valid(pl):
		pl.set("_mobile_controls_active", false)
	_reset_touch_input()
	var vp := get_viewport()
	if vp != null and vp.size_changed.is_connected(_layout_touch_controls):
		vp.size_changed.disconnect(_layout_touch_controls)
	var a := _a11y()
	if a != null and a.has_signal("settings_changed") and a.settings_changed.is_connected(_on_a11y_changed):
		a.settings_changed.disconnect(_on_a11y_changed)
