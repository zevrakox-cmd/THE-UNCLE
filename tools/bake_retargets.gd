extends SceneTree
## bake_retargets.gd: offline bake for the Uncle / Guest rig (plan P1-07, research 03 steps 1-2).
##
## Run headless from the project root (never with a window):
##   godot --headless --path . -s res://tools/bake_retargets.gd
##
## Writes:
##   res://assets/animations/retargeted/uncle_library.tres  one AnimationLibrary with the nine clip names the Guest uses
##   res://scenes/characters/uncle_anim_tree.tres           the AnimationNodeStateMachine root of the AnimationTree
##
## Facing convention: clip data stays in the rig's own space (Mixamo: +X is forward). The +90 deg yaw lives on the
## Guest model node (guest_ai.gd _init_animation_bridge), never inside a clip, so this bake does not re-face anything.
## Hips fix: a hips position track whose keys are all zero is replaced by the standing hips rest, the same rule
## guest_ai.gd _bake_zeroed_hips applied at run time. The fix is applied to the library's own copies. The
## originals in assets/animations/retargeted/uncle_*.tres are only read.

const GUEST_RIG := "res://assets/models/enemy/guest_uncle.glb"
const OUT_LIB := "res://assets/animations/retargeted/uncle_library.tres"
const OUT_TREE := "res://scenes/characters/uncle_anim_tree.tres"
const RET := "res://assets/animations/retargeted/"

## [library name, source, loops]. A source ending in .glb contributes its first clip (the same rule as guest_ai.gd).
const SOURCES := [
	["idle", RET + "uncle_idle.tres", true],
	["walk", RET + "uncle_walk.tres", true],
	["chase", RET + "uncle_run.tres", true],
	["lurk", RET + "uncle_crouch_idle.tres", true],
	["search_door", RET + "uncle_open_door.tres", false],
	["search_low", RET + "uncle_pick_up.tres", false],
	["flinch", RET + "uncle_hit.tres", false],
	["grab", "res://assets/animations/guest_grab.glb", false],
	["attack", "res://assets/animations/guest_attack.glb", false],
]

const LOCO := &"Locomotion"
const LURK := &"Lurk"
const SHOTS := [
	[&"Grab", "grab"],
	[&"Attack", "attack"],
	[&"SearchDoor", "search_door"],
	[&"SearchLow", "search_low"],
	[&"Flinch", "flinch"],
]


func _init() -> void:
	var failures := 0
	var rig_scene := load(GUEST_RIG) as PackedScene
	if rig_scene == null:
		print("FAIL no guest rig at ", GUEST_RIG)
		quit(1)
		return
	var rig := rig_scene.instantiate()
	var rig_skel := _first_skeleton(rig)
	var rig_hips_rest := Vector3.ZERO
	if rig_skel != null and rig_skel.find_bone("mixamorig_Hips") >= 0:
		rig_hips_rest = rig_skel.get_bone_rest(rig_skel.find_bone("mixamorig_Hips")).origin
	else:
		failures += 1
		print("FAIL rig has no mixamorig_Hips")
	# Bones the foot IK (P1-08) needs, checked here so a missing bone shows up in the bake log
	if rig_skel != null:
		for b in ["mixamorig_LeftUpLeg", "mixamorig_LeftLeg", "mixamorig_LeftFoot", "mixamorig_LeftToeBase",
				"mixamorig_RightUpLeg", "mixamorig_RightLeg", "mixamorig_RightFoot", "mixamorig_RightToeBase"]:
			print("BONE ", b, " ", rig_skel.find_bone(b) >= 0)
	print("RIG hips_rest=", rig_hips_rest)
	rig.free()

	var lib := AnimationLibrary.new()
	for row in SOURCES:
		var anim: Animation = null
		var rest := rig_hips_rest
		if String(row[1]).ends_with(".glb"):
			var scene := load(row[1]) as PackedScene
			if scene == null:
				failures += 1
				print("FAIL missing clip source ", row[1])
				continue
			var inst := scene.instantiate()
			var ap := _first_player(inst)
			var sk := _first_skeleton(inst)
			if sk != null and sk.find_bone("mixamorig_Hips") >= 0:
				rest = sk.get_bone_rest(sk.find_bone("mixamorig_Hips")).origin
			if ap != null and not ap.get_animation_list().is_empty():
				anim = ap.get_animation(ap.get_animation_list()[0]).duplicate(true) as Animation
			inst.free()
		else:
			var src := load(row[1]) as Animation
			if src != null:
				anim = src.duplicate(true) as Animation
		if anim == null:
			failures += 1
			print("FAIL no clip for ", row[0])
			continue
		var xz := _hips_xz_travel(anim)
		var fixed := _fix_hips(anim, rest)
		anim.loop_mode = Animation.LOOP_LINEAR if row[2] else Animation.LOOP_NONE
		lib.add_animation(row[0], anim)
		print("CLIP %-12s len=%.3f tracks=%d loop=%d hips_fixed=%d hips_xz_travel_m=%.3f" % [
			row[0], anim.length, anim.get_track_count(), anim.loop_mode, fixed, xz])

	var sm := _build_tree()
	print("TREE nodes=", sm.get_node_list().size(), " transitions=", sm.get_transition_count())

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/characters"))
	var e1 := ResourceSaver.save(lib, OUT_LIB)
	var e2 := ResourceSaver.save(sm, OUT_TREE)
	print("SAVE library err=", e1, " tree err=", e2)
	if e1 != OK or e2 != OK:
		failures += 1
	print("BAKE_DONE failures=", failures)
	quit(1 if failures > 0 else 0)


## Locomotion: BlendSpace1D on speed (m/s), synced. Shots: one-shot states that return to Locomotion on finish.
func _build_tree() -> AnimationNodeStateMachine:
	var sm := AnimationNodeStateMachine.new()
	var loco := AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = 2.94
	loco.sync = true
	for pt in [["idle", 0.0], ["walk", 1.27], ["chase", 2.94]]:
		var an := AnimationNodeAnimation.new()
		an.animation = pt[0]
		loco.add_blend_point(an, pt[1])
	sm.add_node(LOCO, loco, Vector2(0, 0))

	var lurk := AnimationNodeAnimation.new()
	lurk.animation = &"lurk"
	sm.add_node(LURK, lurk, Vector2(0, 220))

	for i in SHOTS.size():
		var an := AnimationNodeAnimation.new()
		an.animation = SHOTS[i][1]
		sm.add_node(SHOTS[i][0], an, Vector2(320, 70 * i))

	_link(sm, LOCO, LURK, AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED, 0.35)
	_link(sm, LURK, LOCO, AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED, 0.22)
	for s in SHOTS:
		var shot: StringName = s[0]
		_link(sm, LOCO, shot, AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED, 0.12)
		_link(sm, LURK, shot, AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED, 0.12)
		_link(sm, shot, LOCO, AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO, 0.25)
		for o in SHOTS:
			var other: StringName = o[0]
			if other != shot:
				_link(sm, shot, other, AnimationNodeStateMachineTransition.ADVANCE_MODE_ENABLED, 0.12)
	return sm


func _link(sm: AnimationNodeStateMachine, from: StringName, to: StringName, mode: int, xfade: float) -> void:
	var t := AnimationNodeStateMachineTransition.new()
	t.advance_mode = mode
	t.xfade_time = xfade
	sm.add_transition(from, to, t)


## Replaces an all-zero hips position track with the standing rest. Returns how many tracks were fixed.
func _fix_hips(anim: Animation, rest: Vector3) -> int:
	var fixed := 0
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if String(anim.track_get_path(t)).to_lower().find("hips") == -1:
			continue
		var all_zero := true
		for k in range(anim.track_get_key_count(t)):
			var v: Vector3 = anim.track_get_key_value(t, k)
			if v.length() > 0.01:
				all_zero = false
				break
		if all_zero and anim.track_get_key_count(t) > 0:
			for k in range(anim.track_get_key_count(t)):
				anim.track_set_key_value(t, k, rest)
			fixed += 1
	return fixed


## Largest horizontal drift of the hips from their first key, in metres. Near zero means the clip is in place
## (no authored root motion), so a root-motion one-shot would do nothing with it.
func _hips_xz_travel(anim: Animation) -> float:
	var best := 0.0
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if String(anim.track_get_path(t)).to_lower().find("hips") == -1:
			continue
		if anim.track_get_key_count(t) == 0:
			continue
		var p0: Vector3 = anim.track_get_key_value(t, 0)
		for k in range(anim.track_get_key_count(t)):
			var d: Vector3 = anim.track_get_key_value(t, k) - p0
			best = maxf(best, Vector2(d.x, d.z).length())
	return best


func _first_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var s := _first_skeleton(c)
		if s != null:
			return s
	return null


func _first_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var p := _first_player(c)
		if p != null:
			return p
	return null
