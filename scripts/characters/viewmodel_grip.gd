extends SkeletonModifier3D
## Two-bone reach after AnimationMixer, using the supplied rig's actual lengths.
## The recording/animation owns fingers; this modifier only places wrists/elbows.
var target_root: Node3D
var view_camera: Camera3D
var errors: Dictionary = {}
var bones := {"R":["upper_arm.R","forearm.R","hand.R"],"L":["upper_arm.L","forearm.L","hand.L"]}
var fingers := {"R":["f_middle.01.R","f_index.01.R","f_pinky.01.R"],"L":["f_middle.01.L","f_index.01.L","f_pinky.01.L"]}
var anchors := {"R":Vector3(.01,-.01,.22),"L":Vector3(-.10,-.005,-.055)}

## [P2-10] Pre-baked hold pose. When this .tres exists, the hold is loaded instead of sampling the clips at runtime.
## Create it once with bake_hold() (headless, offline) and commit the file.
const BAKED_HOLD := "res://assets/animations/weapon_hold.tres"

## Offline bake: samples the hold pose and saves it to `path`. Returns OK or a save error.
static func bake_hold(ap: AnimationPlayer, sk: Skeleton3D, path: String = BAKED_HOLD) -> Error:
	make_hold(ap, sk, false)
	var library := ap.get_animation_library("")
	if not library.has_animation("weapon_hold"): return ERR_DOES_NOT_EXIST
	return ResourceSaver.save(library.get_animation("weapon_hold"), path)

static func make_hold(ap: AnimationPlayer, sk: Skeleton3D, allow_baked: bool = true) -> void:
	if not ap.has_animation("guard_idle"): return
	if allow_baked and ResourceLoader.exists(BAKED_HOLD):
		var baked := load(BAKED_HOLD) as Animation
		if baked != null:
			var lib := ap.get_animation_library("")
			if lib.has_animation("weapon_hold"): lib.remove_animation("weapon_hold")
			lib.add_animation("weapon_hold", baked)
			return
	ap.play("guard_idle")
	ap.advance(.3)
	var rotations: Array[Quaternion] = []
	var positions: Array[Vector3] = []
	for bone in sk.get_bone_count():
		rotations.append(sk.get_bone_pose_rotation(bone))
		positions.append(sk.get_bone_pose_position(bone))
	for side: String in ["R", "L"]:
		var clip := "grab_" + side
		if not ap.has_animation(clip): continue
		ap.play(clip)
		ap.advance(ap.get_animation(clip).length)
		for bone in sk.get_bone_count():
			var name := String(sk.get_bone_name(bone))
			if name.ends_with("."+side) and not name.begins_with("upper_arm") and not name.begins_with("forearm"):
				rotations[bone] = sk.get_bone_pose_rotation(bone)
	var hold := Animation.new()
	hold.length = 1
	hold.loop_mode = Animation.LOOP_LINEAR
	var prefix := String(ap.get_node(ap.root_node).get_path_to(sk))
	for bone in sk.get_bone_count():
		var path := NodePath(prefix+":"+sk.get_bone_name(bone))
		var track := hold.add_track(Animation.TYPE_ROTATION_3D)
		hold.track_set_path(track,path)
		hold.rotation_track_insert_key(track,0,rotations[bone])
		track = hold.add_track(Animation.TYPE_POSITION_3D)
		hold.track_set_path(track,path)
		hold.position_track_insert_key(track,0,positions[bone])
	var library := ap.get_animation_library("")
	if library.has_animation("weapon_hold"): library.remove_animation("weapon_hold")
	library.add_animation("weapon_hold",hold)

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or not is_instance_valid(target_root) or not is_instance_valid(view_camera): return
	for side: String in anchors:
		var grip: Vector3 = anchors[side]
		var pole := Vector3(.55,-.5,-.05) if side == "R" else Vector3(-.55,-.5,-.05)
		_reach(sk,side,sk.to_local(target_root.to_global(grip)),sk.to_local(view_camera.to_global(pole)))

func _reach(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3) -> void:
	var upper := sk.find_bone(bones[side][0])
	var fore := sk.find_bone(bones[side][1])
	var hand := sk.find_bone(bones[side][2])
	if mini(upper,mini(fore,hand)) < 0: return
	var a := sk.get_bone_global_pose(upper).origin
	var b := sk.get_bone_global_pose(fore).origin
	var c := sk.get_bone_global_pose(hand).origin
	var hand_basis := _grip_basis(sk,side,hand)
	var first := a.distance_to(b)
	var second := b.distance_to(c)
	var direction := (target-a).normalized()
	var distance := clampf(a.distance_to(target),absf(first-second)+.002,first+second-.002)
	var bend := (pole-a) - direction * (pole-a).dot(direction)
	if bend.length_squared() < .00001: bend = direction.cross(Vector3.UP)
	bend = bend.normalized()
	var along := (first*first-second*second+distance*distance)/(2*distance)
	var height := sqrt(maxf(0,first*first-along*along))
	_turn(sk,upper,b-a,direction*along+bend*height)
	b = sk.get_bone_global_pose(fore).origin
	c = sk.get_bone_global_pose(hand).origin
	_turn(sk,fore,c-b,target-b)
	var parent := sk.get_bone_parent(hand)
	var parent_basis := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(hand,(parent_basis.inverse()*hand_basis).get_rotation_quaternion())
	errors[side] = sk.get_bone_global_pose(hand).origin.distance_to(target)

func _grip_basis(sk: Skeleton3D, side: String, hand: int) -> Basis:
	var original := sk.get_bone_global_pose(hand).basis.orthonormalized()
	var middle := sk.find_bone(fingers[side][0])
	var index := sk.find_bone(fingers[side][1])
	var pinky := sk.find_bone(fingers[side][2])
	if mini(middle,mini(index,pinky)) < 0: return original
	var finger := (sk.get_bone_global_pose(middle).origin-sk.get_bone_global_pose(hand).origin).normalized()
	var across := (sk.get_bone_global_pose(index).origin-sk.get_bone_global_pose(pinky).origin).normalized()
	var normal := finger.cross(across).normalized()
	var current_frame := Basis(finger,normal.cross(finger).normalized(),normal)
	var camera_to_skeleton := sk.global_basis.orthonormalized().inverse()*view_camera.global_basis.orthonormalized()
	var desired_finger := camera_to_skeleton*(Vector3.FORWARD if side == "R" else Vector3.RIGHT)
	var desired_normal := camera_to_skeleton*(Vector3.LEFT if side == "R" else Vector3.UP)
	var desired_frame := Basis(desired_finger,desired_normal.cross(desired_finger).normalized(),desired_normal)
	return (desired_frame*current_frame.inverse()*original).orthonormalized()

func _turn(sk: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	if from.length_squared() < .00001 or to.length_squared() < .00001: return
	var desired := Basis(Quaternion(from.normalized(),to.normalized())) * sk.get_bone_global_pose(bone).basis.orthonormalized()
	var parent := sk.get_bone_parent(bone)
	var parent_basis := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(bone,(parent_basis.inverse()*desired).get_rotation_quaternion())
