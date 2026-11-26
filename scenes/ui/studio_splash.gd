extends Control
## Original quiet threshold mark. No screen shader, scene warm-up, or story work happens here.

const UI := preload("res://scripts/ui/chilla_ui.gd")
const MENU := "res://scenes/ui/main_menu.tscn"
const FIRST_RUN := "res://scenes/ui/first_run.tscn"
const STUDIO_NAME := "LASHARY STUDIO"
const DUSK := Color("#110e11")
const BONE := Color("#efe3ce")
const OCHRE := Color("#daa377")
const NOTICE := "Contains horror, blood, flashing lights and sudden loud sounds.\nFlashing and audio can be adjusted in Settings."

var _done := false
var _mark := 0.0
var _mark_bounds := Rect2()
var _name_label: Label
var _notice_head: Label
var _notice_copy: Label
var _skip: Button
var _sound: AudioStreamPlayer
var _sequence: Tween
var _touch_id := -1


func _ready() -> void:
	# Local Review builds can run an external validation driver even though
	# release templates deliberately disable --script/--main-pack overrides.
	# This is absent from normal launches and builds without the review tag.
	if OS.has_feature("review") and not get_tree().has_meta("review_bootstrap_started"):
		for argument in OS.get_cmdline_user_args():
			if argument.begins_with("review-bootstrap="):
				get_tree().set_meta("review_bootstrap_started",true)
				var driver := load(argument.trim_prefix("review-bootstrap=")) as GDScript
				if driver != null:
					get_tree().root.add_child.call_deferred(driver.new())
					return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_name_label = UI.label(STUDIO_NAME, 45, BONE, true)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.modulate.a = 0.0
	add_child(_name_label)
	_notice_head = UI.label("CONTENT NOTICE", 22, OCHRE, true)
	_notice_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice_head.hide()
	add_child(_notice_head)
	_notice_copy = UI.label(NOTICE, 18, BONE)
	_notice_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_copy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_copy.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_notice_copy.hide()
	add_child(_notice_copy)
	_skip = Button.new()
	_skip.name = "SkipStudioSplash"
	_skip.text = UI.I18N.t("SKIP")
	_skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_skip.add_theme_font_size_override("font_size", 18)
	_skip.add_theme_color_override("font_color", BONE)
	_skip.add_theme_color_override("font_hover_color", BONE)
	_skip.add_theme_color_override("font_focus_color", BONE)
	_skip.add_theme_color_override("font_pressed_color", BONE)
	_skip.add_theme_stylebox_override("normal", UI.flat(Color("#201a1b"), Color("#73564a"), 1, Vector2(12.0, 8.0)))
	_skip.add_theme_stylebox_override("hover", UI.flat(Color("#3b2522"), OCHRE, 1, Vector2(12.0, 8.0)))
	_skip.add_theme_stylebox_override("pressed", UI.flat(Color("#56372b"), OCHRE, 1, Vector2(12.0, 8.0)))
	var focus := UI.flat(Color.TRANSPARENT, BONE, 2, Vector2(12.0, 8.0))
	focus.draw_center = false
	_skip.add_theme_stylebox_override("focus", focus)
	_skip.pressed.connect(_go)
	add_child(_skip)
	resized.connect(_layout_screen)
	_layout_screen()
	_begin_presentation()


func _safe_screen() -> Rect2:
	var visible := get_viewport_rect()
	if not OS.has_feature("mobile"):
		return visible
	var display_safe := DisplayServer.get_display_safe_area()
	if not display_safe.has_area():
		return visible
	var in_view := get_viewport().get_screen_transform().affine_inverse() * Rect2(display_safe)
	var usable := visible.intersection(in_view)
	return usable if usable.has_area() else visible


static func _screen_geometry(safe: Rect2, touch_target: Vector2) -> Dictionary:
	var w := safe.size.x
	var h := safe.size.y
	var margin := clampf(minf(w, h) * 0.045, 16.0, 35.0)
	var btn_size := Vector2(minf(maxf(1.0, w - 2.0 * margin), maxf(124.0, touch_target.x * 1.22)), minf(maxf(1.0, h * 0.57), maxf(46.0, touch_target.y)))
	var skip := Rect2(Vector2(safe.end.x - margin - btn_size.x, safe.end.y - margin - btn_size.y), btn_size)
	# Reserve the whole bottom strip for the input target, then fit the mark and copy above it.
	var content_h := maxf(1.0, skip.position.y - safe.position.y - margin)
	var mark_h := clampf(content_h * 0.35, 24.0, minf(238.0, maxf(24.0, w * 0.44)))
	var mark_w := mark_h * 0.64
	var c := safe.get_center()
	var mark := Rect2(Vector2(c.x - mark_w * 0.5, safe.position.y + content_h * 0.19), Vector2(mark_w, mark_h))
	var copy_w := minf(712.0, maxf(1.0, w - 2.0 * margin))
	var text_x := c.x - copy_w * 0.5
	return {
		"mark": mark,
		"name": Rect2(Vector2(text_x, mark.end.y + maxf(10.0, content_h * 0.025)), Vector2(copy_w, clampf(content_h * 0.15, 30.0, 76.0))),
		"heading": Rect2(Vector2(text_x, safe.position.y + content_h * 0.36), Vector2(copy_w, clampf(content_h * 0.105, 28.0, 52.0))),
		"body": Rect2(Vector2(text_x, safe.position.y + content_h * 0.52), Vector2(copy_w, maxf(30.0, content_h * 0.48))),
		"skip": skip,
		"title_px": floori(clampf(content_h * 0.086, 24.0, 52.0)),
		"body_px": floori(clampf(content_h * 0.040, 15.0, 23.0)),
	}


func _layout_screen() -> void:
	if not is_instance_valid(_skip):
		return
	var touch_target := Vector2(48.0, 48.0)
	if OS.get_name() == "Android":
		var scale := get_viewport().get_screen_transform().get_scale().abs()
		var dp_px := 48.0 * maxf(float(DisplayServer.screen_get_dpi()), 120.0) / 160.0
		touch_target = Vector2(ceilf(dp_px / maxf(scale.x, 0.01)), ceilf(dp_px / maxf(scale.y, 0.01)))
	var plan := _screen_geometry(_safe_screen(), touch_target)
	_mark_bounds = plan["mark"]
	_placement(_name_label, plan["name"])
	_placement(_notice_head, plan["heading"])
	_placement(_notice_copy, plan["body"])
	_placement(_skip, plan["skip"])
	_fit_name(int(plan["title_px"]))
	_notice_copy.add_theme_font_size_override("font_size", int(plan["body_px"]))
	queue_redraw()


func _placement(control: Control, target: Rect2) -> void:
	control.position = target.position
	control.size = target.size


func _fit_name(base_size: int) -> void:
	var font := _name_label.get_theme_font("font")
	if font != null:
		var measured: float = font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, base_size).x
		if measured > _name_label.size.x:
			base_size = maxi(16, floori(base_size * (_name_label.size.x - 4.0) / measured))
	_name_label.add_theme_font_size_override("font_size", base_size)


func _mark_alpha(amount: float) -> void:
	_mark = amount
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DUSK)
	if _mark <= 0.001 or not _mark_bounds.has_area():
		return
	var rect := _mark_bounds
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var tl := Vector2(x, y)
	var tr := Vector2(x + w, y)
	var br := Vector2(x + w, y + h)
	var bl := Vector2(x, y + h)
	var hinge_top := tl + Vector2(w * 0.045, h * 0.035)
	var hinge_bottom := bl + Vector2(w * 0.045, -h * 0.02)
	var open_top := tl + Vector2(w * 0.76, h * 0.11)
	var open_bottom := bl + Vector2(w * 0.76, -h * 0.115)
	# A sliver of warm light and an open door leaf, not a full-screen effect.
	draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.22, y + h * 1.14), hinge_bottom, br, Vector2(x + w * 1.56, y + h * 1.16)]), Color(0.46, 0.24, 0.14, 0.20 * _mark))
	draw_colored_polygon(PackedVector2Array([tl, tr, br, bl]), Color(0.72, 0.43, 0.24, 0.17 * _mark))
	draw_colored_polygon(PackedVector2Array([hinge_top, open_top, open_bottom, hinge_bottom]), Color(0.12, 0.09, 0.10, _mark))
	draw_line(tl, tr, Color(OCHRE, 0.67 * _mark), 2.0, true)
	draw_line(tr, br, Color(OCHRE, 0.85 * _mark), 2.0, true)
	draw_line(br, bl, Color(OCHRE, 0.56 * _mark), 1.5, true)
	draw_line(open_top, open_bottom, Color(OCHRE, 0.38 * _mark), 1.25, true)
	draw_circle(open_bottom.lerp(open_top, 0.48) - Vector2(w * 0.09, 0.0), 2.2, Color(OCHRE, 0.82 * _mark))


func _begin_presentation() -> void:
	var a11y := get_node_or_null("/root/A11y")
	var calm := a11y != null and (bool(a11y.get("reduce_motion")) or bool(a11y.get("reduce_flashing")))
	var reveal := 0.0 if calm else 0.65
	var fade := 0.0 if calm else 0.24
	_sequence = create_tween()
	_sequence.tween_method(_mark_alpha, 0.0, 1.0, reveal)
	_sequence.parallel().tween_property(_name_label, "modulate:a", 1.0, reveal)
	if not calm:
		_sequence.parallel().tween_callback(_play_mark_sound).set_delay(0.19)
	_sequence.tween_interval(1.25)
	_sequence.tween_property(_name_label, "modulate:a", 0.0, fade)
	_sequence.parallel().tween_method(_mark_alpha, 1.0, 0.0, fade)
	_sequence.tween_callback(_show_notice)
	_sequence.tween_interval(4.5)
	_sequence.tween_callback(_go)


func _show_notice() -> void:
	if _done:
		return
	_name_label.hide()
	_notice_head.show()
	_notice_copy.show()


func _play_mark_sound() -> void:
	var path := "res://assets/audio/ui_horror/menu_start.ogg"
	if _done or not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	_sound = AudioStreamPlayer.new()
	_sound.stream = stream
	_sound.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_sound.volume_db = -25.0
	add_child(_sound)
	_sound.play()


func _input(event: InputEvent) -> void:
	if _done or not is_instance_valid(_skip):
		return
	# On phones the raw touch state below is authoritative; do not also let
	# an emulated mouse-up accept an OS-canceled touch.
	if event is InputEventMouseButton and OS.has_feature("mobile") and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var tap := event as InputEventScreenTouch
		if tap.canceled:
			if tap.index == _touch_id:
				_touch_id = -1
			return
		var on_skip := _skip.get_global_rect().has_point(tap.position)
		if tap.pressed:
			if _touch_id < 0 and on_skip:
				_touch_id = tap.index
				get_viewport().set_input_as_handled()
		elif tap.index == _touch_id:
			_touch_id = -1
			get_viewport().set_input_as_handled()
			if on_skip:
				_go()


func _unhandled_input(event: InputEvent) -> void:
	if _done or not is_instance_valid(_skip):
		return
	if not event.is_echo() and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_go()


func _go() -> void:
	if _done:
		return
	_done = true
	if _sequence != null and _sequence.is_valid():
		_sequence.kill()
	if is_instance_valid(_sound):
		_sound.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var a11y := get_node_or_null("/root/A11y")
	var seen: bool = a11y != null and bool(a11y.get("first_run_done"))
	preload("res://scripts/ui/loading_screen.gd").go(get_tree(), MENU if seen else FIRST_RUN)
