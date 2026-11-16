extends Node
## ActorActing: a procedural acting layer on top of the Mixamo clips of a character (Uncle, officer, ...).
## It runs AFTER the AnimationPlayer each frame (it is added as a later child), so it only ADDS to the clip pose:
##   - breathing (chest/shoulder swell), a faint weight shift
##   - head: glances at a target (the player) with a natural delay, plus idle micro-motion; occasional look-away
##   - speech: while `speaking` the head nods on emphasis, the free hand makes beat gestures (rise, hold, relax), the other arm
##     lifts slightly; between phrases the body settles. Pauses are random so it never looks metronomic.
## Axis convention (measured on this rig, which faces +X at yaw 0): pitch axis = (0,0,-1), yaw axis = up, roll axis = +X.
##   var a := ActorActing.new(); actor.add_child(a); a.setup(actor, skeleton); a.look_fn = func(): return player_eye_pos; a.speaking = true

var actor: Node3D
var sk: Skeleton3D
var enabled: bool = true
var speaking: bool = false
var look_fn: Callable = Callable()        # () -> Vector3 world point to look at; empty = look ahead
var gesture_hand: String = "Right"         # which hand does most of the talking
var intensity: float = 1.0                 # 0..1.5 overall amount of acting
var straighten: float = 1.0                # 0..1 how much of the clip's sideways lean is removed (hips / shoulders / head levelled)
var anim: AnimationPlayer = null           # when its current clip is a "stand"/"idle" clip the arms are lowered to a neutral standing pose
var face: Node = null                      # optional FaceRig: mirrors `speaking`
var authored_posture: bool = false         # baked humanoid clips already contain the relaxed arm pose

var _t: float = 0.0
var _env: float = 0.0                       # smoothed gesture envelope 0..1
var _beat_target: float = 0.0
var _beat_timer: float = 0.8
var _nod: float = 0.0
var _nod_target: float = 0.0
var _head_yaw: float = 0.0
var _head_pitch: float = 0.0
var _away_timer: float = 4.0
var _away_yaw: float = 0.0
var _bones: Dictionary = {}
var _talk_w: float = 0.0   # 0..1, eases in / out over ~0.4 s: speech gestures never switch on or off in one frame
var _rest_w: float = 0.0   # 0..1, the relaxed standing-arms offset, eased the same way
var _stand_w: float = 0.0
var _applied: Dictionary = {}   # bone -> [pose before our change, pose after our change] (this frame)

const X := Vector3(0, 0, -1)
const Y := Vector3.UP
const Z := Vector3.RIGHT


func setup(a: Node3D, skeleton: Skeleton3D) -> void:
	actor = a
	sk = skeleton
	name = "ActorActing"
	for n in ["LeftUpLeg", "RightUpLeg", "HeadTop_End", "Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand"]:
		_bones[n] = sk.find_bone("mixamorig_" + n)
	_t = randf() * 10.0


func _rot(bone_name: String, axis_actor: Vector3, deg: float) -> void:
	var bone: int = int(_bones.get(bone_name, -1))
	if bone < 0 or absf(deg) < 0.001:
		return
	var sk_basis := sk.global_transform.basis.orthonormalized()
	var act_basis := actor.global_transform.basis.orthonormalized()
	var axis_sk: Vector3 = (sk_basis.inverse() * (act_basis * axis_actor)).normalized()
	var parent := sk.get_bone_parent(bone)
	var parent_g := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	var cur_q := sk.get_bone_pose_rotation(bone)
	var cur_g := (parent_g * Basis(cur_q)).orthonormalized()
	var new_g := Basis(axis_sk, deg_to_rad(deg)) * cur_g
	var new_q := (parent_g.inverse() * new_g).get_rotation_quaternion()
	sk.set_bone_pose_rotation(bone, new_q)
	if _applied.has(bone):
		(_applied[bone] as Array)[1] = new_q
	else:
		_applied[bone] = [cur_q, new_q]


func _process(delta: float) -> void:
	if not enabled or sk == null or actor == null or not actor.visible:
		return
	_t += delta
	# If no clip rewrote a bone since our last change (paused / no track), undo it first so the offsets never accumulate.
	for b in _applied.keys():
		var pair: Array = _applied[b]
		if (sk.get_bone_pose_rotation(b) as Quaternion).is_equal_approx(pair[1] as Quaternion):
			sk.set_bone_pose_rotation(b, pair[0] as Quaternion)
	_applied.clear()
	_fix_hands()
	var standing := anim == null or not anim.is_playing() or String(anim.current_animation) in ["stand", "idle", ""]
	var ew := 1.0 - exp(-6.0 * delta)
	# talking gestures only while standing or seated: on top of a walk clip they threw the arm straight out sideways
	# (frame capture of Chachu on the stairs, 16 Nov); the face still talks
	_talk_w = lerpf(_talk_w, 1.0 if (speaking and standing) else 0.0, ew)
	_stand_w = lerpf(_stand_w, 1.0 if (standing and anim != null and not authored_posture) else 0.0, ew)
	_rest_w = lerpf(_rest_w, 1.0 if (standing and anim != null and authored_posture and not speaking) else 0.0, ew)
	if _stand_w > 0.001:
		_neutral_stand(_stand_w)
	if _rest_w > 0.001:
		# The baked idle holds the arms a little away from the body with locked elbows (reads as a bind pose at the door):
		# let them hang in against the thighs and give the elbows a soft bend.
		for sd in ["Left", "Right"]:
			_rot(sd + "Arm", Z, 7.0 * _side(sd + "Arm") * _rest_w)
			_rot(sd + "ForeArm", X, -10.0 * _rest_w)
	if straighten > 0.0:
		_straighten()
	if face != null:
		face.set("speaking", speaking)
	var k := intensity
	# --- breathing: slow chest swell, tiny shoulder lift ---
	var br := sin(_t * 1.45)
	_rot("Spine1", X, br * 0.7 * k)
	_rot("Spine2", X, br * 0.5 * k)
	_rot("LeftShoulder", Y, br * 0.5 * k)
	_rot("RightShoulder", Y, -br * 0.5 * k)
	# weight shift: hips sway very slowly
	_rot("Spine", Z, sin(_t * 0.31) * 0.9 * k)

	# --- speech beats ---
	_beat_timer -= delta
	if _beat_timer <= 0.0:
		if speaking:
			# short phrases separated by small pauses; a beat is a gesture with a nod
			if randf() < 0.28:
				_beat_target = 0.0
				_beat_timer = randf_range(0.5, 1.1)   # pause
			else:
				_beat_target = randf_range(0.45, 1.0)
				_nod_target = randf_range(2.0, 5.5)
				_beat_timer = randf_range(0.55, 1.3)
		else:
			_beat_target = 0.0
			_nod_target = 0.0
			_beat_timer = 0.5
	_env = lerpf(_env, _beat_target, 1.0 - exp(-4.0 * delta))
	_nod = lerpf(_nod, _nod_target, 1.0 - exp(-9.0 * delta))
	_nod_target = lerpf(_nod_target, 0.0, 1.0 - exp(-5.0 * delta))
	if _talk_w > 0.001:
		var g := gesture_hand
		var o := "Left" if g == "Right" else "Right"
		var wob := sin(_t * 5.3) * 0.12
		var w := _talk_w * k
		# talking hand: upper arm forward/out, forearm raised, wrist flick (all of it scaled by the eased talk weight)
		_rot(g + "Arm", X, (-10.0 - 14.0 * _env) * w)
		_rot(g + "Arm", Z, -14.0 * _side(g + "Arm") * (0.5 + _env) * w)
		_rot(g + "ForeArm", X, (-34.0 - 28.0 * _env + wob * 24.0) * w)
		_rot(g + "Hand", X, wob * 26.0 * _env * w)
		# other hand: lifts a little in sympathy
		_rot(o + "Arm", X, -6.0 * _env * w)
		_rot(o + "ForeArm", X, -22.0 * _env * w)

	# --- head: look at the target with delay, idle micro motion, occasional look-away ---
	var want_yaw := 0.0
	var want_pitch := 0.0
	_away_timer -= delta
	if _away_timer <= 0.0:
		_away_yaw = randf_range(-28.0, 28.0) if randf() < 0.5 else 0.0
		_away_timer = randf_range(2.5, 6.0) if _away_yaw == 0.0 else randf_range(0.8, 1.6)
	if look_fn.is_valid():
		var head_i: int = int(_bones["Head"])
		var head_pos: Vector3 = sk.global_transform * sk.get_bone_global_pose(head_i).origin
		var d: Vector3 = actor.global_transform.basis.orthonormalized().inverse() * ((look_fn.call() as Vector3) - head_pos)
		var flat := Vector2(d.x, d.z).length()
		if flat > 0.1:
			want_yaw = clampf(rad_to_deg(atan2(-d.z, d.x)), -42.0, 42.0)
			want_pitch = clampf(rad_to_deg(atan2(-d.y, flat)), -25.0, 25.0)   # positive = look down (pitch about -Z leans forward)
	want_yaw += _away_yaw * 0.5
	_head_yaw = lerpf(_head_yaw, want_yaw, 1.0 - exp(-2.6 * delta))
	_head_pitch = lerpf(_head_pitch, want_pitch, 1.0 - exp(-2.6 * delta))
	var micro_y := sin(_t * 0.61) * 1.6 + sin(_t * 1.7 + 2.0) * 0.6
	var micro_p := sin(_t * 0.47 + 1.0) * 1.1
	# split the turn between neck and head so the body does not freeze while the head swings
	_rot("Neck", Y, (_head_yaw * 0.35 + micro_y * 0.4) * k)
	_rot("Head", Y, (_head_yaw * 0.65 + micro_y * 0.6) * k)
	_rot("Neck", X, (_head_pitch * 0.35 + micro_p * 0.4 + _nod * 0.3) * k)
	_rot("Head", X, (_head_pitch * 0.65 + micro_p * 0.6 + _nod * 0.7) * k)


## +1 if this (Left/Right) bone lies on the +Z side of the body in actor space, -1 on the -Z side (rigs differ in which side is "right")
func _side(bone_name: String) -> float:
	return 1.0 if _apos(bone_name).z - _apos("Hips").z >= 0.0 else -1.0


## actor-space position of a bone (relative to the actor origin, rig facing +X, up +Y, right +Z)
## The rig's hands come out of the retargeted clips twisted about the forearm (palms facing back, thumbs out), which
## reads as "reversed hands". Counter-twist each hand around its own forearm axis every frame, after the clip.
@export var hand_twist_right: float = 0.0   # was 80: turned the palms to face forward (2026-11-13 pose test)
@export var hand_twist_left: float = 0.0
@export var level_shoulders: bool = false   # resetting the collarbones to the bind pose pinched the shoulders in

func _fix_hands() -> void:
	# level the collarbones: the clips lift one shoulder higher than the other (Uncle looked tilted); back to rest
	for sh in (["LeftShoulder", "RightShoulder"] if level_shoulders else []):
		var bi: int = int(_bones.get(sh, -1))
		if bi >= 0:
			sk.set_bone_pose_rotation(bi, sk.get_bone_rest(bi).basis.get_rotation_quaternion())
	for side in [["Right", hand_twist_right], ["Left", hand_twist_left]]:
		var axis := _apos(side[0] + "Hand") - _apos(side[0] + "ForeArm")
		if axis.length() > 0.01 and absf(float(side[1])) > 0.01:
			_rot(side[0] + "Hand", axis.normalized(), float(side[1]))


func _apos(bone_name: String) -> Vector3:
	var i: int = int(_bones.get(bone_name, -1))
	if i < 0:
		return Vector3.ZERO
	var world := sk.global_transform * sk.get_bone_global_pose(i).origin
	return actor.global_transform.basis.orthonormalized().inverse() * (world - actor.global_position)


## The Mixamo idle/walk clips lean the whole body to one side (weight shift, tilted shoulders, cocked head). Level the hip line, then the
## shoulder line (spread over the spine), then the head, so every character stands upright; the remaining sway comes from our own
## small overlays. Left/right tilt only: the forward/back posture of the clip is kept.
func _straighten() -> void:
	var s := straighten
	var hv := _apos("RightUpLeg") - _apos("LeftUpLeg")
	if hv.z < 0.0:
		hv = -hv
	_rot("Hips", Z, rad_to_deg(atan2(hv.y, hv.z)) * 0.7 * s)
	for pair in [["Spine", 0.34], ["Spine1", 0.5], ["Spine2", 1.0]]:
		var sv := _apos("RightArm") - _apos("LeftArm")
		if sv.z < 0.0:
			sv = -sv
		_rot(pair[0], Z, rad_to_deg(atan2(sv.y, sv.z)) * float(pair[1]) * s)
	var up := _apos("HeadTop_End") - _apos("Head")
	if up.length() > 0.05:
		_rot("Head", Z, -rad_to_deg(atan2(up.z, up.y)) * s)


## Standing pose from the symmetric rest pose of the rig ("stand" clip): upright and level by construction.
func _neutral_stand(w: float = 1.0) -> void:
	# The rig's rest pose already hangs the arms relaxed at the sides; just ease the elbows forward a touch and drop the shoulders slightly.
	_rot("RightForeArm", X, -12.0 * w)
	_rot("LeftForeArm", X, -12.0 * w)
