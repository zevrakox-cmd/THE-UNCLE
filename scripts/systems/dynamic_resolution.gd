extends Node
## DynamicResolution (20 Nov, phones only): keep the chosen quality preset and hold the frame rate by moving only the 3D
## render resolution. Every second it reads the frame rate: under target -> the 3D view renders a step smaller (never
## below MIN_FACTOR of the preset's scale); comfortably over target for a few seconds -> a step back up. Textures,
## lights, effects and the HUD (2D, always native) are untouched, so Medium / High keep their look - only a busy moment
## (the rain at the porch, a chase) gets a slightly softer image instead of a stutter.
## Target 40 fps on budget phones, 50 on others, capped at 60.
##   Added by GraphicsSettings.apply_all on phones (named "DynamicResolution" under the root).
##
## [P1-04] Multi-knob governor. A sustained hot spell (the frame rate stuck at the 3D scale floor, or the platform's thermal
## headroom at or above THERMAL_HOT) steps ONE knob per HOT_AFTER_S, and a sustained calm spell gives one back:
##   level 0  nothing
##   level 1  lamp budget -1                        (light_budget.gd)
##   level 2  fps cap 30                            (Engine.max_fps)
##   level 3  torch shadow map off                  (the torch beam stays, only its shadow goes)
##   level 4  rain density capped at RAIN_CAP       (storm.gd reads Engine meta "perf_rain_cap")
##   level 5  3D scale held at MIN_FACTOR while hot (it climbs back when calm; level drops after 60 s calm)
## Thermal input: Android's PowerManager.getThermalHeadroom through a plugin singleton named PowerManager, when one exists
## (verify the plugin name and scale on the POCO C75: 1.0 is the throttle point). Without it the frame rate alone decides,
## as before. The 20 s hold per step is also the "at most one change per 20 s" rule of the soak gate (G3).

const Graphics := preload("res://scripts/systems/graphics_settings.gd")
const MIN_FACTOR := 0.65
const STEP_DOWN := 0.07
const STEP_UP := 0.04
const GOOD_WINDOWS := 3
const HOT_AFTER_S := 20.0
const COOL_AFTER_S := 60.0
const CAP_RECOVERY_MARGIN := 1.5
const MAX_LEVEL := 5
const LEVEL_LAMPS := 1
const LEVEL_CAP := 2
const LEVEL_TORCH := 3
const LEVEL_RAIN := 4
const LEVEL_SCALE := 5
const RAIN_CAP := 0.5
const THERMAL_HOT := 0.85        # headroom at or above this counts as hot (1.0 = throttle point; verify on device)
const RAIN_META := "perf_rain_cap"
const TORCH_META := "dr_torch_shadow_off"

var target_fps := 30.0
var factor := 1.0
var heat_level := 0               # 0 normal .. MAX_LEVEL, see the table above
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
	# GraphicsSettings.apply_all refreshes LightBudget / lights after calling us (and it re-applies the torch shadow).
	# Reapply active heat reduction after that synchronous settings pass.
	if heat_level > 0:
		_reapply_heat.call_deferred()


func _apply_target() -> void:
	var cap := _requested_cap
	if heat_level >= LEVEL_CAP and (cap == 0 or cap > 30):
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
	# Match GraphicsSettings.apply_scale: the Render scale option.
	return minf(1.0, Graphics.render_scale())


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


## Platform thermal headroom 0..1 (1 = throttle point) when a PowerManager plugin singleton gives one; -1 otherwise.
static func thermal_headroom() -> float:
	if Engine.has_singleton("PowerManager"):
		var pm: Object = Engine.get_singleton("PowerManager")
		if pm != null and pm.has_method("getThermalHeadroom"):
			var v := float(pm.call("getThermalHeadroom"))
			if not is_nan(v):
				return v
	return -1.0


func _thermal_hot() -> bool:
	var h := thermal_headroom()
	return h >= 0.0 and h >= THERMAL_HOT


func _evaluate_fps(fps: float) -> void:
	var hot_sig := _thermal_hot()
	# Hot (platform headroom, or a slow frame rate) steps the 3D scale down at every heat level, level 5 included.
	if fps < target_fps - 3.0 or hot_sig:
		factor = maxf(MIN_FACTOR, factor - STEP_DOWN)
		_good = 0
	elif fps >= _recovery_fps() and factor < 1.0:
		# Calm at any heat level: the scale may climb back even at level 5, because only hot blocks it.
		_good += 1
		if _good >= GOOD_WINDOWS:
			factor = minf(1.0, factor + STEP_UP)
			_good = 0
	else:
		_good = 0
	_thermal(fps, hot_sig)


## Loading samples must not carry into the next measurement window.
func settle() -> void:
	_warmup = 4.0
	_acc = 0.0
	_frames = 0
	_good = 0
	_hot_s = 0.0
	_cool_s = 0.0


# Load proxy: the frame rate stuck at the floor, or the platform's thermal headroom (when it exists).
func _thermal(fps: float, hot_sig: bool) -> void:
	var at_floor := factor <= MIN_FACTOR + 0.001
	if (at_floor and fps < target_fps - 3.0) or hot_sig:
		_hot_s += 1.0
		_cool_s = 0.0
	elif fps >= _recovery_fps():
		# Calm counts whatever the scale factor is; at level 5 it sits at the floor, so gating on factor stalled the cool-down.
		_cool_s += 1.0
		_hot_s = 0.0
	else:
		_hot_s = maxf(_hot_s - 0.5, 0.0)
		_cool_s = 0.0
	if _hot_s >= HOT_AFTER_S and heat_level < MAX_LEVEL:
		_set_heat(heat_level + 1)
	elif _cool_s >= COOL_AFTER_S and heat_level > 0:
		_set_heat(heat_level - 1)


func _reapply_heat() -> void:
	_apply_heat_budget()
	_apply_heat_torch()
	_apply_heat_rain()


func _apply_heat_budget() -> void:
	var lb := get_tree().root.get_node_or_null("LightBudget")
	if lb != null:
		lb.call("refresh_budget")   # also restores the full budget when the heat level drops back to 0
		if heat_level >= LEVEL_LAMPS:
			lb.set("budget", maxi(1, int(lb.get("budget")) - 1))   # P0-07 budgets start at 2: never raise one


## Level 3+: the torch's shadow map goes; the beam itself stays. Restored when the level drops below 3.
func _apply_heat_torch() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return
	var fl = p.get("flashlight")
	if not (fl is SpotLight3D):
		return
	var torch := fl as SpotLight3D
	if heat_level >= LEVEL_TORCH:
		if torch.shadow_enabled:
			torch.set_meta(TORCH_META, true)
			torch.shadow_enabled = false
	elif torch.has_meta(TORCH_META):
		torch.remove_meta(TORCH_META)
		torch.shadow_enabled = true


## Level 4+: the rain sheets (storm.gd) render at most RAIN_CAP density. Cleared below level 4.
func _apply_heat_rain() -> void:
	if heat_level >= LEVEL_RAIN:
		Engine.set_meta(RAIN_META, RAIN_CAP)
	elif Engine.has_meta(RAIN_META):
		Engine.remove_meta(RAIN_META)


func _set_heat(level: int) -> void:
	var previous_cap := _effective_cap
	heat_level = level
	_good = 0
	_hot_s = 0.0
	_cool_s = 0.0
	_apply_target()
	if level >= LEVEL_CAP and (previous_cap == 0 or previous_cap > _effective_cap):
		factor = minf(1.0, factor + 0.15)
	_reapply_heat()
	print("[DynRes] heat level %d: max_fps %d, target %d, thermal %.2f" % [level, Engine.max_fps, int(target_fps), thermal_headroom()])
