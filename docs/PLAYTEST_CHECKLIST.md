# THE UNCLE — first full playthrough checklist

Prepared 2026-11-12 for developer ABDUL MUEED LASHARY. Story v3: Arham, Chacha Nadeem, 12 Briar Lane, Gulshan Enclave.

**Spoilers below. These are expected behaviours, not verified results.** Roadmap M1 is complete only after the developer finishes both endings without a blocker. Do one uninterrupted Ending A run first, then a separate Ending B run. Target duration is 30–40 minutes; record the actual time rather than assuming it meets that target.

## Before starting

Date: __________  Build/version: __________  Device/OS: __________
Language (menus / voices / subtitles): __________ / __________ / __________
Difficulty: __________  Headphones/speakers: __________  Start/end time: __________ / __________

- [ ] Start New Game from the title screen, not a debug scene. Avoid resetting or replacing existing saves just to test.
- [ ] Use normal player inputs, not teleports or a harness. Check the Controls tab for the current bindings.
- [ ] Record elapsed time, objective, last action and a screenshot/video for anything stuck or wrong.
- [ ] Let dialogue and camera cuts finish before deciding a step is stuck. Note waits that feel unnecessarily long.

For each entry, tick **Worked** or **Stuck**. Tick **Felt wrong** as well if it works mechanically but is confusing, awkward, unfair or unconvincing. Leave untouched entries blank; that means not checked, not passed.

## Intro — before the story-stage enum

### Drive and arrival

Start New Game, choose the difficulty and confirm entry. See the night road, wagon and arrival at the colony. Hear the radio report about missing Gulshan Enclave residents; names must not revert to Aarav/Shanti Enclave. On PC, try the displayed accelerate/brake and steering controls. If left idle, the drive should still progress, park and hand over to the porch. Check any black-screen/loading text is readable and does not leave the game stuck. Record whether you watched or skipped the intro.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

## Act 1 — arrival and dinner

### 0 — PORCH_APPROACH

Objective: **“Knock on Chacha's door.”** Walk from the spawn/driveway to the porch. The route and front door should be identifiable in the dark; the knock prompt should appear when aimed at the door within reach. Movement/look should already work.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 1 — PORCH_KNOCK

Interact with the front door. Hear Arham announce himself and Chacha answer “Coming... one moment, beta.” The door opens; Chacha greets Arham and refers to their father. No need to repeatedly spam Interact to advance the conversation.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 2 — ENTER_HOUSE

Objective: **“Follow Chacha inside.”** Enter past Chacha without getting caught on the doorway or their body. Hear the invitation to dinner: “I cooked for two... I always cook for two.” The next objective should lead to the table.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 3 — WAIT_FOR_DINNER_SEATING

Objective: **“Sit at the table.”** Find the dinner chair and use its sit prompt. The camera settles into a sensible seated view of the table/Chacha. No chair collision, hovering, clipping through the table or lost controls after the transition.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 4 — DINNER_TABLE

Objective: **“Eat.”** Let the dinner sequence play. Hear Chacha talk about Arham's mother, Dadi's recipe, the cold room and people staying where they belong. Subtitles should be readable and not vanish before the spoken line ends. Observe whether the scene feels warm but unsettling rather than a chase or random scare.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 5 — DINNER_FINISHED

Objective: **“Stand up when you are done.”** Use Interact to leave the chair. Standing should return control and place Arham in free floor space. **On Android, this must be possible without a keyboard even though the player is seated.**

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 6 — TV_EVENING

Objective: **“Go to the living room.”** Follow the living-room transition and let the TV sequence finish. See Chacha/the TV, hear the news warning residents to lock their doors and the report of missing people, then Chacha's response. Camera cuts should not strand the player or obscure the TV indefinitely.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 7 — UNCLE_BEDTIME

A short scripted bridge, with no objective for part of it. Hear Chacha go upstairs, ask Arham to lock the front door and warn that the old house “talks.” The cut must complete and the kitchen-hunger objective must appear; a blank objective alone is not a failure during a cut.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

## Act 2 — food, the knock and sleep

### 8 — KITCHEN_HUNGER

Objective: **“Find something to eat in the kitchen.”** Hear Arham mention half past eleven and the sweet-tasting meat. Find the fridge; open it and take the leftovers. See a readable food/appliance prompt and hear the fridge door/hum. The instruction becomes **“Heat it in the microwave.”** Use the microwave prompts to open it, place food, close it and start it as offered. The food must not duplicate or disappear before heating starts.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 9 — OVEN_COOKING

Despite the internal name, this is the microwave. Objective: **“Wait for the food.”** Hear its running sound; the police knock follows while it cooks. The scene should progress without needing to find an unrelated oven dial. Note any prompt that contradicts the physical appliance.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 10 — POLICE_ENCOUNTER

Objective changes from **“Someone is outside...”** to **“Someone is knocking. Answer the door.”** Answer when the door prompt becomes available. See Sub-Inspector Farhan Ali and hear the house-to-house enquiry, “Is he with you right now?” and the warning to call the precinct. Let the officer finish and depart; the next instruction is **“Lock the deadbolt.”**

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 11 — DOOR_LOCKED

Use the front-door deadbolt prompt. Hear the latch/lock and Arham reflect on the officer's question. The microwave should finish with a beep and **“The food is ready.”** Return to it; its heated-food prompt must be usable, not permanently stuck in the cooking state.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 12 — OVEN_RETRIEVED

Take the heated food. Objective: **“Go up to bed.”** The container leaves the microwave appropriately and the stairs are usable. No leftover police prompt should stop the night from progressing.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 13 — UPSTAIRS_STARTLE

See Chacha standing in the dark upstairs hall. Hear Arham's surprise and Chacha's reply about the hungry house. One authored startle, not repeated every time the player crosses the trigger. Objective becomes **“Go to sleep.”** Controls return after the exchange.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 14 — PLAYER_SLEEP

Find the guest bed and use **“Lie Down and Sleep.”** Objective: **“Resting for the night...”** Let the sleep/fade/wake sequence finish. Expect a deliberate time cut, not an interactive blank screen that never ends.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

## Act 3 — blackout and escape into the garden

### 15 — BLACKOUT_WAKE (also BLACKOUT_ACTIVE)

Wake in the dark guest room with the power out and rain audible. Objective: **“Find the torch. Bedside table.”** The bedside pickup must be discoverable before the torch is owned. Darkness should feel threatening without making the mandatory pickup impossible to locate.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 16 — FLASHLIGHT_ACQUIRED

Pick up the torch, then test on/off. Objective: **“Try the light switch.”** The switch clicks but does not restore the power; hear that the colony is out. The next objective is **“Look outside.”** No ghost pickup or inaccessible switch target.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### Window reveal — between stages 16 and 17

Use the upstairs front-window prompt. See a still man at the gate in the rain, hear Arham describe them, then the figure is gone on the subsequent view. The reveal is readable at normal phone size and the camera gives control back. No chase is expected here in story v3.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 17 — CHECK_UNCLE_ROOM

Objective: **“Check on Chacha. His room is across the upstairs hall.”** Use the room prompt; discover the cold, empty bed and dusty slippers. Take the brass key from the desk: its tag says Cellar, and the pickup/objective must acknowledge it. A downstairs crash can occur soon after checking the room; do not leave without the key. Record any confusing overlap of crash, key dialogue and objectives. The story bible calls for a key-area startle; note whether it is present rather than assuming it fired.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 18 — DOWNSTAIRS_CRASH

Hear the heavy crash and Arham react. Objective: **“Downstairs. The front door.”** Descend the stairs normally with the torch. This route must remain readable and collision-free, without an unexpected chase before the cellar.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 19 — FRONT_DOOR_CHAINED

Try the front door. It is chained from outside; hear Arham realise Chacha locked them in. Objective: **“Another way out. The kitchen window.”** Do not spend the night trying to unlock the earlier deadbolt: the window route must now be actionable.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 20 — KITCHEN_WINDOW_ESCAPE

Use **“Unlatch Kitchen Window.”** Hear that the latch is loose and Arham can fit through. The transition puts the player safely outside, restores movement and keeps the torch/key. No permanent camera lock or landing below the ground.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 21 — STEALTH_SURVIVAL

Objective: **“Follow the trail into the garden.”** Follow the blood trail to the cellar stairwell behind the house. Look for the still figure at the back fence and their disappearance on look-back. Despite the enum name, story v3 reserves the actual hunt/chase for the captive house; report any earlier repeated catches. The stairs and padlocked door must be findable in rain/darkness.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

## Act 4 — cellar and the blow

### 22 — CELLAR_EXPLORATION

Use **“Unlock the Cellar Door”** with the brass key. Hear the unlock/latch; see the door open and descend into the brick cellar with its bulb. Objective: **“Look around the cellar. The box on the workbench.”** The door and stairs must not trap or drop Arham through the floor.

Use **“Look in the Box.”** Hear/read about a boy's shoes/ID, a woman's bangle/bus pass from Gulshan Enclave, and Arham's own photo from Mum's album. Then silence, a stair creak and Chacha's stick/blow followed by black. Let the full sequence play: the camera, fade and mandatory transition must finish without another input device.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### 23 / 24 — retained alternate stages, not the normal v3 route

The enum still contains **BOLT_CUTTERS_FOUND (23)** and **ESCAPE_GATE_UNLOCKED (24)** for an older cellar/colony-gate branch. Do not force these during the first v3 playthrough. The expected main route goes from the box/blow to stage 26. If a strange cellar door or colony-gate-cutting objective appears instead, record exactly what caused it and give the evidence to Claude before calling the intended route complete.

- Stage 23, if actually reached: expect cutters acquired and an actionable next route, not a dead objective.
  - [ ] Worked  - [ ] Stuck  - [ ] Felt wrong  - [ ] Not reached (normal v3 route)
  Notes: ______________________________________________________________
- Stage 24, if actually reached: expect the physical gate to open and **“Run.”** to lead to an ending.
  - [ ] Worked  - [ ] Stuck  - [ ] Felt wrong  - [ ] Not reached (normal v3 route)
  Notes: ______________________________________________________________

## Act 5 — the other house

### 26 — CAPTIVE_ESCAPE: waking and the hunt

Wake in the abandoned family house. Objective: **“Get out. The gate is out on the patio. It needs bolt cutters, a padlock key and a winch lever. Stay quiet.”** Movement and torch return after the wake. This is where Chacha/the stalker hunts. Hear footsteps/approach cues with enough warning to react; record distance and elapsed time for any apparent instant catch, silent grab, wall penetration or impossible escape.

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### Stage 26: collect all three items

Find each item by walking normally, not jumping through walls or using the mouse outside the game. Pickup prompts identify the item. The picked-up object disappears and progress is acknowledged; later instructions lead to the patio gate. A catch must not strand a remaining item behind an inaccessible prop.

- Bolt cutters: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
  Notes: ______________________________________________________________
- Padlock key: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
  Notes: ______________________________________________________________
- Winch lever: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
  Notes: ______________________________________________________________

### Stage 26: hiding and retry

Find a closet/hiding prompt; enter and then leave with Interact. The stalker should not catch Arham through a hiding spot while hidden. Escape the closet without getting stuck or losing look/movement. For the first two captive catches, see **CAUGHT**, recover in the room and regain controls with a head start; record item/progress state before and after. On the second catch, the warning is **“Once more and he will not let you go.”**

- Hiding/exit: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
  Notes: ______________________________________________________________
- First catch/retry: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
  Notes: ______________________________________________________________
- Second catch/retry: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
  Notes: ______________________________________________________________

## Endings — stage 25, GAME_COMPLETED

### Ending A — THE ONE WHO LEFT

On a run with fewer than three captive catches, bring all three items to the patio gate. Interact as prompted until each lock/mechanism is dealt with; the remaining-needed count must reduce correctly. The physical gate opens. **“Run.”** means cross through the opening to the outside; opening it alone is not the end.

Expect text on black, one line at a time: the road/streetlights, police finding the empty cellar/box and absent Chacha, the call to Mum, “Then she asked who was calling,” the missing album photo, and the single plate. Result card: **“ENDING A — THE ONE WHO LEFT”**, **“You survived. Nobody is waiting for you any more.”** Gameplay should stop; **“PLAY AGAIN / MAIN MENU”** must return to a usable title screen.

- Gate use/crossing: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
- Epilogue/card: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
- Return to menu: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

### Ending B — FAMILY STAYS

Use a separate run/checkpoint into the captive house. Allow **three catches there**, without escaping. Record catch count across the two retries. Do not substitute catches on the porch/garden or a generic death screen. On the third catch, expect an ending instead of another playable retry.

Expect the epilogue about Chacha washing Arham's face and setting a second plate, the quiet colony in the morning, and nobody asking questions on Briar Lane. Result card: **“ENDING B — FAMILY STAYS”**, **“You stayed.”** Check the full epilogue, frozen gameplay and **“PLAY AGAIN / MAIN MENU”** return.

- Third catch ends the run: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
- Epilogue/card: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
- Return to menu: [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Notes: ______________________________________________________________

## Continue / checkpoint follow-up

Do these after the uninterrupted first run, using a disposable playthrough so an existing save is not lost. A scripted cut may resume at a safe interaction boundary instead of the exact animation frame.

At a calm, saveable moment: wait for checkpoint saving, quit to title, press Continue. Check location, current objective, active prompts, held/collected items and no replayed completed beat. Suggested boundaries: before dinner, after dinner, food placed/heated, after deadbolt, waking in blackout, after key pickup, cellar before the box, captive house after an item, and after a captive retry. Record if a stage has no usable checkpoint instead of treating it as verified.

Checkpoint/stage: __________  Expected objective/items: __________________
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong
Actual location/objective/items: ________________________________________
Notes: ______________________________________________________________

## Android — repeat on a real phone

Device/model: __________  Resolution/orientation: __________  Duration/battery change: __________

- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Move with the left stick while dragging look with the right thumb; no unwanted interactions while looking.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Buttons fit the safe area, stay reachable and leave the screen centre readable.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Use touch alone for dinner sit/stand, fridge, microwave, police door/deadbolt, torch/switch, window, reading/box, hiding/exit and every gate step. No keyboard-only step.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Interact appears for a usable prompt; a disappearing prompt does not leave an action pressed.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Crouch, run and torch behave consistently; all stop/recover sensibly after pausing or switching apps.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Open pause/Settings and return without frozen gameplay or a title ghost behind Settings.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Settings > Display: PSX look changes visibly; Film grain and Head-bob on/off actually work in motion. Brightness affects the world and calibration symbol; the hint is readable.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Settings > Controls > Controls layout: Left-handed mirrors stick/look/buttons; Right-handed restores them. Check both during walking/interaction and after relaunch.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Settings rows scroll and tap cleanly; changed brightness/grain/head-bob/layout persist after relaunch.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Urdu menus/subtitles fit on the phone, including Settings and both ending cards. Turning Urdu voices on plays the five renamed Urdu lines, not English fallback.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Intro progresses or deliberately skips on touch; note any accidental skip from an ordinary screen tap.
- [ ] Worked  - [ ] Stuck  - [ ] Felt wrong — Play through the chase/rain/cellar without sustained stutter, excessive heat or unusable input delay. Desktop FPS is not proof of phone performance.

Android notes: ________________________________________________________

## Five renamed Urdu lines — listening pass

Set Voice language and Subtitles to Urdu. Check pronunciation, speaker identity, names, volume and whether the complete line is heard before the camera/scene advances. These generated Edge-TTS recordings are **development placeholders, not cleared for the paid release**.

- [ ] Door greeting — `uncle_door_greeting_n2`: Chacha; says Arham's name, no Aarav.
- [ ] TV bulletin — `tv_news_bulletin_n2`: TV anchor; says Gulshan Enclave, no Shanti Enclave.
- [ ] Bedtime — `uncle_bedtime_n2`: Chacha; asks Arham to lock the front door.
- [ ] Hallway reply — `uncle_hallway_reply_n2`: Chacha; hungry-house line, then go to bed.
- [ ] Box line — `aarav_box_2_n2`: Arham; bangle/bus pass and Gulshan Enclave.

Listening notes: ______________________________________________________

## Verdict for Claude

Ending A completed: [ ] Yes [ ] No  Actual duration: __________  Captive catches: __________
Ending B completed: [ ] Yes [ ] No  Third-catch count observed: __________
PC run completed: [ ] Yes [ ] No  Android run completed: [ ] Yes [ ] No

Top blocker (stage, objective, action, what happened): ____________________
_______________________________________________________________________
Most confusing instruction: ____________________________________________
Most effective horror moment: __________________________________________
What felt unfair or broke immersion: ___________________________________
Screenshot/video filenames: ____________________________________________

## Source of expectations

- [Story bible v3](../data/story.md): intended five-act route and both endings.
- [Roadmap](ROADMAP.md): M1 completion requires the developer's two clean playthroughs; M4 requires real-phone checks.
- [Story director](../scripts/systems/story_quest_director.gd): `StoryStage`, `set_objective`, dinner/police/blackout/cellar interactions, captive catches, epilogues and ending card.
- [Captive chapter](../scripts/systems/captive_chapter.gd): three pickups, sequential gate use, hiding and crossing the exit.
- [Latest handoff](NEXT_CHAT_HANDOFF.md): renamed lines and mobile/settings integration. Old headings contain historical state; the most recent entries supersede them.
