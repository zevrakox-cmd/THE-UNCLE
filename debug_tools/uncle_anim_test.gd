extends SceneTree
## Headless test for the Uncle AnimationTree wiring (plan P1-07): the state-to-node mapping, the speed blend,
## one-shot completion (grab returns to Locomotion and emits oneshot_finished), and the LOD tier choice.
## Run: godot --headless --path . -s res://debug_tools/uncle_anim_test.gd
## Exit code 0 when every check passes, 1 otherwise. No window is opened.

const Driver := preload("res://scripts/characters/uncle_anim_driver.gd")
const Lod := preload("res://scripts/systems/anim_lod.gd")

var _fails := 0
var _passes := 0


func check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("PASS ", label)
	else:
		_fails += 1
		print("FAIL ", label)


var _frames := 0


func _init() -> void:
	_test_mapping()


## The scene part runs from the first frame, when the root window is in the tree.
func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_test_tree()
	print("RESULT pass=%d fail=%d" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)
	return false


func _test_mapping() -> void:
	check(Driver.node_for_state(&"chase", 2.9, &"Locomotion", false) == &"Locomotion", "chase at run speed -> Locomotion")
	check(Driver.node_for_state(&"chase", 0.1, &"Locomotion", false) == &"Lurk", "chase stopped -> Lurk")
	check(Driver.node_for_state(&"chase", 0.3, &"Lurk", false) == &"Lurk", "chase 0.3 from Lurk stays Lurk (hysteresis)")
	check(Driver.node_for_state(&"chase", 0.5, &"Lurk", false) == &"Locomotion", "chase 0.5 from Lurk -> Locomotion")
	check(Driver.node_for_state(&"chase", 0.3, &"Locomotion", false) == &"Locomotion", "chase 0.3 from Locomotion keeps moving")
	check(Driver.node_for_state(&"search", 0.2, &"Locomotion", true) == &"Lurk", "stalking slow -> Lurk")
	check(Driver.node_for_state(&"search", 1.0, &"Lurk", true) == &"Locomotion", "stalking at 1.0 m/s -> Locomotion")
	check(Driver.node_for_state(&"search", 0.2, &"Locomotion", false) == &"Locomotion", "searching without stalk -> Locomotion")
	check(Driver.node_for_state(&"patrol", 0.0, &"Lurk", false) == &"Locomotion", "patrol at a waypoint -> Locomotion (idle blend)")
	check(Driver.node_for_state(&"dormant", 0.0, &"Locomotion", false) == &"Locomotion", "dormant -> Locomotion")
	check(Driver.node_for_state(&"encounter", 0.0, &"Lurk", false) == &"Locomotion", "encounter -> Locomotion (idle blend)")
	check(Driver.blend_speed_for(&"dormant", 2.0) == 0.0, "dormant blend is 0 whatever the speed")
	check(Driver.blend_speed_for(&"encounter", 2.0) == 0.0, "encounter blend is 0 whatever the speed")
	check(Driver.blend_speed_for(&"chase", 4.0) == Driver.RUN_REF, "blend clamps to the run reference")
	check(Driver.blend_speed_for(&"patrol", 1.0) == 1.0, "blend passes walk speed through")
	check(absf(Driver.gait_target_scale(Driver.WALK_REF) - 1.0) < 0.001, "walk reference gives clock scale 1")
	check(absf(Driver.gait_target_scale(Driver.RUN_REF) - 1.0) < 0.001, "run reference gives clock scale 1")
	check(Driver.gait_target_scale(0.0) == 1.0, "standing gives clock scale 1")
	check(Driver.gait_target_scale(0.6) == Driver.SCALE_MIN, "slow walk clamps to the minimum scale")
	check(Driver.oneshot_node_for(&"grab") == &"Grab", "grab -> Grab state")
	check(Driver.oneshot_node_for(&"search_low") == &"SearchLow", "search_low -> SearchLow state")
	check(Driver.oneshot_node_for(&"walk") == &"", "walk is not a one-shot")
	check(Driver.is_shot_node(&"Flinch") and not Driver.is_shot_node(&"Lurk"), "shot node set is exact")
	check(Lod.pick_tier(3.0, true, false) == 0, "LOD: near and on screen -> T0")
	check(Lod.pick_tier(12.0, true, false) == 1, "LOD: 12 m on screen -> T1")
	check(Lod.pick_tier(30.0, true, false) == 2, "LOD: 30 m on screen -> T2")
	check(Lod.pick_tier(3.0, false, false) == 3, "LOD: off screen, no one-shot -> T3")
	check(Lod.pick_tier(30.0, false, true) == 1, "LOD: one-shot far and off screen -> T1, never frozen")
	check(Lod.pick_tier(3.0, true, true) == 0, "LOD: one-shot near and on screen -> T0")


func _test_tree() -> void:
	var root := Node3D.new()
	root.name = "TestRoot"
	get_root().add_child(root)
	var model := Node3D.new()
	model.name = "Model"
	root.add_child(model)
	var ap := AnimationPlayer.new()
	ap.name = "GuestAnimationPlayer"
	model.add_child(ap)
	var drv: Node = Driver.new()
	drv.name = "Driver"
	model.add_child(drv)
	check(bool(drv.call("setup", ap)), "driver setup builds the AnimationTree")
	var tree: AnimationTree = drv.get("tree")
	check(tree != null and tree.active, "tree is active after setup")
	check(tree != null and tree.tree_root is AnimationNodeStateMachine, "tree root is the state machine")
	check(tree != null and tree.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "tree is in manual callback mode")
	check(ap.has_animation("grab") and ap.has_animation("chase") and ap.has_animation("lurk"), "library carries grab, chase, lurk")
	check(ap.get_animation("grab").loop_mode == Animation.LOOP_NONE, "grab does not loop")
	check(ap.get_animation("chase").loop_mode == Animation.LOOP_LINEAR, "chase loops")
	var pb: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
	check(pb != null, "playback object is available")
	if pb == null:
		root.free()
		return

	# state to node, driven through the tree (cross-fades take up to 0.35 s; wait them out)
	drv.call("drive", &"chase", 2.9, false)
	_advance_until(drv, func() -> bool: return pb.get_current_node() == &"Locomotion", 1.0)
	check(pb.get_current_node() == &"Locomotion", "chase at 2.9 m/s plays Locomotion")
	check(absf(float(tree.get("parameters/Locomotion/blend_position")) - 2.9) < 0.001, "blend position follows speed")

	drv.call("drive", &"chase", 0.05, false)
	_advance_until(drv, func() -> bool: return pb.get_current_node() == &"Lurk", 1.0)
	check(pb.get_current_node() == &"Lurk", "chase at 0.05 m/s travels to Lurk")

	drv.call("drive", &"dormant", 1.5, false)
	_advance_until(drv, func() -> bool: return pb.get_current_node() == &"Locomotion", 1.0)
	check(pb.get_current_node() == &"Locomotion", "dormant travels back to Locomotion")
	check(absf(float(tree.get("parameters/Locomotion/blend_position"))) < 0.001, "dormant holds the blend at idle")

	# one-shot completion: grab plays, then returns to Locomotion and emits once
	var done: Array[StringName] = []
	drv.connect("oneshot_finished", func(shot: StringName) -> void: done.append(shot))
	check(bool(drv.call("play_oneshot", &"grab")), "grab one-shot starts")
	check(bool(drv.call("is_oneshot_playing")), "is_oneshot_playing right after play_oneshot")
	_advance_until(drv, func() -> bool: return Driver.is_shot_node(pb.get_current_node()), 1.0)
	check(pb.get_current_node() == &"Grab", "playback enters the Grab state")
	# drive() must not interrupt a playing one-shot
	drv.call("drive", &"chase", 2.9, false)
	drv.call("advance_by", 1.0 / 30.0)
	check(pb.get_current_node() == &"Grab", "drive() leaves a playing one-shot alone")
	var length: float = ap.get_animation("grab").length
	var t := 0.0
	while t < length + 2.0 and Driver.is_shot_node(pb.get_current_node()):
		drv.call("advance_by", 1.0 / 60.0)
		t += 1.0 / 60.0
	_advance_until(drv, func() -> bool: return pb.get_current_node() == &"Locomotion", 1.0)
	check(pb.get_current_node() == &"Locomotion", "grab returns to Locomotion after %.2f s" % length)
	check(done.size() == 1 and done[0] == &"grab", "oneshot_finished emitted once for grab")
	check(not bool(drv.call("is_oneshot_playing")), "no one-shot is reported after completion")

	# every other one-shot starts from Locomotion, and from Lurk, and finishes back in Locomotion
	for clip in [&"attack", &"search_door", &"search_low", &"flinch"]:
		check(bool(drv.call("play_oneshot", clip)), "%s starts" % clip)
		_advance_until(drv, func() -> bool: return Driver.is_shot_node(pb.get_current_node()), 1.0)
		check(Driver.is_shot_node(pb.get_current_node()), "%s reaches its shot state" % clip)
		var guard := 0.0
		while Driver.is_shot_node(pb.get_current_node()) and guard < 12.0:
			drv.call("advance_by", 1.0 / 30.0)
			guard += 1.0 / 30.0
		_advance_until(drv, func() -> bool: return pb.get_current_node() == &"Locomotion", 1.0)
		check(pb.get_current_node() == &"Locomotion", "%s finishes back in Locomotion" % clip)
	drv.call("drive", &"chase", 0.05, false)
	_advance_until(drv, func() -> bool: return pb.get_current_node() == &"Lurk", 1.0)
	check(bool(drv.call("play_oneshot", &"search_low")), "search_low starts from Lurk")
	_advance_until(drv, func() -> bool: return Driver.is_shot_node(pb.get_current_node()), 1.0)
	check(Driver.is_shot_node(pb.get_current_node()), "search_low reaches its shot state from Lurk")
	check(not bool(drv.call("play_oneshot", &"walk")), "unknown clip name is refused")
	root.free()


## Advances in 60 Hz steps until pred is true or max_sec passes. Returns the final pred value.
func _advance_until(drv: Node, pred: Callable, max_sec: float) -> bool:
	var t := 0.0
	while t < max_sec:
		if pred.call():
			return true
		drv.call("advance_by", 1.0 / 60.0)
		t += 1.0 / 60.0
	return bool(pred.call())
