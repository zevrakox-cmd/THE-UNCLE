extends SkeletonModifier3D
## HunterBreath: a layer on top of Chacha's clips so he is never a statue.
##   standing still  -> slow, heavy breathing in the chest, the head pushed forward a little (a predator's posture)
##   after a chase   -> panting: faster and deeper, fading back over ~8 s
## Tiny rotations on Spine1 / Spine2 / Neck only, eased, so no clip ever pops. Added by HunterBody.

var guest: Node3D = null
var hunch_on := true          # off for a sleeper
var amp_scale := 1.0          # deeper breaths (sleeper)
var head_turn_deg := 0.0      # head turned on the pillow (sleeper)
var arms_down_deg := 0.0      # arms brought from the rig's A-pose down to the sides (sleeper)
var _arms: Array[int] = []    # L arm, R arm, L forearm, R forearm
var _head := -1
var _hips := -1
var _spine1 := -1
var _spine2 := -1
var _neck := -1
var _t := 0.0
var _idle_w := 0.0
var _pant := 0.0


func bind(g: Node3D) -> void:
	guest = g


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	_spine1 = sk.find_bone("mixamorig_Spine1")
	_spine2 = sk.find_bone("mixamorig_Spine2")
	_neck = sk.find_bone("mixamorig_Neck")
	_head = sk.find_bone("mixamorig_Head")
	_hips = sk.find_bone("mixamorig_Hips")
	for n in ["LeftArm", "RightArm", "LeftForeArm", "RightForeArm"]:
		_arms.append(sk.find_bone("mixamorig_" + n))


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _spine2 < 0:
		return
	var has_g := guest != null and is_instance_valid(guest)
	var v: Vector3 = guest.get("velocity") if has_g and guest.get("velocity") != null else Vector3.ZERO
	var spd := Vector2(v.x, v.z).length()
	var st := int(guest.get("state")) if has_g and guest.get("state") != null else 0
	if st == 2 and spd > 2.0:
		_pant = minf(_pant + delta * 0.5, 1.0)   # running builds it up
	else:
		_pant = maxf(_pant - delta / 8.0, 0.0)
	var want_idle := 1.0 if spd < 0.25 else 0.25
	_idle_w = lerpf(_idle_w, want_idle, 1.0 - exp(-3.0 * delta))
	var rate := lerpf(0.26, 0.95, _pant)          # breaths per second
	_t += delta * TAU * rate
	var s := sin(_t)
	var amp := deg_to_rad(lerpf(1.4, 4.2, _pant)) * _idle_w * amp_scale
	var hunch := deg_to_rad(5.0) * _idle_w * (1.0 - _pant * 0.5) if hunch_on else 0.0
	_add(sk, _spine1, s * amp * 0.5)
	_add(sk, _spine2, s * amp)
	_add(sk, _neck, hunch - s * amp * 0.6)      # the head stays level while the chest heaves
	if arms_down_deg > 0.1 and _arms.size() == 4 and _arms[0] >= 0 and _arms[1] >= 0 and _hips >= 0 and _neck >= 0:
		# measured from the rig itself (no axis guessing): turn each upper arm toward the body's neck->hips line
		var down := (sk.get_bone_global_pose(_hips).origin - sk.get_bone_global_pose(_neck).origin).normalized()
		for i in 2:
			var arm := _arms[i]
			var fore := _arms[i + 2]
			if fore < 0:
				continue
			var dir := (sk.get_bone_global_pose(fore).origin - sk.get_bone_global_pose(arm).origin).normalized()
			var axis := dir.cross(down)
			if axis.length() < 0.001:
				continue
			var ang := minf(deg_to_rad(arms_down_deg), dir.angle_to(down) - deg_to_rad(8.0))   # stop just off the hip
			if ang > 0.0:
				_rot_global(sk, arm, axis.normalized(), ang)
	if absf(head_turn_deg) > 0.1 and _head >= 0:
		sk.set_bone_pose_rotation(_head, sk.get_bone_pose_rotation(_head) * Quaternion(Vector3.UP, deg_to_rad(head_turn_deg)))


func _add(sk: Skeleton3D, bone: int, ang: float) -> void:
	if bone < 0 or absf(ang) < 0.0001:
		return
	sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone) * Quaternion(Vector3.RIGHT, ang))


func _rot_global(sk: Skeleton3D, bone: int, axis: Vector3, ang: float) -> void:
	var parent := sk.get_bone_parent(bone)
	var pg := sk.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	var g := sk.get_bone_global_pose(bone).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(bone, (pg.inverse() * (Quaternion(axis, ang) * g)).normalized())
