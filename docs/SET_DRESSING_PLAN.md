# THE UNCLE — Pakistani Home Set-Dressing Plan

**Scope:** visual dressing proposal for the supplied room screenshots and asset folders. Story reference: `data/story.md` (v3, “Family stays”). Look constraints: `docs/reference/chillas_art_frames/CRITICAL_REVIEW.md`, section 8. Target: Godot 4.7, Android first.

## Working rules

- Keep the house legible at phone size. Use a few high-contrast practical lights and clear paths; do not bury clues under grain or darkness.
- Establish an ordinary, cared-for family routine before changing one object after each story beat. Chacha's home should feel modest and lived in, not a themed prop display.
- Preserve restrained PS1 geometry and low-resolution textures. Use local props and surface changes before proposing new rendering effects.
- Positions below are approximate world heights from the floor. Confirm them against the actual scene scale and camera before placement. Screenshots are evidence frames, not proof of the current runtime state: every one shows the initial “Knock on Chacha's door” objective.
- Asset paths are relative to `G:\Games For Playstore\TheUncle_Assets\`. A listed texture is a texture/atlas, not a standalone mesh. Existing folder presence does not establish CC0 rights; verify each pack's license before shipping it. “Needs sourcing” means find a verified CC0 asset or model a simple low-poly prop in-house.

## Part 1 — What we have

### Supplied assets that can contribute

| Fit | Exact path | Use and limits |
|---|---|---|
| House shell | `01_House\Models\House.fbx`; `01_House\Models\House_Colliders.fbx` | Existing shell/collision reference. The photographed siding, steep gable, attached garage and driveway read as a North American suburban house; retain only if the shell can be materially reworked. |
| Domestic surface atlas | `01_House\Textures\Kitchen.jpg`; `01_House\Textures\TilesSmall.png`; `01_House\Textures\PlasterWhite.jpg`; `01_House\Textures\Wood.jpg`; `01_House\Textures\Metal.jpg` | Useful for kitchen and plaster/wood/metal surfaces. Textures alone do not supply culturally specific objects. |
| Household texture atlases | `01_House\Textures\Plates.png`; `01_House\Textures\Cutlery.png`; `01_House\Textures\Broom.png`; `01_House\Textures\Broom_01.png`; `01_House\Textures\Chair.png`; `01_House\Textures\Cupboard.png`; `01_House\Textures\Cupboard_01.png`; `01_House\Textures\Stove.jpg`; `01_House\Textures\Refrigerator.png`; `01_House\Textures\Alarm_clock.png`; `01_House\Textures\Phone.png` | These are useful if the corresponding UV-mapped object already exists in the imported house set. Do not treat each PNG as a drop-in model. |
| Neighborhood shell/props | `04_Neighborhood\Models\models.fbx`; `04_Neighborhood\Models\models.dae`; textures including `04_Neighborhood\Texture\Door_01.jpg`, `04_Neighborhood\Texture\Door_02.jpg`, `04_Neighborhood\Texture\Door_03.jpg`, `04_Neighborhood\Texture\TV.jpg`, `04_Neighborhood\Texture\Cutlery.png`, `04_Neighborhood\Texture\Plants.png` | Bundled models have generic names; inspect the source scene before reusing individual geometry. The plants and household texture maps are useful, but this pack does not by itself establish a Pakistani facade. |
| General retro props | `06_Other_Retro_Pack\Models\All.fbx`; `06_Other_Retro_Pack\Models\All.dae`; `06_Other_Retro_Pack\Textures\Broom.png`; `06_Other_Retro_Pack\Textures\Broom_01.png`; `06_Other_Retro_Pack\Textures\Broom_02.png` | Broom and miscellaneous low-poly geometry; use a broom by the kitchen/back door if its mesh is present in the bundle. |
| Abandoned family house | `08_Abandoned House\Models\Abandoned_House.glb`; `08_Abandoned House\Models\Abandoned_House.fbx`; `08_Abandoned House\Models\Abandoned_House.dae` | Available for Act 5's other house. Its abandoned condition can distinguish the chase space; it does not replace culturally specific props. |
| Interior geometry | `11_psx-retro-interior-pack\geometry\wallPlaster.glb`; `11_psx-retro-interior-pack\geometry\wallTiles.glb`; `11_psx-retro-interior-pack\geometry\floorTiles.glb`; `11_psx-retro-interior-pack\geometry\floorCarpet.glb`; `11_psx-retro-interior-pack\geometry\doorWood.glb`; `11_psx-retro-interior-pack\geometry\stairsStone.glb`; `11_psx-retro-interior-pack\geometry\WindowWood.glb` | Modular plaster, tile, door, stair and window pieces for local interior rework. `11_psx-retro-interior-pack\geometry\wallWindowPlaster.glb` is another simple window-wall candidate. |
| Interior furniture and small props | `11_psx-retro-interior-pack\props\table.glb`; `11_psx-retro-interior-pack\props\chair.glb`; `11_psx-retro-interior-pack\props\chair2.glb`; `11_psx-retro-interior-pack\props\carpet.glb`; `11_psx-retro-interior-pack\props\clock.glb`; `11_psx-retro-interior-pack\props\painting.glb`; `11_psx-retro-interior-pack\props\painting2.glb`; `11_psx-retro-interior-pack\props\book.glb`; `11_psx-retro-interior-pack\props\box.glb`; `11_psx-retro-interior-pack\props\broom.glb`; `11_psx-retro-interior-pack\props\bucket.glb`; `11_psx-retro-interior-pack\props\cup.glb`; `11_psx-retro-interior-pack\props\cup2.glb`; `11_psx-retro-interior-pack\props\plate.glb`; `11_psx-retro-interior-pack\props\plate2.glb`; `11_psx-retro-interior-pack\props\pot.glb`; `11_psx-retro-interior-pack\props\pan.glb`; `11_psx-retro-interior-pack\props\radio.glb`; `11_psx-retro-interior-pack\props\tv.glb`; `11_psx-retro-interior-pack\props\fridge.glb`; `11_psx-retro-interior-pack\props\lamp.glb`; `11_psx-retro-interior-pack\props\windowCurtains.glb` | A usable PSX base family for everyday objects. Plain cups, plates, pot and pan can support a steel-utensil look with a restrained metal material. Generic painting is not a family photograph; plain carpet is not a prayer mat. |
| Player-story objects | `12_Exploration objects\Flashlight\Flashlight.fbx`; `12_Exploration objects\Flashlight_Poquet\Flashlight_Poquet.fbx`; `26_Horror Player Item Pack\Mesh\GLB_GLTF\HorrorKit-2.0.glb`; `26_Horror Player Item Pack\Texture\Default\KeyBake-V2.0_256.png`; `26_Horror Player Item Pack\Texture\Default\LockBake-V2.0_256.png` | Flashlight, key and lock details for the blackout/cellar beats. The horror kit is not a domestic set. |
| Television | `27_PSX Retro TV Setup\GLB\Retro_TV.glb`; `27_PSX Retro TV Setup\GLB\Retro_TV_Screen.glb`; `27_PSX Retro TV Setup\GLB\TV_Stand.glb`; `27_PSX Retro TV Setup\GLB\VCR_Player.glb`; `27_PSX Retro TV Setup\GLB\TableCloth.glb`; `27_PSX Retro TV Setup\Texture\TV_screen\Normal_Screen\512\T_NormalScreen.png` | Better focal point for the evening news than a modern flat screen. Use the normal screen for the broadcast; reserve glitch texture for only a story-approved signal fault. |
| Mobile | `25_PSX Mobile Phone\FBX\PSX_Mobile.fbx`; `25_PSX Mobile Phone\GLB\PSX_MOBILE_000.glb`; `25_PSX Mobile Phone\FBX\Screen_V1.png` | A period-looking handset if a phone must appear. It is not a substitute for the radio bulletin or landline without a story reason. |
| Halloween/visual packs | `13_Halloween\Models\halloween.fbx`; `13_Halloween\Textures\Pumpkin.png`; `13_Halloween\Textures\Spiderweb.png`; `13_Halloween\Textures\Ghost.png` | No fit for this story's ordinary Pakistani home. Do not use them as shortcuts for dread. Plant/tree textures may be salvageable only after inspecting the relevant mesh. |

### Requested folder path discrepancy

The supplied folder is actually `22_House Interior  PSX Asset Pack` (two spaces between “Interior” and “PSX”), not `22_House Interior PSX Asset Pack` (one space as requested). The single-space path does not exist. The double-space folder exists in the asset root, but no files from it were needed for this plan; inspect it before sourcing from it. The actual inventory also confirms the names of the other requested folders, including `11_psx-retro-interior-pack` and `25_PSX Mobile Phone`.

### Missing or not established in the supplied inventory

These were not found as named, ready-to-place assets in the requested folders. Prefer small, readable low-poly models or handmade texture cards; do not fake a culturally specific item with a generic Western equivalent.

- Prayer mat with a restrained woven pattern and a simple folded variant; wooden rehal/Quran stand and a Quran cover. Source CC0 or model. Use respectfully and avoid placing scripture on floors or near blood.
- Pakistani wall calendar with Urdu/English month grid and a clear two-years-old stopped page; source/create the face texture and a simple frame. Avoid real, legible sacred text.
- Framed family-photo set with a family portrait, a Dadi portrait, and one empty/missing-photo frame. Use bespoke fictional images or plain low-poly photo cards; no real people's photos.
- Charpai with woven webbing, low shoe rack/slippers, steel kettle/tea set, steel tumblers and stacked thalis. Existing generic cups, plates, pot and pan are usable bases, not confirmed matching assets.
- Modest gas cylinder plus two-burner hob; photographed kitchen has a Western oven/range. Needs a coherent model pair and safe, non-operational visual treatment.
- Pakistani frontage: flat/parapet roofline or modest boundary wall, metal gate/grille, house-number plate (“12”), Urdu/English street/name plate for Briar Lane/Gulshan Enclave, and a colony lane rather than a wide US driveway. Needs rework/modeling; check `04_Neighborhood\Models\models.fbx` before assuming the bundled geometry contains a usable gate.
- Urdu/English missing-person flyer and Chacha's handwritten notes/ledger. Create as readable high-resolution-enough texture cards; keep clue text comfortably legible on a phone.
- Story-specific school ID, bangle, bus pass, Arham childhood photo, brass cellar key, bolt cutters, padlock key and winch lever. Some key/lock/flashlight geometry may be in the horror kit; verify silhouette and scale before calling it a fit. The other clue items need modeled or sourced variants.
- Gas room heater, wall clock face with stopped hands, worn but clean sofa throw, and modest plastic water jug. Source CC0 or model if desired; no matching item was confirmed by filename.

## Part 2 — Room-by-room dressing

Room directions use the supplied screenshot's camera view. Heights are approximate and intended as placement notes, not measurements from a scene file. “Needs sourcing” is explicit where the requested assets are absent.

### Porch — `evidence/shots/look_02_porch_psx.png`

- **What reads generic:** horizontal vinyl clapboard, centered US-style front door with decorative fanlight, broad lit porch and hedges framing a detached suburban entry.
- **Add/swap:**
  1. Replace the door surround/fanlight with a plain painted wood door and metal security grille; **needs sourcing/modeling**, centered on the back wall.
  2. Add a small enamel “12” number plate at eye height beside the latch; **needs sourcing**, about 1.5 m.
  3. Add a low shoe rack with two pairs of sandals just inside the threshold; **needs sourcing/modeling**, against the left wall, below 0.5 m.
  4. Keep a small warm porch bulb as the main light; use `11_psx-retro-interior-pack\props\wallLight.glb` above the door if its fixture fits, otherwise **needs sourcing**. Do not add extra colored lights.
- **Story detail:** one pair of sandals is neatly turned toward the door, a second pair is aligned beside it as if a guest is expected.
- **Remove:** the North American decorative half-round window over the door and the oversized conical hedge pair at the step; simplify siding to plaster and a low boundary wall.

### Front yard / approach — `evidence/shots/look_04_front_yard_psx.png`

- **What reads generic:** steep gabled facade, attached garage, broad concrete driveway, red car and ornamental hedge row.
- **Add/swap:**
  1. Break the gabled silhouette into a modest flat parapet roof and compact two-storey frontage; **needs sourcing/modeling**, above the entry.
  2. Add a painted metal boundary gate and visible pedestrian gate opening; **needs sourcing/modeling**, across the street-facing edge.
  3. Add a bilingual colony lane plaque and small “12” plate; **needs sourcing**, on the gatepost at 1.4–1.6 m.
  4. Use a close parked car silhouette only if the route needs Arham's arrival car; use `28_Suspicious Car - PSX Style Car` only after checking model fit, or keep current car dark and out of focus. Do not make it the yard's largest object.
- **Story detail:** a missing-person flyer is tucked under the gate's outer clip, rain-softened but with its portrait still readable from the approach.
- **Remove:** attached garage door and most of the driveway. Replace the stylized ornamental hedge rhythm with a short boundary wall, one practical plant pot, and a narrower lane.

### Dining — `evidence/shots/look_06_dining_psx.png`

- **What reads generic:** contemporary upholstered dining chairs, oversized picture windows, paper cup, Western open-plan kitchen and a generic large dining set.
- **Add/swap:**
  1. Replace the paper cup with a small tea glass and saucer; use `11_psx-retro-interior-pack\props\cup.glb` as a base with a simple glass material, or **needs sourcing** for a closer Pakistani tea glass; tabletop, 0.75 m.
  2. Place a lidded steel serving dish and a small steel jug at the kitchen-facing end; adapt `11_psx-retro-interior-pack\props\pot.glb` and `11_psx-retro-interior-pack\props\cup2.glb` with brushed-metal material; table center.
  3. Put one framed family photo on the side wall; frame via `11_psx-retro-interior-pack\props\painting.glb`, fictional photo face **needs sourcing**; center at 1.5 m.
  4. Add a simple wall calendar by the kitchen doorway; **needs sourcing**, center at 1.55 m.
- **Story detail:** two places are set, but the far chair has a faintly cleaner seat and is pulled out the same small distance as the other chair.
- **Remove:** paper cup, oversized glass wall, and one matching upholstered chair. Retain the table and mismatched, plain wood chairs to make the meal for two the focus.

### Kitchen — `evidence/shots/look_08_kitchen_psx.png`

- **What reads generic:** tall modern double-door fridge, fitted white overhead cabinets, Western oven/range, large island and pizza box/ready-made food.
- **Add/swap:**
  1. Swap the range/oven presentation for a two-burner counter hob and a small visible gas cylinder under the counter; **needs sourcing/modeling**, back counter near the sink.
  2. Put a steel kettle, tea tin and two tea glasses on a small tray; re-material `11_psx-retro-interior-pack\props\pot.glb`, `11_psx-retro-interior-pack\props\cup.glb` and `11_psx-retro-interior-pack\props\cup2.glb`; counter by the stove.
  3. Add a hanging steel ladle and pan by the prep area; use `11_psx-retro-interior-pack\props\pan.glb` plus **needs sourcing** for a ladle; wall/rail at 1.5 m.
  4. Replace the island's pizza box with a covered bowl of leftovers; `11_psx-retro-interior-pack\props\plate.glb` or `11_psx-retro-interior-pack\props\pot.glb`; island, 0.9 m.
  5. Add a modest broom leaned beside the back door; `11_psx-retro-interior-pack\props\broom.glb`; handle top around 1.2 m.
- **Story detail:** the fridge has a small handwritten “Arham — rice on middle shelf” reminder tucked under a magnet.
- **Remove:** pizza box, oversized island dominance, and one run of upper cabinets. Keep a clear line to the kitchen window because Arham escapes through it after the blackout.

### Living room / TV — `evidence/shots/look_10_living_tv_psx.png`

- **What reads generic:** paired matching cream sofas, modern flat TV on a sleek console, broad picture windows and staged magazines on an ottoman.
- **Add/swap:**
  1. Replace flat TV/console with `27_PSX Retro TV Setup\GLB\Retro_TV.glb`, `27_PSX Retro TV Setup\GLB\TV_Stand.glb` and `27_PSX Retro TV Setup\GLB\VCR_Player.glb`; center on the existing focal wall.
  2. Use one older sofa and one low charpai or mismatched wooden bench; sofa can stay as a base, charpai **needs sourcing/modeling**; place toward opposite sides of the TV sightline.
  3. Add a folded prayer mat and rehal beside the quiet corner, not underfoot; **needs sourcing/modeling**, on floor against the far wall.
  4. Add a small brass wall clock (`11_psx-retro-interior-pack\props\clock.glb`) above the TV-side cabinet, about 1.65 m; make the stopped date/time intentional only when the player can inspect it.
  5. Add a glass of tea and folded newspaper on the side table; `11_psx-retro-interior-pack\props\cup.glb`; table beside the retained sofa.
- **Story detail:** the TV news lower third mentions the two missing Gulshan Enclave residents; the photo on the sideboard has one face-sized pale rectangle where a frame has recently been lifted.
- **Remove:** one matching sofa, glossy magazines, and the modern flat-screen silhouette. Keep the TV as the one clear evening-news anchor.

### Upstairs hall — `evidence/shots/look_12_upstairs_hall_psx.png`

- **Evidence limit:** the capture is almost entirely blown-out cream wall/door with the open-door prompt. The actual hall width, walls, landing and sightlines are not visible, so positions here are provisional. Re-capture at normal exposure before implementation.
- **What reads generic:** not enough of the hall is visible to assign style confidently; the bright blank door/wall currently reads like an untextured showroom surface.
- **Add/swap:**
  1. Add a narrow family-photo strip along the stair-side wall; frames can use `11_psx-retro-interior-pack\props\painting.glb` and `painting2.glb`, fictional images **need sourcing**; centers at 1.5 m.
  2. Add a small warm wall lamp (`11_psx-retro-interior-pack\props\wallLight.glb`) at the landing turn, about 1.7 m, to shape the intended dark-hall reveal.
  3. Add a simple runner (`11_psx-retro-interior-pack\props\carpet.glb`) on the visible landing, retaining a walkable edge.
  4. Add Dadi's framed prayer card on the wall at the bedroom threshold; **needs sourcing** as a legible texture card; 1.45 m.
- **Story detail:** one family portrait is turned slightly toward the upstairs hall, so the figure in the dark has the same viewing axis as the player.
- **Remove:** blank overexposed wall appearance, any repeated identical frames, and decorative clutter that competes with the single dark-hall silhouette.

### Bedroom — `evidence/shots/look_14_bedroom_psx.png`

- **What reads generic:** contemporary computer desk and office chair, matching bedside lamps, broad modern window and crisp Western bedroom furniture.
- **Add/swap:**
  1. Replace office chair with a plain wooden chair; `11_psx-retro-interior-pack\props\chair.glb`; beside the desk.
  2. Add a woven prayer mat folded at the bed foot; **needs sourcing/modeling**; do not place it in the flashlight route.
  3. Add a small family photo frame at the bedside (`11_psx-retro-interior-pack\props\painting.glb` as frame, photo **needs sourcing**); top of chest at 0.8 m.
  4. Keep the brass cellar key on the desk as the story demands; use key geometry from `26_Horror Player Item Pack\Mesh\GLB_GLTF\HorrorKit-2.0.glb` only if it can be separated cleanly, otherwise **needs modeling**; front-right desk edge, visible in torch light.
  5. Put a bedside glass and a small folded shawl on one table; `11_psx-retro-interior-pack\props\cup.glb`; close to bed.
- **Story detail:** Dadi's side of the wardrobe is empty except for one old hanger, while the bedside photo still includes the family together.
- **Remove:** office chair, monitor/desk equipment, one of the matching lamps and the too-clean contemporary styling. Keep the desk because the story places the key there.

### Garden / cellar entrance — `evidence/shots/look_16_garden_psx.png`

- **What reads generic:** manicured ornamental shrubs, broad paved patio and coordinated folding patio table/chairs around an exposed, crisp cellar stairwell.
- **Add/swap:**
  1. Replace the patio set with one simple charpai against the wall; **needs sourcing/modeling**; keep it outside the blood-trail path.
  2. Add a plastic water drum and one potted plant near the kitchen wall; drum **needs sourcing**, plant can use `11_psx-retro-interior-pack\props\plant.glb`; keep under 0.8 m.
  3. Add a plain metal garden gate and back-fence section; **needs sourcing/modeling**, across the far sightline so the still figure can be framed there.
  4. Add one modest outdoor bulb above the cellar stair entry; `11_psx-retro-interior-pack\props\wallLight.glb` if scale fits; otherwise **needs sourcing**. Light the stair mouth but leave the fence darker.
  5. Use `11_psx-retro-interior-pack\props\bucket.glb` by the outdoor tap; ground near the wall.
- **Story detail:** the thin blood trail turns away from the door and disappears behind the stair wall toward the garden/fence; first look should not reveal its source.
- **Remove:** coordinated patio dining set, repeated conical shrubs and some empty paving. Preserve the window-to-fence silhouette lane and the kitchen-window escape path.

### Cellar — `evidence/shots/cellar_08_room_north.png`, `cellar_09_room_east.png`, `cellar_13_trap_00_box.png`

- **What reads generic:** the current brick storage room has anonymous open shelves, cardboard box and a generic chair/table; it reads as a basement store rather than a kept room of objects taken from people leaving.
- **Add/swap:**
  1. Retain one rough workbench and put the clue box on it; use `11_psx-retro-interior-pack\props\table.glb` or the existing table, centered under the bulb.
  2. Add two pairs of school shoes, one school ID card, a single bangle and a bus pass in separate small object groups; **needs sourcing/modeling**; arrange across the box lip and tabletop, not as a pile.
  3. Add the brass key hook and one empty hook on the stair-side wall; hooks **need sourcing**, around 1.5 m; let the empty hook imply a missing item without text.
  4. Add a few labeled shoeboxes to the lower shelf using `11_psx-retro-interior-pack\props\box.glb`; handwritten labels **need sourcing** as texture cards.
  5. Keep one simple bucket (`11_psx-retro-interior-pack\props\bucket.glb`) in the damp corner, away from the clue composition.
- **Story detail:** Arham's childhood photograph lies face-down at the bottom of the box and is revealed last; the other objects are already recognizable before it is turned.
- **Remove:** extra empty shelving, the chair intruding into the sightline, and loose clutter that hides the school ID/bangle/bus pass. Retain the brick, one bulb and a clear route back to the stair.

## Part 3 — The house over the night

Each change is a single authored state change tied to a beat. Keep three or fewer at each time step; the fear comes from noticing a learned room has changed.

| Moment | Change (max 3) | Story beat |
|---|---|---|
| Evening arrival | Dining: keep two full places set; Chacha's second place remains untouched until Arham sits. | Dinner for two; “I always cook for two.” |
| Evening arrival | Living room: TV changes from ordinary program to missing-residents report during the hard cut; keep the room and furniture fixed. | Act 1 cut to TV news. |
| Evening arrival | Porch/front yard: gate and door stay open/ordinary; flyer is visible from the approach but not highlighted. | Arham arrives at 12 Briar Lane. |
| After police visit | Front door: deadbolt is visibly thrown, with a narrow strip of porch light cut off by the closed door. | Farhan's half-question; Arham locks the door. |
| After police visit | Upstairs hall: Chacha is standing still at the dark turn; on the return after the line, leave the same lamp and chair but remove him. | “The house makes sounds when it is hungry.” |
| After police visit | Kitchen/dining: one covered portion has moved from the fridge to the counter; second place remains set. | Arham heats leftovers and takes the food upstairs. |
| After blackout | Living room: TV is dead and dark; its faint rectangle no longer supplies ambient light. | Blackout; Arham wakes in a dead house. |
| After blackout | Bedroom: Chacha's bed is empty and cold; brass cellar key sits alone on his desk. | He is gone; key discovered. |
| After blackout | Kitchen/garden route: front door chain is visible, kitchen window is left open, and one narrow blood trail leads to the cellar/garden. | Chained front door, kitchen-window escape, blood trail and distant figure. |

## Part 4 — Ranked 15 highest-impact changes

Ranked for identity, domestic believability and story readability per effort. Paths refer to the asset root noted above; “needs sourcing” means source CC0 or model. M/S/L are rough production effort for modeling, placement and a phone-scale visual pass.

| Rank | Change | Effort | Asset path |
|---:|---|:---:|---|
| 1 | Front yard: replace attached garage and gabled silhouette with a compact flat-parapet facade and boundary wall; position the gate on the street edge. | L | `01_House\Models\House.fbx` (rework base) + **needs sourcing/modeling** for Pakistani facade/gate |
| 2 | Porch: replace fanlight entry with plain wood door and grille; add number “12” beside latch at 1.5 m. | M | `11_psx-retro-interior-pack\geometry\doorWood.glb` + **needs sourcing/modeling** for grille/number plate |
| 3 | Kitchen: replace Western oven/range with two-burner hob and visible gas cylinder under the rear counter. | M | **needs sourcing/modeling**; existing `11_psx-retro-interior-pack\props\pot.glb` can dress the burner |
| 4 | Dining: make two-place setting the first clear household routine; add steel dish/jug to table center. | S | `11_psx-retro-interior-pack\props\plate.glb`, `11_psx-retro-interior-pack\props\pot.glb`, `11_psx-retro-interior-pack\props\cup.glb` |
| 5 | Living room: replace flat screen with the PSX CRT/VCR setup as the news focal point. | S | `27_PSX Retro TV Setup\GLB\Retro_TV.glb`; `27_PSX Retro TV Setup\GLB\TV_Stand.glb`; `27_PSX Retro TV Setup\GLB\VCR_Player.glb` |
| 6 | Living room: remove one matching sofa and add a charpai/low woven seat along the wall, away from the TV sightline. | M | **Needs sourcing/modeling** for charpai; retain one current sofa temporarily |
| 7 | Dining: add fictional family portrait and a second empty photo frame on the wall/sideboard at 1.5 m. | S | `11_psx-retro-interior-pack\props\painting.glb` + **needs sourcing** for fictional photo textures |
| 8 | Garden: add metal back gate/fence that frames the silent figure at a distance; keep it behind, not beside, the blood trail. | M | **Needs sourcing/modeling**; inspect `04_Neighborhood\Models\models.fbx` first for a compatible fence piece |
| 9 | Hall: add one warm wall lamp at the stair turn to create a readable light pool and a dark reveal beyond. | S | `11_psx-retro-interior-pack\props\wallLight.glb` |
| 10 | Kitchen: remove pizza box, add covered leftovers and tea tray to establish Chacha's cooking routine. | S | `11_psx-retro-interior-pack\props\plate.glb`; `11_psx-retro-interior-pack\props\pot.glb`; `11_psx-retro-interior-pack\props\cup.glb` |
| 11 | Living room: add a folded prayer mat and rehal in one clean, quiet corner; keep it away from the blood path. | M | **Needs sourcing/modeling** |
| 12 | Upstairs hall: add a fictional family-photo strip with one frame turned toward the landing. | S | `11_psx-retro-interior-pack\props\painting.glb`; `11_psx-retro-interior-pack\props\painting2.glb` + **needs sourcing** for images |
| 13 | Bedroom: replace office chair/monitor setup with a plain wooden chair and a family photo; leave the desk for the cellar key. | S | `11_psx-retro-interior-pack\props\chair.glb`; `11_psx-retro-interior-pack\props\painting.glb` + **needs sourcing** for photo |
| 14 | Cellar: make the box contents readable as separate personal objects, then reveal Arham's photo at the bottom. | M | `11_psx-retro-interior-pack\props\box.glb` + **needs sourcing/modeling** for school ID, bangle, shoes, bus pass and photo |
| 15 | Front yard: replace ornamental hedge rhythm with a modest boundary wall, bilingual colony plaque and small gate flyer. | M | **Needs sourcing/modeling** for wall/plaque/flyer; `04_Neighborhood\Texture\Plants.png` only for a small compatible plant |

## Acceptance pass for this plan

Before treating placements as final, take normal-exposure gameplay-camera captures at phone viewing size for the eight requested rooms and cellar; the supplied hall image needs a corrected exposure capture. Check that route edges, faces, clue silhouettes and bilingual text remain readable without raising global brightness. Compare ordinary evening against the two later house states and ask an unfamiliar player what changed before showing them captions. Verify CC0/source terms for any acquired asset; verify all reuse terms for supplied packs before shipment.
