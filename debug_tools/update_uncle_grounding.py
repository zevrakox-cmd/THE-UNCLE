path = r"G:\Games For Playstore\the-uncle\scripts\systems\story_quest_director.gd"
with open(path, "rb") as f:
    content = f.read()

# 1. uncle_actor seated at table
t1 = b'uncle_actor.position = Vector3(6.39, 0.45, -6.89)\r\n\t\tuncle_actor.rotation_degrees = Vector3(0, 0, 0)'
r1 = b'uncle_actor.position = Vector3(6.39, 0.54, -6.89)\r\n\t\tuncle_actor.rotation_degrees = Vector3(0, 90.0, 0)'
assert t1 in content, "t1 not found"
content = content.replace(t1, r1)

# 2. uncle_actor foyer greeting
t2 = b'uncle_actor.position = Vector3(2.04, 0.45, -2.4)'
r2 = b'uncle_actor.position = Vector3(2.04, 0.684, -2.4)'
assert t2 in content, "t2 not found"
content = content.replace(t2, r2)

# 3. player seated camera
t3 = b'player.global_position = Vector3(8.70, 0.45, -6.89)'
r3 = b'player.global_position = Vector3(8.70, 0.54, -6.89)'
assert t3 in content, "t3 not found"
content = content.replace(t3, r3)

t4 = b'tw.tween_property(head, "position:y", 0.75, 0.65)'
r4 = b'tw.tween_property(head, "position:y", 0.85, 0.65)'
assert t4 in content, "t4 not found"
content = content.replace(t4, r4)

with open(path, "wb") as f:
    f.write(content)

print("Updated uncle and player grounding/rotation in story_quest_director.gd successfully")
