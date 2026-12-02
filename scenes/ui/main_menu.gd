extends Control
## THE UNCLE — main menu (Chilla-style rebuild; replaces the 3D diorama menu).
## Real house backdrop or a quiet fallback plate, a left action column, and overlays for
## difficulty, credits and quit. Public behaviour kept from the old menu: Btn_new_game / Btn_continue / Btn_settings /
## Btn_credits / Btn_quit node names, New Game -> difficulty -> intro cinematic, Continue -> house scene.

const UI := preload("res://scripts/ui/chilla_ui.gd")
const Saves := preload("res://scripts/systems/save_manager.gd")
const ModalFocus := preload("res://scripts/ui/modal_focus_navigation.gd")
const Story := preload("res://scripts/systems/story_quest_director.gd")
const HOUSE_SCENE := "res://scenes/environment/house.tscn"
const SETTINGS_SCRIPT := "res://scripts/ui/settings_menu.gd"
const PromptBar := preload("res://scripts/ui/prompt_bar.gd")          # P1-05
const Router := preload("res://scripts/ui/screen_router.gd")          # P1-05: one Back path
const PhotoSafety := preload("res://scripts/ui/photo_safety_screen.gd")   # P1-17
## P1-05: one line per focused item, in the reading language. Keys are the button ids.
const CONTEXT := {
	"new_game": "Choose a night and enter the house.",
	"continue": "Pick up from your last checkpoint.",
	"settings": "Sound, light, controls and comfort options.",
	"credits": "The people who made the house.",
	"endings": "The endings you have found so far.",
	"quit": "Leave the house. Your last checkpoint is kept.",
}
const CONTEXT_NO_SAVE := "No save yet. Start a new night first."
const MUSIC := "res://assets/audio/music/menu_theme.tres"
const TITLE_LIGHT := Color("#eddfc6")
const TITLE_SECONDARY := Color("#c5bdac")
const TITLE_ALERT := Color("#e8a498")
const TITLE_MUTED := Color("#9d9282")
const TITLE_SURFACE := Color("#191614")
const TITLE_PRIMARY := Color("#57251f")
const TITLE_FOCUS := Color("#eca496")
const DIFFICULTIES := [
	["practice", "Practice", "Uncle Nadeem is away. Explore freely."],
	["normal", "Normal", "Standard hearing and patrol patterns."],
	["hard", "Hard", "Heightened senses. Faster footstep alert."],
	["nightmare", "Nightmare", "Relentless pursuit in heavy dark."],
]

var _difficulty: String = "normal"
var _art: Control
var _diorama: Control
var _column: VBoxContainer
var _window_light: ColorRect
var _overlay_setup: Control
var _setup_center: CenterContainer
var _setup_rows: Array = []
var _skip_drive_btn: Button = null   # P1-15: shown only after a finished game
var _skip_drive := false
var _setup_focus_modes: Dictionary = {}
var _setup_opener := "Btn_new_game"
var _voice_labels: Dictionary = {}
var _overlay_credits: Control
var _overlay_endings: Control
var _endings_panel: PanelContainer
var _endings_scroll: ScrollContainer
var _endings_flow: HFlowContainer
var _overlay_quit: Control
var _settings: Control
var _transitioning: bool = false
var _fade: ColorRect
var _music: AudioStreamPlayer
var _storm: Control = null
var _diff_buttons: Dictionary = {}
var _menu_language := ""
var _menu_layout: MarginContainer
var _window_flicker: Tween
var _menu_title: Label
var _menu_footer: Array[Control] = []
var _menu_gap: Control
var _router = Router.new()   # every overlay and the settings screen open through it
var _context: Label
var _prompt: PromptBar


func _ready() -> void:
	_menu_language = UI.I18N.ui_lang()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	UI.apply_video()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Live 3D background: the real house at night (scripts/ui/menu_house_diorama.gd); the flat key art below is only the fallback.
	if _title_mobile():
		# Phones: an aspect-cover still of the same room. Loading the live house for this screen froze low-end phones and kept a
		# second copy of the house in memory while the game loaded.
		_diorama = _phone_backdrop()
	else:
		_diorama = (load("res://scripts/ui/menu_house_diorama.gd") as GDScript).new() as Control
	add_child(_diorama)
	# the storm over the house: rain, lightning, thunder (scripts/ui/menu_storm.gd)
	_storm = (load("res://scripts/ui/menu_storm.gd") as GDScript).new() as Control
	_storm.set_meta("interior_backdrop", _diorama.has_meta("phone_backdrop") or bool(_diorama.get("ok")))
	add_child(_storm)
	_art = Control.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_build_column()
	_build_overlays()
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.z_index = 500
	add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 1.2)
	MadeInPakistan.splash(self)   # the launch card (once per launch)
	resized.connect(_draw_art)
	resized.connect(_fit_menu)
	resized.connect(_fit_endings)
	_draw_art()
	_fit_menu()
	_start_music()
	var first := _column.get_node_or_null("Btn_new_game") as Button
	if first != null:
		first.grab_focus()
	# P1-17: the photosensitivity and brightness check, once, on the first visit to the title
	var a11y := get_node_or_null("/root/A11y")
	if a11y != null and not bool(a11y.get("photo_safety_seen")):
		_show_photo_check()


# ---- key art ----------------------------------------------------------------------------------------------------
func _poly(points: PackedVector2Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	_art.add_child(p)
	return p


func _circle(center: Vector2, r: float, color: Color, steps: int = 28) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return _poly(pts, color)


func _draw_art() -> void:
	if _diorama != null and (_diorama.has_meta("phone_backdrop") or bool(_diorama.get("ok"))):
		_draw_left_shade()
		return
	if _window_flicker != null and _window_flicker.is_valid():
		_window_flicker.kill()
	for c in _art.get_children():
		c.queue_free()
	var sz := size
	if sz.x < 100.0 or sz.y < 100.0:
		return
	# sky: a smooth night gradient, darkest at the top
	var sky_grad := Gradient.new()
	sky_grad.set_color(0, Color(0.012, 0.016, 0.034))
	sky_grad.set_color(1, Color(0.060, 0.074, 0.125))
	var sky_tex := GradientTexture2D.new()
	sky_tex.gradient = sky_grad
	sky_tex.fill_from = Vector2(0, 0)
	sky_tex.fill_to = Vector2(0, 1)
	sky_tex.width = 4
	sky_tex.height = 256
	var sky := TextureRect.new()
	sky.texture = sky_tex
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.position = Vector2.ZERO
	sky.size = Vector2(sz.x, sz.y * 0.62 + 2)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(sky)
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in 90:
		var s := ColorRect.new()
		var big := rng.randf() < 0.12
		s.size = Vector2(3, 3) if big else Vector2(2, 2)
		s.position = Vector2(rng.randf() * sz.x, rng.randf() * sz.y * 0.55)
		s.color = Color(0.9, 0.92, 1.0, rng.randf_range(0.35, 0.95))
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.add_child(s)
	# moon with a stepped halo
	var moon := Vector2(sz.x * 0.74, sz.y * 0.22)
	var mr := minf(sz.x, sz.y) * 0.075
	_circle(moon, mr * 2.6, Color(0.5, 0.58, 0.8, 0.06))
	_circle(moon, mr * 1.8, Color(0.55, 0.62, 0.85, 0.09))
	_circle(moon, mr * 1.3, Color(0.7, 0.76, 0.92, 0.14))
	_circle(moon, mr, Color(0.93, 0.94, 0.88))
	_circle(moon + Vector2(-mr * 0.3, -mr * 0.1), mr * 0.22, Color(0.78, 0.8, 0.76))
	_circle(moon + Vector2(mr * 0.35, mr * 0.3), mr * 0.16, Color(0.8, 0.82, 0.78))
	# ground + fog band
	var ground_y := sz.y * 0.72
	var g := ColorRect.new()
	g.color = Color(0.008, 0.009, 0.012)
	g.position = Vector2(0, ground_y)
	g.size = Vector2(sz.x, sz.y - ground_y)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(g)
	# the house (flat silhouette, two storeys, steep roof, one lit window)
	var hx := sz.x * 0.62
	var hw := sz.x * 0.26
	var hh := sz.y * 0.30
	var body := Color(0.018, 0.018, 0.026)
	_poly(PackedVector2Array([Vector2(hx, ground_y), Vector2(hx + hw, ground_y), Vector2(hx + hw, ground_y - hh), Vector2(hx, ground_y - hh)]), body)
	_poly(PackedVector2Array([Vector2(hx - hw * 0.05, ground_y - hh), Vector2(hx + hw * 1.05, ground_y - hh), Vector2(hx + hw * 0.5, ground_y - hh - hh * 0.62)]), Color(0.012, 0.012, 0.018))
	_poly(PackedVector2Array([Vector2(hx + hw * 0.78, ground_y - hh - hh * 0.2), Vector2(hx + hw * 0.9, ground_y - hh - hh * 0.2), Vector2(hx + hw * 0.9, ground_y - hh - hh * 0.55), Vector2(hx + hw * 0.78, ground_y - hh - hh * 0.55)]), body)  # chimney
	# windows (dark) and the lit one
	for wx in [0.14, 0.58]:
		for wy in [0.18, 0.58]:
			var w := ColorRect.new()
			w.color = Color(0.03, 0.035, 0.05)
			w.position = Vector2(hx + hw * wx, ground_y - hh + hh * wy - hh * 0.15)
			w.size = Vector2(hw * 0.2, hh * 0.22)
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_art.add_child(w)
	_window_light = ColorRect.new()
	_window_light.color = Color(0.95, 0.72, 0.28)
	_window_light.position = Vector2(hx + hw * 0.36, ground_y - hh * 0.68)
	_window_light.size = Vector2(hw * 0.2, hh * 0.22)
	_window_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(_window_light)
	var door := ColorRect.new()
	door.color = Color(0.01, 0.01, 0.014)
	door.position = Vector2(hx + hw * 0.4, ground_y - hh * 0.32)
	door.size = Vector2(hw * 0.14, hh * 0.32)
	door.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(door)
	# bare trees
	for tx in [sz.x * 0.52, sz.x * 0.93, sz.x * 0.40]:
		var th := sz.y * rng.randf_range(0.22, 0.34)
		var tc := Color(0.006, 0.006, 0.01)
		_poly(PackedVector2Array([Vector2(tx - 5, ground_y), Vector2(tx + 5, ground_y), Vector2(tx + 3, ground_y - th), Vector2(tx - 3, ground_y - th)]), tc)
		for b in 5:
			var by := ground_y - th * rng.randf_range(0.35, 0.95)
			var dir := -1.0 if b % 2 == 0 else 1.0
			var bl := th * rng.randf_range(0.25, 0.45)
			_poly(PackedVector2Array([Vector2(tx, by), Vector2(tx + dir * bl, by - bl * 0.5), Vector2(tx + dir * bl, by - bl * 0.5 + 4), Vector2(tx, by + 5)]), tc)
	# fence + low fog
	for i in int(sz.x / 28.0):
		var f := ColorRect.new()
		f.color = Color(0.01, 0.01, 0.014)
		f.position = Vector2(float(i) * 28.0 + sz.x * 0.45, ground_y - 22)
		f.size = Vector2(5, 30)
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.add_child(f)
	var fog := ColorRect.new()
	fog.color = Color(0.1, 0.12, 0.18, 0.18)
	fog.position = Vector2(0, ground_y - sz.y * 0.05)
	fog.size = Vector2(sz.x, sz.y * 0.09)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(fog)
	# left shade so the buttons stay readable
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.size = Vector2(sz.x * 0.46, sz.y)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(shade)
	_flicker_window()


## Dark gradient on the left so the button column stays readable over the live 3D house.
func _draw_left_shade() -> void:
	for c in _art.get_children():
		c.queue_free()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.01, 0.01, 0.014, 0.92), Color(0.01, 0.01, 0.014, 0.55), Color(0.01, 0.01, 0.014, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0.5)
	gt.fill_to = Vector2(1, 0.5)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.anchor_right = 0.62
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(tr)
	var vg := Gradient.new()
	vg.colors = PackedColorArray([Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.93)])
	vg.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var vt := GradientTexture2D.new()
	vt.gradient = vg
	vt.fill = GradientTexture2D.FILL_RADIAL
	vt.fill_from = Vector2(0.62, 0.45)
	vt.fill_to = Vector2(1.25, 1.05)
	var vig := TextureRect.new()
	vig.texture = vt
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(vig)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.01, 0.22)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(dim)
	if not A11y.reduce_flashing:
		var tw := dim.create_tween().set_loops()
		tw.tween_property(dim, "color:a", 0.34, 3.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(dim, "color:a", 0.18, 4.4).set_trans(Tween.TRANS_SINE)


func _flicker_window() -> void:
	if _window_light == null or not is_instance_valid(_window_light):
		return
	if A11y.reduce_flashing:
		return
	var tw := create_tween().set_loops()
	_window_flicker = tw
	tw.tween_interval(randf_range(1.5, 4.0))
	tw.tween_property(_window_light, "color:a", 0.25, 0.05)
	tw.tween_property(_window_light, "color:a", 1.0, 0.07)
	tw.tween_property(_window_light, "color:a", 0.45, 0.04)
	tw.tween_property(_window_light, "color:a", 1.0, 0.1)


# ---- left column ------------------------------------------------------------------------------------------------
func _build_column() -> void:
	var margin := MarginContainer.new()
	_menu_layout = margin
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 64)
	margin.add_theme_constant_override("margin_bottom", 48)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)
	_menu_footer.clear()
	var title := UI.label("THE UNCLE", 84, TITLE_LIGHT, true)
	_menu_title = title
	col.add_child(title)
	col.add_child(UI.label("12 BRIAR LANE  ·  CHAPTER 1", 20, Color("#a8473a"), true))
	var gap := Control.new()
	_menu_gap = gap
	gap.custom_minimum_size = Vector2(0, 56)
	col.add_child(gap)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 2)
	_column.custom_minimum_size = Vector2(360, 0)
	col.add_child(_column)
	_menu_button("new_game", "NEW GAME", _on_new_game)
	var cont := _menu_button("continue", "CONTINUE", _on_continue)
	cont.disabled = not (Saves.read_slot(0) is Dictionary)
	_menu_button("settings", "SETTINGS", _on_settings)
	_menu_button("credits", "CREDITS", _on_credits)
	var found := _found_endings()
	if not found.is_empty():
		var endings := _menu_button("endings", "ENDINGS %d/5", _on_endings)
		endings.text = UI.I18N.tf("ENDINGS %d/5", [found.size()])
	_menu_button("quit", "QUIT", _on_quit)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)
	# P1-05: the context line for the focused item, then the device-aware prompt bar (hidden on phones)
	_context = UI.label("", 16, TITLE_SECONDARY)
	_context.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_context.custom_minimum_size.x = 380.0
	col.add_child(_context)
	_prompt = PromptBar.new()
	_prompt.set_verbs([
		{"action": "menu_change", "key": "↑ ↓", "text": "Move"},
		{"action": "ui_accept", "key": "Enter", "text": "Choose"},
	])
	col.add_child(_prompt)
	var hint := UI.label("Headphones recommended. Play in the dark.", 16, TITLE_SECONDARY)
	col.add_child(hint)
	var by := UI.label("A game by ABDUL MUEED LASHARY   ·   v" + str(ProjectSettings.get_setting("application/config/version", "1.0")), 14, TITLE_MUTED)
	col.add_child(by)
	var origin := MadeInPakistan.badge(16.0)
	col.add_child(origin)
	_menu_footer.assign([hint, by, origin])
	for item in _menu_footer:
		item.modulate.a = 0.55
	_show_context("new_game")   # the first item starts focused, so its line is the opening line
	_fit_menu()

func _title_mobile() -> bool:
	# phones; debug PC runs with `as_mobile` get the same path (graphics_settings.is_mobile)
	return bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile"))


func _title_safe_view() -> Rect2:
	var full := get_viewport_rect()
	if not _title_mobile():
		return full
	var display_safe := DisplayServer.get_display_safe_area()
	if not display_safe.has_area():
		return full
	var viewport_safe := get_viewport().get_screen_transform().affine_inverse() * Rect2(display_safe)
	var usable := full.intersection(viewport_safe)
	return usable if usable.has_area() else full


func _fit_menu() -> void:
	if _menu_layout == null or _menu_title == null or _column == null:
		return
	var full := get_viewport_rect()
	var safe := _title_safe_view()
	var mobile := _title_mobile()
	var compact := safe.size.y < 680.0
	var hide_footer := mobile and safe.size.y < 610.0
	var pad := 24 if compact else 54
	var bottom := 24 if compact else 42
	var side := int(clampf(safe.size.x * 0.056, 24.0, 72.0))
	_menu_layout.add_theme_constant_override("margin_top", pad + ceili(maxf(0.0, safe.position.y - full.position.y)))
	_menu_layout.add_theme_constant_override("margin_bottom", bottom + ceili(maxf(0.0, full.end.y - safe.end.y)))
	_menu_layout.add_theme_constant_override("margin_left", side + ceili(maxf(0.0, safe.position.x - full.position.x)))
	_menu_layout.add_theme_constant_override("margin_right", side + ceili(maxf(0.0, full.end.x - safe.end.x)))
	_menu_gap.custom_minimum_size.y = 14.0 if compact else 35.0
	var title_size := 58 if compact else 84
	if UI.I18N.is_ur_ui():
		UI.I18N.style_text(_menu_title, "ur", int(title_size * 0.62), true)
	else:
		_menu_title.add_theme_font_size_override("font_size", title_size)
	for item in _menu_footer:
		item.visible = not hide_footer
	var row_gap := 5 if compact else 7
	_column.add_theme_constant_override("separation", row_gap)
	_fit_choose_night()
	var width := minf(380.0, maxf(100.0, safe.size.x - 2.0 * side))
	var reserve := 155.0 if hide_footer else (220.0 if compact else 265.0)
	var action_count := maxi(1, _column.get_child_count())
	var row_height := clampf(floorf((safe.size.y - reserve - row_gap * (action_count - 1)) / action_count), 44.0, 72.0) if mobile else (46.0 if compact else 52.0)
	_column.custom_minimum_size.x = width
	for child in _column.get_children():
		if child is Button:
			_style_title_action(child, child.name == "Btn_new_game")   # the focus rule follows a language switch
			var font_size := 20 if compact else 25
			child.custom_minimum_size = Vector2(width, row_height)
			if UI.I18N.is_ur_ui():
				UI.I18N.style_text(child, "ur", int(font_size * 0.84))
			else:
				child.add_theme_font_override("font", UI.font(UI.FONT_TITLE))
				child.add_theme_font_size_override("font_size", font_size + 3)


func _style_title_action(b: Button, primary: bool) -> void:
	b.add_theme_color_override("font_color", TITLE_LIGHT if primary else TITLE_SECONDARY)
	b.add_theme_color_override("font_hover_color", TITLE_LIGHT)
	b.add_theme_color_override("font_focus_color", TITLE_LIGHT)
	b.add_theme_color_override("font_pressed_color", TITLE_LIGHT)
	b.add_theme_color_override("font_disabled_color", TITLE_MUTED)
	# horror pass: words in the dark, not app buttons. The chosen line brightens, steps in and gets a thin red rule.
	b.add_theme_color_override("font_color", Color(TITLE_LIGHT, 0.86) if primary else Color(TITLE_SECONDARY, 0.78))
	b.add_theme_color_override("font_disabled_color", Color(TITLE_MUTED, 0.5))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 6)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var padding := Vector2(16.0, 6.0)
	var normal := UI.flat(Color.TRANSPARENT, Color.TRANSPARENT, 0, padding)
	normal.draw_center = false
	var active := UI.flat(Color(0.35, 0.03, 0.02, 0.22), Color("#9b2d22"), 0, padding)
	var focus := UI.flat(Color.TRANSPARENT, Color("#9b2d22"), 0, padding)
	focus.draw_center = false
	# the rule sits on the side the words start from: left in English, right in Urdu (right-to-left)
	var rtl: bool = UI.I18N.is_ur_ui()
	for sb: StyleBoxFlat in [active, focus]:
		sb.set_border_width(SIDE_RIGHT if rtl else SIDE_LEFT, 2)
	active.set_content_margin(SIDE_RIGHT if rtl else SIDE_LEFT, 30.0)
	focus.set_content_margin(SIDE_RIGHT if rtl else SIDE_LEFT, 30.0)   # P1-05: keyboard and pad focus steps in like hover
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", active)
	b.add_theme_stylebox_override("pressed", active)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", normal)


func _menu_button(id: String, text: String, cb: Callable) -> Button:
	var b := UI.button(text, 26)
	b.name = "Btn_" + id
	_style_title_action(b, id == "new_game")
	b.add_theme_font_override("font", UI.font(UI.FONT_TITLE))
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN   # hover/focus bar is bounded to the button, not the whole screen width
	b.custom_minimum_size = Vector2(380, 0)
	b.pressed.connect(cb)
	# P1-05: the focused item (or the hovered one, which is disabled too) explains itself on the context line
	b.focus_entered.connect(_show_context.bind(id))
	b.mouse_entered.connect(_show_context.bind(id))
	_column.add_child(b)
	return b


func _show_context(id: String) -> void:
	if _context == null:
		return
	var b: Button = null
	if _column != null:
		b = _column.get_node_or_null("Btn_" + id) as Button
	var text := String(CONTEXT.get(id, ""))
	if b != null and b.disabled and id == "continue":
		text = CONTEXT_NO_SAVE
	_context.text = UI.I18N.t(text)


# ---- overlays ---------------------------------------------------------------------------------------------------
func _overlay(title: String) -> Array:
	var o := Control.new()
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.visible = false
	add_child(o)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	o.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	# P1-06 / P1-05: no screen opens in a box. The dim behind it and the column of words are the page.
	panel.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, Vector2(34, 26)))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(UI.label(title, 40, UI.BONE, true))
	v.add_child(UI.divider())
	return [o, v, center]


func _build_overlays() -> void:
	# difficulty
	var s := _overlay("CHOOSE YOUR NIGHT")
	_overlay_setup = s[0]
	var sv: VBoxContainer = s[1]
	_setup_center = s[2]
	_setup_rows.clear()
	for d in DIFFICULTIES:
		var b := UI.button("%s  —  %s" % [d[1], d[2]], 19)
		_style_title_action(b, false)
		b.pressed.connect(_pick_difficulty.bind(d[0]))
		sv.add_child(b)
		_diff_buttons[d[0]] = b
		_setup_rows.append([b])
	# P1-15: after one finished game, the night can start at the house instead of the station and the drive
	_skip_drive_btn = UI.button(("► " if _skip_drive else "  ") + UI.I18N.t("Skip the drive"), 19)
	_style_title_action(_skip_drive_btn, false)
	_skip_drive_btn.pressed.connect(_toggle_skip_drive)
	_skip_drive_btn.visible = _has_finished_game()
	sv.add_child(_skip_drive_btn)
	_setup_rows.append([_skip_drive_btn])
	sv.add_child(UI.divider())
	_build_voice_choice(sv)
	sv.add_child(UI.divider())
	var row := HBoxContainer.new()
	sv.add_child(row)
	var back := UI.button("BACK", 20)
	_style_title_action(back, false)
	back.custom_minimum_size.y = 52.0
	back.pressed.connect(func() -> void: _router.pop(_overlay_setup))
	row.add_child(back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var go := UI.button("Enter House", 24, false)
	_style_title_action(go, true)
	go.custom_minimum_size.y = 52.0
	go.pressed.connect(_start_new_game)
	row.add_child(go)
	_setup_rows.append([back, go])
	_fit_choose_night()
	_pick_difficulty(_difficulty)
	# credits
	var c := _overlay("CREDITS")
	_overlay_credits = c[0]
	var cv: VBoxContainer = c[1]
	var credit_scroll := ScrollContainer.new()
	credit_scroll.custom_minimum_size = Vector2(620, 310)
	credit_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(credit_scroll)
	var credit_text := VBoxContainer.new()
	credit_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credit_text.add_theme_constant_override("separation", 12)
	credit_scroll.add_child(credit_text)
	var lines := FileAccess.get_file_as_string("res://assets/licenses/GAME_CREDITS.txt").replace("\r\n", "\n").strip_edges().split("\n\n", false)
	for t in lines:
		var l := UI.label(t, 17, UI.DIM)
		# Keep legal attributions verbatim alongside their Urdu translation.
		if l.text != t:
			l.text = t + "\n" + l.text
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		credit_text.add_child(l)
	var cb := UI.button("BACK", 20)
	_style_title_action(cb, false)
	cb.pressed.connect(func() -> void: _router.pop(_overlay_credits))
	cv.add_child(cb)
	# quit
	var q := _overlay("LEAVE THE HOUSE?")
	_overlay_quit = q[0]
	var qv: VBoxContainer = q[1]
	var qrow := HBoxContainer.new()
	qv.add_child(qrow)
	var stay := UI.button("STAY", 24)
	_style_title_action(stay, false)
	stay.pressed.connect(func() -> void: _router.pop(_overlay_quit))
	qrow.add_child(stay)
	var qsp := Control.new()
	qsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qrow.add_child(qsp)
	var leave := UI.button("LEAVE", 24, false)
	leave.add_theme_color_override("font_color", UI.BLOOD_HI)
	leave.pressed.connect(func() -> void: get_tree().quit())
	qrow.add_child(leave)
	# endings gallery (the menu button only exists once at least one ending has been found)
	var e := _overlay("ENDINGS")
	_overlay_endings = e[0]
	var ev: VBoxContainer = e[1]
	_endings_panel = ev.get_parent() as PanelContainer
	var found := _found_endings()
	var counter := UI.label("", 15, UI.BLOOD_HI)
	counter.text = UI.I18N.tf("ENDINGS %d/5", [found.size()])
	ev.add_child(counter)
	_endings_scroll = ScrollContainer.new()
	_endings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ev.add_child(_endings_scroll)
	_endings_flow = HFlowContainer.new()
	_endings_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_endings_flow.add_theme_constant_override("h_separation", 10)
	_endings_flow.add_theme_constant_override("v_separation", 10)
	_endings_scroll.add_child(_endings_flow)
	for route in Story.ENDING_GALLERY:
		_endings_flow.add_child(_ending_card(String(route), found.has(route)))
	var eb := UI.button("BACK", 20)
	eb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_style_title_action(eb, false)
	eb.pressed.connect(func() -> void: _router.pop(_overlay_endings))
	ev.add_child(eb)
	_fit_endings()


## The route ids the player has found, in gallery order (deduped, unknown ids ignored).
func _found_endings() -> Array:
	var a := get_node_or_null("/root/A11y")
	if a == null:
		return []
	var saved: Variant = a.get("endings_found")
	if not saved is Array:
		return []
	var stored: Array = saved
	var found: Array = []
	for route in Story.ENDING_GALLERY:
		if stored.has(route) and not found.has(route):
			found.append(route)
	return found


## One ending card: title + first epilogue line when found, a dark "?" card when not.
func _ending_card(route: String, found: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(180, 168)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UI.flat(UI.PANEL if found else UI.BG, UI.LINE, 1, Vector2(14, 12)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	if found:
		var title := UI.label(Story.ending_title(route), 18, UI.BONE, true)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(title)
		v.add_child(UI.divider(1.0))
		var line := UI.label(Story.ending_first_line(route), 12, UI.DIM)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(line)
	else:
		var q := UI.label("?", 58, UI.DIM, true)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(q)
		var nf := UI.label("Not found yet", 13, UI.DIM)
		nf.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(nf)
	return card


## Five cards in one row on desktop; the flow container wraps them into rows on phones.
func _fit_endings() -> void:
	if _endings_panel == null or _endings_scroll == null:
		return
	var view := get_viewport_rect().size
	var win := get_window().size
	var narrow := win.x < 1100 or win.y < 620
	var panel_w := clampf(view.x - 96.0, 560.0, 1080.0)
	if narrow:
		panel_w = minf(panel_w, 760.0)
	_endings_panel.custom_minimum_size = Vector2(panel_w, 0)
	_endings_scroll.custom_minimum_size = Vector2(0, 360.0 if narrow else clampf(view.y - 260.0, 120.0, 190.0))


## How the characters speak this night, picked on the same card as the difficulty (also in Settings > Language).
var _voice_buttons := {}

func _build_voice_choice(parent: VBoxContainer) -> void:
	parent.add_child(UI.label("HOW THEY SPEAK", 16, TITLE_ALERT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	_voice_buttons.clear()
	_voice_labels.clear()
	var voices: Array = []
	for o in [["off", "Text only"], ["en", "English voices"], ["ur", "اردو آوازیں"]]:
		var b := UI.button(String(o[1]), 17, false)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 44.0
		_style_title_action(b, false)
		b.pressed.connect(_pick_voices.bind(String(o[0])))
		row.add_child(b)
		_voice_buttons[o[0]] = b
		_voice_labels[o[0]] = b.text
		voices.append(b)
	_setup_rows.append(voices)
	var hint := UI.label("Text only is the intended way: silent characters, words that type out, only the house makes a sound.", 15, TITLE_SECONDARY)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 560
	parent.add_child(hint)
	_mark_voices()


func _pick_voices(id: String) -> void:
	var a := get_node_or_null("/root/A11y")
	if a == null:
		return
	a.set("voices_on", id != "off")
	if id != "off":
		a.set("voice_language", id)
	a.call("mark_dirty")
	_mark_voices()


func _mark_voices() -> void:
	var a := get_node_or_null("/root/A11y")
	var cur := "off"
	if a != null and bool(a.get("voices_on")):
		cur = String(a.get("voice_language"))
	for k in _voice_buttons:
		var b: Button = _voice_buttons[k]
		var on: bool = k == cur
		b.text = ("%s%s" % ["✓  " if on else "", String(_voice_labels.get(k, ""))])
		b.add_theme_color_override("font_color", TITLE_LIGHT if on else TITLE_SECONDARY)
		b.add_theme_stylebox_override("normal", UI.flat(TITLE_PRIMARY if on else TITLE_SURFACE, TITLE_FOCUS if on else Color("#514338"), 1, Vector2(10, 6)))


func _pick_difficulty(id: String) -> void:
	_difficulty = id
	for k in _diff_buttons:
		var b: Button = _diff_buttons[k]
		var base: String = b.text.trim_prefix("► ").trim_prefix("  ")
		b.text = ("► " if k == id else "  ") + base
		b.add_theme_color_override("font_color", UI.BONE if k == id else Color(UI.BONE, 0.75))
	if _diff_buttons.has(id) and _overlay_setup != null and _overlay_setup.visible:
		(_diff_buttons[id] as Button).grab_focus()   # the highlight follows the choice


# ---- actions ----------------------------------------------------------------------------------------------------
func _fit_choose_night() -> void:
	if not is_instance_valid(_setup_center):
		return
	var full := get_viewport_rect()
	var safe := _title_safe_view()
	_setup_center.offset_left = maxf(0.0, safe.position.x - full.position.x)
	_setup_center.offset_top = maxf(0.0, safe.position.y - full.position.y)
	_setup_center.offset_right = -maxf(0.0, full.end.x - safe.end.x)
	_setup_center.offset_bottom = -maxf(0.0, full.end.y - safe.end.y)
	if is_instance_valid(_overlay_setup) and _overlay_setup.visible:
		_wire_choose_night.call_deferred()


func _wire_choose_night() -> void:
	if not is_instance_valid(_overlay_setup) or not _overlay_setup.visible:
		return
	var count := ModalFocus.wire(_setup_rows, UI.I18N.is_ur_ui())
	var expected := 9 + (1 if _skip_drive_btn != null and _skip_drive_btn.visible else 0)
	if count != expected:
		push_warning("[ChooseNight] Expected %d visible modal actions; linked %d" % [expected, count])


func _has_finished_game() -> bool:
	var ng := get_node_or_null("/root/NGPlus")
	return ng != null and ng.has_method("has_finished_game") and bool(ng.call("has_finished_game"))


func _toggle_skip_drive() -> void:
	_skip_drive = not _skip_drive
	if is_instance_valid(_skip_drive_btn):
		_skip_drive_btn.text = ("► " if _skip_drive else "  ") + UI.I18N.t("Skip the drive")
		_skip_drive_btn.grab_focus()


func _hide_choose_night(restore_focus: bool = true) -> void:
	_router.forget(_overlay_setup)
	if is_instance_valid(_overlay_setup):
		_overlay_setup.visible = false
	for item in _setup_focus_modes:
		if is_instance_valid(item) and item is BaseButton:
			item.focus_mode = _setup_focus_modes[item]
	_setup_focus_modes.clear()
	if not restore_focus or _transitioning or not is_instance_valid(_column):
		return
	var opener := _column.get_node_or_null(_setup_opener) as Button
	if opener == null or opener.disabled or not opener.is_visible_in_tree():
		opener = _column.get_node_or_null("Btn_new_game") as Button
	if opener != null and not opener.disabled and opener.is_visible_in_tree():
		opener.grab_focus()


## Every overlay opens through the router, so Back (Esc, the pad's B, Android Back) closes it and returns focus to the
## button that opened it.
func _show_overlay(o: Control) -> void:
	if _transitioning or o == null or o.visible:
		return
	var opener := get_viewport().gui_get_focus_owner() as Control
	if o == _overlay_setup:
		_setup_opener = "Btn_new_game"
		var previous := opener as Button
		if is_instance_valid(previous) and _column.is_ancestor_of(previous):
			_setup_opener = String(previous.name)
		_setup_focus_modes.clear()
		for item in _column.get_children():
			if item is BaseButton:
				_setup_focus_modes[item] = item.focus_mode
				item.focus_mode = Control.FOCUS_NONE
		_router.push(o, _column.get_node_or_null(_setup_opener) as Control, Callable(self, "_hide_choose_night").bind(true))
		_fit_choose_night()
		if _diff_buttons.has(_difficulty):
			(_diff_buttons[_difficulty] as Button).grab_focus()
		return
	_router.push(o, opener, Callable(self, "_hide_overlay").bind(o))
	for b in o.find_children("*", "Button", true, false):
		(b as Button).grab_focus()
		break


func _hide_overlay(o: Control) -> void:
	if is_instance_valid(o):
		o.visible = false


## P1-17: the photosensitivity and brightness check, drawn over the title. Back or Continue closes it through the router.
func _show_photo_check() -> void:
	var s := PhotoSafety.new()
	s.name = "PhotoSafety"
	add_child(s)
	_router.push(s, _column.get_node_or_null("Btn_new_game") as Control, Callable(s, "queue_free"))
	s.done.connect(func() -> void: _router.pop(s))


func _on_new_game() -> void:
	_show_overlay(_overlay_setup)


func _on_credits() -> void:
	_show_overlay(_overlay_credits)


func _on_endings() -> void:
	_fit_endings()
	_show_overlay(_overlay_endings)


func _on_quit() -> void:
	_show_overlay(_overlay_quit)


func _on_settings() -> void:
	if _transitioning:
		return
	var opener := get_viewport().gui_get_focus_owner() as Control
	if _settings == null or not is_instance_valid(_settings):
		_settings = (load(SETTINGS_SCRIPT) as GDScript).new()
		_settings.name = "SettingsPanel"
		add_child(_settings)
		_settings.connect("closed", _refresh_menu_language)
		_settings.connect("closed", func() -> void: _router.forget(_settings))
	_settings.call("show_menu")
	_router.push(_settings, opener, Callable(_settings, "close_menu"))

func _refresh_menu_language() -> void:
	if _menu_language == UI.I18N.ui_lang():
		return
	_menu_language = UI.I18N.ui_lang()
	_router = Router.new()   # the screens below are rebuilt: the old stack would point at freed nodes
	if is_instance_valid(_overlay_setup) and _overlay_setup.visible:
		_hide_choose_night(false)
	for control in [_menu_layout, _overlay_setup, _overlay_credits, _overlay_endings, _overlay_quit]:
		if is_instance_valid(control):
			remove_child(control)
			control.queue_free()
	_diff_buttons.clear()
	_build_column()
	_build_overlays()
	if _fade != null:
		_fade.z_index = 500
	var settings_button := find_child("Btn_settings", true, false) as Button
	if settings_button != null:
		settings_button.grab_focus()


func _fade_and_go(scene_path: String, before: Callable = Callable()) -> void:
	_transitioning = true
	(load("res://scripts/ui/chilla_ui.gd") as GDScript).call("play_ui", self, "start")
	if _storm != null:
		_storm.call("fade_out", 0.8)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	if _music != null:
		tw.parallel().tween_property(_music, "volume_db", -40.0, 0.8)
	tw.tween_callback(func() -> void:
		if before.is_valid():
			before.call()
		preload("res://scripts/ui/loading_screen.gd").go(get_tree(), scene_path))


func _start_new_game() -> void:
	if _transitioning:
		return
	_hide_choose_night(false)
	# [20 Nov bug hunt] a new game after an ending in the same session inherited the last run's world flags: no rain
	# (storm_intensity 0 after a dawn ending), a morning sky (dawn 1), and the "were you upstairs?" dinner exchange
	# (saw_window_figure) even when Noor never looked up. Cleared before the house loads; the storm seeds itself again.
	for k in ["storm_intensity", "dawn", "saw_window_figure", "storm_in_car", "storm_flash", "hunter_menace", "storm_area", "storm_active"]:
		if Engine.has_meta(k):
			Engine.remove_meta(k)
	# the car-arrival cinematic now plays INSIDE the house scene (IntroLauncher) - one scene load, no loading screen
	# P1-15: "Skip the drive" (finished games only) leaves play_intro off, so the station and the drive are not played
	var skip := _skip_drive and _has_finished_game()
	_fade_and_go(HOUSE_SCENE, func() -> void:
		var g := get_node_or_null("/root/Game")
		if g != null:
			g.set("selected_difficulty", _difficulty)
			g.set("play_intro", not skip))


func _on_continue() -> void:
	if _transitioning or not (Saves.read_slot(0) is Dictionary):
		return
	_fade_and_go(HOUSE_SCENE, func() -> void:
		var g := get_node_or_null("/root/Game")
		if g != null:
			if g.has_method("reset_run"):
				g.reset_run()
			g.set("pending_load_slot", 0)
		var n := get_node_or_null("/root/Night")
		if n != null and n.has_method("reset_night"):
			n.reset_night())


func _start_music() -> void:
	if not ResourceLoader.exists(MUSIC):
		return
	var st := load(MUSIC) as AudioStream
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = st
	_music.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	_music.volume_db = -14.0
	add_child(_music)
	_music.play()


## The one Back path for the title: whatever screen is on top closes, and focus goes back to its opener.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _router.back():
			get_viewport().set_input_as_handled()


func _phone_backdrop() -> Control:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	var path := "res://assets/ui/menu/menu_bg_mobile.png"
	if ResourceLoader.exists(path):
		holder.set_meta("phone_backdrop", true)
	if not ResourceLoader.exists(path):
		return holder
	var tr := TextureRect.new()
	tr.texture = load(path) as Texture2D
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tr)
	# A fixed photographic plate stays level and legible at every phone aspect.
	# Never flash or darken the entire picture to imitate a single practical lamp.
	# The menu storm owns weather motion, thunder and its separate flash-safety toggle.
	return holder
