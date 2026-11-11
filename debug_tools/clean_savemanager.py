path = 'g:/Games For Playstore/the-uncle/scenes/ui/main_menu.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

target1 = 'const SaveManager = preload("res://scripts/systems/save_manager.gd")\n'
target2 = 'var has_save: bool = SaveManager.has_save(0)'

if target1 in text:
    text = text.replace(target1, '')
    print('Removed target1')
else:
    print('target1 not found')

if target2 in text:
    text = text.replace(target2, 'var has_save: bool = FileAccess.file_exists("user://saves/slot_0.json")')
    print('Replaced target2')
else:
    print('target2 not found')

with open(path, 'w', encoding='utf-8') as f:
    f.write(text)
