with open(r'G:\Games For Playstore\the-uncle\scripts\ui\settings_menu.gd', 'r', encoding='utf-8') as f:
    lines = f.readlines()

for i, l in enumerate(lines[230:265]):
    print(231 + i, repr(l))
