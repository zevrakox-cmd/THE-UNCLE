# STORY_REVIEW — The Uncle

Scope: `data/story.md` (story bible v3) checked against the English lines in
`scripts/systems/story_quest_director.gd` and `scripts/systems/captive_chapter.gd`.
No source files were edited.

How to read it: every entry gives `file:line`, the problem, and a rewritten line under 90 characters
(the subtitle budget). Character counts include spaces. Line numbers are from the current files.

---

## 1. Plot holes and bible contradictions

### 1.1 The shotgun is not in the story bible
- `scripts/systems/story_quest_director.gd:2535` and `:2536`
- **Problem:** The bible's Act 4 is the box and the blow; Act 5 is the captive house. There is no
  shotgun anywhere in the bible. "It will not kill him... but it might stop him" and the
  control-tutorial objective "Shotgun: [2] raise / lower, Left Click fires..." are gamey and break
  the Chilla's Art tone. The interactable is actually dead code (never enabled), so the line can
  never play — but if a save or old build enables it, the player finds a weapon and then loses it
  off-screen on abduction (`captive_chapter.gd:129-134` sets `has_shotgun = false` and frees the
  gun system with no narrative reason).
- **Rewrite (2535):** `His shotgun. Two shells. It might stop him.`
- **Rewrite (2536):** `Take the shotgun. Two shells.`
- **Better:** cut the shotgun and its interactable; the bible's cellar is a place of objects, not weapons.

### 1.2 "the boy from the news" — the news never said a boy
- `scripts/systems/story_quest_director.gd:2496`
- **Problem:** The radio and the TV only ever say "two residents". The bible says the schoolboy is
  identified by the school ID object, not by the news. Arham could not know it is "the boy from the
  news".
- **Rewrite:** `Shoes. A school ID card.`

### 1.3 "So that is where he keeps them" — explains the reveal
- `scripts/systems/story_quest_director.gd:2444`
- **Problem:** The bible says the box is the reveal; nothing is explained. Arham deducing "that is
  where he keeps them" before he has seen the box spoils the Act 4 reveal.
- **Rewrite:** `A brass key. It says Cellar.`

### 1.4 The officer spells out the suspicion
- `scripts/systems/story_quest_director.gd:1689`
- **Problem:** The bible says the half-question "Is he with you right now?" is the first crack; the
  officer should stay ambiguous. "Keep the doors deadbolted... Not your uncle. Us." tells the player
  exactly what to think. (Also 149 characters — see §4.)
- **Rewrite:** `Nadeem. Yes. Is he with you right now? ... Never mind. Keep the doors locked.`

### 1.5 The "house makes sounds" line is changed
- `scripts/systems/story_quest_director.gd:1785`
- **Problem:** The bible quotes "the house makes sounds when it is hungry". The code adds "when the
  weather turns", diluting the line. (Also 129 characters — see §4.)
- **Rewrite:** `I don't sleep much. The house makes sounds when it is hungry. Go to bed, Arham.`

### 1.6 The TV news "third report" is a loose end
- `scripts/systems/story_quest_director.gd:1249`
- **Problem:** The bible says two residents are missing. The TV adds "A third report was filed this
  evening", but the cellar box only holds two victims' belongings (school ID, bangle/bus pass).
  The third missing person is never addressed.
- **Rewrite:** `Two residents have been missing since Tuesday.`
  (or keep the third report and add a third object to the box)

### 1.7 The ending A card drops the bible's last line
- `scripts/systems/story_quest_director.gd:4003`
- **Problem:** The bible's result card is "You survived. Nobody is waiting for you any more. Family
  stays — and you left." The code omits the final sentence, which is the point of the ending.
- **Rewrite:** `You survived. Nobody is waiting for you any more. Family stays — and you left.`

### 1.8 The fallback "colony gate" route teleports the player
- `scripts/systems/captive_chapter.gd:382-389` (objective at `:387`);
  `scripts/systems/story_quest_director.gd:2520`, `:2559`
- **Problem:** If the captive-house layout fails, `_fallback_to_gate()` moves the player from the
  abandoned house (400 units east of the colony) back to the colony gate and sets "The colony gate
  is chained. Run to it and cut the chain." That contradicts the geography and the bible's Act 5,
  where the gate belongs to the other house. The player also loses the captive-house objectives and
  the chase.
- **Rewrite (if the fallback must stay):** `The gate is chained. Cut it.`
- **Better:** delete the fallback and always run the captive chapter, or make the fallback use the
  captive gate.

### 1.9 The "door appears" route is a second abduction
- `scripts/systems/captive_chapter.gd:200-201`
- **Problem:** The bible has one abduction: the blow from behind in the cellar. The legacy
  `begin_door_appears()` route has a door appear in the cellar wall and a different grab. It is
  currently unreachable (the bolt-cutters interactable that triggers it is never enabled), but an
  old save could restore it, and the objective "A door has appeared in the cellar wall." is
  quest-log language.
- **Rewrite:** `A door. In the cellar wall.`
- **Better:** cut the route.

### 1.10 Arham's lines are voiced
- `scripts/systems/story_quest_director.gd:617, 921, 1688, 1690, 1424, ...`
- **Problem:** The bible says "Arham's inner lines are subtitles (no voice needed, like the
  reference). Chacha, the police and the TV keep their recorded voices." The code plays
  `aarav_*.wav` voice files for Arham. This is a production contradiction, not a text error.
- **Fix:** mute Arham's voice files (keep the subtitles) or update the bible. No line rewrite.

---

## 2. Objectives that don't say where to go

### 2.1 "Check on Chacha."
- `scripts/systems/story_quest_director.gd:2069`
- **Problem:** The player is upstairs in the dark; the objective does not say which room. The uncle's
  room interactable is enabled, but the player can wander the landing.
- **Rewrite:** `Chacha's room. End of the hall.`

### 2.2 "Look around the cellar."
- `scripts/systems/story_quest_director.gd:2485`
- **Problem:** The cellar is dark and the box is the point; "look around" does not say what to do.
  The box prompt ("Look in the Box") is the only interactable.
- **Rewrite:** `Look in the box on the workbench.`

### 2.3 "Get out. The gate needs bolt cutters, a padlock key and a winch lever. Stay quiet."
- `scripts/systems/captive_chapter.gd:316`
- **Problem:** The player wakes in a strange three-storey house; the objective never says where the
  gate is. The later objective (`:432`) does say "the gate on the patio", but only after the first
  pickup.
- **Rewrite:** `Find bolt cutters, a padlock key, a winch lever. The gate is on the patio.`

### 2.4 "Stand up when you are done. [E]"
- `scripts/systems/story_quest_director.gd:956`
- **Problem:** "[E]" is a control hint inside an objective; the bible says objectives are plain, in
  Arham's head. The chair already has an interact prompt.
- **Rewrite:** `Stand up.`

### 2.5 "Resting for the night..."
- `scripts/systems/story_quest_director.gd:1814`
- **Problem:** This is a status message, not a goal. It reads like quest-log text.
- **Rewrite:** `Sleep.`

### 2.6 "Items: %d / 3. Bring them to the gate on the patio."
- `scripts/systems/captive_chapter.gd:432`
- **Problem:** "Items: 1 / 3" is quest-log language; the bible says never quest-log language.
- **Rewrite:** `%s. The gate is on the patio.` (e.g. `Bolt cutters. The gate is on the patio.`)

### 2.7 "A door has appeared in the cellar wall."
- `scripts/systems/captive_chapter.gd:201`
- **Problem:** Announcement/quest-log phrasing; also part of the legacy route (§1.9).
- **Rewrite:** `A door. In the cellar wall.`

---

## 3. Where the player can get lost

### 3.1 Upstairs, Act 3 — no room in the objective
- `scripts/systems/story_quest_director.gd:2069`
- The player is in an unfamiliar upstairs landing in the dark. "Check on Chacha." does not say which
  room; the uncle's room is at the end of the hall. See §2.1.
- **Rewrite:** `Chacha's room. End of the hall.`

### 3.2 The cellar — no target in the objective
- `scripts/systems/story_quest_director.gd:2485`
- "Look around the cellar." leaves the player searching a dark room; the box on the workbench is the
  only thing that matters. See §2.2.
- **Rewrite:** `Look in the box on the workbench.`

### 3.3 The captive house — no gate location in the first objective
- `scripts/systems/captive_chapter.gd:316`
- The house has three storeys plus a basement; the gate is on the patio. The player can search for
  the gate instead of the items. See §2.3.
- **Rewrite:** `Find bolt cutters, a padlock key, a winch lever. The gate is on the patio.`

### 3.4 The fallback teleport
- `scripts/systems/captive_chapter.gd:382-389`
- The player is moved from the captive house to the colony gate with no transition. See §1.8.
- **Rewrite:** `The gate is chained. Cut it.` (and fix the teleport)

### 3.5 The legacy door route
- `scripts/systems/captive_chapter.gd:200-201`
- If an old save restores it, the player is pulled into a different cellar route with its own
  objective. See §1.9.
- **Rewrite:** `A door. In the cellar wall.` (and cut the route)

---

## 4. Subtitles over 90 characters

All counts include spaces. The subtitle box wraps, but the bible's style is one short line; these
all run to two or three lines.

| File:line | Chars | Current line (abridged) | Rewrite (under 90) |
|---|---|---|---|
| `story_quest_director.gd:616` | 96 | Arham. You came. ... Leave the bag by the door. | `Arham. You came. You look so much like your father. Come in, come in.` (69) |
| `story_quest_director.gd:617` | 103 | Sorry I'm late, Chacha. ... hard to find. | `Sorry I'm late, Chacha. Every street looks the same in the dark.` (60) |
| `story_quest_director.gd:920` | 101 | Eat. Eat, beta. ... worries too much. | `Eat, beta. You're thin. Your mother called last Sunday. She worries too much.` (76) |
| `story_quest_director.gd:924` | 93 | Good. Good. ... in this house. | `The mutton is from the cold room. Dadi's recipe. Nothing is wasted in this house.` (81) |
| `story_quest_director.gd:926` | 105 | It is quiet on Briar Lane. ... where they belong. | `It is quiet on Briar Lane. Nobody asks questions. People should stay where they belong.` (87) |
| `story_quest_director.gd:927` | 121 | Take your time. ... sleeps well here. | `Take your time. Your room is ready upstairs. Everyone sleeps well here.` (70) |
| `story_quest_director.gd:1249` | ~210 | City Police advise ... come forward. | `Two residents have been missing since Tuesday. A third report was filed this evening.` (83) |
| `story_quest_director.gd:1250` | 95 | Missing. People go missing ... or they don't. | `Missing. People go missing everywhere. They always come back... or they don't.` (76) |
| `story_quest_director.gd:1251` | 128 | I'm going up. ... It talks. | `I'm going up. Lock the front door. Whatever you hear... the house is old. It talks.` (83) |
| `story_quest_director.gd:1424` | 100 | Half past eleven. ... then sleep. | `Half past eleven. I barely touched the meat. It tasted sweet. Something from the fridge.` (85) |
| `story_quest_director.gd:1687` | 108 | We are going house to house ... Anything at all? | `We are going house to house on Briar Lane. Heard anything strange?` (72) |
| `story_quest_director.gd:1689` | 149 | Nadeem. Yes. ... Not your uncle. Us. | `Nadeem. Yes. Is he with you right now? ... Never mind. Keep the doors locked.` (76) |
| `story_quest_director.gd:1785` | 129 | I don't sleep much. ... in the dark. | `I don't sleep much. The house makes sounds when it is hungry. Go to bed, Arham.` (79) |
| `story_quest_director.gd:2066` | 90 | There is someone standing ... at the house. | `There is someone at the gate. In the rain. Not moving. Just looking at the house.` (77) |
| `story_quest_director.gd:2535` | 102 | His shotgun. ... stop him. | `His shotgun. Two shells. It might stop him.` (45) |

---

## 5. Moments that explain too much

### 5.1 "So that is where he keeps them."
- `scripts/systems/story_quest_director.gd:2444`
- See §1.3. **Rewrite:** `A brass key. It says Cellar.`

### 5.2 "the boy from the news"
- `scripts/systems/story_quest_director.gd:2496`
- See §1.2. **Rewrite:** `Shoes. A school ID card.`

### 5.3 "All of them."
- `scripts/systems/story_quest_director.gd:2497`
- **Problem:** The line concludes the reveal for the player. The bible says every reveal is an object.
  "A woman's bangle. A bus pass." is enough.
- **Rewrite:** `A woman's bangle. A bus pass.`

### 5.4 "It will not kill him... but it might stop him." / "He will get back up."
- `scripts/systems/story_quest_director.gd:2535`, `:2536`
- See §1.1. **Rewrite:** `His shotgun. Two shells. It might stop him.` / `Take the shotgun. Two shells.`

### 5.5 "The gate is chained, padlocked and its winch is missing a lever. I need all three."
- `scripts/systems/captive_chapter.gd:498`
- **Problem:** The player can see the gate; Arham narrating its three problems is quest-log prose.
- **Rewrite:** `Chained, padlocked, no lever. All three.`

### 5.6 "That is blood. Someone was dragged through here. Toward the garden."
- `scripts/systems/story_quest_director.gd:2291`
- **Problem:** The player is looking at the drag trail; the line states the obvious. The bible says
  every reveal is an object.
- **Rewrite:** `Blood. Dragged toward the garden.`

### 5.7 "Holding breath inside the closet..." / "Stepping out..."
- `scripts/systems/story_quest_director.gd:2316`, `:2320`
- **Problem:** Status text, not inner monologue. It tells the player what they just did.
- **Rewrite:** `Quiet. Quiet.` / `Out. Slowly.`

### 5.8 "The latch is loose. I can fit through. Quietly. Don't make a sound."
- `scripts/systems/story_quest_director.gd:2173`
- **Problem:** Arham instructing himself breaks the inner-monologue distance; the player is already
  climbing out. (70 characters, so it fits.)
- **Rewrite:** `The latch is loose. I can fit through.`

### 5.9 "It tasted sweet."
- `scripts/systems/story_quest_director.gd:1424`
- **Problem:** An unexplained detail. If the meat is drugged or worse, the bible never pays it off;
  if it is nothing, it is a red herring. Either way it is a loose end. The §4 rewrite keeps it;
  consider cutting it instead: `Half past eleven. I barely touched the meat. Something from the fridge.` (68)

---

## 6. Style violations

### 6.1 Exclamation mark in Arham's line
- `scripts/systems/story_quest_director.gd:1782`
- **Problem:** The bible says "Never: ... exclamation marks in Arham's lines." "Chacha?!" has one.
- **Rewrite:** `Chacha? You scared me. I thought you were asleep.`

### 6.2 Quest-log language
- `scripts/systems/captive_chapter.gd:429`, `:432`, `:494`
- **Problem:** "(1 / 3)", "Items: 1 / 3", "%s done. %d more." are counters, not inner monologue.
- **Rewrite:** `%s. The gate is on the patio.` / `%s. %d more.`

### 6.3 Control hints in objectives
- `scripts/systems/story_quest_director.gd:956` ("[E]"), `:2536` ("[2] raise / lower, Left Click fires")
- See §2.4 and §1.1.

### 6.4 Dry joke / tonal wobble
- `scripts/systems/story_quest_director.gd:1005` — "Thank you, Chacha. That was... a lot of meat."
- **Problem:** The bible says no jokes. This is a dry one-liner; it undercuts the warmth-turned-wrong
  tone. Consider cutting it or replacing it with a quieter beat.
- **Rewrite:** `Thank you, Chacha.`
