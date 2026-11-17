extends SkeletonModifier3D
## SleepPose: a relaxed sleeping body for a Mixamo rig lying on its back (developer, 16 Nov: "the sleeping animations
## are poor" - a standing idle clip laid flat, arms stiff at the sides). Runs after the animation: one hand rests on the
## belly, the other arm lies loose beside the body, the knees bend a little, the feet fall outward, the head turns on the
## pillow, and the chest rises and falls slowly. Directions are set in the body's own frame (from the shoulders and the
## spine), so the same modifier works for Noor's figure and for Chachu whatever way the model is turned.
##   var sp := SleepPose.new(); skeleton.add_child(sp)

@export var head_turn_deg := 18.0
@export var breath_period := 4.6
@export var breath_deg := 2.4
@export var hand_on_belly := "Left"   # the other arm lies beside the body

var _t := 0.0
var _b := {}


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["Hips", "Spine", "Spine2", "Neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
			"LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot", "LeftToeBase", "RightToeBase"]:
		_b[n] = sk.find_bone("mixamorig_" + n)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or int(_b.get("Hips", -1)) < 0 or int(_b.get("LeftArm", -1)) < 0:
		return
	_t += get_process_delta_time() if is_inside_tree() else 0.016
	# the body frame, from the current (animated) pose
	var up := (_pos("Neck") - _pos("Hips")).normalized()
	var right := (_pos("RightArm") - _pos("LeftArm"))
	right = (right - up * right.dot(up)).normalized()
	var fwd := up.cross(right).normalized()
	var left := -right
	var belly := hand_on_belly
	var loose := "Right" if belly == "Left" else "Left"
	var side_b := left if belly == "Left" else right
	var side_l := right if belly == "Left" else left
	# breathing: the upper chest rocks a little about the shoulder line
	var br := sin(_t * TAU / breath_period) * deg_to_rad(breath_deg)
	_rotate_bone("Spine2", Quaternion(right, -br))
	# the hand on the belly: upper arm down along the side and a little forward, forearm across the stomach
	_aim(belly + "Arm", belly + "ForeArm", (-up * 0.88 + side_b * 0.22 + fwd * 0.36).normalized())
	_aim(belly + "ForeArm", belly + "Hand", (-side_b * 0.82 + fwd * 0.5 + up * 0.18).normalized())
	# the loose arm: beside the body, elbow relaxed, forearm tucked naturally toward the hip
	_aim(loose + "Arm", loose + "ForeArm", (-up * 0.96 + side_l * 0.14 + fwd * 0.05).normalized())
	_aim(loose + "ForeArm", loose + "Hand", (-up * 0.96 + side_l * 0.04 + fwd * 0.20).normalized())
	# legs: lying flat along the mattress, a little apart, knees barely soft, feet turned out
	for s in ["Left", "Right"]:
		var out := left if s == "Left" else right
		_aim(s + "UpLeg", s + "Leg", (-up + out * 0.07 + fwd * 0.03).normalized())
		_aim(s + "Leg", s + "Foot", (-up + out * 0.03 - fwd * 0.05).normalized())
		_aim(s + "Foot", s + "ToeBase", (fwd * 0.55 - up * 0.55 + out * 0.6).normalized())
	# the head on the pillow, turned to one side and a little back
	_rotate_bone("Head", Quaternion(up, deg_to_rad(head_turn_deg)) * Quaternion(right, deg_to_rad(-6.0)))


func _pos(n: String) -> Vector3:
	var i := int(_b.get(n, -1))
	return get_skeleton().get_bone_global_pose(i).origin if i >= 0 else Vector3.ZERO


## Turn `bone` (in skeleton space, about its own head) so that the direction to `child` becomes `want`.
func _aim(bone: String, child: String, want: Vector3) -> void:
	var i := int(_b.get(bone, -1))
	var c := int(_b.get(child, -1))
	if i < 0 or c < 0:
		return
	var sk := get_skeleton()
	var g := sk.get_bone_global_pose(i)
	var cur := sk.get_bone_global_pose(c).origin - g.origin
	if cur.length() < 0.0001:
		return
	_rotate_bone(bone, Quaternion(cur.normalized(), want))


## Pre-multiply a bone's skeleton-space rotation by q, written back as its local pose.
func _rotate_bone(bone: String, q: Quaternion) -> void:
	var i := int(_b.get(bone, -1))
	if i < 0:
		return
	var sk := get_skeleton()
	var g := sk.get_bone_global_pose(i)
	var nb := Basis(q) * g.basis
	var parent := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, (pb.inverse() * nb).orthonormalized().get_rotation_quaternion())
