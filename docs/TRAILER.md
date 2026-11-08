# THE UNCLE — Launch Trailer Script

> **Title:** *THE UNCLE — Launch Trailer (90 seconds)*
> **Cut:** v1.0.0 launch cut
> **Aspect ratio:** 16:9 (1920 x 1080 master, export 1920x1080, 1280x720, 1080x1920 vertical, 1080x1080 square)
> **Audio mix:** Stereo master, optional 5.1 for Steam/console deliverables
> **Captions / subtitles:** Burned-in English captions; closed captions shipped as `.srt`
> **Rating card:** PEGI 12 / ESRB Teen (10-second rating slate at end slate — Scene 8)

The trailer is a procedural in-engine capture. **Every shot listed below is a
`PLACEHOLDER` for footage that will be captured live from the running game
(`scenes/environment/house.tscn` and the ending-card cinematic in
`scripts/systems/ending_sequences.gd`).** No rendered CG, no stock footage,
no third-party game captures. The trailer is the game, the game is the trailer.

Total runtime: **90.0 seconds**, broken into 8 scenes. The scene list is
locked; the in-shot footage is captured per beat, not stitched.

---

## Shot list summary

| #  | Scene | Timecode    | Duration | Beat                                              |
|----|-------|-------------|----------|---------------------------------------------------|
| 1  | Static → title card      | 00:00 – 00:10 | 10 s | Cold open + branding                  |
| 2  | Entry hall → dining room | 00:10 – 00:25 | 15 s | Walking the house, setting the mood   |
| 3  | Find the tape / TV cut   | 00:25 – 00:40 | 15 s | The central mechanic reveal           |
| 4  | The Guest, the closet    | 00:40 – 00:55 | 15 s | First scare                           |
| 5  | Endgame montage          | 00:55 – 01:10 | 15 s | All endings teased in 15s             |
| 6  | The chair turns          | 01:10 – 01:22 | 12 s | Title card                            |
| 7  | "Just come home."        | 01:22 – 01:27 |  5 s | Watch ending beat                     |
| 8  | Logo + release + links   | 01:27 – 01:30 |  3 s | End slate                             |

---

## Scene 1 — VHS static / glitch / title card (0:00 – 0:10)

**Goal:** Cold open. Establish the VHS horror framing. Drop the brand once.

**Visuals**
- 0:00 – 0:03 — Black. A single thin scan line rolls top-to-bottom. One
  frame of full-frame static (white noise from `TVStaticOverlay`'s shader,
  see `scripts/props/tv_static_overlay.gd`). Hold static for ~0.4s.
- 0:03 – 0:07 — Static resolves into a smear of low-contrast picture: the
  edge of the entry hall coat rack and stairwell, captured from the player
  spawn point. Glitch: a 3-frame horizontal-tear RGB shift. Frame skips to
  black.
- 0:07 – 0:10 — Black, with the text **"A CHILLA'S ART INSPIRED HORROR"**
  fading in over 0.8s, holding for 1.5s, fading out 0.7s. Letterboxed white
  text, 14% screen height, centered, slightly soft.

[PLACEHOLDER: live capture from `house.tscn` player spawn, glitched via
post-process shader chain. Static is captured as a pre-rendered still of
the TV shader at `scripts/props/tv_static_overlay.gd` export.]

**Audio**
- 0:00 – 0:03 — Silence, then a single low-frequency hum swell (60 Hz
  sine, slowly detuned). No music yet.
- 0:03 – 0:05 — Sharp burst of analog tape hiss (white noise at -18 dB,
  short envelope: 60 ms attack, 200 ms decay).
- 0:05 – 0:10 — Hum continues, single piano note (A2, piano sample,
  reverb tail 1.5s) once at 0:07.

**On-screen text**
- 0:07 – 0:10 — `"A CHILLA'S ART INSPIRED HORROR"`
- Font: **monospace, Courier-style** (the same face used by the
  typewriter in `scripts/interactables/typewriter.gd`).
- Color: `#f3e9d2` (warm phosphor off-white), drop shadow `#000000` at 60%
  opacity, 2 px offset.
- Position: screen center, vertically centered.
- Letterboxed: 16:9 frame, 2.35:1 safe area for cinematic platform cuts.

**Edit timing**
- 10.0 s total. Static beat 3 s, picture smear 4 s, text 3 s.
- The text card uses a 0.8 s ease-in / 1.5 s hold / 0.7 s ease-out opacity
  envelope. Total perceived duration: ~3 s of the 3 s allotted.

---

## Scene 2 — Walking the house (0:10 – 0:25)

**Goal:** Sell the atmosphere. Dust, flashlight, dinner table, the
"someone is still here" feeling.

**Visuals**
- 0:10 – 0:13 — First-person view, slow pan across the entry hall. Coat
  rack with a single hanging coat. Stairwell rising into shadow. Static
  overlay still present at low opacity (15%).
- 0:13 – 0:16 — Camera drifts forward through the doorframe into the
  dining room. The flashlight beam (cone, see `Player.tscn` SpotLight3D)
  catches dust motes — animated `GPUParticles3D` already authored in
  `scripts/ambient/dust.gd`.
- 0:16 – 0:22 — Cut to a 3-second lock on the dinner table: two plates,
  one glass of water, a knife and fork. **Steam rising from one plate**
  (animated shader, see the steam node in the dining room prefab). The
  camera drifts closer, very slowly.
- 0:22 – 0:25 — Cut to a chair at the table. The chair is pulled out as
  if someone is about to sit down. Hold. Flicker.

[PLACEHOLDER: capture passes. Pass A: walking forward at sprint-off,
flashlight on, low ISO to expose the dust motes. Pass B: locked-off
camera, 2.5 m from the dining table, f-stop simulation via DOF. Pass C:
chair close-up, single 3-second hold.]

**Audio**
- 0:10 – 0:13 — Footstep loop (one step per 0.6 s), faint, on wood floor.
  Cloth-rustle SFX (player movement at walking speed).
- 0:13 – 0:16 — Footsteps continue, plus a single sub-bass heartbeat
  pulse at 0:14.5. Heartbeat triggers tension UI flash (subliminal).
- 0:16 – 0:22 — Footsteps stop. The hum from Scene 1 returns, joined by a
  sustained pad (minor 2nd, low strings, very quiet). A single distant
  floorboard creak at 0:19.
- 0:22 – 0:25 — Cut to silence for the last 1.5 s, save for the hum.

**On-screen text**
- None on this beat. The pictures do the work.

**Edit timing**
- 15.0 s. Three cuts, average 5 s per shot. No dissolves.
- 0:22 – 0:25 includes a **0.5 s silence-and-flicker** before the Scene
  3 cut to maximize contrast into the TV.

---

## Scene 3 — Find the tape, watch it (0:25 – 0:40)

**Goal:** Reveal the central mechanic — the VHS tapes and what plays on
the retro TV.

**Visuals**
- 0:25 – 0:30 — POV: the player's hand (procedural mesh, see
  `Player.tscn`) picks up a VHS tape off a side table. The label is
  visible for ~2 seconds: hand-written text **"SIDE A — DON'T"** in
  grandma's handwriting (the same handwriting the typewriter uses for
  ending hints). The label has a yellowed paper backing.
- 0:30 – 0:35 — Cut to: the retro TV in the upstairs hallway. The tape is
  inserted into the deck below the TV. The TV powers on with a 1-frame
  flash of white, then drops into static.
- 0:35 – 0:40 — **Cut to inside the TV.** The player is now looking at the
  playback: an audio waveform animating on screen, paired with a slow
  zoom into a still photograph (the uncle as a young man, 1987, holding
  a microphone, smiling). The photo is grainy, slightly desaturated,
  dust-speckled.

[PLACEHOLDER: Pass A — tape pickup, prop interaction in front of a
locked-off camera. Pass B — TV static up, deck close-up. Pass C — the
"inside the TV" cut, which is actually a second camera rig rendering the
photo as if projected on the TV's curved glass; capture by replaying the
photo viewer in `scripts/props/wall_photo.gd` against a chroma-key
backdrop.]

**Audio**
- 0:25 – 0:30 — Object pickup SFX (small ceramic-on-wood click), no music.
- 0:30 – 0:35 — VHS deck mechanical whirr (1.2 s). TV power-on pop. Tape
  hiss swell.
- 0:35 – 0:40 — The tape plays: **a single low male voice** (the uncle,
  Ravi) says one phrase: *"…please come home."* (Full line lives in
  `audio/voice/tape_01.ogg`; for the trailer we use the same line but
  pitched down -3 semitones and rolled off below 200 Hz to sound older.)

**On-screen text**
- 0:26 – 0:29 — Tape label `"SIDE A — DON'T"` is visible **on the tape**
  itself, not as UI overlay. Captured in-shot.
- 0:36 – 0:40 — Bottom-center subtitle `"…please come home."`
  - Font: same monospace typewriter face.
  - Color: `#f3e9d2`, 60% opacity, drop shadow.
  - Position: lower-third, horizontally centered, 12% screen height.

**Edit timing**
- 15.0 s. Three cuts. The TV cut at 0:35 is a hard cut (no dissolve) to
  create a disorienting "we're now inside the tape" feeling.

---

## Scene 4 — The Guest appears, the player hides (0:40 – 0:55)

**Goal:** The first scare. Reveal the antagonist. Show the hide mechanic.

**Visuals**
- 0:40 – 0:44 — Player walks down the upstairs hallway. Doors closed.
  Lights flicker once. The Guest appears at the far end of the hall,
  standing still in a doorway. Silhouette only: shoulders too wide, head
  tilted 4° to the left, eyes not visible.
- 0:44 – 0:48 — Quick cut: the player's flashlight dies (SpotLight3D
  energy tweens to 0 over 0.3 s). The frame is nearly black. One second
  of black.
- 0:48 – 0:52 — Player is now crouched inside a closet. The camera is
  pushed tight against the slatted closet door. **The Guest's face
  presses against the slats** — a 0.8-second push-in, eyes finally
  visible (single dot of white catchlight each). The Guest does not
  blink. The Guest breathes.
- 0:52 – 0:55 — The Guest pulls back. The slats of the closet door cut a
  shadow across the player's hands. Hold on the shadow for 1 second,
  then cut.

[PLACEHOLDER: Pass A — Guest patrol, triggered scare `hallway_glance`
from `scripts/systems/scare_scheduler.gd`. Pass B — flashlight toggle in
first person, in-engine bind `F`. Pass C — closet hide interaction, see
`Interactable = hiding_spot` in the bathroom or study.]

**Audio**
- 0:40 – 0:44 — Score swells (string ensemble, tremolo, minor key). One
  sharp inhospitable note held.
- 0:44 – 0:48 — Cut to silence. A single sub-bass impact at 0:45 (the
  Guest's first step is heard, not seen).
- 0:48 – 0:52 — The Guest's breathing — slow, nasal, inhale-exhale cycle
  ~1.2 s. A wooden creak every 2 breaths. Tension sting at 0:51 (high
  bowed glass, 3 s decay).
- 0:52 – 0:55 — Breathing fades. One clock tick at 0:54 (loud, dry,
  centered).

**On-screen text**
- 0:48 – 0:49 — Subtitle, top-left corner: `"Don't breathe."`
  - Font: monospace typewriter face, small caps.
  - Color: `#f3e9d2`, 70% opacity.
  - Position: top-left, 8% from edges.

**Edit timing**
- 15.0 s. The closet close-up is the **single longest unbroken shot** in
  the trailer (4 s) and is the trailer's whole emotional pivot. Hold the
  breath, do not cut early.

---

## Scene 5 — Endgame montage (0:55 – 1:10)

**Goal:** Tease the four endings in 15 seconds without spoiling them.
Each shot is a half-second to three-second fragment from the actual
ending cinematic it represents.

**Visuals — six shots, hard cut between each**
- 0:55 – 0:58 — **Escape (Ending A / front door).** POV: the player's
  hand holding a bolt cutter. Chain on the front door snaps. Dawn light
  floods the entry hall. Slow-motion.
- 0:58 – 1:01 — **Phone (Ending D hook).** Close-up: the upstairs
  landline handset lifting off the cradle. A single ring tone, then a
  voice (uncle): *"…you haven't called."* The line goes dead.
- 1:01 – 1:04 — **Car (Ending A hook, subverted).** POV: walking up to a
  parked car in the driveway. The headlights snap on. The Guest is
  standing in the headlight beam, dead center, not moving.
- 1:04 – 1:07 — **Looped (Ending B).** Black flash, then a 1-second
  frame of the Guest leaning into the camera, eyes wide. Cut.
- 1:07 – 1:10 — **The Watch (Ending C, partial).** POV: approaching the
  dinner chair in Act 4. The chair is empty. A whisper on the score:
  *"…just come home."* Freeze frame.

[PLACEHOLDER: each shot is a captured fragment from
`scripts/systems/ending_sequences.gd::play_ending_a` / `b` / `c` / `d`.
Capture list:
- front_door chain-cut from `scripts/interactables/front_door.gd`
- landline pickup from `scripts/interactables/landline.gd`
- car-headlight jump scare from `scripts/systems/scare_scheduler.gd::car_approach`
- Guest lean-in from `play_ending_b`
- chair-empty beat from `play_ending_c`]

**Audio**
- The full 15 s is scored over a single sustained music bed:
  - Low string drone (C minor, sustained)
  - Eighth-note pulses from a detuned piano, building tempo
  - At 1:04 (the loop shot), the tempo cuts out — 1.5 s of silence
  - At 1:07 the drone returns at half-volume

**On-screen text**
- None. The fragmentary visuals and the score do all the work.

**Edit timing**
- 15.0 s, six cuts, average 2.5 s per shot. The 1.5 s silence at 1:04 is
  the trailer's second silent beat; it is intentional.

---

## Scene 6 — The chair turns (1:10 – 1:22)

**Goal:** Title card. Reveal the title. Make the chair turn feel like the
trailer's punchline.

**Visuals**
- 1:10 – 1:18 — Locked-off wide shot of the dining room. The chair at the
  head of the table is facing away from the camera (the player's POV is
  from the doorway). **The chair slowly rotates 180° to face the
  camera** over 8 seconds. No one is sitting in it.
- 1:18 – 1:22 — As the chair finishes turning, the title card appears:
  **`THE UNCLE`**. Big serif type, centered, 18% screen height. Below it,
  in lighter weight, 4% screen height: **"A PSX horror game."**
  Both texts fade in over 1.5 s. Hold to 1:22.

[PLACEHOLDER: the chair turn is captured using the in-engine cinematic
camera rig from `scripts/visual/cinematic_camera.gd`, attached to the
dining chair node. The 180° rotation is the existing scripted tween in
`scripts/systems/ending_sequences.gd::play_ending_c` (chair rotation),
slowed to 8 s for the trailer.]

**Audio**
- 1:10 – 1:18 — A single wood-creak loop, one creak per 1.5 s. Low pad
  underneath. The footsteps from Scene 2 return, very faint.
- 1:18 – 1:22 — Title hit: a single low piano chord (Cm), a single
  suspended cymbal swell. Held until the next scene.

**On-screen text**
- 1:18 – 1:22 — Title:
  - `THE UNCLE`
  - Font: **serif** (the in-game serif used in
    `scripts/ui/ending_card.gd`, family `"EB Garamond"` or the bundled
    fallback).
  - Color: `#f3e9d2`. Letter-spaced +120.
  - Position: screen center, vertically centered.
- 1:20 – 1:22 — Tagline below:
  - `A PSX horror game.`
  - Font: same serif, regular weight.
  - Color: `#f3e9d2` at 80% opacity.
  - Position: 8% screen height below the title.

**Edit timing**
- 12.0 s. The chair turn is 8 s, the title card 4 s, with 1 s of overlap.

---

## Scene 7 — "Just come home." (1:22 – 1:27)

**Goal:** End on the Watch ending's most quoted line. The trailer's last
emotional image before the slate.

**Visuals**
- 1:22 – 1:24 — Black. A single white pixel cursor blinks in the upper
  third of the screen. A second pixel cursor appears below it, then a
  third, typing in real time.
- 1:24 – 1:27 — The typed line resolves, character by character, into:
  `> Just come home.`
  - The `>` prompt is the same prefix used in `scripts/interactables/typewriter.gd`.
  - The text is the **exact line** typed by the typewriter in Ending C
    (Watch ending), captured verbatim from `play_ending_c()`.
  - The text holds for 2 s, then fades to black at 1:27.

[PLACEHOLDER: typewriter capture from `scripts/interactables/typewriter.gd`
in replay mode, recording the `> Just come home.` line at 2x speed so the
3-second beat fits.]

**Audio**
- 1:22 – 1:24 — Silence except the cursor tick (two clicks, 4 Hz).
- 1:24 – 1:27 — Typewriter clack, one keystroke per character, plus a
  single held voice line: the uncle, **"…you don't have to say
  anything."** (whispered, very dry). Cuts to silence at 1:27.

**On-screen text**
- 1:24 – 1:27 — `> Just come home.`
  - Font: monospace typewriter face, large.
  - Color: `#f3e9d2`.
  - Position: vertically centered, horizontally centered, 8% screen
    height.

**Edit timing**
- 5.0 s. The line is fully visible by 1:25, holds for 2 s, fades for
  0.5 s. Hard cut to black at 1:27.

---

## Scene 8 — Logo + release date + store links (1:27 – 1:30)

**Goal:** End slate. Where to buy, when.

**Visuals**
- 1:27 – 1:30 — Black. Three lines of text, centered:
  - Line 1: **`THE UNCLE`** — large, serif, same as Scene 6.
  - Line 2: **`OUT NOW`** — monospace, smaller.
  - Line 3: Two URLs side-by-side:
    - `STEAM: store.steampowered.com/app/<<steam_app_id>>`
    - `PLAY: play.google.com/store/apps/details?id=com.theuncle.game`
- A small white VHS silhouette icon (the same icon used for the app icon,
  see `icon.svg`) appears at the top-right of the slate.

[PLACEHOLDER: rendered slate in After Effects / Fusion / DaVinci from
layered PNGs exported from `assets/icons/main_1024x1024.png` and the
serif / monospace fonts. The slate is also exported as a static 1080p
PNG for "Available now" social posts.]

**Audio**
- A single short piano chord (C minor → E-flat major, the "open"
  resolution), 1 s attack, 2 s decay, then silence.

**On-screen text**
- Three lines, centered, vertically stacked, 30 px line spacing.
- Line 1 — `THE UNCLE`:
  - Serif, 18% screen height.
- Line 2 — `OUT NOW`:
  - Monospace, 4% screen height.
- Line 3 — store URLs:
  - Monospace, 3% screen height.
- All text: `#f3e9d2`.

**Edit timing**
- 3.0 s. The slate holds for the full 3 s.

---

## Audio bed — full trailer music spec

The trailer score is a single 90-second cue. It is **not** a stock track;
it is procedurally assembled from the same audio primitives the game
itself uses, run through the `AudioManager` autoload so the trailer and
the in-game score share the same instruments.

| Time        | Layer                                          | Source                          |
|-------------|------------------------------------------------|---------------------------------|
| 0:00 – 0:10 | Hum + tape hiss + single piano note            | `AudioManager.play_stinger("trailer_open")` |
| 0:10 – 0:25 | Footsteps + heartbeat + pad + floorboard creak | composited from `audio/sfx/` samples |
| 0:25 – 0:40 | Tape whirr + uncle voice line                  | `audio/voice/tape_01.ogg` pitched down 3 ST |
| 0:40 – 0:55 | String ensemble + breathing + clock tick       | `AudioManager.play_stinger("trailer_guest")` |
| 0:55 – 1:10 | Drone + piano + 1.5s silence                    | `AudioManager.play_stinger("trailer_endgame")` |
| 1:10 – 1:22 | Wood creak + pad + chord hit                   | `AudioManager.play_stinger("trailer_title")` |
| 1:22 – 1:27 | Cursor tick + typewriter + whisper             | composited, whisper from `audio/voice/` |
| 1:27 – 1:30 | Resolution chord + silence                     | `AudioManager.play_stinger("trailer_out")` |

The voice line in Scene 3 and the whisper in Scene 7 are the **same
uncle voice** (Ravi) that appears in the in-game tapes. The trailer does
not introduce a new actor.

---

## Captions / subtitles

The trailer ships with a burned-in English caption track for Scene 3
(`"…please come home."`), Scene 4 (`"Don't breathe."`), and Scene 7
(`"> Just come home."`). No other text gets a caption.

A separate `.srt` file (`docs/trailer_captions.en.srt`) is delivered with
the master for closed-caption playback.

---

## Exports

The trailer is exported in:

| Aspect | Resolution    | Use                              |
|--------|---------------|----------------------------------|
| 16:9   | 1920 x 1080   | Steam, Play Store, YouTube main  |
| 16:9   | 1280 x 720    | YouTube 720p, Twitter video      |
| 9:16   | 1080 x 1920   | TikTok, Instagram Reels, YouTube Shorts |
| 1:1    | 1080 x 1080   | Instagram feed, LinkedIn         |

The 9:16 cut is a re-edit (not a cropped re-export): the chair turn and
title card are re-framed vertically, the typewriter line sits in the
upper third, and the store slate is split across two screens.

The 1:1 cut drops Scenes 1 and 8 and runs 60 s of the strongest beats
(endgame montage → chair turn → typewriter line).

---

## Production checklist

- [ ] All `PLACEHOLDER` capture passes listed above are recorded from
      the running game.
- [ ] Audio cues mixed against the in-game `AudioManager` so the trailer
      and the game share the same instruments.
- [ ] Captions burned in for Scenes 3, 4, 7; `.srt` delivered alongside.
- [ ] 16:9, 9:16, 1:1 cuts exported at the resolutions above.
- [ ] ESRB / PEGI rating card held for 10 s in the YouTube end slate (out
      of scope of the 90 s cut).
- [ ] Color grade: PSX-style dithering and chromatic aberration applied
      to all in-engine captures, matching the in-game renderer settings
      (`renderer/compatibility/dither` in `project.godot`).
- [ ] Final trailer approved by the dev + one outside reviewer who has
      not played the game.

---

> *"The house misses you."*