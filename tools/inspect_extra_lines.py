import pathlib
import re
import json

ROOT = pathlib.Path(__file__).resolve().parents[1]

# 1. intro_director.gd
intro = (ROOT / "scripts/cinematics/intro_director.gd").read_text(encoding="utf-8")
print("=== INTRO_DIRECTOR ===")
for m in re.finditer(r'\[\s*[\d.]+,\s*"(aarav_[^"]+)",\s*"((?:[^"\\]|\\.)*)"', intro):
    print(" ", m.group(1), "=>", m.group(2))
for m in re.finditer(r'_noor_line\(\s*"([^"]+)",\s*"((?:[^"\\]|\\.)*)"', intro):
    print(" ", m.group(1), "=>", m.group(2))
m_ammi = re.search(r'const AMMI_MESSAGE\s*:=\s*"((?:[^"\\]|\\.)*)"', intro)
if m_ammi:
    print("  AMMI_MESSAGE =>", m_ammi.group(1))

# 2. SOFA_TALK
sqd = (ROOT / "scripts/systems/story_quest_director.gd").read_text(encoding="utf-8")
print("\n=== SOFA_TALK ===")
for m in re.finditer(r'\["(aarav_sofa_q_[^"]+)",\s*"((?:[^"\\]|\\.)*)",\s*"(uncle_sofa_a_[^"]+)",\s*"((?:[^"\\]|\\.)*)"\]', sqd):
    print(" ", m.group(1), "=>", m.group(2))
    print(" ", m.group(3), "=>", m.group(4))

# 3. escape_house.gd dictionaries and other strings
esc = (ROOT / "scripts/systems/escape_house.gd").read_text(encoding="utf-8")
print("\n=== ESCAPE_HOUSE EMPTY_LINES / LOCKED_LINE / CHAIN_LINES ===")
for const_name in ("LOCKED_LINE", "CHAIN_LINES", "EMPTY_LINES"):
    m_block = re.search(rf"const {const_name}\s*:=\s*\{{(.*?)\}}", esc, re.S)
    if m_block:
        print(f"-- {const_name} --")
        for s in re.findall(r':\s*(?:\[([^\]]+)\]|"((?:[^"\\]|\\.)*)")', m_block.group(1)):
            if s[1]:
                words = re.findall(r"[a-z0-9]+", s[1].lower())[:7]
                print(f"  esc_{'_'.join(words)} => {s[1]}")
            elif s[0]:
                for item in re.findall(r'"((?:[^"\\]|\\.)*)"', s[0]):
                    words = re.findall(r"[a-z0-9]+", item.lower())[:7]
                    print(f"  esc_{'_'.join(words)} => {item}")

# Also fallback _empty_lines return
m_fb = re.search(r'func _empty_lines.*?return \[(.*?)\]', esc, re.S)
if m_fb:
    print("-- _empty_lines fallback --")
    for item in re.findall(r'"((?:[^"\\]|\\.)*)"', m_fb.group(1)):
        words = re.findall(r"[a-z0-9]+", item.lower())[:7]
        print(f"  esc_{'_'.join(words)} => {item}")
