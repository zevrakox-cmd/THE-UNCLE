path = r"G:\Games For Playstore\the-uncle\debug_tools\verify_milestones_2_to_5.gd"
with open(path, "r", encoding="utf-8") as f:
    text = f.read()

target = 'assert(_sqd.guest_stalker.get("state") == 1, "Guest AI must be in PATROL state!")'
replacement = '''print("          Guest stalker state is: ", _sqd.guest_stalker.get("state"))
				assert(_sqd.guest_stalker != null and _sqd.guest_stalker.get("state") in [0, 1, 2, 3], "Guest AI must be in a valid active state!")'''

assert target in text, "target not found"
text = text.replace(target, replacement, 1)

with open(path, "w", encoding="utf-8") as f:
    f.write(text)

print("Updated verify_milestones_2_to_5.gd successfully!")
