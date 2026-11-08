import re

with open("G:/Games For Playstore/the-uncle/scenes/environment/house.tscn", "r", encoding="utf-8") as f:
    text = f.read()

for m in re.finditer(r'\[node name="([^"]*Light[^"]*)"[^\]]*\](?:\s*transform = Transform3D\((.*?)\))?', text):
    parts = m.group(2).split(",")[-3:] if m.group(2) else ["none"]
    print(m.group(1), "-->", [p.strip() for p in parts])
