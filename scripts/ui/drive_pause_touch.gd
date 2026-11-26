extends Control
## Only owns the native pause finger; Game owns the pause state and dialog.
var drive_hud: Control
var _target := Rect2()
var _finger := -1
var _armed := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_layout)
	visibility_changed.connect(_clear_press)
	_layout()

func _layout() -> void:
	_clear_press()
	var safe := get_viewport_rect()
	var screen_area := DisplayServer.get_display_safe_area()
	var tx := get_viewport().get_screen_transform()
	if screen_area.has_area() and not is_zero_approx(tx.determinant()):
		var overlap := safe.intersection(tx.affine_inverse() * Rect2(screen_area))
		if overlap.has_area():
			safe = overlap
	if not safe.has_area():
		_target = Rect2()
		queue_redraw()
		return
	var dpi := float(DisplayServer.screen_get_dpi())
	if dpi <= 0.0:
		dpi = 160.0
	var zoom := tx.get_scale().abs()
	var unit := maxf(1.0, (dpi / 160.0) / maxf(0.001, minf(zoom.x, zoom.y)))
	_target = _target_rect(safe, unit)
	queue_redraw()


static func _target_rect(safe: Rect2, unit: float) -> Rect2:
	var edge := minf(14.0 * unit, minf(safe.size.x, safe.size.y) * 0.08)
	var side := minf(48.0 * unit, minf(safe.size.x, safe.size.y) - edge * 2.0)
	return Rect2(Vector2(safe.end.x - edge - side, safe.position.y + edge), Vector2.ONE * side)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or get_tree().paused or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if get_tree().root.get_node_or_null("LoadingScreen") != null:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.index == _finger:
			get_viewport().set_input_as_handled()
			if t.canceled or not t.pressed:
				var activate := _armed and not t.canceled and _target.has_point(t.position)
				_clear_press()
				if activate and is_instance_valid(Game):
					Game.toggle_pause_overlay()
			return
		if _finger < 0 and t.pressed and not t.canceled and _target.has_point(t.position):
			_finger = t.index
			_armed = true
			get_viewport().set_input_as_handled()
			queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _finger:
			if not _target.has_point(d.position):
				_armed = false
				queue_redraw()
			get_viewport().set_input_as_handled()

func clear_drive_contacts() -> void:
	_clear_press()
	if is_instance_valid(drive_hud):
		drive_hud.call("_release_all")

func _clear_press() -> void:
	if _finger >= 0 or _armed:
		_finger = -1
		_armed = false
		queue_redraw()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_clear_press()

func _draw() -> void:
	if not _target.has_area():
		return
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.10, 0.09, 0.90) if _armed else Color(0.055, 0.047, 0.049, 0.85)
	style.border_color = Color(0.85, 0.75, 0.62)
	style.set_border_width_all(2)
	style.set_corner_radius_all(roundi(_target.size.x * 0.16))
	draw_style_box(style, _target)
	var w := _target.size.x
	var c := _target.get_center()
	for x: float in [-0.09, 0.09]:
		draw_rect(Rect2(c + Vector2(w * (x - 0.035), -w * 0.15), Vector2(w * 0.07, w * 0.30)), Color(0.94, 0.86, 0.76))
