# THE UNCLE: master prompt for the working Claude chat (from the planning chat, 15 Nov 2026)

Read this whole file, then `docs/HANDOFF_NEXT_CHAT.md` (rules, commands, file map) and `docs/TODO_USER_REQUESTS.md`.
You are the only engineer now. Antigravity and Codex are finished.

This file collects **every request the developer made** in the long planning chat and says **what is still open**.
Work through the roadmap in section 3 from top to bottom. Don't stop between phases; the developer wants everything done.

## 0. How to work (the developer's rules)

- **Decide yourself.** Don't ask about design; ask only about things only the developer knows (marked ASK).
- **Use Haiku 5.5 subagents** for small mechanical jobs: searches, audits, batch renames, downloads, list-making. Keep
  engine, design and the final checks yourself. Plan like an architect: plan, delegate the small parts, verify.
- **Usage is tight.**
  - Don't re-read big files you already know; grep and read line ranges.
  - **Don't run broad tests again and again.** Use the cheapest check that proves the change: `--check-only` on the
    script, or one targeted harness mode with a screenshot. Run `full` (about 25 min) **once per phase, at the end of
    the phase**, in the background. Never run two Godot processes at once.
- **Quality bar.** "Realistic, logical, nothing fake, no low quality, no bugs, AAA feel" (reference: Resident Evil 7,
  see `docs/AAA_PLAN.md`):
  - nothing floats, slides or clips;
  - every action has **its own sound**;
  - real downloaded or supplied models, never primitives pretending to be props.
- **Use Godot's built-in features where they exist:** GPUParticles3D plus collision heightfields, Decals,
  ReflectionProbe, LightmapGI, VisibilityNotifier/visibility ranges, the mesh LOD system, and AudioStreamRandomizer
  for variations.
- **Commit** at the end of each phase, only because the developer asked for it ("commit everything"). Never push. The
  commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Keep `docs/TODO_USER_REQUESTS.md` up to date: `[x]` means seen working in a screenshot or run, `[~]` means coded but
  not seen, `[ ]` means open.

## 1. The developer's latest report (fix these FIRST)

1. **Rain falls inside the house and inside the car.** You have started on this: GPU rain with
   `GPUParticlesCollisionHeightField3D` on Forward+, and CPU columns plus a cabin exclusion on Compatibility. Finish it:
   - The heightfield must follow the camera, and update when it moves and while the car moves. If cost allows, use
     `update_mode = UPDATE_MODE_ALWAYS` near the car; otherwise use `WHEN_MOVED`.
   - On phones, rain the CPU columns down onto every visible roof. Give roofs that only exist as visuals a cheap
     collision: a box per roof mesh, generated from its AABB at load.
   - **Inside the house and the car: zero drops.** Inside, you only hear and see rain on the windows.
2. **Water must run off the car:**
   - a rain-on-glass shader on the windshield and windows (drops that run down and streak sideways with speed);
   - wipers that clear it;
   - drops dying on the roof and bonnet with tiny splashes.

   You have started `assets/shaders/rain_glass.gdshader`. Wire it into `scripts/vehicles/wagon_model.gd` and the
   intro car, and make it dynamic with speed.
3. **The draw distance is too low: trees pop in.** Fix it with:
   - visibility ranges with fade (`visibility_range_end` plus `visibility_range_fade_mode = SELF`) instead of hard cuts;
   - a larger far distance on PC High/Ultra;
   - the mesh LOD (`mesh_lod_threshold`) tuned per tier;
   - fog hiding the far edge, so nothing appears without fog in front of it.

   Check `perf_tuner.gd`, `atmosphere.gd`, `graphics_settings.gd`, `jungle_road.gd` and `static_geometry_batcher.gd`
   for culling distances. Trees along the drive must never visibly spawn.
4. **Audio stutters, sounds play twice, breathing doubles.** Several agents layered audio systems. Give every loop and
   breath ONE owner (see HANDOFF Priority 1):
   - turn the legacy `weather.gd` rain, lightning and wetness off whenever `storm_active` is set;
   - give the 16 new music loops, the storm beds and the `audio_manager` hooks one mixer path;
   - preload large `.ogg` files instead of loading them mid-play;
   - write `docs/SFX_UNIQUE_MAP.md`.

5. **The road is too dark and the sky too bright, and there is no low fog in front or behind, so the bright sky shows
   everywhere.** Fix the balance of the scene, not only individual values:
   - **Sky:** a storm night sky is dark. In `night_sky_real.gdshader` / `atmosphere.gd`, lower the sky brightness and
     the horizon glow while the storm is on. The sky must never be brighter than the lit road.
   - **Road:** the headlights must light the road properly (SpotLight range and energy, a wet glossy asphalt highlight,
     road-edge markings and kerb stones catching the light). Add a faint moon/sky fill on the ground so the road reads
     as a dark grey that is still readable, not black.
   - **Fog:**
     - dense low ground fog along the road ahead and behind, with height fog near the ground and volumetric fog on PC;
     - fog cards in the tree lines on Compatibility;
     - the fog colour matched to the sky, so the horizon blends instead of showing a bright band.
   - **Clouds:** they were slowed too much (`wind = vec2(0.0011, 0.0004)` in `night_sky_real.gdshader`). Make them
     visibly drift: about 2.5–3× faster, and faster still in the storm. Make them denser and heavier:
     - in the storm, cover above 0.9 with thick dark undersides;
     - two layers moving at different speeds (a low scud layer faster than the deck);
     - lit from inside by the lightning.
6. **The environment still needs a lot of work** (the developer's words). Analyse it yourself with screenshots from
   the drive, the station, the colony and the captive house. At minimum, cover:
   - **Roadside dressing:** Pakistani-roadside props from CC0 packs — km stones, a bent signboard, electric poles with
     sagging wires, a broken-down truck, a closed roadside dhaba shack, litter, a ditch with rainwater.
   - **Ground:** ground cover and grass at the road edges, mud and puddles on the shoulders, tree variety (not one tree
     repeated), undergrowth, and dark tree-line silhouettes against the sky.
   - **The horizon:** far lightning flickering behind hills, and a distant town glow under the clouds.
   - **Colony and captive house:** wet walls (darker at the base), dripping eaves, gutters overflowing, and puddles in
     the yards.
   - **Everything stays fixed** to the ground (raycast placement). No floating, no pop-in, and fades through fog.

   Add every finding to `docs/TODO_USER_REQUESTS.md` and fix it in Phase A (sky, fog, clouds, road light) and Phase C
   (dressing).

## 2. Everything the developer asked for in the planning chat, with its status

Legend: OPEN = not done · CHECK = coded tonight, not yet seen working · OK = verified earlier.

**Opening, drive and station**
- Car speed is realistic (about 50 km/h cruising, up to about 70 with W/Up, S/Down slows); there is a longer forest
  road; Bilal's motorbike lies on the road with its headlight on; the dash clock shows only when Noor glances at it;
  there is no camera jump when he gets out. **CHECK**
- Station:
  - lights are visible from the car — **OK**;
  - fluorescent tubes with one dying, forest right behind the shop, a solid wide floor, no endless fall — **CHECK**;
  - a **scary pass:** fog in the trees, sound, a figure in the tree line seen once in a lightning flash and gone in the
    next one — **OPEN**.
- Colony entrance: the empty world or black sheet at the edge must be hidden with tree lines, roofs and fog cards.
  **OPEN**
- Car texture issue: the developer's sentence was cut off. **ASK** once, briefly.

**Briar Lane house (Chachu's)**
- Telephone and small props no longer slide; props no longer "move" (the PS1 wobble applies only on Low). **CHECK**
- Wall clock is higher; dinner has a real plate, bites between lines, and the curry fits the bowl; tea-tray cups are
  apart; kitchen-table plates and cups no longer float (`settle_tableware`). **CHECK**
- Fridge opens any time — **OK**. TV glow lights the room — **CHECK**. Neighbour windows are opaque and reflective —
  **OK**.
- Street lamps, one flickering; Farhan's police car arrives, he walks to the door, then drives away. **OK/CHECK**
- Blackout: "someone standing outside the door" — confirm it is intended and well placed. **OPEN**
- Hallway figure vanishes with a sting; the cellar key is on the side table with a glint; leftovers are seen in the
  fridge; the kitchen latch visibly breaks and Noor climbs out through the window. **CHECK**
- Lighting and moonlight: Antigravity did a lighting pass. Look at it in screenshots and polish where needed. **CHECK**

**Player**
- Torch: grip in the fist, no double sway, lens forward — **CHECK**.
- The arms' run sway follows speed — **CHECK**. Make the running arms look natural; use the supplied animation library
  if there is a run clip.
- Stairs: the camera glides over each step and steps are detected at an angle — **CHECK**. Interaction probe fix —
  **CHECK**.
- Sleep sequence: sit, look, lie down; no phone while asleep — **CHECK**.

**Night, cellar and captive house**
- The escape is logical:
  - the gate and the side door only get Noor outside;
  - Noor's own car waits outside and needs the hidden car keys;
  - on foot, Chachu catches him fast, which means the next night;
  - the side door is a real opening.

  **CHECK** (the harness car step was fixed).
- Police ending: the patrol car pulls up and drives Noor away. **CHECK**
- Every escape item uses a real downloaded model and can be reached: **OK** (itemaudit). Tools lie flat: **CHECK**.
- Secret bookcase room, a gun with 3 shells, a safe room the enemy never enters, a number lock, and doors everywhere
  that are missing: **OK/CHECK**.

**Storm (the developer: "full rain, lightning, thunder everywhere, even inside, on arrival, in the other house")**
- Storm over the whole game, lightning through windows, near/far thunder muffled indoors, puddles, wet roads, and
  storm clouds. **CHECK**
- Rain collision inside the house and car — **section 1**. Water running in the gutters and along the street — **OPEN**
  (thin scrolling-water strips along the kerbs, found by raycast). A visible lightning bolt on close strikes — **OPEN**.
- Rain-aware dialogue: the old lines say rain *starts* at the blackout; rewrite and re-voice them (radio flood warning,
  "you're soaked", Farhan on the flooded roads, "that was close"). **OPEN** (use Deepgram, or ElevenLabs if Deepgram
  sounds poor; keys come from environment variables only).

**Sound**
- No reused sounds: separate sets for the menu, inventory, phone, doors and notifications; the prompt tick is gone.
  **CHECK**. Run the full audit (section 1, item 4) and give common actions three or more variants (footsteps per
  surface, doors, drawers, pickups by material).
- UI sounds are short and dry with an RE-like feel but original (never copied from Resident Evil). Main-menu sounds
  must be better than the old set: **CHECK**, and tune by ear-logic.
- Real phone feel: "SAMTONG" parody brand, "Zang 4G" network, a real banner, a notification tone, a double buzz, and
  device vibration. **CHECK**. Still open: different ring for a call and for a message, and a low-battery chirp.
- Voices: Voice V2 has 158 clips by Antigravity. **ASK:** the "Urdu" slot is spoken Hindi. Is that OK, or should it be
  re-voiced in real Urdu?

**UI**
- HUD: quieter objective with a cue — **CHECK**. Still to do: item inspection (rotate keys and notes) and consistent
  fonts on all panels.
- Main menu: storm overlay, credit "A game by ABDUL MUEED LASHARY", own sounds — **CHECK**.

**Characters**
- Chachu and the attendant: fix shoulders and flipped hands (rig check, front and side), add more animations from the
  supplied library, and improve Chachu's face and clothes. **OPEN**

**Collision**
- Full audit of every area: road, station, Briar Lane house and garden, cellar, captive house and grounds. No snags,
  no gaps, no invisible walls, and smooth stairs. Write it up in `docs/COLLISION_AUDIT.md`. **OPEN**

## 3. Roadmap (do in order; one commit per phase)

**Phase A — the latest report (section 1)**
- Rain dry inside the house and car on both renderers.
- Rain on the windshield, water running off the car, wipers.
- No tree pop-in.
- Sky, fog and road balance; faster and denser two-layer clouds (item 5).
- Audio: one owner per sound, no stutter, no doubles.
- Check: `looks2 high` and `looks2 medium --method gl_compatibility` screenshots (inside the house, inside the car,
  the drive), then one `full` at the end.

**Phase B — storm completion**
- Gutters and running street water; a visible bolt; storm-cloud polish.
- Remove the old `weather.gd` overlap.
- Rain-aware dialogue, re-voiced in EN plus the Urdu slot (after the ASK answer).

**Phase C — world edges and the station**
- Hide the colony edge.
- The environment work in item 6: roadside dressing, ground, horizon, wet buildings.
- Station scary pass (figure in a flash).
- Check the blackout door figure.
- Lighting polish from screenshots.

**Phase D — characters and animation**
- Rig fixes (shoulders, hands); more animations for Chachu and the attendant; Chachu's look; natural running arms.

**Phase E — collision audit and interaction polish**
- `docs/COLLISION_AUDIT.md`, with fixes everywhere.
- Item inspection.
- Consistent UI fonts.

**Phase F — sound completion**
- `docs/SFX_UNIQUE_MAP.md` with no shared sounds.
- Three or more variants for common actions.
- Phone call versus message ring; low-battery chirp.

**Phase G — release prep**
- One `full` run plus all modes once.
- Update `docs/UNVERIFIED.md`.
- Then tell the developer it is ready for his manual play of all four endings and the phone test.
- No APK unless he asks.

## 4. When you finish a phase

Report to the developer in English. For each request: done and seen, done but not seen, or open and why. Give the next
phase, then continue without waiting unless an ASK blocks you.
