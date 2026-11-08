import re

with open(r'G:\Games For Playstore\the-uncle\scenes\environment\house.tscn', 'r', encoding='utf-8') as f:
    text = f.read()

nodes = re.findall(r'\[node name="([^"]+)"(?:\s+type="([^"]+)")?(?:\s+parent="([^"]*)")?(?:\s+instance=ExtResource\("([^"]+)"\))?.*?\](?:\ntransform = Transform3D\(([^\)]+)\))?', text)
print(f"Total nodes found in house.tscn: {len(nodes)}")
for name, ntype, parent, inst, xform in nodes:
    p = parent if parent else "."
    print(f"{p}/{name} (type={ntype}, inst={inst}): {xform}")
