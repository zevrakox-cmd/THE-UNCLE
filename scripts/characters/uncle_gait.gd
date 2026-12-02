extends SkeletonModifier3D
class_name UncleGait
## Chachu's signature movement (100x plan, item 2), on top of the stock walk / run clips:
##   - the limp: the right leg is bad. When it takes his weight the trunk lurches over it and the left hip drops; when it
##     swings it stays stiff at the knee and scuffs forward, foot turned out, and that step is slower (step_scale()).
##   - the tilt: `tilt = true` rolls the head 25 deg toward his shoulder over 0.8 s - the look before he comes for you.
##   - `limp = 0` (a burst in the chase): the limp is gone in a quarter second - he runs like a well man, which is wrong.
## Built in the body's own frame (hips -> neck is up, left -> right shoulder is right) like head_look.gd. Add it before
## HeadLook so the eyes still find you through the lurch (the head's roll survives the look's turn).
##   var g := UncleGait.new(); skeleton.add_child(g); g.anim = animation_player
const LURCH := deg_to_rad(8.0)        # trunk over the bad leg at full stance (net, after the hip drop)
const HIP_DROP := deg_to_rad(4.0)     # the other side of the pelvis sags
const FOOT_OUT := deg_to_rad(12.0)    # the right foot turned out
const KNEE_STIFF := 0.6               # share of the right knee's bend taken out while it swings
const TILT := deg_to_rad(25.0)
const TILT_IN_SEC := 0.8
const TILT_OUT_SEC := 1.4
const GAIT_CLIPS := ["walk", "patrol", "run", "chase", "sprint"]

var anim: AnimationPlayer = null   # the limp only plays over walking / running clips (never seated, lying or a one-shot)
## Optional: a Callable returning true while a walk or run plays. Set by guest_ai.gd when an AnimationTree drives the clips,
## since the tree leaves AnimationPlayer.current_animation empty. Without it, _walking() reads anim as before.
var walking_probe: Callable = Callable()
var limp := 1.0
var tilt := false
var _limp_w := 0.0
var _tilt_w := 0.0
var _speed := 0.0
var _last := Vector3.INF
var _s := 0.0                      # +1 the right foot planted (left swinging) .. -1 the right foot swinging
var _b := {}


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for n in ["Hips", "Spine", "Neck", "Head", "LeftArm", "RightArm", "LeftFoot", "RightFoot", "RightUpLeg", "RightLeg"]:
		_b[n] = sk.find_bone("mixamorig_" + n)


## Animation speed factor for the step under way: the bad leg's swing drags, the good one hurries to take the weight.
func step_scale() -> float:
	# State dispatch may switch clips before this modifier gets its next tick.
	# Never let the previous leg phase retime a door search, attack or grab.
	if not _walking():
		return 1.0
	return 1.0 + _limp_w * (0.15 * maxf(_s, 0.0) - 0.22 * maxf(-_s, 0.0))


func _pos(sk: Skeleton3D, n: String) -> Vector3:
	return sk.get_bone_global_pose(int(_b[n])).origin


func _turn(sk: Skeleton3D, n: String, r: Basis) -> void:
	var gp := sk.get_bone_global_pose(int(_b[n]))
	sk.set_bone_global_pose(int(_b[n]), Transform3D(r * gp.basis, gp.origin))


func _walking() -> bool:
	if walking_probe.is_valid():
		return bool(walking_probe.call())
	if anim == null or not is_instance_valid(anim) or not anim.is_playing():
		return false
	var clip := String(anim.current_animation).to_lower().get_slice("/", String(anim.current_animation).count("/"))
	# Exact tokens allow e.g. `uncle_chase` but not `attack/draw` or `walk_to_grab`.
	var normalized := clip.replace("-", "_").replace(" ", "_")
	if normalized in GAIT_CLIPS:
		return true
	for prefix in ["uncle_", "guest_"]:
		if normalized.begins_with(prefix) and normalized.trim_prefix(prefix) in GAIT_CLIPS:
			return true
	return false


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _b.is_empty():
		return
	for v in _b.values():
		if int(v) < 0:
			return
	var dt := maxf(delta, 0.001)
	# how fast he really moves (a teleport between scenes is not a step)
	var p := sk.global_position
	if _last != Vector3.INF:
		var d := Vector2(p.x - _last.x, p.z - _last.z).length()
		_speed = lerpf(_speed, d / dt if d < 1.0 else 0.0, clampf(dt * 8.0, 0.0, 1.0))
	_last = p
	var up := (_pos(sk, "Neck") - _pos(sk, "Hips")).normalized()
	var upright := (sk.global_basis * up).normalized().dot(Vector3.UP) > 0.8
	if _walking() and upright:
		var aim := clampf(limp, 0.0, 1.0) * smoothstep(0.15, 0.6, _speed)
		_limp_w = move_toward(_limp_w, aim, dt * 4.0)
	else:
		# Authored non-locomotion poses own pelvis/knee straight away. The
		# AnimationPlayer already blends clips, so do not stack the old limp.
		_limp_w = 0.0
		_s = 0.0
	_tilt_w = move_toward(_tilt_w, 1.0 if tilt else 0.0, dt / (TILT_IN_SEC if tilt else TILT_OUT_SEC))
	if _limp_w <= 0.001 and _tilt_w <= 0.001:
		_s = 0.0
		return
	var right := _pos(sk, "RightArm") - _pos(sk, "LeftArm")
	right = (right - up * right.dot(up)).normalized()
	var fwd := up.cross(right).normalized()
	# a turn of +a about fwd leans `up` toward `right` (the right side goes down)
	if _limp_w > 0.001:
		_s = clampf((_pos(sk, "LeftFoot") - _pos(sk, "RightFoot")).dot(up) / 0.09, -1.0, 1.0)
		var stance := maxf(_s, 0.0) * _limp_w
		var swing := maxf(-_s, 0.0) * _limp_w
		_turn(sk, "Hips", Basis(fwd, -HIP_DROP * stance))
		_turn(sk, "Spine", Basis(fwd, (LURCH + HIP_DROP) * stance))   # the spine also takes back the hips' tilt
		_turn(sk, "RightUpLeg", Basis(up, -FOOT_OUT * _limp_w))   # -a about up swings the toes toward `right`
		var k := int(_b["RightLeg"])
		var q := sk.get_bone_pose_rotation(k)
		sk.set_bone_pose_rotation(k, q.slerp(sk.get_bone_rest(k).basis.get_rotation_quaternion(), KNEE_STIFF * swing))
	else:
		_s = 0.0
	if _tilt_w > 0.001:
		_turn(sk, "Head", Basis(fwd, TILT * smoothstep(0.0, 1.0, _tilt_w)))
