extends SkeletonModifier3D
## FootIK: plants both feet on the floor (stairs, thresholds, rugs) on two TwoBoneIK3D leg chains (plan P1-08,
## research 03 step 5). Add it as a child of the Skeleton3D after the gait modifier and before the head look,
## then call setup(). Each foot casts two downward rays (ankle and a toe probe) at 30 Hz at most, against the floor
## layer only. The hips drop by the lower foot's offset, never more than MAX_PELVIS_DROP. Influence eases at
## EASE_PER_SEC. anim_lod.gd turns this modifier on at T0 only.
##
## The mixer must refresh the pose every frame for this to be exact; T0 advances the tree at 60 Hz. Targets are kept
## in skeleton space, so they follow the body between ray casts.

const HIPS := "mixamorig_Hips"
const LEG_BONES := [
	{"up": "mixamorig_LeftUpLeg", "mid": "mixamorig_LeftLeg", "end": "mixamorig_LeftFoot", "toe": "mixamorig_LeftToeBase"},
	{"up": "mixamorig_RightUpLeg", "mid": "mixamorig_RightLeg", "end": "mixamorig_RightFoot", "toe": "mixamorig_RightToeBase"},
]
const FOOT_HEIGHT := 0.07          # ankle above the sole, metres (verify on the guest rig in a capture)
const RAY_UP := 0.6
const RAY_DOWN := 1.2
const FLOOR_MIN_NORMAL_Y := 0.6    # walkable floor only
const TOE_PROBE := 0.12            # metres ahead of the ankle for the second probe
const KNEE_POLE := 0.4             # the knee is pulled forward, metres
const MAX_PELVIS_DROP := 0.25
const EASE_PER_SEC := 10.0
const UPDATE_HZ := 30.0

## Collision mask for the foot rays. Floor layer only (layer 1 by default).
@export var floor_mask: int = 1

var body: CollisionObject3D = null
var _ok := false
var _hips := -1
var _ik: Array[TwoBoneIK3D] = []
var _target: Array[Node3D] = []
var _pole: Array[Node3D] = []
var _goal_local: Array[Vector3] = []   # foot target in skeleton space
var _pole_local: Array[Vector3] = []   # knee pole in skeleton space
var _leg_goal := [0.0, 0.0]
var _leg_w := [0.0, 0.0]
var _pelvis_goal := 0.0
var _pelvis := 0.0
var _hip_base := Vector3.ZERO
var _hip_written := Vector3.ZERO
var _hip_has_written := false
var _acc := 1.0 / UPDATE_HZ            # sample on the first frame


## Builds the two leg chains. Call after this node is a child of the Skeleton3D. body is excluded from the rays.
func setup(p_body: CollisionObject3D = null) -> bool:
	var skel := get_skeleton()
	if skel == null:
		return false
	body = p_body
	_hips = skel.find_bone(HIPS)
	if _hips < 0:
		return false
	for leg in LEG_BONES:
		for key in ["up", "mid", "end", "toe"]:
			if skel.find_bone(leg[key]) < 0:
				return false
	var idx := get_index()
	for i in 2:
		var leg: Dictionary = LEG_BONES[i]
		var ik := TwoBoneIK3D.new()
		ik.name = "FootLeg%d" % i
		ik.setting_count = 1
		ik.set_root_bone_name(0, leg["up"])
		ik.set_middle_bone_name(0, leg["mid"])
		ik.set_end_bone_name(0, leg["end"])
		var t := Node3D.new()
		t.name = "FootTarget%d" % i
		var p := Node3D.new()
		p.name = "FootPole%d" % i
		add_child(t)
		add_child(p)
		skel.add_child(ik)
		skel.move_child(ik, idx + 1 + i)
		ik.set_target_node(0, ik.get_path_to(t))
		ik.set_pole_node(0, ik.get_path_to(p))
		ik.influence = 0.0
		_ik.append(ik)
		_target.append(t)
		_pole.append(p)
		_goal_local.append(Vector3.ZERO)
		_pole_local.append(Vector3.ZERO)
	_ok = true
	return true


func _process_modification_with_delta(delta: float) -> void:
	if not _ok:
		return
	var skel := get_skeleton()
	if skel == null or not skel.is_inside_tree():
		return
	_acc += delta
	if _acc >= 1.0 / UPDATE_HZ:
		_acc = 0.0
		_sample(skel)
	var ease := clampf(EASE_PER_SEC * delta, 0.0, 1.0)
	var xf := skel.global_transform
	for i in 2:
		_leg_w[i] = lerpf(_leg_w[i], _leg_goal[i], ease)
		_ik[i].influence = _leg_w[i]
		_target[i].global_position = xf * _goal_local[i]
		_pole[i].global_position = xf * _pole_local[i]
	_pelvis = lerpf(_pelvis, _pelvis_goal, ease)
	_apply_pelvis(skel)


## Ray casts for both feet and the knee poles. Runs at UPDATE_HZ, not every frame.
func _sample(skel: Skeleton3D) -> void:
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var xf := skel.global_transform
	var fwd := Vector3(xf.basis.x.x, 0.0, xf.basis.x.z).normalized()   # Mixamo rigs face +X
	var deltas := [INF, INF]
	for i in 2:
		var leg: Dictionary = LEG_BONES[i]
		var ankle_s: Vector3 = skel.get_bone_global_pose(skel.find_bone(leg["end"])).origin
		var ankle := xf * ankle_s
		var best := INF
		var hit := false
		for probe in [ankle, ankle + fwd * TOE_PROBE]:
			var q := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * RAY_UP,
					probe - Vector3.UP * RAY_DOWN, floor_mask)
			if body != null:
				q.exclude = [body.get_rid()]
			var r := space.intersect_ray(q)
			if r.is_empty() or (r["normal"] as Vector3).y < FLOOR_MIN_NORMAL_Y:
				continue
			best = minf(best, (r["position"] as Vector3).y)
			hit = true
		if hit:
			var goal := Vector3(ankle.x, best + FOOT_HEIGHT, ankle.z)
			_goal_local[i] = xf.affine_inverse() * goal
			deltas[i] = goal.y - ankle.y
			_leg_goal[i] = 1.0
		else:
			_leg_goal[i] = 0.0
		var knee := xf * skel.get_bone_global_pose(skel.find_bone(leg["mid"])).origin
		_pole_local[i] = xf.affine_inverse() * (knee + fwd * KNEE_POLE)
	# the pelvis only drops, to the lower of the feet that found the floor
	var lowest := minf(deltas[0], deltas[1])
	_pelvis_goal = 0.0 if is_inf(lowest) else clampf(lowest, -MAX_PELVIS_DROP, 0.0)


## Writes the eased pelvis drop on top of the animated hips. The base is kept between frames, so the offset never
## stacks when the mixer has not refreshed the pose.
func _apply_pelvis(skel: Skeleton3D) -> void:
	var cur := skel.get_bone_pose_position(_hips)
	if not (_hip_has_written and cur.is_equal_approx(_hip_written)):
		_hip_base = cur
	var off := skel.global_basis.inverse() * Vector3(0.0, _pelvis, 0.0)
	_hip_written = _hip_base + off
	skel.set_bone_pose_position(_hips, _hip_written)
	_hip_has_written = true
