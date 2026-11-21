extends Node
## DynamicResolution (20 Nov, phones only): keep the chosen quality preset and hold the frame rate by moving only the 3D
## render resolution. Every second it reads the frame rate: under target -> the 3D view renders a step smaller (never
## below MIN_FACTOR of the preset's scale); comfortably over target for a few seconds -> a step back up. Textures,
## lights, effects and the HUD (2D, always native) are untouched, so Medium / High keep their look - only a busy moment
## (the rain at the porch, a chase) gets a slightly softer image instead of a stutter.
## Target 40 fps on budget phones, 50 on others, capped at 60.
##   Added by GraphicsSettings.apply_all on phones (named "DynamicResolution" under the root).

const MIN_FACTOR := 0.65
const STEP_DOWN := 0.07
const STEP_UP := 0.04
const GOOD_WINDOWS := 3            # seconds over target before stepping up

var target_fps := 30.0
var factor := 1.0
var _acc := 0.0
var _frames := 0
var _good := 0
var _warmup := 4.0                 # loading spikes are not the game's frame rate


func _ready() -> void:
	name = "DynamicResolution"
	process_mode = Node.PROCESS_MODE_ALWAYS
	refresh_target()


## The player's frame-rate cap (Settings) sets the ceiling; the target stays just under it (30 cap -> 28).
func refresh_target() -> void:
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	var tier := int(gs.call("device_tier"))
	var cap := int(gs.call("fps_cap"))
	Engine.max_fps = cap
	# the developer's target: 40-60 fps on every phone; the governor trades 3D resolution for it, never the preset
	target_fps = 40.0 if tier <= 0 else 50.0
	if cap > 0:
		target_fps = minf(target_fps, float(cap) - 2.0)
	print("[DynRes] phone tier %d: target %d fps, max_fps %d" % [tier, int(target_fps), Engine.max_fps])


func _base_scale() -> float:
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	return minf(1.0, float(gs.call("render_scale")))


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _warmup > 0.0:
		_warmup -= delta
		_acc = 0.0
		_frames = 0
		return
	_acc += delta
	_frames += 1
	if _acc < 1.0:
		return
	var fps := float(_frames) / _acc
	_acc = 0.0
	_frames = 0
	var before := factor
	if fps < target_fps - 3.0:
		factor = maxf(MIN_FACTOR, factor - STEP_DOWN)
		_good = 0
	elif fps > target_fps + 6.0 and factor < 1.0:
		_good += 1
		if _good >= GOOD_WINDOWS:
			factor = minf(1.0, factor + STEP_UP)
			_good = 0
	else:
		_good = 0
	_thermal(fps)
	var want := _base_scale() * factor
	if absf(get_tree().root.scaling_3d_scale - want) > 0.005:
		get_tree().root.scaling_3d_scale = want
	if absf(before - factor) > 0.001 and OS.is_debug_build():
		print("[DynRes] %.0f fps -> 3D scale %.2f" % [fps, want])


## A loading screen / scene change: restart the warm-up so its spikes do not shrink the image.
func settle() -> void:
	_warmup = 4.0


# ---- [21 Nov] heat step-down ---------------------------------------------------------------------------------------
# A phone that heats up throttles its CPU / GPU after a few minutes: the frame rate sinks and the resolution above
# reaches its floor and stays there. Held at the floor and still under target for 20 s, the game steps down early
# (before the throttling gets worse): 1) one lamp fewer in the light budget, 2) a steady 30 fps cap (smooth 30 reads
# better than a jittery 35 and runs cooler). 60 s comfortably over target at full resolution steps back up.
const HOT_AFTER_S := 20.0
const COOL_AFTER_S := 60.0
var heat_level := 0               # 0 normal, 1 lamp budget -1, 2 also a 30 fps cap
var _hot_s := 0.0
var _cool_s := 0.0

func _thermal(fps: float) -> void:
	if factor <= MIN_FACTOR + 0.001 and fps < target_fps - 3.0:
		_hot_s += 1.0
		_cool_s = 0.0
	elif factor >= 0.999 and fps > target_fps + 6.0:
		_cool_s += 1.0
		_hot_s = 0.0
	else:
		_hot_s = maxf(_hot_s - 0.5, 0.0)
	if _hot_s >= HOT_AFTER_S and heat_level < 2:
		_set_heat(heat_level + 1)
		_hot_s = 0.0
	elif _cool_s >= COOL_AFTER_S and heat_level > 0:
		_set_heat(heat_level - 1)
		_cool_s = 0.0


func _set_heat(level: int) -> void:
	heat_level = level
	var lb := get_tree().root.get_node_or_null("LightBudget")
	if lb != null:
		lb.call("refresh_budget")
		lb.set("budget", maxi(3, int(lb.get("budget")) - (1 if level >= 1 else 0)))
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	var cap := int(gs.call("fps_cap"))
	if level >= 2:
		Engine.max_fps = 30 if cap == 0 or cap > 30 else cap
		target_fps = 28.0
		factor = minf(1.0, factor + 0.15)   # at 30 the resolution can come back up a little
	else:
		refresh_target()
	print("[DynRes] heat level %d: lamps %s, max_fps %d, target %d" % [level, str(lb.get("budget")) if lb != null else "-", Engine.max_fps, int(target_fps)])
