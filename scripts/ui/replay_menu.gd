extends Control

## REPLAY menu screen — opens from the main menu's REPLAY button.
##
## Shows three lists:
##   1. Endings the player has unlocked (A/B/C/D + extras from the last run)
##   2. Scares that have happened (from ReplayLog)
##   3. Ambient events that have happened (from ReplayLog)
##
## Clicking any item shows the detail side-panel on the right with a
## "REPLAY THIS ENDING" button for ending items. A "VIEW IN TIMELINE"
## button opens the night timeline overlay (also created here).
##
## Lives as a Control added to the main menu scene at runtime — NOT a
## dedicated .tscn, so we can construct it dynamically without polluting
## the scene tree.

const SaveManager = preload("res://scripts/systems/save_manager.gd")
const TranslationManager = preload("res://scripts/systems/translation_manager.gd")
# Default timeline span when there are no events yet — keep this in sync with
# Night.night_length_real (45 min = 2700 s) so the bar matches the in-game clock.
const TIMELINE_DEFAULT_SPAN_S := 2700.0
const TIMELINE_MARKER_WIDTH := 6.0

var _replay_log: Node = null

# Body / list refs.
var _body: VBoxContainer = null
var _detail_panel: Label = null
var _detail_action_btn: Button = null
var _detail_action_letter: String = ""

# Timeline overlay (created on demand, destroyed on close).
var _timeline_panel: Control = null
var _cinematic_panel: Control = null

func _ready() -> void:
	_replay_log = _fetch_replay_log()
	_build_ui()

func _fetch_replay_log() -> Node:
	# ReplayLog is parented to the Game autoload. Resolve via the engine
	# singleton — same lookup pattern as Game.get_challenge().
	if Engine.has_singleton("Game") and Engine.get_singleton("Game") != null:
		var g: Node = Engine.get_singleton("Game")
		if g.has_method("get_replay_log"):
			return g.call("get_replay_log")
	return null

# -----------------------------------------------------------------------------
# Build the screen
# -----------------------------------------------------------------------------
func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Backdrop
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.gui_input.connect(_on_dim_input)
	# Title
	var title := Label.new()
	title.text = "REPLAY"
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 30.0
	title.offset_bottom = 80.0
	add_child(title)
	# Subtitle — describes what the screen shows.
	var sub := Label.new()
	sub.text = "Relive the nights you've already lived through."
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.6, 0.55, 0.48))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.offset_top = 80.0
	sub.offset_bottom = 104.0
	add_child(sub)
	# Body — list of endings / scares / ambient events.
	_body = VBoxContainer.new()
	_body.set_anchors_preset(Control.PRESET_CENTER)
	_body.offset_left = -540.0
	_body.offset_right = -20.0
	_body.offset_top = -200.0
	_body.offset_bottom = 100.0
	_body.add_theme_constant_override("separation", 6)
	add_child(_body)
	# Right side — detail panel + REPLAY button.
	_detail_panel = Label.new()
	_detail_panel.set_anchors_preset(Control.PRESET_CENTER)
	_detail_panel.offset_left = 20.0
	_detail_panel.offset_right = 540.0
	_detail_panel.offset_top = -200.0
	_detail_panel.offset_bottom = 60.0
	_detail_panel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_panel.add_theme_font_size_override("font_size", 14)
	_detail_panel.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	add_child(_detail_panel)
	_detail_action_btn = Button.new()
	_detail_action_btn.flat = true
	_detail_action_btn.text = "REPLAY THIS ENDING"
	_detail_action_btn.set_anchors_preset(Control.PRESET_CENTER)
	_detail_action_btn.offset_left = 20.0
	_detail_action_btn.offset_right = 540.0
	_detail_action_btn.offset_top = 70.0
	_detail_action_btn.offset_bottom = 110.0
	_detail_action_btn.add_theme_font_size_override("font_size", 22)
	_detail_action_btn.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	_detail_action_btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.7))
	_detail_action_btn.focus_mode = Control.FOCUS_NONE
	_detail_action_btn.visible = false
	_detail_action_btn.pressed.connect(_on_replay_ending_pressed)
	add_child(_detail_action_btn)
	# VIEW IN TIMELINE button
	var tl_btn := Button.new()
	tl_btn.flat = true
	tl_btn.text = "VIEW IN TIMELINE"
	tl_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tl_btn.offset_left = -180.0
	tl_btn.offset_right = 180.0
	tl_btn.offset_top = -90.0
	tl_btn.offset_bottom = -50.0
	tl_btn.add_theme_font_size_override("font_size", 22)
	tl_btn.add_theme_color_override("font_color", Color(0.85, 0.75, 0.55))
	tl_btn.add_theme_color_override("font_hover_color", Color(1, 0.9, 0.7))
	tl_btn.focus_mode = Control.FOCUS_NONE
	tl_btn.pressed.connect(_open_timeline)
	add_child(tl_btn)
	# Close button
	var close := Button.new()
	close.flat = true
	close.text = "BACK"
	close.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	close.offset_left = -80.0
	close.offset_right = 80.0
	close.offset_top = -160.0
	close.offset_bottom = -120.0
	close.add_theme_font_size_override("font_size", 22)
	close.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	close.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	add_child(close)
	_populate_lists()

# -----------------------------------------------------------------------------
# Populate the three lists: Endings / Scares / Ambient
# -----------------------------------------------------------------------------
func _populate_lists() -> void:
	if _body == null:
		return
	# Section header helper.
	var _add_header := func(text: String) -> void:
		var hdr := Label.new()
		hdr.text = text
		hdr.add_theme_font_size_override("font_size", 18)
		hdr.add_theme_color_override("font_color", Color(0.95, 0.85, 0.6))
		_body.add_child(hdr)
	var _add_row := func(kind: String, label: String, detail: String, time_str: String, extra: Dictionary) -> void:
		var row := Button.new()
		row.flat = true
		row.text = "[%s]  %s   —   %s" % [time_str, label, detail]
		row.add_theme_font_size_override("font_size", 14)
		row.add_theme_color_override("font_color", _row_color(kind))
		row.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
		row.focus_mode = Control.FOCUS_NONE
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.set_custom_minimum_size(Vector2(0, 28))
		row.pressed.connect(_select_event.bind(kind, detail, time_str, label, extra))
		_body.add_child(row)
	# Gather events.
	var events: Array = []
	if _replay_log != null:
		events = _replay_log.get_last_run_events()
	if events.is_empty():
		var empty := Label.new()
		empty.text = "No events captured yet. Complete a night to see it replayed here."
		empty.add_theme_font_size_override("font_size", 14)
		empty.add_theme_color_override("font_color", Color(0.55, 0.5, 0.45))
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(empty)
	# Endings section.
	_add_header.call("ENDINGS UNLOCKED")
	var endings_found: Array = []
	for e in events:
		if String(e.get("kind", "")) == "ending":
			endings_found.append(e)
	if endings_found.is_empty():
		var none := Label.new()
		none.text = "  (none yet — finish a night)"
		none.add_theme_font_size_override("font_size", 13)
		none.add_theme_color_override("font_color", Color(0.5, 0.48, 0.45))
		_body.add_child(none)
	for e in endings_found:
		_add_row.call(
			"ending",
			String(e.get("label", "")),
			String(e.get("detail", "")),
			_format_time(float(e.get("night_time", 0.0))),
			e
		)
	# Scares section.
	_add_header.call("SCARES")
	var scares: Array = []
	for e in events:
		if String(e.get("kind", "")) == "scare":
			scares.append(e)
	if scares.is_empty():
		var none := Label.new()
		none.text = "  (none this run)"
		none.add_theme_font_size_override("font_size", 13)
		none.add_theme_color_override("font_color", Color(0.5, 0.48, 0.45))
		_body.add_child(none)
	for e in scares:
		_add_row.call(
			"scare",
			String(e.get("label", "")),
			String(e.get("detail", "")),
			_format_time(float(e.get("night_time", 0.0))),
			e
		)
	# Ambient section.
	_add_header.call("AMBIENT EVENTS")
	var ambient: Array = []
	for e in events:
		if String(e.get("kind", "")) == "ambient":
			ambient.append(e)
	if ambient.is_empty():
		var none := Label.new()
		none.text = "  (none this run)"
		none.add_theme_font_size_override("font_size", 13)
		none.add_theme_color_override("font_color", Color(0.5, 0.48, 0.45))
		_body.add_child(none)
	for e in ambient:
		_add_row.call(
			"ambient",
			String(e.get("label", "")),
			String(e.get("detail", "")),
			_format_time(float(e.get("night_time", 0.0))),
			e
		)
	# Phase / item sections (compact).
	_add_header.call("PHASE TRANSITIONS")
	for e in events:
		if String(e.get("kind", "")) == "phase":
			_add_row.call(
				"phase",
				String(e.get("label", "")),
				"",
				_format_time(float(e.get("night_time", 0.0))),
				e
			)
	_add_header.call("ITEMS FOUND")
	for e in events:
		if String(e.get("kind", "")) == "item":
			_add_row.call(
				"item",
				String(e.get("label", "")),
				String(e.get("detail", "")),
				_format_time(float(e.get("night_time", 0.0))),
				e
			)

func _row_color(kind: String) -> Color:
	match kind:
		"ending": return Color(0.95, 0.85, 0.45)
		"scare": return Color(0.92, 0.45, 0.4)
		"ambient": return Color(0.7, 0.65, 0.6)
		"phase": return Color(0.55, 0.75, 0.95)
		"item": return Color(0.55, 0.85, 0.55)
		_: return Color(0.85, 0.8, 0.7)

func _format_time(seconds: float) -> String:
	var total := int(seconds)
	var m := total / 60
	var s := total % 60
	return "%d:%02d" % [m, s]

# -----------------------------------------------------------------------------
# Selection / detail panel
# -----------------------------------------------------------------------------
func _select_event(kind: String, detail: String, time_str: String, label: String, extra: Dictionary) -> void:
	if _detail_panel == null:
		return
	var msg := "%s\n@ %s into the night\n\n%s" % [label, time_str, detail if detail != "" else "(no further detail)"]
	_detail_panel.text = msg
	# Show "REPLAY THIS ENDING" only for ending entries.
	if kind == "ending":
		_detail_action_btn.visible = true
		_detail_action_letter = String(extra.get("letter", "A"))
	else:
		_detail_action_btn.visible = false
		_detail_action_letter = ""

# -----------------------------------------------------------------------------
# Cinematic replay — re-play the picked ending's narrative + visuals.
# -----------------------------------------------------------------------------
func _on_replay_ending_pressed() -> void:
	if _detail_action_letter == "":
		return
	# Route through Game so the cinematic choreography node handles it
	# with the player's current settings (tension, accessibility, ...).
	var g := _game()
	if g != null and g.has_method("replay_ending_cinematic"):
		g.call("replay_ending_cinematic", _detail_action_letter)
		_close()
	# If Game doesn't expose the hook, fall through silently — the player
	# can still read the detail text.

# -----------------------------------------------------------------------------
# Timeline overlay
# -----------------------------------------------------------------------------
func _open_timeline() -> void:
	if _timeline_panel != null and is_instance_valid(_timeline_panel):
		return
	_timeline_panel = _build_timeline_panel()
	add_child(_timeline_panel)

func _build_timeline_panel() -> Control:
	var panel := Control.new()
	panel.name = "TimelinePanel"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Dim
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_child(dim)
	# Title
	var title := Label.new()
	title.text = "NIGHT TIMELINE"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 40.0
	title.offset_bottom = 80.0
	panel.add_child(title)
	# Subtitle
	var sub := Label.new()
	sub.text = "0:00 — 45:00"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.offset_top = 80.0
	sub.offset_bottom = 100.0
	panel.add_child(sub)
	# Legend
	var legend := Label.new()
	legend.text = "blue=phase   red=scare   green=item   yellow=ending"
	legend.add_theme_font_size_override("font_size", 12)
	legend.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.set_anchors_preset(Control.PRESET_CENTER_TOP)
	legend.offset_top = 102.0
	legend.offset_bottom = 120.0
	panel.add_child(legend)
	# The bar — anchored center-ish, 1000 wide.
	var bar_w := 1000.0
	var bar_x := (1152.0 - bar_w) * 0.5  # assume 1152 wide; tweak per viewport if needed
	var bar := ColorRect.new()
	bar.color = Color(0.1, 0.1, 0.12, 1.0)
	bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -bar_w * 0.5
	bar.offset_right = bar_w * 0.5
	bar.offset_top = 140.0
	bar.offset_bottom = 200.0
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_child(bar)
	# Track the events to place markers.
	var events: Array = []
	if _replay_log != null:
		events = _replay_log.get_last_run_events()
	# Compute timeline span (0..max seconds). Default to a full 45-minute night
	# so we render empty space for unseen sections.
	var span := TIMELINE_DEFAULT_SPAN_S
	for e in events:
		var t := float(e.get("night_time", 0.0))
		if t > span:
			span = t
	span = maxf(span, TIMELINE_DEFAULT_SPAN_S)
	# Place markers for each event.
	var marker_w := TIMELINE_MARKER_WIDTH
	for e in events:
		var t := float(e.get("night_time", 0.0))
		var frac := clampf(t / span, 0.0, 1.0)
		var x := -bar_w * 0.5 + frac * bar_w - marker_w * 0.5
		var marker := Button.new()
		marker.flat = true
		marker.set_anchors_preset(Control.PRESET_CENTER_TOP)
		marker.offset_left = x
		marker.offset_right = x + marker_w
		marker.offset_top = 130.0
		marker.offset_bottom = 210.0
		var kind := String(e.get("kind", ""))
		marker.color = _marker_color(kind)
		# Use a tooltip / hover panel for the detail. We attach a popup-like
		# label that updates when the marker is clicked.
		marker.focus_mode = Control.FOCUS_NONE
		marker.pressed.connect(_on_marker_pressed.bind(e))
		panel.add_child(marker)
	# Hover detail label (centered).
	var hover := Label.new()
	hover.name = "HoverDetail"
	hover.text = ""
	hover.add_theme_font_size_override("font_size", 14)
	hover.add_theme_color_override("font_color", Color(0.9, 0.85, 0.75))
	hover.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hover.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hover.set_anchors_preset(Control.PRESET_CENTER)
	hover.offset_left = -400.0
	hover.offset_right = 400.0
	hover.offset_top = 80.0
	hover.offset_bottom = 140.0
	panel.add_child(hover)
	# Close
	var close := Button.new()
	close.flat = true
	close.text = "BACK"
	close.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	close.offset_left = -80.0
	close.offset_right = 80.0
	close.offset_top = -90.0
	close.offset_bottom = -50.0
	close.add_theme_font_size_override("font_size", 22)
	close.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	close.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void:
		if is_instance_valid(panel):
			panel.queue_free())
	panel.add_child(close)
	return panel

func _on_marker_pressed(entry: Dictionary) -> void:
	var panel := _timeline_panel
	if panel == null or not is_instance_valid(panel):
		return
	var hover := panel.get_node_or_null("HoverDetail") as Label
	if hover == null:
		return
	var label := String(entry.get("label", ""))
	var detail := String(entry.get("detail", ""))
	var ts := _format_time(float(entry.get("night_time", 0.0)))
	var kind := String(entry.get("kind", ""))
	hover.text = "[%s] %s\n@ %s — %s" % [kind.to_upper(), label, ts, detail if detail != "" else "—"]

func _marker_color(kind: String) -> Color:
	match kind:
		"phase": return Color(0.4, 0.7, 1.0)
		"scare": return Color(0.95, 0.35, 0.35)
		"item": return Color(0.45, 0.95, 0.55)
		"ending": return Color(0.95, 0.85, 0.35)
		"ambient": return Color(0.7, 0.65, 0.6)
		_: return Color(1, 1, 1)

# -----------------------------------------------------------------------------
# Close / dismiss
# -----------------------------------------------------------------------------
func _close() -> void:
	if _timeline_panel != null and is_instance_valid(_timeline_panel):
		_timeline_panel.queue_free()
		_timeline_panel = null
	queue_free()

func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		# Clicks on the dim background close the panel.
		_close()

func _unhandled_input(event: InputEvent) -> void:
	# Esc closes the panel — gives the player a keyboard path even though
	# the REPLAY menu is layered on top of the main menu (no game state).
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()

func _game() -> Node:
	if Engine.has_singleton("Game") and Engine.get_singleton("Game") != null:
		return Engine.get_singleton("Game")
	var tree := get_tree()
	if tree != null and tree.root.has_node("Game"):
		return tree.root.get_node("Game")
	return null