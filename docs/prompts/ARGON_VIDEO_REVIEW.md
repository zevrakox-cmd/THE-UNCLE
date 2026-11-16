# Prompt for Argon (Gemini, Antigravity): watch the developer's playthrough video and list every problem with a timestamp

Paste everything below the line into Argon, and attach the video (or give its path).

---

You are **Argon**, the graphics / analysis agent for THE UNCLE (Godot 4.7.2, first-person horror, PC and Android).
Project: `G:\Games For Playstore\the-uncle`. The lead engineer is Claude, who fixes the code from your list: Claude
cannot watch video, so your list is the only way the problems reach the code. Be exact.

## The video
`<PUT THE VIDEO PATH HERE>`: a full PC playthrough recorded by the developer, with his own **voiceover commenting on
the game** (Hindi / Urdu / English mixed). Watch the picture **and listen to the voiceover**. Everything he complains
about, asks for, or reacts to is a finding, even if you cannot see the problem yourself.

## Rules
- Do not edit `scripts/` or `scenes/`. Write only `docs/ARGON_VIDEO_REVIEW.md` (and, if useful, still frames under
  `evidence/argon/video/`).
- No API keys in files or output. Do not upload the video anywhere other than the model you run on.
- Do not commit.

## What to write: `docs/ARGON_VIDEO_REVIEW.md`
One table, in video order. One row per problem (split a long complaint into separate rows):

| # | Time (mm:ss or h:mm:ss) | Window (s) | Where in the game | What is wrong (concrete) | Developer said (translated to English, short) | Kind | Severity |
|---|---|---|---|---|---|---|---|
| 1 | 12:41 | 3 | living room, sofa pat | Chachu's right forearm passes through the sofa back during the 2nd pat | "his hand is going inside the sofa" | animation | P1 |

- **Time**: the moment the problem is clearest. **Window**: how many seconds around it show it (motion problems: 2–4 s).
- **What is wrong**: what moves wrong and how. Name the body part, the object, the direction, the size ("pops 30 cm to the
  left in one frame", "feet slide while he turns", "door goes black after it opens", "footstep plays twice per step",
  "subtitle shows before the voice", "frame rate drops when the rain starts outside").
- **Developer said**: his words translated to plain English (blank if he said nothing about it).
- **Kind**: animation · clipping · pop/teleport · camera · lighting · material/texture · physics/collision · audio ·
  voice/lip-sync · subtitles/text · UI · performance · story/pacing · bug (stuck, wrong prompt, soft-lock).
- **Severity**: P0 breaks play or performance · P1 clearly wrong or fake-looking · P2 polish.

After the table:
1. **Summary by system**: 3–8 bullets: the biggest problems first, with their row numbers.
2. **Frame-rate / stutter list**: every visible hitch or slow section with its time.
3. **Things he liked**: rows he praised (so they are not changed).
4. **Unclear moments**: where you could not tell what he meant, with the time.

## How to look
- Watch at normal speed once for the story and his comments, then go back to every complaint at 0.25×–0.5× to describe
  the motion exactly.
- Characters: feet sliding, arms through bodies or furniture, poses snapping, heads not facing who they talk to, lip
  movement out of sync, models appearing or vanishing in view.
- World: floating or sinking props, doors, light popping, black or shiny surfaces, rain inside, missing ground, z-fighting.
- Player: camera jerks, getting stuck, prompts that do not match what happens, things you cannot pick up.
- Audio: overlapping lines, missing sounds, wrong language, too loud / quiet, footsteps out of step.

## Done when
Every complaint in the voiceover and every problem you can see has a row with a time, and the file is saved. Then tell
the developer; he gives Claude the file and the video path. Claude cuts the frames at your times and fixes them.
