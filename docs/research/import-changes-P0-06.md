# P0-06 import changes (W10)

Scan: every `*.import` outside `.godot/` with `compress/mode=0` (Lossless). Before: 806. Changed: 13. Left Lossless: 793.

## Rule
- Keep Lossless: UI, fonts, icons, 2D overlays, touch icons, logos, menu art, store/marketing art, docs reference frames,
  addons and Android build assets. Also anything shown through a UI node or SubViewport (phone wallpaper, polaroid_bilal
  atlas, tv_anchor_atlas) and pixel-art blood decals (nearest filtering; footprint_left/right, handprint).
- Switch to VRAM compressed (`compress/mode=2`, `mipmaps/generate=true`, `vram_texture=true`): textures applied to 3D
  surfaces. `size_limit` 1024 for world textures, 512 for props. `normal_map=1` for normal maps (none were Lossless).
- Note: the 3D world/character textures were already mode 2 before this pass; the 677 figure in the plan predates that.
  Embedded GLB images (`Abandoned_House.glb`, `props/boards/*.glb`) are not `.import` texture files and are not covered here.

## Changed (all 3D prop albedo, `assets/story_art/`)
| File | Size | size_limit |
|---|---|---|
| basmati_rice_tile.png, mutton_salan_tile.png | 256x256 | 512 |
| missing_bilal/imran/sana.png | 512x640 | 512 |
| polaroid_imran/room/sana.png | 512x512 | 512 |
| creepy_child_drawing.png | 512x512 | 512 |
| family_portrait.png, uncle_ravi_portrait.png | 512x640 | 512 |
| vhs_sleeve_1998.png | 512x720 | 512 |
| newspaper_daily_awaz.png | 768x1024 | 1024 (exception: printed text must stay readable) |

## Left Lossless (by folder)
ui/psx_ui (632), ui/touch_icons (29), docs/reference (90), marketing/screenshots (9), icons (6), story_art UI/screen (3),
store_assets (3), fx/blood decals (3), ui logo/menu/root (4), addons (7), android build (1), root icon (1).

## Owner step
Reimport once: open the editor, or run `godot --headless --path . --import`. Estimated 1-3 minutes for these 13 files
(the editor rescans everything on first open; allow up to ~10 minutes if the import cache is cold).
