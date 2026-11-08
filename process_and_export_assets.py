import bpy
import os
import math

print("=== STARTING THE UNCLE ASSET PROCESSING ===")

base_dir = "G:/Games For Playstore/the-uncle"
assets_dir = os.path.join(base_dir, "assets")
models_doors = os.path.join(assets_dir, "models", "doors")
models_enemy = os.path.join(assets_dir, "models", "enemy")
models_furn = os.path.join(assets_dir, "models", "furniture")
anim_dir = os.path.join(assets_dir, "animations")
raw_anim = os.path.join(assets_dir, "raw_animations")

for d in [models_doors, models_enemy, models_furn, anim_dir]:
    os.makedirs(d, exist_ok=True)

# -------------------------------------------------------------------------
# 1. PROCESS DOOR MESH & ANIMATIONS
# -------------------------------------------------------------------------
print("\n--- 1. Processing Doors ---")
door_src = os.path.join(assets_dir, "interior", "geometry", "doorWood.glb")

# A. Static Door Mesh
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=door_src)

for obj in list(bpy.data.objects):
    if obj.name != 'doorWood.001':
        bpy.data.objects.remove(obj, do_unlink=True)

door = bpy.data.objects['doorWood.001']
door.name = "DoorLeaf"
door.rotation_mode = 'XYZ'
door.location = (0, 0, 0)
door.rotation_euler = (0, 0, 0)
bpy.context.view_layer.objects.active = door
door.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

door_mesh_out = os.path.join(models_doors, "door_wood_01.glb")
bpy.ops.export_scene.gltf(filepath=door_mesh_out, export_format='GLB', export_animations=False)
print(f"Exported Door Mesh: {door_mesh_out}")

# B. Door Open Animation (0 -> -90 deg over 36 frames)
anim_data = door.animation_data_create()
act_open = bpy.data.actions.new(name="door_open")
anim_data.action = act_open

door.rotation_euler = (0, 0, 0)
door.keyframe_insert(data_path="rotation_euler", frame=1)
door.rotation_euler = (0, 0, -math.pi / 2.0)
door.keyframe_insert(data_path="rotation_euler", frame=36)

track_open = anim_data.nla_tracks.new()
track_open.strips.new("door_open", 1, act_open)

bpy.context.scene.frame_start = 1
bpy.context.scene.frame_end = 36

for out_name in ["door_open.glb", "door_open_01.glb"]:
    out_path = os.path.join(anim_dir, out_name)
    bpy.ops.export_scene.gltf(filepath=out_path, export_format='GLB', export_animations=True)
    print(f"Exported Door Open Anim: {out_path} (clip: door_open)")

# C. Door Close Animation (-90 deg -> 0 deg over 36 frames)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=door_src)

for obj in list(bpy.data.objects):
    if obj.name != 'doorWood.001':
        bpy.data.objects.remove(obj, do_unlink=True)

door = bpy.data.objects['doorWood.001']
door.name = "DoorLeaf"
door.rotation_mode = 'XYZ'
door.location = (0, 0, 0)
door.rotation_euler = (0, 0, 0)
bpy.context.view_layer.objects.active = door
door.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

anim_data = door.animation_data_create()
act_close = bpy.data.actions.new(name="door_close")
anim_data.action = act_close

door.rotation_euler = (0, 0, -math.pi / 2.0)
door.keyframe_insert(data_path="rotation_euler", frame=1)
door.rotation_euler = (0, 0, 0)
door.keyframe_insert(data_path="rotation_euler", frame=36)

track_close = anim_data.nla_tracks.new()
track_close.strips.new("door_close", 1, act_close)

bpy.context.scene.frame_start = 1
bpy.context.scene.frame_end = 36

for out_name in ["door_close.glb", "door_close_01.glb"]:
    out_path = os.path.join(anim_dir, out_name)
    bpy.ops.export_scene.gltf(filepath=out_path, export_format='GLB', export_animations=True)
    print(f"Exported Door Close Anim: {out_path} (clip: door_close)")

# -------------------------------------------------------------------------
# 2. PROCESS ENEMY MODEL (GUEST UNCLE)
# -------------------------------------------------------------------------
print("\n--- 2. Processing Enemy Model (guest_uncle.glb) ---")
char_fbx = "G:/Games For Playstore/TheUncle_Assets/02_Characters/Models/Rig/Male/Character_01.fbx"
char_tex = "G:/Games For Playstore/the-uncle/assets/characters/Character_01.png"

def create_ravi_material():
    mat = bpy.data.materials.new(name="M_Uncle_Ravi")
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    if bsdf:
        tex_node = nodes.new('ShaderNodeTexImage')
        if os.path.exists(char_tex):
            tex_image = bpy.data.images.load(char_tex)
            tex_node.image = tex_image
            links.new(tex_node.outputs['Color'], bsdf.inputs['Base Color'])
        bsdf.inputs['Roughness'].default_value = 0.8
    return mat

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=char_fbx)

char_mesh = bpy.data.objects['Character_01']
char_arm = bpy.data.objects['Armature']

char_mesh.data.materials.clear()
char_mesh.data.materials.append(create_ravi_material())

# Clean up all existing actions for static enemy model
for act in list(bpy.data.actions):
    bpy.data.actions.remove(act)
if char_arm.animation_data:
    char_arm.animation_data.action = None

enemy_model_out = os.path.join(models_enemy, "guest_uncle.glb")
bpy.ops.export_scene.gltf(filepath=enemy_model_out, export_format='GLB', export_animations=False)
print(f"Exported Enemy Model: {enemy_model_out}")

# -------------------------------------------------------------------------
# 3. PROCESS ENEMY ANIMATIONS (Mixamo FBX -> Godot GLB)
# -------------------------------------------------------------------------
print("\n--- 3. Processing Enemy Animations ---")

anim_map = [
    {
        "source": os.path.join(raw_anim, "Breathing_Idle.fbx"),
        "target_name": "guest_idle.glb",
        "clip_name": "guest_idle"
    },
    {
        "source": os.path.join(raw_anim, "Standard_Walk.fbx"),
        "target_name": "guest_walk.glb",
        "clip_name": "guest_walk"
    },
    {
        "source": os.path.join(raw_anim, "Running.fbx"),
        "target_name": "guest_chase.glb",
        "clip_name": "guest_chase"
    },
    {
        "source": os.path.join(raw_anim, "Reaching_Out.fbx"),
        "target_name": "guest_grab.glb",
        "clip_name": "guest_grab"
    }
]

for item in anim_map:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # 1. Import Character_01 rig and mesh
    bpy.ops.import_scene.fbx(filepath=char_fbx)
    target_arm = bpy.data.objects['Armature']
    target_mesh = bpy.data.objects['Character_01']
    target_mesh.data.materials.clear()
    target_mesh.data.materials.append(create_ravi_material())
    
    # Remove dummy T-pose action from char_fbx import
    dummy_acts = list(bpy.data.actions)
    
    # 2. Import animation FBX
    bpy.ops.import_scene.fbx(filepath=item["source"])
    imported_arms = [o for o in bpy.data.objects if o.type == 'ARMATURE' and o != target_arm]
    if not imported_arms:
        print(f"ERROR: No armature found in {item['source']}")
        continue
    source_arm = imported_arms[0]
    anim_action = source_arm.animation_data.action
    anim_action.name = item["clip_name"]
    
    # Assign action to target_arm
    target_arm.animation_data.action = anim_action
    
    # Delete the dummy action so ONLY the clean named action is exported
    for d_act in dummy_acts:
        if d_act != anim_action:
            bpy.data.actions.remove(d_act)
    
    # Remove source armature from scene
    bpy.data.objects.remove(source_arm, do_unlink=True)
    
    # Set scene frame range
    bpy.context.scene.frame_start = int(anim_action.frame_range[0])
    bpy.context.scene.frame_end = int(anim_action.frame_range[1])
    
    out_file = os.path.join(anim_dir, item["target_name"])
    bpy.ops.export_scene.gltf(
        filepath=out_file,
        export_format='GLB',
        export_animations=True
    )
    print(f"Exported Animation: {out_file} (clip: {item['clip_name']}, frames: {int(anim_action.frame_range[0])}-{int(anim_action.frame_range[1])})")

# -------------------------------------------------------------------------
# 4. PROCESS PRIORITY 1 FURNITURE MODELS
# -------------------------------------------------------------------------
print("\n--- 4. Processing Furniture Models ---")
furn_src = [
    (os.path.join(assets_dir, "interior", "props", "couchBig.glb"), "couch_01.glb"),
    (os.path.join(assets_dir, "interior", "props", "bed.glb"), "bed_01.glb"),
    (os.path.join(assets_dir, "interior", "props", "bookshelf.glb"), "bookshelf_01.glb")
]

for src, out_name in furn_src:
    if os.path.exists(src):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=src)
        out_path = os.path.join(models_furn, out_name)
        bpy.ops.export_scene.gltf(filepath=out_path, export_format='GLB')
        print(f"Exported Furniture: {out_path}")

print("\n=== ALL ASSETS PROCESSED AND EXPORTED SUCCESSFULLY ===")
