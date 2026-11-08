path = r'G:\Games For Playstore\the-uncle\scenes\environment\house.tscn'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

# Replace Player spawn
text = text.replace(
    '[node name="Player" parent="." unique_id=1657821671 instance=ExtResource("3_player")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6, 1, 1.5)',
    '[node name="Player" parent="." unique_id=1657821671 instance=ExtResource("3_player")]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2.05, 0.45, 0.8)'
)

# Replace Note9_EntryPorch
text = text.replace(
    '[node name="Note9_EntryPorch" type="StaticBody3D" parent="." unique_id=1777300001]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6.2, 1, 0.8)',
    '[node name="Note9_EntryPorch" type="StaticBody3D" parent="." unique_id=1777300001]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 1.6, 0.9, 0.4)'
)

# Replace Note6_FrontDoor
text = text.replace(
    '[node name="Note6_FrontDoor" type="StaticBody3D" parent="." unique_id=1777200005]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 6, 0.05, 0.5)',
    '[node name="Note6_FrontDoor" type="StaticBody3D" parent="." unique_id=1777200005]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 2.05, 0.25, -2.0)'
)

with open(path, 'w', encoding='utf-8') as f:
    f.write(text)

print("SUCCESS: Updated house.tscn player spawn and note positions")
