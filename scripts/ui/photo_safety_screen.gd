extends Control
## Photosensitivity and brightness check (P1-17). A warning, a calibration image and a Reduce flashing offer.
## Shown once on the first visit to the title (A11y.photo_safety_seen) and again from Settings > Accessibility.
## Continue and Back (ui_cancel) both close it: it sets photo_safety_seen, flushes the settings and emits `done`.
## The owner frees or hides it on `done`.

signal done

const UI := preload("res://scripts/ui/chilla_ui.gd")
const GFX := preload("res://scripts/systems/graphics_settings.gd")
const CALIBRATION_GREY := 0.045   # symbol level at 100 % brightness: barely visible on black
const WARNING := "Some scenes here use flashing light, sudden loud sounds and near-total dark. If that is hard on your eyes or your nerves, turn on Reduce flashing below. You can change all of this later in Settings."
const CAL_HINT := "Adjust the brightness until the square is only just visible."

var _a11y: Node = null
var _symbol: ColorRect
var _flash: Button
var _continue: Button
var _closed := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 220
	process_mode = Node.PROCESS_MODE_ALWAYS
	_a11y = get_node_or_null("/root/A11y")
	var dim := ColorRect.new()
	dim.color = UI.BG   # solid: the title must not show through the warning
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(minf(720.0, get_viewport_rect().size.x - 64.0), 0)
	col.add_theme_constant_override("separation", 16)
	center.add_child(col)

	col.add_child(UI.label("Before you play", 34, UI.BONE, true))
	col.add_child(UI.divider())
	var body := UI.label(WARNING, 17, Color(UI.BONE, 0.86))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(body)

	# calibration image: a near-black square on black. Its level follows the brightness slider below.
	var cal := PanelContainer.new()
	cal.custom_minimum_size = Vector2(0, 120)
	cal.add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 1), UI.LINE, 1, Vector2(0, 0)))
	col.add_child(cal)
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cal.add_child(holder)
	_symbol = ColorRect.new()
	_symbol.custom_minimum_size = Vector2(36, 36)
	_symbol.pivot_offset = Vector2(18, 18)
	_symbol.rotation = PI / 4.0
	_symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_symbol)
	col.add_child(UI.label(CAL_HINT, 14, UI.DIM))

	var bright_row := HBoxContainer.new()
	bright_row.add_theme_constant_override("separation", 18)
	col.add_child(bright_row)
	bright_row.add_child(UI.label("Brightness", 18, UI.BONE))
	var slider := HSlider.new()
	slider.min_value = 50.0
	slider.max_value = 150.0
	slider.step = 1.0
	slider.custom_minimum_size = Vector2(260, 44)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var now_brightness: Variant = _a11y.get("brightness") if _a11y != null else null
	slider.value = clampf((float(now_brightness) if now_brightness != null else 1.0) * 100.0, 50.0, 150.0)
	slider.value_changed.connect(_on_brightness)
	bright_row.add_child(slider)
	_paint_symbol(slider.value)

	_flash = UI.button("", 20)
	_flash.custom_minimum_size.y = 52.0
	_flash.pressed.connect(_toggle_flash)
	col.add_child(_flash)
	_show_flash()

	var row := HBoxContainer.new()
	col.add_child(row)
	_continue = UI.button("CONTINUE", 22, false)
	_continue.custom_minimum_size.y = 52.0
	_continue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue.pressed.connect(_finish)
	row.add_child(_continue)
	call_deferred("_focus_default")


func _focus_default() -> void:
	if is_instance_valid(_continue) and _continue.is_visible_in_tree():
		_continue.grab_focus()


func _on_brightness(v: float) -> void:
	if _a11y != null:
		_a11y.set("brightness", v / 100.0)
		_a11y.mark_dirty()
		GFX.apply_display_look(get_tree())
	_paint_symbol(v)


func _paint_symbol(v: float) -> void:
	var level := clampf(CALIBRATION_GREY * v / 100.0, 0.0, 1.0)
	_symbol.color = Color(level, level, level)


func _toggle_flash() -> void:
	if _a11y == null:
		return
	_a11y.set("reduce_flashing", not bool(_a11y.get("reduce_flashing")))
	_a11y.mark_dirty()
	_show_flash()


func _show_flash() -> void:
	var on := _a11y != null and bool(_a11y.get("reduce_flashing"))
	_flash.text = "Reduce flashing: " + ("ON" if on else "OFF")
	_flash.add_theme_color_override("font_color", UI.BLOOD_HI if on else UI.BONE)


func _input(event: InputEvent) -> void:
	if _closed or not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		_finish()
		get_viewport().set_input_as_handled()


func _finish() -> void:
	if _closed:
		return
	_closed = true
	if _a11y != null:
		_a11y.set("photo_safety_seen", true)
		_a11y.mark_dirty()
		if _a11y.has_method("flush"):
			_a11y.flush()
	done.emit()
