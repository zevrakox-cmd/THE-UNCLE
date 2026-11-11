# THE UNCLE — Roadmap (agreed 2026-11-12)

**What we are building:** a 30–40 minute PS1-style psychological horror game in the Chilla's Art tradition.
One night at Chacha Nadeem's, 12 Briar Lane. Story: `data/story.md` (v3, "Family stays"). Two endings.
**Release:** Android (Google Play) first, paid, no ads, no in-app purchases. Windows build for testing and later itch/Steam.
**Date:** none fixed: ship when every milestone below meets its "done" line.

Owners: **C** = Claude (engine, game code, look, sound, verification) · **Q** = Qoder/Qwen (research, isolated files,
text) · **D** = Developer (playtests, decisions, accounts, store).

---

## M1 — The night plays start to finish (foundation)
Goal: a player can go New Game → Ending A or B without getting stuck, on PC and Android.
- C: walk the whole route in the engine stage by stage with the new cuts (TV, kitchen, cellar trap, captive house);
  fix every stall, missing prompt or wrong objective.
- C: captive house: make the three gate items and the gate always reachable and findable (no random dead ends).
- C: checkpoint/Continue works at every stage (save → quit → Continue lands in the right place).
- Q: mobile controls + settings polish (prompt already given).
- D: first full playthrough on PC, then on an Android phone; list everything that felt wrong.
**Done:** two clean playthroughs (one per ending) by D with no blocker.

## M2 — It looks finished
- C: per-room lighting with one focal practical light per room (CRITICAL_REVIEW rules 2–3); no flat/over-dark rooms.
- C: Chacha's acting at close range (dinner, hallway, the blow), the officer, the presence figures.
- C: intro drive + arrival polish; title screen; loading screen (one line of text).
- C: placeholder hunt: every box-made prop replaced or justified; handprint texture.
- Q: VISUAL_REVIEW of the M2 screenshot set (VL model) → C fixes.
**Done:** the 12-angle screenshot set passes the blind-critic rubric (docs/reference/chillas_art_frames/CRITICAL_REVIEW.md §8).

## M3 — It sounds finished
- C: every interaction has a recorded sound in sync (stairs creak, car door/engine in the intro, Uncle's breathing in the
  dark, cellar drips); one earned jump scare per act after a silence window.
- C: re-measure the mix with the audio tour (targets in data/audio_mix.json); headphone check by D.
- Q: find any still-missing CC0 sounds (SOUND_SOURCES.md process).
**Done:** D plays with headphones and reports no fake, late or too-loud sound.

## M4 — It runs on phones
- C: Android build; performance on a mid-range phone (target 30 fps steady): draw calls, texture sizes, shadow budget,
  quality presets that really change cost.
- C: touch controls in real play (chase, hiding, reading), subtitles size, battery/heat check.
- D: install on 2 phones (one mid-range, one low-end) and report.
**Done:** 30 fps steady on the mid-range phone through the whole night; playable on the low-end one at Low.

## M5 — It reads well in both languages
- C/Q: English and Urdu complete for every line, objective, menu and ending; Urdu voice takes where they exist.
- Q: final Urdu review; store text in both languages.
**Done:** D plays once fully in Urdu with no English left on screen.

## M6 — Release
- C: code freeze cleanup (architecture: split the giant files, remove unused systems Night/Tension/NGPlus/Challenge
  once tests pass), release build signing, crash-free start.
- Q: store listing, screenshots, trailer plan (docs/STORE_LISTING_DRAFT.md, TRAILER.md).
- D: Play Console account, content rating questionnaire, price, closed test with 10–20 players, then release.
**Done:** closed test finished, no crash reports open, store page approved.

---

### Rules that hold for every milestone
- No placeholder 3D objects; supplied assets first, internet assets only CC0/MIT, logged in ASSET_LICENSES.md.
- One earned scare per act; silence before reveals; text over cutscenes (Chilla's Art).
- Claude verifies by screenshots and measurements; D does the play-testing. Commits only when D says so.
