# THE UNCLE — Room Details Across the Night

**Story source:** `data/story.md` v3, “Family stays.” The details below are proposed authored set states, not claims about what is already implemented. Keep each change small, readable at phone size, and free of explanatory text. Asset paths are relative to `G:\Games For Playstore\TheUncle_Assets\`; use “needs sourcing” where the named props were not found in the supplied packs. Confirm rights before shipping any supplied-pack asset.

## Evidence and room mapping

The current room captures are `look_02_porch_psx.png`, `look_04_front_yard_psx.png`, `look_06_dining_psx.png`, `look_08_kitchen_psx.png`, `look_10_living_tv_psx.png`, `look_12_upstairs_hall_psx.png`, `look_14_bedroom_psx.png`, and `look_16_garden_psx.png`. Cellar captures show the stair, locked/open door, shelving, box and confrontation states. There are no supplied `look_*` screenshots that establish a separate drawing room, stairs, guest bedroom, or Chacha's room. The single bedroom view does not prove whose room it is; assign it to Chacha's room only if the scene's desk/key/bed layout confirms that. Treat the three unseen room plans below as provisional until captured from gameplay camera.

Each room has one authored state for evening arrival, after Farhan's police visit, and after the blackout. Rooms the player cannot yet enter can hold the evening state unseen; change them only when the story grants access. The blackout state precedes the cellar discovery. The cellar row's final state is the later Act 4 reveal, after the player reaches the padlocked door.

## Porch

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | Chacha's shoes are aligned inside the threshold; one guest-sized space is left beside them as Arham arrives. | `11_psx-retro-interior-pack\props\doormat.glb`; second sandals pair needs sourcing. |
| After the police | Door remains shut after the knock; the inside bolt is newly thrown, leaving a narrow bar of porch light under the door. | Door bolt needs sourcing/modeling; `11_psx-retro-interior-pack\props\wallLight.glb` for the porch practical. |
| After the blackout | The closed door no longer leaks warm light; the later chain is visible at the front entrance when Arham finds the exit secured. | Chain needs sourcing/modeling. |

## Front yard / approach

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | A small “12” plate and colony gate establish the address as Arham reaches Chacha's home. | Number plate and gate need sourcing/modeling. |
| After the police | The gate-side missing-person flyer is rain-softened and one corner has lifted during the knock and wait. | Flyer texture needs sourcing; plain wall/surface can use `11_psx-retro-interior-pack\geometry\wallPlaster.glb`. |
| After the blackout | The figure is briefly still at the gate in the rain, then absent when Arham looks back. Keep the gate itself unchanged so the missing presence is the change. | Gate needs sourcing/modeling; figure is a story character asset, not a prop. |

## Drawing / living room

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | TV shows an ordinary program; one small family frame sits on the sideboard and the room reads as a place people use. | `27_PSX Retro TV Setup\GLB\Retro_TV.glb`; `11_psx-retro-interior-pack\props\painting.glb` as frame; fictional photo needs sourcing. |
| After the police | Leave the TV picture dark and quiet after the broadcast; a glass remains on the side table where Chacha watched with Arham. | `27_PSX Retro TV Setup\GLB\Retro_TV_Screen.glb`; `11_psx-retro-interior-pack\props\cup.glb`. |
| After the blackout | CRT loses its picture and glow; the blank glass becomes a dark reflection instead of a new scare. | `27_PSX Retro TV Setup\GLB\Retro_TV.glb`; screen state/material needs authoring. |

## Dining room

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | Two full places are set before dinner, including one extra serving dish within Chacha's reach. | `11_psx-retro-interior-pack\props\plate.glb`; `11_psx-retro-interior-pack\props\pot.glb` (simple brushed-steel material). |
| After the police | The meal is cleared, but the second chair remains pulled out a few centimetres as if someone is expected back. | Existing dining chair; `11_psx-retro-interior-pack\props\chair.glb` if a replacement is needed. |
| After the blackout | A covered portion is left on the table, now cold; this echoes “I always cook for two” without adding a written explanation. | `11_psx-retro-interior-pack\props\plate.glb`; cloth cover needs sourcing/modeling. |

## Kitchen

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | Kettle and two tea glasses are ready near the stove, showing Chacha's ordinary hospitality. | `11_psx-retro-interior-pack\props\pot.glb`; `11_psx-retro-interior-pack\props\cup.glb`; `cup2.glb` in the same props folder. |
| After the police | Fridge door has been opened for leftovers; one covered bowl is moved to the counter for Arham to heat. | `11_psx-retro-interior-pack\props\fridge.glb`; `11_psx-retro-interior-pack\props\plate.glb` or `pot.glb`. |
| After the blackout | Kitchen window is left open after Arham climbs out; curtain edge and one light object shift slightly, guiding the escape route without obscuring it. | `11_psx-retro-interior-pack\props\windowCurtains.glb`; loose curtain motion/state needs authoring. |

## Stairs

**Evidence:** no separate stairs screenshot is supplied. Story establishes the upstairs hall and stone stairwell descending to the cellar; exact geometry and player sightlines need a fresh capture.

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | A small wall light pools on the first steps; the route up is familiar and plainly visible. | `11_psx-retro-interior-pack\props\wallLight.glb`; `11_psx-retro-interior-pack\geometry\stairsWood.glb` or `stairsStone.glb` depending on actual stair location. |
| After the police | Chacha's standing figure blocks only part of the top landing, matching his stillness in the dark hall; retain the same light and framing. | Existing character model/pose; `11_psx-retro-interior-pack\props\wallLight.glb`. |
| After the blackout | Downstairs, a few drops lead from the kitchen direction toward the cellar stair; the path ends at the locked door, not in a gore trail. | Blood mark decals need sourcing/modeling; `11_psx-retro-interior-pack\geometry\stairsStone.glb` if this is the stone cellar stair. |

## Upstairs hall

**Evidence:** `look_12_upstairs_hall_psx.png` is severely overexposed and mostly shows a cream wall/door and prompt. The wall, landing, and sightline suggestions stay provisional pending a normal-exposure capture.

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | One family photograph hangs level beside the landing; nothing is visibly disturbed. | `11_psx-retro-interior-pack\props\painting.glb`; fictional photo texture needs sourcing. |
| After the police | Chacha stands motionless at the dark turn after his line about the hungry house; when Arham looks again, keep the furniture fixed and remove only Chacha. | Existing character pose; `11_psx-retro-interior-pack\props\wallLight.glb` for the light anchor. |
| After the blackout | The hall is unlit and the bedroom doorway is open; a thin strip of rain light from the window frames the empty landing. | `11_psx-retro-interior-pack\geometry\doorWood.glb`; window/light state needs authoring. |

## Guest bedroom (Arham's sleeping room)

**Evidence:** no distinct guest-room screenshot is supplied. The existing `look_14_bedroom_psx.png` shows one bed, desk and office chair but does not identify whose room it is. Keep this arrangement separate from Chacha's room until scene ownership is confirmed.

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | A folded spare blanket is placed at the foot of the bed, making the offered room hospitable but unused. | Bed can use `11_psx-retro-interior-pack\props\bed.glb`; blanket needs sourcing/modeling. |
| After the police | The blanket has been pulled back and one bedside glass is half-full after Arham takes food upstairs and goes to sleep. | `11_psx-retro-interior-pack\props\cup.glb`; blanket needs sourcing/modeling. |
| After the blackout | The room is empty; a faint cold rectangle remains where the bedside lamp had lit the wall before power failed. | `11_psx-retro-interior-pack\props\lamp.glb`; blackout light state needs authoring. |

## Chacha's room

**Evidence:** no separate Chacha-room image is supplied. The story explicitly places his empty, cold bed and brass cellar key on his desk after the blackout; capture that room before dressing its other surfaces.

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | Bed is made with a tucked cover; one family photograph remains upright on the desk, giving the room a cared-for baseline. | `11_psx-retro-interior-pack\props\bed.glb`; `painting.glb` as frame; fictional photo needs sourcing. |
| After the police | Bedroom door is left slightly ajar after Chacha appears at the upstairs hall; bed is still made, so his absence is not yet announced. | `11_psx-retro-interior-pack\geometry\doorWood.glb`; bed `11_psx-retro-interior-pack\props\bed.glb`. |
| After the blackout | Bed is visibly empty and cold; brass cellar key sits alone on the desk, the single new focal object. | `11_psx-retro-interior-pack\props\bed.glb`; key needs sourcing/modeling (inspect `26_Horror Player Item Pack\Mesh\GLB_GLTF\HorrorKit-2.0.glb` for a separable key first). |

## Garden

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | Garden is still and ordinary; a bucket rests beneath the outdoor tap and a modest plant sits by the wall. | `11_psx-retro-interior-pack\props\bucket.glb`; `11_psx-retro-interior-pack\props\plant.glb`. |
| After the police | The garden remains unchanged while the player sleeps; this preserves a learned baseline rather than adding a premature threat. | Keep `11_psx-retro-interior-pack\props\bucket.glb` and `plant.glb` in the same positions. |
| After the blackout | Blood trail enters the garden and angles toward the cellar; the still figure at the back fence vanishes on the look-back. | Blood trail decals and fence need sourcing/modeling; `11_psx-retro-interior-pack\props\bucket.glb` remains a fixed scale reference. |

## Cellar

**Evidence:** `cellar_06_room_north.png`, `cellar_07_room_east.png`, `cellar_08_room_north.png`, `cellar_09_room_east.png`, and later trap frames show brick walls, shelves, a box/work surface, blood trail and confrontation. Earlier story states should remain behind the padlocked door.

| Moment | Detail and story beat | Asset |
|---|---|---|
| Evening arrival | Cellar door is padlocked and the room remains unseen; the lock is the only readable sign that this is not ordinary storage. | `11_psx-retro-interior-pack\props\box.glb` for a box if needed; padlock needs sourcing/modeling. |
| After the police | No visible cellar change; the door stays locked while Arham is in the house. Keep the player from seeing the personal objects early. | `11_psx-retro-interior-pack\geometry\doorWood.glb`; padlock needs sourcing/modeling. |
| After the blackout / Act 4 reveal | On entry, the workbench box exposes shoes, school ID, bangle and bus pass; Arham's childhood photo lies face-down at the bottom and is noticed last. | `11_psx-retro-interior-pack\props\box.glb`; school ID, shoes, bangle, bus pass and photo need sourcing/modeling. |

## Restraint and read check

Use the arrival state to teach one believable routine: two servings, a kept room and ordinary domestic objects. After the police, limit visible changes to the locked door, the single still figure and the moved leftovers. After blackout, let failed power, empty bed/key, chained exit, opened kitchen window and blood route carry the escalation. Do not add unexplained movement in every room, extra figures, or a new scare to fill a room that the story does not visit. Keep the clue object distinct from the noisy low-resolution texture at six-inch phone scale.

## Interaction review for future scene work

This section turns the room dressing into an interaction handoff. Its purpose is to let a future writer or designer (including Claude reading this document) see what the player can do, what story beat unlocks the response, and what should be different on a return visit. These are proposals anchored to the existing story; they do not add a new ending, chase, character, or explanation. Prefer the existing inspect, door, pickup, microwave, sleep, and objective feedback patterns. Do not make every prop clickable.

### Interaction principles

1. **A chore changes what the player knows.** Heating leftovers should expose the ordinary note or reveal the covered portion moved; it must do more than toggle an objective flag. This follows the look review's rule to connect chores to new information.
2. **One deliberate response per room beat.** A short look, sound, pose, or object-state change is enough. Preserve quiet inspections that end without a scare.
3. **Keep the evidence physical.** Let the player infer from the second place setting, empty bed, key, flyer, and box contents. Avoid a narration line that explains Nadeem's motive.
4. **Make return changes comparable.** Keep the camera route, practical light and nearby furniture stable so the player notices one intentional delta. Don't shuffle several objects at once.
5. **Make phone actions obvious and forgiving.** Use the established interaction prompt, large touch target and acquisition feedback; don't require a precise tap on tiny text or an object hidden in darkness. Urdu labels must wrap and right-align without covering the clue.
6. **Don't imply runtime validation.** The screenshots show staged frames and the bedroom ownership/hall layout remain uncertain. Treat all rows below as design proposals until captured in a playable route.

### Room interaction matrix

| Room | Player interaction | Story-linked response / information | Return-state review |
|---|---|---|---|
| Porch | Knock on the front door; glance at the threshold/shoe area. | Chacha opens the door for the arrival beat. The spare sandals quietly establish a place being kept for a visitor, but do not trigger a second scare. | After Farhan's visit, the bolt is thrown. The same door now reads as a barrier; show a clear lock interaction only if the existing gameplay supports it. |
| Front yard | Approach the gate and optionally inspect the missing-person flyer. | The portrait/name/date add one tangible clue to the radio bulletin. Leave the player to connect that the residents were leaving; don't write the conclusion on the flyer. | On the blackout return, the man is visible at the gate, then gone when Arham looks back. Make the disappearance the sole state change in the sightline. |
| Drawing / living room | Let the player face the TV and hear/read the missing-residents report. | The TV confirms the radio bulletin and makes the domestic room a source of public information. A normal program or room tone before the hard cut establishes baseline. | After blackout, the CRT is off. Inspecting it yields no new message or jump scare; the absent glow changes the room's light hierarchy. |
| Dining room | Sit/eat during the arrival meal through the existing dinner beat; allow a brief look at the second setting. | Chacha's kindness and “I always cook for two” land through the shared meal and the extra place, not a new explanation. | When leftovers are taken upstairs, one place setting remains ready. On a later view, the small chair/plate offset provides a noticed change without blocking movement. |
| Kitchen | Open the fridge, take the leftovers and heat them in the microwave as the existing Act 2 sequence requires. | The task gives the player food and a new observation: Chacha has prepared/stored a portion for Arham. Use the note/food state as the information payoff. | After the blackout, the open kitchen window is a clear escape interaction. Its curtain edge shifts only enough to reveal the opening; do not hide the exit in darkness. |
| Stairs | Walk the familiar upstairs route; later follow the blood/route cues down to the cellar door. | Upstairs footsteps lead to the line about the house making sounds when hungry. Downstairs, the route ends at a padlocked door and poses a question, not an answer. | After the hallway appearance, keep the stairs and light fixed while Chacha is absent. After blackout, guide to the cellar with sparse blood marks and a legible door silhouette. |
| Upstairs hall | Approach/look toward Chacha in the dark; permit the player to turn away and look again. | Chacha stands still and speaks his kind line. When the camera returns, he is gone. This is one authored stillness beat; no reward popup or extra figure should compete with it. | After blackout, the hall has no Chacha and no active light. The open doorway/rain light should preserve a readable path to the bedroom exit. |
| Guest bedroom (Arham's room) | Inspect the offered bed once, then use the existing sleep/continue interaction. | The made bed and spare blanket support the overnight visit. The sleep action advances the story to the blackout, making the player's choice clear. | On waking, the room is dead and the light switch is ineffective. Don't let the interaction suggest Chacha is asleep in this room; his bed/key belong to his own room if confirmed by scene layout. |
| Chacha's room | After blackout, inspect the empty, cold bed and pick up the brass cellar key from the desk. | The bed confirms absence; the key opens a path to the cellar. The photo/room details should imply a personal history without telling the player Nadeem waited for Arham. | The first view must differ from the evening state by only the empty bed and key placement. Use the established pickup response and keep the key visible at phone scale. |
| Garden | Follow the blood trail from the kitchen exit and look toward the back fence. | The trail points to the cellar/garden route. A distant man at the fence is gone on look-back, confirming a presence without showing a chase. | On re-looking, leave fence, plants and bucket unchanged. Don't add another figure, blood pool or extra scare to make the garden feel newly dangerous. |
| Cellar | Unlock the padlock, enter, inspect the box, then view the personal objects and photo in a deliberate sequence. | Shoes, school ID, bangle and bus pass are concrete evidence. Arham's childhood photo at the bottom changes the meaning of the invitation. Chacha appears only at the scripted confrontation beat. | Keep the first reveal quiet: box contents before Chacha's arrival, one creak, turn, then the scripted strike/cut. Do not make every item produce its own stinger or explanatory text. |

### Interaction review questions for the next writer/designer

- Can a first-time player tell the required interaction from optional inspection without a new UI system?
- Does each required chore deliver a visible or audible story consequence, rather than just completing a task?
- Does the ordinary arrival state teach the prop's position before a later state changes it?
- Can the most important interaction targets and clue text be selected/read on a six-inch phone, with a 48 dp minimum touch target and Urdu right-to-left wrapping?
- Is a non-event allowed to remain a non-event? Keep the TV inspection, quiet rooms and early locked cellar door from becoming compulsory scares.
- Is any suggested action beyond the existing story? If so, mark it optional and remove it if it changes the one-night structure or explains what the objects should imply.

**Review status:** this is an interaction-design review based on `data/story.md` and supplied screenshots. It is not an implementation audit or a claim that these interactions currently work in Godot. Capture the hall, stairs, guest bedroom and Chacha's room from the actual gameplay camera before fixing their layouts or interaction positions.

## Expanded screenshot review and recorded decisions

This pass reviewed all supplied `look_*_psx.png` room captures and the full `cellar_*.png` sequence in `evidence/shots/`, including entrance, room-facing, figure, trap, caught and epilogue frames. The conclusions below are visual-design observations only. The filenames are evidence labels, not proof of runtime chronology: even cellar, trap and ending frames retain the opening “Knock on Chacha's door” objective. Do not use the current frame order to infer when a room state is unlocked or how a full playthrough proceeds.

| Evidence | Further observation | Decision for the room/story handoff |
|---|---|---|
| `look_02_porch_psx.png`, `look_04_front_yard_psx.png` | The fanlight, clapboard, gabled roof, attached garage, driveway and clipped conical hedges form a coherent North American suburban read. The bright porch pool is already a useful night-navigation anchor. | Keep one warm porch light and the direct door approach; prioritize changing the facade silhouette, gate and address cues before adding scattered cultural props. Use the house shell only if it can accept that rework: `01_House\Models\House.fbx`; additional gate/address pieces need sourcing. |
| `look_06_dining_psx.png` | Two places are already visible, which gives the story a strong ordinary routine. The paper cup, matching upholstered chairs and large picture windows pull it toward a staged modern US dining area. | Preserve the table and two-place composition; replace only the obvious cup/chair/window reads first. A second serving dish should remain the quiet clue; use `11_psx-retro-interior-pack\props\plate.glb` and `pot.glb` as bases. |
| `look_08_kitchen_psx.png` | The modern fridge, fitted white cabinets, Western oven and pizza box dominate. Current counter clutter is hard to parse under the black counter shadows, and the back window needs to stay a readable escape route. | Replace the oven/pizza focal cues before layering more small props. Keep a bright enough prep-surface pool and an uncluttered lane to the window; use `11_psx-retro-interior-pack\props\fridge.glb`, `pot.glb`, `cup.glb`, and `windowCurtains.glb` only where they fit existing scale. Hob/cylinder and Pakistani tea set still need sourcing/modeling. |
| `look_10_living_tv_psx.png` | Matching pale sofas, flat television and broad windows read as a generic contemporary living room. The TV is almost lost in darkness even though it must carry the missing-person broadcast. | Make a CRT/news picture the room's single mid-value focal point, then let it go dark at blackout. Use `27_PSX Retro TV Setup\GLB\Retro_TV.glb`, `TV_Stand.glb`, and `VCR_Player.glb`; remove one matching sofa before increasing prop density. |
| `look_12_upstairs_hall_psx.png` | Exposure clips almost all wall and doorway detail; it cannot support a confident judgment of the hall's architecture or family-photo placement. | Hold the hall dressing as provisional. Capture a normal-exposure frame before fixing props; make one wall lamp the sightline anchor (`11_psx-retro-interior-pack\props\wallLight.glb`) and keep the standing figure readable without a bright face spotlight. |
| `look_14_bedroom_psx.png` | The desk, monitor, office chair, matching lamps and made bed suggest a modern guest/office room. The image does not establish whether it is Arham's guest room or Chacha's bedroom. | Keep ownership undecided. The story requires Chacha's bed empty/cold and cellar key on his desk after blackout; capture that room separately before moving the key clue. Remove or replace the office chair only after confirming the room's story owner (`11_psx-retro-interior-pack\props\chair.glb` is an available simple chair). |
| `look_16_garden_psx.png`, `cellar_01_garden_view.png`–`cellar_04_garden_view.png` | The open rectangular stairwell is a strong silhouette and route landmark. Broad pale paving and patio furniture make the yard feel designed for suburban entertaining; the entrance occupies much of the frame. | Keep the stair opening as the landmark, but visually soften the patio and narrow the paved area with a boundary-wall/plant read. Preserve the fence sightline and kitchen-window route; small plant/bucket can use `11_psx-retro-interior-pack\props\plant.glb` and `bucket.glb`, while boundary wall/fence needs sourcing. |
| `cellar_01_blood_cellar_topdown.png`, `cellar_02_blood_kitchen_trail.png`, `cellar_02_blood_upstairs_trail.png`, `cellar_03_blood_kitchen_trail.png`, `cellar_06_door_locked.png`–`cellar_08_door_open.png` | The blood read shifts between large pools, scattered drops and a route across several surfaces. Some pools are much larger than the “blood trail” description and can make the scene read as a fresh violent attack before the cellar evidence is found. Door/lock is a good hard threshold; opening it reveals a warm interior against the cold blue stair. | Standardize the clue to a sparse, directional trail with one small transfer mark at the threshold. Keep the locked door visually legible, then use the warm single-bulb room as the value change after it opens. Blood decal set and padlock need sourcing/modeling; door geometry can be reviewed against `11_psx-retro-interior-pack\geometry\doorWood.glb`. |
| `cellar_04_stair_top.png`, `cellar_05_stair_top.png`, `cellar_06_door_locked.png` | The descending stair forms a clear funnel, but most step edges disappear outside the flashlight pool. At phone size this can become a navigation hazard rather than suspense. | Keep the center descent dark but preserve low-contrast tread edges and a little light on the landing. Use the pool to direct attention to the padlock; don't brighten the whole cellar. Geometry candidates: `11_psx-retro-interior-pack\geometry\stairsStone.glb` and `wallStairsBrick.glb`. |
| `cellar_06_room_north.png`, `cellar_07_door_open.png`, `cellar_08_room_north.png`, `cellar_08_room_west.png`, `cellar_09_room_east.png`, `cellar_09_room_north.png`, `cellar_10_room_east.png`, `cellar_10_room_west.png`, `cellar_11_room_west.png`, `cellar_12_room_back_to_stairs.png` | The room has the right brick/one-bulb atmosphere and an identifiable workbench box, but the chair occupies the central approach and repeatedly cuts across the box/shelf sightline. Extra shelves and boxes compete with the one clue container. At the time of the frames, individual shoes/ID/bangle/pass/photo are not readable as a designed sequence. | Move the chair out of the center camera lane or remove it; reduce empty shelf area; give each story object a small separated silhouette and reserve the final position in the box for Arham's photo. Keep the wooden box (`11_psx-retro-interior-pack\props\box.glb`), but the story objects need sourcing/modeling. Aim the existing bulb at the box contents without blowing out their textures. |
| `cellar_10_garden_figure.png`, `cellar_11_window_figure_from_porch.png`, `cellar_12_window_figure_from_bedroom.png`, `cellar_13_garden_figure.png`, `cellar_13_window_figure_from_porch.png`, `cellar_14_window_figure_from_bedroom.png`, `cellar_14_window_figure_from_porch.png` | A distant person can be found through several windows/fence angles, but figure contrast varies sharply; in some frames the body is almost merged with the fence while a nearer view reveals face/clothing. | Choose one fair first-notice silhouette: head/shoulder/leg break against a slightly lighter wall or sky, with no facial detail at distance. Preserve the story's “gone on look-back” state. Do not add extra witnesses or make the first sighting an attack. The character is supplied by the project; fence/backdrop needs sourcing or rework. |
| `cellar_13_trap_00_box.png`, `cellar_14_trap_01_turned.png`, `cellar_15_trap_02_swing.png`, `cellar_16_trap_00_box.png`, `cellar_16_trap_01_turned.png`, `cellar_16_trap_03_cut.png`, `cellar_17_trap_01_turned.png`, `cellar_17_trap_02_swing.png`, `cellar_18_trap_02_swing.png`, `cellar_18_trap_03_cut.png`, `cellar_19_trap_03_cut.png` | The sequence has a clear box → turn → raised stick → hard cut structure. It is close and confrontational, as the story intends, but the face and shirt catch intense flashlight/light values and become the brightest shapes. | Keep this as the earned close confrontation. Preserve readable arm/stick pose and the hard cut; reduce the face hotspot enough to avoid a blown-out expression. Don't foreshadow the raised-stick pose in earlier distant figure frames. Existing character/pose; stick can be modeled simply if missing. |
| `cellar_17_text_epilogue.png`, `cellar_19_text_epilogue.png`, `cellar_20_text_epilogue.png`, `cellar_18_text_caught.png`, `cellar_20_text_caught.png`, `cellar_21_text_caught.png` | The black end cards keep attention on short centered copy. The caught card is longer; both it and the epilogue need Urdu text expansion and RTL checking, which these English screenshots cannot establish. | Preserve the quiet black ending and centered reading order. At phone size, wrap longer Urdu into safe-width lines, keep adequate line spacing and avoid decorative grain behind text. This is a localization/layout check, not a request to change the ending's words. |

### Decisions carried forward

- **First, domestic routine:** keep the two-place meal, kettle/tea, and a used but cared-for home as the player's baseline.
- **Then, a few controlled changes:** after the police, change only the lock/food/hall figure; after blackout, let light loss, the key, chained door, open kitchen window and blood route carry the story.
- **Clue order in the cellar:** locked threshold → readable personal objects → Arham photo last → Chacha at the scripted close confrontation. The box must not be hidden behind the chair or clutter.
- **Use darkness with landmarks:** retain the flashlight pool and darkness beyond, but protect stair edges, clue silhouettes, character outline and text at phone viewing size.
- **Keep house identity and room ownership evidence-led:** facade redesign is a high-priority proposal; guest-versus-Chacha bedroom mapping stays open until separate room captures or scene references establish it.
