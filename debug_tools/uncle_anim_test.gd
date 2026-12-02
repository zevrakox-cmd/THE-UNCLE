extends SceneTree
## Headless test for the Uncle AnimationTree wiring (plan P1-07): the state-to-node mapping, the speed blend,
## one-shot completion (grab returns to Locomotion and emits oneshot_finished), and the LOD tier choice.
## Run: godot --headless --path . -s res://debug_tools/uncle_anim_test.gd
## Exit code 0 when every check passes, 1 otherwise. No window is opened.

const Driver := preload("res://scripts/characters/uncle_anim_driver.gd")
const Lod := preload("res://scripts/systems/anim_lod.gd")
const FootIK := preload("res://scripts/characters/foot_ik.gd")
const EyeRig := preload("res://scripts/characters/eye_rig.gd")

var _fails := 0
var _passes := 0


func check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("PASS ", label)
	else:
		_fails += 1
		print("FAIL ", label)


const GUEST_RIG := "res://assets/models/enemy/guest_uncle.glb"

var _frames := 0
var _foot_scene: Node3D = null
var _foot: Node = null
var _foot_skel: Skeleton3D = null


func _init() -> void:
	_test_mapping()
	_test_eyes()


## The scene part runs from frame 2 (root window in the tree). The foot IK ray part runs at frame 4, after the physics
## space has stepped once, so the floor collider is registered.
func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_test_tree()
		_build_foot()
	elif _frames == 4:
		_test_foot()
		_foot_scene.free()
		print("RESULT pass=%d fail=%d" % [_passes, _fails])
		quit(1 if _fails > 0 else 0)
	return false


func _build_foot() -> void:
	_foot_scene = Node3D.new()
	_foot_scene.name = "FootScene"
	get_root().add_child(_foot_scene)
	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 0.2, 40.0)
	cs.shape = box
	floor_body.add_child(cs)
	floor_body.position = Vector3(0.0, -0.1, 0.0)
	_foot_scene.add_child(floor_body)
	var rig_scene := load(GUEST_RIG) as PackedScene
	if rig_scene == null:
		check(false, "guest rig loads for the foot IK test")
		return
	var rig := rig_scene.instantiate() as Node3D
	_foot_scene.add_child(rig)
	for s in rig.find_children("*", "Skeleton3D", true, false):
		_foot_skel = s as Skeleton3D
		break
	if _foot_skel == null:
		check(false, "guest rig has a skeleton")
		return
	var foot_script := load("res://scripts/characters/foot_ik.gd") as GDScript
	_foot = foot_script.new()
	_foot.name = "FootIK"
	_foot_skel.add_child(_foot)
	check(bool(_foot.call("setup", null)), "foot IK setup finds both legs and the hips")


func _test_foot() -> void:
	if _foot == null or _foot_skel == null:
		return
	# ClassDB does not list virtuals, so prove the engine calls the modifier: influence starts at 0 and only the
	# engine's own calls (frames 2-4, before the manual calls below) can have moved it off zero.
	var engine_w: Array = _foot.get("_leg_w")
	check(engine_w[0] > 0.0 and engine_w[1] > 0.0, "engine calls _process_modification_with_delta between frames")
	var ik_count := 0
	for c in _foot_skel.get_children():
		if c is TwoBoneIK3D:
			ik_count += 1
	check(ik_count >= 2, "two TwoBoneIK3D leg chains under the skeleton")
	for i in 20:
		_foot.call("_process_modification_with_delta", 1.0 / 60.0)
	var goals: Array = _foot.get("_leg_goal")
	check(goals[0] == 1.0 and goals[1] == 1.0, "both feet found the floor under the rays")
	var pelvis: float = _foot.get("_pelvis_goal")
	check(pelvis <= 0.0 and pelvis >= -FootIK.MAX_PELVIS_DROP, "pelvis drop stays within 0 .. -0.25 m")
	var w: Array = _foot.get("_leg_w")
	check(w[0] > 0.9 and w[1] > 0.9, "leg influence eases toward 1")
	var hips_before := _foot_skel.get_bone_pose_position(_foot.get("_hips"))
	for i in 5:
		_foot.call("_process_modification_with_delta", 1.0 / 60.0)
	var hips_after := _foot_skel.get_bone_pose_position(_foot.get("_hips"))
	check(hips_after.distance_to(hips_before) < 0.25, "hips offset does not stack frame to frame")
	check(not Driver.on_navmesh(RID(), Vector3.ZERO), "on_navmesh with no map is false (root motion cancelled)")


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
	# foot IK stance: full weight when planted, zero when the foot swings clear, smooth between
	check(FootIK.stance_weight(-0.05) == 1.0, "foot below its floor goal is fully planted")
	check(FootIK.stance_weight(FootIK.STANCE_NEAR) == 1.0, "foot at STANCE_NEAR is still fully planted")
	check(FootIK.stance_weight(FootIK.STANCE_FAR) == 0.0, "foot at STANCE_FAR is released")
	check(FootIK.stance_weight(0.2) == 0.0, "swinging foot 20 cm up is left to the animation")
	check(absf(FootIK.stance_weight(0.065) - 0.5) < 0.001, "stance fades smoothly between the two ramp ends")
	# foot IK influence eases toward its goal, never snaps to full weight in one step
	var w1 := FootIK.ease_toward(0.0, 1.0, 1.0 / 60.0)
	check(absf(w1 - FootIK.EASE_PER_SEC / 60.0) < 0.001 and w1 < 1.0, "influence eases 10/s: one 60 Hz step reaches 1/6")
	check(FootIK.ease_toward(0.0, 1.0, 10.0) == 1.0, "a long step lands exactly on the goal (clamped)")
	check(FootIK.ease_toward(1.0, 0.0, 1.0 / 60.0) < 1.0, "influence eases down when the foot leaves the floor")
	# root motion clamp: horizontal speed capped, direction kept, slower motion untouched
	var fast := Driver.clamp_root_speed(Vector3(10.0, 0.0, 0.0))
	check(absf(fast.length() - Driver.ROOT_MOTION_MAX_SPEED) < 0.001 and fast.x > 0.0, "root motion above max is clamped, direction kept")
	var slow := Vector3(0.5, 0.0, -0.5)
	check(Driver.clamp_root_speed(slow) == slow, "root motion below max is untouched")
	# shot travel curves: each integrates to its authored distance, peaks under the clamp, and points the right way
	for shot in Driver.SHOT_TRAVEL.keys():
		var dist: float = Driver.SHOT_TRAVEL[shot][0]
		var dur: float = Driver.SHOT_TRAVEL[shot][1]
		var sum := 0.0
		var peak := 0.0
		var steps := 2000
		for i in range(steps):
			var s := Driver.shot_travel_speed(shot, (i + 0.5) * dur / steps)
			sum += s * dur / steps
			peak = maxf(peak, absf(s))
		check(absf(sum - dist) < 0.002, "%s travel integrates to %.2f m" % [shot, dist])
		check(peak <= Driver.ROOT_MOTION_MAX_SPEED, "%s travel peak %.2f m/s is under the clamp" % [shot, peak])
	check(Driver.shot_travel_speed(&"attack", 0.2) > 0.0, "lunge travels forward")
	check(Driver.shot_travel_speed(&"flinch", 0.2) < 0.0, "stagger steps back")
	check(Driver.shot_travel_speed(&"walk", 0.2) == 0.0, "a clip with no travel curve has zero travel")
	check(Driver.shot_travel_speed(&"attack", 0.6) == 0.0, "travel is zero after the shot's duration")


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
	check(String(tree.root_motion_track) == "", "grab has no root track (no clip opted in)")
	check(drv.call("root_motion_velocity", Basis.IDENTITY, 0.1) == Vector3.ZERO, "root motion velocity is zero for grab")
	_advance_until(drv, func() -> bool: return Driver.is_shot_node(pb.get_current_node()), 1.0)
	check(pb.get_current_node() == &"Grab", "playback enters the Grab state")
	check(drv.call("safe_shot_travel", Vector3.FORWARD, RID(), Vector3.ZERO, 1.0 / 60.0) == Vector3.ZERO, "shot travel is cut with no navmesh")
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
	# stop_oneshot cuts a playing shot at once, without a finish signal
	var before_count := done.size()
	drv.call("play_oneshot", &"attack")
	drv.call("advance_by", 0.1)
	var lunge: Vector3 = drv.call("shot_travel_velocity", Vector3(1.0, 0.0, 0.0))
	check(lunge.x > 0.0 and absf(lunge.y) < 0.0001 and lunge.length() <= Driver.ROOT_MOTION_MAX_SPEED, "lunge gives forward velocity, flat and clamped")
	check(drv.call("shot_travel_velocity", Vector3.ZERO) == Vector3.ZERO, "no facing gives no travel")
	_advance_until(drv, func() -> bool: return Driver.is_shot_node(pb.get_current_node()), 1.0)
	drv.call("stop_oneshot")
	drv.call("advance_by", 1.0 / 60.0)
	check(drv.call("shot_travel_velocity", Vector3(1.0, 0.0, 0.0)) == Vector3.ZERO, "no travel after stop_oneshot")
	check(pb.get_current_node() == &"Locomotion" and not bool(drv.call("is_oneshot_playing")), "stop_oneshot cuts the attack")
	check(done.size() == before_count, "stop_oneshot emits no finish signal")
	# a one-shot started while the tree is inactive (anim_lod T3) still counts as playing, so anim_lod wakes the tree
	drv.call("set_active", false)
	check(bool(drv.call("play_oneshot", &"grab")), "grab starts while the tree is inactive")
	check(bool(drv.call("is_oneshot_playing")), "a one-shot started with the tree inactive counts as playing")
	drv.call("stop_oneshot")
	drv.call("set_active", true)
	check(not bool(drv.call("is_oneshot_playing")), "stop_oneshot clears the inactive-tree one-shot")
	# the gait limp reads walking from the locomotion blend, not from the AnimationPlayer
	drv.call("drive", &"chase", 2.9, false)
	check(bool(drv.call("is_locomotion_walking")), "chase at 2.9 m/s counts as walking for the gait limp")
	drv.call("drive", &"dormant", 0.0, false)
	check(not bool(drv.call("is_locomotion_walking")), "standing still is not walking for the gait limp")
	root.free()


## Advances in 60 Hz steps until pred is true or max_sec passes. Returns the final pred value.
## [P2-09] eye gaze maths (eye_rig.gd): the lead, the 25 deg clamp, the saccade bound, and Reduce Motion.
func _test_eyes() -> void:
	var eyes := EyeRig.new(7)
	eyes.reduce_motion = true
	var g := Vector2.ZERO
	for i in 60:
		g = eyes.update(1.0 / 60.0, 10.0, -4.0)
	check(absf(g.x - 10.0) < 0.05 and absf(g.y + 4.0) < 0.05, "eyes: settle on a 10/-4 deg target with Reduce Motion (no darts)")
	eyes.reset()
	g = eyes.update(0.15, 10.0, 0.0)
	check(absf(g.x - 10.0 * (1.0 - exp(-1.0))) < 0.1, "eyes: lead time constant 0.15 s (about 63 pct after 0.15 s)")
	eyes.reset()
	g = eyes.update(0.016, 80.0, -80.0)
	check(absf(g.x) <= EyeRig.MAX_DEG + 0.001 and absf(g.y) <= EyeRig.MAX_DEG + 0.001, "eyes: gaze clamped to 25 deg")
	var eyes2 := EyeRig.new(3)
	var worst := 0.0
	for i in 60 * 30:
		var e := eyes2.update(1.0 / 60.0, 0.0, 0.0)
		worst = maxf(worst, maxf(absf(e.x), absf(e.y)))
	check(worst <= EyeRig.SACCADE_DEG + 0.001, "eyes: saccade stays within 2.5 deg of centre over 30 s")
	check(worst > 0.5, "eyes: saccades do happen with Reduce Motion off")


func _advance_until(drv: Node, pred: Callable, max_sec: float) -> bool:
	var t := 0.0
	while t < max_sec:
		if pred.call():
			return true
		drv.call("advance_by", 1.0 / 60.0)
		t += 1.0 / 60.0
	return bool(pred.call())
