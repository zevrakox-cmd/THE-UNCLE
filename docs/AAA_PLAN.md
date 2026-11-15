# THE UNCLE - AAA plan (15 Nov 2026, night): reference game, weak points, workflow, tonight's work

## Goal

Ship **THE UNCLE** as a paid Android and PC horror game that feels like a small AAA production. It should play smoothly on a
3 GB phone, look excellent on PC Ultra, and have nothing in it that feels fake, cheap, reused or bugged.

**Definition of done:** the developer plays all four endings on PC and on a phone, and every row of
`docs/TODO_USER_REQUESTS.md` is marked `[x]`.

## Reference game: Resident Evil 7: Biohazard (Capcom, 2017)

This is the closest AAA match to our premise: first person, held captive by a "family" in a lonely house, in the rain,
with real-world objects and no superpowers. Below is what it does and where we stand against each point.

| Area | What RE7 does | THE UNCLE today | Gap / action |
|---|---|---|---|
| Opening | 20 quiet minutes: a drive, a swamp, an empty house. Dread before any threat. | Drive → petrol station → Chachu's warm home → night. Good arc. | Keep. Make the station *wrong* (fog, a figure in the trees, a dead tube). |
| The house as a character | Every room tells a story (photos, dirt, stains, half-eaten food); props sit exactly on surfaces; nothing floats or slides. | Real models now; floating and sliding props fixed tonight. | Audit pass on every room: dressing, props settled on surfaces, no empty tables. |
| Light | Low-key; light only from real sources (bulbs, TV, lightning through windows). | Lamps, TV glow and street lamps are real light sources. Lightning (new) comes through the windows with shadows. | Argon: per-room light polish, wet-window shadows, flash/thunder sync. |
| Weather | Constant rain; the sound changes outside, inside and under a roof. | NEW `storm.gd`: rain everywhere, ripples, puddles, wet roads, lightning, near/far thunder, muffled indoors and in the cellar. | Argon: rain on the windshield, gutters with flowing water, a lightning bolt in the sky. |
| Enemy | Jack Baker: scripted reveals plus a free roamer that can't be killed for good. You hear him first (footsteps, voice, doors). | Chachu with a hunter director (press / neutral / retreat), rooms he can't enter, a ×1.75 chase outside. | More barks while he searches; his footsteps carry through the floors; a door-slam when he gives up. |
| Sound | Every action has its own sound. Rich room tone and distance filtering. No repeats. | Fixed tonight: separate sets for the menu, inventory, phone, doors and notifications; the prompt tick is gone. | Hydrogen: a no-reuse audit of every sound (see brief); 3+ variants of each common sound. |
| UI | Diegetic and minimal: a small prompt, a quiet objective, an inventory you can sort and combine, item inspection. | Prompt pill, objective (quieter now, with a pencil cue), RE-style inventory, Samtong phone. | Item inspection (rotate the model) for keys and notes; consistent fonts on all panels. |
| Saves and fairness | Safe rooms and tape recorders; being caught is never cheap. | Saves; caught = next night; a secret safe room. | Make sure the save point is clearly explained. |
| Endings | Multiple, earned by choices. | Car escape, police, door, caught. | Police ending should also use a vehicle (decision: the police car). |
| Performance | 60 fps console target, LODs, baked light. | Tiers, LOD, perf tuner. | Argon: measure Low/Medium on a phone after the storm (rain is CPU-side). |

## Honest weak points (to fix, in order of player impact)

1. **Not seen in play yet.** Tonight's work is code-complete but has not been tested, at the developer's request. The first
   manual play might show placement or volume issues.
2. **Rain needs its story beats.** Dialogue still assumes rain *starts* at the blackout. It now rains the whole time, and
   lines must say so (Hydrogen brief).
3. **The colony edge** (the empty world behind the houses) still needs tree lines or roofs to hide it.
4. **Characters:** check Chachu's and the attendant's shoulders and hands (rig check); they need more animations.
5. **The arms' running animation** is still a fixed loop; it should follow the speed.
6. **Collision:** a full walk-the-walls audit of every area has not been done (the safety net catches falls, but
   invisible snags and gaps cost immersion).
7. **Water on the street** is puddles and wet roads only; there are no running gutters yet (Argon brief).
8. **Police ending** still ends at the gate.

## Workflow (simple, long tasks; one owner per file set)

| Who | What | Brief |
|---|---|---|
| **Claude** (engine / 3D) | Storm system, props, player, AI, story director, harness, commits | this file + `docs/TODO_USER_REQUESTS.md` |
| **Gemini Argon** (graphics) | Storm visuals and performance, light polish, the colony edge, the collision audit | `docs/prompts/ARGON_STORM_VISUALS_NEXT.md` |
| **Gemini Hydrogen** (voice / TTS / audio) | Rain-aware dialogue, re-voicing, the no-reuse SFX audit, the storm mix | `docs/prompts/HYDROGEN_STORM_AUDIO_VOICE.md` |
| **Codex** | Dialogue choices, UI follow-ups (when free) | `docs/prompts/CODEX_DIALOGUE_CHOICES.md` |

Rules for everyone:
- Only one Godot process at a time.
- No commits without the developer's OK.
- Assets must be CC0, MIT or CC-BY, and logged in `docs/ASSET_LICENSES.md`.
- Never edit another agent's files while it is working.

**Order:**
1. The developer plays once.
2. Claude fixes what that shows.
3. Argon and Hydrogen run in parallel (separate files).
4. One full harness run (`full` must end `failures=0 actual_ending=true`).
5. Phone test.
6. Store build.

## What was done tonight (Claude, untested by request)

- **Moving props:** the "books moving" was the PS1 vertex snap and screen wobble. They now apply only on the Low preset.
- **Tableware:** plates, cups, bowls and food are settled onto the real visible table or counter top (`dinner_serving.gd`
  `settle_tableware`). The tea tray and its cups sit on the counter.
- **Storm** (`scripts/world/storm.gd`, `scripts/fx/rain_fx.gd`):
  - rain around the camera, also on the forest road;
  - ripple rings where drops land;
  - puddle decals (on PC);
  - wet glossy roads and ground;
  - storm clouds;
  - lightning with return strokes that lights the clouds (sky shader `lightning`) and enters rooms through windows;
  - thunder: close cracks or far rolls after the flash, muffled inside, in the car and in the cellar, windows rattling;
  - beds that change between outside, inside, the car and the cellar;
  - the blackout is the storm's peak, with a strike overhead.
  - Audio: 18 CC0 Freesound recordings in `assets/audio/storm/`.
- **Sounds no longer reused:**
  - the main menu has its own set (`menu_*`: finger tap, click with a knock, a dull key, a heavy door when the game starts);
  - the inventory keeps `ui_*`;
  - the phone has its own unlock, lock and key taps;
  - notifications use the "Samtong - Drop" tone and a real double buzz (phones vibrate twice);
  - the prompt tick is removed;
  - objectives have a pencil scratch.
- **Phone:** a parody brand, "SAMTONG", printed on the bezel. The "Zang 4G" network shows in the status bar. The banner
  has a "Messages • now" header.
- **Main menu:** a rain overlay, lightning and thunder, a rain bed, and the developer credit with the version.
- **Stairs:** the camera glides up and down each tread (no jolt). Steps are found at an angle, and wall faces are not
  treated as steps.
- **Interaction:** aiming at the table beside a key or cup still picks the item up. Doors still need the crosshair.
