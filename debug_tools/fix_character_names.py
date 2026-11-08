import os
import re

SCRIPT_DIR = r"G:\Games For Playstore\the-uncle\scripts"
SCENE_DIR = r"G:\Games For Playstore\the-uncle\scenes"

replacements = [
    (re.compile(r'\bUncle Ravi\b', re.IGNORECASE), lambda m: "UNCLE NADEEM" if m.group(0).isupper() else "Uncle Nadeem"),
    (re.compile(r'\bChacha Ravi\b', re.IGNORECASE), lambda m: "CHACHA NADEEM" if m.group(0).isupper() else "Chacha Nadeem"),
    (re.compile(r'\"Ravi\"'), '"Nadeem"'),
    (re.compile(r'\"Ravi:'), '"Nadeem:'),
    (re.compile(r'Ravi was nowhere to be found'), 'Uncle Nadeem was nowhere to be found'),
    (re.compile(r'Ravi is not who he claims to be'), 'Uncle Nadeem is not who he claims to be'),
    (re.compile(r'Check Uncle Ravi\'s bedroom'), "Check Uncle Nadeem's bedroom"),
    (re.compile(r'Avoid Uncle Ravi'), 'Avoid Uncle Nadeem'),
]

modified_count = 0

for base_dir in [SCRIPT_DIR, SCENE_DIR]:
    for root, _, files in os.walk(base_dir):
        for f in files:
            if f.endswith(".gd") or f.endswith(".tscn"):
                path = os.path.join(root, f)
                with open(path, "r", encoding="utf-8", errors="ignore") as file:
                    content = file.read()
                new_content = content
                for pattern, repl in replacements:
                    new_content = pattern.sub(repl, new_content)
                if new_content != content:
                    with open(path, "w", encoding="utf-8") as file:
                        file.write(new_content)
                    modified_count += 1
                    print(f"Updated {f}")

print(f"Total files updated for character name: {modified_count}")
