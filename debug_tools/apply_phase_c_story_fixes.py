import os

target_path = 'the-uncle/scripts/systems/story_quest_director.gd'
with open(target_path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Add skeletal variables after _uncle_anim:
old_anim_vars = """# Uncle & Actor Animation State
var _uncle_anim: AnimationPlayer = null
var _uncle_is_seated: bool = false"""

new_anim_vars = """# Uncle & Actor Animation State
var _uncle_anim: AnimationPlayer = null
var _uncle_skeleton: Skeleton3D = null
var _uncle_is_seated: bool = false

# Skeletal bone indices & rest transforms for procedural acting & seating
var _bone_hips: int = -1
var _bone_l_upleg: int = -1
var _bone_r_upleg: int = -1
var _bone_l_leg: int = -1
var _bone_r_leg: int = -1
var _bone_spine1: int = -1
var _bone_head: int = -1
var _bone_l_arm: int = -1
var _bone_r_arm: int = -1
var _bone_l_fa: int = -1
var _bone_r_fa: int = -1

var _rest_hips_pos: Vector3 = Vector3.ZERO
var _rest_l_upleg_rot: Quaternion = Quaternion.IDENTITY
var _rest_r_upleg_rot: Quaternion = Quaternion.IDENTITY
var _rest_l_leg_rot: Quaternion = Quaternion.IDENTITY
var _rest_r_leg_rot: Quaternion = Quaternion.IDENTITY
var _rest_spine1_rot: Quaternion = Quaternion.IDENTITY
var _rest_head_rot: Quaternion = Quaternion.IDENTITY
var _rest_l_arm_rot: Quaternion = Quaternion.IDENTITY
var _rest_r_arm_rot: Quaternion = Quaternion.IDENTITY
var _rest_l_fa_rot: Quaternion = Quaternion.IDENTITY
var _rest_r_fa_rot: Quaternion = Quaternion.IDENTITY"""

assert old_anim_vars in content, "old_anim_vars not found"
content = content.replace(old_anim_vars, new_anim_vars, 1)

# 2. Update porch approach Uncle reset (line 250):
old_porch_reset = """	if uncle_actor:
		uncle_actor.global_position = Vector3(2.04, 0.45, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		if _uncle_anim:
			_uncle_anim.stop()"""

new_porch_reset = """	if uncle_actor:
		_reset_uncle_skeletal_pose()
		uncle_actor.global_position = Vector3(2.04, 0.678, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		_play_uncle_anim("guest_idle", 0.1)"""

assert old_porch_reset in content, "old_porch_reset not found"
content = content.replace(old_porch_reset, new_porch_reset, 1)

# 3. Update _uncle_step_aside, _walk_uncle_to_dining_table, _sit_uncle_at_table, _uncle_act_gesture:
old_movement_block = """func _uncle_step_aside() -> void:
	if uncle_actor:
		var tw := create_tween()
		tw.tween_property(uncle_actor, "position", Vector3(3.2, 0.45, -3.2), 1.6)\\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(uncle_actor, "rotation_degrees:y", -145.0, 1.2)


func _on_player_entered_foyer() -> void:
	if current_stage >= StoryStage.WAIT_FOR_DINNER_SEATING:
		return

	current_stage = StoryStage.WAIT_FOR_DINNER_SEATING

	if front_door and front_door.has_method("close"):
		front_door.call("close")
	_play_door_shut_sfx()

	_walk_uncle_to_dining_table()


func _walk_uncle_to_dining_table() -> void:
	if uncle_actor == null:
		return

	if _uncle_anim and _uncle_anim.has_animation("walk"):
		_uncle_anim.play("walk", 0.3)

	var tw := create_tween()
	tw.tween_property(uncle_actor, "position", Vector3(3.4, 0.45, -4.8), 2.0)
	tw.tween_property(uncle_actor, "position", Vector3(5.2, 0.45, -6.89), 2.2)
	tw.tween_property(uncle_actor, "position", Vector3(6.39, 0.45, -6.89), 1.8)

	tw.chain().tween_callback(func() -> void:
		_sit_uncle_at_table()
		set_objective("Take your seat at the dining table with Uncle Nadeem.")
		if chair_interactable and chair_interactable.has_method("set_enabled"):
			chair_interactable.call("set_enabled", true)
	)


func _sit_uncle_at_table() -> void:
	_uncle_is_seated = true
	if _uncle_anim:
		_uncle_anim.stop()

	if uncle_actor:
		uncle_actor.position = Vector3(6.39, 0.54, -6.89)
		uncle_actor.rotation_degrees = Vector3(0, 90.0, 0)


func _uncle_act_gesture(gesture: String) -> void:
	if uncle_actor == null:
		return
	if gesture == "nod":
		var tw := create_tween()
		tw.tween_property(uncle_actor, "rotation_degrees:x", 6.0, 0.4)
		tw.tween_property(uncle_actor, "rotation_degrees:x", -3.0, 0.4)
		tw.tween_property(uncle_actor, "rotation_degrees:x", 0.0, 0.3)
	elif gesture == "serve":
		var tw := create_tween()
		tw.tween_property(uncle_actor, "rotation_degrees:x", 10.0, 0.6)
		tw.tween_property(uncle_actor, "rotation_degrees:y", 8.0, 0.6)
		tw.tween_interval(0.5)
		tw.tween_property(uncle_actor, "rotation_degrees:x", 0.0, 0.6)
		tw.tween_property(uncle_actor, "rotation_degrees:y", 0.0, 0.6)"""

new_movement_block = """func _uncle_step_aside() -> void:
	if uncle_actor:
		_reset_uncle_skeletal_pose()
		_play_uncle_anim("walk", 0.2)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(uncle_actor, "position", Vector3(3.2, 0.666, -3.2), 1.6)\\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(uncle_actor, "rotation_degrees:y", -145.0, 1.4)\\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func() -> void:
			_play_uncle_anim("guest_idle", 0.3)
		)


func _on_player_entered_foyer() -> void:
	if current_stage >= StoryStage.WAIT_FOR_DINNER_SEATING:
		return

	current_stage = StoryStage.WAIT_FOR_DINNER_SEATING

	if front_door and front_door.has_method("close"):
		front_door.call("close")
	_play_door_shut_sfx()

	_walk_uncle_to_dining_table()


func _walk_uncle_to_dining_table() -> void:
	if uncle_actor == null:
		return

	_reset_uncle_skeletal_pose()
	_play_uncle_anim("walk", 0.25)

	var tw := create_tween()
	# Step 1: Face and walk down foyer hallway
	tw.tween_property(uncle_actor, "rotation_degrees:y", -173.0, 0.35)
	tw.tween_property(uncle_actor, "position", Vector3(3.4, 0.642, -4.8), 1.8)\\
		.set_trans(Tween.TRANS_LINEAR)
	# Step 2: Turn and enter dining area
	tw.tween_property(uncle_actor, "rotation_degrees:y", -139.0, 0.35)
	tw.tween_property(uncle_actor, "position", Vector3(5.2, 0.6114, -6.89), 2.0)\\
		.set_trans(Tween.TRANS_LINEAR)
	# Step 3: Turn east towards Chair_04 and approach seat
	tw.tween_property(uncle_actor, "rotation_degrees:y", -90.0, 0.3)
	tw.tween_property(uncle_actor, "position", Vector3(6.386, 0.6114, -6.888), 1.6)\\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	tw.chain().tween_callback(func() -> void:
		_sit_uncle_at_table()
		set_objective("Take your seat at the dining table with Uncle Nadeem.")
		if chair_interactable and chair_interactable.has_method("set_enabled"):
			chair_interactable.call("set_enabled", true)
	)


func _sit_uncle_at_table() -> void:
	_uncle_is_seated = true
	if uncle_actor:
		uncle_actor.position = Vector3(6.386, 0.6114, -6.888)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
	_apply_uncle_seated_pose()


func _uncle_act_gesture(gesture: String) -> void:
	if uncle_actor == null:
		return
	if _uncle_is_seated and _uncle_skeleton:
		if gesture == "nod":
			if _bone_head >= 0:
				var head_nod := _rest_head_rot * Quaternion(Vector3.RIGHT, deg_to_rad(14.0))
				var tw := create_tween()
				tw.tween_method(func(w: float) -> void:
					_uncle_skeleton.set_bone_pose_rotation(_bone_head, _rest_head_rot.slerp(head_nod, w))
				, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE)
				tw.tween_method(func(w: float) -> void:
					_uncle_skeleton.set_bone_pose_rotation(_bone_head, head_nod.slerp(_rest_head_rot, w))
				, 0.0, 1.0, 0.40).set_trans(Tween.TRANS_SINE)
		elif gesture == "serve":
			if _bone_r_arm >= 0 and _bone_r_fa >= 0:
				var arm_serve := _rest_r_arm_rot * Quaternion(Vector3.RIGHT, deg_to_rad(45.0)) * Quaternion(Vector3.FORWARD, deg_to_rad(20.0))
				var fa_serve := _rest_r_fa_rot * Quaternion(Vector3.RIGHT, deg_to_rad(75.0))
				var tw := create_tween()
				tw.tween_method(func(w: float) -> void:
					_uncle_skeleton.set_bone_pose_rotation(_bone_r_arm, _rest_r_arm_rot.slerp(arm_serve, w))
					_uncle_skeleton.set_bone_pose_rotation(_bone_r_fa, _rest_r_fa_rot.slerp(fa_serve, w))
				, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
				tw.tween_interval(0.6)
				tw.tween_method(func(w: float) -> void:
					_uncle_skeleton.set_bone_pose_rotation(_bone_r_arm, arm_serve.slerp(_rest_r_arm_rot, w))
					_uncle_skeleton.set_bone_pose_rotation(_bone_r_fa, fa_serve.slerp(_rest_r_fa_rot, w))
				, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	else:
		if gesture == "nod":
			var tw := create_tween()
			tw.tween_property(uncle_actor, "rotation_degrees:x", 6.0, 0.4)
			tw.tween_property(uncle_actor, "rotation_degrees:x", -3.0, 0.4)
			tw.tween_property(uncle_actor, "rotation_degrees:x", 0.0, 0.3)
		elif gesture == "serve":
			var tw := create_tween()
			tw.tween_property(uncle_actor, "rotation_degrees:x", 10.0, 0.6)
			tw.tween_property(uncle_actor, "rotation_degrees:y", 8.0, 0.6)
			tw.tween_interval(0.5)
			tw.tween_property(uncle_actor, "rotation_degrees:x", 0.0, 0.6)
			tw.tween_property(uncle_actor, "rotation_degrees:y", 0.0, 0.6)"""

assert old_movement_block in content, "old_movement_block not found"
content = content.replace(old_movement_block, new_movement_block, 1)

# 4. Update player seating and standing (_seat_player_camera, _stand_up_from_table):
old_sitting_block = """		# Lock horizontally behind chair safely outside tabletop footprint
		player.global_position = Vector3(8.70, 0.54, -6.89)
		player.rotation_degrees.y = 90.0"""

new_sitting_block = """		# Lock horizontally behind chair safely outside tabletop footprint on dining floor (0.6114m)
		player.global_position = Vector3(8.70, 0.6114, -6.89)
		player.rotation_degrees.y = 90.0"""

assert old_sitting_block in content, "old_sitting_block not found"
content = content.replace(old_sitting_block, new_sitting_block, 1)

old_stand_block = """func _stand_up_from_table() -> void:
	if not _player_seated:
		return

	_player_seated = false
	_play_chair_slide_sfx()

	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.call("set_enabled", false)

	if player:
		var head: Node3D = player.get_node_or_null("Head") as Node3D
		if head:
			var tw := create_tween()
			tw.tween_property(head, "position:y", 1.65, 0.65)\\
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	set_objective("Follow Uncle Nadeem to the living room.")
	show_subtitle("Aarav", "That was wonderful. Thanks, Uncle.", 3.5)

	get_tree().create_timer(1.8).timeout.connect(_advance_to_living_room)"""

new_stand_block = """func _stand_up_from_table() -> void:
	if not _player_seated:
		return

	_player_seated = false
	_play_chair_slide_sfx()

	if chair_interactable and chair_interactable.has_method("set_enabled"):
		chair_interactable.call("set_enabled", false)

	if player:
		var head: Node3D = player.get_node_or_null("Head") as Node3D
		if head:
			var tw := create_tween()
			tw.tween_property(head, "position:y", 1.65, 0.65)\\
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Transition Uncle from seated pose back to standing
	_uncle_is_seated = false
	_reset_uncle_skeletal_pose()
	_play_uncle_anim("guest_idle", 0.3)

	set_objective("Follow Uncle Nadeem to the living room.")
	show_subtitle("Aarav", "That was wonderful. Thanks, Uncle.", 3.5)

	get_tree().create_timer(1.8).timeout.connect(_advance_to_living_room)"""

assert old_stand_block in content, "old_stand_block not found"
content = content.replace(old_stand_block, new_stand_block, 1)

# 5. Update _advance_to_living_room and _advance_to_bedtime:
old_living_bedtime = """func _advance_to_living_room() -> void:
	current_stage = StoryStage.TV_EVENING
	set_objective("Follow Uncle Nadeem to the living room.")

	if uncle_actor:
		if _uncle_anim and _uncle_anim.has_animation("walk"):
			_uncle_anim.play("walk", 0.3)
		var tw := create_tween()
		tw.tween_property(uncle_actor, "global_position", Vector3(8.20, 0.45, -2.50), 3.2)\\
			.set_trans(Tween.TRANS_SINE)
		tw.chain().tween_callback(func() -> void:
			uncle_actor.rotation_degrees = Vector3(0, 90.0, 0)
			if _uncle_anim:
				_uncle_anim.stop()
		)

	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_tv_line1.wav", "Uncle Nadeem", "Let's see what's on the television before we turn in.", 4.0)
		get_tree().create_timer(4.2).timeout.connect(_play_tv_bulletin)
	)


func _play_tv_bulletin() -> void:
	_turn_on_tv_screen()
	_play_voice_line("res://assets/audio/voice/tv_news_bulletin.wav", "TV Anchor", "City Police have issued an advisory for Shanti Enclave after two residents were reported missing earlier this week. Residents are urged to lock all doors and avoid isolated streets after dark.", 9.5)

	get_tree().create_timer(10.2).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_tv_react.wav", "Uncle Nadeem", "Pah! Sensationalism. Probably ran off or had family squabbles. People always look for panic where there is none.", 6.2)
		_uncle_act_gesture("nod")

		get_tree().create_timer(6.8).timeout.connect(func() -> void:
			_play_voice_line("res://assets/audio/voice/uncle_bedtime.wav", "Uncle Nadeem", "I'm heading up to bed, Aarav. My knees ache in this cold. If you get hungry later, check the fridge. Lock the front door before you sleep.", 7.2)
			get_tree().create_timer(7.5).timeout.connect(_advance_to_bedtime)
		)
	)


func _turn_on_tv_screen() -> void:
	_play_audio_tone(350.0, 0.4, 0.4)
	var hm := get_parent().get_node_or_null("HouseModel")
	if hm:
		for n in hm.find_children("*tv*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(0.2, 0.35, 0.45)
			glow.emission_enabled = true
			glow.emission = Color(0.3, 0.5, 0.7)
			glow.emission_energy_multiplier = 1.2
			mi.material_override = glow


func _advance_to_bedtime() -> void:
	if current_stage >= StoryStage.UNCLE_BEDTIME:
		return
	current_stage = StoryStage.UNCLE_BEDTIME
	set_objective("Wait for Uncle Nadeem to head upstairs.")

	if uncle_actor:
		if _uncle_anim and _uncle_anim.has_animation("walk"):
			_uncle_anim.play("walk", 0.3)
		var tw := create_tween()
		tw.tween_property(uncle_actor, "global_position", Vector3(4.55, 0.55, -6.05), 3.0)
		tw.tween_property(uncle_actor, "global_position", Vector3(1.90, 2.22, -5.50), 2.5)
		tw.tween_property(uncle_actor, "global_position", Vector3(4.75, 3.95, -5.42), 2.5)
		tw.tween_property(uncle_actor, "global_position", Vector3(6.42, 4.06, -11.84), 3.5)
		tw.chain().tween_callback(func() -> void:
			_play_door_shut_sfx()
			if uncle_actor:
				uncle_actor.visible = false
			_trigger_kitchen_hunger()
		)"""

new_living_bedtime = """func _advance_to_living_room() -> void:
	current_stage = StoryStage.TV_EVENING
	set_objective("Follow Uncle Nadeem to the living room.")

	if uncle_actor:
		_reset_uncle_skeletal_pose()
		_play_uncle_anim("walk", 0.25)
		var tw := create_tween()
		tw.tween_property(uncle_actor, "rotation_degrees:y", 65.0, 0.35)
		tw.tween_property(uncle_actor, "global_position", Vector3(8.20, 0.6114, -2.50), 3.2)\\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.chain().tween_callback(func() -> void:
			uncle_actor.rotation_degrees = Vector3(0, 90.0, 0)
			_play_uncle_anim("guest_idle", 0.3)
		)

	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_tv_line1.wav", "Uncle Nadeem", "Let's see what's on the television before we turn in.", 4.0)
		get_tree().create_timer(4.2).timeout.connect(_play_tv_bulletin)
	)


func _play_tv_bulletin() -> void:
	_turn_on_tv_screen()
	_play_voice_line("res://assets/audio/voice/tv_news_bulletin.wav", "TV Anchor", "City Police have issued an advisory for Shanti Enclave after two residents were reported missing earlier this week. Residents are urged to lock all doors and avoid isolated streets after dark.", 9.5)

	get_tree().create_timer(10.2).timeout.connect(func() -> void:
		_play_voice_line("res://assets/audio/voice/uncle_tv_react.wav", "Uncle Nadeem", "Pah! Sensationalism. Probably ran off or had family squabbles. People always look for panic where there is none.", 6.2)
		_uncle_act_gesture("nod")

		get_tree().create_timer(6.8).timeout.connect(func() -> void:
			_play_voice_line("res://assets/audio/voice/uncle_bedtime.wav", "Uncle Nadeem", "I'm heading up to bed, Aarav. My knees ache in this cold. If you get hungry later, check the fridge. Lock the front door before you sleep.", 7.2)
			get_tree().create_timer(7.5).timeout.connect(_advance_to_bedtime)
		)
	)


func _turn_on_tv_screen() -> void:
	_play_audio_tone(350.0, 0.4, 0.4)
	var hm := get_parent().get_node_or_null("HouseModel")
	if hm:
		for n in hm.find_children("*tv*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var glow := StandardMaterial3D.new()
			glow.albedo_color = Color(0.2, 0.35, 0.45)
			glow.emission_enabled = true
			glow.emission = Color(0.3, 0.5, 0.7)
			glow.emission_energy_multiplier = 1.2
			mi.material_override = glow


func _advance_to_bedtime() -> void:
	if current_stage >= StoryStage.UNCLE_BEDTIME:
		return
	current_stage = StoryStage.UNCLE_BEDTIME
	set_objective("Wait for Uncle Nadeem to head upstairs.")

	if uncle_actor:
		_reset_uncle_skeletal_pose()
		_play_uncle_anim("walk", 0.25)
		var tw := create_tween()
		tw.tween_property(uncle_actor, "rotation_degrees:y", -145.0, 0.4)
		tw.tween_property(uncle_actor, "global_position", Vector3(4.55, 0.6114, -6.05), 2.8)
		tw.tween_property(uncle_actor, "global_position", Vector3(1.90, 2.22, -5.50), 2.5)
		tw.tween_property(uncle_actor, "global_position", Vector3(4.75, 3.95, -5.42), 2.5)
		tw.tween_property(uncle_actor, "global_position", Vector3(6.42, 4.06, -11.84), 3.5)
		tw.chain().tween_callback(func() -> void:
			_play_door_shut_sfx()
			if uncle_actor:
				uncle_actor.visible = false
			_trigger_kitchen_hunger()
		)"""

assert old_living_bedtime in content, "old_living_bedtime not found"
content = content.replace(old_living_bedtime, new_living_bedtime, 1)

# 6. Update _spawn_uncle_nadeem and add animation/pose helpers:
old_spawn = """func _spawn_uncle_nadeem() -> void:
	if uncle_actor == null and get_parent():
		uncle_actor = get_parent().get_node_or_null("UncleNadeemActor")
	if uncle_actor == null:
		uncle_actor = get_parent().get_node_or_null("UncleNadeemActor")

	if uncle_actor == null:
		var idle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
		if idle_scene:
			uncle_actor = idle_scene.instantiate()
			uncle_actor.name = "UncleNadeemActor"
			add_child(uncle_actor)

	if uncle_actor:
		_uncle_anim = uncle_actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var walk_scene: PackedScene = load("res://assets/animations/guest_walk.glb")
		if walk_scene and _uncle_anim and not _uncle_anim.has_animation("walk"):
			var walk_temp = walk_scene.instantiate()
			var walk_ap = walk_temp.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if walk_ap and walk_ap.has_animation("guest_walk"):
				var w_anim: Animation = walk_ap.get_animation("guest_walk")
				_sanitize_animation_in_place(w_anim)
				var lib = _uncle_anim.get_animation_library("")
				if lib == null:
					lib = AnimationLibrary.new()
					_uncle_anim.add_animation_library("", lib)
				lib.add_animation("walk", w_anim)
			walk_temp.free()

		if _uncle_anim and _uncle_anim.has_animation("guest_idle"):
			_sanitize_animation_in_place(_uncle_anim.get_animation("guest_idle"))

		uncle_actor.position = Vector3(2.04, 0.684, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		if _uncle_anim:
			_uncle_anim.stop()"""

new_spawn = """func _spawn_uncle_nadeem() -> void:
	if uncle_actor == null and get_parent():
		uncle_actor = get_parent().get_node_or_null("UncleNadeemActor")
	if uncle_actor == null:
		uncle_actor = get_parent().get_node_or_null("UncleNadeemActor")

	if uncle_actor == null:
		var idle_scene: PackedScene = load("res://assets/animations/guest_idle.glb")
		if idle_scene:
			uncle_actor = idle_scene.instantiate()
			uncle_actor.name = "UncleNadeemActor"
			add_child(uncle_actor)

	if uncle_actor:
		_uncle_anim = uncle_actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var walk_scene: PackedScene = load("res://assets/animations/guest_walk.glb")
		if walk_scene and _uncle_anim and not _uncle_anim.has_animation("walk"):
			var walk_temp = walk_scene.instantiate()
			var walk_ap = walk_temp.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if walk_ap and walk_ap.has_animation("guest_walk"):
				var w_anim: Animation = walk_ap.get_animation("guest_walk")
				_sanitize_animation_in_place(w_anim)
				var lib = _uncle_anim.get_animation_library("")
				if lib == null:
					lib = AnimationLibrary.new()
					_uncle_anim.add_animation_library("", lib)
				lib.add_animation("walk", w_anim)
			walk_temp.free()

		# Setup animation loops
		if _uncle_anim:
			if _uncle_anim.has_animation("guest_idle"):
				var idl = _uncle_anim.get_animation("guest_idle")
				_sanitize_animation_in_place(idl)
				idl.loop_mode = Animation.LOOP_LINEAR
			if _uncle_anim.has_animation("walk"):
				var wlk = _uncle_anim.get_animation("walk")
				_sanitize_animation_in_place(wlk)
				wlk.loop_mode = Animation.LOOP_LINEAR

		# Cache Skeleton and bone indices for procedural seating and acting
		for c in uncle_actor.find_children("*", "Skeleton3D", true, false):
			_uncle_skeleton = c as Skeleton3D
			break

		if _uncle_skeleton:
			_bone_hips = _uncle_skeleton.find_bone("mixamorig_Hips")
			_bone_l_upleg = _uncle_skeleton.find_bone("mixamorig_LeftUpLeg")
			_bone_r_upleg = _uncle_skeleton.find_bone("mixamorig_RightUpLeg")
			_bone_l_leg = _uncle_skeleton.find_bone("mixamorig_LeftLeg")
			_bone_r_leg = _uncle_skeleton.find_bone("mixamorig_RightLeg")
			_bone_spine1 = _uncle_skeleton.find_bone("mixamorig_Spine1")
			_bone_head = _uncle_skeleton.find_bone("mixamorig_Head")
			_bone_l_arm = _uncle_skeleton.find_bone("mixamorig_LeftArm")
			_bone_r_arm = _uncle_skeleton.find_bone("mixamorig_RightArm")
			_bone_l_fa = _uncle_skeleton.find_bone("mixamorig_LeftForeArm")
			_bone_r_fa = _uncle_skeleton.find_bone("mixamorig_RightForeArm")

			if _bone_hips >= 0:
				_rest_hips_pos = _uncle_skeleton.get_bone_rest(_bone_hips).origin
			if _bone_l_upleg >= 0:
				_rest_l_upleg_rot = _uncle_skeleton.get_bone_rest(_bone_l_upleg).basis.get_rotation_quaternion()
			if _bone_r_upleg >= 0:
				_rest_r_upleg_rot = _uncle_skeleton.get_bone_rest(_bone_r_upleg).basis.get_rotation_quaternion()
			if _bone_l_leg >= 0:
				_rest_l_leg_rot = _uncle_skeleton.get_bone_rest(_bone_l_leg).basis.get_rotation_quaternion()
			if _bone_r_leg >= 0:
				_rest_r_leg_rot = _uncle_skeleton.get_bone_rest(_bone_r_leg).basis.get_rotation_quaternion()
			if _bone_spine1 >= 0:
				_rest_spine1_rot = _uncle_skeleton.get_bone_rest(_bone_spine1).basis.get_rotation_quaternion()
			if _bone_head >= 0:
				_rest_head_rot = _uncle_skeleton.get_bone_rest(_bone_head).basis.get_rotation_quaternion()
			if _bone_l_arm >= 0:
				_rest_l_arm_rot = _uncle_skeleton.get_bone_rest(_bone_l_arm).basis.get_rotation_quaternion()
			if _bone_r_arm >= 0:
				_rest_r_arm_rot = _uncle_skeleton.get_bone_rest(_bone_r_arm).basis.get_rotation_quaternion()
			if _bone_l_fa >= 0:
				_rest_l_fa_rot = _uncle_skeleton.get_bone_rest(_bone_l_fa).basis.get_rotation_quaternion()
			if _bone_r_fa >= 0:
				_rest_r_fa_rot = _uncle_skeleton.get_bone_rest(_bone_r_fa).basis.get_rotation_quaternion()

		# Position on foyer floor (0.678m) facing front entrance
		uncle_actor.position = Vector3(2.04, 0.678, -2.4)
		uncle_actor.rotation_degrees = Vector3(0, -90.0, 0)
		uncle_actor.visible = true
		_play_uncle_anim("guest_idle", 0.1)


func _play_uncle_anim(clip: String, blend: float = 0.2) -> void:
	if _uncle_anim and _uncle_anim.has_animation(clip):
		if _uncle_anim.current_animation != clip or not _uncle_anim.is_playing():
			_uncle_anim.play(clip, blend)


func _apply_uncle_seated_pose() -> void:
	if not _uncle_skeleton:
		return
	if _uncle_anim:
		_uncle_anim.stop()
	if _bone_hips >= 0:
		_uncle_skeleton.set_bone_pose_position(_bone_hips, _rest_hips_pos + Vector3(0.0, -0.44, 0.0))
	if _bone_l_upleg >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_l_upleg, _rest_l_upleg_rot * Quaternion(Vector3.RIGHT, deg_to_rad(85.0)))
	if _bone_r_upleg >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_r_upleg, _rest_r_upleg_rot * Quaternion(Vector3.RIGHT, deg_to_rad(85.0)))
	if _bone_l_leg >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_l_leg, _rest_l_leg_rot * Quaternion(Vector3.RIGHT, deg_to_rad(-85.0)))
	if _bone_r_leg >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_r_leg, _rest_r_leg_rot * Quaternion(Vector3.RIGHT, deg_to_rad(-85.0)))
	if _bone_l_arm >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_l_arm, _rest_l_arm_rot * Quaternion(Vector3.RIGHT, deg_to_rad(30.0)) * Quaternion(Vector3.FORWARD, deg_to_rad(-10.0)))
	if _bone_r_arm >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_r_arm, _rest_r_arm_rot * Quaternion(Vector3.RIGHT, deg_to_rad(30.0)) * Quaternion(Vector3.FORWARD, deg_to_rad(10.0)))
	if _bone_l_fa >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_l_fa, _rest_l_fa_rot * Quaternion(Vector3.RIGHT, deg_to_rad(55.0)))
	if _bone_r_fa >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_r_fa, _rest_r_fa_rot * Quaternion(Vector3.RIGHT, deg_to_rad(55.0)))


func _reset_uncle_skeletal_pose() -> void:
	if not _uncle_skeleton:
		return
	if _bone_hips >= 0:
		_uncle_skeleton.set_bone_pose_position(_bone_hips, _rest_hips_pos)
	if _bone_l_upleg >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_l_upleg, _rest_l_upleg_rot)
	if _bone_r_upleg >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_r_upleg, _rest_r_upleg_rot)
	if _bone_l_leg >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_l_leg, _rest_l_leg_rot)
	if _bone_r_leg >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_r_leg, _rest_r_leg_rot)
	if _bone_spine1 >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_spine1, _rest_spine1_rot)
	if _bone_head >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_head, _rest_head_rot)
	if _bone_l_arm >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_l_arm, _rest_l_arm_rot)
	if _bone_r_arm >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_r_arm, _rest_r_arm_rot)
	if _bone_l_fa >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_l_fa, _rest_l_fa_rot)
	if _bone_r_fa >= 0:
		_uncle_skeleton.set_bone_pose_rotation(_bone_r_fa, _rest_r_fa_rot)"""

assert old_spawn in content, "old_spawn not found"
content = content.replace(old_spawn, new_spawn, 1)

with open(target_path, 'w', encoding='utf-8') as f:
    f.write(content)

print('Successfully applied Phase C story and skeletal improvements to story_quest_director.gd')
