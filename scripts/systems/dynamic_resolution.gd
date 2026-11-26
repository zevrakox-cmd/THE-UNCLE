extends Node
## DynamicResolution (20 Nov, phones only): keep the chosen quality preset and hold the frame rate by moving only the 3D
## render resolution. Every second it reads the frame rate: under target -> the 3D view renders a step smaller (never
## below MIN_FACTOR of the preset's scale); comfortably over target for a few seconds -> a step back up. Textures,
## lights, effects and the HUD (2D, always native) are untouched, so Medium / High keep their look - only a busy moment
## (the rain at the porch, a chase) gets a slightly softer image instead of a stutter.
## Target 40 fps on budget phones, 50 on others, capped at 60.
##   Added by GraphicsSettings.apply_all on phones (named "DynamicResolution" under the root).

const Graphics := preload("res://scripts/systems/graphics_settings.gd")
const MIN_FACTOR := 0.65
const STEP_DOWN := 0.07
const STEP_UP := 0.04
const GOOD_WINDOWS := 3
const HOT_AFTER_S := 20.0
const COOL_AFTER_S := 60.0
const CAP_RECOVERY_MARGIN := 1.5

var target_fps := 30.0
var factor := 1.0
var heat_level := 0               # 0 normal, 1 lamp budget -1, 2 also a 30 fps cap
var _requested_cap := 0
var _effective_cap := 0
var _device_tier := 0
var _acc := 0.0
var _frames := 0
var _good := 0
var _warmup := 4.0
var _hot_s := 0.0
var _cool_s := 0.0


func _ready() -> void:
	name = "DynamicResolution"
	process_mode = Node.PROCESS_MODE_ALWAYS
	refresh_target()


## The configured cap is separate from the governor's temporary effective cap.
func refresh_target() -> void:
	_device_tier = Graphics.device_tier()
	_requested_cap = Graphics.fps_cap()
	_apply_target()
	# GraphicsSettings.apply_all refreshes LightBudget after calling us.
	# Reapply active heat reduction after that synchronous settings pass.
	if heat_level > 0:
		_apply_heat_budget.call_deferred()


func _apply_target() -> void:
	var cap := _requested_cap
	if heat_level >= 2 and (cap == 0 or cap > 30):
		cap = 30
	var target := 40.0 if _device_tier <= 0 else 50.0
	if cap > 0:
		target = minf(target, float(cap) - 2.0)
	if _effective_cap != cap or not is_equal_approx(target_fps, target):
		_acc = 0.0
		_frames = 0
		_good = 0
		_hot_s = 0.0
		_cool_s = 0.0
	_effective_cap = cap
	target_fps = target
	Engine.max_fps = cap


## Hysteresis must fit below the cap: a 30 FPS device cannot recover at 34 FPS.
func _recovery_fps() -> float:
	var threshold := target_fps + 6.0
	return minf(threshold, float(_effective_cap) - CAP_RECOVERY_MARGIN) if _effective_cap > 0 else threshold


func _base_scale() -> float:
	# Match GraphicsSettings.apply_scale, including the Strong PSX preset and accessibility override.
	var a := get_tree().root.get_node_or_null("A11y")
	var psx := a == null or a.get("psx_effects_enabled") == null or bool(a.get("psx_effects_enabled"))
	var look_scale := float(Graphics.PSX_RES_FACTOR[Graphics.psx_level()]) if psx else 1.0
	return minf(1.0, look_scale * Graphics.render_scale())


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _warmup > 0.0:
		_warmup -= delta
		return
	_acc += delta
	_frames += 1
	if _acc < 1.0:
		return
	var fps := float(_frames) / _acc
	_acc = 0.0
	_frames = 0
	var before := factor
	_evaluate_fps(fps)
	var want := _base_scale() * factor
	if absf(get_tree().root.scaling_3d_scale - want) > 0.005:
		get_tree().root.scaling_3d_scale = want
	if absf(before - factor) > 0.001 and OS.is_debug_build():
		print("[DynRes] %.0f fps -> 3D scale %.2f" % [fps, want])


func _evaluate_fps(fps: float) -> void:
	if fps < target_fps - 3.0:
		factor = maxf(MIN_FACTOR, factor - STEP_DOWN)
		_good = 0
	elif fps >= _recovery_fps() and factor < 1.0:
		_good += 1
		if _good >= GOOD_WINDOWS:
			factor = minf(1.0, factor + STEP_UP)
			_good = 0
	else:
		_good = 0
	_thermal(fps)


## Loading samples must not carry into the next measurement window.
func settle() -> void:
	_warmup = 4.0
	_acc = 0.0
	_frames = 0
	_good = 0
	_hot_s = 0.0
	_cool_s = 0.0


# FPS-based load proxy only, not OS temperature/thermal status.
func _thermal(fps: float) -> void:
	if factor <= MIN_FACTOR + 0.001 and fps < target_fps - 3.0:
		_hot_s += 1.0
		_cool_s = 0.0
	elif factor >= 0.999 and fps >= _recovery_fps():
		_cool_s += 1.0
		_hot_s = 0.0
	else:
		_hot_s = maxf(_hot_s - 0.5, 0.0)
		_cool_s = 0.0
	if _hot_s >= HOT_AFTER_S and heat_level < 2:
		_set_heat(heat_level + 1)
	elif _cool_s >= COOL_AFTER_S and heat_level > 0:
		_set_heat(heat_level - 1)


func _apply_heat_budget() -> void:
	var lb := get_tree().root.get_node_or_null("LightBudget")
	if lb != null:
		lb.call("refresh_budget")
		lb.set("budget", maxi(3, int(lb.get("budget")) - (1 if heat_level >= 1 else 0)))


func _set_heat(level: int) -> void:
	var previous_cap := _effective_cap
	heat_level = level
	_good = 0
	_hot_s = 0.0
	_cool_s = 0.0
	_apply_target()
	if level >= 2 and (previous_cap == 0 or previous_cap > _effective_cap):
		factor = minf(1.0, factor + 0.15)
	_apply_heat_budget()
	print("[DynRes] heat level %d: max_fps %d, target %d" % [level, Engine.max_fps, int(target_fps)])
