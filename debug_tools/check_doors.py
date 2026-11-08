import re

with open(r'G:\Games For Playstore\the-uncle\scenes\environment\house.tscn', 'r', encoding='utf-8') as f:
    text = f.read()

# Let's inspect HouseModel transform
match = re.search(r'\[node name="HouseModel".*?\]\ntransform = Transform3D\(([^\)]+)\)', text)
if match:
    print("HouseModel transform:", match.group(1))

# Let's find any node with Door in house.tscn
for m in re.finditer(r'\[node name="([^"]*Door[^"]*)"\s+type="([^"]*)"\s+parent="([^"]*)"', text):
    print(f"Door node: {m.group(3)}/{m.group(1)} (type={m.group(2)})")
