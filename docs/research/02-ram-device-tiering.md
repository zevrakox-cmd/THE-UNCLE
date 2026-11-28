# 02 - RAM budgeting and device tiering (Android, 4 GB floor)

Scope: keep "The Uncle" (Godot 4.7.2, `gl_compatibility` on mobile) under ~1.0-1.5 GB resident on a 4 GB phone, and
scale memory use with device RAM. Read-only audit; nothing in the game was changed.

## 1. Current state

**Tier detection** - `scripts/systems/graphics_settings.gd`
- `device_tier()` reads `RenderingServer.get_video_adapter_name()`, `OS.get_memory_info()["physical"]` and
  `OS.get_processor_count()`. GPU substring lists pick Low (Mali-G5x/G3x/T, PowerVR, Adreno 3xx-62x) and High
  (Adreno 66x+/7xx/8xx, Mali-G71x+, Immortalis, Xclipse). RAM is a tie-breaker only: `< 3.6 GB` -> Low, High needs `>= 5.5 GB`.
- The result only drives **GPU/quality knobs** (shadows, MSAA, aniso, render scale, PSX look, view/tree distance).
  `phone_preset()` maps tiers 0/1/2 to Medium/High/High. **No setting touches memory**: texture size, audio caching,
  resource cache retention and scene streaming are identical on a 3 GB and a 12 GB phone.
- `OS.get_memory_info()` also returns `available` and `stack`; `available` is not used, so there is no runtime check.

**Textures** - `project.godot` has `import_etc2_astc=true` and `import_s3tc_bptc=true` (good).
- 1,730 image imports under `assets/`: 1,053 use `compress/mode=2` (VRAM compressed), **677 use `compress/mode=0`
  (Lossless = uncompressed RGBA8 in VRAM, 4 B/px; an 2048^2 texture with mips is ~22 MB instead of ~5.6 MB as ETC2/ASTC 4x4).**
- Only 186 imports set `process/size_limit=512`; **1,544 have no size limit** (full 1K/2K/4K source in memory).
- Largest sources (all mode 2, mipmaps on, limit 512, so already fine): `assets/characters/Uncle_Nadeem_monster.png`,
  `Uncle_Nadeem.png`, `characters/aarav/Character_12_aarav.png`, `ground/grass/Grass001_1K-JPG_NormalGL.jpg`,
  `props/laundry/..._Fabric066_1K-JPG_NormalGL.jpg`, `ground/mud/Ground054_1K-JPG_NormalGL.jpg`.
- Embedded textures inside big models are the hidden risk: `assets/environment/abandoned/Abandoned_House.glb` (12.9 MB),
  `props/roadside/broken_truck.glb` (5.8 MB), three `props/boards/*.glb` at ~4.1 MB each (planks with probably 2K-4K maps),
  `environment/house/Models/House.fbx` (6.2 MB). Their embedded images follow the scene importer's settings, not the
  per-file `.import` above. `.godot/imported` is ~929 MB in total (all platforms' variants).

**Audio** - 2,068 `oggvorbisstr` imports (streamed from disk, low RAM - good), 87 mp3, 8 wav. Source total ~69 MB.
Big loops (`audio/ambience/captive/captive_insects_dead_loop.ogg`, `audio/storm/rain_ext_heavy.ogg`, ...) are 0.5 MB
Ogg each and stream. WAV is decoded fully in RAM; check that the 8 wavs are short UI/stinger sounds.
`scripts/audio/voice_language_cache.gd` loads voice packs with `CACHE_MODE_REPLACE`.

**Scene loading**
- Boot: `run/main_scene = scenes/ui/studio_splash.tscn` -> main menu -> intro (`scenes/.../intro_embedded.tscn`,
  `scripts/cinematics/intro_director.gd`) -> `get_tree().change_scene_to_file(HOUSE_SCENE_PATH)` (line ~2214, synchronous).
- `scripts/ui/loading_screen.gd` uses `ResourceLoader.load_threaded_request(..., "PackedScene", false)` for house.tscn
  (from `game_manager.gd:783/4545`, `ending_card.gd:876`) - good, but the old scene stays alive while the new one loads,
  so **peak = old scene + new scene**.
- `scripts/systems/lazy_node.gd` and `scripts/ambient/random_events.gd` threaded-preload scripts/resources with
  `CACHE_MODE_REUSE`; anything held in a `const`/`var` dictionary stays resident for the whole session.
- `scripts/systems/captive_chapter.gd` `preload`s `abandoned_house.gd`; `preload` of scenes/resources pins them for the
  life of the script.

## 2. Risks
1. **677 uncompressed textures** - the single biggest VRAM/RAM sink. On Mali/Adreno with unified memory VRAM *is* RAM.
2. **No size cap per tier** - a 4 GB phone loads the same 1K-2K maps as a flagship.
3. **Peak during transitions** (intro -> house, house -> reload after death/ending) roughly doubles the scene footprint;
   this is exactly when Android's low-memory killer (lmkd) kills a foreground app on 3-4 GB phones (~1.2-1.8 GB usable).
4. **No onTrimMemory / low-memory handling** - Godot forwards `NOTIFICATION_OS_MEMORY_WARNING` (Android onLowMemory);
   nothing listens. The game cannot shed caches when the OS asks, and is killed silently in background (lost progress
   unless save is done on `NOTIFICATION_APPLICATION_PAUSED`).
5. **Tier logic ignores RAM unless GPU is unknown**: a Mali-G57 phone with 3 GB and a 6 GB one get the same memory use.
6. Heavy GLB/FBX props (planks/barricades 4 MB each for single planks) suggest high-poly meshes + embedded 2K textures.

## 3. Prioritized fixes
| # | File / place | Change | Gain (est.) | Effort |
|---|---|---|---|---|
| 1 | the 677 `*.import` with `compress/mode=0` | Set `compress/mode=2` (VRAM Compressed) for every 3D/albedo/normal/ORM map; keep Lossless only for UI/pixel-art 2D. Normal maps: `compress/normal_map=1`. Script it (sed over `.import`, then reimport in editor). | 50-75% of texture memory (4 B/px -> 1 B/px ETC2/ASTC4x4) | S-M |
| 2 | all 3D `.import` (1,544 unlimited) | Add `process/size_limit=1024` (props 512, small clutter 256). Base build targets the 4 GB floor. | 4x per halving of size | S |
| 3 | `.glb/.fbx` import (Advanced Import > Materials/Images) | Extract embedded images to files so #1-#2 apply; decimate plank/barricade meshes; generate LODs (`meshes/generate_lods=true`). | tens of MB, + CPU | M |
| 4 | new `scripts/systems/memory_tier.gd` (or in `graphics_settings.gd`) | Separate **memory tier** from GPU tier, using `physical` RAM (table below). Expose `max_texture_px`, `audio_preload`, `cache_keep`, `prop_budget`. | correct scaling | S |
| 5 | Android export preset / runtime | Per-tier texture size: Godot cannot drop mips at runtime, so the base build uses the conservative import `size_limit`, plus an optional "HD textures" pack (`ProjectSettings.load_resource_pack`, PCK / Play Asset Delivery) loaded only on tier >= 6 GB. | flagship quality without 4 GB cost | L |
| 6 | `scripts/ui/loading_screen.gd`, `intro_director.gd:2214` | Free the old scene first: switch to an empty "loading" scene, `await` 2 frames (queue_free done), then threaded-load the target. Replace the direct `change_scene_to_file(HOUSE)` in the intro with `loading_screen.go`. | removes the 2x transition peak (100s of MB) | S |
| 7 | autoload (e.g. game_manager) | Handle `NOTIFICATION_OS_MEMORY_WARNING`: drop `random_events`/`lazy_node` cached refs, clear voice cache, stop idle ambience; and save on `NOTIFICATION_APPLICATION_PAUSED`/`FOCUS_OUT`. | survives lmkd; no lost progress | S |
| 8 | `random_events.gd:170`, `captive_chapter.gd`, other `preload`s of scenes | Keep threaded loads, but release dict refs after use; replace `preload` of heavy scenes with `load()` on demand. Chapter-specific content (abandoned house, captive) should not stay resident in house.tscn. | depends on content | M |
| 9 | the 8 `.wav` + 87 `.mp3` imports | WAV only for <2 s SFX; long mp3/wav -> Ogg streaming. On the 2-3 GB tier cap simultaneous voices (`AudioServer` polyphony per player). | small (MB) | S |
| 10 | debug HUD / log | Log `Performance.get_monitor(MEMORY_STATIC)`, `RENDER_TEXTURE_MEM_USED`, `RENDER_VIDEO_MEM_USED` at each scene load; verify on a real 4 GB phone with `adb shell dumpsys meminfo <pkg>` (PSS target < 1.2 GB). | measurement | S |

Notes on fix 5: in Godot 4.x a texture's imported size is fixed at import time, so per-tier texture size means either
(a) one conservative base set + optional HD pack, or (b) duplicate low/high `.import` variants chosen by path at runtime.
(a) is simpler and keeps the APK small.

## 4. Tier table (memory tier, from `OS.get_memory_info()["physical"]`)
Reported "physical" is lower than the box label (a "4 GB" phone reports ~3.6-3.8 GB), so thresholds are set below labels.

| Label | Reported | Process budget (PSS) | Max texture | Audio | Scene / cache policy | Graphics start |
|---|---|---|---|---|---|---|
| 2 GB | < 2.6 GB | ~600-700 MB | 256 (props 128) | all streamed, 16 voices, no long ambience layers | free old scene before load; no preloaded events; unload chapters | Low, 50-60% scale, no shadows |
| 3 GB | 2.6-3.4 GB | ~900 MB | 512 | streamed, 24 voices | as 2 GB, small event cache | Low |
| 4 GB (target floor) | 3.4-4.6 GB | 1.0-1.3 GB | 1024 (props 512) | streamed; short SFX preloaded | free-before-load; release event cache on memory warning | Medium |
| 6 GB | 4.6-6.8 GB | ~1.6-2 GB | 1024; HD pack optional | streamed + preloaded stingers | keep next chapter preloaded | High |
| 8+ GB | > 6.8 GB | ~2.5 GB | 2048 (HD pack) | as 6 GB | keep caches; background-preload house during intro | High / Ultra allowed |

Combine: `final_preset = min(gpu_tier_preset, memory_tier_preset)` so a strong GPU with 3 GB RAM still gets the low
memory policy (today `device_tier()` lets a high-end GPU on 5 GB reach Medium but never caps memory).

## 5. Android low-memory behavior (reference)
- lmkd kills by `oom_adj` + PSI pressure; foreground apps are killed last but are killed on 3-4 GB devices when PSS
  exceeds roughly 40-50% of RAM together with system/other apps. Backgrounded games go first.
- `onTrimMemory(TRIM_MEMORY_RUNNING_LOW/CRITICAL)` / `onLowMemory` reach Godot as `NOTIFICATION_OS_MEMORY_WARNING`
  (MainLoop/Node notification); react by freeing caches, not by allocating.
- GPU memory on mobile is shared system RAM; ETC2 (GLES3 baseline, used by `gl_compatibility`) and ASTC both give
  ~4-8x savings over RGBA8. Mipmaps add ~33% but are required for 3D quality and bandwidth.

Sources: Godot docs "Importing images" (compress modes, size_limit), "Optimizing for mobile / Performance",
`OS.get_memory_info`, `Performance` monitors, `ResourceLoader` threaded loading; Android developer docs
"Manage your app's memory" and "Low memory killer daemon (lmkd)".
