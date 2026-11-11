import os

file_path = r"g:\Games For Playstore\the-uncle\scenes\ui\main_menu.gd"
with open(file_path, "r", encoding="utf-8") as f:
    lines = f.readlines()

new_geom_lines = """func _build_room_geometry() -> void:
\tvar room := Node3D.new()
\troom.name = "Room"
\t_diorama.add_child(room)

\t# 1. Floor: dark aged wooden floorboards
\tvar floor_mi := MeshInstance3D.new()
\tvar f_mesh := BoxMesh.new()
\tf_mesh.size = Vector3(14.0, 0.2, 12.0)
\tfloor_mi.mesh = f_mesh
\tfloor_mi.position = Vector3(0.0, -0.1, 0.0)
\tvar floor_mat := StandardMaterial3D.new()
\tvar wood_tex_path := "res://assets/environment/house/Textures/WoodPlanks_01.jpg"
\tif ResourceLoader.exists(wood_tex_path):
\t\tvar wtex: Texture2D = load(wood_tex_path)
\t\tfloor_mat.albedo_texture = wtex
\t\tfloor_mat.uv1_scale = Vector3(3.5, 3.5, 3.5)
\tfloor_mat.albedo_color = Color(0.55, 0.45, 0.38)
\tfloor_mat.roughness = 0.85
\tfloor_mi.material_override = floor_mat
\troom.add_child(floor_mi)

\t# 2. Back Wall with vintage domestic wallpaper / aged plaster
\tvar wall_mi := MeshInstance3D.new()
\tvar w_mesh := BoxMesh.new()
\tw_mesh.size = Vector3(14.0, 5.0, 0.3)
\twall_mi.mesh = w_mesh
\twall_mi.position = Vector3(0.0, 2.4, -2.5)
\tvar wall_mat := StandardMaterial3D.new()
\tvar wp_path := "res://assets/interior/geometry/wallWallpaper_albedo.png"
\tif ResourceLoader.exists(wp_path):
\t\twall_mat.albedo_texture = load(wp_path)
\t\twall_mat.uv1_scale = Vector3(5.0, 2.5, 1.0)
\twall_mat.albedo_color = Color(0.55, 0.50, 0.45)
\twall_mat.roughness = 0.88
\twall_mi.material_override = wall_mat
\troom.add_child(wall_mi)

\t# 3. Baseboard / skirting board along floor edge
\tvar baseboard := MeshInstance3D.new()
\tvar b_mesh := BoxMesh.new()
\tb_mesh.size = Vector3(14.0, 0.22, 0.06)
\tbaseboard.mesh = b_mesh
\tbaseboard.position = Vector3(0.0, 0.11, -2.36)
\tvar b_mat := StandardMaterial3D.new()
\tb_mat.albedo_color = Color(0.18, 0.13, 0.09)
\tb_mat.roughness = 0.7
\tbaseboard.material_override = b_mat
\troom.add_child(baseboard)

\t# 4. Hallway Door in Background — dark vintage wood door
\tif ResourceLoader.exists(DOOR_MODEL):
\t\tvar door_scene: PackedScene = load(DOOR_MODEL)
\t\tif door_scene:
\t\t\t_door_root = door_scene.instantiate()
\t\t\t_door_root.name = "HallwayDoor"
\t\t\t_door_root.position = Vector3(1.5, 0.0, -2.42)
\t\t\t_door_root.rotation_degrees = Vector3(0.0, -8.0, 0.0)
\t\t\tvar d_mat := StandardMaterial3D.new()
\t\t\tvar d_tex_path := "res://assets/environment/house/Textures/Wood_10.jpg"
\t\t\tif not ResourceLoader.exists(d_tex_path):
\t\t\t\td_tex_path = "res://assets/environment/house/Textures/Wood.jpg"
\t\t\tif ResourceLoader.exists(d_tex_path):
\t\t\t\td_mat.albedo_texture = load(d_tex_path)
\t\t\t\td_mat.uv1_scale = Vector3(1.0, 2.0, 1.0)
\t\t\td_mat.albedo_color = Color(0.55, 0.48, 0.42)
\t\t\td_mat.roughness = 0.75
\t\t\tfor mi in _door_root.find_children("*", "MeshInstance3D", true, false):
\t\t\t\tif mi is MeshInstance3D:
\t\t\t\t\tmi.material_override = d_mat
\t\t\troom.add_child(_door_root)

\t# 5. Small side table on right
\tvar table_path := "res://assets/interior/props/tableSmall.glb"
\tif ResourceLoader.exists(table_path):
\t\tvar t_scene: PackedScene = load(table_path)
\t\tif t_scene:
\t\t\tvar table: Node3D = t_scene.instantiate()
\t\t\ttable.position = Vector3(1.55, 0.0, -0.65)
\t\t\troom.add_child(table)

\t# 6. Vintage radio on side table
\tvar radio_path := "res://assets/props/interior/radio.glb"
\tif ResourceLoader.exists(radio_path):
\t\tvar r_scene: PackedScene = load(radio_path)
\t\tif r_scene:
\t\t\tvar radio: Node3D = r_scene.instantiate()
\t\t\tradio.position = Vector3(1.55, 0.64, -0.65)
\t\t\tradio.rotation_degrees = Vector3(0, -35.0, 0)
\t\t\troom.add_child(radio)

\t# 7. Vintage wall clock above side table
\tvar clock_path := "res://assets/props/interior/clock.glb"
\tif ResourceLoader.exists(clock_path):
\t\tvar clk_scene: PackedScene = load(clock_path)
\t\tif clk_scene:
\t\t\tvar clock: Node3D = clk_scene.instantiate()
\t\t\tclock.position = Vector3(1.55, 2.2, -2.44)
\t\t\tclock.rotation_degrees = Vector3(0, 90.0, 0)
\t\t\troom.add_child(clock)

\t# 8. Framed family photograph on the back wall
\tvar frame := MeshInstance3D.new()
\tvar fr_mesh := BoxMesh.new()
\tfr_mesh.size = Vector3(0.68, 0.84, 0.04)
\tframe.mesh = fr_mesh
\tframe.position = Vector3(-0.90, 1.85, -2.44)
\tvar fr_mat := StandardMaterial3D.new()
\tfr_mat.albedo_color = Color(0.18, 0.13, 0.09)
\tfr_mat.roughness = 0.65
\tframe.material_override = fr_mat
\troom.add_child(frame)

\tvar portrait := MeshInstance3D.new()
\tvar p_mesh := QuadMesh.new()
\tp_mesh.size = Vector2(0.60, 0.76)
\tportrait.mesh = p_mesh
\tportrait.position = Vector3(-0.90, 1.85, -2.41)
\tvar p_mat := StandardMaterial3D.new()
\tif ResourceLoader.exists(PORTRAIT_TEX):
\t\tp_mat.albedo_texture = load(PORTRAIT_TEX)
\telse:
\t\tp_mat.albedo_color = Color(0.22, 0.18, 0.14)
\tp_mat.roughness = 0.8
\tportrait.material_override = p_mat
\troom.add_child(portrait)

\t# 9. Atmospheric Lighting:
\t# Warm table lamp / amber key light
\tvar lamp_point := OmniLight3D.new()
\tlamp_point.name = "TableLampLight"
\tlamp_point.position = Vector3(1.55, 1.15, -0.65)
\tlamp_point.light_color = Color(1.0, 0.75, 0.45)
\tlamp_point.light_energy = 2.4
\tlamp_point.omni_range = 6.0
\tlamp_point.shadow_enabled = false
\troom.add_child(lamp_point)

\t# Soft directional key angling across Uncle Nadeem
\tvar key_sun := DirectionalLight3D.new()
\tkey_sun.name = "KeyTungsten"
\tkey_sun.rotation_degrees = Vector3(-25.0, -35.0, 0.0)
\tkey_sun.light_energy = 0.75
\tkey_sun.light_color = Color(1.0, 0.82, 0.65)
\tkey_sun.shadow_enabled = false
\troom.add_child(key_sun)

\t# Nocturnal moonlight fill from left
\tvar moon := OmniLight3D.new()
\tmoon.name = "CoolRim"
\tmoon.position = Vector3(-2.2, 2.0, 0.5)
\tmoon.light_color = Color(0.28, 0.42, 0.70)
\tmoon.light_energy = 1.2
\tmoon.omni_range = 7.0
\tmoon.shadow_enabled = false
\troom.add_child(moon)
\n\n"""

new_uncle_lines = """func _build_uncle() -> void:
\tif not ResourceLoader.exists(UNCLE_MODEL):
\t\tpush_warning("[MainMenu] missing Uncle model: " + UNCLE_MODEL)
\t\treturn

\tvar scene: PackedScene = load(UNCLE_MODEL)
\tif scene == null:
\t\treturn

\t_uncle_root = scene.instantiate()
\t_uncle_root.name = "UncleNadeem"
\t_uncle_root.position = Vector3(0.55, 0.0, 0.1)
\t_uncle_root.rotation_degrees = Vector3(0.0, -92.0, 0.0)
\t_diorama.add_child(_uncle_root)

\t# Find Skeleton3D & cache bone indices and rest rotations for interactive looking
\tfor s in _uncle_root.find_children("*", "Skeleton3D", true, false):
\t\t_skeleton = s
\t\tbreak

\tif _skeleton != null:
\t\t_bone_head = _skeleton.find_bone("mixamorig_Head")
\t\t_bone_neck = _skeleton.find_bone("mixamorig_Neck")
\t\t_bone_spine2 = _skeleton.find_bone("mixamorig_Spine2")
\t\tif _bone_head != -1: _rest_head = _skeleton.get_bone_rest(_bone_head).basis.get_rotation_quaternion()
\t\tif _bone_neck != -1: _rest_neck = _skeleton.get_bone_rest(_bone_neck).basis.get_rotation_quaternion()
\t\tif _bone_spine2 != -1: _rest_spine2 = _skeleton.get_bone_rest(_bone_spine2).basis.get_rotation_quaternion()

\t# Find AnimationPlayer and start natural breathing idle loop
\tfor a in _uncle_root.find_children("*", "AnimationPlayer", true, false):
\t\t_anim_player = a
\t\tbreak

\tif _anim_player != null and _anim_player.has_animation("guest_idle"):
\t\tvar anim: Animation = _anim_player.get_animation("guest_idle")
\t\tanim.loop_mode = Animation.LOOP_LINEAR
\t\t# Disable translation tracks (track 0 has -12m offset from raw mocap)
\t\tfor t in range(anim.get_track_count()):
\t\t\tif anim.track_get_type(t) == Animation.TYPE_POSITION_3D:
\t\t\t\tanim.track_set_enabled(t, false)
\t\t_anim_player.play("guest_idle")
\n\n"""

def replace_func(lines_list, func_sig, new_code):
    start = -1
    for i, l in enumerate(lines_list):
        if l.startswith(func_sig):
            start = i
            break
    if start == -1:
        raise ValueError(f"Could not find {func_sig}")
    
    end = -1
    for i in range(start + 1, len(lines_list)):
        if lines_list[i].startswith("func ") or lines_list[i].startswith("# ----"):
            end = i
            break
    if end == -1:
        end = len(lines_list)
    
    new_lines = new_code.splitlines(keepends=True)
    return lines_list[:start] + new_lines + lines_list[end:]

lines = replace_func(lines, "func _build_room_geometry()", new_geom_lines)
lines = replace_func(lines, "func _build_uncle()", new_uncle_lines)

with open(file_path, "w", encoding="utf-8") as f:
    f.writelines(lines)

print("Updated main_menu.gd with sanitized tracks and dark wood textures!")
