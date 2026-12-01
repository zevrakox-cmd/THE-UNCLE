extends RefCounted
## [Enter House stutter] A shared per-frame time budget for the start-up builders that run under the loading screen
## (house collision, the intro's forest road, the petrol station...). Each builder checks it inside its loops and yields
## to the next frame once the frame's builder work passes BUDGET_US, so the loader keeps animating:
##   const Slice := preload("res://scripts/systems/load_slice.gd")
##   if Slice.due(): await get_tree().process_frame
## The budget is shared: several builders running in the same frame split one budget between them.

const BUDGET_US := 8000

static var _frame := -1
static var _t0 := 0


## True once this frame's builder work is over budget.
## [P0-01] the clock starts when the frame's coroutines start (process_frame, before the builders resume), so a step that
## ran before the first check of the frame (a resumed builder's first item, a staged add) counts too; before, the first
## call of a frame started it. Until that hook is in, the first call of a frame starts the clock and returns false.
static func due(budget_us: int = BUDGET_US) -> bool:
	_hook()
	var f := Engine.get_process_frames()
	var now := Time.get_ticks_usec()
	if f == _quiet_frame:
		return true
	if f != _frame:
		_frame = f
		_t0 = now
		return false
	return now - _t0 > budget_us


## [P0-01] the loading screen calls this as it switches scenes: the switch's own frame ends with the new scene's whole
## _ready chain, so the frame after it gets no budgeted start-up work (every due() is true, every step() waits a frame).
static var _quiet_frame := -1


static func quiet_next_frame() -> void:
	_quiet_frame = Engine.get_process_frames() + 1


static var _hooked := false


static func _hook() -> void:
	if _hooked:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_hooked = true
	tree.process_frame.connect(func() -> void:
		_frame = Engine.get_process_frames()
		_t0 = Time.get_ticks_usec())


## [P0-01] profile mode (user arg --load-profile): `t = Slice.lap("station phone", t)` prints a start-up step that took
## over LAP_MS on the main thread, with the frame it ran in. Costs nothing otherwise.
static var profile := "--load-profile" in OS.get_cmdline_user_args()
const LAP_MS := 4.0


static func lap(label: String, t0_usec: int) -> int:
	var now := Time.get_ticks_usec()
	if profile and (now - t0_usec) / 1000.0 > LAP_MS:
		print("[LoadProfile] frame %d: %s %.1f ms" % [Engine.get_process_frames(), label, (now - t0_usec) / 1000.0])
	return now


## Awaitable form: `await Slice.step(get_tree())` waits for the next frame only when the budget is spent.
static func step(tree: SceneTree, budget_us: int = BUDGET_US) -> void:
	if tree != null and due(budget_us):
		await tree.process_frame
