# P1-14 Textures and clips: dedupe and externalize (plan only)

Status: plan. Nothing was deleted, rewired or reimported. Scan tool: `tools/dedupe_textures.py` (read-only).
Re-run: `python tools/dedupe_textures.py` (text) or `--json`. Add `--fail-on-dupes` once the groups are gone.

## 1. Scan result (measured 2026-12-02, branch feature/phase-c-gameplay-quality)

| Kind | Files scanned | Duplicate groups | Extra copies | Wasted bytes |
|---|---|---|---|---|
| Images (png/jpg/webp/tga/...) under `assets/` | 1751 | 119 | 291 | 44.09 MiB |
| Animation clips (`.glb/.fbx/.res/.tres` under `animations/` or `raw_animations/`) | 54 | 2 | 2 | 0.12 MiB |

The 291 image copies match the figure in the master plan. The scan skips `*.import` files and any `.godot/`, `build/` or `__pycache__` folder.

### Duplicate animation clips

| Canonical | Copy | Bytes |
|---|---|---|
| `assets/animations/door_close.glb` | `assets/animations/door_close_01.glb` | 64.7 KB |
| `assets/animations/door_open.glb` | `assets/animations/door_open_01.glb` | 64.6 KB |

Neither copy is named in any `.tscn/.tres/.gd/.import/.cfg/.json` file, and neither has a `uid://` reference. Both are safe to delete once the owner confirms that nothing loads them by path at runtime (check `door_close_01` / `door_open_01` in `scripts/` with a dynamic `load()` string).

### Duplicate image groups (largest first, all 119 groups in the scratch report)

The canonical file is the first path in sort order. That default is not a real choice. Before any rewire, pick the canonical by use (the one a scene or script already loads), not by path.

| Group (copies) | Wasted | Canonical (first sorted) |
|---|---|---|
| 8x Metal063 `_Color.jpg` | 8.4 MiB | `assets/props/boards/boarded_door_barricade_Metal063_1K-JPG_Color.jpg` |
| 6x Planks037A `_Color.jpg` | 6.3 MiB | `assets/props/boards/boarded_door_barricade_Planks037A_1K-JPG_Color.jpg` |
| 6x Planks037A `_NormalGL.jpg` | 4.7 MiB | `assets/props/boards/boarded_door_barricade_Planks037A_1K-JPG_NormalGL.jpg` |
| 8x Metal063 `_NormalGL.jpg` | 2.3 MiB | `assets/props/boards/boarded_door_barricade_Metal063_1K-JPG_NormalGL.jpg` |
| 8x guest anim `_Character_01.png` | 2.0 MiB | `assets/animations/guest_attack_Character_01.png` |
| 5x Metal049A `_Color.jpg` | 1.7 MiB | `assets/props/fridge_oven/fridge_two_door_Metal049A_1K-JPG_Color.jpg` |
| 5x Metal049A `_NormalGL.jpg` | 1.3 MiB | `assets/props/fridge_oven/fridge_two_door_Metal049A_1K-JPG_NormalGL.jpg` |
| 2x Leather030 Color / NormalGL, Paper003 NormalGL (diary) | 3.2 MiB | `assets/props/diary/leather_diary_open_*` |
| 2x CorrugatedSteel007A (roadside) | 1.5 MiB | `assets/props/roadside/broken_truck_*` |
| 2x phone PSX screen / mobile black | 1.8 MiB | `assets/items/phone/PSX_MOBILE_000_*` |
| 10x interior `*_albedo / *_roughness` (wall variants: Brick, Plaster, Marble, Tiles, Wallpaper) | about 1.4 MiB | `assets/interior/geometry/arch*_*.png` |
| 3x food roti / salan (`plate_dinner_set_*`, `roti_stack_*`, `bowl_salan_*`) | about 0.8 MiB | `assets/food/plate_dinner_set_roti_*`, `bowl_salan_salan_*` |
| 2x `environment/house/Textures` vs `gas_station/textures` (Background, Marble, AsphaltDamaged, Metal) | about 0.6 MiB | `assets/environment/gas_station/textures/*` |
| 2x diary / padlock brass pot diff, arm, nor_gl (1K) | about 2.5 MiB | `assets/props/diary/diary_closed_*`, `assets/props/padlocks_keys/key_brass_*` |
| 2x `arms_01.png` vs `arms_rig_arms_01.png`, `arm_albedo_pale` | 0.8 MiB | `assets/player/arms/arms_01.png`, `assets/player/wrad_arms/arm_albedo_pale.png` |

Full list with every copy: run the tool with `--json`.

## 2. Reference audit

Method: for each copy, search every `.tscn/.tres/.gd/.import/.cfg/.json/.gdshader/.cs/.md` under `scenes/ scripts/ assets/ data/ debug_tools/ tools/ addons/ docs/ locales/` and `project.godot` for the file basename. Then search the same files for the copy's `uid://` (from its `.import`).

- 262 of 293 copies have **no** text reference and **no** uid reference. They are orphans. (`.glb` embedded textures are stored inside the GLB, so they never point at an external file.)
- 31 copies are referenced by name. Almost all of these are in `scripts/systems/house_preload_list.gd` (27 of the 31 hits). The rest: `scripts/world/cellar_world.gd`, `scripts/systems/story_quest_director.gd`, `scripts/cinematics/jungle_road.gd`, `scripts/systems/escape_house.gd`, `scripts/systems/house_model_setup.gd`, `scripts/systems/captive_chapter.gd`, `scripts/props/dinner_serving.gd`. Several docs in `docs/` also mention copies; docs are not rewired.
- Two copies of `door_close_01` / `door_open_01` also appear in a scene load list; check with `grep -rn "door_close_01" scripts scenes` before deleting.
- Warning: the name-based search can miss a dynamic `load("res://" + path)` built at runtime. Check `house_preload_list.gd` and every `load(` that builds a path from a string.

Grep-level note: the scan counts `android/build/...` intermediates as references if you search the whole repo. Exclude `android/` and `.godot/`.

## 3. Rewire plan (to be executed by the owner of the files, not W10)

For each referenced copy `C` with canonical `K`:
1. Replace `res://C` with `res://K` in `scripts/systems/house_preload_list.gd` and the other listed `.gd` files. Owner: whoever owns those files (`house_preload_list.gd` is not in the W1-W10 ownership table; assign it).
2. Keep the canonical's `.import` settings. Check that the copy and canonical share the same `compress/mode`, `mipmaps`, and `normal_map` settings. Groups that differ in import settings must not be merged (for example a `NormalGL` used as a `normal_map` and the same bytes used as albedo).
3. Delete the copy and its `.import` file in one commit per group.
4. Remove the `texture` and `material` `res://` paths from any `.tres` materials that pointed at the copy (none found in the scan; re-check after step 1).

For orphan copies (262 files): delete the file and its `.import` without any rewire. Verify with `rg -l "<uid>"` first.

Ordering rule: delete orphans first (zero risk), then rewire the 31 referenced copies in one PR, then the animation clip copies.

## 4. GLBs with embedded textures

Found by parsing each GLB's JSON chunk (`images`, `bufferView` vs `uri`). Every one of 248 GLBs under `assets/` embeds its images; none uses external URIs.

Largest:

| File | Size | Embedded images | Notes |
|---|---|---|---|
| `assets/environment/abandoned/Abandoned_House.glb` | 12.32 MiB | 74 | 568 meshes, 77 materials, no animations. Its `.import` has `materials/extract=0`, `gltf/embedded_image_handling=1`, `animation/import=true` (static prop, so animation import should be off). The same folder already holds about 150 loose extracted `Abandoned_House_*.jpg/.png` files. |
| `assets/props/roadside/broken_truck.glb` | 5.53 MiB | 9 | |
| `assets/props/rail/stair_rail_section.glb` | 3.37 MiB | 3 | |
| `assets/props/laundry/washroom_clothes_pile.glb` | 3.16 MiB | 3 | |
| `assets/props/boards/boarded_door_barricade.glb` | 3.98 MiB | 6 | Its six textures are the 1K PBR set already duplicated across `props/boards/` and `props/roadside/`. |
| `assets/props/boards/boarded_window_barricade.glb` | 3.98 MiB | 6 | Same set as the door barricade. |
| `assets/props/boards/plank_single.glb` | 3.96 MiB | 6 | Same set. |
| `assets/props/roadside/roadside_shack.glb` | 3.86 MiB | 6 | |
| `assets/props/diary/leather_diary_open.glb` | 3.51 MiB | 6 | |
| `assets/props/padlocks_keys/padlock.glb` | 1.72 MiB | 5 | |

Full list: the output of the GLB pass is in the scratch folder, or run the one-liner below.

### How to extract (plan, not done)

Use the GLB binary chunk. Parse the JSON chunk, read each `images[i].bufferView`, slice that range out of the BIN chunk, and write it as `<glb_stem>_<index>.<png|jpg>` into `assets/textures/extracted/<group>/`. Then change the GLB material references to `uri` form, or, simpler, keep the GLB as is and set `materials/extract=1` plus `materials/extract_path` in its `.import`, then reimport in the editor. Hashing the extracted images with `tools/dedupe_textures.py` will then show which ones are repeats of the 1K sets, so the copies can be deduped.

Owner steps: the reimport must run in the editor (not headless, not by W10). Record the new `.import` files in the commit.

## 5. Import-setting side (P1-14 part, `animation/import=true` on static props)

- 286 `.import` files under `assets/` have `animation/import=true`. 42 of them are `.glb.import` files under `assets/props/`. Static props do not need animation import. Setting it to false on static props is a `.import` change only; it needs an owner reimport.
- W10 does not change these in this plan item. The P0-06 texture compress changes are a separate item.

## 6. Risk

- **Low** for the 262 orphan copies (no references, nothing loads them).
- **Medium** for the 31 referenced copies: `house_preload_list.gd` loads them by string. A wrong canonical changes an import setting (normal map vs albedo). Rewire one group per commit and check that the preload list still resolves.
- **Medium** for the animation clip copies: runtime `load()` by a built string could still use `door_close_01`.
- **Unknown (verify)**: whether unreferenced source images in `assets/` are shipped in the AAB. The export `exclude_filter` does not exclude `assets/props/boards/*` (only `textures/` subfolders), and Godot's export mode decides whether unreferenced resources are packed. The AAB saving from removing 262 orphans may therefore be much less than 44 MiB. Measure with an export of the release preset before claiming the 30 MB target. Do not run the export from W10.
- The GLB extraction changes the runtime look only if the material mapping changes. Check the boarded barricades and the Abandoned House in the editor once (owner step).
- Do not stage `.godot/` or `android/build/`.

## 7. Acceptance check for P1-14

- `python tools/dedupe_textures.py --fail-on-dupes` exits 0 (0 duplicate groups). Today it exits 1 (119 image groups, 2 clip groups).
- The AAB shrinks by 30 MB or more (owner measures on a release export).

## 8. Not done in this item

Nothing deleted. No `.import` changed. No scene, script or material rewired. GLBs not extracted. Only `tools/dedupe_textures.py` and this document were added.
