extends Control
## First-run setup (shown once, before the main menu): written language, voice language, subtitles, brightness, then the content
## notice, privacy line and play tips. Stored through the A11y autoload (user://settings.cfg); re-editable in Settings > Language.

const UI := preload("res://scripts/ui/chilla_ui.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const MENU := "res://scenes/ui/main_menu.tscn"

var _page := 0
var _box: VBoxContainer
var _title: Label
var _body: VBoxContainer
var _a11y: Node


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_a11y = get_node_or_null("/root/A11y")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", UI.flat(UI.PANEL, UI.LINE, 2, Vector2(40, 30)))
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	panel.add_child(_box)
	_title = Label.new()
	_box.add_child(_title)
	_box.add_child(UI.divider())
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_box.add_child(_body)
	add_child(UI.scanlines(0.2))
	_show_page(0)


func _put(prop: String, value: Variant) -> void:
	if _a11y != null:
		_a11y.set(prop, value)
		_a11y.mark_dirty()


func _clear() -> void:
	for c in _body.get_children():
		c.queue_free()


func _set_title(text: String) -> void:
	_title.text = I18N.t(text)
	_title.add_theme_color_override("font_color", UI.BONE)
	if I18N.is_ur_ui():
		I18N.style_text(_title, "ur", 34, true)
	else:
		_title.add_theme_font_size_override("font_size", 34)
		var f := UI.font(UI.FONT_TITLE)
		if f != null:
			_title.add_theme_font_override("font", f)


## A row of choice buttons; `labels` are shown as-is (language names stay in their own script).
func _choices(options: Array, on_pick: Callable) -> void:
	for o in options:
		var b := UI.button(String(o[1]), 26)
		b.pressed.connect(func() -> void: on_pick.call(o[0]))
		_body.add_child(b)
	for c in _body.get_children():
		if c is Button:
			(c as Button).grab_focus()
			break


func _hint(text: String) -> void:
	var l := UI.label(text, 16, UI.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(l)


func _show_page(i: int) -> void:
	_page = i
	_clear()
	match i:
		0:
			_page_setup()
		1:
			_page_brightness()
		_:
			_page_notice()


## "Before you begin": language, voices and subtitles on ONE panel, defaults already chosen (English / Off / English).
## Each pick is stored at once in the same A11y fields the three old pages set; Continue only moves on.
func _page_setup() -> void:
	_set_title("BEFORE YOU BEGIN")
	var lang := "ur" if _a11y != null and String(_a11y.get("ui_language")) == "ur" else "en"
	var voices := "off"
	if _a11y != null and bool(_a11y.get("voices_on")):
		voices = String(_a11y.get("voice_language"))
	var subs := "en"
	if _a11y != null and String(_a11y.get("subtitle_language")) in ["en", "ur", "off"]:
		subs = String(_a11y.get("subtitle_language"))
	if voices == "off" and subs == "off":
		subs = "en"   # silent characters: their words must show
	_put("ui_language", lang)
	_put("voices_on", voices != "off")
	_put("voice_language", voices if voices != "off" else lang)
	_put("subtitle_language", subs)
	_choice_row("LANGUAGE", [["en", "English"], ["ur", "اردو"]], lang, func(v: String) -> void:
		_put("ui_language", v)
		if voices == "off":
			_put("voice_language", v)
		_show_page(0))
	_choice_row("VOICES", [["off", I18N.t("Off (recommended)")], ["en", I18N.t("English voices")], ["ur", "اردو آوازیں"]], voices, func(v: String) -> void:
		_put("voices_on", v != "off")
		if v != "off":
			_put("voice_language", v)
		elif subs == "off":
			_put("subtitle_language", "en")
		_show_page(0))
	var sub_opts: Array = [["en", "English"], ["ur", "اردو"]]
	if voices != "off":
		sub_opts.append(["off", I18N.t("Off")])
	_choice_row("Subtitles" if voices != "off" else "DIALOGUE TEXT", sub_opts, subs, func(v: String) -> void:
		_put("subtitle_language", v)
		_show_page(0))
	_hint("Off is how the game is meant to be played: the characters stay silent and their words type out on screen.")
	_hint("You can change this any time in Settings > Language.")
	var go := UI.button("CONTINUE ", 26, false)
	go.pressed.connect(func() -> void: _show_page(1))
	_body.add_child(go)
	go.grab_focus()


## One captioned row of choice chips. The chosen chip is bone on a blood-tinted plate; the others stay clearly readable
## (bone at about 75%), never the dim grey of a disabled control.
func _choice_row(caption: String, options: Array, current: String, on_pick: Callable) -> void:
	_body.add_child(UI.label(caption.strip_edges(), 15, UI.BLOOD_HI))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	for o in options:
		var on: bool = String(o[0]) == current
		var b := UI.button(String(o[1]), 22, false)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_color_override("font_color", UI.BONE if on else Color(UI.BONE, 0.75))
		b.add_theme_color_override("font_hover_color", UI.BONE)
		b.add_theme_color_override("font_focus_color", UI.BONE)
		b.add_theme_stylebox_override("normal", UI.flat(Color(UI.BLOOD, 0.30) if on else Color(0, 0, 0, 0), UI.BLOOD_HI if on else UI.LINE, 1, Vector2(14, 9)))
		b.pressed.connect(on_pick.bind(String(o[0])))
		row.add_child(b)


func _page_brightness() -> void:
	_set_title("SET THE BRIGHTNESS")
	_hint("Raise it until the mark on the right is barely visible, and the left one is not.")
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	_body.add_child(row)
	var left := ColorRect.new()
	var right := ColorRect.new()
	for r in [left, right]:
		r.custom_minimum_size = Vector2(150, 150)
		row.add_child(r)
	var apply := func(v: float) -> void:
		left.color = Color(0.012 * v, 0.012 * v, 0.014 * v)    # must stay invisible against black
		right.color = Color(0.07 * v, 0.07 * v, 0.075 * v)     # should be just visible
	var cur := 1.0
	if _a11y != null and _a11y.get("brightness") != null:
		cur = float(_a11y.get("brightness"))
	apply.call(cur)
	var slider := HSlider.new()
	slider.min_value = 0.5
	slider.max_value = 1.5
	slider.step = 0.02
	slider.value = cur
	slider.custom_minimum_size = Vector2(420, 28)
	slider.add_theme_stylebox_override("slider", UI.flat(UI.LINE, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	slider.add_theme_stylebox_override("grabber_area", UI.flat(UI.BLOOD, Color(0, 0, 0, 0), 0, Vector2(0, 2)))
	slider.value_changed.connect(func(v: float) -> void:
		apply.call(v)
		_put("brightness", v))
	_body.add_child(slider)
	var go := UI.button("CONTINUE ", 24, false)
	go.pressed.connect(func() -> void: _show_page(2))
	_body.add_child(go)
	go.grab_focus()


func _page_notice() -> void:
	_set_title("BEFORE YOU PLAY")
	for k in ["This game contains horror themes, sudden loud sounds, flashing lights and blood.",
			"Your progress and settings are stored on this device only. Nothing is sent anywhere.",
			"Tip: play in the dark with headphones. Take breaks. Safety options (less gore, fewer jump scares, less flashing) are in Settings > Access."]:
		var l := UI.label(k, 18, UI.BONE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(660, 0)
		_body.add_child(l)
	var go := UI.button("CONTINUE ", 26, false)
	go.pressed.connect(_finish)
	_body.add_child(go)
	go.grab_focus()


func _finish() -> void:
	_put("first_run_done", true)
	if _a11y != null:
		_a11y.flush()
	preload("res://scripts/ui/loading_screen.gd").go(get_tree(), MENU)
