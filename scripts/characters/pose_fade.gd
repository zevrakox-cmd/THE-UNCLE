class_name PoseFade
extends SkeletonModifier3D
## A held pose that melts into whatever plays next (17 Nov, "hands snap back when the animation ends"). The seated /
## asleep / dinner poses come from other modifiers that rebuild them every frame, so the bones themselves never hold
## them: this modifier sits LAST on the skeleton, records the final pose every frame, and when `begin()` is called it
## blends from the last recorded pose to the new one over `secs`.
##
##   PoseFade.install(skeleton)      # once, after the other modifiers
##   PoseFade.begin(skeleton, 0.4)   # when a held pose is released

var _last_rot: Array[Quaternion] = []
var _last_hips := Vector3.ZERO
var _from_rot: Array[Quaternion] = []
var _from_hips := Vector3.ZERO
var _t := 1.0
var _dur := 0.4


static func install(sk: Skeleton3D) -> PoseFade:
	if sk == null:
		return null
	var f := sk.get_node_or_null("PoseFade") as PoseFade
	if f == null:
		f = PoseFade.new()
		f.name = "PoseFade"
		sk.add_child(f)
	sk.move_child(f, -1)   # last: it sees what every other modifier made
	return f


static func begin(sk: Skeleton3D, secs: float = 0.4) -> void:
	var f := install(sk)
	if f == null or f._last_rot.size() != sk.get_bone_count():
		return   # nothing recorded yet (first frame): no blend
	f._from_rot = f._last_rot.duplicate()
	f._from_hips = f._last_hips
	f._t = 0.0
	f._dur = maxf(secs, 0.05)


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var n := sk.get_bone_count()
	if get_index() != sk.get_child_count() - 1:
		sk.move_child.call_deferred(self, -1)   # a modifier added later (SleepPose, HeadLook): stay behind it
	if _t < 1.0 and _from_rot.size() == n:
		_t = minf(1.0, _t + delta / _dur)
		var w := _t * _t * (3.0 - 2.0 * _t)
		for b in n:
			sk.set_bone_pose_rotation(b, _from_rot[b].slerp(sk.get_bone_pose_rotation(b), w))
		sk.set_bone_pose_position(0, _from_hips.lerp(sk.get_bone_pose_position(0), w))
	if _last_rot.size() != n:
		_last_rot.resize(n)
	for b in n:
		_last_rot[b] = sk.get_bone_pose_rotation(b)
	_last_hips = sk.get_bone_pose_position(0)
