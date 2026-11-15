# Antigravity task: **Gemini Argon** (graphics). THE UNCLE storm visuals, light polish, edges, collision

This **replaces/extends** `docs/prompts/ANTIGRAVITY_GRAPHICS_PERF.md`. The hard rules there still apply:
- one Godot process at a time;
- no commits;
- don't touch `default_bus_layout.tres`;
- CC0/MIT assets only (CC-BY with credit), logged in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`.

Reply in English. Read `docs/AAA_PLAN.md` first (goal, reference game: Resident Evil 7, workflow).

## Context: the game now plays in a monsoon storm, start to finish

Claude added these:
- **`scripts/world/storm.gd`**: rain beds by area, lightning key light (shadowed), sky flash, thunder, puddle decals and wet
  materials.
- **`scripts/fx/rain_fx.gd`**: CPU streaks that stop on roofs, plus ripple rings.
- **`night_sky_real.gdshader`**: a `lightning` uniform.

The storm is created next to the Atmosphere in `house_model_setup.gd`. `Storm.intensity` (0..1) and `Storm.in_car` are
static flags. **Don't rewrite these files from scratch. Improve them.** Keep the public API (`Storm.strike(tree, close)`,
`refresh_mix()`).

## Tasks (do them in order; take screenshots before and after each one with `looks2` on all tiers + `--method gl_compatibility`)

1. **Rain look**
   - Streaks lit by lamps and lightning, not a flat grey.
   - Splashes on hard ground; ripples on puddles.
   - A light mist near lamps (a rain-halo sprite on each exterior light that has the `exterior_light` meta).
   - Download a CC0 rain-drop / splash sprite sheet if it helps (Kenney or OpenGameArt) and log it.
2. **Wet world**
   - Wet roads and ground get better reflections (SSR on High+, the reflection probes from `street_lights.gd`).
   - Running water along road edges and gutters in Briar Lane and at the captive house: thin strips with a scrolling
     normal-map water shader, placed by raycast along the kerbs.
   - Drip lines under roof edges; water sheeting on the house windows (a screen-space "rain on glass" overlay when you
     stand at a window).
3. **The drive**
   - Rain on the windshield (a drops shader with wiper sweeps) and the headlight beams visible in the rain.
   - Spray from the wheels. Wet road reflections of the station lights.
4. **Lightning**
   - A visible bolt in the sky on close strikes: a branching emissive mesh, 0.2 s, at the flash direction from
     `storm.gd _strike`.
   - Light polish so a flash through a window throws the window frame's shadow across the room (shadow bias, distance).
5. **Clouds**: storm clouds read as a low, heavy deck lit from inside by the flashes. The moon is mostly hidden but
   sometimes breaks through.
6. **Colony edge**: hide the empty world behind Briar Lane with layered tree lines, roofs and fog cards.
7. **Station "scary" pass**:
   - fog in the forest behind it;
   - the dying tube;
   - a figure in the tree line, seen once in a lightning flash and gone in the next one.
8. **Collision audit** (every area: road, station, Briar Lane house and garden, cellar, captive house and grounds):
   - walk the walls with the harness;
   - add box colliders where the player snags or slips through;
   - remove invisible blockers;
   - every stair must climb smoothly (the step logic is in `player_controller.gd _apply_step_up`).
   - Write the findings to `docs/COLLISION_AUDIT.md`.
9. **Performance**:
   - rain is CPU (700 to 2300 drops by tier); measure on Low, Medium and Compatibility;
   - move it to GPU particles with a heightmap collision if it costs more than 1.5 ms;
   - decals: Forward+/Mobile only (Compatibility has none, which is expected).

## Done when

- `looks2` shots on every tier show the storm clearly, with no fake parts.
- `full` ends `[C1-RESULT] failures=0 actual_ending=true`.
- Phone Medium (Compatibility) holds 30+ fps.
- A short report is in `docs/GRAPHICS_PERF_REPORT.md`.
