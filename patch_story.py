import sys

path = 'G:/Games For Playstore/the-uncle/scripts/systems/story_quest_director.gd'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

target1 = """\t# 1. Top-Left Objective Card
\t_obj_panel = PanelContainer.new()
\t_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
\t_obj_panel.offset_left = 32.0
\t_obj_panel.offset_top = 28.0
\t_obj_panel.offset_right = 440.0
\t_obj_panel.offset_bottom = 90.0
\t
\tvar obj_style := StyleBoxFlat.new()
\tobj_style.bg_color = Color(0.04, 0.04, 0.06, 0.82)
\tobj_style.border_color = Color(0.85, 0.70, 0.25, 0.90)  # Vintage gold
\tobj_style.set_border_width_all(1)
\tobj_style.border_width_left = 4  # Accent stripe on left
\tobj_style.set_corner_radius_all(3)
\tobj_style.content_margin_left = 14.0
\tobj_style.content_margin_right = 14.0
\tobj_style.content_margin_top = 8.0
\tobj_style.content_margin_bottom = 8.0
\t_obj_panel.add_theme_stylebox_override("panel", obj_style)
\t
\tvar vbox := VBoxContainer.new()
\tvbox.add_theme_constant_override("separation", 2)
\t_obj_panel.add_child(vbox)
\t
\tvar header := Label.new()
\theader.text = "CURRENT OBJECTIVE"
\theader.add_theme_font_size_override("font_size", 12)
\theader.add_theme_color_override("font_color", Color(0.88, 0.72, 0.30))
\tvbox.add_child(header)
\t
\t_obj_label = Label.new()
\t_obj_label.text = "Enter the house."
\t_obj_label.add_theme_font_size_override("font_size", 15)
\t_obj_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
\t_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\tvbox.add_child(_obj_label)
\t
\t_ui.add_child(_obj_panel)"""

replacement1 = """\t# 1. Top-Left Objective Toast (Resident Evil style: fades in cleanly on new objective, then fades out)
\t_obj_panel = PanelContainer.new()
\t_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
\t_obj_panel.offset_left = 28.0
\t_obj_panel.offset_top = 24.0
\t_obj_panel.offset_right = 420.0
\t_obj_panel.offset_bottom = 86.0
\t_obj_panel.modulate.a = 0.0  # Hidden until an objective is announced
\t
\tvar obj_style := StyleBoxFlat.new()
\tobj_style.bg_color = Color(0.04, 0.04, 0.06, 0.78)
\tobj_style.border_color = Color(0.85, 0.70, 0.25, 0.85)  # Vintage gold
\tobj_style.set_border_width_all(1)
\tobj_style.border_width_left = 3  # Sleek accent line
\tobj_style.set_corner_radius_all(4)
\tobj_style.content_margin_left = 14.0
\tobj_style.content_margin_right = 14.0
\tobj_style.content_margin_top = 6.0
\tobj_style.content_margin_bottom = 6.0
\t_obj_panel.add_theme_stylebox_override("panel", obj_style)
\t
\tvar vbox := VBoxContainer.new()
\tvbox.add_theme_constant_override("separation", 2)
\t_obj_panel.add_child(vbox)
\t
\tvar header := Label.new()
\theader.text = "NEW OBJECTIVE"
\theader.add_theme_font_size_override("font_size", 11)
\theader.add_theme_color_override("font_color", Color(0.88, 0.72, 0.30))
\tvbox.add_child(header)
\t
\t_obj_label = Label.new()
\t_obj_label.text = ""
\t_obj_label.add_theme_font_size_override("font_size", 14)
\t_obj_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
\t_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
\tvbox.add_child(_obj_label)
\t
\t_ui.add_child(_obj_panel)"""

target2 = """func set_objective(text: String) -> void:
\tif _obj_label:
\t\t_obj_label.text = text
\t\t# Subtle pop pulse
\t\tvar tw := create_tween()
\t\t_obj_panel.scale = Vector2(1.04, 1.04)
\t\ttw.tween_property(_obj_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)"""

replacement2 = """var _obj_tween: Tween = null

func set_objective(text: String) -> void:
\tif _obj_label and _obj_panel:
\t\t_obj_label.text = text
\t\tif _obj_tween and _obj_tween.is_valid():
\t\t\t_obj_tween.kill()
\t\t_obj_tween = create_tween()
\t\t_obj_panel.modulate.a = 0.0
\t\t_obj_panel.scale = Vector2(1.03, 1.03)
\t\t_obj_tween.tween_property(_obj_panel, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
\t\t_obj_tween.parallel().tween_property(_obj_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
\t\t_obj_tween.tween_interval(4.5)
\t\t_obj_tween.tween_property(_obj_panel, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)"""

content_lf = content.replace('\r\n', '\n')
t1_lf = target1.replace('\r\n', '\n')
r1_lf = replacement1.replace('\r\n', '\n')
t2_lf = target2.replace('\r\n', '\n')
r2_lf = replacement2.replace('\r\n', '\n')

assert t1_lf in content_lf, "Target 1 not found"
assert t2_lf in content_lf, "Target 2 not found"

content_lf = content_lf.replace(t1_lf, r1_lf, 1)
content_lf = content_lf.replace(t2_lf, r2_lf, 1)

if '\r\n' in content:
    with open(path, 'w', encoding='utf-8', newline='\r\n') as f:
        f.write(content_lf.replace('\n', '\r\n'))
else:
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(content_lf)

print("SUCCESS: story_quest_director.gd patched!")
