path = r"G:\Games For Playstore\the-uncle\scenes\environment\house.tscn"
with open(path, "r", encoding="utf-8") as f:
    lines = f.readlines()

new_lines = []
skip = False
for i, line in enumerate(lines):
    if any(p in line for p in ['parent="FrontDoor"', 'parent="KnockingDoor"', 'parent="BathroomDoor"']):
        skip = True
        continue
    if skip:
        if line.strip().startswith("[node name=") or line.strip().startswith("[sub_resource") or line.strip().startswith("[connection"):
            skip = False
            new_lines.append(line)
        continue
    new_lines.append(line)

with open(path, "w", encoding="utf-8") as f:
    f.writelines(new_lines)

print("Cleaned lines count:", len(new_lines))
