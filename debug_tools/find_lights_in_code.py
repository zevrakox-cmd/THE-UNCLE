import os

for root, dirs, files in os.walk("G:/Games For Playstore/the-uncle"):
    if ".git" in root or ".godot" in root:
        continue
    for f in files:
        if f.endswith(".gd"):
            p = os.path.join(root, f)
            with open(p, "r", encoding="utf-8", errors="ignore") as fl:
                c = fl.read()
                if "OmniLight3D" in c or "SpotLight3D" in c:
                    print("Found lights in:", p)
