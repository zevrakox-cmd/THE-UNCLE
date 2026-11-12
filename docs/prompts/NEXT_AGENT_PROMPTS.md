# Next agent prompts (2026-11-12)

## QODER — bugs + cellar workbench reveal (C2) + photo captions
```
Project G:\Games For Playstore\the-uncle (THE UNCLE, Godot 4.7.2, GL Compatibility; story data/story.md v3; roles docs/AGENT_ROLES.md).
Branch feature/phase-c-gameplay-quality. Do NOT commit. Do NOT touch scripts/world/set_dressing.gd, lighting_pass.gd, perf_tuner.gd,
cellar_world.gd geometry, or default_bus_layout.tres. Only one Godot process at a time. Warnings are errors: type every Variant.

1. BUG: InputMap action "move_forward" name mismatch (code vs project.godot / mobile controls). Find every action name used in
   scripts/ and make them all match project.godot. Report the list.
2. BUG: light_artist.gd::_on_light_freed throws on game shutdown. Guard it (is_instance_valid / is_queued_for_deletion / tree exiting).
3. PACKAGE C2 (docs/AGENT_PACKAGES.md): cellar workbench reveal. The box on the cellar table opens (lid tween, sound
   assets/audio/foley if present) and lays out Arham's belongings from assets/textures/props/cellar/ (photo_arham, id_card_boy,
   bus_pass, box_label) as flat textured quads ON the table top (raycast for the table height, no floating), each examinable
   with the existing note/photo viewer. Hook into story_quest_director._enable_cellar_belongings. Keep it short (under 15 s).
4. scripts/props/wall_photo.gd still says "aarav" and refers to old art (assets/story_art/*). Update captions to Arham /
   Chacha Nadeem per data/story.md, or remove the dead code if nothing spawns WallPhoto (story_details.gd is disabled).
5. Run: python tools/run_godot_check.py full res://debug_tools/c1_harness.tscn --timeout 600 --args full  → 0 failures.
Report: files changed, what you verified, anything left.
```

## ANTIGRAVITY / GEMINI — PACKAGE D1 (wall pictures) — still not delivered
Paste PACKAGE D1 from docs/AGENT_PACKAGES.md as-is. Add:
```
Output must exist as files in assets/textures/props/house/ (PNG, max 256 px, transparent around flat objects) plus README.md.
Most important first: family_dadi.png, family_chacha_young.png, ayat_ul_kursi.png, calendar_urdu.png. Check every Urdu word.
```

## GEMINI or QODER — PACKAGE D2 (Pakistani home models) — still not delivered
Paste PACKAGE D2 from docs/AGENT_PACKAGES.md as-is. Most important first: ceiling fan, monobloc plastic chair, water cooler,
gas heater, charpai, prayer mat, rehal. Files go to G:\Games For Playstore\TheUncle_Assets\Sourced_CC0\<name>\ + docs/MODEL_SOURCES.md.
