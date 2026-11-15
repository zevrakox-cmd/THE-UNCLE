extends CanvasLayer
## InventoryMenu: Resident Evil-style item screen. Tab / I / gamepad Y / the BAG touch button opens it and pauses the game.
## Left: the slots (item icon rendered from its real 3D model, name, count). Right: the selected item turning slowly in 3D -
## drag to rotate it - with its examine line and USE / COMBINE. Combining: pick an item, COMBINE, then pick the second.
##   var m := InventoryMenu.new(); m.inventory = inv; m.use_handler = func(id) -> String: ...; add_child(m)

const UI := preload("res://scripts/ui/chilla_ui.gd")
const EscapeItems := preload("res://scripts/systems/escape_items.gd")
const ItemSfx := preload("res://scripts/systems/item_sfx.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const COLS := 5
const MC := preload("res://scripts/ui/mobile_controls.gd")
const GFX := preload("res://scripts/systems/graphics_settings.gd")
var _dp: float = 1.0
var _touch_ui: bool = false

var inventory: Node = null
var use_handler: Callable          # func(id: String) -> String (a message for the status line)
var director: Node = null          # builds the few procedural models
var available := false             # the escape chapter switches it on

var _root: Control
var _grid: GridContainer
var _slot_btns: Array[Button] = []
var _name: Label
var _desc: Label
var _status: Label
var _use_btn: Button
var _combine_btn: Button
var _view: SubViewport
var _view_box: SubViewportContainer
var _pivot: Node3D
var _model: Node3D = null
var _icon_view: SubViewport
var _icon_pivot: Node3D
var _icons: Dictionary = {}        # id -> Texture2D
var _icon_queue: Array = []
var _icon_busy := false
var _sel := 0
var _combine_from := ""
var _drag := false
var _yaw := 0.0
var _pitch := -0.35
var _was_paused := false
var _open := false


func _ready() -> void:
	layer = 125   # above the HUD, prompts and subtitles
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("inventory_menu")
	_ensure_action()
	_build()
	visible = false
	if inventory != null:
		inventory.connect("changed", _on_changed)


static func _ensure_action() -> void:
	if InputMap.has_action("inventory"):
		return
	InputMap.add_action("inventory")
	for k in [KEY_TAB, KEY_I]:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event("inventory", ev)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_Y
	InputMap.action_add_event("inventory", jb)


func is_open() -> bool:
	return _open


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory") and not event.is_echo():
		if _open:
			close()
		elif available and not get_tree().paused:
			open()
		get_viewport().set_input_as_handled()
		return
	if not _open:
		return
	if event.is_action_pressed("ui_cancel"):
		if _combine_from != "":
			_combine_from = ""
			_say("")
			ItemSfx.play(get_tree(), "cancel")
		else:
			close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_move(1)
	elif event.is_action_pressed("ui_left"):
		_move(-1)
	elif event.is_action_pressed("ui_down"):
		_move(COLS)
	elif event.is_action_pressed("ui_up"):
		_move(-COLS)


func open() -> void:
	if _open or inventory == null:
		return
	_open = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	_combine_from = ""
	_say("")
	_refresh()
	ItemSfx.play(get_tree(), "menu_open")
	if not _slot_btns.is_empty():
		_slot_btns[clampi(_sel, 0, _slot_btns.size() - 1)].grab_focus()


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	get_tree().paused = _was_paused
	ItemSfx.play(get_tree(), "menu_close")


# ---- building ---------------------------------------------------------------------------------------------------------
func _build() -> void:
	_touch_ui = GFX.is_mobile() or bool(get_meta("qa_touch", false))
	_dp = MC.dp_scale(get_viewport().get_visible_rect().size, bool(get_meta("qa_touch", false)))
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48 if side in ["left", "right"] else 30)
	_root.add_child(margin)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 36)
	margin.add_child(cols)
	# left: title + slots
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	cols.add_child(left)
	left.add_child(UI.label(I18N.t("ITEMS"), 34, UI.BONE, true))
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	left.add_child(_grid)
	for i in 15:   # Inventory.SLOTS
		var b := Button.new()
		b.custom_minimum_size = Vector2(132, 100)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = true
		b.clip_text = true
		I18N.style_text(b, I18N.ui_lang(), int(13.0 * _dp))
		b.add_theme_stylebox_override("normal", UI.flat(Color(0.05, 0.048, 0.05, 0.95), UI.LINE, 1, Vector2(4, 4)))
		b.add_theme_stylebox_override("hover", UI.flat(Color(0.09, 0.07, 0.07, 0.95), UI.BONE, 1, Vector2(4, 4)))
		b.add_theme_stylebox_override("focus", UI.flat(Color(0.12, 0.05, 0.05, 0.95), UI.BLOOD_HI, 2, Vector2(4, 4)))
		b.add_theme_stylebox_override("pressed", UI.flat(Color(0.16, 0.05, 0.05, 0.95), UI.BLOOD_HI, 2, Vector2(4, 4)))
		b.add_theme_stylebox_override("disabled", UI.flat(Color(0.03, 0.03, 0.035, 0.9), Color(0.12, 0.11, 0.11), 1, Vector2(4, 4)))
		var idx := i
		b.pressed.connect(func() -> void: _on_slot(idx))
		b.focus_entered.connect(func() -> void: _select(idx, false))
		b.mouse_entered.connect(func() -> void: if b.disabled == false: b.grab_focus())
		_grid.add_child(b)
		_slot_btns.append(b)
	_status = UI.label("", int(17.0 * _dp), UI.BLOOD_HI)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_status)
	var hint := UI.label(I18N.t("Drag the item to turn it." if _touch_ui else "Drag the item to turn it.  Tab / Esc: close"), int(13.0 * _dp), UI.DIM)
	left.add_child(hint)
	# right: 3D inspect + text + buttons
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(430, 0)
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)
	_view_box = SubViewportContainer.new()
	_view_box.stretch = true
	_view_box.custom_minimum_size = Vector2(430, 300)
	_view_box.gui_input.connect(_on_view_input)
	right.add_child(_view_box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_DISABLED if _touch_ui else Viewport.MSAA_2X
	_view_box.add_child(_view)
	_pivot = _make_stage(_view)
	_name = UI.label("", 26, UI.BONE, true)
	right.add_child(_name)
	_desc = UI.label("", int(16.0 * _dp), UI.DIM)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(430, 64)
	right.add_child(_desc)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	right.add_child(row)
	_use_btn = UI.button(I18N.t("USE"), 22, false)
	_use_btn.custom_minimum_size = Vector2(130, maxf(52.0, 48.0 * _dp))
	_use_btn.pressed.connect(_on_use)
	row.add_child(_use_btn)
	_combine_btn = UI.button(I18N.t("COMBINE"), 22, false)
	_combine_btn.custom_minimum_size = Vector2(150, maxf(52.0, 48.0 * _dp))
	_combine_btn.pressed.connect(_on_combine)
	row.add_child(_combine_btn)
	var close_btn := UI.button(I18N.t("CLOSE"), 22, false)
	close_btn.custom_minimum_size = Vector2(130, maxf(52.0, 48.0 * _dp))
	close_btn.pressed.connect(close)
	row.add_child(close_btn)
	# a hidden 128 px stage that renders the slot icons once per item
	_icon_view = SubViewport.new()
	_icon_view.own_world_3d = true
	_icon_view.transparent_bg = true
	_icon_view.size = Vector2i(128, 128)
	_icon_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_icon_view)
	_icon_pivot = _make_stage(_icon_view)


func _make_stage(vp: SubViewport) -> Node3D:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.0, 1.0)
	cam.fov = 30.0
	vp.add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 35, 0)
	key.light_energy = 1.4
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -140, 0)
	fill.light_energy = 0.45
	fill.light_color = Color(0.7, 0.75, 1.0)
	vp.add_child(fill)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.35, 0.33, 0.32)
	vp.add_child(env)
	var pivot := Node3D.new()
	vp.add_child(pivot)
	return pivot


## The model, scaled to fill the stage, centred on the pivot.
func _stage_model(pivot: Node3D, id: String) -> Node3D:
	for c in pivot.get_children():
		c.queue_free()
	var m := EscapeItems.make_model(id, director)
	m.set_meta("psx_disable", true)
	var size: Vector3 = m.get_meta("item_size", Vector3(0.2, 0.05, 0.05))
	var longest := maxf(size.x, maxf(size.y, size.z))
	var k := 0.46 / maxf(longest, 0.001)
	m.scale = Vector3.ONE * k
	m.position = Vector3(0, -size.y * 0.5 * k, 0)
	pivot.add_child(m)
	return m


# ---- state ------------------------------------------------------------------------------------------------------------
func _on_changed() -> void:
	for id in inventory.call("ids"):
		if not _icons.has(id) and not _icon_queue.has(id):
			_icon_queue.append(id)
	_render_icons()
	if _open:
		_refresh()


func _render_icons() -> void:
	if _icon_busy:
		return
	_icon_busy = true
	while not _icon_queue.is_empty():
		var id: String = _icon_queue.pop_front()
		_stage_model(_icon_pivot, id)
		var flat := String(EscapeItems.info(id).get("kind", "")) == "key"
		_icon_pivot.rotation = Vector3(-1.15 if flat else -0.5, 0.6, 0.0)   # keys lie flat: look down on them
		_icon_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := _icon_view.get_texture().get_image()
		if img != null:
			_icons[id] = ImageTexture.create_from_image(img)
	_icon_busy = false
	if _open:
		_refresh()


func _refresh() -> void:
	var slots: Array = inventory.get("slots")
	for i in _slot_btns.size():
		var b := _slot_btns[i]
		if i < slots.size():
			var id := String(slots[i].id)
			var n := int(slots[i].n)
			b.text = (("%d  " % n) if bool(EscapeItems.info(id).get("stack", false)) else "") + I18N.t(EscapeItems.item_name(id))
			b.icon = _icons.get(id, null)
			b.disabled = false
			b.focus_mode = Control.FOCUS_ALL
			b.modulate = Color(1, 0.75, 0.75) if id == _combine_from else Color.WHITE
		else:
			b.text = ""
			b.icon = null
			b.disabled = true
			b.focus_mode = Control.FOCUS_NONE
			b.modulate = Color.WHITE
	_select(clampi(_sel, 0, maxi(slots.size() - 1, 0)), true)


func _sel_id() -> String:
	var slots: Array = inventory.get("slots")
	return String(slots[_sel].id) if _sel < slots.size() else ""


func _select(i: int, force: bool) -> void:
	if i == _sel and not force:
		return
	if i != _sel:
		ItemSfx.play(get_tree(), "item")
	_sel = i
	var id := _sel_id()
	_use_btn.disabled = id == ""
	_combine_btn.disabled = id == ""
	if id == "":
		_name.text = I18N.t("Empty")
		_desc.text = ""
		if _model != null:
			_model.queue_free()
			_model = null
		return
	var it := EscapeItems.info(id)
	_name.text = I18N.t(String(it.name))
	_desc.text = I18N.t(String(it.desc))
	var kind := String(it.get("kind", ""))
	_use_btn.text = I18N.t("EQUIP" if kind == "weapon" else ("LOAD" if kind == "ammo" else "USE"))
	if force or _model == null or String(_model.get_meta("id", "")) != id:
		_model = _stage_model(_pivot, id)
		_model.set_meta("id", id)
		_yaw = 0.6
		_pitch = -0.35


func _move(d: int) -> void:
	var n: int = (inventory.get("slots") as Array).size()
	if n == 0:
		return
	var i := clampi(_sel + d, 0, n - 1)
	_slot_btns[i].grab_focus()


func _process(delta: float) -> void:
	if not _open or _pivot == null:
		return
	if not _drag:
		_yaw += delta * 0.6
	_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		_drag = (event as InputEventScreenTouch).pressed
	elif event is InputEventMouseMotion and _drag:
		var rel := (event as InputEventMouseMotion).relative
		_yaw += rel.x * 0.012
		_pitch = clampf(_pitch + rel.y * 0.012, -1.4, 1.4)
	elif event is InputEventScreenDrag:
		var rel2 := (event as InputEventScreenDrag).relative
		_yaw += rel2.x * 0.012
		_pitch = clampf(_pitch + rel2.y * 0.012, -1.4, 1.4)


func _on_slot(i: int) -> void:
	_select(i, false)
	var id := _sel_id()
	if id == "" or _combine_from == "":
		ItemSfx.play(get_tree(), "confirm")
		return
	if id == _combine_from:
		_combine_from = ""
		_say("")
		_refresh()
		return
	var res := String(inventory.call("combine", _combine_from, id))
	_combine_from = ""
	if res == "":
		ItemSfx.play(get_tree(), "fail")
		_say(I18N.t("That doesn't work."))
	else:
		ItemSfx.play(get_tree(), "combine")
		_say(I18N.t("Made: %s") % I18N.t(EscapeItems.item_name(res)))
		var slots: Array = inventory.get("slots")
		for k in slots.size():
			if slots[k].id == res:
				_sel = k
	_refresh()


func _on_use() -> void:
	var id := _sel_id()
	if id == "":
		return
	var msg := ""
	if use_handler.is_valid():
		msg = String(use_handler.call(id))
	_say(msg)
	_refresh()


func _on_combine() -> void:
	var id := _sel_id()
	if id == "":
		return
	_combine_from = id
	ItemSfx.play(get_tree(), "confirm")
	_say(I18N.t("Combine %s with...?") % I18N.t(EscapeItems.item_name(id)))
	_refresh()


func _say(t: String) -> void:
	_status.text = t
