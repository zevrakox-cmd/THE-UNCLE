# Task for Qwen 4 Max (Qoder) — text/data work only, no engine runs

Project: THE UNCLE (Godot 4.7, PSX horror, English + Urdu). Read first: `docs/reference/stigmatized_property/FOR_THE_UNCLE.md` and `docs/AUTHORITATIVE_STORY_BIBLE.md`, `docs/ENDING_GUIDE.md`.

RULES
- Do NOT run Godot, do NOT edit any `.gd`, `.tscn`, `.tres` file, `data/i18n_ur.json` or anything under `scripts/` or `scenes/` (another agent is editing and running the game; shared save data would collide).
- Create only the new files named below. Do not commit.

DELIVERABLES
1. `data/epilogue_texts.json` — for each existing ending (A, B, C, D; read ENDING_GUIDE.md): a bitter, restrained black-screen epilogue in 4 short blocks (max 25 words each), English and Urdu (`"en": [...]`, `"ur": [...]`), in the style of the reference: what was lost/erased, the narrator doubting a memory, last line unresolved. No gore, no exposition dumps, paraphrase nothing from the reference game. Match each ending's actual story facts.
2. `docs/reference/URDU_REVIEW.md` — a proofreading report of the Urdu strings in `tools/build_i18n.py` (the source of `data/i18n_ur.json`): list every line that is ungrammatical, mistranslated, too literal, or breaks the horror tone, with the exact original and a corrected Urdu line. Max 60 entries, worst first. Do not edit the script; only report.
3. `docs/reference/SCARE_BEAT_SHEET.md` — a one-page beat sheet for the main story (arrival -> dinner -> TV -> police -> sleep/wake -> blackout -> cellar -> captive house -> gate -> ending) using the FOR_THE_UNCLE rules: for each beat, target mm:ss in a 30-min run, intensity 0-5, what sound does (silence/ambience/stinger), and whether it is calm, dread or true jump scare (max 4 true jump scares overall).

When done, reply with the list of files and the 5 most important findings.
