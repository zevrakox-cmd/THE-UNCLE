# Task for Codex / GPT-6.1 Sol (extra-high thinking): dialogue choices + slower horror pacing

Run AFTER `CODEX_REVOICE_V2.md` is finished (it uses the same voice pipeline and quality gates).
Project: THE UNCLE (`G:\Games For Playstore\the-uncle`). Hero Noor, uncle Chachu Nadeem, Sub-Inspector Farhan Ali.
Reply in English. Do NOT commit. One Godot process at a time.

## What the developer wants (his words, translated)
"The talk is very fast-paced, not good for a horror game. The player must be able to ask Chachu questions - pre-recorded
questions with choices - so the game feels interactive, not a compact cutscene."

## 1. A choice system (reusable)
`scripts/ui/dialogue_choice.gd`: show 2-4 options (big touch-friendly buttons, keyboard/gamepad focus, a 12 s soft
timeout that picks a neutral default), the same look as the phone replies / pause menu (`scripts/ui/chilla_ui.gd`
styles), I18N for every option, Android Back = the neutral option. API: `await DialogueChoice.ask(host, options_en:
Array[String], default_index) -> int`. While open: the player's look is limited (camera stays on the speaker via
`player.cine_follow`), the world keeps time (no pause) so silence itself is tense.

## 2. Where to use it (each answer is voiced: Noor's question + Chachu's reply, then back to the scene)
- Porch greeting: "How have you been, Chachu?" / "Sorry I'm late." / (silence: just nod).
- Dinner (`story_quest_director.gd` `_dinner_sequence` - Claude added bite pauses `_await_bite`; keep them): 2 choices,
  e.g. "Who else lives on Briar Lane?" / "What's in the cold room?" / "Why did you call Ammi?" - Chachu deflects, warm
  then wrong. One answer may plant a clue (the cold room -> the freezer in the cellar; the missing people).
- TV bulletin on the sofa: "Did you know them?" / "Turn it off." - Chachu's reaction.
- Farhan at the door: "Is everything all right?" / "My Chachu is asleep." (lie) / "Come in." (Farhan declines) - changes
  one line later (Farhan remembers in the police ending).
- 3 AM hallway (the face scare Claude rebuilt in `_trigger_upstairs_startle`): after the zoom, "Why are you up?" /
  step back silently.
Track choices in a small dictionary saved with the story checkpoint; use 2-3 of them later (an epilogue line, a Chachu
taunt in the captive house).

## 3. Pacing
Horror lives in pauses: between lines 0.8-1.6 s of silence (room tone, a clock, cutlery), Chachu sometimes waits before
answering (2-3 s, staring), never two speakers overlapping, never a line cut by the next. Subtitles stay up for the
whole voice. No line faster than ~2.6 words/s.

## 4. Voice + Urdu
Every new line through the v2 pipeline and its quality gates (same voices). Urdu text + voice for all of it.

## Files you may edit
`scripts/ui/dialogue_choice.gd` (new), `scripts/systems/story_quest_director.gd` (the scenes named above only),
`scripts/systems/story_checkpoint.gd` (save the choices), `scripts/ai/chacha_voice.gd`, `data/*.json`,
`assets/audio/**`, `docs/**`, `tools/**`. Nothing else.
Checks: parsecheck, station, and the c3 harness mode (`tools/run_godot_check.py`) - no SCRIPT ERROR. Report.
