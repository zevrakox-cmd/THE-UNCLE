extends Control
## Studio splash (shown before the main menu): the studio mark, then a short content notice. Any key / click skips.
## Change STUDIO_NAME to rename the studio.

const UI := preload("res://scripts/ui/chilla_ui.gd")
const MENU := "res://scenes/ui/main_menu.tscn"
const FIRST_RUN := "res://scenes/ui/first_run.tscn"
const STUDIO_NAME := "LASHARY STUDIO"
const NOTICE := "This game contains horror themes, sudden loud sounds, flashing lights and blood.\nPlay in the dark with headphones, or switch on the safety options in Settings."

var _done := false
var _name_label: Label
var _sub_label: Label
var _notice: Label
var _static: ColorRect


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
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	center.add_child(col)
	_name_label = UI.label(STUDIO_NAME, 72, UI.BONE, true)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.modulate.a = 0.0
	col.add_child(_name_label)
	_sub_label = UI.label("PRESENTS", 16, UI.BLOOD_HI)
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.modulate.a = 0.0
	col.add_child(_sub_label)
	_notice = UI.label(NOTICE, 18, UI.DIM)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.modulate.a = 0.0
	_notice.set_anchors_preset(Control.PRESET_CENTER)
	col.add_child(_notice)
	_notice.visible = false
	_static = ColorRect.new()
	_static.color = Color(1, 1, 1, 0.0)
	_static.set_anchors_preset(Control.PRESET_FULL_RECT)
	_static.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_static)
	add_child(UI.scanlines(0.25))
	_run()


func _run() -> void:
	await get_tree().create_timer(0.9).timeout
	if _done: return
	_hit(0.5)
	var tw := create_tween()
	tw.tween_property(_name_label, "modulate:a", 1.0, 0.45)
	tw.parallel().tween_property(_sub_label, "modulate:a", 1.0, 1.4)
	await tw.finished
	# a faint glitch flicker while the mark holds
	for i in 3:
		if _done: return
		await get_tree().create_timer(0.55).timeout
		_name_label.modulate.a = 0.35
		await get_tree().create_timer(0.05).timeout
		_name_label.modulate.a = 1.0
	await get_tree().create_timer(0.7).timeout
	if _done: return
	var out := create_tween()
	out.tween_property(_name_label, "modulate:a", 0.0, 0.6)
	out.parallel().tween_property(_sub_label, "modulate:a", 0.0, 0.6)
	await out.finished
	if _done: return
	_name_label.visible = false
	_sub_label.visible = false
	_notice.visible = true
	var inn := create_tween()
	inn.tween_property(_notice, "modulate:a", 1.0, 0.8)
	await get_tree().create_timer(3.0).timeout
	_go()


## Soft low hit under the logo (procedural, no asset).
func _hit(vol: float) -> void:
	var rate := 22050
	var n := int(1.6 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(rate)
		var v := sin(TAU * 55.0 * t) * exp(-t * 2.2) * 0.8 + sin(TAU * 110.0 * t) * exp(-t * 3.0) * 0.3 + sin(TAU * 880.0 * t) * exp(-t * 6.0) * 0.12
		data.encode_s16(i * 2, int(clampf(v * vol, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	var p := AudioStreamPlayer.new()
	p.stream = w
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
		_go()


func _go() -> void:
	if _done:
		return
	_done = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var a11y := get_node_or_null("/root/A11y")
	var seen: bool = a11y != null and bool(a11y.get("first_run_done"))
	preload("res://scripts/ui/loading_screen.gd").go(get_tree(), MENU if seen else FIRST_RUN)
