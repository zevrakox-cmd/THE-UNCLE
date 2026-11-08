import sys

path = 'G:/Games For Playstore/the-uncle/scripts/systems/game_manager.gd'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

target = """\t_clock_panel = ColorRect.new()
\t_clock_panel.color = Color(0, 0, 0, 0.4)
\t_clock_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
\t_clock_panel.offset_left = -272.0
\t_clock_panel.offset_top = 6.0
\t_clock_panel.offset_right = -10.0
\t_clock_panel.offset_bottom = 60.0
\t_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
\t_ui.add_child(_clock_panel)

\t_clock = _make_label(22, Control.PRESET_TOP_RIGHT)
\t_clock.offset_left = -264.0
\t_clock.offset_top = 10.0
\t_clock.offset_right = -18.0
\t_clock.offset_bottom = 36.0
\t_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
\t_ui.add_child(_clock)

\t_clock_phase = _make_label(12, Control.PRESET_TOP_RIGHT)
\t_clock_phase.offset_left = -264.0
\t_clock_phase.offset_top = 38.0
\t_clock_phase.offset_right = -18.0
\t_clock_phase.offset_bottom = 56.0
\t_clock_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
\t_clock_phase.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
\t_ui.add_child(_clock_phase)

\t# "Checkpoints reached: X/4" — sits just under the clock on the right edge.
\t# Same style as the phase label so it reads as part of the clock block.
\t# Updated by _on_phase_changed() every time the player crosses into a
\t# new act (and an auto-save fires). Hidden during the menu and notes.
\t_checkpoint_label = _make_label(12, Control.PRESET_TOP_RIGHT)
\t_checkpoint_label.offset_left = -264.0
\t_checkpoint_label.offset_top = 58.0
\t_checkpoint_label.offset_right = -18.0
\t_checkpoint_label.offset_bottom = 76.0
\t_checkpoint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
\t_checkpoint_label.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
\t_checkpoint_label.text = "Checkpoints reached: 0/4"
\t_ui.add_child(_checkpoint_label)"""

replacement = """\t_clock_panel = ColorRect.new()
\t_clock_panel.color = Color(0, 0, 0, 0.4)
\t_clock_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
\t_clock_panel.offset_left = -272.0
\t_clock_panel.offset_top = 6.0
\t_clock_panel.offset_right = -10.0
\t_clock_panel.offset_bottom = 60.0
\t_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
\t_clock_panel.visible = false  # Granny / RE standard: clean, immersive exploration HUD
\t_ui.add_child(_clock_panel)

\t_clock = _make_label(22, Control.PRESET_TOP_RIGHT)
\t_clock.offset_left = -264.0
\t_clock.offset_top = 10.0
\t_clock.offset_right = -18.0
\t_clock.offset_bottom = 36.0
\t_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
\t_clock.visible = false  # Clean screen during gameplay
\t_ui.add_child(_clock)

\t_clock_phase = _make_label(12, Control.PRESET_TOP_RIGHT)
\t_clock_phase.offset_left = -264.0
\t_clock_phase.offset_top = 38.0
\t_clock_phase.offset_right = -18.0
\t_clock_phase.offset_bottom = 56.0
\t_clock_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
\t_clock_phase.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
\t_clock_phase.visible = false
\t_ui.add_child(_clock_phase)

\t_checkpoint_label = _make_label(12, Control.PRESET_TOP_RIGHT)
\t_checkpoint_label.offset_left = -264.0
\t_checkpoint_label.offset_top = 58.0
\t_checkpoint_label.offset_right = -18.0
\t_checkpoint_label.offset_bottom = 76.0
\t_checkpoint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
\t_checkpoint_label.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
\t_checkpoint_label.text = "Checkpoints reached: 0/4"
\t_checkpoint_label.visible = false  # Checkpoint saved toasts handle notifications cleanly
\t_ui.add_child(_checkpoint_label)"""

content_lf = content.replace('\r\n', '\n')
t_lf = target.replace('\r\n', '\n')
r_lf = replacement.replace('\r\n', '\n')

assert t_lf in content_lf, "Target not found in game_manager.gd"
content_lf = content_lf.replace(t_lf, r_lf, 1)

if '\r\n' in content:
    with open(path, 'w', encoding='utf-8', newline='\r\n') as f:
        f.write(content_lf.replace('\n', '\r\n'))
else:
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(content_lf)

print("SUCCESS: game_manager.gd top-right HUD cleaned!")
