import os, re

for root, dirs, files in os.walk("G:/Games For Playstore/the-uncle"):
    if ".git" in root or ".godot" in root:
        continue
    for f in files:
        if f.endswith(".gd") or f.endswith(".tscn"):
            p = os.path.join(root, f)
            with open(p, "r", encoding="utf-8", errors="ignore") as fl:
                c = fl.read()
                if "Chair_01" in c or "Chair_02" in c:
                    print("Found Chair_01/02 in:", p)
