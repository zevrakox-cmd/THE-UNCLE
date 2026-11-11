extends SceneTree
## Offline retarget bake: the supplied 15-bone library -> each existing Mixamo rig.
## Limb directions transfer in model space, preserving target proportions and bind skin.
const Officer := preload("res://scripts/characters/officer_actor.gd")
const OUT := "res://assets/animations/retargeted/"
const MODELS := {
	"officer": "res://assets/characters/police/Character_17_Police.fbx",
	"player": "res://assets/characters/aarav/Character_12.fbx",
	"uncle": "res://assets/animations/guest_idle.glb",
}
const CHAINS := {
	"Spine": ["Spine1", "Head"], "LeftArm": ["LeftArm", "LeftForeArm"], "RightArm": ["RightArm", "RightForeArm"],
	"LeftForeArm": ["LeftForeArm", "LeftHand"], "RightForeArm": ["RightForeArm", "RightHand"],
	"LeftUpLeg": ["LeftUpLeg", "LeftLeg"], "RightUpLeg": ["RightUpLeg", "RightLeg"],
	"LeftLeg": ["LeftLeg", "LeftFoot"], "RightLeg": ["RightLeg", "RightFoot"],
}
const CLIPS := ["idle", "walk", "run", "crouch_idle", "crouch_walk_forward", "sit_down", "sit", "stand_up", "talk", "open_door", "pick_up", "hit"]

func _initialize() -> void:
	call_deferred("bake")

func bone(sk: Skeleton3D, name: String) -> int:
	return sk.find_bone("mixamorig_" + name)

func bake() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var state := GLTFState.new()
	var doc := GLTFDocument.new()
	assert(doc.append_from_file("res://assets/animations/psx_library/glb/source.glb", state) == OK)
	var source := doc.generate_scene(state)
	root.add_child(source)
	var src := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var sap := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	sap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var align := Basis(Vector3.UP, PI * 0.5)
	var report := {}
	for kind in MODELS:
		var target := (load(MODELS[kind]) as PackedScene).instantiate() as Node3D
		root.add_child(target)
		var sk := target.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var ap := target.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var prefix := String(target.get_path_to(sk))
		var reference := Officer.stand_clip(prefix, kind == "uncle")
		var lib := AnimationLibrary.new()
		lib.add_animation("reference", reference)
		for key in ap.get_animation_library_list():
			ap.remove_animation_library(key)
		ap.add_animation_library("", lib)
		ap.play("reference")
		ap.advance(0)
		sk.force_update_all_bone_transforms()
		var poses: Array[Transform3D] = []
		var globals: Array[Transform3D] = []
		for b in sk.get_bone_count():
			poses.append(sk.get_bone_pose(b))
			globals.append(sk.global_transform * sk.get_bone_global_pose(b))
		var hips := bone(sk, "Hips")
		var source_hips := src.find_bone("Hips")
		var src_hip_rest := src.global_transform * src.get_bone_global_rest(source_hips)
		var height_ratio := globals[hips].origin.y / maxf(src_hip_rest.origin.y, 0.1)
		var target_floor := minf(globals[bone(sk, "LeftFoot")].origin.y, globals[bone(sk, "RightFoot")].origin.y)
		var rig_report := {}
		for clip in CLIPS:
			if not sap.has_animation(clip):
				continue
			var source_animation := sap.get_animation(clip)
			var animation := Animation.new()
			animation.length = source_animation.length
			animation.loop_mode = Animation.LOOP_LINEAR if clip in ["idle", "walk", "run", "crouch_idle", "crouch_walk_forward", "sit", "talk"] else Animation.LOOP_NONE
			var tracks := []
			for b in sk.get_bone_count():
				var t := animation.add_track(Animation.TYPE_ROTATION_3D)
				animation.track_set_path(t, NodePath(prefix + ":" + sk.get_bone_name(b)))
				tracks.append(t)
			var position_track := animation.add_track(Animation.TYPE_POSITION_3D)
			animation.track_set_path(position_track, NodePath(prefix + ":mixamorig_Hips"))
			var frames := int(ceil(animation.length * 30.0)) + 1
			var lowest_head := INF
			for frame in frames:
				var time := minf(float(frame) / 30.0, animation.length)
				sap.play(clip)
				sap.seek(time, true)
				sap.advance(0)
				src.force_update_all_bone_transforms()
				for b in sk.get_bone_count():
					sk.set_bone_pose(b, poses[b])
				var source_hip_pose := src.global_transform * src.get_bone_global_pose(source_hips)
				var hip_delta := align * (source_hip_pose.origin - src_hip_rest.origin) * height_ratio
				var hip_position := poses[hips].origin + sk.global_transform.basis.inverse() * hip_delta
				sk.set_bone_pose_position(hips, hip_position)
				for source_name in ["Hips", "Spine", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot"]:
					# Keep the target wrist relative to its animated forearm. Copying
					# a world-space source hand basis counter-rotated the forearm,
					# leaving both wrists bent sideways at right angles.
					if source_name in ["LeftHand", "RightHand"]:
						continue
					var target_name: String = CHAINS[source_name][0] if CHAINS.has(source_name) else source_name
					var sb := src.find_bone(source_name)
					var db := bone(sk, target_name)
					if sb < 0 or db < 0:
						continue
					var want: Basis
					if CHAINS.has(source_name):
						var sc := src.find_bone(CHAINS[source_name][1])
						var dc := bone(sk, CHAINS[source_name][1])
						var src_dir := align * src.global_transform.basis * (src.get_bone_global_pose(sc).origin - src.get_bone_global_pose(sb).origin)
						var ref_dir := globals[dc].origin - globals[db].origin
						want = Basis(Quaternion(ref_dir.normalized(), src_dir.normalized())) * globals[db].basis.orthonormalized()
					else:
						var src_basis := src.global_transform.basis.orthonormalized()
						var delta := src_basis * src.get_bone_global_pose(sb).basis.orthonormalized() * src.get_bone_global_rest(sb).basis.orthonormalized().inverse() * src_basis.inverse()
						want = align * delta * align.inverse() * globals[db].basis.orthonormalized()
					var in_sk := sk.global_transform.basis.orthonormalized().inverse() * want
					var parent := sk.get_bone_parent(db)
					var parent_basis := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
					sk.set_bone_pose_rotation(db, (parent_basis.inverse() * in_sk).get_rotation_quaternion())
					sk.force_update_all_bone_transforms()
				var foot_y := minf((sk.global_transform * sk.get_bone_global_pose(bone(sk, "LeftFoot"))).origin.y, (sk.global_transform * sk.get_bone_global_pose(bone(sk, "RightFoot"))).origin.y)
				if foot_y < target_floor:
					hip_position += sk.global_transform.basis.inverse() * Vector3(0, target_floor - foot_y, 0)
					sk.set_bone_pose_position(hips, hip_position)
				animation.position_track_insert_key(position_track, time, hip_position)
				for b in sk.get_bone_count():
					animation.rotation_track_insert_key(tracks[b], time, sk.get_bone_pose_rotation(b))
				lowest_head = minf(lowest_head, (sk.global_transform * sk.get_bone_global_pose(bone(sk, "Head"))).origin.y)
			var path: String = OUT + String(kind) + "_" + String(clip) + ".tres"
			assert(ResourceSaver.save(animation, path) == OK)
			rig_report[clip] = {"frames": frames, "lowest_head_y": lowest_head, "path": path}
		report[kind] = rig_report
		target.free()
	source.free()
	FileAccess.open("res://evidence/codex_2026_11_11/retarget_bake.json", FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	print("[RETARGET] baked ", MODELS.size() * CLIPS.size(), " clips, preserving existing target models")
	quit()
