import re

path = r'G:\Games For Playstore\the-uncle\scripts\ui\settings_menu.gd'
with open(path, 'r', encoding='utf-8', errors='replace') as f:
    text = f.read()

# Replace pstyle styling
old_block_start = text.find('\tvar pstyle := StyleBoxFlat.new()')
old_block_end = text.find('\t# Settings version (feature)', old_block_start)

new_block = '''\tvar pstyle := StyleBoxFlat.new()
\tpstyle.bg_color = Color(0.04, 0.035, 0.032, 0.96)
\tpstyle.border_color = Color(0.48, 0.22, 0.20, 0.88)
\tpstyle.set_border_width_all(2)
\tpstyle.set_corner_radius_all(4)
\tpanel_box.add_theme_stylebox_override("panel", pstyle)
\t_panel.add_child(panel_box)

\t# Category subtitle
\tvar header_sub := Label.new()
\theader_sub.text = "THE UNCLE • PREFERENCES"
\theader_sub.add_theme_font_size_override("font_size", 11)
\theader_sub.add_theme_color_override("font_color", Color(0.62, 0.52, 0.45))
\theader_sub.set_anchors_preset(Control.PRESET_TOP_LEFT)
\theader_sub.offset_left = 20.0
\theader_sub.offset_top = 12.0
\t_panel.add_child(header_sub)

\t# Title
\tvar title := Label.new()
\ttitle.text = "SETTINGS"
\ttitle.add_theme_font_size_override("font_size", 22)
\ttitle.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80))
\tvar font_title = load("res://assets/fonts/IMFellEnglishSC-Regular.ttf")
\tif font_title:
\t\ttitle.add_theme_font_override("font", font_title)
\ttitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
\ttitle.set_anchors_preset(Control.PRESET_CENTER_TOP)
\ttitle.offset_top = 8.0
\ttitle.offset_bottom = 36.0
\t_panel.add_child(title)

'''

if old_block_start != -1 and old_block_end != -1:
    text = text[:old_block_start] + new_block + text[old_block_end:]
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    print("SUCCESS: Updated settings_menu.gd")
else:
    print("FAILED: Could not find block", old_block_start, old_block_end)
