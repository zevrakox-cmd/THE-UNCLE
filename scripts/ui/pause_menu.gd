extends Control
## Pause menu (2026-11-12). An original survival-horror pause screen: the frozen frame behind is blurred, drained of
## colour and darkened; a serif title, the current objective, and a short left-aligned list. A fine red line marks the
## selection; moving makes a soft recorded tick, confirming a muffled thud. Keyboard, gamepad and touch.
## Built by Game._build_pause_menu(); shown/hidden by Game._toggle_pause() (this node is Game._pause_panel).

const UI := preload("res://scripts/ui/chilla_ui.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const MC := preload("res://scripts/ui/mobile_controls.gd")
const PromptBar := preload("res://scripts/ui/prompt_bar.gd")   # P1-05
const Router := preload("res://scripts/ui/screen_router.gd")   # P1-05: Settings opens and closes through it
const NotesArchive := preload("res://scripts/ui/notes_archive.gd")   # P2-06: NOTES re-reads the notes found so far
## P1-05: the context line for each item (keys are the item labels above).
const PAUSE_CONTEXT := {
	"RESUME": "Back to the house. The night keeps moving.",
	"SETTINGS": "Sound, light, controls and comfort options.",
	"NOTES": "Notes you have found, to read again.",
	"LOAD LAST CHECKPOINT": "Go back to your last saved stage. Progress since then is lost.",
	"QUIT TO TITLE": "Leave the night. Progress since the last checkpoint is lost.",
}
const TICK := "res://assets/audio/sfx/impacts/impactGeneric_light_00%d.ogg"
const CONFIRM := "res://assets/audio/sfx/impacts/impactSoft_heavy_00%d.ogg"


var _column: VBoxContainer
var _buttons: Array[Button] = []
var _markers: Dictionary = {}
var _objective: Label
var _player: AudioStreamPlayer
var _veil: ColorRect
var _hint: Label
var _place: Label
var _title: Label
var _side: TextureRect
var _grad: GradientTexture2D
var _item_keys: Array[String] = []
var _built_lang := ""
var _dp := 1.0
var _context: Label
var _prompt: PromptBar
var _router = Router.new()   # the screens this menu opens (Settings); Back closes the top one
var _settings_ref: Control = null
var _notes_ref: Control = null


func _ready() -> void:
	name = "PauseMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	# dark veil over the frozen frame, heavier on the left where the text sits (a screen-texture blur shader drew
	# nothing in the Compatibility renderer, so this is a plain, reliable gradient)
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.0, 0.0, 0.0, 0.55)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	_veil = veil
	var grad := Gradient.new()
	grad.set_color(0, Color(0.0, 0.0, 0.0, 0.85))
	grad.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	var side := TextureRect.new()
	side.texture = gt
	side.stretch_mode = TextureRect.STRETCH_SCALE
	side.anchor_bottom = 1.0
	side.anchor_right = 0.62
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	_side = side
	_grad = gt

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 64)
	margin.add_theme_constant_override("margin_bottom", 48)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 6)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_column)

	var place := UI.label(I18N.t("12 BRIAR LANE"), 13, UI.BLOOD_HI)
	_column.add_child(place)
	_place = place
	var title := UI.label(I18N.t("PAUSED"), 58, UI.BONE, true)
	_column.add_child(title)
	_title = title
	var rule := ColorRect.new()
	rule.color = Color(UI.BONE, 0.35)
	rule.custom_minimum_size = Vector2(320, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(rule)
	_objective = UI.label("", 15, UI.DIM)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective.custom_minimum_size = Vector2(420, 0)
	_objective.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_column.add_child(_objective)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 34)
	_column.add_child(gap)

	_add_item("RESUME", func() -> void: _game().call("_toggle_pause"))
	_add_item("SETTINGS", _open_settings)
	_add_item("NOTES", _open_notes)   # P2-06: index 2 (the opener for focus when the archive closes)
	_add_item("LOAD LAST CHECKPOINT", _load_checkpoint)
	_add_item("QUIT TO TITLE", func() -> void: _game().call("_quit_to_title"))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_column.add_child(spacer)
	# P1-05: the context line for the focused item, then the device-aware prompt bar (hidden on phones)
	_context = UI.label("", 15, Color(UI.BONE, 0.86))
	_context.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_context.custom_minimum_size.x = 420.0
	_column.add_child(_context)
	_prompt = PromptBar.new()
	_prompt.set_verbs([
		{"action": "ui_accept", "key": "Enter", "text": "Choose"},
		{"action": "ui_cancel", "key": "Esc", "text": "Resume"},
	])
	_column.add_child(_prompt)
	var hint := UI.label(I18N.t("Esc  Resume"), 12, Color(UI.DIM, 0.8))
	_column.add_child(hint)
	_hint = hint

	_player = AudioStreamPlayer.new()
	_player.bus = "SFX"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)
	visibility_changed.connect(_on_shown)
	get_viewport().size_changed.connect(_apply_phone_metrics)
	_built_lang = I18N.ui_lang()
	_apply_phone_metrics()


## The panel is built once at startup; a language change in Settings must not leave
## English buttons over an Urdu HUD the next time the player pauses.
func _apply_language() -> void:
	var lang := I18N.ui_lang()
	layout_direction = Control.LAYOUT_DIRECTION_RTL if lang == "ur" else Control.LAYOUT_DIRECTION_LTR
	# the reading column swaps sides in RTL, so the heavy veil edge must swap with it
	if lang == "ur":
		_side.anchor_left = 0.38
		_side.anchor_right = 1.0
		_grad.fill_from = Vector2(1, 0)
		_grad.fill_to = Vector2(0, 0)
	else:
		_side.anchor_left = 0.0
		_side.anchor_right = 0.62
		_grad.fill_from = Vector2(0, 0)
		_grad.fill_to = Vector2(1, 0)
	if lang == _built_lang:
		return
	_built_lang = lang
	_place.text = I18N.t("12 BRIAR LANE")
	I18N.style_text(_place, lang, 13)
	_title.text = I18N.t("PAUSED")
	I18N.style_text(_title, lang, int(58 * 0.62) if lang == "ur" else 58, true)
	for i in _buttons.size():
		var b := _buttons[i]
		b.text = I18N.t(_item_keys[i])
		if lang == "ur":
			I18N.style_text(b, lang, int(24 * 0.84))
		else:
			b.remove_theme_font_override("font")
			var f := UI.font(UI.FONT_UI)
			if f != null:
				b.add_theme_font_override("font", f)
			b.add_theme_font_size_override("font_size", 24)
	I18N.style_text(_hint, lang, 15 if _dp > 1.01 else 12)
	I18N.style_text(_context, lang, 15)


## Phone rows must clear 48 dp, not 44 px: on a 420 dpi phone one viewport unit is
## ~0.57 dp, so pixel-sized rows shrink to half a touch target.
func _apply_phone_metrics() -> void:
	if not is_inside_tree():
		return
	_dp = minf(MC.dp_scale(get_viewport().get_visible_rect().size, bool(get_meta("qa_touch", false))), 1.2)   # menus: capped like Settings
	var phone := _dp > 1.01
	_veil.color = Color(0.0, 0.0, 0.0, 0.78 if phone else 0.55)
	for b in _buttons:
		b.custom_minimum_size = Vector2(360, maxf(44.0, 48.0 * _dp))
	_hint.text = I18N.t("Tap an action to continue") if phone else I18N.t("Esc  Resume")
	_hint.add_theme_font_size_override("font_size", 15 if phone else 12)
	_hint.visible = phone   # on PC the prompt bar says "Esc Resume"; the phone has no keys, so the touch line stays


func _game() -> Node:
	return get_node_or_null("/root/Game")


var _shown_at := -100000
var _quit_armed_at := -100000

func _add_item(text: String, action: Callable) -> void:
	_item_keys.append(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marker := ColorRect.new()
	marker.color = UI.BLOOD_HI
	marker.custom_minimum_size = Vector2(26, 2)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.modulate.a = 0.0
	row.add_child(marker)
	var b := UI.button(I18N.t(text), 24)
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.custom_minimum_size = Vector2(360, maxf(44.0, 48.0 * _dp))   # touch-sized, dp-aware
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # Urdu rows wrap instead of clipping
	b.add_theme_color_override("font_color", UI.BONE)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - _shown_at < 400:
			return   # the touch that opened the menu never presses an item in it
		if text == "QUIT TO TITLE" and Time.get_ticks_msec() - _quit_armed_at > 2500:
			_quit_armed_at = Time.get_ticks_msec()   # first tap arms it: progress since the last save would be lost
			b.text = I18N.t("TAP AGAIN TO QUIT")
			get_tree().create_timer(2.5, true, false, true).timeout.connect(func() -> void:
				if is_instance_valid(b):
					b.text = I18N.t(text))
			return
		_sound(CONFIRM, -16.0, 0.8)
		action.call())
	b.focus_entered.connect(_select.bind(b))
	b.focus_entered.connect(_show_context.bind(text))
	b.mouse_entered.connect(_show_context.bind(text))
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	row.add_child(b)
	_column.add_child(row)
	_buttons.append(b)
	_markers[b] = marker


func _select(b: Button) -> void:
	for other in _buttons:
		var on := other == b
		var m: ColorRect = _markers[other]
		var tw := create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(m, "modulate:a", 1.0 if on else 0.0, 0.12)
		tw.tween_property(other, "modulate", Color(1, 1, 1, 1) if on else Color(0.8, 0.78, 0.75, 1), 0.12)
	_sound(TICK, -24.0, 1.5)


func _show_context(key: String) -> void:
	if _context != null:
		_context.text = I18N.t(String(PAUSE_CONTEXT.get(key, "")))


func _sound(path_fmt: String, db: float, pitch: float) -> void:
	var path := path_fmt % (randi() % 5)
	if not ResourceLoader.exists(path):
		return
	_player.stream = load(path)
	_player.volume_db = db
	_player.pitch_scale = pitch
	_player.play()


func _on_shown() -> void:
	var d := get_tree().get_first_node_in_group("story_director")
	# the story's objective HUD sits in the same corner: hide it while paused (the objective is shown here instead)
	if d != null:
		var oc: Variant = d.get("_obj_container")
		if oc is CanvasItem:
			(oc as CanvasItem).visible = not visible
	if not visible:
		return
	_shown_at = Time.get_ticks_msec()
	_quit_armed_at = -100000
	_apply_language()
	_apply_phone_metrics()
	_column.visible = true
	var obj := String(d.get("_objective_source")) if d != null and d.get("_objective_source") != null else ""
	_objective.text = I18N.t(obj) if obj != "" else ""
	_objective.visible = obj != ""
	if not _buttons.is_empty():
		_buttons[0].call_deferred("grab_focus")


func _open_settings() -> void:
	var g := _game()
	if g == null:
		return
	_column.visible = false   # never draw the list under the settings panel
	g.call("_open_settings")
	var sp: Node = g.get("_settings_panel")
	if sp is Control and sp.has_signal("closed"):
		if not sp.is_connected("closed", _on_settings_closed):
			sp.connect("closed", _on_settings_closed)
		_settings_ref = sp as Control
		# Esc and the pad's B in Settings now go through this menu's router, not straight to close_menu
		sp.set("back_handler", Callable(self, "back"))
		var opener: Control = _buttons[1] if _buttons.size() > 1 else null
		_router.push(_settings_ref, opener, Callable(sp, "close_menu"))


## P2-06: the Notes archive, pushed through this menu's router like Settings. Back (or Esc) pops it, and the list returns.
func _open_notes() -> void:
	if _notes_ref == null:
		_notes_ref = NotesArchive.new()
		add_child(_notes_ref)
		_notes_ref.back_requested.connect(_router.back)
		_notes_ref.closed.connect(_on_notes_closed)
	_column.visible = false
	var opener: Control = _buttons[2] if _buttons.size() > 2 else null
	_router.push(_notes_ref, opener, Callable(_notes_ref, "close_menu"))
	_notes_ref.call_deferred("focus_list")


func _on_notes_closed() -> void:
	_column.visible = true
	if _buttons.size() > 2:
		_buttons[2].grab_focus()


func _on_settings_closed() -> void:
	if _settings_ref != null:
		_router.forget(_settings_ref)   # closed from its own BACK or DONE button: drop it from the stack
		if is_instance_valid(_settings_ref):
			_settings_ref.set("back_handler", Callable())
		_settings_ref = null
	_column.visible = true
	if _buttons.size() > 1:
		_buttons[1].grab_focus()


## The pause menu's Back (P1-05): closes the top screen this menu opened through its router. Returns false when
## nothing is open here, so the caller goes on to resume the game (P0-08 pause logic is unchanged).
func back() -> bool:
	return _router.back()


## Same as the main menu's CONTINUE: reload the house from the story checkpoint (slot 0).
func _load_checkpoint() -> void:
	var saves := preload("res://scripts/systems/save_manager.gd")
	if not (saves.read_slot(0) is Dictionary):
		return
	var g := _game()
	get_tree().paused = false
	if g != null:
		g.set("_is_paused", false)
		visible = false
		if g.has_method("reset_run"):
			g.call("reset_run")
		g.set("pending_load_slot", 0)
	var n := get_node_or_null("/root/Night")
	if n != null and n.has_method("reset_night"):
		n.call("reset_night")
	preload("res://scripts/ui/loading_screen.gd").go(get_tree(), "res://scenes/environment/house.tscn")
