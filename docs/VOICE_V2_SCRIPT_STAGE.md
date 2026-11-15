# Voice v2 script — staged opening scenes

**Work in progress; not a complete script, not approved for production.** These
words are not wired into the game. Keep live subtitles and v1 audio paired until
the rewritten text and matching performances are accepted together. IDs below
are compatibility stems, not a proposal to rename Noor or Chachu internally.
Urdu is a proposed translation and still needs a native-speaker performance review.

Noor's younger vocal casting is a performance target, not a change to his
established age. Chachu's welcoming audition is a positive reference, not an
approved final cast. Natural adult weight and authority; no growl. English
performances must be British or American. Nothing in brackets is spoken.

## Porch and arrival at dinner

Source: `scripts/systems/story_quest_director.gd`, `interact_front_door_knock`
and `_porch_greeting_sequence`. Noor has just knocked; footsteps and the reply
precede the latch. After the greeting the camera returns to the player and
Chachu steps aside. Do not move or shorten those actions to fit a recording.

| Stem / speaker | Proposed English | Proposed Urdu | Context, direction, breath and action |
|---|---|---|---|
| `v2_porch_noor_knock` / Noor | Chachu? It's Noor. | چاچو؟ میں نور ہوں۔ | Caption-only today; new provisional stem. Calls through the closed door, slightly raised to be heard, not frightened. Ordinary breath; finish before the footsteps and reply. |
| `uncle_knock_response` / Chachu | Coming, beta. Give me a moment. | آ رہا ہوں، بیٹا۔ ذرا ٹھہرو۔ | From inside, addressing someone at the door. Comfortable, slightly distant voice; normal breath. Finish before latch. |
| `uncle_door_greeting_n2` / Chachu | Noor. You made it. You look so much like your father. Come in. Leave your bag by the door. | نور، آ گئے تم۔ بالکل اپنے ابو کی طرح لگتے ہو۔ اندر آؤ۔ بیگ دروازے کے پاس رکھ دو۔ | Recognition and genuine family warmth; the father thought has room to land. Easy breath; no ominous whisper. Camera and nod stay in place. |
| `aarav_door_reply` / Noor | Sorry I'm late, Chachu. All these streets look alike at night. I had trouble finding the house. | دیر ہو گئی، معاف کیجیے گا چاچو۔ رات میں ساری گلیاں ایک جیسی لگتی ہیں۔ گھر ڈھونڈنے میں مشکل ہوئی۔ | An ordinary apology after the drive, a little tired; conversational breath, no fear yet. Reply after the greeting finishes. |
| `uncle_dinner_ready` / Chachu | Shoes by the mat, beta. Dinner's ready. I cooked for two. I always do. | جوتے چٹائی کے پاس رکھ دو، بیٹا۔ کھانا تیار ہے۔ دو لوگوں کا بنایا ہے۔ میں ہمیشہ دو ہی کا بناتا ہوں۔ | As he makes room at the door. Matter-of-fact hospitality; last thought is almost absent-minded. Easy breath. Preserve his step aside and transition. |

## Dinner

Source: `_dinner_sequence` and `_await_bite`. Chachu begins while seated;
player bites separate the exchanges. Preserve all three bite interactions,
cutlery and camera changes. The final Noor compliment currently appears inside
the third bite, before Chachu finishes the dinner exchange.

| Stem / speaker | Proposed English | Proposed Urdu | Context, direction, breath and action |
|---|---|---|---|
| `uncle_dinner_line1` / Chachu | Eat, beta. Look how thin you've become. Your mother called last Sunday. She sounded tired. She worries too much. | کھاؤ، بیٹا۔ کتنے دبلے ہو گئے ہو۔ پچھلے اتوار تمہاری امی کا فون آیا تھا۔ تھکی ہوئی لگ رہی تھیں۔ بہت فکر کرتی ہیں۔ | Familiar concern over food and Noor's mother, not a threat. Normal speech and breathing; end before first bite. |
| `aarav_dinner_line1` / Noor | She's fine, Chachu. Just busy. She sends her love. | وہ ٹھیک ہیں، چاچو۔ بس مصروف رہتی ہیں۔ آپ کو سلام کہا ہے۔ | Reassures him after the first bite; polite, relaxed. Natural breath; allow the response to finish before serving. |
| `uncle_dinner_line2` / Chachu | Good. The mutton's from the cold room. Dadi's recipe. Nothing goes to waste here. | اچھا۔ گوشت کولڈ روم سے آیا ہے۔ دادی کی ترکیب ہے۔ یہاں کچھ ضائع نہیں ہوتا۔ | He serves and comments on the meal. Mild pride, no sinister emphasis on the cold room. Normal breath; finish before the second bite. |
| `uncle_dinner_line3` / Chachu | It's quiet on Briar Lane. Nobody asks questions. I like that. People should stay where they belong. | برائر لین میں بڑی خاموشی ہے۔ یہاں کوئی سوال نہیں کرتا۔ مجھے یہ اچھا لگتا ہے۔ لوگوں کو اپنی جگہ پر رہنا چاہیے۔ | Casual conversation shading into a controlling thought. Do not announce the twist; breathe normally and let the final sentence stand. End before the third bite. |
| `v2_dinner_noor_compliment` / Noor | It's good, Chachu. | اچھا بنا ہے، چاچو۔ | Caption-only today; new provisional stem. A small polite compliment after the third bite. Let the bite and cutlery finish; coordinate the existing 1.4-second timer rather than cutting the line. |
| `uncle_dinner_finish` / Chachu | Take your time. Your room's ready upstairs. You'll sleep well. Everyone does here. | آرام سے کھاؤ۔ تمہارا کمرہ اوپر تیار ہے۔ اچھی نیند آئے گی۔ یہاں سب کو آتی ہے۔ | Reassuring on the surface; ordinary breath, no dramatic pause or growl. Complete before the stand-up prompt. |
| `v2_dinner_noor_thanks` / Noor | Thank you, Chachu. | شکریہ، چاچو۔ | Caption-only today; new provisional stem. Said on standing, sincere and tired; ordinary breath. Preserve chair slide and living-room transition, extending its wait if needed. |

## Capture audition candidate

Source: `story_quest_director.gd::_trigger_uncle_catch_jumpscare`. Chachu has
found Noor; this is after the threat has become clear, not the first greeting.

| Stem / speaker | Proposed English | Proposed Urdu | Context, direction, breath and action |
|---|---|---|---|
| `uncle_catch_whisper` / Chachu | There you are, beta. Where were you going? This is your family's house. Stay. | مل گئے، بیٹا۔ کہاں جا رہے تھے؟ یہ تمہارے گھر والوں کا گھر ہے۔ یہیں رہو۔ | Same voice as the welcome; close and controlled without a growl or forced whisper. Unhurried breath. Preserve the capture and camera beats and wait for speech completion. |

## Publication notes

- New `v2_` IDs are proposed only; audit for collisions and wire aliases only
  alongside accepted audio and matching captions.
- Record each cue clean and complete. Subtitles use measured audio duration plus
  0.35 seconds; preserve action gaps after the voice and handle cancellation.
- No voice, caption, scene, timer, or production asset has been changed by this
  staged page. Review the remaining spoken inventory and story conflicts first.
