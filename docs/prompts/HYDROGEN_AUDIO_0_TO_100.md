# Prompt for Hydrogen (Gemini 4, high thinking): THE UNCLE, the whole sound of the game, from 0 to 100

Paste everything below the line into Hydrogen. This is a long job (several hours) on purpose: finish every part, in
order, and write the report as you go so nothing is lost if the session ends.

---

You are the audio director and sound/voice engineer of **THE UNCLE**: a PS1-style first-person horror game in Godot
4.7.2 (GDScript), for PC and Android, at `G:\Games For Playstore\the-uncle`. The story: Noor drives through a storm to
his uncle Chachu's house; the uncle is not his uncle (doppelgangers killed the real Nadeem); after a night in the house
Noor wakes captive in a second house in a dead forest and has to escape (gate, side door, his own car, or the police).
`data/story.md` has the story, `docs/AUDIO_DESIGN.md`, `docs/FINAL_AUDIO_CUE_MAP.md` and
`docs/SOUND_AUDIT_AND_PLAN_2026-11-14.md` describe the sound as it is now, and `docs/research/HORROR_PACING_AUDIO.md`
is this week's research on horror pacing and sound (read all of them first).

Your goal: make the game **sound like a finished commercial horror game** (Resident Evil 7, Alien: Isolation,
Amnesia: The Bunker and Outlast are the bar), on a phone as well as a PC, with **a smaller audio footprint than
now**. Today `assets/audio` is 120 MB, with 108 `.wav` files.

## Rules (the same as always; breaking one undoes the work)
- **Keys** come only from environment variables (`GEMINI_API_KEY`, `GEMINI_API_KEY_2`, `DEEPGRAM_API_KEY`,
  `ELEVENLABS_API_KEY`, `OPENROUTER_API_KEY`); the Freesound key is in the git-ignored `.freesound_key`. Never print
  a key, never write one into a file, never ask for one.
- **No personal data** (the developer's name or email) in any request to an outside service.
- **Licences:** only CC0, MIT, or CC-BY with the credit written down. Every outside sound goes into
  `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt` (source URL, author, licence). Generated audio (TTS,
  your own synthesis) is logged as generated, with the tool.
- **What you may edit:** `assets/audio/**`, `data/audio_mix.json`, `data/voice_*.json`, `data/chacha_barks.json`,
  `scripts/audio/*.gd` (the audio code: `audio_director.gd`, `audio_mix.gd`, `ambience_beds.gd`, `night_audio.gd`,
  `recorded_sfx.gd`, `recorded_sfx_loader.gd`, `actor_footsteps.gd`, `packaged_dialogue.gd`), anything new under
  `tools/` and `docs/`.
- **What you must not touch:** every other script (`scripts/systems/`, `scripts/enemy/`, `scripts/player/`,
  `scripts/cinematics/`, …), any `.tscn` scene, `project.godot`, and `default_bus_layout.tres`. If a sound needs a
  hook in one of those scripts, **don't edit it**: write the request in the "Wiring requests for Claude" section of your
  report (file, function, the exact call you want, and why). Claude wires them in.
- **No git commits, no pushes.** The developer commits.
- **One Godot process at a time.** Before every Godot run, check `tasklist | findstr /i godot_v`; if one is running
  (another agent's test), wait and check again later; never kill it.
- GDScript: warnings are errors in this project. Give a Variant `:=` an explicit type (`var x: float = d.get(...)`).
- Keep the old file names wherever the code already plays a file (replace the file, keep the path), so nothing
  breaks.

## How to check your work (use these, they already exist)
- `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck` loads
  every script (catches GDScript errors). Run it after every change to `scripts/audio/`.
- `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout 2400 --args full` plays the
  whole game automatically (about 25 minutes). It must end with `[C1-RESULT] failures=0 actual_ending=true`. Run it
  once in the middle and once at the very end. The log is `evidence/shots/<name>.console.txt`.
- `Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` after adding or replacing audio files.
- `python tools/audit/bug_hunt.py` (static checks: missing files, Urdu gaps, and so on); `python tools/audio_audit.py`
  and `python tools/audit_soundscape.py` (existing audio audits; improve them if they are weak).
- `python tools/voice_v2_rules_test.py` for the voice script rules.

---

## Part 1: the audit (write `docs/AUDIO_MASTER_AUDIT.md` first)
1. List every audio file in `assets/audio/` with its format, channels, sample rate, length, size, integrated loudness
   (LUFS), true peak, and **whether any code or resource uses it** (search `scripts/`, `scenes/`, `data/`, and the
   `.tres` files). Write a small tool `tools/audio_inventory.py` that produces this as CSV plus a summary. Use ffmpeg /
   ffprobe if installed, otherwise Python (`soundfile` / `pyloudnorm` if present; if not, a plain RMS/peak reading is
   enough).
2. Mark each file: **used / unused / duplicate** (same sound twice under two names, by audio fingerprint or length +
   RMS) / **broken** (clipped, DC offset, silent head or tail over 0.3 s, mono content stored as stereo, wrong
   loudness).
3. Map every scene and moment of the game to the sounds it plays: intro drive in the storm, petrol station, arrival,
   the house evening (kitchen, TV, dinner, the sofa), the stairs and bedroom, the night (the blackout, the stalker), the
   jump scares, the cellar, the captive house (a dry thunderstorm: thunder and wind, **no rain and no rain sound**),
   the escape outside (forest), each ending (gate, side door, car, police, caught) and the police report.
   Mark each moment's gaps ("nothing plays here", "the same loop as the last room", "too loud", "too dry").
4. Do not delete anything in Part 1. Put the unused/duplicate list in the audit; deletions come in Part 9.

## Part 2: the mix: one set of rules for the whole game
1. Loudness targets, written into `docs/AUDIO_MIX_RULES.md` and enforced by `tools/audio_match_levels.py` (it
   exists; extend it): dialogue -16 LUFS, ≤ -1 dBTP; ambience beds -28 to -24 LUFS; music beds -22 LUFS; footsteps
   -18 LUFS; one-shot SFX by class (small foley -20, doors -18, impacts -14); stingers no more than **+6 dB over the
   ambient floor** of the moment they play in (pacing research item 18). Re-level every file that is off.
2. Read the existing buses in `default_bus_layout.tres` (don't edit the file) and `scripts/audio/audio_mix.gd` /
   `data/audio_mix.json`. Make dialogue always win: a sidechain-style duck of music and ambience by 6-8 dB while
   anyone speaks (in `audio_mix.gd`, with a 0.15 s attack and 0.6 s release), and an "off" switch in `audio_mix.json`.
3. **Silence as a tool** (pacing research 12-16): the code already calls `silence_window(seconds)` on the audio
   director in a few places (before the ending, the police knock, the window figure). Make sure `silence_window`
   really fades every bed and music player down and back up smoothly (no clicks, no hard cut), and that it never mutes
   dialogue or the scare that follows it.
4. **Accessibility:** a "no sudden loud sounds" option. The setting itself is a wiring request for Claude; in
   `audio_mix.gd` add the function it will call (`set_gentle_scares(on: bool)`), which caps stingers at -6 dB and swaps
   the loudest hits for their soft variants (make those variants in Part 5).
5. **Phones:** a mobile mix profile in `audio_mix.json` (phone speakers have no bass under ~200 Hz: the drones and
   thunder need a 200-800 Hz layer to be heard at all; a gentle compressor on the master; music -3 dB). Write in the
   audio code how it is chosen (`OS.has_feature("mobile")`).

## Part 3: the world: every place sounds like itself
For each place, a **layered bed** (2-4 quiet loops that never line up, each a different length, e.g. 47 s, 61 s, 83 s),
plus **random one-shots** from a pool (a 3D position near the player, a random pitch ±4 %, a random gap), so no
two minutes sound the same. Make the loops seamless (crossfaded loop points, no click), mono where they come from one
place, stereo only for wide beds.
- **The storm (chapter 1):** rain on the car (inside the car: muffled, with the wipers), on the roof tiles, the window
  panes, the gutters, the forest; thunder in 4 distances (crack close / clap / roll / far), each with a long tail; wind
  in the trees and in the chimney. These exist in `assets/audio/storm/`: audit them, fix their loops and levels, add
  what is missing (a **"wind through a gap under a door"** whistle, **branches knocking on the house**, **a shutter
  rattling** in gusts).
- **The house at night:** the fridge, the clock(s), the pipes, the wood settling; make the house sound old and alive.
  Add **room tone** per room (kitchen, hall, upstairs, bedroom, bathroom, cellar), each a very quiet different color.
- **The cellar:** close, damp, dripping, a low resonance; your own footsteps sound different down there (Part 4).
- **The captive house (dry thunderstorm):** no rain at all; wind, thunder, the old house creaking louder, crows / a
  night bird far away, insects in the dead forest, **a generator hum** or nothing (decide what fits), the gate chain in
  the wind.
- **The forest outside the captive house:** wind high in dead branches, twigs, an owl far away, the track gravel. The
  car escape drives off down a dirt track (see Part 6).
- **The petrol station:** the canopy lights' hum, a buzzing broken tube, the pump, distant traffic that stops, the shop
  door bell.
Deliver each bed as files under `assets/audio/ambience/<place>/` and describe in the report which ones the audio code
now plays where (do the playing in `ambience_beds.gd` / `night_audio.gd` if they already own that place; otherwise a
wiring request).

## Part 4: footsteps and the body
1. Footsteps: 6 takes per surface (wood, wood upstairs (hollow), tile, carpet, concrete, cellar stone, grass, gravel,
   mud, wet tile), plus 3 crouch takes and 3 run takes per surface, plus a **landing** and a **stair step** set. Mono
   ogg, ≤ 0.35 s, dry, -18 LUFS, no two takes identical. Paths: `assets/audio/footsteps/<surface>/step_01.ogg` …
   (keep the existing names, add the new ones beside them). Check `actor_footsteps.gd` and the player's footstep code for
   the surface names it uses; list any surface it can't detect as a wiring request.
2. **Chachu's footsteps** (the stalker): heavier, slower, a man of 60 in old shoes; on wood, tile, stone, gravel; plus
   a **dragging step** for the monster form. The pacing research says his steps should get louder and closer together
   as his menace rises: give `actor_footsteps.gd` a hook to read `Engine.get_meta("hunter_menace", 0.0)` (0-100,
   already published by the guest AI) and raise the step volume up to +4 dB and shorten the step interval up to 15 %.
3. Noor's body: breathing in 3 states (calm, scared, exhausted after a chase), a held breath while hiding (and the
   release after), a heartbeat in 3 tempos, cloth movement when crouching, a hand on a door, a stumble. Many exist
   (`amb_breath_own`, `heart_*`): audit them, replace weak ones, make the missing ones.

## Part 5: the scares and the monster
1. Read the jump-scare code paths (search `_scare`, `stinger`, `catch`, `jump` in `scripts/systems/story_quest_director.gd`
   and `scripts/enemy/guest_ai.gd`; read only, don't edit) and `docs/VIDEO_RESEARCH_2.md` (the formula: silence → burst
   → hold → cut). For every scare, deliver a **designed hit**: a sub-bass drop, a transient (metal, wood, a voice), a
   tail that decays in under 2 s. Make 3 variants of each so a repeated catch doesn't sound the same, plus a **soft
   variant** of each for the gentle-scares option.
2. **The monster's voice:** Chachu's doppelganger has no language. Design a vocal identity (a wet clicking breath, a
   low throat growl, an inhuman pitch-shifted version of the uncle's own voice for the reveal). 10+ one-shots: idle
   breath (near), search mutter, spotting the player, chase scream, losing the player (a frustrated hiss), the catch.
   Mono, 3D-ready, -18 LUFS (the code turns them up by distance).
3. **The fake-uncle bark lines** (`data/chacha_barks.json`): keep the text; where takes are flat, re-voice them with
   the same voice (search the voice tools in `tools/`: `deepgram_tts.py`, `gemini_tts.py`, `eleven_tts.py`). Pure,
   natural Pakistani Urdu for the Urdu set (spoken Urdu, not Hindi, not formal); both languages.

## Part 6: the vehicles (new this week: the car escape)
The car escape (`scripts/systems/escape_house.gd`, `_start_car`) now does: door open → the view glides into the seat →
door shut → the key → the starter grinds twice → catches → idle → gear → pulls away down a dirt track for 6 s → fade
to black. It plays `assets/audio/real/horror/car_door_open.ogg`, `car_door_close.ogg`, `car_start.ogg`,
`car_idle_loop.ogg`, `car_gear.ogg`, `car_asphalt_loop.ogg` (the tyre roll; on a dirt track it should be **gravel**).
Deliver, at the same paths unless noted:
- `car_start.ogg` reworked: two failed starter grinds then the catch, matching the timing above (grind 1 at 0.0 s,
  grind 2 at 1.4 s, catch at 2.5 s), as **one file** `assets/audio/real/horror/car_start_escape.ogg`, and separately
  the catch alone (keep `car_start.ogg` as the catch).
- `car_gravel_loop.ogg`: tyres on a wet dirt-and-gravel track, seamless, 8-12 s.
- `car_idle_loop.ogg`: an old 80s sedan, inside the cabin (muffled, a little rattle); seamless.
- `car_rev_away.ogg`: the engine pulling away from 0 to 40 km/h over 6 s (inside the cabin).
- The intro drive's sounds (search `scripts/cinematics/intro_director.gd`, read only): audit the rain on the car, the
  wipers (`wiper_swish` if missing: make it), the engine, the radio, the phone voicemail; fix levels and loops.
Wiring request for Claude: which file plays where (Claude switches `car_asphalt_loop` to `car_gravel_loop` in the
escape when the file exists).

## Part 7: music
1. Audit `assets/audio/music/` (the `.tres` themes and `dyn/`). The game's music must be sparse: drones, tension
   beds, a few motifs; never wall-to-wall.
2. Make an **adaptive tension system** out of stems: 3-4 layers per act (a low drone, a pulse, high strings or a
   bowed metal texture, a percussion layer for the chase), each a seamless loop of the same length and tempo so they
   can be faded in and out on top of each other. The audio director reads the stalker's menace
   (`Engine.get_meta("hunter_menace", 0.0)`) and the chase state: 0-30 the drone only, 30-60 + pulse, 60-90 + strings,
   in a chase + percussion; 2 s fades. Implement it in `scripts/audio/audio_director.gd` (it is yours), with a switch in
   `audio_mix.json`.
3. A **motif** for the uncle (a 4-6 note figure on an old harmonium or detuned piano) that appears in the house
   evening (warm), the reveal (broken) and the ending (alone). Ending themes A-E: one per ending, 60-90 s, ending on
   silence.
4. Original music only (your own synthesis, or CC0 / CC-BY stems with credit). No recognisable melodies from other
   games or films.

## Part 8: voice
1. Run the voice audit: every line in `data/voice_v2_script.json` and every `I18N.t("...")` line in the code that is
   spoken (search `_say(`, `say_line`, `speak`): is there an English take and an Urdu take, is it the right speaker's
   voice, the right length, the right loudness (-16 LUFS), no doubled words, no newsreader tone, tight (≤ 0.15 s
   silence each end)? `tools/audit/bug_hunt.py` already lists the missing Urdu takes.
2. Re-take every line that fails, with the same cast as before (see `docs/VOICE_V2_PERFORMANCE_DIRECTION.md` and
   `data/voice_v2_directions.json`). Noor: young, tired, frightened when the scene is; Chachu: warm, old, a little too
   warm; the police officer and the petrol-station attendant: Pakistani, natural.
3. **New lines this week** (they play as subtitles only right now, so they need takes): search
   `scripts/systems/escape_house.gd` for `_say("` and make sure every line there has an English and Urdu take,
   especially "Come on... come on...", "GO. GO!", the car lines, the gate and side-door lines and `EMPTY_LINES` (the
   file-name rule is in `docs/prompts/HYDROGEN_SMALL_2026-11-16.md`).
4. Whispered variants for lines spoken while hiding (the code can pick `<stem>_whisper.ogg` if it exists: wiring
   request).
5. Lip sync data: if `tools/build_lip_sync.py` makes the envelope data in `data/voice_envelopes.json`, re-run it for
   every new take.

## Part 9: size and memory (smaller and better)
1. Convert every `.wav` that the game uses to Ogg Vorbis (dialogue, SFX: mono, quality 4-5; music and wide beds:
   stereo, quality 5-6; short UI clicks may stay WAV only if under 50 KB). Keep the same path stem; where the code
   loads the file by its `.wav` path, that is a wiring request (list each one) instead of renaming it.
2. Downmix to mono everything whose stereo is fake (identical channels) or that plays as a 3D source (a 3D player
   only uses mono anyway).
3. Resample to 44.1 kHz (anything at 48 or 96 kHz), 22.05 kHz for low-frequency-only beds (rumble, drones) where it
   is inaudible.
4. Delete **only** the files that Part 1 proved are unused AND duplicate, after a second search. List each deletion
   in the report. Never delete a voice take.
5. Godot import settings: loops marked as loop in their `.import` (with the right loop point) instead of being looped
   in code; one-shots not looped. Report before / after sizes of `assets/audio/` and of the PC export
   (`build/windows-review/TheUncle.pck`, currently ~370 MB; don't run the export yourself, Claude rebuilds).
6. Target: `assets/audio/` from 120 MB to **under 75 MB**, with no audible loss.

## Part 10: proof and the report
1. `--import`, `parsecheck`, then one `full` run (it must pass), then `bug_hunt.py`.
2. Write `docs/HYDROGEN_AUDIO_0_TO_100_REPORT.md`:
   - what you changed per part, with every new / replaced / deleted file (path, length, size, LUFS, source and
     licence);
   - the before / after size table;
   - the scene-by-scene cue map after your work (update `docs/FINAL_AUDIO_CUE_MAP.md` too);
   - **Wiring requests for Claude**: a numbered list, each with the file and function, the exact code you want (a
     short GDScript snippet), and the file it plays;
   - what you could not do and why;
   - the result lines of the checks you ran (`[C1-RESULT] …`, `bug_hunt` summary).
3. Don't commit. Tell the developer it's ready for Claude.

Work in this order: Parts 1, 2, 9 (size), 3, 4, 5, 6, 7, 8, 10. After each part, append it to the report so far.
Quality over speed: a sound you are not sure about is worse than the one already there. Listen to it in context.
