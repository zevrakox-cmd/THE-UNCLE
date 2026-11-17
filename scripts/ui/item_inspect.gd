extends CanvasLayer
## ItemInspect: the Resident Evil-style "you found it" screen (developer, 16 Nov). When Noor takes an item from a box or a
## surface, the game pauses and the item turns in 3D in front of a dark backdrop: drag to rotate it, read its name and its
## examine line, then TAKE (E / click / tap / any gamepad button). The item is already in the bag; this only shows it.
##   await ItemInspect.present(parent, "hammer", director)

const UI := preload("res://scripts/ui/chilla_ui.gd")
const EscapeItems := preload("res://scripts/systems/escape_items.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const MIN_SECONDS := 0.6

signal closed

var item_id := ""
var director: Node = null
var _pivot: Node3D
var _drag := false
var _yaw := 0.6
var _pitch := -0.35
var _shown_at := 0.0
var _done := false
var _was_paused := false


static func present(parent: Node, id: String, dir: Node = null) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var card := (load("res://scripts/ui/item_inspect.gd") as GDScript).new() as CanvasLayer
	card.set("item_id", id)
	card.set("director", dir)
	parent.get_tree().root.add_child(card)
	await card.closed
	card.queue_free()


func _ready() -> void:
	layer = 124
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var vp_size := get_viewport().get_visible_rect().size
	var small := vp_size.x < 900.0
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16.0 if small else vp_size.x * 0.2
	col.offset_right = -(16.0 if small else vp_size.x * 0.2)
	col.offset_top = 16.0
	col.offset_bottom = -16.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	root.add_child(col)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(0, vp_size.y * (0.5 if small else 0.55))
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.gui_input.connect(_on_view_input)
	col.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	box.add_child(vp)
	_pivot = _stage(vp)
	var name_l := UI.label(I18N.t(EscapeItems.item_name(item_id)), 26 if small else 30, UI.BONE, true)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_l)
	var desc := UI.label(I18N.t(String(EscapeItems.info(item_id).get("desc", ""))), 16 if small else 19, UI.DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(desc)
	var take := UI.button(I18N.t("TAKE"), 22, false)
	take.custom_minimum_size = Vector2(180, 52)
	take.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	take.pressed.connect(_close)
	col.add_child(take)
	_shown_at = Time.get_ticks_msec() / 1000.0
	# the item's own viewport needs a couple of frames to draw: the card eases in over them, so the empty panel
	# is never seen (it showed as a black box with only the name in the 17 Nov run)
	root.modulate.a = 0.0
	_fade_in_when_drawn(root)


## Wait until the item's viewport has really drawn (three frames after the first draw: a first-time model also compiles
## its shaders), then ease the whole card in - the name never shows over an empty panel (17 Nov full run 25).
func _fade_in_when_drawn(root: Control) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	if not is_instance_valid(root):
		return
	var fade_in := create_tween()
	fade_in.tween_property(root, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# the test harness (any user command-line argument) does not stop to look
	if not OS.get_cmdline_user_args().is_empty():
		get_tree().create_timer(2.0, true, false, true).timeout.connect(_close)


func _stage(vp: SubViewport) -> Node3D:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.0, 1.0)
	cam.fov = 30.0
	vp.add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-40, 35, 0)
	key.light_energy = 1.3
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, -150, 0)
	rim.light_energy = 0.5
	rim.light_color = Color(0.75, 0.8, 1.0)
	vp.add_child(rim)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.3, 0.28, 0.27)
	vp.add_child(env)
	var pivot := Node3D.new()
	vp.add_child(pivot)
	var m := EscapeItems.make_model(item_id, director)
	m.set_meta("psx_disable", true)
	var size: Vector3 = m.get_meta("item_size", Vector3(0.2, 0.05, 0.05))
	var k := 0.4 / maxf(maxf(size.x, maxf(size.y, size.z)), 0.001)
	m.scale = Vector3.ONE * k
	m.position = Vector3(0, -size.y * 0.5 * k, 0)
	pivot.add_child(m)
	return pivot


func _process(delta: float) -> void:
	if _pivot == null:
		return
	if not _drag:
		_yaw += delta * 0.5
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


func _unhandled_input(event: InputEvent) -> void:
	if Time.get_ticks_msec() / 1000.0 - _shown_at < MIN_SECONDS:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") \
			or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _done:
		return
	_done = true
	get_tree().paused = _was_paused
	closed.emit()
