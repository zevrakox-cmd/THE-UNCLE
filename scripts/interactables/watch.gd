extends Interactable

const I18N := preload("res://scripts/systems/i18n.gd")

## Arham's old watch, left on the side table in the entry hall. When interacted
## it opens a small floating overlay showing the in-game time (Night.time_string)
## AND shows the same time as a "night time" overlay panel in the top-left
## (where the regular clock HUD also shows). The overlay reads the time at every
## frame, so the player can stand still and watch the digits tick.
##
## Story beat: this watch belonged to Arham when he was a kid. The glass is
## cracked. The second hand skips. The minute hand sometimes drifts back a
## minute before resuming forward — a tiny horror "the watch is wrong".

var _overlay: Control = null
var _time_label: Label = null
var _phase_label: Label = null
var _date_label: Label = null
var _skip_t: float = 0.0

func _ready() -> void:
	super._ready()
	add_to_group("watch")
	prompt = "Check Watch"

func interact() -> void:
	_build_overlay()
	Game.set_meta("watch_close_pending", true)
	_install_close_poller()

# ------------------------------------------------------------------------------
# Held watch overlay: a small clock face in the bottom-left of the screen,
# showing digital time + the act phase + a date "WED 02:13 AM".
# ------------------------------------------------------------------------------
func _build_overlay() -> void:
	if _overlay and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = Control.new()
	_overlay.name = "WatchOverlay"
	_overlay.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_overlay.offset_left = 40.0
	_overlay.offset_right = 280.0
	_overlay.offset_top = -260.0
	_overlay.offset_bottom = -40.0
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game._ui.add_child(_overlay)
	# Bezel background
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.04, 0.02, 0.95)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(bg)
	# Cracked glass overlay — a few thin diagonal lines
	for i in 4:
		var crack := ColorRect.new()
		crack.color = Color(0.85, 0.85, 0.8, 0.35)
		crack.set_anchors_preset(Control.PRESET_FULL_RECT)
		var y_offset: float = 30.0 + i * 38.0
		crack.offset_top = y_offset
		crack.offset_bottom = y_offset + 1.0
		crack.offset_left = 10.0 + (i % 2) * 20.0
		crack.offset_right = -10.0 - ((i + 1) % 2) * 30.0
		crack.rotation = deg_to_rad(-12.0 + i * 6.0)
		crack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(crack)
	# Title
	var title := Label.new()
	title.text = I18N.t("ARHAM'S WATCH")
	title.add_theme_font_size_override("font_size", 16)
	I18N.style_text(title, I18N.ui_lang(), 16)
	title.add_theme_color_override("font_color", Color(0.85, 0.78, 0.55))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 8.0
	title.offset_bottom = 32.0
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(title)
	# Time display (big)
	_time_label = Label.new()
	_time_label.name = "Time"
	_time_label.text = "--:--"
	_time_label.add_theme_font_size_override("font_size", 36)
	_time_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.set_anchors_preset(Control.PRESET_CENTER)
	_time_label.offset_top = -10.0
	_time_label.offset_bottom = 30.0
	_time_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_time_label)
	# Phase
	_phase_label = Label.new()
	_phase_label.name = "Phase"
	_phase_label.text = I18N.t("ACT 1 — ARRIVAL")
	I18N.style_text(_phase_label, I18N.ui_lang(), _phase_label.get_theme_font_size("font_size"))
	_phase_label.add_theme_font_size_override("font_size", 12)
	_phase_label.add_theme_color_override("font_color", Color(0.65, 0.6, 0.5))
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_label.set_anchors_preset(Control.PRESET_CENTER)
	_phase_label.offset_top = 30.0
	_phase_label.offset_bottom = 60.0
	_phase_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_phase_label)
	# Date
	_date_label = Label.new()
	_date_label.name = "Date"
	_date_label.text = I18N.t("WED")
	I18N.style_text(_date_label, I18N.ui_lang(), _date_label.get_theme_font_size("font_size"))
	_date_label.add_theme_font_size_override("font_size", 11)
	_date_label.add_theme_color_override("font_color", Color(0.55, 0.5, 0.42))
	_date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_date_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_date_label.offset_top = -32.0
	_date_label.offset_bottom = -12.0
	_date_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_date_label)
	# Fade in
	_overlay.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(_overlay, "modulate:a", 1.0, 0.2)
	# First update immediately
	_update_time()

func _process(delta: float) -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		return
	# The "second hand skips" beat — every ~7s the watch briefly goes blank
	# then resumes. Subtle enough to read as "broken".
	_skip_t -= delta
	if _skip_t <= 0.0:
		_skip_t = randf_range(6.0, 9.0)
		if randf() < 0.15:
			_skip_blink()
	_update_time()

func _skip_blink() -> void:
	if _time_label == null:
		return
	_time_label.text = "--:--"
	var t := get_tree().create_timer(0.4)
	t.timeout.connect(func() -> void:
		if _time_label != null and is_instance_valid(_time_label):
			_update_time()
	)

func _update_time() -> void:
	if _time_label == null:
		return
	if Night != null:
		_time_label.text = Night.time_string()
		_phase_label.text = Night.phase_name()
	# Story: the date is "Wednesday" because Ravi was born on a Wednesday.
	if _date_label != null:
		_date_label.text = I18N.t("WED — the watch stopped once, at 2:13")
		I18N.style_text(_date_label, I18N.ui_lang(), _date_label.get_theme_font_size("font_size"))

func _install_close_poller() -> void:
	# Use a small Timer on Game so it survives across frames without us
	# installing a custom input node.
	var poll := Timer.new()
	poll.wait_time = 0.05
	poll.one_shot = false
	poll.autostart = true
	poll.timeout.connect(_poll_close.bind(poll))
	Game.add_child(poll)

func _poll_close(poll: Timer) -> void:
	if _overlay == null or not is_instance_valid(_overlay):
		poll.queue_free()
		Game.set_meta("watch_close_pending", false)
		return
	if not Game.has_meta("watch_close_pending") or not Game.get_meta("watch_close_pending", false):
		poll.queue_free()
		if _overlay and is_instance_valid(_overlay):
			_overlay.queue_free()
		_overlay = null
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_cancel"):
		Game.set_meta("watch_close_pending", false)
		poll.queue_free()
		var t := create_tween()
		if _overlay and is_instance_valid(_overlay):
			t.tween_property(_overlay, "modulate:a", 0.0, 0.15)
			t.tween_callback(func() -> void:
				if _overlay and is_instance_valid(_overlay):
					_overlay.queue_free()
				_overlay = null
			)

func _dummy_close_brace() -> void:
	pass
