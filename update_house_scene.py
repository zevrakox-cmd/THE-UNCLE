import re

path = r"G:\Games For Playstore\the-uncle\scenes\environment\house.tscn"
with open(path, "r", encoding="utf-8") as f:
    text = f.read()

# 1. Update Player transform
text = text.replace(
    '[node name="Player" parent="." unique_id=1657821671 instance=ExtResource("3_player")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6, 1, 1.5)',
    '[node name="Player" parent="." unique_id=1657821671 instance=ExtResource("3_player")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2.05, 0.45, 2.8)'
).replace(
    '[node name="Player" parent="." unique_id=1657821671 instance=ExtResource("3_player")]\r\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6, 1, 1.5)',
    '[node name="Player" parent="." unique_id=1657821671 instance=ExtResource("3_player")]\r\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2.05, 0.45, 2.8)'
)

# 2. Add HouseDoorRig node right after CollisionBuilder
rig_node = """[node name="HouseDoorRig" type="Node" parent="." unique_id=1882154999]
script = ExtResource("38_door_rig")
house_model_path = NodePath("../HouseModel")
"""
if "HouseDoorRig" not in text:
    text = text.replace(
        'house_path = NodePath("../HouseModel")',
        'house_path = NodePath("../HouseModel")\n\n' + rig_node
    )

# 3. Remove FrontDoor block
text = re.sub(
    r'\[node name="FrontDoor"[^\[]*',
    '',
    text
)

# 4. Remove BathroomDoor block
text = re.sub(
    r'\[node name="BathroomDoor"[^\[]*',
    '',
    text
)

# 5. Remove KnockingDoor block
text = re.sub(
    r'\[node name="KnockingDoor"[^\[]*',
    '',
    text
)

# 6. Realign Note6_FrontDoor to porch floor
text = re.sub(
    r'(\[node name="Note6_FrontDoor"[^\]]*\]\r?\n)transform = Transform3D\([^)]+\)',
    r'\1transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2.05, 0.45, 0.5)',
    text
)

# 7. Realign TV to real TV_03 position (9.3, 1.5, -2.2)
text = re.sub(
    r'(\[node name="TV"[^\]]*\]\r?\n)transform = Transform3D\([^)]+\)',
    r'\1transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 9.3, 1.5, -2.2)',
    text
)

# 8. Realign TVRemote to coffee table (7.7, 0.65, -2.3)
text = re.sub(
    r'(\[node name="TVRemote"[^\]]*\]\r?\n)transform = Transform3D\([^)]+\)',
    r'\1transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 7.7, 0.65, -2.3)',
    text
)

# 9. Realign Tape1 to coffee table (7.7, 0.65, -2.5)
text = re.sub(
    r'(\[node name="Tape1"[^\]]*\]\r?\n)transform = Transform3D\([^)]+\)',
    r'\1transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 7.7, 0.65, -2.5)',
    text
)

# 10. Realign DinnerChair to dining table (7.5, 0.8, -6.8)
text = re.sub(
    r'(\[node name="DinnerChair"[^\]]*\]\r?\n)transform = Transform3D\([^)]+\)',
    r'\1transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 7.5, 0.8, -6.8)',
    text
)

# 11. Realign Freezer to kitchen fridge (8.8, 1.1, -9.2)
text = re.sub(
    r'(\[node name="Freezer"[^\]]*\]\r?\n)transform = Transform3D\([^)]+\)',
    r'\1transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 8.8, 1.1, -9.2)',
    text
)

# 12. Realign HouseKey to dining table (7.5, 0.85, -7.4)
text = re.sub(
    r'(\[node name="HouseKey"[^\]]*\]\r?\n)transform = Transform3D\([^)]+\)',
    r'\1transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 7.5, 0.85, -7.4)',
    text
)

# 13. Realign ChainCutters under the stairs (4.8, 0.8, -4.2)
text = re.sub(
    r'(\[node name="ChainCutters"[^\]]*\]\r?\n)transform = Transform3D\([^)]+\)',
    r'\1transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 4.8, 0.8, -4.2)',
    text
)

with open(path, "w", encoding="utf-8") as f:
    f.write(text)

print("house.tscn successfully updated!")
