import re

with open('the-uncle/scenes/environment/house.tscn', 'r', encoding='utf-8') as f:
    text = f.read()

lights = re.findall(r'\[node name="([^"]+)" type="([^"]+Light3D)"[^\]]*\]([\s\S]*?)(?=\[node|\Z)', text)
for name, ltype, body in lights:
    energy = re.search(r'light_energy = ([0-9\.]+)', body)
    color = re.search(r'light_color = Color\(([^)]+)\)', body)
    pos = re.search(r'transform = Transform3D\([^,]+,[^,]+,[^,]+,[^,]+,[^,]+,[^,]+,[^,]+,[^,]+,[^,]+, ([^)]+)\)', body)
    print(f'{name} ({ltype}): energy={energy.group(1) if energy else 1.0}, pos={pos.group(1) if pos else "?"}, color={color.group(1) if color else "white"}')
