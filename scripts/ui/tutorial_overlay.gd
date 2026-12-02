extends CanvasLayer

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")
const I18N := preload("res://scripts/systems/i18n.gd")

## Contextual Tutorial Overlay.
##
## Replaces the "find the tapes" message with floating hints that point at the
## actual UI/feature the player is interacting with for the first time:
##
##   - First time the player looks at an interactable:
##         a small arrow + "PRESS E" pointing at the [E] prompt
##   - First time the player walks near a door:
##         "PRESS E TO OPEN" near the [E] prompt
##   - [P1-11] The stray VHS-tape hint was removed. Noise, catch cost, throwing and the nights counter are taught
##     by on_first_noise / on_first_catch / on_first_throw / on_nights_shown, and the wording is device-matched.
##   - First time the player opens the flashlight:
##         "F TO TOGGLE — BATTERY DRAINS IF OFF TOO LONG"
##   - First time the player enters a hiding spot:
##         "HOLD STILL — IT WILL PASS"
##   - First time the player runs:
##         "SHIFT TO RUN — DON'T MAKE NOISE"
##
## Each hint shows once, then is recorded in Game.seen_tutorials. After 5 hints
## have been shown the overlay goes silent — the player has learned enough.
##
## ------------------------------------------------------------------
## 7 TUTORIAL ENHANCEMENTS (this file)
## ------------------------------------------------------------------
## 1. Multi-language hints — every prompt is keyed through
##    TranslationManager.t() so the player's selected locale (A11y.locale)
##    controls the visible text. English literal fallbacks are kept for
##    keys that have not yet been translated.
## 2. Visual aids — every hint can be anchored to a target rect on screen
##    via show_hint_at(key, target_rect, category). A small downward-pointing
##    arrow is drawn beneath the bubble and an "indicator arrow" points from
##    the bubble to the target so the player's eye is led to the right UI
##    element.
## 3. Sound cues — every hint triggers a one-shot UI "blip" via a dedicated
##    AudioStreamPlayer, routed through the "SFX" bus at A11y.sfx_volume_db.
##    If no audio asset is registered we synthesize a programmatic beep so
##    the cue is always audible (headless / audio-less environments).
## 4. Hint history — every fired key (and a localized snapshot) is appended
##    to _history: Array. Call get_history() to inspect. UI panels (the
##    accessibility replay menu) read this list when rebuilding the panel.
## 5. Replay specific hint — right_click_history_at(index) replays the hint at
##    index without re-marking it as unseen. The bubble re-appears, the
##    arrow is repositioned, and a soft chime plays. The replay action is
##    also emitted as the `hint_replayed` signal for any UI listening.
## 6. Hint categories — every prompt is assigned to one of four buckets
##    (MOVEMENT / ITEMS / HIDING / LORE) via HINT_CATEGORIES. The bubble
##    shows a small colored pip matching the category so the player learns
##    the colour code at a glance, and filter_by_category() is exposed for
##    any future review UI.
## 7. Hint toasts — short 1.5 s non-blocking tips (show_toast(key)) that
##    don't pause the world, don't steal focus, and auto-dismiss without
##    affecting the main bubble or the "first time only" gating logic.

const TranslationManager = preload("res://scripts/systems/translation_manager.gd")

# Tracks we expose for other systems (main_menu, etc.).
# Values are *translation keys* (ui_tutorial_*); if a key is missing in the
# active locale, TranslationManager falls back to English, then to the key.
const TUTORIAL_PROMPTS := {
	"hiding_spot": "ui_tutorial_hiding_spot",
}

# [P1-11] Hints whose words depend on the device: a pad shows its own button glyph, a phone says "tap" and names
# no key, a keyboard shows the bound key. See _device_text().
const DEVICE_HINTS := ["first_interact", "door_open", "flashlight", "run", "throw"]

# Hard-coded English fallbacks. Used only when the locale file does not contain
# the key — keeps things legible if a translator missed a hint.
const TUTORIAL_FALLBACKS := {
	"hiding_spot": "HOLD STILL — IT WILL PASS",
	"noise": "HE HEARS RUNNING, OPEN DOORS AND THE FLASHLIGHT CLICK — CROUCH TO STAY QUIET",
	"catch": "A CATCH COSTS THE ITEM YOU ARE CARRYING — IT GOES BACK INTO THE HOUSE",
	"nights": "THE NIGHTS COUNTER IS TOP LEFT — HE GETS WORSE WITH EVERY CATCH",
}

# Categories — every hint belongs to exactly one bucket. The bucket drives
# the colour of the category pip drawn next to the bubble and the colour of
# the visual-aid arrow.
enum HintCategory { MOVEMENT, ITEMS, HIDING, LORE }
const HINT_CATEGORIES := {
	"first_interact": HintCategory.ITEMS,
	"door_open": HintCategory.ITEMS,
	"flashlight": HintCategory.ITEMS,
	"hiding_spot": HintCategory.HIDING,
	"run": HintCategory.MOVEMENT,
	"noise": HintCategory.MOVEMENT,
	"catch": HintCategory.ITEMS,
	"throw": HintCategory.HIDING,
	"nights": HintCategory.LORE,
}
const CATEGORY_COLORS := {
	HintCategory.MOVEMENT: Color(0.45, 0.85, 0.55),  # green — go / move
	HintCategory.ITEMS: Color(0.95, 0.85, 0.5),      # gold — pickups / keys
	HintCategory.HIDING: Color(0.55, 0.65, 0.95),    # blue — stealth
	HintCategory.LORE: Color(0.85, 0.55, 0.85),     # violet — story
}
const CATEGORY_NAMES := {
	HintCategory.MOVEMENT: "MOVEMENT",
	HintCategory.ITEMS: "ITEMS",
	HintCategory.HIDING: "HIDING",
	HintCategory.LORE: "LORE",
}

# Signals
signal hint_fired(key: String, category: int)
signal hint_replayed(key: String)
signal toast_shown(key: String, text: String)
signal history_changed()

# Internal state ----------------------------------------------------------
var _root: Control
var _bubble: Control
var _bubble_bg: ColorRect
var _bubble_label: Label
var _bubble_arrow: Polygon2D
var _category_pip: ColorRect
var _category_label: Label

# Visual-aid arrow drawn from the bubble toward the anchored target.
var _indicator_arrow: Polygon2D
var _indicator_target: Rect2 = Rect2()  # last anchored target rect

# Toast container + active toast tweens so we can dismiss on overlap.
var _toast_layer: Control
var _active_toast: Control = null

# Sound cue player. Synthesized waveform lives in _synth_player for the
# fallback beep; if a real cue is loaded at startup it takes over.
var _sfx_player: AudioStreamPlayer
var _synth_player  # AudioStreamGeneratorPlayer (typed Variant to avoid parse coupling)
var _synth_stream: AudioStream

var _current: String = ""
var _show_t: float = 0.0
var _shown_set: Dictionary = {}  # which hints have fired
var _cooldown: float = 0.0
var _enabled: bool = true

# Hint history — newest entry appended to the end. Each entry is a Dictionary:
#   { "key": String, "text": String, "category": int, "time_ms": int }
var _history: Array = []

# We track whether the player has ever held sprint (run hint needs that
# particular trigger — a key press, not just looking at something).
var _player_ran_seen: bool = false
var _player_flashlight_seen: bool = false
var _player_hide_seen: bool = false

# Controls card — the player's first-frame reminder of what the keys do.
# Text is read back from InputMap so a remap in Settings is reflected here
# instead of a stale hardcoded legend.
const CONTROLS_AUTO_HIDE_SEC := 12.0
const CONTROLS_BINDINGS := [
	["Move", "ui_up", "ui_left", "ui_down", "ui_right"],
	["Sprint", "sprint"],
	["Crouch", "crouch"],
	["Jump", "jump"],
	["Interact", "interact"],
	["Flashlight", "flashlight"],
	["Throw", "throw"],
	["Drop", "drop"],
]
var _controls_card: Control = null
var _controls_label: Label = null
var _controls_timer: float = 0.0
var _controls_shown: bool = false


func _ready() -> void:
	# Sit above the world and below intro (intro is 200) so it doesn't fight the cinematic.
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS  # we still want to react during freezes
	# Initialise from Game.seen_tutorials so a fresh run that resumes a save
	# (or any future persistence) still suppresses already-seen hints.
	if typeof(Game) != TYPE_NIL and Game.seen_tutorials != null:
		for t in Game.seen_tutorials:
			_shown_set[t] = true
	_build_ui()
	_build_audio()
	_reload_locale()
	if typeof(A11y) != TYPE_NIL:
		A11y.settings_changed.connect(_on_locale_changed)
	set_process(true)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_bubble = Control.new()
	_bubble.visible = false
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.modulate.a = 0.0
	_root.add_child(_bubble)

	_bubble_bg = ColorRect.new()
	_bubble_bg.color = Color(0, 0, 0, 0.65)
	_bubble_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bubble_bg.offset_left = -180.0
	_bubble_bg.offset_right = 180.0
	_bubble_bg.offset_top = -46.0
	_bubble_bg.offset_bottom = -10.0
	_bubble.add_child(_bubble_bg)

	# Category pip — a small colour square left of the label so the player
	# learns the colour code (green=movement, gold=items, blue=hiding,
	# violet=lore) at a glance.
	_category_pip = ColorRect.new()
	_category_pip.color = CATEGORY_COLORS[HintCategory.ITEMS]
	_category_pip.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_category_pip.offset_left = -174.0
	_category_pip.offset_right = -162.0
	_category_pip.offset_top = -38.0
	_category_pip.offset_bottom = -18.0
	_bubble.add_child(_category_pip)

	_category_label = Label.new()
	_category_label.add_theme_font_size_override("font_size", 10)
	_category_label.add_theme_color_override("font_color", Color(0.7, 0.7, 0.7))
	_category_label.text = I18N.t("ITEMS")
	I18N.style_text(_category_label, I18N.ui_lang(), 10)
	_category_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_category_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_category_label.offset_left = -158.0
	_category_label.offset_right = -130.0
	_category_label.offset_top = -42.0
	_category_label.offset_bottom = -32.0
	_bubble.add_child(_category_label)

	_bubble_label = Label.new()
	_bubble_label.add_theme_font_size_override("font_size", 18)
	I18N.style_text(_bubble_label, I18N.ui_lang(), 18)
	_bubble_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	_bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bubble_label.offset_left = -170.0
	_bubble_label.offset_right = 170.0
	_bubble_label.offset_top = -42.0
	_bubble_label.offset_bottom = -14.0
	_bubble.add_child(_bubble_label)

	# A tiny downward-pointing arrow drawn with a polygon (no assets).
	_bubble_arrow = Polygon2D.new()
	_bubble_arrow.color = Color(0, 0, 0, 0.65)
	_bubble_arrow.polygon = PackedVector2Array([Vector2(-8, 0), Vector2(8, 0), Vector2(0, 12)])
	_bubble.add_child(_bubble_arrow)

	# Visual-aid indicator arrow — drawn on top of everything else, points
	# from the bubble toward the anchored target rect.
	_indicator_arrow = Polygon2D.new()
	_indicator_arrow.visible = false
	_indicator_arrow.color = CATEGORY_COLORS[HintCategory.ITEMS]
	_indicator_arrow.polygon = PackedVector2Array([Vector2(0, 0), Vector2(20, 10), Vector2(0, 20)])
	_root.add_child(_indicator_arrow)

	# Toast layer — independent of the bubble so the two never fight.
	_toast_layer = Control.new()
	_toast_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_layer)

	_build_controls_card()


func _build_controls_card() -> void:
	_controls_card = Panel.new()
	_controls_card.visible = false
	_controls_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_card.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_controls_card.offset_left = -260.0
	_controls_card.offset_right = 260.0
	# Above the dialogue/subtitle band, which owns the bottom-left of the screen;
	# overlapping it made both unreadable at spawn.
	_controls_card.offset_top = -196.0
	_controls_card.offset_bottom = -128.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.62)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.95, 0.85, 0.5, 0.55)
	_controls_card.add_theme_stylebox_override("panel", style)
	_root.add_child(_controls_card)

	_controls_label = Label.new()
	_controls_label.add_theme_font_size_override("font_size", 14)
	_controls_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.8))
	_controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_controls_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controls_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_controls_label.text = _controls_text()
	_controls_card.add_child(_controls_label)


## [P1-11] The device the player is using right now: a pad, a phone (touch) or a keyboard.
enum Device { KEYBOARD, PAD, TOUCH }

func current_device() -> int:
	if Gamepad.using_pad:
		return Device.PAD
	if OS.has_feature("mobile"):
		return Device.TOUCH
	return Device.KEYBOARD


## One action's name on the current device: the pad glyph, the touch word (no key names on a phone), or the bound key.
func _act(action: String, touch_word: String, key_fallback: String) -> String:
	match current_device():
		Device.PAD:
			return Gamepad.glyph(action, key_fallback)
		Device.TOUCH:
			return touch_word
	var label := _key_label_for_action(action)
	return label if label != "" else key_fallback


## Words for the device-matched hints. Each hint names the control the player will actually press.
func _device_text(key: String) -> String:
	var touch := current_device() == Device.TOUCH
	match key:
		"first_interact":
			return "TAP ACTION TO USE IT" if touch else "PRESS %s" % _act("interact", "", "E")
		"door_open":
			return "TAP ACTION TO OPEN" if touch else "PRESS %s TO OPEN" % _act("interact", "", "E")
		"flashlight":
			return ("TAP THE LIGHT BUTTON TO TOGGLE — BATTERY DRAINS IF OFF TOO LONG") if touch \
				else "%s TO TOGGLE — BATTERY DRAINS IF OFF TOO LONG" % _act("flashlight", "", "F")
		"run":
			return "PUSH THE STICK FURTHER TO RUN — DON'T MAKE NOISE" if touch \
				else "%s TO RUN — DON'T MAKE NOISE" % _act("sprint", "", "SHIFT")
		"throw":
			return "THE THROW BUTTON DRAWS HIM AWAY" if touch \
				else "%s TO THROW SOMETHING — IT DRAWS HIM AWAY" % _act("throw", "", "G")
	return String(TUTORIAL_FALLBACKS.get(key, key))


## Build the legend from the live InputMap so remapped keys are shown, not the
## defaults the player no longer uses. On a phone it names no keys at all.
func _controls_text() -> String:
	if current_device() == Device.TOUCH:
		return "MOVE: LEFT SIDE     LOOK: DRAG ANYWHERE     USE: TAP ACTION\nRUN, CROUCH, THROW: THE BUTTONS ON SCREEN"
	var parts: Array[String] = []
	for row in CONTROLS_BINDINGS:
		var names: Array[String] = []
		for action in row.slice(1):
			names.append(_key_label_for_action(action))
		var joined := ", ".join(names)
		if joined == "":
			continue
		parts.append("%s — %s" % [joined, I18N.t(String(row[0]))])
	return "     ".join(parts.slice(0, 4)) + "\n" + "     ".join(parts.slice(4))


func _key_label_for_action(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var physical: int = (event as InputEventKey).physical_keycode
			if physical != 0:
				var label := OS.get_keycode_string(physical)
				if label != "":
					return label
	return ""


func _build_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_sfx_player)
	_synth_stream = RecordedSFX.stream("light_click")
	_synth_player = _sfx_player


func _process(delta: float) -> void:
	if not _enabled:
		return
	if _cooldown > 0.0:
		_cooldown -= delta
	# Controls card: show once when a run actually starts, then retire as soon
	# as the player has clearly got the keys (moved) or after a short grace.
	if not _controls_shown and typeof(Game) != TYPE_NIL and Game != null and Game.player != null:
		_controls_shown = true
		_controls_timer = 0.0
		_controls_label.text = _controls_text()   # [P1-11] the device is known only now
		_controls_card.visible = false
	if _controls_card.visible:
		if Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down").length() > 0.0:
			_controls_card.visible = false
		else:
			_controls_timer -= delta
			if _controls_timer <= 0.0:
				_controls_card.visible = false
	# Detect running / flashlight toggles / hide entry for the special hints.
	# We can read input directly without coupling to player_controller.
	if not _player_ran_seen and not _is_seen("run"):
		if Input.is_action_pressed("sprint"):
			_show("run")
			_player_ran_seen = true
	if not _player_flashlight_seen and not _is_seen("flashlight"):
		if Input.is_action_just_pressed("flashlight"):
			_show("flashlight")
			_player_flashlight_seen = true
	# Hide-spot hint: hide spots call Game.notify_hiding_spot() (we add this).
	if _player_hide_seen and not _is_seen("hiding_spot"):
		_show("hiding_spot")
	# Animate the bubble (gentle bob)
	if _bubble.visible:
		_show_t += delta
		var bob: float = sin(_show_t * 3.0) * 4.0
		_bubble.offset_top = bob
		_bubble.offset_bottom = 36.0 + bob
	# Pulse the visual-aid indicator arrow subtly so it draws the eye.
	if _indicator_arrow.visible:
		var pulse: float = 0.85 + 0.15 * sin(_show_t * 6.0)
		_indicator_arrow.modulate.a = pulse
		_indicator_arrow.scale = Vector2(1.0 + 0.06 * sin(_show_t * 6.0), 1.0 + 0.06 * sin(_show_t * 6.0))


# ----------------------------------------------------------------------------
# Public API — other systems call these when the corresponding first-use event
# happens (looking at an interactable, walking near a door, picking up a tape,
# entering a hiding spot).
# ----------------------------------------------------------------------------
func on_look_at_interactable() -> void:
	_show("first_interact")


func on_look_at_door() -> void:
	_show("door_open")


## [P1-11] Taught when the player first makes a noise, when a catch takes an item, when the nights counter matters, and
## when a thrown object is used. Callers: guest_ai.gd / captive_chapter.gd / the throw code.
func on_first_noise() -> void:
	_show("noise")


func on_first_catch() -> void:
	_show("catch")


func on_first_throw() -> void:
	_show("throw")


func on_nights_shown() -> void:
	_show("nights")


func on_enter_hide_spot() -> void:
	_player_hide_seen = true
	_show("hiding_spot")


## Show a hint anchored to a specific UI rect on screen (visual aid mode).
## Use this overload when you have a target rect for the visual-aid arrow
## (e.g. the [E] prompt that the player should look at).
func show_hint_at(key: String, target_rect: Rect2) -> void:
	_indicator_target = target_rect
	_show(key)
	_redraw_indicator()


## Called by main menu / game manager on a fresh run.
func reset() -> void:
	_shown_set.clear()
	_player_ran_seen = false
	_player_flashlight_seen = false
	_player_hide_seen = false
	if typeof(Game) != TYPE_NIL and Game.seen_tutorials != null:
		for t in Game.seen_tutorials:
			_shown_set[t] = true
	_bubble.visible = false
	_indicator_arrow.visible = false
	_current = ""
	_history.clear()
	history_changed.emit()


func _is_seen(key: String) -> bool:
	return _shown_set.has(key)


# ----------------------------------------------------------------------------
# Multi-language hint resolution.
# ----------------------------------------------------------------------------
func _resolve_text(key: String) -> String:
	if key in DEVICE_HINTS:
		return I18N.t(_device_text(key))
	# 1. TranslationManager (active locale -> English fallback -> key)
	# 2. Hard-coded English literal as final safety net.
	var tkey: String = TUTORIAL_PROMPTS.get(key, "")
	if tkey != "":
		var translated := TranslationManager.t(tkey)
		if translated != "" and translated != "[%s]" % tkey:
			return I18N.t(translated)
	return I18N.t(String(TUTORIAL_FALLBACKS.get(key, key)))


func _reload_locale() -> void:
	# Apply A11y.locale so hints match the player's language.
	if typeof(A11y) != TYPE_NIL and "locale" in A11y:
		TranslationManager.set_locale(A11y.locale)


func _on_locale_changed() -> void:
	_reload_locale()
	# Re-render the active bubble in the new language.
	if _current != "":
		_bubble_label.text = _resolve_text(_current)
		I18N.style_text(_bubble_label, I18N.ui_lang(), 18)
		var cat: int = HINT_CATEGORIES.get(_current, HintCategory.ITEMS)
		_category_pip.color = CATEGORY_COLORS[cat]
		_category_label.text = I18N.t(String(CATEGORY_NAMES[cat]))


# ----------------------------------------------------------------------------
# Hint categories
# ----------------------------------------------------------------------------
func get_category(key: String) -> int:
	return HINT_CATEGORIES.get(key, HintCategory.ITEMS)


func get_category_color(category: int) -> Color:
	return CATEGORY_COLORS.get(category, CATEGORY_COLORS[HintCategory.ITEMS])


## Returns the list of fired hint keys matching a category. Used by review UIs.
func filter_by_category(category: int) -> Array:
	var out: Array = []
	for entry in _history:
		if int(entry.category) == category:
			out.append(entry.key)
	return out


# ----------------------------------------------------------------------------
# Hint history
# ----------------------------------------------------------------------------
func get_history() -> Array:
	return _history.duplicate()


func clear_history() -> void:
	_history.clear()
	history_changed.emit()


## Replay a hint from history without re-marking it as unseen. Right-clicking
## a hint entry in the accessibility review panel calls this.
func right_click_history_at(index: int) -> void:
	if index < 0 or index >= _history.size():
		return
	var entry: Dictionary = _history[index]
	var key: String = entry.key
	if key == "":
		return
	# Pop the hint without affecting _shown_set / Game.seen_tutorials.
	_current = key
	var text := _resolve_text(key)
	_bubble_label.text = text
	var cat: int = HINT_CATEGORIES.get(key, HintCategory.ITEMS)
	_category_pip.color = CATEGORY_COLORS[cat]
	_category_label.text = I18N.t(String(CATEGORY_NAMES[cat]))
	_position_bubble()
	_bubble.visible = true
	var t := create_tween()
	t.tween_property(_bubble, "modulate:a", 1.0, 0.18)
	get_tree().create_timer(4.0).timeout.connect(_maybe_hide)
	_cooldown = 1.0
	_play_hint_sound(cat)
	hint_replayed.emit(key)


## Convenience for right-click on a *key* (no history index needed).
func replay_hint(key: String) -> void:
	for i in _history.size():
		if _history[i].key == key:
			right_click_history_at(i)
			return


# ----------------------------------------------------------------------------
# Hint toasts — short 1.5 s non-blocking tips.
# ----------------------------------------------------------------------------
func show_toast(key: String) -> void:
	var text := _resolve_text(key)
	_dismiss_active_toast()
	var toast := Control.new()
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_left = -200.0
	toast.offset_right = 200.0
	toast.offset_top = 24.0
	toast.offset_bottom = 56.0
	toast.modulate.a = 0.0
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(toast)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	toast.add_child(bg)

	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	I18N.style_text(label, I18N.ui_lang(), 16)
	label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	toast.add_child(label)

	_active_toast = toast
	var t := create_tween()
	t.tween_property(toast, "modulate:a", 1.0, 0.15)
	t.tween_interval(1.2)
	t.tween_property(toast, "modulate:a", 0.0, 0.15)
	t.tween_callback(func() -> void:
		if _active_toast == toast:
			_active_toast = null
		toast.queue_free()
	)
	# Quick, soft cue so the toast is registerable without being intrusive.
	_play_hint_sound(HINT_CATEGORIES.get(key, HintCategory.LORE), -22.0)
	toast_shown.emit(key, text)


func _dismiss_active_toast() -> void:
	if _active_toast != null and is_instance_valid(_active_toast):
		_active_toast.queue_free()
	_active_toast = null


# ----------------------------------------------------------------------------
# Internal — main bubble show / hide
# ----------------------------------------------------------------------------
func _show(key: String) -> void:
	return
	if _is_seen(key):
		return
	# Stop showing after 5 distinct hints — the player has learned enough.
	if _shown_set.size() >= 5:
		return
	if _cooldown > 0.0 and _current != "" and _current != key:
		# Don't spam while another hint is still settling in.
		return
	_current = key
	_shown_set[key] = true
	if typeof(Game) != TYPE_NIL and Game.seen_tutorials != null:
		if key not in Game.seen_tutorials:
			Game.seen_tutorials.append(key)
	var text := _resolve_text(key)
	_bubble_label.text = text
	var cat: int = HINT_CATEGORIES.get(key, HintCategory.ITEMS)
	_category_pip.color = CATEGORY_COLORS[cat]
	_category_label.text = I18N.t(String(CATEGORY_NAMES[cat]))
	_record_history(key, text, cat)
	_position_bubble()
	_redraw_indicator()
	_bubble.visible = true
	_indicator_arrow.color = CATEGORY_COLORS[cat]
	_indicator_arrow.visible = _indicator_target.size.x > 0.0
	var t := create_tween()
	t.tween_property(_bubble, "modulate:a", 1.0, 0.25)
	# Auto-fade after a few seconds.
	get_tree().create_timer(4.0).timeout.connect(_maybe_hide)
	_cooldown = 1.0
	_play_hint_sound(cat)
	hint_fired.emit(key, cat)


func _maybe_hide() -> void:
	if _current == "":
		return
	var t := create_tween()
	t.tween_property(_bubble, "modulate:a", 0.0, 0.5)
	t.tween_property(_indicator_arrow, "modulate:a", 0.0, 0.5)
	t.tween_callback(func() -> void:
		if _current == "":
			_bubble.visible = false
			_indicator_arrow.visible = false
	)
	_current = ""


func _position_bubble() -> void:
	# Anchor the bubble just above the [E] prompt area at ~70% screen height.
	# This is where the player's eye naturally goes when an interactable is in
	# view, so the hint points at the right thing.
	_bubble.anchor_left = 0.5
	_bubble.anchor_right = 0.5
	_bubble.anchor_top = 0.5
	_bubble.anchor_bottom = 0.5
	_bubble.offset_left = -200.0
	_bubble.offset_right = 200.0
	_bubble.offset_top = 80.0
	_bubble.offset_bottom = 116.0
	if _bubble_arrow:
		_bubble_arrow.position = Vector2(200 - 0, 6.0)


# ----------------------------------------------------------------------------
# Visual-aid indicator arrow — drawn from bubble base toward the target rect.
# Re-rendered whenever the bubble moves or the target rect changes.
# ----------------------------------------------------------------------------
func _redraw_indicator() -> void:
	if _indicator_target.size.x <= 0.0 or _indicator_target.size.y <= 0.0:
		_indicator_arrow.visible = false
		return
	# Compute bubble base position in screen pixels.
	var bubble_pos := Vector2(200.0, 116.0 + 12.0)
	# Compute target rect center in screen pixels.
	var target_center := Vector2(
		_indicator_target.position.x + _indicator_target.size.x * 0.5,
		_indicator_target.position.y + _indicator_target.size.y * 0.5
	)
	var dir := (target_center - bubble_pos)
	if dir.length() < 1.0:
		_indicator_arrow.visible = false
		return
	var angle: float = atan2(dir.y, dir.x)
	_indicator_arrow.position = bubble_pos
	_indicator_arrow.rotation = angle
	_indicator_arrow.visible = true
	_indicator_arrow.modulate.a = 1.0


# ----------------------------------------------------------------------------
# Sound cues
# ----------------------------------------------------------------------------
func _play_hint_sound(category: int, extra_db: float = 0.0) -> void:
	# 1. If a registered AudioStream exists for the category, play it.
	# 2. Otherwise fall back to a synthesized beep so the cue is always
	#    audible (headless test runs, audio-less environments).
	var stream: AudioStream = _lookup_hint_stream(category)
	if stream != null and _sfx_player != null:
		_sfx_player.stream = stream
		_sfx_player.volume_db = extra_db
		_sfx_player.play()
		return
	_play_synth_beep(category, extra_db)


func _lookup_hint_stream(category: int) -> AudioStream:
	return RecordedSFX.stream("finger_tap")


func _play_synth_beep(category: int, extra_db: float = 0.0) -> void:
	if _sfx_player != null:
		_sfx_player.stream = RecordedSFX.stream("finger_tap")
		_sfx_player.volume_db = -18.0 + extra_db
		_sfx_player.play()


func _fill_synth_buffer(freq: float, duration: float) -> void:
	# Kept for compatibility. Audio is now a packaged recording.
	return


# ----------------------------------------------------------------------------
# History bookkeeping
# ----------------------------------------------------------------------------
func _record_history(key: String, text: String, category: int) -> void:
	var entry := {
		"key": key,
		"text": text,
		"category": category,
		"time_ms": Time.get_ticks_msec(),
	}
	_history.append(entry)
	history_changed.emit()
