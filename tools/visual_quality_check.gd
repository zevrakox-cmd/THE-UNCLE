extends "res://debug_tools/c1_harness.gd"
## Isolated screenshot/measurement pass; does not change the shared harness.
var _visual_report: Dictionary = {}

func _enter_tree() -> void:
	A11y.ui_language = "ur" if "ur" in OS.get_cmdline_user_args() else "en"

func run_handprobe() -> void:
	await get_tree().create_timer(2.0).timeout
	player.call("equip_flashlight", true)
	await get_tree().create_timer(0.5).timeout
	var torch_model: Node3D = player.get("flashlight_model") as Node3D
	var arms_root: Node3D = player.get("arms") as Node3D
	var skeleton: Skeleton3D = arms_root.find_child("Skeleton3D", true, false) as Skeleton3D
	var points: Dictionary = {}
	for bone_index: int in skeleton.get_bone_count():
		var bone_label: String = skeleton.get_bone_name(bone_index)
		if bone_label.ends_with(".R"):
			points[bone_label] = str(torch_model.to_local(skeleton.to_global(skeleton.get_bone_global_pose(bone_index).origin)))
	var output: FileAccess = FileAccess.open(OUT + "hand_probe.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(points, "\t"))
	output.close()
	get_tree().quit()

func _record_bones(label: String) -> void:
	var skeleton: Skeleton3D = sqd.get("_uncle_skeleton") as Skeleton3D
	var measurements: Dictionary = {}
	for bone_label: String in ["Hips", "Spine2", "Head", "LeftShoulder", "RightShoulder", "LeftArm", "RightArm", "LeftForeArm", "RightForeArm", "LeftHand", "RightHand", "RightHandMiddle1", "RightHandMiddle2", "RightHandMiddle3", "RightHandIndex1", "RightHandPinky1"]:
		var bone_index: int = skeleton.find_bone("mixamorig_" + bone_label)
		if bone_index >= 0:
			measurements[bone_label] = str(sqd.uncle_actor.to_local(skeleton.to_global(skeleton.get_bone_global_pose(bone_index).origin)))
	_visual_report[label] = measurements
	var modifier: SkeletonModifier3D = skeleton.get_node_or_null("UnclePosture") as SkeletonModifier3D
	if modifier != null:
		modifier.modification_processed.connect(func() -> void:
			var left_point: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_LeftArm")).origin)
			var right_point: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_RightArm")).origin)
			measurements["deformed_shoulder_span_m"] = left_point.distance_to(right_point)
		, CONNECT_ONE_SHOT)

func run_visual_quality() -> void:
	var is_before: bool = "before" in OS.get_cmdline_user_args()
	await get_tree().create_timer(3.0).timeout
	var wide_screen: bool = "wide" in OS.get_cmdline_user_args()
	get_window().size = Vector2i(2400, 1080) if wide_screen else Vector2i(1280, 720)
	if "ur" in OS.get_cmdline_user_args():
		A11y.ui_language = "ur"
	_shot_prefix = ("vq_before_" if is_before else "vq_after_") + "%dx%d_%s_" % [get_window().size.x, get_window().size.y, RenderingServer.get_current_rendering_method()]
	if A11y.ui_language == "ur":
		_shot_prefix += "ur_"
	await get_tree().process_frame
	await get_tree().process_frame
	say("Visual viewport " + str(get_viewport().get_texture().get_size()))
	for active_tween: Tween in get_tree().get_processed_tweens():
		active_tween.kill()
	player.set_physics_process(false)
	player.set("cine_lock", true)
	var character: Node3D = sqd.get("uncle_actor") as Node3D
	sqd.set("_uncle_pose_hold", false)
	sqd.set("_uncle_is_seated", false)
	sqd.call("_reset_uncle_skeletal_pose")
	sqd.call("_play_uncle_anim", "stand", 0.0)
	character.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(6.2, 0.65, -3.4))
	character.visible = true
	await get_tree().create_timer(0.5).timeout
	_record_bones("standing")
	await _place_and_shot(Vector3(6.2, 0.65, -5.7), Vector3(6.2, 1.65, -3.4), "chachu_front", 8)
	sqd.call("_sit_uncle_at_table")
	await get_tree().create_timer(0.5).timeout
	_record_bones("seated")
	await _place_and_shot(Vector3(8.45, 0.65, -6.89), Vector3(6.4, 1.65, -6.89), "dinner_player", 8)
	var near_table: Array[Dictionary] = []
	for child: Node in house.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = child as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var bounds: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		if bounds.get_center().distance_to(Vector3(7.5, 1.5, -6.9)) < 1.9 and bounds.size.length() < 3.0:
			near_table.append({"node": str(mesh_instance.get_path()), "bounds": str(bounds)})
	_visual_report["table"] = near_table
	await _place_and_shot(Vector3(7.5, 1.3, -5.0), Vector3(7.5, 1.52, -6.9), "dinner_food", 8)
	var previous_eye: float = float(player.get("_head_base_y"))
	sqd.call("_seat_player_camera")
	await get_tree().create_timer(1.0).timeout
	await shot("dinner_seated")
	player.call("set_seated", false)
	player.set("_head_base_y", previous_eye)
	sqd.call("_turn_on_tv_screen")
	await _place_and_shot(Vector3(7.2, 0.65, -3.4), Vector3(8.6, 1.5, -1.1), "tv_room", 8)
	var news: Node = sqd.get("_tv_fx") as Node
	if news != null:
		news.call("speak_for", 2.0)
		await get_tree().create_timer(0.24).timeout
		var viewport: SubViewport = news.get("_vp") as SubViewport
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_png(OUT + _shot_prefix + "tv_feed.png")
	player.call("equip_flashlight", true)
	await _place_and_shot(Vector3(5.4, 3.97, -5.0), Vector3(5.6, 4.6, -9.0), "torch_lit", 12)
	sqd.call("_set_house_lights_for_blackout")
	await _place_and_shot(Vector3(5.4, 3.97, -5.0), Vector3(5.6, 4.6, -9.0), "torch_dark", 12)
	var torch_model: Node3D = player.get("flashlight_model") as Node3D
	var arms_root: Node3D = player.get("arms") as Node3D
	var hand_skeleton: Skeleton3D = arms_root.find_child("Skeleton3D", true, false) as Skeleton3D
	var hand_points: Dictionary = {}
	for bone_label: String in ["hand.R", "f_middle.01.R", "f_index.01.R", "f_pinky.01.R", "thumb.01.R"]:
		var bone_index: int = hand_skeleton.find_bone(bone_label)
		if bone_index >= 0:
			hand_points[bone_label] = str(torch_model.to_local(hand_skeleton.to_global(hand_skeleton.get_bone_global_pose(bone_index).origin)))
	_visual_report["torch_hand_in_model"] = hand_points
	var output: FileAccess = FileAccess.open(OUT + _shot_prefix + "measurements.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(_visual_report, "\t"))
	output.close()
	say("[C1-RESULT] failures=0 visual_quality")
	get_tree().quit()
