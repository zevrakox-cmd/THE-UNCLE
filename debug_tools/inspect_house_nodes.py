import re

with open("G:/Games For Playstore/the-uncle/scenes/environment/house.tscn", "r", encoding="utf-8", errors="ignore") as f:
    text = f.read()

print("Length of house.tscn:", len(text))
matches = re.findall(r'name="([^"]+)"', text)
keywords = ["porch", "stair", "step", "door", "kitchen", "garage", "car", "road", "collision", "player", "story"]
found = {}
for m in matches:
    lm = m.lower()
    for kw in keywords:
        if kw in lm:
            found.setdefault(kw, []).append(m)

for kw, items in found.items():
    print(f"=== {kw} ({len(items)}) ===")
    for item in items[:15]:
        print("  ", item)
