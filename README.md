# THE UNCLE

PSX-style first-person psychological horror (Chilla's Art style). English + Urdu. Android first, Windows review builds.
Developer: **ABDUL MUEED LASHARY** — Lashary Studio.
Engine: **Godot 4.7.2** (exact), GL Compatibility renderer.

Story: `data/story.md` (v3, "Family stays"). Read it before changing any scene, line or ending.

---

## Where things are

```
the-uncle/
├── project.godot            main scene = scenes/ui/studio_splash.tscn
├── scenes/
│   ├── ui/                  studio splash -> first run -> main menu (3D house diorama)
│   ├── cinematics/          intro drive (forest road, radio, player steers the wagon)
│   ├── environment/house.tscn   THE game level: house, colony, garden, cellar, everything
│   ├── player/  enemy/  vehicles/
├── scripts/
│   ├── systems/             game flow. story_quest_director.gd owns the whole story (stages, lines, objectives,
│   │                        endings); story_checkpoint.gd saves/restores it; captive_chapter.gd = the other house
│   ├── world/               cellar_world.gd (stairwell, padlocked door, brick room)
│   ├── characters/          Uncle / officer rigs, face (jaw) rig, acting
│   ├── player/  enemy/  ai/ player controller, the Guest (Uncle stalker) and its AI
│   ├── interactables/       things you press E on
│   ├── cinematics/  fx/  visual/  ambient/  ui/  ...
├── assets/                  imported art/audio (sources: G:\Games For Playstore\TheUncle_Assets)
│   ├── audio/voice/         recorded lines;  audio/voice_or/  generated English takes (Piper)
│   └── shaders/             incl. ground_hole.gdshader (the cellar opening in the yard)
├── data/                    story.md, i18n_ur.json (Urdu: by line name and by English text)
├── locales/                 UI translations
├── docs/                    ASSET_LICENSES.md (keep up to date!), NEXT_CHAT_HANDOFF.md, reference/ (Chilla's Art notes)
├── tools/                   voice pipeline (piper_tts.py, urdu_tts.py, eleven_tts.py), run_godot_check.py,
│   └── build/               package_review.py, command-line build scripts (build.bat, build_android.bat, ...)
├── debug_tools/c1_harness   screenshot harness only:  -- cellarshots, -- carshots
├── android/                 Android export template (keep)
└── marketing/               store screenshots, press material
```

Git-ignored and safe to delete at any time: `.godot/` (import cache, rebuilt on open), `evidence/` (screenshots),
`build/` (exports), `android/build/build`.

## Rules

- Story flow lives in ONE place: `scripts/systems/story_quest_director.gd`. If you add a stage, mirror it in
  `story_checkpoint.gd`.
- No placeholder 3D props. Use the supplied packs in `TheUncle_Assets`; internet assets only when missing, and record
  the licence in `docs/ASSET_LICENSES.md`.
- New lines: give them a new line name (stem) so old recordings never play under new text, add the Urdu to
  `data/i18n_ur.json`, then run `python tools/piper_tts.py --piper <piper.exe> --voices <voices dir>`.
- Keep `default_bus_layout.tres` as it is. No credentials in files (ElevenLabs key only via environment variable).
- Static batching hides the original meshes it merges: if you animate a house mesh, its name must contain one of the
  words in `static_geometry_batcher.gd` (door, tv, screen, ...).

## Screenshots (visual check, not a test)

```
python tools/run_godot_check.py shots res://debug_tools/c1_harness.tscn --args cellarshots
```
PNG files land in `evidence/shots/`.
