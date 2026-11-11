# TEXT CONSISTENCY — Urdu coverage, stale names, objective length

**Scope:** every player-facing English string in `scripts/**/*.gd` and `data/i18n_ur.json`, checked against
story v3 canon (`data/story.md`: Arham, Chacha Nadeem, Dadi, 12 Briar Lane, Gulshan Enclave, Pakistan) and against
the Urdu dictionary.
**Mode:** read-only audit. No existing file was modified to produce this document, and nothing was run in Godot.
**Line numbers** are from the working tree at the time of the audit and will drift if files change — re-grep before editing.
**Companion doc:** `docs/NOTES_REVIEW.md` covers the eight authored notes (`data/notes.json`) for story consistency.
This doc covers the *text plumbing* around them.

Severity used here:

| Level | Meaning |
|---|---|
| **Blocker** | Contradicts canon, or a player can read the wrong name / wrong objective in normal play. |
| **Major** | Whole UI surface silently stays English in Urdu mode, or a label is factually wrong. |
| **Minor** | Dead code, orphan keys, wording, or a fix with no runtime effect. |

---

## 0. How the text layer actually works (read this before fixing anything)

Four facts determine where a fix goes. Getting these wrong produces "fixes" that do nothing.

**0.1 Fallback is silent.**
`scripts/systems/i18n.gd:63` `t()` returns the English argument unchanged when `ui_lang() != "ur"` **or** when the
key is missing (`_translate()` has no entry). A missing Urdu value is therefore invisible in play — it looks like
English. That is why the gaps in §4 are not obvious from playing.

**0.2 Two failure modes.**

| Mode | Symptom | Fix |
|---|---|---|
| **A — key missing** | Code calls `I18N.t()` but the English string is not a key in `data/i18n_ur.json`. Silent English. | Add the key + Urdu value. |
| **B — not wrapped** | Code uses a raw Godot `Label`/`Button`/`Label3D` and never calls `I18N.t()`. English in every language. | Wrap in `I18N.t(...)`, or switch to `UI.label()`/`UI.button()`. |

The audit found both. Most of §4 is Mode A; §4.1 is both modes at once, and §4.2 / §4.6 are pure Mode B.

**0.3 `UI.label()` / `UI.button()` translate for you; raw nodes do not.**
`scripts/ui/chilla_ui.gd:93` (`l.text = I18N.t(text)`) and `:109` (`b.text = I18N.t(text)`) mean any text passed
through those helpers is already localised. Anything built as `Label.new()` / `Button.new()` with `.text = "..."`
is not. This single rule explains why `settings_menu.gd` is 95 % correct while `game_manager.gd` is ~0 % correct:
settings uses `UI.label`, the HUD builds raw Labels.

**0.4 Interact prompts are deliberately English at the point of storage.**
`scripts/player/player_controller.gd:1253` does `if prompt_text.begins_with("Pick up")` to trigger the pickup
animation, and `scripts/ui/mobile_controls.gd:381-389` matches English keywords (`hide`, `open`, `read`, `pick`)
to pick the touch button verb. **Do not "fix" prompts by wrapping them at the source** — that silently breaks
pickup feel and touch verbs. Translate at *display* time only (see §4.1).

**0.5 The Urdu file has drifted from its generator — this is the biggest systemic risk.**
`data/i18n_ur.json` is produced by `tools/build_i18n.py`, which builds one `STRINGS` dict and **overwrites the whole
file** (`tools/build_i18n.py:185-189`). Several keys that the current code needs exist **only** in the JSON artifact
and not in the generator, so re-running the tool deletes them:

| Key the code uses | In `data/i18n_ur.json` | In `tools/build_i18n.py` |
|---|---|---|
| `RADIO: KHABARNAMA — 8:42 PM` (`intro_director.gd:510`) | yes (line 373) | **no** |
| `Get out. The gate is out on the patio. …` (`captive_chapter.gd:331`) | yes (line 368) | **no** |
| `Follow Chacha inside.` (`story_quest_director.gd:626`) | yes (line 311) | **no** |
| `Check on Chacha. His room is across the upstairs hall.` (`:2072`) | yes (line 366) | **no** |
| `Look around the cellar. The box on the workbench.` (`:2488`) | yes (line 367) | **no** |
| All 8 authored notes (`notes.json`) — 16 keys | yes (lines 391-406) | **no** |

Meanwhile the generator still carries the **old** key `RADIO: ALL-INDIA NEWS BULLETIN - 8:42 PM` (line 141) that
nothing uses (note the hyphen; the artifact has an em dash — the two files disagree on the dash too).

**Consequence:** a routine `python tools/build_i18n.py` would regress the radio sting, five objectives and *all eight
notes* back to English without any error. Any fix in this document that touches `data/i18n_ur.json` must be applied to
**both** the generator and the artifact until the generator is made the single source of truth (or made to merge
notes.json). Treat this as fix-order item **P0**.

---

## 1. Summary of findings

| # | Category | Rows | Severity |
|---|---|---|---|
| 2 | Stale / non-canon names in player-facing text | 8 | 2 Blocker, 3 Major, 3 Minor |
| 3 | Objectives over 90 characters | 1 live (+1 orphan key) | Major |
| 4.1 | Interact prompts with no Urdu (~60 strings) | 8 representative | Blocker (systemic) |
| 4.2 | HUD labels + toasts, no Urdu (raw Labels) | 19 | Major |
| 4.3 | Act-3 whisper / ambient toasts, no Urdu | 16 | Major |
| 4.4 | Objectives & subtitles with no Urdu | 2 | Major |
| 4.5 | Lore note bodies + overlay titles, no Urdu | 11 + 9 | Major (decision needed) |
| 4.6 | Ending card, no Urdu | 12 | Minor |
| 4.7 | Menus: 1 key missing | 1 | Minor |
| 5 | Defects found while auditing (not translation) | 7 | 1 Blocker, 4 Major, 2 Minor |

Headline: **the Urdu UI is complete for menus and objectives but almost entirely missing for prompts, HUD and lore.**
A player who switches to Urdu gets Urdu menus, Urdu objectives and Urdu subtitles over an English HUD, English
interaction prompts and English readable notes. That is the single most visible language inconsistency in the build.

---

## 2. Stale and non-canon names

### 2.1 Player-facing — fix these

| # | file:line | Current text | Problem | Fix |
|---|---|---|---|---|
| 1 | `scripts/ui/ending_card.gd:388` | `"Young Ravi"` in `cast_pool` | Old protagonist name, drawn into the credits roll of every ending. **Blocker.** | `"Young Arham"` (and the role text stays). |
| 2 | `scripts/interactables/watch.gd:66` | `title.text = "RAVI'S WATCH"` | The watch is a hand-placed prop (placed at `house_builder.gd:858`) whose overlay title names the removed protagonist. **Blocker.** | `I18N.t("ARHAM'S WATCH")`; add key `"ARHAM'S WATCH": "ارحم کی گھڑی"`. Also rename the doc comment at `:3`, `:9` and the group comment at `house_builder.gd:858`. |
| 3 | `scripts/systems/scare_scheduler.gd:33` | whisper `"aarav."` | Goes through `Game.show_message()` → `I18N.t()` → displayed verbatim in the HUD. Old name, read by the player. **Major.** | `"arham."`, plus key `"arham.": "ارحم۔"`. |
| 4 | `scripts/systems/house_builder.gd:1481` | `cap.text = "ravi & p. — 1992"` | Diegetic handwriting on the hidden wedding photo — the clearest "who is this?" prop in the house, naming the removed protagonist. **Major.** | `"amma & abbu — 1992"` (Arham's parents; 1992 matches the birth year in `dialogue_database.gd:611`). Do not invent names. |
| 5 | `scripts/systems/house_builder.gd:4191`, `:4458` | `cap.text = "R & M\n1986"` | Same layer: initials of "Ravi & mother" on a faded photograph. **Major.** | `"1986"` alone, or re-letter once Nadeem's late wife has a canon name (currently undefined in `story.md`). Removing the initials is the safe fix. |
| 6 | `data/i18n_ur.json:160` | `"RADIO: ALL-INDIA NEWS BULLETIN — 8:42 PM"` | Orphan key: nothing in `scripts/` uses it (the code uses `RADIO: KHABARNAMA — 8:42 PM`). Contains the old "ALL-INDIA" broadcaster. **Minor** (no runtime effect) but it is a live landmine if anyone re-keys the radio line to the JSON spelling. | Delete from JSON **and** from `tools/build_i18n.py:141`. |
| 7 | `scripts/systems/story_details.gd:62-64` | `"aarav, age 8. the birthday. …"` ×3 | Dead constant — `PHOTO_CAPTIONS` is declared but never read (only `PHOTO_LABELS`/`PHOTO_TITLES` exist, and neither array is referenced outside this file). **Minor** (no runtime effect). Fix anyway so a future wiring doesn't ship it. | `"arham, age 8. the birthday. nothing is wrong yet."` etc. |
| 8 | `scripts/ui/ending_card.gd:386-388` | cast pool also lists `"Auntie Vasanthi"`, `"Inspector Daniel"`, `"Dr. Patel"` | Not in the four banned names, but South-Indian / Anglo names in a Gulshan Enclave, Karachi-set story. Reads as a leftover of the pre-v3 cast. **Minor.** | Replace with canon-safe roles: `"Dadi"`, `"Sub-Inspector Farhan Ali"`, `"The Postman"`, `"The Cat"`. |

Also stale in the same watch prop: `scripts/interactables/watch.gd:102` and `:148` hard-code the weekday `"WED"`,
and the full string `"WED — the watch stopped once, at 2:13"`. Wednesday is consistent with the radio ("missing
since Tuesday") but **conflicts with the guest ledger**, which already has a Thursday entry
(`data/notes.json:52`) while the night is still Wednesday. See `docs/NOTES_REVIEW.md` note 6 — the ledger is the
thing to change, not the watch.

### 2.2 Do **not** rename these — they are internal IDs, not text

Renaming them is a multi-hour refactor with no player-visible benefit and it will break audio lookup:

| Pattern | Where | Why it must stay |
|---|---|---|
| `aarav_*` dialogue keys | `data/i18n_ur.json:15-63`, `dialogue_database.gd` | Keyed to `stem_of(voice_file)` (`i18n.gd:125`). Renaming the key without renaming `assets/audio/voice*` mutes the line. |
| `for_aarav` tape id | `dialogue_database.gd` | Save-data / tape identifier. |
| `lore_ravi_*`, `lore_aarav_*` entry ids | `dialogue_database.gd:603, 1170, 1213, 1480, 3183, 3485, 3954, …` | Lookup ids used by `bookshelf.gd:8-14` and `house_builder.gd`. |
| `"ravi"` room key | `scripts/visual/light_artist.gd:41, 54` | Dictionary key for per-room light breathing; never rendered. |
| `RaviBed`, `RaviBedProp` node names | `house_builder.gd:1882-1885` | Used by `ravi_bed_pos` and the `ravi_bed` group. |

Rule of thumb: **if the string is a dict key, a group name, a node name or a file stem, leave it. If it is assigned
to `.text` or passed to a `show_*`/`set_objective`/`open_note` call, it is player-facing and must be canon.**

### 2.3 Names that are already clean

| Name | Hits in `scripts/**/*.gd` | Note |
|---|---|---|
| `Shanti` | 0 | Fully removed. |
| `Aarav` (capitalised, player-facing) | 0 | Only lowercase, in `scare_scheduler.gd:33` and `story_details.gd:62-64` (§2.1), plus internal `aarav_*` ids. |
| `Aarav` in `data/i18n_ur.json` strings map | 0 | Only `aarav_*` dialogue keys (internal, §2.2). |

Note: `locales/*.json` (fr/es/ja/zh) still ship `tape_for_aarav_title` with old renderings ("آراف", "アーラフ").
Those are non-English locale files, not the Urdu path, and are out of scope here — but they are the one remaining
player-visible "Aarav" in the repo.

---

## 3. Objectives over 90 characters

The objective label is `autowrap`ed (`story_quest_director.gd:3500`) inside a fixed-width panel
(`custom_minimum_size` at `:3553`) and **auto-fades after 5.5 s** (`set_objective` → `_show_objective(5.5)`, `:3571`).
At the default 14 px a 100-character objective is roughly three lines: it is still on screen when the fade starts,
so a slow reader loses the instruction before finishing it.

| # | file:line | Length | Current | Fix |
|---|---|---|---|---|
| 1 | `scripts/systems/captive_chapter.gd:331` | **106** | `Get out. The gate is out on the patio. It needs bolt cutters, a padlock key and a winch lever. Stay quiet.` | → `The gate is on the patio. It needs cutters, a padlock key and a winch lever. Stay quiet.` (**88**) and update the key in `data/i18n_ur.json:368` **and** `tools/build_i18n.py` (it is not in the generator). Urdu: `گیٹ آنگن میں ہے۔ اس کے لیے کٹر، تالے کی چابی اور چرخی کا لیور چاہیے۔ خاموش رہیں۔` |
| 2 | `data/i18n_ur.json:79` | 103 | `Find the three things the gate needs: bolt cutters, a padlock key and a winch lever. Do not make noise.` | **Orphan key** — no `set_objective` call uses this string (`grep "Find the three things" scripts/` → 0 hits). Delete it, or keep it if it is intended as the *new* short objective (it is still 103 chars, so it would not fix #1 either). |

All 41 `set_objective("…")` call sites in `scripts/` were measured, plus the `strings` map entries that look like
objectives. Two exceed 90 characters: the live one above and the orphan key. Everything else is comfortably under
the limit: the next longest live objectives are
`Shotgun: [2] raise / lower, Left Click fires. Two shells. He will get back up.` (78),
`The gate is chained, padlocked and its winch is missing a lever. I need all three.` (82) and
`The colony gate is chained shut. I need heavy bolt cutters to break through.` (76).

**Urdu expansion warning:** the 90-character budget is an *English* budget. Nastaliq at 14 px is set smaller than
Latin, so the Urdu line usually occupies fewer glyphs but more vertical space. When you shorten an objective, shorten
English and Urdu together and re-check the panel height, not just the character count.

---

## 4. Missing Urdu, by surface

### 4.1 Interact prompts — systemic (Mode B + Mode A)

The desktop prompt is rendered by `scripts/systems/game_manager.gd:3897`:

```gdscript
_prompt.text = text          # no I18N call anywhere in set_prompt()
```

`text` arrives from `player_controller.gd:1217` as `"[E] " + interactable.get_prompt()`, i.e. always the English
source. **Every interaction prompt in the game is English-only in Urdu mode**, and roughly 60 of those prompt strings
are also absent from `data/i18n_ur.json`, so adding a wrapper alone is not enough.

Representative rows (all missing from `data/i18n_ur.json`):

| # | file:line | Prompt string | Suggested Urdu |
|---|---|---|---|
| 1 | `scripts/interactables/note.gd:139-144` | `Read sticky`, `Read burned note`, `Read torn note`, `Read note`, **`Read`** | `چپکی نوٹ پڑھیں`, `جلتی نوٹ پڑھیں`, `پھٹی نوٹ پڑھیں`, `نوٹ پڑھیں`, `پڑھیں` |
| 2 | `scripts/interactables/bookshelf.gd:27, 33` | `Search Books`, `Empty Shelf` | `کتابیں تلاش کریں`, `خالی ریک` |
| 3 | `scripts/interactables/compass.gd:33` | `Use Compass` | `قطب نما استعمال کریں` |
| 4 | `scripts/interactables/watch.gd:22` | `Check Watch` | `گھڑی دیکھیں` |
| 5 | `scripts/interactables/bed.gd:34, 84` / `couch.gd:18, 43` / `dinner_chair.gd:16` | `Sleep`, `Sit`, `Sit Down` | `سو جائیں`, `بیٹھیں`, `بیٹھ جائیں` |
| 6 | `scripts/interactables/door_knocker.gd:11` / `doorbell.gd:16` | `Knock`, `Ring Bell` | `دستک دیں`, `گھنٹی بجائیں` |
| 7 | `scripts/interactables/house_door.gd:94-243` / `knocking_door.gd:74, 148` | `Front Door`, `Open Door`, `Close Door`, `Enter Code`, `Open Door (unlocked?)` | `سامنے کا دروازہ`, `دروازہ کھولیں`, `دروازہ بند کریں`, `کوڈ لکھیں`, `دروازہ کھولیں (کھلا ہے؟)` |
| 8 | `scripts/interactables/window.gd:11` | `Look Outside` | `باہر دیکھیں` |

Also missing: `Open Microwave`, `Place Food in Microwave`, `Close Microwave Door`, `Start Microwave`
(`story_quest_director.gd:1562-1566`) — `Heat the Leftovers` and `Take the Heated Food` *do* exist
(`data/i18n_ur.json:344-345`), so the microwave reads half-Urdu.

**Fix (two parts, in this order):**

1. **Display-side wrapper** in `game_manager.gd:3897` — localise the verb, keep the key glyph:

```gdscript
var shown := text
if shown.begins_with("[E] "):
    shown = "[E] " + I18N.t(shown.substr(4))
else:
    shown = I18N.t(shown)
_prompt.text = shown
```

   Do **not** move the translation into `player_controller._get_current_prompt()`:
   `mobile_controls._verb_for()` (`:381-389`) and `player_controller._try_interact()` (`:1253`) both match the
   English source on purpose.

2. **Add the keys** to `data/i18n_ur.json` *and* `tools/build_i18n.py` (see §0.5). The prompt vocabulary is small
   and closed — about 60 strings across `scripts/interactables/*.gd` (`grep 'prompt = "'`).

Watch out for `pickup_item.gd:16` (`prompt = "Pick up " + item_name`) and `tv_remote.gd:67`
(`prompt = "Use Remote: Switch to %s" % next_name`): both *concatenate* before display, so a plain key lookup will
never match. Either add the finished strings as keys, or restructure them to `I18N.tf("Pick up %s", [item_name])`.

### 4.2 HUD labels and toasts — Mode B (`game_manager.gd`)

All of these are raw `.text =` assignments and stay English in every language. Lines verified in the current file:

| # | file:line | String | Fix |
|---|---|---|---|
| 1 | `:517` | `"Nothing to interact with here."` | `show_message(I18N.t("Nothing to interact with here."), 1.0)` + key |
| 2 | `:1712`, `:2640` | `"Checkpoints reached: %d/4"` | `I18N.tf("Checkpoints reached: %d/4", [n])` + key `چوکیاں: %d/4` |
| 3 | `:1758-1760` | `"It's 3 AM. Halfway through."` / `"It's 4 AM. The walls feel closer."` / `"It's 5 AM. One more hour."` | wrap each in `I18N.t()` + 3 keys |
| 4 | `:2144` | `"Wrong code."` | wrap + key `غلط کوڈ۔` |
| 5 | `:2439` | `"Photo saved: %s"` | `I18N.tf("Photo saved: %s", [p.get_file()])` + key |
| 6 | `:2514` | `"It carried you back. Try again."` | wrap + key `وہ تمہیں واپس لے آیا۔ دوبارہ کوشش کرو۔` |
| 7 | `:2815` | `"CANCEL"` | `I18N.t("CANCEL")` + key |
| 8 | `:2911` | `"HELD"` | `I18N.t("HELD")` + key |
| 9 | `:3346` | `"[ HIDING ]"` | wrap + key |
| 10 | `:3379` | `"!  NEAR  !"` | wrap + key |
| 11 | `:3585`, `:3668` | `"ACHIEVEMENT UNLOCKED"` | wrap + key (the *achievement names/descriptions* in `achievement_manager.gd` are a separate, much larger gap) |
| 12 | `:3666` | `"ACHIEVEMENT — %s"` | `I18N.tf` + key |
| 13 | `:3731`, `:3751`, `:3753` | `"SAVED"`, `"SAVED TO SLOT %d"` | wrap + keys |
| 14 | `:5991` | `"STAMINA"` | wrap + key |
| 15 | `:6525`, `:6535` | `"Until next time, Arham."` / `"The house will be here when you're ready."` | wrap + keys — these are the session-end lines, seen every quit |
| 16 | `:6694` | `"HINT"` | wrap + key |
| 17 | `:7020`, `:7043`, `:7046` | `"NIGHT %d"`, `"FINAL NIGHT"`, `"%d NIGHTS REMAINING"` | `I18N.tf` + keys |
| 18 | `:5887` | `"MAP"` | wrap + key |
| 19 | `:6275`, `:6352`, `:6400` | `"ACHIEVEMENT UNLOCKED"`, `"RECENT UNLOCKS"`, `"(no unlocks yet)"` | wrap + keys |

Deliberately **excluded**: `:6154` `"DEBUG"` and `:6192` the debug overlay block — developer-only.
Also excluded: `:3284` `"100%"`, `:2843` `"NG+%d"`, `:6072` `"TIME 1.0x"` — numeric, no translation needed.

**Better fix than 19 individual wrappers:** add one helper next to `show_message()`
(`game_manager.gd:3853`) — `func _t(text: String) -> String: return I18N.t(text)` — and route HUD label writes
through it. `show_message()` already does this correctly at `:3863`; the labels simply bypass it.

### 4.3 Act-3 whispers and ambient sounds — Mode A (`scare_scheduler.gd`)

These arrays are displayed through `Game.show_message()` (`:387`, `:396`, `:402`, `:1420`), i.e. `I18N.t()` runs on
them, but **none of the sixteen strings is a key in `data/i18n_ur.json`**. The entire Act 3 "the house is talking to
you" layer is English-only in Urdu mode.

| file:line | Strings |
|---|---|
| `scare_scheduler.gd:32-39` | `aarav.` (see §2.1 #3), `you left the door open.`, `shh.`, `it's cold in here.`, `come sit down.`, `he waited.` |
| `scare_scheduler.gd:41-47` | `A door slams, upstairs.`, `Something small falls over in the kitchen. Then nothing.`, `The floorboard at the end of the hall creaks. Twice.`, `Rain starts against the windows. It wasn't supposed to rain.`, `The fridge hums louder for a moment, then stops.` |
| `scare_scheduler.gd:49-54` | `The humming is closer than it has ever been.`, `Every door you closed is open again.`, `He knows you're awake.`, `Your name, whispered from the wrong direction.` |
| `scare_scheduler.gd:402` | `Something whispers. Right behind your ear. Nothing there.` |

Note `:56-62` `brainrot_stingers` (`"skill issue"`, `"the math is mathing: you are NOT escaping"`) are internet
memes inside a period horror game — see §5.7. Translating them into Urdu would make the tonal clash louder, not
quieter; recommend cutting or gating them rather than translating.

**Fix:** add all of the above to `data/i18n_ur.json` + `tools/build_i18n.py`. Lowercase whisper keys must match
byte-for-byte, including the trailing period (`"shh."`, not `"shh"`).

### 4.4 Objectives and subtitles with no Urdu

| # | file:line | String | Fix |
|---|---|---|---|
| 1 | `scripts/systems/story_quest_director.gd:1554` | `set_objective("Put the food in the microwave: the one on the upper right of the counter.")` | Only live objective with **no key**. Add `"Put the food in the microwave: the one on the upper right of the counter.": "کھانا مائیکروویو میں رکھیں: کاؤنٹر کے اوپر دائیں طرف والا۔"` to JSON + generator. (73 chars — length is fine.) |
| 2 | `scripts/systems/story_quest_director.gd:2016` | `show_subtitle("Arham", "Nothing. The power is out. I need my torch first.", 3.0)` | Only plain subtitle with **no key**. Add `"Nothing. The power is out. I need my torch first.": "کچھ نہیں۔ بجلی گئی ہوئی ہے۔ پہلے مجھے اپنی ٹارچ چاہیے۔"` |

The remaining 40-odd `set_objective` literals and every `_say()` line are covered — `_say()` resolves Urdu by voice
stem (`i18n.gd:93`), so `captive_chapter`'s `uncle_abduct`, `aarav_wake_captive_v3`, `aarav_escape_success` and the
rest are all present. Objectives coverage was checked string-by-string against `strings`; only the two above miss.

### 4.5 Lore notes and note overlay titles — Major, needs a decision

Two different note systems exist:

**Authored notes (8, `data/notes.json`) are correct at runtime.** `authored_note.gd:13, 24` call
`I18N.t(title_en)` and `I18N.t(text_en)`, and both title and body keys are present in `data/i18n_ur.json:391-406`
(the `title_ur`/`text_ur` fields in `notes.json` are **not** read by any script — the English fields are the keys).
Works today, reverts to English on the next rebuild (§0.5).

**Important coupling:** because the English body *is* the key, every correction proposed in `docs/NOTES_REVIEW.md`
invalidates that note's Urdu. Apply the notes review, then update `data/i18n_ur.json:391-406` (and put the note keys
into `tools/build_i18n.py`), or the eight notes silently revert to English.

**Legacy lore notes are English-only.** These are placed in the world (`house_builder.gd:1219+`, `:3614-3862`) and
read through `Game.open_note()`, which wraps in `I18N.t()` — but their long bodies are not keys anywhere:

| # | Entry | Defined at | Shown by |
|---|---|---|---|
| 1 | `lore_ravi_journal` | `dialogue_database.gd:603` | `house_builder.gd:1226` (basement, under coal) |
| 2 | `lore_grandma_letter` | `:618` | `bookshelf.gd:9` |
| 3 | `lore_police_report` | `:629` | `bookshelf.gd:10` |
| 4 | `lore_photo_negative` | `:638` | `house_builder.gd:1283, 1451`; `bookshelf.gd:12` |
| 5 | `lore_call_log_48` | `:651` | `bookshelf.gd:13` |
| 6 | `story_diary` | `:669` | `house_builder.gd:3628` |
| 7 | `story_photograph` | `:700` | `house_builder.gd:3671` |
| 8 | `story_letter` | `:733` | `house_builder.gd:3724` |
| 9 | `story_newspaper` | `:789` | `house_builder.gd:3778` |
| 10 | `story_postcard` | `:840` | `house_builder.gd:3851` |
| 11 | `lore_ravi_wedding_never_happened` | `:1213` | `house_builder.gd:1443` (wedding photo) |

Their overlay **titles** are hard-coded English at the call sites and also untranslated:
`story_postcard.gd:14` `"POSTCARD — WISH YOU WERE HERE"`, `story_diary.gd:22` `"DIARY"`,
`story_letter.gd:19, 21` `"ENVELOPE"` / `"LETTER"`, `story_photograph.gd:31, 33` `"POLAROID"` / `"POLAROID — 1986"`,
`photo_negative.gd:17` `"NEGATIVE"`, `phone_book.gd:42` `"PHONE BOOK — 1987"`, `photo_album.gd:21` `"ALBUM — "`.

**Decision needed before doing the work:** these eleven texts run to several thousand words, and several of them
(`story_diary`, `lore_*_aarav_*`, `lore_1998_aarav_born`) still carry the *pre-v3* canon — Ravi as protagonist,
1998 birth, Bengali novel, a "Guest" mythology. Translating them into Urdu locks that old canon in and doubles the
cost of fixing it. **Recommend: cut or rewrite to v3 first, then translate.** Order matters — see §6.

If the decision is "keep them", the work is mechanical: add each `text` (and each title) as a key in
`tools/build_i18n.py` + `data/i18n_ur.json`, preferably by extending the generator to read `dialogue_database.gd`
the way it should read `notes.json`.

### 4.6 Ending card — Mode B (`ending_card.gd`)

Every string on the ending card is raw and untranslated: `:107` `"PLAY AGAIN?"`, `:113`
`"E = NEW NIGHT    ESC = RETURN TO TITLE"`, `:167-169` `"REPLAY ENDING"` / `"SHARE ENDING"` / `"OTHER ENDINGS"`,
`:232` `"COPIED TO CLIPBOARD"` / `"COPY FAILED"`, `:417` `"Procedural score generated in real time"`, `:419`
`"Built with %s %s"`, `:420` `"A one-room horror experiment"`, plus the whole `_build_credits_text()` block
(`:381-428`) and `"ENDING %s — %s"` at `:479`. The ending is the last thing a player sees; leaving it English
after 40 minutes of Urdu is the most noticeable break of the language promise.

**Fix:** wrap each in `I18N.t()` / `I18N.tf()` + add keys. Credits text can stay English by policy (proper nouns) —
but then say so explicitly in `docs/`, because right now it reads as an oversight.

`ending_card.gd:418` is separately **wrong content**, not just untranslated:
`"All SFX synthesised at runtime (no external samples)"`. The project ships external samples and voices
(see `docs/ASSET_LICENSES.md` / `docs/LICENSE_AUDIT.md`). **Major** — remove the line or correct it to name the
sources actually used.

`ending_card.gd:113` `"E = NEW NIGHT    ESC = RETURN TO TITLE"` is also **wrong on Android**, which is the primary
platform: there is no E and no ESC. Same problem for `intro_director.gd:767` `"ESC to skip"` — touch players see a
key they do not have, and `mobile_controls.gd` does not add a skip button. **Major** (see §5.5).

### 4.7 Menus — one missing key

| file:line | String | Fix |
|---|---|---|
| `scripts/ui/settings_menu.gd:376` | `b.text = I18N.t("PRESS A KEY...")` | Correctly wrapped, **key missing** → silent English. Add `"PRESS A KEY...": "کوئی کلید دبائیں…"`. |

That is the only menu gap: `settings_menu.gd` otherwise routes everything through `UI.label`/`UI.button`, which
translate automatically (§0.3).

---

## 5. Defects found while auditing (not translation gaps)

These surfaced because every string had to be traced to its display site. They are ordered by player impact.

**5.1 — Urdu leaks into English subtitles (Blocker).**
`scripts/systems/captive_chapter.gd:444` and `:509` pass an **already-translated** string into
`show_subtitle()`, which translates again:

```gdscript
sqd.show_subtitle("Arham", I18N.tf("%s.", [I18N.t(ITEM_NAMES[id])]), 2.5)          # :444
sqd.show_subtitle("Arham", I18N.tf("%s done. %d more.", [I18N.t(ITEM_NAMES[id]), left]), 3.0)  # :509
```

`i18n.gd:89-90` returns `text_en` untouched when the subtitle language is English — so with **English subtitles the
gate pickups display Urdu text** ("بولٹ کٹر۔"). This is the only place in the game where the language choice
inverts, and it happens during the Act 5 escape, the tensest moment.

**Fix:** branch on the language and use the raw path, which exists for exactly this:

```gdscript
var line := I18N.tf("%s done. %d more.", [I18N.t(ITEM_NAMES[id]), left])
if I18N.sub_lang() == "ur":
    sqd._show_subtitle_raw("Arham", line, 3.0)
else:
    sqd._show_subtitle_raw("Arham", "%s done. %d more." % [ITEM_NAMES[id], left], 3.0)
```

(Keep `show_subtitle()` for all English-source lines.)

**5.2 — Double translation (Minor).**
`captive_chapter.gd:447` `sqd.set_objective(I18N.t("Bring them to the gate on the patio."))` — `set_objective()`
already calls `I18N.t()` at `story_quest_director.gd:3565` (and its comment says so). Harmless today because
`t()` passes an Urdu string through unchanged, but it is a trap: the next person will assume objectives are
translated at the call site. **Fix:** drop the outer `I18N.t()`.

**5.3 — Compass overlay shows objectives that do not exist (Major).**
`scripts/interactables/compass.gd:58-68`:

```gdscript
return "BASEMENT — the fuse box" | "BASEMENT — restore the lights" | "BACKYARD — the car" | "UPSTAIRS — your room"
```

The compass *is* placed (entry hall side table, `house_builder.gd:852-856`) and its overlay is reachable. The groups
it points at do exist — `fuse_box` (`house_builder.gd:1933`) and `car` (`:2827`) are legacy props still built into the
v3 house — but the **labels describe a game that no longer exists**: there is no "restore the lights" act and no
car objective in the v3 act table (`data/story.md:37-43`). Worse, phases 3-4 point at the group `"bedroom"`
(`compass.gd:21-22`), which **no node registers** (`grep 'add_to_group("bedroom")'` → 0 hits), so
`_get_objective_position()` returns `Vector3.ZERO` and the needle points at the house origin for the whole second
half of the night.
**Fix:** delete the compass prop, or re-point it at the live objective from `story_quest_director`
(`_objective_source`) and wrap the label in `I18N.t()`. As shipped it is a signpost that leads nowhere.

**5.4 — Prompt-localisation trap (Major, latent).**
`player_controller.gd:1253` (`begins_with("Pick up")`) and `mobile_controls.gd:386-389` (English keyword match)
both depend on prompts being English. Any "improvement" that wraps `prompt = "…"` in `I18N.t()` at the source
breaks the pickup animation and the touch verb silently. Document this in-code (§4.1 has the safe pattern):
add a comment at `interactable.gd:19` stating that `prompt` is an **English source string** and must be localised at
display time only.

**5.5 — Keyboard-only labels on an Android-first game (Major).**
`intro_director.gd:767` `"ESC to skip"`, `ending_card.gd:113` `"E = NEW NIGHT    ESC = RETURN TO TITLE"`, and
`intro_director.gd:458` `"You have the wheel:  W / S  accelerate - brake     A / D  steer"` (written for a keyboard
in a scene the player may be playing with a gyro/touch layout). `mobile_controls.gd` supplies no skip affordance.
**Fix:** branch on `OS.has_feature("mobile")` (or `mobile_controls.visible`) and show touch wording — `TAP TO SKIP`,
`NEW NIGHT` / `TITLE` — with Urdu equivalents.

**5.6 — `intro_director.gd:458` and `:767` need Urdu values (Mode A / Mode B).**
`:458` is wrapped (`I18N.t`) but the key does not exist → English. `:767` is not wrapped at all. Add:
`"You have the wheel:  W / S  accelerate - brake     A / D  steer": "گاڑی آپ کے ہاتھ میں ہے:  W / S  رفتار - بریک     A / D  اسٹیئرنگ"`
and `"ESC to skip": "چھوڑنے کے لیے ESC"` (or the touch wording from §5.5).

**5.7 — Tonal outlier in the whisper pool (Minor).**
`scare_scheduler.gd:56-62` `brainrot_stingers`: `"he's just standing there... MENACINGLY"`, `"bro thought it was
locked"`, `"skill issue"`, `"dinner's getting cold (again)"`. Every other string in the game is restrained
Chilla's-Art horror. These read as debug/streamer jokes and will land in the middle of an Urdu playthrough as
untranslatable English. Recommend gating them behind a `dev_` flag or removing them before localisation.

---

## 6. Fix order

Do these in order; later steps assume earlier ones.

**P0 — stop the bleeding (30 min, no gameplay risk)**
1. Add the drifted keys listed in §0.5 to `tools/build_i18n.py`, and delete the stale `ALL-INDIA` key from it, so that
   the generator and `data/i18n_ur.json` agree. Until this is done, every Urdu edit below is one rebuild away from
   being deleted.
2. Add the missing keys from §4.4 (2), §4.7 (1) — the smallest set with the largest visible effect.
3. Fix the two Blockers in §2.1 (`Young Ravi`, `RAVI'S WATCH`) — these are one-line text edits.

**P1 — make the Urdu promise true (half a day)**
4. §4.1 prompt wrapper + prompt keys (~60 strings). Verify `pickup_item.gd` and `tv_remote.gd` concatenation cases.
5. §4.2 HUD helper + 19 label rows.
6. §4.3 whisper/ambient keys (16).
7. §5.1 subtitle leak, §5.2 double translate. Re-test Act 5 with subtitles=English and subtitles=Urdu.

**P2 — decide, then do**
8. §4.5 lore: decide cut-vs-keep. **Rewrite to v3 canon first, translate second.** Cross-check against
   `docs/NOTES_REVIEW.md` blockers (the "old house" note and the ledger contradiction touch the same props).
9. §4.6 ending card (+ §5.5 touch wording), §5.3 compass, §5.7 stingers.
10. Asset-side names: `cap.text` changes in §2.1 #4-5, and the `locales/*.json` `tape_for_aarav_title` leftovers.

**Verification pass after each step:** set UI language = Urdu, subtitles = Urdu, voice = English, and walk
Act 1 → Act 5. Then repeat with subtitles = **English** (this is the pass that catches §5.1-style inversions).
Check the first 60 seconds, the mic objective, the Act 3 whispers, each interactable prompt, the gate pickups,
and the ending card.

---

## 7. Sign-off checklist

- [ ] `python tools/build_i18n.py` run **after** all JSON edits, and `git diff data/i18n_ur.json` reviewed — proves
      nothing still lives only in the artifact.
- [ ] `grep -rn '"ravi\|"aarav\|Ravi\|Aarav\|ALL-INDIA' scripts/` returns only the internal IDs listed in §2.2.
- [ ] No player-facing string exceeds 90 characters outside numeric/HUD labels (§3).
- [ ] Every `set_objective(` literal resolves to a `strings` key in `data/i18n_ur.json`.
- [ ] Every `show_subtitle(` with an English literal resolves to a key **or** is routed through `_show_subtitle_raw`.
- [ ] Every `.text = "…"` in `scripts/ui/` and `scripts/systems/game_manager.gd` is either wrapped in `I18N.t()` or
      is debug-only (list the debug exemptions in a comment).
- [ ] English-subtitle playthrough shows **zero** Urdu glyphs (guards §5.1).
- [ ] Android build shows no keyboard-only instruction (§5.5).
- [ ] `docs/NOTES_REVIEW.md` corrections to `data/notes.json` are followed by a rebuild — note text is keyed by
      its own English body, so any rewording silently reverts that note to English.
