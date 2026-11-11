# THE UNCLE — Diegetic Hints and Subtitle Triggers

**Shared brief:** THE UNCLE is a 30–40 minute, Android-first, paid, no-ads PS1-style psychological horror game built with Godot 4.7.2. Story source: `data/story.md` v3 (“Family stays”): Arham, Chacha Nadeem, Dadi, 12 Briar Lane, Gulshan Enclave, Pakistan.

**Source basis:** `docs/PLAYTEST_CHECKLIST.md`, including the intended v3 route, interaction order, Android checks, and explicit known soft-lock risks. Hints below are proposals only; they do not establish that the related prompts or transitions work.

**Display rules:** each suggested inner-monologue line is under 70 characters in English and Urdu. Trigger only after the relevant objective is active, the player has had control, all blocking dialogue/cinematics have finished, and the required interactable/prompt is actually available. Never use a hint to disguise a missing prompt, broken input, jammed transition, or inaccessible item; record those as defects. Show a hint at most once per objective and never while a subtitle is still speaking. Urdu copy needs native review and proper RTL/shaping support.

| Checklist location / possible stall | Suggested inner monologue — English (<70 chars) | اردو (<70 حروف) | When to show |
|---|---|---|---|
| New Game / difficulty selection | “I should choose how to begin.” | “مجھے آغاز کا طریقہ چننا ہے۔” | If the player has not confirmed a highlighted choice after 30 s; only if a selection is focused. |
| Intro drive — controls / road progress | “The road is ahead. Keep moving.” | “سڑک سامنے ہے۔ گاڑی آگے بڑھاؤں۔” | After 20 s with no drive input, only if steering/drive controls are available; do not interrupt radio or skip controls. |
| Intro drive — hands-off auto-progress | “The car should reach the colony.” | “گاڑی کو کالونی تک پہنچنا چاہیے۔” | Do not show during expected hands-off progression. If the drive has stopped beyond its expected transition time, log a blocker instead of hinting around it. |
| Porch approach — find the door | “The porch light should lead me to the door.” | “پورچ کی روشنی دروازے تک لے جائے گی۔” | After 45 s without movement toward the porch while the approach objective is active. |
| Porch — knock | “I should knock before I leave.” | “جانے سے پہلے دروازہ کھٹکھٹاؤں۔” | After 45 s near the enabled front-door prompt without interaction. |
| Door opens — enter | “Chacha opened the door. I should go in.” | “چچا نے دروازہ کھولا ہے۔ اندر چلوں۔” | After 30 s beside the open doorway if the enter objective remains active. |
| Dinner — find chair / sit | “The empty chair must be for me.” | “خالی کرسی شاید میرے لیے ہے۔” | After 45 s without approaching the usable dinner chair. |
| Dinner — eating prompt | “I should eat before I get up.” | “اٹھنے سے پہلے مجھے کھانا چاہیے۔” | After dinner dialogue ends and the eat prompt is available for 45 s without use. |
| Dinner finished — stand | “I can leave the table when I am ready.” | “اب میں میز سے اٹھ سکتا ہوں۔” | After 30 s with the stand prompt available and no interaction; ensure touch-only users can activate it. |
| TV evening — go to living room | “The television is in the living room.” | “ٹی وی بیٹھک میں ہے۔” | After 45 s of no movement toward the active living-room destination, after the cut completes. |
| TV / scripted transition | “I should wait until Chacha is finished.” | “چچا کی بات ختم ہونے تک رکوں۔” | Never during an authored TV/dialogue cut. If it exceeds expected duration, log the stall; do not use a hint as a workaround. |
| Front door — lock after bedtime request | “He asked me to lock the front door.” | “انہوں نے دروازہ بند کرنے کو کہا تھا۔” | After the lock-door objective is active for 45 s and the deadbolt prompt is enabled. |
| Kitchen hunger — find food | “There may be something left in the fridge.” | “فریج میں کچھ بچا ہوا ہو گا۔” | After 45 s in the kitchen without opening the usable fridge. |
| Fridge — take leftovers | “I should take the leftovers.” | “بچا ہوا کھانا لے لوں۔” | After 30 s with the fridge open and food pickup available but untouched. |
| Microwave — place food | “The food needs to go in the microwave.” | “کھانا مائیکروویو میں رکھنا ہے۔” | After 30 s with the correct placement prompt available. |
| Microwave — close and start | “Close the door, then start it.” | “دروازہ بند کر کے مائیکروویو چلاؤں۔” | After placement, if the next enabled action is not used for 30 s; match the actual prompt order. |
| Cooking — wait | “It needs a little time to heat.” | “اسے گرم ہونے میں کچھ وقت لگے گا۔” | Do not show during normal cooking or police dialogue; show only if the process is complete but its completion cue was missed. |
| Police knock — answer | “Someone is at the door. I should check.” | “دروازے پر کوئی ہے۔ دیکھنا چاہیے۔” | After the answer-door objective and usable prompt are active for 45 s. |
| Police departure — deadbolt | “The officer asked me to lock it.” | “افسر نے دروازہ بند کرنے کو کہا تھا۔” | Once Farhan has left and the deadbolt objective is active for 45 s. |
| Microwave ready — retrieve food | “The beep means it is ready.” | “بیپ کا مطلب ہے کھانا تیار ہے۔” | After the ready cue ends and the retrieval prompt remains unused for 45 s. |
| Take food upstairs | “My room is upstairs.” | “میرا کمرہ اوپر ہے۔” | After food retrieval, if the player remains downstairs without progress for 60 s. |
| Upstairs startle — regain control | “Chacha said to go to bed.” | “چچا نے سونے کو کہا تھا۔” | Never during the startle or dialogue; only after control returns and the sleep objective is active for 45 s. |
| Guest bedroom — sleep | “The bed is ready. I should lie down.” | “بستر تیار ہے۔ مجھے لیٹ جانا چاہیے۔” | After 45 s near the usable bed prompt without interaction. |
| Blackout — locate torch | “The bedside table is close.” | “پلنگ کے پاس والی میز قریب ہے۔” | After 30 s of controlled movement with torch objective active; only if the pickup can be reached and seen. |
| Torch — test light | “The torch has a switch.” | “ٹارچ کا بٹن دبا کر دیکھوں۔” | After pickup, if torch has not been toggled for 30 s; do not tell the player it is on when it is off. |
| Dead light switch | “The switch may tell me if power is back.” | “سوئچ سے دیکھوں، بجلی آئی یا نہیں۔” | After the switch objective and prompt are active for 45 s without use. |
| Window reveal — inspect outside | “I should look through the window.” | “مجھے کھڑکی سے باہر دیکھنا چاہیے۔” | After 45 s with the window prompt available and no interaction. |
| Chacha’s room — find room | “His room is across the hall.” | “ان کا کمرہ راہداری کے پار ہے۔” | After 60 s without moving toward the room, once the objective is active. |
| Desk — take brass key | “The key tag says Cellar.” | “چابی کے ٹیگ پر تہہ خانہ لکھا ہے۔” | If Arham has inspected the desk but has not taken the enabled key after 30 s. |
| Crash — descend | “The sound came from downstairs.” | “آواز نیچے سے آئی تھی۔” | After the crash sequence finishes and downstairs objective stays active 45 s. |
| Chained front door — find another exit | “The kitchen window may still open.” | “شاید باورچی خانے کی کھڑکی کھل جائے۔” | After the chained-door discovery and kitchen-window objective active for 45 s. |
| Kitchen window — unlatch | “The loose latch should move.” | “ڈھیلی کنڈی کھل جانی چاہیے۔” | After 45 s near the enabled latch prompt without interaction. |
| Garden — follow trail | “The blood leads behind the house.” | “خون کے نشان گھر کے پیچھے جاتے ہیں۔” | After 60 s outside with the trail objective active and no movement along the trail. |
| Cellar stairwell / padlocked door | “The key may fit the cellar lock.” | “چابی تہہ خانے کے تالے میں لگ سکتی ہے۔” | After reaching the stair-bottom door and seeing its enabled prompt for 45 s without trying the key. |
| Cellar — find workbench box | “The box is on the workbench.” | “صندوق کام کی میز پر ہے۔” | After cellar entry and objective active for 60 s, if the box is in the room and reachable. |
| Box sequence / blow | “I should look at what is inside.” | “اندر کیا ہے، دیکھنا چاہیے۔” | Before inspection only. Never during silence, creak, blow, fade, or the mandatory transition; a stalled cut is a defect. |
| Captive house — learn escape objective | “The gate is out on the patio.” | “باہر صحن میں پھاٹک ہے۔” | Only after waking and control returns; if the objective is still active and the player has not moved toward the patio for 60 s. |
| Captive house — locate required items | “I need the cutters, key and lever.” | “مجھے کٹر، چابی اور لیور چاہییں۔” | After 60 s with no pickup progress; do not hint toward an item that is inaccessible or not spawned. |
| Captive house — hiding | “A closet could keep me out of sight.” | “الماری میں چھپ کر نظر سے بچ سکتا ہوں۔” | After a chase cue ends, if a usable closet is nearby and the player has not hidden; avoid during active chase voice. |
| Captive house — leave hiding place | “I need to leave before I lose time.” | “وقت نکلنے سے پہلے باہر آنا ہے۔” | While hidden for 30 s with an exit prompt available and no exit input. |
| Patio gate — use carried pieces | “The gate needs each piece I found.” | “پھاٹک پر ملی ہوئی چیزیں لگانی ہیں۔” | When gate interaction is available and at least one required carried item remains unused for 45 s. |
| Patio gate — remaining count | “One more piece should free the gate.” | “ایک اور چیز سے پھاٹک کھل جائے گا۔” | If a gate-use prompt is available but no interaction follows for 45 s; state the exact remaining count in the UI, not this generic line. |
| Open gate — cross the boundary | “The opening is clear. Keep running.” | “راستہ کھل گیا ہے۔ دوڑتا رہوں۔” | After gate fully opens, if Arham has not crossed the safe boundary after 30 s. |
| Ending card — return to menu | “I can decide when to begin again.” | “میں دوبارہ کھیلنے کا فیصلہ کر سکتا ہوں۔” | Do not interrupt an ending. Show only if the result card is complete and its replay/menu controls are focused but idle for 60 s. |

## Checklist items that should not be papered over with a hint

- A black/loading screen that never ends, missing prompt, lost movement/look, collision snag, inaccessible key/item, frozen cooking state, dead gate, bad checkpoint restore, or a camera/cutscene that fails to return control is a defect. Record stage, objective, action, time, and screenshot as the checklist requests.
- Stages 23–24 are explicitly legacy alternate route states in the checklist, not the intended normal v3 path. Do not add diegetic hints that send a first-time player toward them. If they appear, report the unexpected route.
- Android movement, look, seated stand, pause/settings, app switching, and touch-only interaction need clear non-diegetic onboarding and actual phone testing. Inner monologue should not pretend to explain thumb controls or replace a missing touch target.
