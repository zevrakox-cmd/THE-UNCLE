# THE UNCLE - next phase plan (16 Nov 2026, evening)

Built from all research so far:
- this round's Haiku research: `docs/research/STALKER_AI.md`, `docs/research/HORROR_PACING_AUDIO.md`,
  `docs/research/MOBILE_PERF.md`;
- earlier research: `docs/RAIN_RESEARCH.md`, `docs/RAIN_TOP10.md`, `docs/VIDEO_RESEARCH_2.md` (jump scare formula, hiding),
  `docs/AAA_PLAN.md` (RE7 reference, weak points), `docs/AAA_HORROR_AUDIO_REFERENCE_PLAN.md`,
  `docs/SOUND_AUDIT_AND_PLAN_2026-11-14.md`, Argon's design proposals in `docs/ARGON_PLAYTEST_REPORT.md` §5;
- open issues: `docs/OPEN_ISSUES_2026-11-16.md`.

Rules: the developer tests at the end (screenshots / harness are fine); every change keeps `full` passing; one Godot
process at a time; numbers marked (inferred) in the research are starting values to tune in play.

## Already done (no work needed)
- Shader rain, light and re-seeded; no rain in the captive chapter (a dry thunderstorm); window drops; puddle ripples.
- Phone: 64-bit-only Android build; render scale per quality tier and the PS1 low-res path; MSAA off on Low.
- Jump scare formula (silence → burst → hold → cut) with the real monster face, a camera punch-in and a shriek layer.
- Granny-style key chain, item inspection, under-bed hiding, the outside frame rate (route search fix).

## Phase 1 - the stalker (biggest gameplay gain) - Claude
Source: Alien: Isolation (menace gauge, retreat), Outlast 2 (chase rhythm), Hello Neighbor (learning), Granny.
1. **Chase cap + guaranteed quiet**: a single chase ends after 35 s unless he is within 3 m; then 40 s with no new chase
   (he searches instead). Stops endless, exhausting chases. (STALKER_AI 14)
2. **Menace gauge 0-100**: rises while he is close and seen (+12/s), faster in a chase (+20/s), decays 5/s. At 100 he
   breaks off and searches elsewhere for 25-40 s (the "retreat"). The gauge is shared with the audio. (STALKER_AI 2-3)
3. **Telegraphing**: his footsteps louder and closer together as the gauge rises; a breath only within 2 m.
   (STALKER_AI 11, PACING 13)
4. **Hiding checks with memory**: a closet used twice in a night is checked first on the third search, then left alone
   for 120 s. (STALKER_AI 9-10)
5. **Difficulty**: Easy x0.7 menace gain, x0.8 sight, x0.85 hearing, x1.5 retreat; Hard the reverse. (STALKER_AI 13)

## Phase 2 - pacing and sound - Claude (code) + Hydrogen (assets)
6. **Silence as threat**: while he searches near the player (≤ 12 m) the ambience drops to near silence; music beds duck
   -6 dB within 15 m. (PACING 12, 14)
7. **Police knock**: one knock, then 4 s of silence before the officer's voice. (PACING 6)
8. **Window figure**: a static hiss rising 1.0-1.5 s before the reveal, silence when the camera turns. (PACING 8)
9. **Ending**: 4 s of silence after the last police-report line before any music. (PACING 16)
10. **Accessibility**: "no sudden loud sounds" option (stingers capped at -6 dB, no cellar hit) and on-screen danger cues
    ("[footsteps behind you]"). (PACING 17)
11. **Loudness rule**: no scare more than +6 dB over the ambient floor. (PACING 18) - Hydrogen to check the mix.

## Phase 3 - player feel - Claude
12. **Arms run animation follows speed** (was a fixed loop). (AAA_PLAN weak point 5)
13. **Hiding enter / exit**: a short crouch-dip of the camera instead of a plain glide.

## Phase 4 - phone - Claude, measured on a phone by the developer
14. Frame cap 30 / 60 setting on Android; static lamps baked on mobile, 1-2 shadowed lights per room.
15. Audio size: music and long ambience to Ogg 96 kb/s mono where stereo is not needed (Hydrogen).
16. Play Asset Delivery: if the AAB passes 200 MB, the captive house in a fast-follow pack.

## Phase 5 - art (Argon, in progress)
Sleepwear, Chachu in bed, blanket, sofa fabric, the black upstairs window, roof, washroom laundry, stair rail
(`docs/prompts/ARGON_ART_2026-11-16.md`, report `docs/ARGON_ART_REPORT.md`). Claude wires each asset in when delivered.

## Order of work tonight
Phase 1 items 1-2 and 5, Phase 2 items 7-9, Phase 3 item 12 → `full` check → PC build → commit.
