# Automated bug hunt (static)

`python tools/audit/bug_hunt.py` - no Godot needed.

**HIGH 0  ·  MED 0  ·  LOW 13**

| Level | Check | Where | Finding |
|---|---|---|---|
| LOW | absolute node path | `debug_tools/c1_harness.gd:5672` | get_node("/root/Perf").process_mode = Node.PROCESS_MODE_DISABLED |
| LOW | missing file | `debug_tools/c1_harness.gd:4203` | names res://assets/ui/menu/menu_bg_mobile_src.png (not loaded here; check it is optional) |
| LOW | missing file | `debug_tools/recorded_sfx_check.gd:37` | names res://unrelated.res (not loaded here; check it is optional) |
| LOW | missing file | `scripts/fx/gore_fx.gd:21` | names res://assets/fx/blood/handprint.png (not loaded here; check it is optional) |
| LOW | missing file | `scripts/tools/gameplay_recorder.gd:72` | names res://debug_frames/playtest_1_porch_entry.png (not loaded here; check it is optional) |
| LOW | missing file | `scripts/tools/gameplay_recorder.gd:74` | names res://debug_frames/playtest_2_foyer_uncle_domestic.png (not loaded here; check it is optional) |
| LOW | missing file | `scripts/tools/gameplay_recorder.gd:76` | names res://debug_frames/playtest_3_kitchen_walkway.png (not loaded here; check it is optional) |
| LOW | missing file | `scripts/tools/gameplay_recorder.gd:78` | names res://debug_frames/playtest_4_stairs_climb.png (not loaded here; check it is optional) |
| LOW | unused big asset | `assets/props/laundry/bath_curtain_bunched.glb` | 1.8 MB, not named in any script or scene (APK size) |
| LOW | unused big asset | `assets/props/laundry/washroom_clothes_pile.glb` | 3.3 MB, not named in any script or scene (APK size) |
| LOW | unused big asset | `assets/props/laundry/washroom_clothes_pile_Fabric066_1K-JPG_NormalGL.jpg` | 2.2 MB, not named in any script or scene (APK size) |
| LOW | unused big asset | `assets/props/rail/stair_rail_section.glb` | 3.5 MB, not named in any script or scene (APK size) |
| LOW | unused big asset | `assets/props/rail/stair_rail_section_Wood051_1K-JPG_NormalGL.jpg` | 1.6 MB, not named in any script or scene (APK size) |
