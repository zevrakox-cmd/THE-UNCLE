import re

with open("G:/Games For Playstore/the-uncle/scenes/environment/house.tscn", "r", encoding="utf-8") as f:
    text = f.read()

for m in re.finditer(r'\[node name="([^"]*)" type="([^"]*)" parent="([^"]*)"[^\]]*\](?:\s*transform = Transform3D\((.*?)\))?', text):
    name = m.group(1)
    ntype = m.group(2)
    parent = m.group(3)
    trans = m.group(4)
    if "table" in name.lower() or "chair" in name.lower() or "seat" in name.lower():
        if trans:
            parts = [p.strip() for p in trans.split(",")]
            pos = parts[-3:]
            print(f"{name} ({ntype}) under {parent} at pos: {pos}")
        else:
            print(f"{name} ({ntype}) under {parent} (no local transform)")
