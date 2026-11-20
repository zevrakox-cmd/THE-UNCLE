extends CanvasLayer
## FpsOverlay (20 Nov): the release build's phone readout, so a tester can report real numbers (the full Perf monitor
## is debug-only). Three fingers on the screen at once toggle it. Twice a second: average fps, the worst frame of that
## half-second, the 3D render scale the governor chose, the quality preset, how many lamps light the view, draw calls.
## Costs nothing while hidden. Added by GraphicsSettings.apply_all on phones in release builds.

const PRESETS := ["Low", "Medium", "High", "Ultra"]

var _label: Label = null
var _acc := 0.0
var _frames := 0
var _worst := 0.0
var _touches := {}


func _ready() -> void:
	name = "FpsOverlay"
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(14, 10)
	_label.add_theme_font_size_override("font_size", 22)
	_label.add_theme_color_override("font_color", Color(0.93, 0.9, 0.82))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	_label.add_theme_constant_override("outline_size", 5)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	visible = false
	set_process(false)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = true
			if _touches.size() >= 3:
				_touches.clear()
				visible = not visible
				set_process(visible)
				_acc = 0.0
				_frames = 0
				_worst = 0.0
		else:
			_touches.erase(t.index)


func _process(delta: float) -> void:
	_acc += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if _acc < 0.5:
		return
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	var lit := 0
	var lb := get_tree().root.get_node_or_null("LightBudget")
	if lb != null:
		lit = (lb.get("_on") as Dictionary).size()
	var ls := load("res://scripts/ui/loading_screen.gd") as GDScript
	var last_load := float(ls.get("last_load_s")) if ls != null else 0.0
	_label.text = "%.0f fps   worst %.0f ms   load %.0f s\n3D %.0f%%   %s   lamps %d   draws %d" % [
		_frames / _acc, _worst * 1000.0, last_load, get_tree().root.scaling_3d_scale * 100.0,
		PRESETS[clampi(int(gs.call("current_tier")), 0, 3)], lit,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
	_acc = 0.0
	_frames = 0
	_worst = 0.0
