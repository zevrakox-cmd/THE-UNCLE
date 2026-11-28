# 06 - Lighting, shadows, fog, materials, post (mobile AAA-horror look)

Scope: read-only audit (27 Nov 2026), Godot 4.7.2. Phones run `gl_compatibility` (project.godot
`renderer/rendering_method.mobile`), PC runs Forward+ on d3d12. The Compatibility renderer has **no** volumetric fog,
SDFGI, VoxelGI, SSAO, SSIL or SSR. It does have depth fog, glow, tonemap, adjustments, LightmapGI (bake + use),
ReflectionProbes, and light projectors (cookies) on Omni/Spot lights. Before relying on Decals in Compatibility, check that
they render on device: support has arrived late and in pieces, so treat them as unproven there.

## 1. Current state

| Area | What exists | File |
|---|---|---|
| Baked GI | **None.** No `LightmapGI`, no `ReflectionProbe` in any scene. All lighting is real-time. | `scenes/environment/house.tscn` |
| Lamps | 10 `OmniLight3D` in house.tscn, 8 of them `shadow_enabled = true` (range 6-6.5 m). One moon `DirectionalLight3D` with shadows (PCF blur 2.0, ortho, 65 m). Code comment says ~40 lamps/fills in view once props load. | `house.tscn` lines 110-320 |
| Light budget | `LightBudget` sets cull mask 0 on all but the 4/5/6/6 best lamps (Low/Med/High/Ultra), 4 Hz, keeps torch, car lights and lights within 3 m. Limit: 64 renderable lights, 8 per object. | `scripts/systems/light_budget.gd`, `project.godot` |
| Quality | Presets Low/Med/High/Ultra/Custom: shadows Off/Low/High, MSAA, render scale 50-100 %, PSX low-res on Low only. Phone tier 0 starts on Medium. | `scripts/systems/graphics_settings.gd` |
| Fog | WorldEnvironment depth fog: density 0.016, colour (0.015,0.022,0.045), sky affect 0.15. Ambient colour 0.3 energy, Filmic tonemap (mode 2), exposure 0.95. Plus a `ground_mist` shader card and `dust_motes.gd`. | `house.tscn` lines 38-50, `assets/shaders/ground_mist.gdshader` |
| Storm | Lightning = a runtime `DirectionalLight3D` "LightningKey" tweened 0 to N. Shadowed only on Forward+ tier >= 2, so on phones the flash lights **through roofs**. Rain curtain/drop/glass/pond shaders. | `scripts/world/storm.gd`, `assets/shaders/rain_*.gdshader` |
| Torch | `SpotLight3D` 22 deg cone, `spot_angle_attenuation 0.85`, specular 0.35, energy x1.7 on Compatibility, near-wall damping (`_torch_near_k`), separate soft "FlashlightSpill". No projector texture. | `scripts/player/player_controller.gd:846` |
| Materials | PSX shaders (opaque/cutout, 1/2-sided, post), foliage wind, wet ground, gutter water, night sky. No blood or grime decal system was found. | `assets/shaders/`, `assets/shaders/psx/` |
| Shader warm-up | Spawns spot lights to pre-compile light variants. | `scripts/fx/shader_warmup.gd` |

## 2. Risks

1. **Per-light cost on Compatibility.** Each lit omni adds another pass of per-object lighting work. Eight shadowed omnis
   means cube shadow maps (6 renders each) whenever the budget keeps them on. This is the largest GPU item on Mali-G52.
2. **Budget popping.** Lamps losing their cull mask at 4 Hz makes rooms visibly go dark or bright as the camera turns.
   With no baked fill light, a culled lamp leaves pure black.
3. **Lightning leaks** indoors on phones because its shadow is off there. That breaks the storm's believability inside.
4. **No indirect light.** Flat ambient (0.04,0.05,0.1) everywhere, so corners never get darker than mid-room. The AO and bounce
   that make Granny-likes read as "real" are missing.
5. **Depth fog only.** Without a light-shaft medium, the torch beam reads as a disc on the wall rather than a beam in the air.
6. **Shader variant hitches.** Each new combination of light count, shadow and projector can compile on first use. The
   warm-up must cover any cookie or lightmap variant added later.
7. **Lightmap memory.** A 4K house atlas in RGBA16F is about 128 MB. Phones need a small texel size and a compressed bake.

## 3. Heavy AAA effect -> mobile substitute

| AAA effect | Mobile alternative that keeps the look |
|---|---|
| Volumetric fog / god rays | Depth fog (keep) + additive **fog cards**: unshaded quads, depth-fade soft edge, scrolling noise. Put them in window shafts, the cellar and the torch cone (a cone mesh parented to the torch, alpha 0.04-0.08). Height fog through `ground_mist`. |
| Real-time GI (SDFGI/VoxelGI) | **LightmapGI** bake of static lamps (indirect + AO, "static" bake mode), `LightmapProbe` grid for characters and props. Keep only the torch, lightning and one or two flicker lamps dynamic. |
| SSAO | AO baked in the lightmap. For movable props, **vertex-colour AO** baked in Blender, multiplied in the PSX shader. Contact-shadow blob decal or quad under the Uncle and furniture. |
| SSR / reflections | One low-res `ReflectionProbe` per wet area (update mode Once), or a matcap or fake cubemap uniform in the wet/glass shaders. |
| Soft shadows (PCSS) | Few casters: torch-only shadow on phones (Medium+), lamps unshadowed but baked. The softness comes from the lightmap shadow, not filtering. Moon: one cascade only, or shadow off with the moonlight baked. |
| Wet surfaces | Roughness drop + darkened albedo by a world-space mask (`rain_pond`, `forest_ground` already do this). Add torch specular glint via the existing 0.35 specular. No SSR is needed. |
| Blood / grime / chilla markings | Decals on Forward+. On phones, alpha-blended **decal quads** (polygon offset, unshaded or lit via vertex), or a second UV channel detail texture. Animate fresh blood with an `alpha_scissor` threshold. |
| Light shafts from lamps | Light **cookies** (projector textures) on the torch (dirty lens, filament ring), and window-frame cookies on the lightning key. They are cheap and sell the scene's "AAA" quality. |
| Film post (grain, CA, vignette) | One fullscreen `psx_post` pass with grain + vignette + subtle CA. Glow only on High+. Avoid stacking extra passes. |

## 4. Prioritized changes

| # | File | Change | Gain | Effort |
|---|---|---|---|---|
| 1 | `scenes/environment/house.tscn` | Add `LightmapGI` (quality Medium, texel ~0.25/m on Low/Med, bounce 2, denoiser on, `directional` off). Mark the house mesh GI mode Static, and set static lamps' `light_bake_mode = Static` so they cost **zero** at runtime. Add a probe grid. | Biggest win: real bounce and AO at near-zero GPU; removes most of the 40 live lamps | L |
| 2 | `scripts/systems/light_budget.gd` | Once #1 lands, budget only the dynamic lights (torch, flicker, burnout). Fade energy over 0.3 s instead of a hard mask switch. | Removes popping | S |
| 3 | `house.tscn` omnis | Phones: `shadow_enabled = false` on every lamp, and put shadows into the bake. The torch is the single shadow caster (Medium+). | Removes up to 8 cube shadow maps | S |
| 4 | `scripts/world/storm.gd` | Phones: drop the indoor directional flash. Spawn short-lived unshadowed `OmniLight3D`/`SpotLight3D` just outside each visible window, with a window-frame projector, or emission-flash window-glass materials + a raised ambient. | Fixes roof leak, adds window shadows "for free" | M |
| 5 | `player_controller.gd:_setup_flashlight` | Add `light_projector` (grey cookie: hot core, ring, smudges) and a faint additive cone mesh (fog card). Include both in `shader_warmup.gd`. | Signature AAA torch look, beam in the air | S |
| 6 | new `assets/shaders/fog_card.gdshader` | Unshaded additive quad: depth-fade, noise scroll, distance fade, colour from fog. Place in windows, the stairwell and the cellar. | Volumetric feel at ~1 overdraw | M |
| 7 | `assets/shaders/psx/psx_opaque*.gdshader` | Multiply `COLOR.r` (vertex AO) into albedo. Add optional `detail_albedo` (grime, chilla soot) on UV2. | Contact darkness on props | M |
| 8 | new `scenes/fx/decal_quad.tscn` | Blood/markings as quads on phones, real `Decal` on Forward+ (switch in `graphics_settings.gd`). | Story set-dressing at no cost | M |
| 9 | `house.tscn` WorldEnvironment | Lower `ambient_light_energy` to ~0.1 once the bake supplies the fill. Add `fog_height` (low, dense) for the cellar and grounds. Glow only on High+. | Deeper blacks, real horror contrast | S |
| 10 | wet/glass shaders | Bind one `ReflectionProbe` (Once, 128 px) per wet room. On Low, use a matcap fallback. | Believable wet floors | S |

Order of work: 3 -> 5 -> 2 (quick) then 1 (main) -> 4 -> 6 -> 7/8 -> 9/10.

## 5. Per-tier presets (targets after the changes)

| Setting | Low (tier 0, PSX) | Medium (budget phone) | High (mid phone) | Ultra / PC Forward+ |
|---|---|---|---|---|
| Renderer | Compatibility | Compatibility | Compatibility | Forward+ |
| Render scale | 50-70 % + PSX | 80 % | 90-100 % | 100 % |
| Lightmap | baked, 1K atlas, compressed | 2K, compressed | 2K | 4K + probes |
| Dynamic lights (budget) | torch + 2 | torch + 3 | torch + 4 | torch + 6 |
| Shadows | none (baked only) | torch 1024, hard | torch 2048 + moon 1 cascade | all, soft PCF, lightning shadowed |
| Fog | depth fog | depth + 3 fog cards | depth + height + cards | volumetric fog (density 0.03) + cards |
| AO | lightmap AO | + vertex AO | + vertex AO | + SSAO 0.5 |
| Reflections | matcap | 1 probe 64 px | probes 128 px | probes + SSR (wet floor) |
| Torch cookie / cone card | cookie only | cookie + cone | cookie + cone | cookie + cone + volumetric |
| Decals | quads, max 8 | quads, max 16 | quads, max 24 | real Decal nodes |
| Post | vignette + grain | + CA | + glow (low) | + glow, SSIL, bloom |
| MSAA | off | off | 2x | 4x / TAA |

Note: any Godot 4.7-specific claims here (Compatibility decal support, the lightmap compression format) must be verified
against the 4.7 docs/changelog on a device before shipping. This audit did not run the game or the editor.
