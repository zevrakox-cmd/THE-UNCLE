extends SkeletonModifier3D
class_name HeadLook
## Chachu's eyes follow you (polish plan H2): after the animation, the head (and a little of the neck) turn toward
## `target` (world space), limited like a real neck, eased in and out by `want` (0..1). Built in the body's own frame
## (hips -> neck is up, left -> right shoulder is right), as in sleep_pose.gd, so it works whichever way the model faces.
##   var hl := HeadLook.new(); skeleton.add_child(hl); hl.target = player_eye; hl.want = 1.0
const MAX_YAW := deg_to_rad(65.0)
const MAX_PITCH := deg_to_rad(30.0)
const NECK_SHARE := 0.35        # the neck takes this part of the turn, the head the rest
const EASE_IN := 2.6            # weight per second
const EASE_OUT := 1.4

var target := Vector3.INF
var want := 0.0
var _w := 0.0
var _b := {}
var _snap_left := 0.0   # [P2-09] seconds left of a "hear" snap (full influence, then the normal ease-out)


## [P2-09] A sound behind him: the head snaps to `target` at full influence for `sec` seconds, then eases as usual.
## Under Reduce Motion nothing snaps; the head keeps its normal eased look.
func hear(sec: float = 0.3) -> void:
	var a11y: Node = get_node_or_null("/root/A11y") if is_inside_tree() else null
	if a11y != null and bool(a11y.get("reduce_motion")):
		return
	_snap_left = maxf(_snap_left, sec)


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["Hips", "Neck", "Head", "LeftArm", "RightArm"]:
		_b[n] = sk.find_bone("mixamorig_" + n)


func _pos(sk: Skeleton3D, n: String) -> Vector3:
	return sk.get_bone_global_pose(int(_b[n])).origin


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty() or int(_b.get("Head", -1)) < 0 or int(_b.get("Neck", -1)) < 0:
		return
	var dt := get_process_delta_time() if is_inside_tree() else 0.016
	var aim := want if target != Vector3.INF else 0.0
	var snapping := _snap_left > 0.0 and target != Vector3.INF
	_snap_left = maxf(0.0, _snap_left - dt)
	if snapping:
		aim = 1.0
		_w = 1.0
	else:
		_w = move_toward(_w, aim, dt * (EASE_IN if aim > _w else EASE_OUT))
	if _w <= 0.001:
		return
	var up := (_pos(sk, "Neck") - _pos(sk, "Hips")).normalized()
	var right := _pos(sk, "RightArm") - _pos(sk, "LeftArm")
	right = (right - up * right.dot(up)).normalized()
	var fwd := up.cross(right).normalized()
	var head_pose := sk.get_bone_global_pose(int(_b["Head"]))
	var t_local := sk.global_transform.affine_inverse() * target
	var d := (t_local - head_pose.origin)
	if d.length() < 0.05:
		return
	d = d.normalized()
	var yaw := clampf(atan2(d.dot(right), d.dot(fwd)), -MAX_YAW, MAX_YAW)
	var pitch := clampf(asin(clampf(d.dot(up), -1.0, 1.0)), -MAX_PITCH, MAX_PITCH)
	if absf(atan2(d.dot(right), d.dot(fwd))) > deg_to_rad(120.0):
		yaw = 0.0   # right behind him: he does not wrench his neck round (the body turns instead)
		pitch = 0.0
	# turning about `up` by +a swings fwd toward -right; about `right` by +b lifts fwd toward up
	var r_yaw := Basis(up, -yaw)
	var r_full := Basis((r_yaw * right).normalized(), pitch) * r_yaw
	var q_full := r_full.get_rotation_quaternion()
	var q_neck := Quaternion.IDENTITY.slerp(q_full, NECK_SHARE * _w)
	var q_head := Quaternion.IDENTITY.slerp(q_full, _w)
	var neck_pose := sk.get_bone_global_pose(int(_b["Neck"]))
	sk.set_bone_global_pose(int(_b["Neck"]), Transform3D(Basis(q_neck) * neck_pose.basis, neck_pose.origin))
	# the head's world turn is the full one (the neck already carries part of it, so the head adds only the rest)
	var head_now := sk.get_bone_global_pose(int(_b["Head"]))
	sk.set_bone_global_pose(int(_b["Head"]), Transform3D(Basis(q_head) * head_pose.basis, head_now.origin))
