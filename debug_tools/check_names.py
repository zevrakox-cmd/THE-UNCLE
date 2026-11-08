import os

target_dir = r"g:\Games For Playstore\the-uncle"
extensions = (".gd", ".tscn", ".tres", ".json")

matches = []
double_uncles = []

for root, dirs, files in os.walk(target_dir):
    if ".git" in root or ".godot" in root:
        continue
    for f in files:
        if f.endswith(extensions):
            p = os.path.join(root, f)
            with open(p, "r", encoding="utf-8", errors="ignore") as fl:
                content = fl.read()
            if "Uncle Uncle" in content:
                double_uncles.append(p)
                content = content.replace("Uncle Uncle", "Uncle")
                with open(p, "w", encoding="utf-8") as fl:
                    fl.write(content)
            if "Ravi" in content or "ravi" in content:
                # filter out internal variable/method names if any, but report
                lines = [line.strip() for line in content.splitlines() if "ravi" in line.lower()]
                matches.append((p, lines))

print(f"Double uncle fixed in: {double_uncles}")
print(f"Remaining Ravi occurrences: {len(matches)}")
for p, lines in matches:
    print(f"FILE: {p}")
    for l in lines[:5]:
        print(f"   {l}")
