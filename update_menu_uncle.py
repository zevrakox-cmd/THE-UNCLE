path = r"G:\Games For Playstore\the-uncle\scenes\ui\main_menu.gd"
with open(path, "r", encoding="utf-8") as f:
    text = f.read()

text = text.replace(
    'var list: Array[StringName] = ap.get_animation_list()',
    'var list: PackedStringArray = ap.get_animation_list()'
)

with open(path, "w", encoding="utf-8") as f:
    f.write(text)

print("Fixed PackedStringArray type in main_menu.gd!")
