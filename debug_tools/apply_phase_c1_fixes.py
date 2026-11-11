import re

path = 'g:/Games For Playstore/the-uncle/scripts/systems/story_quest_director.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

# Normalize CRLF for clean matching
crlf = '\r\n' in text
lines = text.splitlines()

# 1. Update _walk_uncle_to_dining_table
old_step1 = '\ttw.tween_property(uncle_actor, "rotation_degrees:y", -173.0, 0.35)\n\ttw.tween_property(uncle_actor, "position", Vector3(3.4, 0.642, -4.8), 1.8)\\\n\t\t.set_trans(Tween.TRANS_LINEAR)\n\t# Step 2: Turn and enter dining area\n\ttw.tween_property(uncle_actor, "rotation_degrees:y", -139.0, 0.35)\n\ttw.tween_property(uncle_actor, "position", Vector3(5.2, 0.6114, -6.89), 2.0)\\\n\t\t.set_trans(Tween.TRANS_LINEAR)\n\t# Step 3: Turn east towards Chair_04 and approach seat\n\ttw.tween_property(uncle_actor, "rotation_degrees:y", -90.0, 0.3)\n\ttw.tween_property(uncle_actor, "position", Vector3(6.386, 0.6114, -6.888), 1.6)\\\n\t\t.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)'

new_step1 = '\ttw.tween_property(uncle_actor, "rotation_degrees:y", -173.0, 0.25)\n\ttw.tween_property(uncle_actor, "position", Vector3(3.4, 0.642, -4.8), 1.4)\\\n\t\t.set_trans(Tween.TRANS_LINEAR)\n\t# Step 2: Turn and enter dining area\n\ttw.tween_property(uncle_actor, "rotation_degrees:y", -139.0, 0.25)\n\ttw.tween_property(uncle_actor, "position", Vector3(5.2, 0.6114, -6.89), 1.5)\\\n\t\t.set_trans(Tween.TRANS_LINEAR)\n\t# Step 3: Turn east towards Chair_04 and approach seat facing table (+X toward Aarav)\n\ttw.tween_property(uncle_actor, "rotation_degrees:y", 0.0, 0.25)\n\ttw.tween_property(uncle_actor, "position", Vector3(6.386, 0.6114, -6.888), 1.2)\\\n\t\t.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)'

# Standardize line breaks for replacement
norm_text = text.replace('\r\n', '\n')
if old_step1 in norm_text:
    norm_text = norm_text.replace(old_step1, new_step1, 1)
    print("Replaced walk steps successfully.")
else:
    print("WARNING: old_step1 not found!")

# 2. Update _sit_uncle_at_table rotation
old_sit = 'func _sit_uncle_at_table() -> void:\n\t_uncle_is_seated = true\n\tif uncle_actor:\n\t\tuncle_actor.position = Vector3(6.386, 0.6114, -6.888)\n\t\tuncle_actor.rotation_degrees = Vector3(0, -90.0, 0)\n\t_apply_uncle_seated_pose()'
new_sit = 'func _sit_uncle_at_table() -> void:\n\t_uncle_is_seated = true\n\tif uncle_actor:\n\t\tuncle_actor.position = Vector3(6.386, 0.6114, -6.888)\n\t\tuncle_actor.rotation_degrees = Vector3(0, 0.0, 0)\n\t_apply_uncle_seated_pose()'

if old_sit in norm_text:
    norm_text = norm_text.replace(old_sit, new_sit, 1)
    print("Replaced _sit_uncle_at_table successfully.")
else:
    print("WARNING: old_sit not found!")

# 3. Update advance_to_dinner to ensure Uncle is seated
old_adv = 'func advance_to_dinner() -> void:\n\tif current_stage != StoryStage.WAIT_FOR_DINNER_SEATING:\n\t\treturn\n\n\tcurrent_stage = StoryStage.DINNER_TABLE'
new_adv = 'func advance_to_dinner() -> void:\n\tif current_stage != StoryStage.WAIT_FOR_DINNER_SEATING:\n\t\treturn\n\n\tif not _uncle_is_seated:\n\t\t_sit_uncle_at_table()\n\n\tcurrent_stage = StoryStage.DINNER_TABLE'

if old_adv in norm_text:
    norm_text = norm_text.replace(old_adv, new_adv, 1)
    print("Replaced advance_to_dinner successfully.")
else:
    print("WARNING: old_adv not found!")

# 4. Update _seat_player_camera
old_cam = '''func _seat_player_camera() -> void:
\tif player == null:
\t\treturn

\tvar cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
\tvar head: Node3D = player.get_node_or_null("Head") as Node3D
\tif cam and head:
\t\t# Lock horizontally behind chair safely outside tabletop footprint on dining floor (0.6114m)
\t\tplayer.global_position = Vector3(8.70, 0.6114, -6.89)
\t\tplayer.rotation_degrees.y = 90.0
\t\tcam.position = Vector3.ZERO
\t\thead.rotation_degrees.x = -4.0
\t\thead.position.y = 1.65

\t\t# Strictly vertical descent — zero clipping through tabletop!
\t\tvar tw := create_tween()
\t\ttw.tween_property(head, "position:y", 0.85, 0.65)\\
\t\t\t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)'''

new_cam = '''func _seat_player_camera() -> void:
\tif player == null:
\t\treturn

\tvar cam: Camera3D = player.get_node_or_null("Head/Camera3D") as Camera3D
\tvar head: Node3D = player.get_node_or_null("Head") as Node3D
\tif cam and head:
\t\t# Lock horizontally behind chair safely outside tabletop footprint on dining floor (0.6114m)
\t\tplayer.global_position = Vector3(8.70, 0.6114, -6.89)
\t\tplayer.rotation_degrees.y = 90.0
\t\tcam.position = Vector3.ZERO
\t\thead.position.y = 1.65
\t\tif "_pitch" in player:
\t\t\tplayer.set("_pitch", deg_to_rad(-4.0))
\t\thead.rotation.x = deg_to_rad(-4.0)

\t\t# Strictly vertical descent to seated eye level (1.46m world)
\t\tvar tw := create_tween()
\t\ttw.tween_property(head, "position:y", 0.85, 0.65)\\
\t\t\t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)'''

if old_cam in norm_text:
    norm_text = norm_text.replace(old_cam, new_cam, 1)
    print("Replaced _seat_player_camera successfully.")
else:
    print("WARNING: old_cam not found!")

# 5. Update _apply_uncle_seated_pose spine/head
old_pose = '''\tif _bone_l_fa >= 0:
\t\t_uncle_skeleton.set_bone_pose_rotation(_bone_l_fa, _rest_l_fa_rot * Quaternion(Vector3.RIGHT, deg_to_rad(55.0)))
\tif _bone_r_fa >= 0:
\t\t_uncle_skeleton.set_bone_pose_rotation(_bone_r_fa, _rest_r_fa_rot * Quaternion(Vector3.RIGHT, deg_to_rad(55.0)))'''

new_pose = '''\tif _bone_l_fa >= 0:
\t\t_uncle_skeleton.set_bone_pose_rotation(_bone_l_fa, _rest_l_fa_rot * Quaternion(Vector3.RIGHT, deg_to_rad(55.0)))
\tif _bone_r_fa >= 0:
\t\t_uncle_skeleton.set_bone_pose_rotation(_bone_r_fa, _rest_r_fa_rot * Quaternion(Vector3.RIGHT, deg_to_rad(55.0)))
\tif _bone_spine1 >= 0:
\t\t_uncle_skeleton.set_bone_pose_rotation(_bone_spine1, _rest_spine1_rot * Quaternion(Vector3.RIGHT, deg_to_rad(-6.0)))
\tif _bone_head >= 0:
\t\t_uncle_skeleton.set_bone_pose_rotation(_bone_head, _rest_head_rot * Quaternion(Vector3.RIGHT, deg_to_rad(6.0)))'''

if old_pose in norm_text:
    norm_text = norm_text.replace(old_pose, new_pose, 1)
    print("Replaced _apply_uncle_seated_pose successfully.")
else:
    print("WARNING: old_pose not found!")

# 6. Update _build_narrative_hud for Objective HUD & Subtitles
old_hud = '''func _build_narrative_hud() -> void:
\t_ui = CanvasLayer.new()
\t_ui.layer = 95
\tadd_child(_ui)

\t# Clean top-left objective text container (no panel, no box)
\t_obj_container = Control.new()
\t_obj_container.name = "ObjectiveContainer"
\t_obj_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
\t_obj_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
\t_obj_container.offset_left = 36.0
\t_obj_container.offset_top = 28.0
\t_obj_container.offset_right = 520.0
\t_obj_container.offset_bottom = 120.0
\t_obj_container.modulate.a = 0.0

\tvar obj_vbox := VBoxContainer.new()
\tobj_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
\tobj_vbox.add_theme_constant_override("separation", 2)
\t_obj_container.add_child(obj_vbox)

\t_obj_header = Label.new()
\t_obj_header.text = "OBJECTIVE"
\t_obj_header.add_theme_font_size_override("font_size", 11)
\t_obj_header.add_theme_color_override("font_color", Color(0.88, 0.72, 0.36, 0.9))
\t_obj_header.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
\t_obj_header.add_theme_constant_override("shadow_offset_x", 1)
\t_obj_header.add_theme_constant_override("shadow_offset_y", 1)
\t_obj_header.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
\t_obj_header.add_theme_constant_override("outline_size", 2)
\tobj_vbox.add_child(_obj_header)

\t_obj_label = Label.new()
\t_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\t_obj_label.add_theme_font_size_override("font_size", 14)
\t_obj_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90, 0.95))
\t_obj_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
\t_obj_label.add_theme_constant_override("shadow_offset_x", 1)
\t_obj_label.add_theme_constant_override("shadow_offset_y", 1)
\t_obj_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
\t_obj_label.add_theme_constant_override("outline_size", 2)
\tobj_vbox.add_child(_obj_label)

\t_ui.add_child(_obj_container)

\t# Clean bottom dialogue container (no panel, no box)
\t_subtitle_container = Control.new()
\t_subtitle_container.name = "SubtitleContainer"
\t_subtitle_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
\t_subtitle_container.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
\t_subtitle_container.offset_top = -88.0
\t_subtitle_container.offset_bottom = -20.0
\t_subtitle_container.offset_left = 140.0
\t_subtitle_container.offset_right = -140.0
\t_subtitle_container.modulate.a = 0.0

\tvar sub_vbox := VBoxContainer.new()
\tsub_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
\tsub_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
\tsub_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
\tsub_vbox.add_theme_constant_override("separation", 2)
\t_subtitle_container.add_child(sub_vbox)

\t_subtitle_speaker = Label.new()
\t_subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
\t_subtitle_speaker.add_theme_font_size_override("font_size", 12)
\t_subtitle_speaker.add_theme_color_override("font_color", Color(0.96, 0.78, 0.38))
\t_subtitle_speaker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
\t_subtitle_speaker.add_theme_constant_override("shadow_offset_x", 1)
\t_subtitle_speaker.add_theme_constant_override("shadow_offset_y", 1)
\t_subtitle_speaker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
\t_subtitle_speaker.add_theme_constant_override("outline_size", 2)
\tsub_vbox.add_child(_subtitle_speaker)

\t_subtitle_text = Label.new()
\t_subtitle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
\t_subtitle_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
\t_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\t_subtitle_text.add_theme_font_size_override("font_size", 15)
\t_subtitle_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
\t_subtitle_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
\t_subtitle_text.add_theme_constant_override("shadow_offset_x", 1)
\t_subtitle_text.add_theme_constant_override("shadow_offset_y", 1)
\t_subtitle_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
\t_subtitle_text.add_theme_constant_override("outline_size", 3)
\tsub_vbox.add_child(_subtitle_text)

\t_ui.add_child(_subtitle_container)'''

new_hud = '''func _build_narrative_hud() -> void:
\t_ui = CanvasLayer.new()
\t_ui.layer = 95
\tadd_child(_ui)

\t# Clean top-left objective text container (no panel, no box)
\t_obj_container = Control.new()
\t_obj_container.name = "ObjectiveContainer"
\t_obj_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
\t_obj_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
\t_obj_container.offset_left = 36.0
\t_obj_container.offset_top = 28.0
\t_obj_container.custom_minimum_size = Vector2(440.0, 100.0)
\t_obj_container.size = Vector2(440.0, 100.0)
\t_obj_container.modulate.a = 0.0

\tvar obj_vbox := VBoxContainer.new()
\tobj_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
\tobj_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
\tobj_vbox.custom_minimum_size = Vector2(440.0, 0.0)
\tobj_vbox.add_theme_constant_override("separation", 3)
\t_obj_container.add_child(obj_vbox)

\t_obj_header = Label.new()
\t_obj_header.text = "OBJECTIVE"
\t_obj_header.add_theme_font_size_override("font_size", 11)
\t_obj_header.add_theme_color_override("font_color", Color(0.88, 0.72, 0.36, 0.9))
\t_obj_header.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
\t_obj_header.add_theme_constant_override("shadow_offset_x", 1)
\t_obj_header.add_theme_constant_override("shadow_offset_y", 1)
\t_obj_header.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
\t_obj_header.add_theme_constant_override("outline_size", 2)
\tobj_vbox.add_child(_obj_header)

\t_obj_label = Label.new()
\t_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\t_obj_label.custom_minimum_size = Vector2(420.0, 0.0)
\t_obj_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
\t_obj_label.add_theme_font_size_override("font_size", 14)
\t_obj_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.90, 0.95))
\t_obj_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
\t_obj_label.add_theme_constant_override("shadow_offset_x", 1)
\t_obj_label.add_theme_constant_override("shadow_offset_y", 1)
\t_obj_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
\t_obj_label.add_theme_constant_override("outline_size", 2)
\tobj_vbox.add_child(_obj_label)

\t_ui.add_child(_obj_container)

\t# Clean bottom dialogue container (no panel, no box, safe bottom bezel margin)
\t_subtitle_container = Control.new()
\t_subtitle_container.name = "SubtitleContainer"
\t_subtitle_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
\t_subtitle_container.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
\t_subtitle_container.offset_top = -140.0
\t_subtitle_container.offset_bottom = -36.0
\t_subtitle_container.offset_left = 120.0
\t_subtitle_container.offset_right = -120.0
\t_subtitle_container.modulate.a = 0.0

\tvar sub_vbox := VBoxContainer.new()
\tsub_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
\tsub_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
\tsub_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
\tsub_vbox.add_theme_constant_override("separation", 2)
\t_subtitle_container.add_child(sub_vbox)

\t_subtitle_speaker = Label.new()
\t_subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
\t_subtitle_speaker.add_theme_font_size_override("font_size", 12)
\t_subtitle_speaker.add_theme_color_override("font_color", Color(0.96, 0.78, 0.38))
\t_subtitle_speaker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
\t_subtitle_speaker.add_theme_constant_override("shadow_offset_x", 1)
\t_subtitle_speaker.add_theme_constant_override("shadow_offset_y", 1)
\t_subtitle_speaker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
\t_subtitle_speaker.add_theme_constant_override("outline_size", 2)
\tsub_vbox.add_child(_subtitle_speaker)

\t_subtitle_text = Label.new()
\t_subtitle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
\t_subtitle_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
\t_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\t_subtitle_text.add_theme_font_size_override("font_size", 15)
\t_subtitle_text.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92))
\t_subtitle_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
\t_subtitle_text.add_theme_constant_override("shadow_offset_x", 1)
\t_subtitle_text.add_theme_constant_override("shadow_offset_y", 1)
\t_subtitle_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
\t_subtitle_text.add_theme_constant_override("outline_size", 3)
\tsub_vbox.add_child(_subtitle_text)

\t_ui.add_child(_subtitle_container)'''

if old_hud in norm_text:
    norm_text = norm_text.replace(old_hud, new_hud, 1)
    print("Replaced _build_narrative_hud successfully.")
else:
    print("WARNING: old_hud not found!")

# 7. Cutlery volume reduction
old_cutlery = '''func _play_cutlery_sfx() -> void:
\tif ResourceLoader.exists("res://assets/audio/sfx/glass_clink.tres"):
\t\t_audio_sfx.stream = load("res://assets/audio/sfx/glass_clink.tres")
\t\t_audio_sfx.volume_db = -4.0
\t\t_audio_sfx.play()'''

new_cutlery = '''func _play_cutlery_sfx() -> void:
\tif ResourceLoader.exists("res://assets/audio/sfx/glass_clink.tres"):
\t\t_audio_sfx.stream = load("res://assets/audio/sfx/glass_clink.tres")
\t\t_audio_sfx.volume_db = -12.0
\t\t_audio_sfx.play()'''

if old_cutlery in norm_text:
    norm_text = norm_text.replace(old_cutlery, new_cutlery, 1)
    print("Replaced _play_cutlery_sfx successfully.")
else:
    print("WARNING: old_cutlery not found!")

# Write back with original CRLF line endings
out_text = norm_text.replace('\n', '\r\n') if crlf else norm_text
with open(path, 'w', encoding='utf-8') as f:
    f.write(out_text)

print("Saved updated story_quest_director.gd successfully.")
