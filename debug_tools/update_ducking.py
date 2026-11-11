path = 'g:/Games For Playstore/the-uncle/scripts/systems/story_quest_director.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

target = '''	if stream:
		_audio_dialogue.stream = stream
		_audio_dialogue.volume_db = 4.0
		_audio_dialogue.play()'''

replacement = '''	if stream:
		_audio_dialogue.stream = stream
		_audio_dialogue.volume_db = 4.0
		_audio_dialogue.play()
		var audio_mgr := get_node_or_null("/root/Audio")
		if audio_mgr != null and audio_mgr.has_method("_begin_voice_duck"):
			audio_mgr._begin_voice_duck(duration)'''

if target in text:
    text = text.replace(target, replacement, 1)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    print("Updated story_quest_director.gd with audio ducking!")
else:
    print("Target not found in story_quest_director.gd")
