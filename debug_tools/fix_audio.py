path = r'G:\Games For Playstore\the-uncle\scripts\systems\story_quest_director.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

target = 'if Audio != null and Audio.has_method("play_door_shut"):\n\t\t\taudio_mgr.play_door_shut()'
replacement = 'var audio_mgr: Node = get_tree().root.get_node_or_null("Audio")\n\t\tif audio_mgr and audio_mgr.has_method("play_door_shut"):\n\t\t\taudio_mgr.play_door_shut()'

if target in text:
    text = text.replace(target, replacement)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    print("REPLACED")
else:
    print("TARGET NOT FOUND")
