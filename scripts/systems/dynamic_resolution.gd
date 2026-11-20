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
	var want := _base_scale() * factor
	if absf(get_tree().root.scaling_3d_scale - want) > 0.005:
		get_tree().root.scaling_3d_scale = want
	if absf(before - factor) > 0.001 and OS.is_debug_build():
		print("[DynRes] %.0f fps -> 3D scale %.2f" % [fps, want])


## A loading screen / scene change: restart the warm-up so its spikes do not shrink the image.
func settle() -> void:
	_warmup = 4.0
