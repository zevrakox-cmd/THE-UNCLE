with open(r'G:\Games For Playstore\the-uncle\scripts\systems\story_quest_director.gd', 'r', encoding='utf-8') as f:
    text = f.read()

text = text.replace('Control.PRESET_BOTTOM_WIDE', 'Control.PRESET_BOTTOM_LEFT')
text = text.replace('offset_left = 220.0\n\t_subtitle_panel.offset_right = -220.0\n\t_subtitle_panel.offset_top = -110.0\n\t_subtitle_panel.offset_bottom = -38.0', 'offset_left = 32.0\n\t_subtitle_panel.offset_top = -135.0\n\t_subtitle_panel.offset_right = 500.0\n\t_subtitle_panel.offset_bottom = -28.0')
text = text.replace('if Audio != null and Audio.has_method(" play_door_shut\):', 'var audio_mgr: Node = get_tree().root.get_node_or_null(\Audio\)\n\t\tif audio_mgr and audio_mgr.has_method(\play_door_shut\):')
text = text.replace('Audio.play_door_shut()', 'audio_mgr.play_door_shut()')

# disable title card
text = text.replace('_ui.add_child(_title_card)', '# _ui.add_child(_title_card)')

with open(r'G:\Games For Playstore\the-uncle\scripts\systems\story_quest_director.gd', 'w', encoding='utf-8') as f:
 f.write(text)
print('DONE')
