import re

path = 'g:/Games For Playstore/the-uncle/scenes/ui/main_menu.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

# 1. Stop animation player to preserve rest pose
patt_anim = r'\t# Find AnimationPlayer and start natural breathing idle loop[\s\S]*?_anim_player\.play\("guest_idle"\)'
repl_anim = '''\t# Stop AnimationPlayer so Uncle stands naturally in his clean rest pose
\tfor a in _uncle_root.find_children("*", "AnimationPlayer", true, false):
\t\t_anim_player = a
\t\tbreak

\tif _anim_player != null:
\t\t_anim_player.stop()'''

text, count1 = re.subn(patt_anim, repl_anim, text)
print(f"AnimationPlayer replacement count: {count1}")

# 2. Add subtle breathing to mixamorig_Spine2 and head tracking in _process
patt_proc = r'(\t# Apply procedural interactive look offsets on Skeleton3D[\s\S]*?)(if _skeleton != null and is_instance_valid\(_skeleton\):[\s\S]*?\n\n)'
def repl_process(m):
    return '''\t# Natural subtle breathing cycle on chest
\tvar breath_phase := sin(_time * 1.8) if not is_frozen else 0.0
\tvar breath_spine := Quaternion(Vector3.FORWARD, deg_to_rad(breath_phase * 0.8))

\t# Apply procedural interactive look offsets on Skeleton3D (head & neck react to buttons, subtle chest breath)
\tif _skeleton != null and is_instance_valid(_skeleton):
\t\tif _bone_head != -1:
\t\t\t_skeleton.set_bone_pose_rotation(_bone_head, _rest_head * glance_head * _curr_head_rot)
\t\tif _bone_neck != -1:
\t\t\t_skeleton.set_bone_pose_rotation(_bone_neck, _rest_neck * _curr_neck_rot)
\t\tif _bone_spine2 != -1:
\t\t\t_skeleton.set_bone_pose_rotation(_bone_spine2, _rest_spine2 * breath_spine * _curr_spine2_rot)

'''

text, count2 = re.subn(patt_proc, repl_process, text)
print(f"Process replacement count: {count2}")

# 3. Replace Ravi occurrences with Uncle Nadeem
text = text.replace('Select how Ravi responds tonight.', 'Select how Uncle Nadeem responds tonight.')
text = text.replace('Practice — Ravi is away; explore freely.', 'Practice — Uncle Nadeem is away; explore freely.')
text = text.replace('# Ravi gestures toward hallway door', '# Uncle Nadeem gestures toward hallway door')

with open(path, 'w', encoding='utf-8') as f:
    f.write(text)

print("Saved scenes/ui/main_menu.gd successfully")
