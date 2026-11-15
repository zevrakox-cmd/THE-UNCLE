extends Interactable
const I18N := preload("res://scripts/systems/i18n.gd")

## A faded paper map of the house (drawn by hand). When interacted, opens a
## fullscreen-ish overlay showing a top-down ASCII-style layout of the house
## rooms. Visited rooms are highlighted in green; unvisited in dim grey. The
## current room (where the player is standing) pulses bright.
##
## The "visited" tracking is done by reading which marker groups the player
## has entered — we approximate that with which room-named group the player's
## position falls within (cheap box tests). For the scope of this prop we use
## a simpler heuristic: the room-name set is fixed and we mark each as
## visited by checking if any interactable or marker of that room exists and
## has been interacted with.

const ROOMS := [
	# Each entry: [display name, x_min, x_max, z_min, z_max, y_min, y_max]
	["ENTRY",  4.0, 12.0, 0.0, 4.0,   0.0, 3.2],
	["DINING", 12.0, 20.0, 0.0, 4.0,  0.0, 3.2],
	["KITCHEN", 12.0, 20.0, 4.0, 8.0, 0.0, 3.2],
	["LIVING", 4.0, 12.0, 4.0, 8.0,   0.0, 3.2],
	["BATH",   0.0, 4.0,  0.0, 8.0,   0.0, 3.2],
	["BEDROOM", 4.0, 12.0, 0.0, 4.0,   3.2, 6.4],
	["GRANDMA", 12.0, 20.0, 0.0, 4.0,  3.2, 6.4],
	["BASEMENT", 4.0, 20.0, 0.0, 4.0, -3.2, 0.0],
	["ATTIC",  4.0, 12.0, 0.0, 4.0,   6.4, 9.6],
]

var _visited: Dictionary = {}  # room name -> bool
var _overlay: Control = null
var _poll: Timer = null

func _ready() -> void:
	super._ready()
	add_to_group("map")
	prompt = "Look at Map"

func interact() -> void:
	_mark_visited_from_player()
	_build_overlay()
	Game.set_meta("map_close_pending", true)
	_install_close_poller()

func _process(_delta: float) -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	# Continuously update visited + current-room highlighting.
	_mark_visited_from_player()
	_redraw()

func _mark_visited_from_player() -> void:
	if Game == null or Game.player == null:
		return
	var p := Game.player.global_position
	for r in ROOMS:
		var name: String = r[0]
		var x_min: float = r[1]
		var x_max: float = r[2]
		var z_min: float = r[3]
		var z_max: float = r[4]
		var y_min: float = r[5]
		var y_max: float = r[6]
		if p.x >= x_min and p.x <= x_max and p.z >= z_min and p.z <= z_max and p.y >= y_min and p.y <= y_max:
			_visited[name] = true

func _current_room_name() -> String:
	if Game == null or Game.player == null:
		return ""
	var p := Game.player.global_position
	for r in ROOMS:
		if p.x >= r[1] and p.x <= r[2] and p.z >= r[3] and p.z <= r[4] and p.y >= r[5] and p.y <= r[6]:
			return r[0]
	return ""

# ------------------------------------------------------------------------------
# Overlay: a parchment-coloured fullscreen rect with room boxes drawn on top.
# ------------------------------------------------------------------------------
func _build_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = Control.new()
	_overlay.name = "MapOverlay"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game._ui.add_child(_overlay)
	# Parchment background
	var bg := ColorRect.new()
	bg.color = Color(0.18, 0.13, 0.08, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(bg)
	# Title
	var title := Label.new()
	title.text = I18N.t("THE HOUSE — ARHAM'S MAP")
	I18N.style_text(title, I18N.ui_lang(), title.get_theme_font_size("font_size"))
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.55))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 30.0
	title.offset_bottom = 70.0
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(title)
	# The map canvas (centred, ~960x540)
	var canvas := Control.new()
	canvas.name = "Canvas"
	canvas.set_anchors_preset(Control.PRESET_CENTER)
	canvas.offset_left = -480.0
	canvas.offset_right = 480.0
	canvas.offset_top = -260.0
	canvas.offset_bottom = 260.0
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(canvas)
	# Floor outline
	var outline := ColorRect.new()
	outline.color = Color(0.30, 0.22, 0.12, 0.8)
	outline.set_anchors_preset(Control.PRESET_FULL_RECT)
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(outline)
	# Per-room boxes (positions are scaled to canvas)
	for r in ROOMS:
		var name: String = r[0]
		var rect := _make_room_rect(name, r)
		canvas.add_child(rect)
		var lbl := Label.new()
		lbl.name = "Lbl_" + name
		lbl.text = name
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.add_child(lbl)
	# Legend
	var legend := Label.new()
	legend.text = I18N.t("[E] — put the map down")
	I18N.style_text(legend, I18N.ui_lang(), legend.get_theme_font_size("font_size"))
	legend.add_theme_font_size_override("font_size", 14)
	legend.add_theme_color_override("font_color", Color(0.65, 0.6, 0.5))
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	legend.offset_top = -50.0
	legend.offset_bottom = -20.0
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(legend)
	# Fade in
	_overlay.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 1.0, 0.2)
	_redraw()

# Map world XZ range is 0..24. Canvas is 960x520.
const WX_MIN := 0.0
const WX_MAX := 24.0
const WZ_MIN := -2.0
const WZ_MAX := 8.0
const CANVAS_W := 960.0
const CANVAS_H := 520.0

func _world_to_canvas(x: float, z: float) -> Vector2:
	var cx := (x - WX_MIN) / (WX_MAX - WX_MIN) * CANVAS_W
	var cy := (z - WZ_MIN) / (WZ_MAX - WZ_MIN) * CANVAS_H
	return Vector2(cx, cy)

func _make_room_rect(name: String, r: Array) -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "Room_" + name
	var tl := _world_to_canvas(r[1], r[3])
	var br := _world_to_canvas(r[2], r[4])
	# Position is top-left of the rect; size is width/height.
	rect.position = tl
	rect.size = br - tl
	rect.color = Color(0.08, 0.08, 0.08, 1.0)  # default = unvisited (dark)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _redraw() -> void:
	if _overlay == null:
		return
	var canvas := _overlay.get_node_or_null("Canvas")
	if canvas == null:
		return
	var current := _current_room_name()
	for r in ROOMS:
		var name: String = r[0]
		var rect: ColorRect = canvas.get_node_or_null("Room_" + name) as ColorRect
		if rect == null:
			continue
		var visited: bool = bool(_visited.get(name, false))
		if name == current:
			rect.color = Color(0.95, 0.50, 0.15, 1.0)  # pulsing orange for current
		elif visited:
			rect.color = Color(0.35, 0.55, 0.35, 1.0)  # green
		else:
			rect.color = Color(0.08, 0.08, 0.08, 1.0)  # dark = unvisited

func _install_close_poller() -> void:
	if _poll and is_instance_valid(_poll):
		return
	_poll = Timer.new()
	_poll.wait_time = 0.05
	_poll.one_shot = false
	_poll.autostart = true
	_poll.timeout.connect(_poll_close.bind(_poll))
	Game.add_child(_poll)

func _poll_close(poll: Timer) -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		poll.queue_free()
		if poll == _poll:
			_poll = null
		Game.set_meta("map_close_pending", false)
		return
	if not Game.has_meta("map_close_pending") or not Game.get_meta("map_close_pending", false):
		poll.queue_free()
		if poll == _poll:
			_poll = null
		if _overlay and is_instance_valid(_overlay):
			_overlay.queue_free()
		_overlay = null
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_cancel"):
		Game.set_meta("map_close_pending", false)
		poll.queue_free()
		if poll == _poll:
			_poll = null
		var t := create_tween()
		if _overlay and is_instance_valid(_overlay):
			t.tween_property(_overlay, "modulate:a", 0.0, 0.15)
			t.tween_callback(func() -> void:
				if _overlay and is_instance_valid(_overlay):
					_overlay.queue_free()
				_overlay = null
			)

func _dummy_close_brace_map() -> void:
	pass
