# Automated bug hunt (static)

`python tools/audit/bug_hunt.py` - no Godot needed.

**HIGH 0  ·  MED 0  ·  LOW 8**

| Level | Check | Where | Finding |
|---|---|---|---|
| LOW | absolute node path | `debug_tools/c1_harness.gd:6256` | get_node("/root/Perf").process_mode = Node.PROCESS_MODE_DISABLED |
| LOW | missing file | `debug_tools/c1_harness.gd:4372` | names res://assets/ui/menu/menu_bg_mobile_src.png (not loaded here; check it is optional) |
| LOW | missing file | `debug_tools/recorded_sfx_check.gd:37` | names res://unrelated.res (not loaded here; check it is optional) |
| LOW | missing file | `scripts/fx/gore_fx.gd:21` | names res://assets/fx/blood/handprint.png (not loaded here; check it is optional) |
| LOW | missing file | `scripts/tools/gameplay_recorder.gd:72` | names res://debug_frames/playtest_1_porch_entry.png (not loaded here; check it is optional) |
| LOW | missing file | `scripts/tools/gameplay_recorder.gd:74` | names res://debug_frames/playtest_2_foyer_uncle_domestic.png (not loaded here; check it is optional) |
| LOW | missing file | `scripts/tools/gameplay_recorder.gd:76` | names res://debug_frames/playtest_3_kitchen_walkway.png (not loaded here; check it is optional) |
| LOW | missing file | `scripts/tools/gameplay_recorder.gd:78` | names res://debug_frames/playtest_4_stairs_climb.png (not loaded here; check it is optional) |
