# THE UNCLE - what is NOT done, why, and what to do (2026-11-15)

> **Codex implementation update (15 November 2026):** A1-A6 and the two ordered briefs are implemented. See [BLOCKERS_AND_STORY_WORK_REPORT.md](BLOCKERS_AND_STORY_WORK_REPORT.md) for exact changes, checks and remaining device/renderer validation. The audit below is retained as the original task list; it is not a claim that these six items remain unimplemented.

From 3 audits: every request in both chat histories (~150; most DONE - full table in the scratch `requests_audit.md`),
a trace of the real story path in code, and a gameplay / UI / mobile code audit. Owner: **X** = Codex prompt,
**C** = Claude (engine/3D), **U** = you.

## A. Blockers (fix before anyone else plays)
| # | Problem | Why it was missed | Fix | Owner |
|---|---|---|---|---|
| A1 | Captive-house progress is saved only when you ENTER it: quit / Android kills the app = all items, doors, police progress lost | autosave is once per story stage; the whole escape is one stage | autosave every ~60 s + after each pickup / barrier / police step; save on Android pause | X (`CODEX_BLOCKERS_UI.md`) |
| A2 | Android Back on the phone / bag / number lock opens Pause while the world keeps running | Back toggles pause blindly | Back = close the open overlay first | X |
| A3 | Skipping the drive (Esc / tap) leaves Noor at the petrol station | skip path never runs the "arrive at the house" code | skip must move him to the driveway | X (`CODEX_STORY_FIXES.md`) |
| A4 | Practice mode: Chachu is invisible but still hunts | captive chapter re-enables him | keep him off in Practice | X |
| A5 | Front door "chained from outside" still opens | lock call never made | lock it at the blackout | X |
| A6 | Debug keys work in release (F10 free camera, F11 overlay, time-scale keys, F9 load); a web request to a placeholder server at every boot (contradicts "nothing is sent") | old dev tools never fenced | debug-build only; remove the ops request | X |

## B. Asked for, not done / only partly done
| # | Request | Status - why | Recommendation | Owner |
|---|---|---|---|---|
| B1 | Every ending playable and logical | only the gate ending is auto-tested; car / side door / police / Continue / safe room never played | play them (MuMu); story fixes below give each ending its own epilogue | U + X |
| B2 | Real-phone test (POCO C75) | no phone available; MuMu only | 15 min on a real phone before release | U |
| B3 | Drive "big-studio" touches: car sway, tyre sound, flickering street light, a forest event | dropped when the opening was rebuilt as the petrol station | DONE 2026-11-15: Bilal's delivery box + his glowing, buzzing phone at the forest edge with Noor's lines; car body sway. Open: street-light flicker, a motorbike model (none in the packs - needs a CC0 download) | C |
| B4 | Chachu model polish (eyes, hands, night clothes, blood), facial expressions | asset limits; jaw-only lip sync | Codex fixed shoulders/hands; expressions need an animation set | C later |
| B5 | Room echo / reverb, physics impact sounds | bus layout is locked (your rule) | bake reverb into the SFX files instead | X (audio) |
| B6 | Gun feel (on-screen position with torch, fire / reload) | never revisited | quick pass | C later |
| B7 | Pre-baked lighting like RE | light-bake tool failed; per-vertex AO only | PC Forward+ now has SSIL/volumetric; phones keep AO | done-ish |
| B8 | Reflection probes everywhere | only the captive house | add to Briar Lane house | C later |
| B9 | Urdu proofread (57 passages), Urdu TTS voices | machine-assisted | a native reader | U |
| B10 | Choose / approve the new voices | waiting on you | listen `evidence/voice_rewrite/index.html` | U |
| B11 | Split the 3 giant scripts (4k-7.7k lines) | risky, no visible gain now | after release | later |
| B12 | Look-sensitivity, toggle sprint/crouch/torch, subtitle size settings | rows exist but do nothing | wire them | X |

## C. Story holes (set up, never paid off) and inconsistencies -> `CODEX_STORY_FIXES.md`
Unknown-number texts never explained; "mutton from the cold room" (no cold room); "don't stop in the forest" (no forest
event); the cellar box's "boy, fourteen" matches none of the missing (Bilal 17 / Sana 22 / Imran 31); the cellar
shotgun can never be found; "Uncle" vs "Chachu" in prompts and the speaker name; Dadi's diary signed "Ammi"; who called
whom (Ammi vs Chachu); endings set on "Briar Lane"/"the street" though you escape a forest house; all three escapes show
"ENDING A". Legacy leftovers still running: Ravi-era notes, the grandma lullaby, the "Guest" size/colour variants,
NG+/Challenge/Leaderboard autoloads.

## D. Engagement (the "nothing happens" feeling)
No scare in the first 10+ minutes; dinner/TV/microwave are wait-and-watch; the garden "stealth" has no threat; the
captive house has one objective for an hour. Recommended (in the story prompt or for Claude):
eat-or-refuse the food (consequence later) | Bilal's bike in the forest | Chachu walking the garden with a torch |
the cold-room freezer in the cellar | Sana's phone = the unknown number, found in the captive house | Imran's tool bag at
the fuse box | Noor's photo pinned on the family wall after the first catch | Chachu taunts with what he learned
("Not the car again, beta") | the phone's buzz/glow can give you away | the cellar key in the objective | short
captive sub-objectives (power -> gate) instead of one line for an hour.

## E. Player feel (modern horror standards)
Stamina 30 s (too generous: 6-8 s + recovery); no lean/peek, hold-breath while hiding, quick 180 turn. -> X (with A12 settings).

## F. Phone performance (top items) -> `CODEX_BLOCKERS_UI.md`
torch shadow on phones; PSX post pass setting ~30 params every frame; per-frame group lookups (audio manager, phone UI,
mobile controls, ambience); inventory 3D view MSAA on phones; dust particles on phones -> CPU/unshaded.
