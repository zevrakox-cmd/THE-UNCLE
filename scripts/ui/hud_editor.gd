extends Control
## HudEditor - touch HUD layout editor (P3-01).
## Opened from the Settings menu with HudEditor.open(get_tree()). Drag a control to move it, drag its corner square to
## resize it, and use the sliders for size and opacity. Tap a control to select it.
##
## Positions are stored as fractions of the viewport, so they follow every phone size. Size and opacity are multipliers
## on the default layout from mobile_controls.gd, so the dp-normalised look and the stick deadzones are unchanged.
## Saved to user://touch_layout.cfg (its own file, written atomically). Sections are "right" and "left" (handedness),
## keys are "<id>.<field>" with field x, y, scale or opacity.
## Phone path: plain Controls, no shaders, no animation, so Reduce Motion and Reduce Flashing need no extra work.

const PATH := "user://touch_layout.cfg"
const IDS := ["stick", "pause", "interact", "sprint", "crouch", "flashlight", "weapon_fire", "hold_breath",
		"weapon_toggle", "jump", "drop", "throw", "quick_turn", "inventory"]
const SCALE_MIN := 0.6
const SCALE_MAX := 1.6
const OPACITY_MIN := 0.2
const SNAP_DP := 14.0
const HANDLE_PX := 30.0
const FIELDS := ["x", "y", "scale", "opacity"]

var _mc: Node = null
var _geo: Dictionary = {}
var _hand := "right"
var _ov: Dictionary = {}
var _sel := ""
var _drag_mode := 0          # 0 none, 1 move, 2 resize
var _drag_id := ""
var _grab := Vector2.ZERO
var _pivot := Vector2.ZERO
var _start_scale := 1.0
var _start_dist := 1.0
var _ghosts: Dictionary = {}
var _snap: CheckBox
var _size_slider: HSlider
var _opacity_slider: HSlider
var _status: Label


# ---------------------------------------------------------------------------------------------------------------
# Pure helpers (static, no node access) - shared with mobile_controls.gd and testable headless
# ---------------------------------------------------------------------------------------------------------------
static func clamp_centre(c: Vector2, radius: float, safe: Rect2) -> Vector2:
	var lo := safe.position + Vector2.ONE * radius
	var hi := safe.end - Vector2.ONE * radius
	return Vector2(clampf(c.x, lo.x, maxf(lo.x, hi.x)), clampf(c.y, lo.y, maxf(lo.y, hi.y)))


static func scale_of(ov: Dictionary) -> float:
	return clampf(float(ov.get("scale", 1.0)), SCALE_MIN, SCALE_MAX)


static func opacity_of(ov: Dictionary) -> float:
	return clampf(float(ov.get("opacity", 1.0)), OPACITY_MIN, 1.0)


## spot = [centre, diameter, hit radius] in viewport units (the shape of MobileControls.build_touch_layout entries).
## An empty override returns the default untouched.
static func apply_override(spot: Array, ov: Dictionary, view: Vector2, safe: Rect2) -> Array:
	if ov.is_empty():
		return spot
	var s := scale_of(ov)
	var diameter := float(spot[1]) * s
	var centre: Vector2 = spot[0]
	if ov.has("x") and ov.has("y"):
		centre = Vector2(clampf(float(ov["x"]), 0.0, 1.0) * view.x, clampf(float(ov["y"]), 0.0, 1.0) * view.y)
	return [clamp_centre(centre, diameter * 0.5, safe), diameter, float(spot[2]) * s]


## Snaps a centre to the safe-area edges and the screen middle when it lands within SNAP_DP, then keeps it on screen.
static func snap_centre(c: Vector2, radius: float, view: Vector2, safe: Rect2, dp: float, enabled: bool) -> Vector2:
	var out := c
	if enabled:
		var tol := SNAP_DP * maxf(dp, 0.5)
		var xs: Array[float] = [safe.position.x + radius, safe.end.x - radius, view.x * 0.5]
		var ys: Array[float] = [safe.position.y + radius, safe.end.y - radius, view.y * 0.5]
		for x: float in xs:
			if absf(out.x - x) < tol:
				out.x = x
				break
		for y: float in ys:
			if absf(out.y - y) < tol:
				out.y = y
				break
	return clamp_centre(out, radius, safe)


static func load_overrides(hand: String) -> Dictionary:
	var out := {}
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK or not cf.has_section(hand):
		return out
	for key: String in cf.get_section_keys(hand):
		var parts := key.split(".")
		if parts.size() != 2 or not parts[0] in IDS or not parts[1] in FIELDS:
			continue
		var d: Dictionary = out.get(parts[0], {})
		d[parts[1]] = float(cf.get_value(hand, key, 0.0))
		out[parts[0]] = d
	return out


## Writes the handedness section and keeps the other one. Temp file first, then rename over the real file.
static func save_overrides(hand: String, ov: Dictionary) -> int:
	var cf := ConfigFile.new()
	cf.load(PATH)   # a missing file is fine; the other handedness section is kept
	for key: String in cf.get_section_keys(hand):
		cf.erase_section_key(hand, key)
	for id: String in ov:
		if not id in IDS:
			continue
		var d: Dictionary = ov[id]
		for field: String in FIELDS:
			if d.has(field):
				cf.set_value(hand, "%s.%s" % [id, field], float(d[field]))
	var tmp := PATH + ".tmp"
	var err := cf.save(tmp)
	if err != OK:
		return err
	var da := DirAccess.open("user://")
	if da == null:
		return ERR_CANT_OPEN
	var name := PATH.get_file()
	if da.rename(tmp.get_file(), name) != OK:
		da.remove(name)
		err = da.rename(tmp.get_file(), name)
	return err


## Entry point for the Settings menu. Returns null when no touch controls are live (desktop, main menu).
static func open(tree: SceneTree) -> Control:
	if tree == null:
		return null
	var mc := tree.get_first_node_in_group("touch_controls")
	if mc == null or not mc.has_method("editor_snapshot"):
		return null
	var layer := CanvasLayer.new()
	layer.name = "HudEditorLayer"
	layer.layer = 120
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var ed := (load("res://scripts/ui/hud_editor.gd") as GDScript).new() as Control
	layer.add_child(ed)
	tree.root.add_child(layer)
	ed.call("setup", mc)
	return ed


# ---------------------------------------------------------------------------------------------------------------
# Editor
# ---------------------------------------------------------------------------------------------------------------
func setup(mc: Node) -> void:
	_mc = mc
	_geo = _mc.call("editor_snapshot")
	_hand = String(_geo.get("hand", "right"))
	_ov = load_overrides(_hand)
	_mc.call("set_editing", true)
	_apply_preview()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	for id: String in IDS:
		_ghosts[id] = _make_ghost(id)

	var hint := Label.new()
	hint.text = "Drag to move. Drag the corner square to resize. Tap a control to select it."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.offset_left = 16
	hint.offset_right = -16
	hint.offset_top = 12
	hint.offset_bottom = 72
	add_child(hint)

	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	var rows := VBoxContainer.new()
	bar.add_child(rows)

	var r1 := HBoxContainer.new()
	rows.add_child(r1)
	_snap = CheckBox.new()
	_snap.text = "Snap to edges"
	_snap.button_pressed = true
	r1.add_child(_snap)
	r1.add_child(_button("Cancel", _close.bind(false)))
	r1.add_child(_button("Done", _close.bind(true)))

	var r2 := HBoxContainer.new()
	rows.add_child(r2)
	r2.add_child(_button("Reset selected", _on_reset_selected))
	r2.add_child(_button("Reset all", _on_reset_all))

	var r3 := HBoxContainer.new()
	rows.add_child(r3)
	r3.add_child(_caption("Size"))
	_size_slider = _slider(SCALE_MIN * 100.0, SCALE_MAX * 100.0, _on_size_changed)
	r3.add_child(_size_slider)
	var r4 := HBoxContainer.new()
	rows.add_child(r4)
	r4.add_child(_caption("Opacity"))
	_opacity_slider = _slider(OPACITY_MIN * 100.0, 100.0, _on_opacity_changed)
	r4.add_child(_opacity_slider)

	_status = Label.new()
	_status.text = ""
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(_status)


func _exit_tree() -> void:
	# Closing by any route (Done, Cancel, scene change) leaves the controls on the saved layout.
	if is_instance_valid(_mc):
		_mc.call("set_editing", false)
		_mc.call("reload_layout_overrides")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:   # Android back behaves like Done
		_close(true)


func _make_ghost(id: String) -> Panel:
	var g := Panel.new()
	g.name = "Ghost_" + id
	g.add_theme_stylebox_override("panel", _style(false))
	g.gui_input.connect(_on_ghost_input.bind(id))
	var l := Label.new()
	l.text = id.capitalize()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.86, 0.83, 0.76))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.add_child(l)
	var h := Panel.new()
	h.name = "Handle"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size = Vector2.ONE * HANDLE_PX
	h.add_theme_stylebox_override("panel", _style(true))
	g.add_child(h)
	add_child(g)
	return g


static func _style(selected: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.06, 0.35)
	sb.border_color = Color(0.95, 0.8, 0.35, 0.95) if selected else Color(0.86, 0.83, 0.76, 0.7)
	sb.set_border_width_all(3 if selected else 2)
	sb.set_corner_radius_all(512)
	sb.corner_detail = 24
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.2
	return sb


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96, 48)
	b.pressed.connect(cb)
	return b


func _caption(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(80, 0)
	return l


func _slider(lo: float, hi: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 1.0
	s.editable = false
	s.custom_minimum_size = Vector2(160, 40)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(cb)
	return s


func _select(id: String) -> void:
	_sel = id
	for k: String in _ghosts:
		(_ghosts[k] as Panel).add_theme_stylebox_override("panel", _style(k == _sel))
	_refresh()


func _apply_preview() -> void:
	_mc.call("preview_layout_overrides", _ov)
	_geo = _mc.call("editor_snapshot")
	_refresh()


func _refresh() -> void:
	var spots: Dictionary = _geo.get("spots", {})
	for id: String in IDS:
		var spot: Array = _geo.get("stick", []) if id == "stick" else spots.get(id, [])
		if spot.size() < 3:
			continue
		var g := _ghosts[id] as Panel
		g.size = Vector2.ONE * float(spot[1])
		g.position = (spot[0] as Vector2) - g.size * 0.5
		(g.get_node("Handle") as Control).position = g.size - Vector2.ONE * HANDLE_PX
	var ov: Dictionary = _ov.get(_sel, {})
	var has_sel := _sel != ""
	_size_slider.editable = has_sel
	_opacity_slider.editable = has_sel
	_size_slider.set_value_no_signal(scale_of(ov) * 100.0)
	_opacity_slider.set_value_no_signal(opacity_of(ov) * 100.0)


func _on_ghost_input(event: InputEvent, id: String) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	get_viewport().set_input_as_handled()
	_select(id)
	var g := _ghosts[id] as Panel
	var centre := g.position + g.size * 0.5
	var pointer := g.position + mb.position
	_drag_id = id
	if mb.position.x > g.size.x - HANDLE_PX and mb.position.y > g.size.y - HANDLE_PX:
		_drag_mode = 2
		_pivot = centre
		_start_scale = scale_of(_ov.get(id, {}))
		_start_dist = maxf(1.0, (pointer - centre).length())
	else:
		_drag_mode = 1
		_grab = pointer - centre


func _input(event: InputEvent) -> void:
	if _drag_mode == 0:
		return
	var mb := event as InputEventMouseButton
	if mb != null:
		if not mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_drag_mode = 0
			get_viewport().set_input_as_handled()
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		_drag_to(mm.position)
		get_viewport().set_input_as_handled()


func _drag_to(pointer: Vector2) -> void:
	var view: Vector2 = _geo.get("view", Vector2.ONE)
	var safe: Rect2 = _geo.get("safe", Rect2(Vector2.ZERO, view))
	var dp := float(_geo.get("dp", 1.0))
	var d: Dictionary = (_ov.get(_drag_id, {}) as Dictionary).duplicate()
	if _drag_mode == 1:
		var radius := (_ghosts[_drag_id] as Panel).size.x * 0.5
		var c := snap_centre(pointer - _grab, radius, view, safe, dp, _snap.button_pressed)
		d["x"] = c.x / maxf(view.x, 1.0)
		d["y"] = c.y / maxf(view.y, 1.0)
	else:
		d["scale"] = clampf(_start_scale * (pointer - _pivot).length() / _start_dist, SCALE_MIN, SCALE_MAX)
	_ov[_drag_id] = d
	_apply_preview()


func _on_size_changed(v: float) -> void:
	if _sel == "":
		return
	var d: Dictionary = (_ov.get(_sel, {}) as Dictionary).duplicate()
	d["scale"] = clampf(v / 100.0, SCALE_MIN, SCALE_MAX)
	_ov[_sel] = d
	_apply_preview()


func _on_opacity_changed(v: float) -> void:
	if _sel == "":
		return
	var d: Dictionary = (_ov.get(_sel, {}) as Dictionary).duplicate()
	d["opacity"] = clampf(v / 100.0, OPACITY_MIN, 1.0)
	_ov[_sel] = d
	_apply_preview()


func _on_reset_selected() -> void:
	if _sel == "":
		return
	_ov.erase(_sel)
	_apply_preview()


func _on_reset_all() -> void:
	_ov.clear()
	_apply_preview()


func _close(keep: bool) -> void:
	if keep:
		var err := save_overrides(_hand, _ov)
		if err != OK:
			_status.text = "Could not save the layout (error %d). Try again." % err
			return
	var layer := get_parent()
	if layer != null:
		layer.queue_free()
	else:
		queue_free()
