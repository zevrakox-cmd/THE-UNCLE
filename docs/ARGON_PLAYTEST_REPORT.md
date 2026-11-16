# THE UNCLE — Argon Playtest Analysis, Root-Cause Report & Asset Prep (16 Nov 2026)

**Agent:** Argon (Graphics, Performance Analysis & Asset Prep — read-only on `scripts/` and `scenes/`)  
**Project:** `G:\Games For Playstore\the-uncle` (`feature/phase-c-gameplay-quality`, Godot `4.7.2-stable`)  
**Checklist Basis:** `docs/PLAYTEST_2026-11-16.md`, `docs/AAA_PLAN.md`, `docs/TODO_USER_REQUESTS.md`, `docs/SFX_UNIQUE_MAP.md`, `docs/COLLISION_AUDIT.md`  

---

## 1. Executive Summary

- **Visual & Simulation Blockers Verified:** All **79 playtest screenshots** (`6` from `2026-11-15`, `73` from `2026-11-16`; `020533.png` is `135 B` corrupt/empty) were inspected directly alongside live headless probes in Godot `4.7.2`. The top P0 defects all share tight mechanical root causes:
  1. **Flashlight (`SpotLight3D`) fires straight backward (`+Z`) behind the camera** because `player_controller.gd:774,790` uses the `-X` grip tail (`bounds.position.x`) and rotates `+PI*0.5` onto `-X` even though `FlashLight_001.glb` has its lens on `+X` (`r=0.0369 m`) and grip on `-X` (`r=0.0241 m`).
  2. **Wet outdoor shader (`psx_world.gdshaderinc:82-98`) turns tarmac, garage apron, and grass black/mirror-like** by multiplying albedo by `0.58 - 0.12 * puddle`, clamping `ROUGHNESS <= 0.22`, and boosting specular to `0.75`.
  3. **Petrol station ground, road, and restroom (`Bathrooms`) are deleted on load** because `station_opening.gd` `KEEP_RECT` clips at `x <= 21.0` and `lb.size > 60` + `DROP_WORDS` cull `58/960` meshes.
  4. **Books, magazines, and rotary phones wobble/warp** (`foliage_wind.gdshader`) because `house_model_setup.gd` treats `TRANSPARENCY_ALPHA_DEPTH_PRE_PASS` materials as foliage wind cut-outs.
  5. **Floating tableware & notes + sky-high kitchen collision boxes:** `HouseCollision` (`529` boxes, `156` orphan flags) wraps entire L-counters/sofas in solid AABBs, while `AuthoredNotes` spawns thick `Book_02` hardcovers vertically inside doors/sills and raw kitchen utensils hang `+4.5` to `+125.1 cm` above surfaces.
  6. **Untextured/icy monster death scare:** `CharacterAppearance.apply()` requires `mi.skin != null` and `original is StandardMaterial3D`, silently failing on `UncleNadeemActor` (`ShaderMaterial(psx_opaque_2s.gdshader)`) and `Uncle_Ravi.fbx` (`skin=false`).
  7. **Performance:** First-load / arrival spikes hit **`5,099` draw calls (`589,757` prims)** and **`8,060.41 ms` max frame**, while `BakedLight` logs **`0 / 477` captive meshes baked** due to a `100.0 m` X coordinate shift (`374.65` baked vs `274.65` live).
- **CC0 Asset Batch Ready:** 26 verified phone-friendly `.glb` models (`48`–`5,599` tris props, `13,743` tris 53-joint humanoid), `5` clean `1K-JPG` ground PBR sets, `1K` roti/salan food PBR sets, and `46` CC0 Quaternius humanoid animations were prepared, grounded (`minY=0.000`), licensed (`LICENSE.txt` per folder), and logged in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`.

---

## 2. Complete Playtest Screenshot Audit (79 Files)

### 2.1 Frame-by-Frame Table

| Screenshot File | Where in Game | What is Wrong | Likely Node / Mesh | Playtest Item | Suggested Fix |
|---|---|---|---|---|---|
| `Screenshot 2026-11-15 174812.png` | Chachu living room | Black triangular/wedge gap at wall-ceiling corner above TV (`GULLDAN 24 NEWS`) | `Casa` / `LivingRoom` ceiling-wall corner seam above TV | P1 Ceiling seam | Seal missing/flipped ceiling corner polygon or add dark trim cornice mesh above TV wall |
| `Screenshot 2026-11-15 181320.png` | Windows desktop | Non-game IDM popup (`localhost:1927` `Willow_en-asrm_F_1.wav` duplicate dialog) | — (external tool) | N/A (not game) | Ignore (Windows capture outside game) |
| `Screenshot 2026-11-15 181329.png` | Windows desktop | Non-game IDM firewall error popup (`127.0.0.1:1927`) | — (external tool) | N/A (not game) | Ignore (Windows capture outside game) |
| `Screenshot 2026-11-15 201029.png` | Chachu kitchen | Tea tray (`plate2`) and 2 mugs (`cup`, `cup2`, white cup upside-down) float mid-air off counter edge | `plate2`, `cup`, `cup2` / `SetDressing` tea tray | P0 Floating props | Snap tray + upright cups cleanly onto real counter top (`dinner_serving.gd` / `house_model_setup.gd`) |
| `Screenshot 2026-11-15 201519.png` | Night interior | Flashlight (`FlashLight_001.glb`) lens visible in hand, zero forward beam | `SpotLight3D` on `FlashlightModel`, `player_controller.gd:774,790` | P0 Invisible torch | Point `SpotLight3D` out of `+X` lens face toward `-Z` camera forward and raise energy/specular |
| `Screenshot 2026-11-15 205117.png` | Petrol station exterior | Entire ground outside canopy & forecourt road is pitch-black void; restroom invisible | `Ground`, `Road`, `Road_001`, `Bathrooms` dropped in `station_opening.gd` | P0 Station void | Keep `Ground`, `Road*`, `Bathrooms`, `Trees*`, `Bushs*` in `station_opening.gd` filter |
| `Screenshot 2026-11-16 013616.png` | Petrol station forecourt | Sidewalk curb drops off into black abyss; floating pole/sign box & pump nozzles | `Ground`, `Road`, `sign_*`, `Bathrooms` dropped | P0 Station void | Expand `KEEP_RECT` & exempt ground/road/bathroom groups from size cull |
| `Screenshot 2026-11-16 013623.png` | Station canopy edge / road | Flat dark void past curb (`38 m` marker), heavy rain streaks, red HUD bar top-right | `Ground`, `Road_001`, `StaminaBarFinal` / HUD bar | P0 Station void / HUD | Restore station terrain + anchor/hide stamina bar until captive chase or sprint |
| `Screenshot 2026-11-16 013733.png` | Intro car drive | Bright white rain blobs on windshield; tarmac reads flat metallic blue-grey sheet | Car windshield overlay, `psx_world` `wet_asphalt` shader | P1 Drive rain / wet road | Soften windshield drop alpha/tint; raise road `ROUGHNESS` floor from `0.22` to `>=0.38` |
| `Screenshot 2026-11-16 014014.png` | Briar Lane exterior front | Asphalt driveway nearly black/reflective; front yard grass reads black next to lit porch | `AsphaltDamaged*`, `grass_soil*`, `psx_world` `wet_asphalt` | P0 Dark ground | Reduce albedo darkening (`0.58 -> 0.80`) & apply `assets/ground/asphalt/` + `grass/` PBR sets |
| `Screenshot 2026-11-16 014026.png` | Night roadside / trees | Near-total black frame with vertical blue/amber streaks; zero ambient moon/fill readability | `Trees*`, `NightSky` / `DirectionalLight3D` moon | P1 Night visibility | Add subtle cold moonlight directional rim & soften dense tree shadow crush |
| `Screenshot 2026-11-16 014033.png` | Chachu front car / hedge | Oversized white rain splash ring hovering next to parked car hood & brick porch; black yard | `SplashRings` (`rain_fx.gd`), `grass_soil` | P1 Rain rings / ground | Shrink splash decal scale (`~0.25 m` max) and tone alpha to soft grey `0.22` |
| `Screenshot 2026-11-16 014114.png` | Chachu foyer entry | Tall vertical brown door leaf/slat curtain cuts through left third of doorway as Noor enters | `Door` / foyer hinged entrance door (`(2.06, 1.94, -1.66)`) | P1 Foyer door clip | Fix foyer door swing angle (`+90` vs `-90`) and hinge offset so open leaf sits flush against wall |
| `Screenshot 2026-11-16 014133.png` | Chachu foyer -> living room | Same vertical brown door panel still fills left 35% of screen view | `Door` (open swing intersecting camera corridor) | P1 Foyer door clip | Swing entrance door outward or clamp open angle cleanly against foyer jamb |
| `Screenshot 2026-11-16 014146.png` | Chachu backyard / patio | Pitch-black ground slab reflecting two blazing white specular point orbs (wet mirror artifact) | `grass_soil*`, `AsphaltDamaged*`, `psx_world` (`specular=0.75`) | P0 Black metallic yard | Clamp outdoor wet `ROUGHNESS >= 0.42` for grass/soil & cap wet `SPECULAR <= 0.48` |
| `Screenshot 2026-11-16 014206.png` | Chachu exterior porch | Whole yard around porch/car is near-black void; only porch doorway warm-lit (`12 m` marker) | Exterior `grass_soil*`, missing moon bounce fill | P0 Dark yard | Add dim cold moonlight fill (`0.08–0.12` energy) & matte PBR grass textures |
| `Screenshot 2026-11-16 014210.png` | Exterior car / driveway at night | Near-black exterior with faint blue glossy car reflection bands on wet floor | `AsphaltDamaged*`, `Car` reflections | P0 Dark/metallic ground | Fix `wet_asphalt` albedo/roughness clamp & apply `Asphalt031` normal/roughness variation |
| `Screenshot 2026-11-16 014219.png` | Chachu kitchen island | `Pot_lid_02` (`+9.5 cm`), plates (`plate2`), cups (`cup`) float cleanly in mid-air above island & back counter | `Pot_lid_02`, `plate2`, `cup`, `Plate`, `Plate_01` | P0 Floating kitchenware | Raycast-snap all kitchen props in `house_model_setup.gd` / `dinner_serving.gd` onto counter collider top |
| `Screenshot 2026-11-16 014224.png` | Chachu kitchen stove/counter | Tea tray + red/white cups hover past island edge beside stove; pot lid & toaster float (`6 m` marker) | `plate2`, `cup`, `cup2`, `Pot_lid_02`, `Toaster*` | P0 Floating kitchenware | Offset tray inward away from island overhang & settle all cookware to `y = counter_top` |
| `Screenshot 2026-11-16 014229.png` | Chachu kitchen island gap | Close-up under stove/island showing dark counter gap and faint floating/invisible glass juicer | `Blender_Vaso` (`alpha=0.35`, `tex=none`, `+16.0 cm`), `Kitchen` | P1 Invisible juicer / gaps | Give `Blender_Vaso` opaque/frosted glass texture + cap (`Blender_Tapa` `+46.9 cm`) and snap to counter |
| `Screenshot 2026-11-16 014246.png` | Chachu open fridge (`Close the Fridge`) | Fridge interior is blown-out pure white (`albedo=(1,1,1)` + point light) clipping shelves and items | `Refrigerator_001`, fridge interior light | P1 Blown-out fridge | Lower fridge interior albedo to `(0.55, 0.57, 0.59)` & light energy `<= 0.35`; swap to `fridge_two_door.glb` |
| `Screenshot 2026-11-16 014333.png` | Upstairs bedroom (`DOWNSTAIRS 11 m`) | Open wardrobe/closet doorway is a pitch-black lightless rectangular void behind lamp | `Wardrobe*` / upstairs closet recess | P1 Black closet recess | Give closet interior dark wood albedo (`>= 0.14`) and slight ambient bounce / faint spill |
| `Screenshot 2026-11-16 014336.png` | Upstairs nightstand | Black rotary telephone (`Phone_01`) edges warp/sway subtly like foliage (`-0.2 cm` float) | `Phone_01` using `foliage_wind.gdshader` | P0 Moving props | Remove `TRANSPARENCY_ALPHA_DEPTH_PRE_PASS` / skip `foliage_wind` on non-plant props |
| `Screenshot 2026-11-16 014345.png` | Upstairs nightstand (angle 2) | Same rotary phone (`Phone_01`) noticeably skewed/sheared compared to `014336.png` | `Phone_01` (`foliage_wind.gdshader` vertex offset) | P0 Moving props | Disable `foliage_wind.gdshader` on `Phone`, `Phone_01`, `Magazines`, `Book_*` |
| `Screenshot 2026-11-16 014358.png` | Hallway Dadi portrait | Dadi painting texture too small/misaligned inside wooden frame; bright colored edge strips peek on right | `painting2.glb` (`CANVAS_UV` crop mismatch) | P1 Framed art UV border | Fix UV rect scale / backplate color on recessed frame canvas so portrait fills inner rabbet flush |
| `Screenshot 2026-11-16 014418.png` | Exterior backyard / driveway from window | Pitch-black rain-streaked surface with bright white twin specular dots from wet shader | `grass_soil*`, `AsphaltDamaged*` (`wet_asphalt`) | P0 Black metallic ground | Raise outdoor ground base roughness and apply `assets/ground/grass/` & `mud/` textures |
| `Screenshot 2026-11-16 014451.png` | Chachu dining table (dinner) | Chachu's left arm/torso clips right through chair backrest; cereal box/Froot Loops bowl next to blocky flat plates/food | `Cereal_bowl_001`, `Plate*`, Chachu seat offset, `ServingBowlSalan` | P1 Food quality & Chachu clip | Adjust Chachu seated offset (`+0.12 m` forward); replace tableware/food with `assets/food/` GLBs |
| `Screenshot 2026-11-16 014523.png` | Dining plate (`E Take a bite`) | Plate is flat white octagon; curry (`ServingBowlSalan` `+7.6 cm`) looks like glossy brown meatballs/blobs on top of flat roti disc | `Plate*`, `ServingBowlSalan`, low-poly roti disc | P0 Real roti & salan | Replace w/ `assets/food/bowl_salan.glb`, `roti_stack.glb`, and `plate_dinner_set.glb` (`1K` PBR) |
| `Screenshot 2026-11-16 014544.png` | Dining plate closeup (`Take a bit`) | Close-up highlights extreme shiny red-brown specular blobs on curry & clipped prompt text scale | `ServingBowlSalan` high specular / flat roti disc | P0 Real roti & salan | Apply `salan_roughness.jpg` / `roti_albedo.jpg` and settle curry inside recessed bowl |
| `Screenshot 2026-11-16 014612.png` | Dining chair look-down (`Take a bite`) | Looking through wooden tabletop at patterned chair cushion while prompt still triggers `"Take a bite"` | Dining table/chair proximity + interact ray (`2.5 m`) | P1 Prompt bleed / seat clip | Restrict food interact trigger to plate/food hitbox & prevent interaction through table slab |
| `Screenshot 2026-11-16 014653.png` | Chachu living room sofa | Flat bright-white untextured blocky polygon sofa cushions with hard facet seams | `Armchair_17_001` / `Sofa*` | P1 Sofa detail / shading | Apply subtle woven linen/cotton albedo + roughness map & smooth normals on cushions |
| `Screenshot 2026-11-16 014704.png` | Living room ottoman (`Moda` magazine) | `"Moda"` `Magazines` floats slightly (`+0.9 cm`) and shears across white cushion (`foliage_wind.gdshader`); subtitles overlap edges | `Magazines` (`foliage_wind.gdshader`), `Armchair_17_001` | P0 Moving magazines | Strip `foliage_wind.gdshader` from `Magazines` & add static contact drop shadow |
| `Screenshot 2026-11-16 014708.png` | Living room ottoman (frame +4s) | `Magazines` texture visibly stretched/tilted differently vs `014704.png` from continuous wind vertex displacement | `Magazines` (`wind_strength=0.035`) | P0 Moving magazines | Restrict `foliage_wind` strictly to exterior tree/shrub/fern meshes |
| `Screenshot 2026-11-16 014711.png` | Living room ottoman (frame +7s) | Magazine spine continues undulating sideways over white ottoman cushion | `Magazines` (`wind_strength=0.035`) | P0 Moving magazines | Same (`house_model_setup.gd` material whitelist) |
| `Screenshot 2026-11-16 014714.png` | Living room ottoman (frame +10s) | Magazine tilted in opposite phase across cushion | `Magazines` (`wind_strength=0.035`) | P0 Moving magazines | Same |
| `Screenshot 2026-11-16 014738.png` | Hallway Ayat-ul-Kursi frame | Gold calligraphy artwork leaves multi-colored gap/strip peeking around left, right, and bottom inner edges | `painting2.glb` (`CANVAS_UV` bleed) | P1 Framed art UV border | Crop UV margin inside frame bevel (`inset 2%`) & fill inner mat with dark velvet backing |
| `Screenshot 2026-11-16 014742.png` | Hallway Young Chachu portrait | Portrait stops short of wooden frame rabbet with pale grey gap strip along inner bottom/right sides | `painting2.glb` (`CANVAS_UV` offset) | P1 Framed art UV border | Scale inner canvas mesh `1.06x` or fix UV bounds on `painting2.glb` |
| `Screenshot 2026-11-16 014751.png` | Kitchen fridge door (`Take Leftovers...`) | Thick dark `Book_02` hardcover sticks upright out of middle of closed fridge door instead of magnet note | `AuthoredNotes` note mesh (`Book_02` used for `"For later"`) | P0 Book used for note | Replace note mesh with `assets/props/diary/loose_note_yellow.glb` / flat paper card |
| `Screenshot 2026-11-16 014804.png` | Kitchen fridge closeup (`Read: For later`) | Huge `Book_02` hardcover clipped half inside grey fridge door panel | `AuthoredNotes` (`"For later"` hardcoded pos/mesh) | P0 Book used for note | Swap to thin `loose_note_yellow.glb` (`120` tris) flush against fridge door face |
| `Screenshot 2026-11-16 014815.png` | Kitchen counter / microwave | Microwave front door is flat opaque peachy-tan rectangle (can't see inside), pasta leftovers loose on counter | `Microwave_door_02` opaque material, leftover pasta mesh | P1 Microwave door | Swap to `assets/props/fridge_oven/oven_microwave.glb` (translucent glass window + hinged `Door`) |
| `Screenshot 2026-11-16 014822.png` | Kitchen overhead (walked on counter!) | Player stands **on top of tall kitchen collision AABB** looking straight down at counter, floating `Plate` (`+69.7 cm`) & green timer | `HouseCollision` `Kitchen` AABB `(1.624, 1.019, 3.837)` / `Plate` | P0 Collision in air / timer | Trim/split L-counter colliders cleanly & move green timer text into microwave LCD or hide world-space label |
| `Screenshot 2026-11-16 014826.png` | Kitchen overhead (angle 2) | Elevated viewpoint above counter (`HouseCollision` step-up) with hovering white plate over burner & green text | `Kitchen` AABB / `Plate` / `Microwave` timer | P0 Collision in air | Fix `SOLID_PREFIXES` compound AABB box-filling & lock player against hopping onto counters |
| `Screenshot 2026-11-16 014833.png` | Kitchen counter (`"Who could that be..."`) | Microwave door still opaque glowing peach panel with green timer readout outside | `Microwave_door_02`, world-space timer Label3D | P1 Microwave door | Use `oven_microwave.glb` with recessed turntable + glass window |
| `Screenshot 2026-11-16 014843.png` | Kitchen overhead (dimmer light) | Same overhead view standing on elevated `Kitchen` / `Kitchen_01` AABB (`0.40 m` squeeze) looking down | `HouseCollision` `Kitchen` + `Kitchen_01` | P0 Collision in air | Replace whole-mesh AABB with per-child OBB or lower counter step exclusion (`layer`) |
| `Screenshot 2026-11-16 014956.png` | Kitchen sink window (`Read: Have you seen him?`) | Dark thick `Book_02` hardcover embedded vertically through window sill glass beside potted plant | `AuthoredNotes` (`"Have you seen him?"` at `(4.44, 1.4, 0.35)`) | P0 Note as floating book | Swap to flat `assets/props/diary/loose_note_a4.glb` resting horizontally on sill (`y = sill_top`) |
| `Screenshot 2026-11-16 015045.png` | Garage interior doorway | Garage shutter door is a near-black glossy slab (`Garage_Door*`); floor dark & glossy | `Garage_Door*` (`psx_world`), `ConcreteBare` | P0 Dark/metallic garage | Apply matte `assets/ground/wet_concrete_garage/` (`Concrete034`) & lighten shutter wood/metal |
| `Screenshot 2026-11-16 015050.png` | Garage wide interior | Concrete floor behaves like dark oil/glass mirror reflecting overhead bulb (`Std(rough=0.35)`) | `ConcreteBare` (`rough=0.35`), shelving & tool silhouettes | P0 Metallic garage floor | Set dry indoor garage concrete roughness `>= 0.85` & apply `Concrete034` normal + AO |
| `Screenshot 2026-11-16 015119.png` | Kitchen open fridge (wide) | Fridge interior totally overexposed pure white + dark `Book_02` hardcover hovering awkwardly on inner bottom shelf | `Refrigerator_001` emissive/light blowout + `AuthoredNotes` | P0 Fridge light & book | Clamp fridge interior albedo `(0.55)` & swap floating book for `loose_note_yellow.glb` |
| `Screenshot 2026-11-16 015135.png` | Chachu sleeping in bedroom | Chachu lies rigid as a mannequin on top of covers **still wearing dirty outdoor boots/clothes**; clock `16:20` | `UncleNadeem` sleep pose, bedroom clock | P2 Sleep stiffness / shoes | Use `Sitting_Idle_Loop` -> reclined sleep blend & hide/swap shoes cleanly or pull sheet cover over legs |
| `Screenshot 2026-11-16 015151.png` | Exterior upper window / garage roof | Black exterior void over driveway and roof eaves; sharp white point-light/wet-shader glare on driveway | `AsphaltDamaged*`, `grass_soil*`, `psx_world` | P0 Dark yard / garage | Apply `assets/ground/asphalt/` & `grass/` + tune wet roughness floor `>= 0.38` |
| `Screenshot 2026-11-16 015215.png` | Bedroom desk (`Read: Dadi's card`) | White card placed flat near open `Book_06` (`foliage_wind` risk), readable prompt OK | `DadiCard` + `Book_06` | P0 Check note & books | Ensure `Book_06` is excluded from `foliage_wind` & swap note card to textured `loose_note_a4.glb` |
| `Screenshot 2026-11-16 015217.png` | UI Note overlay (`Dadi's card`) | Centered card text reads cleanly (`"For my sons..."`), very dark empty border around card | Note UI card panel | OK / Polish | Optionally tint panel with subtle aged paper vignette texture (`Paper003`) |
| `Screenshot 2026-11-16 015258.png` | Upstairs closet ceiling view | Closet clothes are a flat 2D hanging-shirt photo texture stretched across shelf backing (`Closet` has NO collider!) | `Closet*` / `clothes` plane, `house_collision_builder.gd` | P1 Closet cutout & collision | Add `"closet"` & `"bathroom_cabinet"` to `SOLID_PREFIXES` (frames only, keep open recess) |
| `Screenshot 2026-11-16 015302.png` | Upstairs bedroom closet / ceiling | **White circular rain ripple ring (`SplashRings`) spawning indoors** right in front of wardrobe/ceiling | `RainFX` / `SplashRings` (`rip_amt=180`) | P0 Rain indoors | Skip splash ring spawns when raycast/bounds inside Chachu house (`abandoned` & `chachu` roofs) |
| `Screenshot 2026-11-16 015308.png` | Upstairs bedroom / TV angle | Giant black lightless wardrobe block on left obscures doorway; TV on right dark & tiny | `Wardrobe*`, `Television*` | P1 Dark wardrobe | Add subtle interior/trim albedo (`>=0.14`) and verify `HouseCollision` stops walking through closet doors |
| `Screenshot 2026-11-16 015420.png` | Player (Noor) sleeping in bed | Noor (`Character_12.fbx`) stiffly hovering T-plank-straight in **shorts, t-shirt & flip-flops** on tiger/floral bed | `Character_12` sleep pose (`sleep_sequence.gd`) | P2 Sleep model / clothes | Swap/clothe full-length shalwar-kameez or pyjama body (`assets/characters/player_body/`) + cover w/ blanket |
| `Screenshot 2026-11-16 015450.png` | Bedroom blackout (`"Nothing. Must be..."`) | Flashlight raised in right hand toward white wall/door — **zero beam hits wall**; red stamina/HUD outline box top-right | `Flashlight` (`SpotLight3D` aimed `-X` = `+Z`), `StaminaBarFinal` | P0 Invisible torch / HUD | Fix `player_controller.gd:774,790` `+X` lens forward vector & hide uninitialized HUD box |
| `Screenshot 2026-11-16 015531.png` | Bedroom window at blackout | Looking at night window in rain — held torch casts zero light on windowsill/table; faint glow outside only | `SpotLight3D` backward aim (`+Z`) | P0 Invisible torch | Fix torch aim + raise `flashlight_energy` (`0.26 -> 1.4+`) & `light_specular` (`0.0 -> 0.5`) |
| `Screenshot 2026-11-16 015538.png` | Bedroom window (exterior figure check) | `"Someone's at the gate. In the rain."` — looking down toward yard/gate, pitch-black ground hides gate figure completely | Exterior yard darkness, broken torch beam | P0 Dark yard / torch | Fix yard moonlight + matte ground + place cold lamp rim on gate figure |
| `Screenshot 2026-11-16 015554.png` | Bedroom nightstand (`Pick up Brass Cellar Key`) | Prompt says `Pick up Brass Cellar Key`, but **key is invisible / too tiny/unlit in dark**, torch casts no beam onto nightstand | Missing visible key contrast + backward `SpotLight3D` | P0 Key readability / torch | Place `assets/props/padlocks_keys/key_brass.glb` (`9.8 cm`) + subtle metallic glint & working torch |
| `Screenshot 2026-11-16 015724.png` | Cellar workbench | Cardboard box, scattered photos, `گھر والے` Urdu paper & blood splash visible; torch still casts no specular/beam | Cellar table light vs dead torch `SpotLight3D` | P0 Torch beam | With backward torch fixed, beam will dramatically illuminate workbench blood & photos |
| `Screenshot 2026-11-16 015734.png` | Cellar knockout screen | Total black transition frame with white crosshair & tiny phone icon badge `2` top-left | Fade / knockout cutscene overlay | P2 Black screen UX | Hide crosshair & notification badge cleanly during blackout/knockout fade |
| `Screenshot 2026-11-16 015821.png` | Captive house spawn (`Search the chest`) | Flashlight lit at bottom-right yet walls 2 m ahead stay in blue fog darkness (`beam aimed backward`); bare room | `SpotLight3D` + captive bedroom dressing | P0 Torch / sparse room | Fix torch direction & dress captive spawn room with grime decals, torn carpet, floorboards |
| `Screenshot 2026-11-16 015858.png` | Captive house hallway/closet | Freestanding bright white door / slatted closet looks floating/unframed against dark room | Captive white `Puerta` / `Closet` contrast | P1 Floating white door | Weather/darken door albedo (`0.72`) and ground doorframe jambs (`y = floor_y`) with baseboard skirt |
| `Screenshot 2026-11-16 015902.png` | Captive hallway (dark doorway) | Doorway/bookshelf shadows crush into near-black even with torch raised directly at them | `SpotLight3D` backward aim | P0 Invisible torch | Fixing torch forward vector immediately fixes dark-room navigation |
| `Screenshot 2026-11-16 015910.png` | Inventory screen (`YOUR PHONE`) | Slot thumbnail shows yellow screen, **3D inspect model shows flat matte grey rectangular brick (back casing up)** | `PSX_MOBILE_000.glb` (`s1` screen normal `(0, -1, 0)` face-down in `_flattest()`) | P0 Grey slab phone | Rotate `PSX_MOBILE_000.glb` `PI` around X/Z so screen normal `(0,+1,0)` faces camera/inspector |
| `Screenshot 2026-11-16 015933.png` | Captive interior doorway (`Open Door`) | **White rain splash rings AND diagonal white rain streaks spawn INSIDE hallways & on door frame** | `RainFX` (`drops=1300`, `rip_amt=180`), `Casa` `s5(Techo)` | P0 Rain indoors | Keep `RainShield` covering full `Casa` footprint + cull splash rings inside interior house AABB |
| `Screenshot 2026-11-16 015947.png` | Captive hallway / side lamp | Floating bright white closet/door standing in dark corridor; faint rain specks indoors | Captive door / closet (`AB Closet*`) | P0 Rain indoors / white door | Tune interior albedo + splash culling |
| `Screenshot 2026-11-16 015958.png` | Captive washroom | Giant opaque stained-white rectangular **`Cortina*` curtain plane slices down middle of bathtub** (`Bañera`) | `Cortina`, `Cortina_002..005`, `Cortinas*` | P1 Washroom curtain bug | Free/hide overlapping `Cortina*` planes or move cleanly along tub outer rim with cloth folds + alpha |
| `Screenshot 2026-11-16 020119.png` | Captive living/dining room (`"I can see you!"`) | Heavy **diagonal rain streaks & 4+ white circular ripple rings cover living-room table and parquet floor** indoors | `RainFX` + missing roof/shield coverage (pre-fix `RainShield=NULL` state) | P0 Rain indoors | Ensure `RainShield` covers all rooms (`Casa` AABB) & block splash ring spawn above interior floors |
| `Screenshot 2026-11-16 020139.png` | Captive hiding closet (`[ HIDING ]` `Leave the closet`) | Camera inside closet clips straight into nearby wooden table/wall geometry while showing pitch-black corridor | Closet hiding spot origin inside adjacent mesh | P1 Hiding closet clip | Move hiding camera anchor `0.15 m` inside closet interior & check clearance from wall/table |
| `Screenshot 2026-11-16 020249.png` | Captive hiding spot under table (`Leave the closet`) | Player hiding under dining table sees **`[HIDING]` + wrong prompt `Leave the closet`** (label copy-paste bug) | Hiding spot prompt config for table spot | P1 Wrong hide prompt | Change table hiding spot exit prompt text to `"Come out from under the table"` |
| `Screenshot 2026-11-16 020319.png` | Captive stairs (`Hide in the closet`) | Closet sitting awkwardly beside open staircase void; prompt `Hide in the closet` triggers from stair landing; broken handrail gap | Stairs handrail + closet proximity trigger | P1 Stairs handrail / hide bleed | Close staircase balustrade rail seam & require line-of-sight to closet front to trigger hide prompt |
| `Screenshot 2026-11-16 020323.png` | Captive boarded staircase (`Boards nailed across the stairs`) | Flat smooth brown untextured horizontal planks blocking stairs (`34.5x` scaled brown rectangles) + `BAG: Items` label | Procedural brown box planks across stair opening | P0 Flat fake boards | Replace w/ `assets/props/boards/boarded_door_barricade.glb` / `plank_single.glb` (`Planks037A` + nails) |
| `Screenshot 2026-11-16 020431.png` | Captive front brick door (`A boarded door`) | Three solid flat brown boxy planks span brick doorway; white stamina bar stuck top-right (`014014` absent, appears on sprint) | Barricaded front door procedural boxes | P0 Fake boards | Replace w/ `assets/props/boards/boarded_door_barricade.glb` (`Plank_Top/Mid/Bot` separable w/ hammer) |
| `Screenshot 2026-11-16 020442.png` | Captive yard escape (exterior rain) | Pitch-black reflective yard with harsh blue silhouettes in rain; torch casts zero ground light; stamina bar nearly full top-right | Exterior `wet_asphalt` ground, dead torch | P0 Dark yard / torch | Fix torch aim, outdoor wet floor roughness, & ambient moon visibility |
| `Screenshot 2026-11-16 020456.png` | Death jump-scare in rain | **Bright icy-white/cyan untextured boxy polygon torso & arms (`Uncle_Ravi.fbx` / wrong material) with normal brown `Character_01` face stuck on top!** | `guest_stalker` / `CharacterAppearance.apply()` vs `UncleNadeemActor` shader / `Uncle_Ravi.fbx` | P0 Melted untextured scare | Fix `CharacterAppearance.apply()` to support `ShaderMaterial` + `skin=false` or bind `Uncle_Nadeem_monster_baked.png` to all surfaces |
| `Screenshot 2026-11-16 020533.png` | — (corrupt file) | **`135 bytes` (`1x4` empty/corrupt PNG)** — unrenderable capture | OS screenshot aborted on crash/tab | N/A (corrupt PNG) | Exclude (`135 B` truncated OS capture) |
| `Screenshot 2026-11-16 020606.png` | Captive table (`Read: A little rest`) | **Detached bare human forearm & hand (`HunterBody` grab limb) reaches across dark table**, obscuring tiny card | Grab-reach limb from catch sequence + tiny card (`"A little rest"`) | P0 Detached arm / fake card | Reset/retract `HunterBody` IK/reach limb on respawn/night transition; use `diary_open.glb` / `loose_note_a4.glb` |

### 2.2 Summary Grouped by System

- **Flashlight / Player Camera (`4` shots: `201519`, `015450`, `015531`, `015821`):** Beam points backward behind camera (`+Z`) with ultra-low `0.26` energy & `0.0` specular.
- **Outdoor Ground / Petrol Station / Wet Shader (`14` shots: `205117`, `013616`, `013623`, `013733`, `014014`, `014026`, `014033`, `014146`, `014206`, `014210`, `014418`, `015045`, `015050`, `015151`, `020442`):** Station terrain/road/restroom culled on load; `psx_world` `wet_asphalt` turns roads/grass/garage concrete into near-black wet mirrors.
- **Rain Indoors (`5` shots: `015302`, `015933`, `015947`, `020119` + `014033` rings):** White splash rings spawn inside bedrooms/living room/closets, and `RainFX` streaks penetrate `Casa` openings/single-sided roof prior to full room exclusion.
- **Kitchen & House Collision (`6` shots: `014822`, `014826`, `014843`, `015258`, `015308`, `014114`, `014133`):** `SOLID_PREFIXES` creates climbable table-top AABBs (`Kitchen` `3.84 m`), skips `closet*`/`door*`, and foyer entrance door blade juts across corridor.
- **Floating / Warping Props & Notes (`16` shots: `201029`, `014219`, `014224`, `014229`, `014336`, `014345`, `014704..014714`, `014751`, `014804`, `014956`, `015119`, `015215`):** `foliage_wind.gdshader` distorts phones/magazines/books; `AuthoredNotes` spawns thick vertical `Book_02` hardcovers inside doors/sills; un-snapped pots/lids/trays hover `+4.5–125 cm`.
- **Food, Framed Art, Appliances & Inventory (`13` shots: `014246`, `014358`, `014451`, `014523`, `014544`, `014612`, `014653`, `014738`, `014742`, `014815`, `014833`, `015910`, `015958`):** Octagonal dinner plates + glossy meatball-like curry, opaque peach microwave door + floating timer, blown-out white fridge, inner UV border leaks on `painting2.glb`, opaque `Cortina*` slicing bathtub, face-down grey phone inspect slab.
- **Characters, Sleep, Monster Scare & Escape Props (`11` shots: `015135`, `015420`, `015858`, `020139`, `020249`, `020319`, `020323`, `020431`, `020456`, `020606`):** Icy-white untextured death-scare torso, detached grab arm left on desk, stiffly hovering sleepers (with boots/flip-flops/shorts), flat brown box boards blocking stairs & door, closet hiding clip & wrong under-table label.
- **UI / External (`5` shots: `174812`, `181320`, `181329`, `015217`, `015554`, `015724`, `015734`, `020533`):** Ceiling seam above TV, two IDM popups, faint brass key visibility, blackout HUD badge bleed, one corrupt `135 B` OS PNG.

---

## 3. Root-Cause Probes & Exact Measurements

### 3.1 Performance & Storm Rain Cost (P0)

Measured via headless/windowed Godot probes (`evidence/argon/probe_perf_rain.txt`) on `house.tscn` and `c1_harness` (`looks2 high` / `abandoned_house`):

- **RainFX baseline parameters:** `drops = 1300`, `splashes = 90`, `gpu_amt = 1300`, `rip_amt = 180`, `hf_res = 0 (256)`, `hf_mode = 0 (WHEN_MOVED)`.

| Scene & Mode | CPU (ms) | GPU (ms) | Draw Calls | Triangles / Primitives |
|---|---|---|---|---|
| **Captive Interior — Storm ON (`WHEN_MOVED`)** | `0.78 ms` | `4.04 ms` | `94` | `14,340` |
| **Captive Interior — Storm ON (`ALWAYS`)** | `0.82 ms` | `4.08 ms` | `92` | `13,956` |
| **Captive Interior — Storm OFF (`storm_active=false`)** | `0.75 ms` | `4.02 ms` | `91` | `11,356` |
| **Chachu Exterior — Storm ON (`WHEN_MOVED`)** | `3.91 ms` | `9.68 ms` | `953` | `107,399` |
| **Chachu Exterior — Storm ON (`ALWAYS`)** | `3.97 ms` | `9.93 ms` | `566` | `74,262` |
| **Chachu Exterior — Storm OFF (`storm_active=false`)** | `3.09 ms` | `9.14 ms` | `570` | `71,314` |
| **Arrival Load Spike (`ACT 1 — ARRIVAL`)** | `163.03 ms` (`max=8060.41 ms`, `phys=72.76 ms`) | RED (`6.1 fps`, `min_fps=0.1`) | **`5,099`** spike (`1,479` steady RED) | `589,757` prims (`148,886` verts steady) |
| **Captive House Instantiation Spike** | `33.47 ms` (`max=855.40 ms`) | RED | `949` | `103,115` verts |

**Top 3 Performance Costs (Observed):**
1. **Unbatched Scene Draw Calls (`566–5,099` draws) & `BakedLight` Cache Miss (`0 / 477` captive meshes baked):** Station/colony/house props submit `953` steady / `5,099` peak draw calls before static batching/instancing, and `BakedLight` fails to match **any** of the `477` captive house meshes because baked coordinates are offset by **`100.0 m` on X** (`374.65` baked vs `274.65` live).
2. **Synchronous Scene Load & Collision Construction Stalls (`855.40 ms` captive, `8,060.41 ms` arrival, `phys=72.76 ms`):** Instantiating un-decimated FBX packs + dynamically generating `529` `HouseCollision` boxes (`259–485 ms`) in one frame causes multi-second freezes.
3. **Storm GPU Particle & Wet-Shader Pass (`+0.54–0.82 ms` CPU, `+0.54–0.79 ms` GPU on Chachu Ext):** Dropping `1,300` rain particles + `180` ripple rings + wet-asphalt reflection evaluation adds `~0.8 ms` GPU per frame outdoors; switching heightfield from `WHEN_MOVED` (`0`) to `ALWAYS` (`1`) costs an extra `+0.25 ms` GPU outdoors (`9.68 -> 9.93 ms`).

### 3.2 Rain Indoors in Captive House & Interior Ripples

- **Root Cause (`evidence/argon/probe_captive_station.txt`, `abandoned_house.gd:85-90`):**
  1. The captured playtest build (matching commit `7e88165`) had **`RainShield = NULL`**, relying solely on `GPUParticlesCollisionHeightField3D` (`TOP_ABOVE = 12.0 m` vs roof `y ~= 9.4 m`).
  2. Captive `Casa` roof surface **`s5(Techo)`** is single-sided and leaves courtyard/eave gaps around upper rooms, letting particles pass inside. Current branch added `GPUParticlesCollisionBox3D` `RainShield` (`size = (36.51, 12.91, 23.26)`), which blocks new drops in `Casa`.
  3. **White Ripple Rings (`rip_amt = 180`):** Splash rings (`015302.png`, `015933.png`, `020119.png`) spawn via ring scatter without checking whether the XZ footprint lies inside a covered interior (`Chachu` house AABB or `Captive` `Casa` AABB), causing bright white circles indoors.
- **Mesh Names Over Rooms (`Casa` Captive Model):**
  - `Casa` (main shell, surface `s5(Techo)`), `Casa_001`..`Casa_005`, `Piso_001`, `Pared_Baño`, `Pared_Baño_001`.

### 3.3 Collision in the Air, Kitchen/Sofa/Closets & Colony Blockers (`HouseCollision`)

From `evidence/argon/collision_orphans.csv` (`529` colliders total, **`156` flagged orphan/oversized**) & `house_collision_builder.gd`:

1. **Giant Compound AABB Wrapping Open Rooms / Walkways (`SOLID_PREFIXES`):**
   - `Kitchen`: `HouseCollision` pos / `sz = (1.624, 1.019, 3.837)` (solid rectangular block spanning the entire L-shaped counter + open air in front).
   - `Kitchen_01`: `sz = (1.152, 1.008, 2.256)` — leaves only **`0.40 m` walkway** unless `_shift_kitchen_island` runs cleanly, allowing the player capsule to step/climb on top (`014822–014843.png`).
   - `Armchair_17_001`: `sz = (2.571, 1.034, 2.605)` — single solid cube filling the entire U-shaped living room sofa well.
   - `Cupboard_01_003`: `sz = (1.464, 0.996, 1.431)`; `Desk_lamp*`, `Table*`, `Basket_01`, `Shelf_01*` also account for orphan AABB flags.
2. **Closets & Bathroom Cabinets Have ZERO Collision (`col=NONE`):**
   - `house_collision_builder.gd:24-36` `SOLID_PREFIXES` **omits `"closet"` and `"bathroom_cabinet"`**, and line `74` skips `lname.begins_with("door")`.
   - Affected uncollided meshes: `closet_door`, `closet_door_01`, `closet_door_02`, `closet_door_03`, `Bathroom_cabinet`, `Bathroom_cabinet_001`.
3. **Colony Street & Gate Invisible Walls (`house_colony_csv.txt`, `story_quest_director.gd:4669`):**
   - **`32 / 35 Fence*` colliders** generate giant `20.52 x 2.16 x 34.93 m` solid blocks right through houses and the colony center — e.g. **`Fence_003` at `(2.645, 1.012, -10.290)`** (`261` overlaps!).
   - **`Colony_Hedges_006..013`**: `sz = (0.74, 1.56, 27.70)`.
   - **`OuterLimitSouth`** at `z = 51.0` (`sz = (120.0, 14.0, 1.0)`).
   - **`CarEscape/Collision`**: `(20.80, 0.80, 18.00)`, `sz = (2.40, 1.80, 4.80)` remains active even when the escape car is hidden before Act 4.
   - **`ColonyGateBlock`** (`story_quest_director.gd:4669`): still constructs a `StaticBody3D` (`sz = (3.0, 2.6, 0.2)` at `(2.04, 1.7, 6.50)`).

### 3.4 Floating & Moving Props (Exact Vertical Gaps & Shimmer Cause)

Measured in `evidence/argon/probe_details.txt:236-270` and `house_model_setup.gd`:

| Prop / Mesh | Gap to Surface Below | Visual Defect | Root Cause |
|---|---|---|---|
| `Pot_lid_02` | **`+9.5 cm`** | Hovers cleanly above kitchen pot/counter | Untracked utensil never raycast-settled in `house_model_setup.gd` |
| `Blender_Vaso` | **`+16.0 cm`** | Floating & nearly invisible (`alpha=0.35`, `tex=<none>`) | Missing glass texture/rim & high offset |
| `Blender_Tapa` | **`+46.9 cm`** | Floating jar lid far above counter | Detached sub-mesh offset |
| `ServingBowlSalan` | **`+7.6 cm`** | Glossy brown curry blobs hover over octagonal plate | Seated on un-settled plate height (`dinner_serving.gd`) |
| `Plate` / `Plate_01` | **`+69.7 cm` / `+77.9 cm`** | Stacked/stove plates float mid-air (`014822.png`) | Placed relative to counter origin, not settled surface top |
| `Coffee_maker_cup` | **`+4.5 cm`** | Hovers off counter | Un-settled prop |
| `plate2` / `cup` / `cup2` / `pot` (raw SetDressing) | **`+125.1 cm` / `+87.1 cm` / `+44.6 cm`** | Tea tray & mugs hang off kitchen island edge (`201029`, `014219`, `014224`) | `SetDressing` tray `(8.62, 1.66, -11.49)` overhangs island edge & lacks floor-snap |
| `Magazines` | **`+0.9 cm`** + continuous shear | Slides/warps across white ottoman (`014704..014714`) | `house_model_setup.gd:125,139` `_cutout_foliage()` triggers on `TRANSPARENCY_ALPHA_DEPTH_PRE_PASS`, assigning `foliage_wind.gdshader` (`wind_strength=0.035`) |
| `Phone` / `Phone_01` / `Book_02,06,07` | **`-0.7 cm` / `-0.2 cm`** + continuous warp | Rotary phone (`014336/014345`) & books sway/bend like leaves | Same `foliage_wind.gdshader` misassignment |
| `AuthoredNotes` (`"For later"`, `"Have you seen him?"`) | Embedded vertical (`014751`, `014956`) | Thick dark `Book_02` hardcover sticks out of fridge & window sill | `authored_notes.gd:26` instantiates `Book_02` vertically at hardcoded `(8.37, 1.65, -9.08)` & `(4.44, 1.4, 0.35)` |

### 3.5 Dark / Metallic Ground, Garage, Backyard & Station Void

- **Outdoor & Garage Shader (`assets/shaders/psx/psx_world.gdshaderinc:82-98`):**
  - Formula: `wet = clamp(wet_asphalt * is_outdoor_ground * pbr_enabled, 0.0, 1.0);`
  - Albedo multiplied by `mix(1.0, 0.58 - 0.12 * puddle, wet)` (cuts diffuse brightness almost in half).
  - **`ROUGHNESS` clamped to `min(r * 0.30, 0.22)`** -> turns matte grass (`grass_soil*`), asphalt (`AsphaltDamaged*`), and driveway aprons into **black glass mirrors** reflecting bright specular point lights (`014146`, `014418`, `015151`).
  - `SPECULAR` raised to `mix(0.45, 0.75, wet)` on `Garage_Door*`, `AsphaltDamaged*`, and `grass_soil*`.
  - Garage indoor floor (`ConcreteBare`) uses **`StandardMaterial3D` `rough = 0.35`** -> creates extreme black oil-slick reflection (`015050.png`).
- **Petrol Station Dropped Meshes (`station_opening.gd:19-20,95-98`):**
  - `KEEP_RECT := Rect2(-10.0, -31.0, 31.0, 50.6)` keeps only `x in [-10, 21]` and drops `lb.size.x > 60.0 or lb.size.z > 60.0` + `DROP_WORDS = ["tree", "bush", "grass", "plant", "road", "sign_road"]`.
  - Drops **`58 / 960` meshes** including **`Ground` (`187.6 x 100.9 m`)**, **`Road` (`187.6 x 11.2 m`)**, **`Road_001`**, **`Bathrooms` (`center = (23.0, 1.8, -17.8)`, `x > 21.0`)**, **`Toilet_cubicles_Door*`**, `Marble`, `Tiles_01`, `Trees*`, `Bushs*`, `Backgrounds*`.

### 3.6 Torch Beam Invisible (`player_controller.gd:68,747,774,790`)

- **Geometry of `FlashLight_001.glb`:** Grip tail is at `-X` (`r = 0.0241 m`); wide flared lens head is at `+X` (`r = 0.0369 m`).
- **Two Compounded Orientation Bugs:**
  1. Line `747` rotates `+X` toward camera forward `-Z`, then line **`774` places `_torch_lens_local` at `bounds.position.x` (`-X` tail)** instead of `bounds.end.x` (`+X` lens face).
  2. Line **`790` sets `flashlight.global_basis = flashlight_model.global_basis.orthonormalized() * Basis(Vector3.UP, PI * 0.5)`**, rotating `-Z` forward onto `-X` = **`+Z` pointing straight BACKWARD behind the camera!**
- Compounded by `flashlight_energy = 0.26` (`line 68`) and `light_specular = 0.0`, zero beam reaches forward walls.

### 3.7 Other Verified P0/P1 Causes

- **Melted/Untextured Jump Scare (`020456.png`):** `UncleNadeemActor` (`guest_idle.glb`) uses `ShaderMaterial(psx_opaque_2s.gdshader)`, NOT `StandardMaterial3D`; `Uncle_Ravi.fbx` (`Character_01`) has `skin = false, tex = null`. `CharacterAppearance.apply()` (`character_appearance.gd:13-18`) executes `if mi.mesh == null or mi.skin == null: continue` and `if original is StandardMaterial3D:`, silently skipping `Uncle_Nadeem_monster_baked.png`!
- **Grey Slab Phone (`015910.png`):** `PSX_MOBILE_000.glb` screen surface `s1` (`6` verts) has `avg_world_normal = (0, -1, 0)` (face-down `-Y`), so `_flattest()` in `escape_items.gd` lays the screen face-down, showing the grey back casing upward in the 3D inspector.
- **Captive Bath Curtain (`015958.png`):** `Cortina`, `Cortina_002..005`, `Cortinas*` use opaque `psx_opaque` (`Tela5.jpg`, `sz = (2.38, 1.48, 2.63)`) intersecting bathtubs `Bañera` / `Bañera_001`.

---

## 4. Assets Prepared, Licenses, Mixamo Terms & Horror References

### 4.1 Prepared Asset Inventory (All CC0 1.0, `minY=0.000`, Verified in Y-up glTF Space)

Every folder below now contains its own `LICENSE.txt`, verified `1K` textures (`<= 1024x1024`), phone-friendly triangle counts, and matching entries in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`.

| Folder & Asset | Source (License) | Tris | Dimensions (m, Y-up) | Named Parts / Notes |
|---|---|---:|---|---|
| **`assets/food/`** | Poly Haven + ambientCG + Argon (CC0 1.0) | — | — | `roti_{albedo,normal,roughness}.jpg` & `salan_{albedo,normal,roughness}.jpg` (`1024x1024`) |
| `bowl_salan.glb` | `wooden_bowl_01` + `salan` 1K | `1,207` | `0.175 x 0.052 x 0.173` | `Bowl`, recessed `SalanSurface` (70% height, zero Z-fight) |
| `roti_stack.glb` | `3DBread011` + custom mesh | `276` | `0.242 x 0.019 x 0.242` | `Roti_1..3` organic blistered tawa stack |
| `plate_dinner_set.glb` | `carved_wooden_plate` + rotis | `1,175` | `0.250 x 0.035 x 0.247` | `Plate`, `Roti_1..3` |
| **`assets/props/boards/`** | ambientCG `Planks037A` + `Metal063` (CC0) | — | — | Loose `1K` PBR plank maps in `textures/` |
| `plank_single.glb` | In-house w/ CC0 textures | `156` | `1.240 x 0.036 x 0.160` | `Plank_Single` + `Plank_Single_Nail*` |
| `boarded_door_barricade.glb` | In-house w/ CC0 textures | `468` | `1.250 x 1.344 x 0.075` | Separable **`Plank_Top`**, **`Plank_Mid`**, **`Plank_Bot`** + iron nails (`minY=0.357`) |
| `boarded_window_barricade.glb` | In-house w/ CC0 textures | `468` | `1.274 x 0.675 x 0.093` | `Plank_DiagA`, `Plank_DiagB`, `Plank_Center` (`minY=0.212`) |
| **`assets/props/padlocks_keys/`** | Poly Haven + ambientCG (CC0 1.0) | — | — | Loose `Metal063` `1K` maps in `textures/` |
| `hammer.glb` | Poly Haven `cross_pein_hammer` | `1,600` | `0.112 x 0.340 x 0.027` | `Hammer` (decimated from `2,124` tris) |
| `padlock.glb` | `brass_pot_01` + `Metal049A` | `460` | `0.062 x 0.108 x 0.039` | Separate **`LockBody`** + **`Shackle`** |
| `key_brass.glb` / `key_iron.glb` / `key_house.glb` / `key_car.glb` | CC0 metal PBR + fob | `92`–`360` | `0.076–0.098 x 0.006–0.009 x 0.026–0.032` | 4 distinct readable silhouettes (`KeyFob`, `KeyBow`, `KeyShaft`, `KeyTooth_*`) |
| `chain_segment.glb` / `chain_door_wrap.glb` | `Metal063` rusted forged steel | `1,372` / `2,744` | `0.310 x 0.051 x 0.051` / `0.384 x 0.051 x 0.498` | `ChainLink_1..7` / `ChainLink_1..14` |
| **`assets/props/diary/`** | Poly Haven + ambientCG (CC0 1.0) | — | — | Loose `Leather030` & `Paper003` `1K` maps in `textures/` |
| `diary_open.glb` / `diary_closed.glb` | Poly Haven `binder_notebook` | `1,200` / `999` | `0.365 x 0.018 x 0.200` / `0.170 x 0.025 x 0.200` | Split from paired source glTF, decimated |
| `leather_diary_open.glb` | `Leather030` + `Paper003` | `48` | `0.322 x 0.025 x 0.222` | `Cover_L/R`, `Pages_L/R` (low-poly mobile variant) |
| `loose_note_a4.glb` / `loose_note_yellow.glb` | Poly Haven `office_notepads` | `120` each | `0.210 x 0.000 x 0.290` / `0.223 x 0.000 x 0.307` | Flat `minY=0` paper notes replacing `Book_02` |
| **`assets/ground/`** (`5` sets) | ambientCG `1K-JPG` (CC0 1.0) | — | `1024x1024` (`1024x512` `Concrete034`) | `grass` (`Grass001`), `wet_concrete_garage` (`Concrete034`), `mud` (`Ground054`), `asphalt` (`Asphalt031`), `petrol_station_concrete` (`Concrete031`) — stripped `.blend/.usdc/.mtlx/NormalDX` |
| **`assets/props/fridge_oven/`** | ambientCG `Metal049A` (CC0 1.0) | — | — | Matte `0.54` albedo interior prevents light blowout |
| `fridge_two_door.glb` | In-house hinged 2-door | `156` | `0.720 x 1.720 x 0.657` | `FridgeBody`, left-hinge-pivoted **`DoorTop`** & **`DoorBottom`** |
| `oven_microwave.glb` | In-house hinged cavity | `196` | `0.520 x 0.310 x 0.392` | `MicrowaveBody` w/ turntable, **`Door`** w/ `alpha=0.35` dark glass |
| **`assets/props/roadside/`** additions | Poly Haven + ambientCG (CC0 1.0) | — | — | Joined to existing `12` roadside props |
| `covered_car.glb` | Poly Haven `covered_car` | `5,599` | `1.797 x 1.412 x 4.374` | `covered_car`, `covered_car_wheel_01..04` |
| `broken_truck.glb` | `Metal063` + `CorrugatedSteel007A` + `Planks037A` | `324` | `1.949 x 1.671 x 4.360` | `BrokenTruck` tilted pickup resting on wooden block (`FL`) |
| `roadside_shack.glb` | `Planks037A` + `CorrugatedSteel007A` | `108` | `3.350 x 2.592 x 2.729` | Timber dhaba/tyre kiosk w/ counter & slanted tin roof |
| **`assets/characters/player_body/`** `player_body_cc0.glb` | Quaternius UAL (`CC0 1.0`) | `13,743` | `1.944 x 1.829 x 0.370` | `Mannequin`, `53`-joint `Rig` (`DEF-head`, `DEF-upper_arm.L/R`, etc.) + `46` animations; `assets/characters/aarav/Character_12.fbx` remains in-repo if custom skin needed |
| **`assets/animations/argon_cc0/`** `universal_animations_cc0.glb` | `J-Ponzo/gltf-universal-animation-library` (`CC0 1.0`) | `13,743` | `1.944 x 1.829 x 0.370` | All **`46`** Godot-standard humanoid clips ready to retarget via `SkeletonProfileHumanoid` |

### 4.2 Humanoid Animation Clip Mapping & Official Adobe Mixamo License Summary

- **Ready in-repo right now (`CC0 1.0` & `CC-BY 4.0`):**
  - `assets/animations/argon_cc0/universal_animations_cc0.glb` (`46` CC0 clips): `Idle_Loop`, `Idle_Torch_Loop`, `Idle_Talking_Loop`, `Walk_Loop`, `Walk_Formal_Loop`, `Jog_Fwd_Loop`, `Sprint_Loop`, `Crouch_Idle_Loop`, `Crouch_Fwd_Loop`, `PickUp_Table`, `Interact`, `Fixing_Kneeling`, `Death01`, `Hit_Chest`, `Hit_Head`, `Punch_Cross`, `Punch_Jab`, `Push_Loop`, `Sitting_Enter`, `Sitting_Idle_Loop`, `Sitting_Exit`, `Driving_Loop`, `Jump_Start/Loop/Land`, plus armed poses.
  - Existing `assets/animations/psx_library/glb/source.glb` (`30` CC-BY 4.0 clips by `heyheythere`): `idle*`, `walk*`, `run*`, `crouch_idle*`, `crouch_walk_forward*`, `cower*`, `zombie_walk*`, `open_door`, `pick_up`, `sit_down`, `sit*`, `stand_up`, `talk*`, `death`.
- **Official Adobe Mixamo Licensing FAQ Summary (for any Mixamo-sourced clips already in `Character_12`/`Uncle` FBXs):**
  - **Commercial Games:** Allowed & **royalty-free** for personal and commercial games when baked/compiled into finished builds; attribution is optional.
  - **Redistribution Restriction:** Raw Mixamo FBX/OBJ files **must never be redistributed standalone**, sold as asset packs, or exposed as uncompiled raw templates to end users.
  - **Exact Mixamo Library Catalog Names for Missing Locomotion/Horror Clips:** `Idle` / `Breathing Idle` (`Idle`), `Walking` / `Walk Forward` (with *In Place* checked), `Running` / `Fast Run` (with *In Place*), `Crouch Idle` / `Sneak Walk`, `Picking Up` / `Grab Object`, `Zombie Agonizing` / `Zombie Biting` (if extending grab/kill states).

### 4.3 Horror Lighting & Puzzle Loop References

- **Resident Evil 7: Biohazard (Baker House, GDC *Reliving the Horror* & Art Breakdowns):**
  - Core principles: limited diegetic lights (bare bulbs, flickering lamps, flashlight), stark chiaroscuro where shadows hide stalkers, safe rooms with warm amber relief vs cold hostile basements, wet PBR grime reacting sharply to narrow torch beams, subtle lens vignette & chromatic aberration.
  - Sources: [Game Developer RE7 GDC/Dev Coverage](https://www.gamedeveloper.com/design/reliving-the-horror-taking-resident-evil-7-forward-by-looking-back-), [GamingBolt RE7 Photogrammetry/PBR](https://gamingbolt.com/resident-evil-7-tech-interview), [Horror Obsessive Baker Pursuit Analysis](https://horrorobsessive.com/).
- **Resident Evil Village (Castle Dimitrescu & House Beneviento):**
  - Contrast opulent/warm lit zones (guiding interactive bells/switches) against stripped-down, weaponless subterranean isolation (House Beneviento) where breaker lights and narrow beams anchor a recursive fetch-unlock-hide loop.
  - Sources: [GamesRadar Beneviento Breakdown](https://www.gamesradar.com/), [IGN Beneviento Puzzle Walkthrough](https://www.ign.com/).
- **Granny Horror House Puzzle Loop:**
  - Single-item inventory pressure, physical padlock/plank/wire removal tools, sound-triggered patrol response, and closet/under-bed hide loops tied to audio cues.

---

## 5. Design Proposals (Lead Implementation Reference)

### 5.1 Three-Floor Captive Escape Chain (`15–25 min` Granny-Style Loop)

Designed around spatial backtracking (Basement / Cellar <-> Ground Floor <-> Upper Floor / Attic) where every tool serves 1–2 tactile physical obstacles (`assets/props/boards/`, `assets/props/padlocks_keys/`, `assets/props/diary/`) while Chachu patrols by sound:

1. **Act A — Escape the Captive Bedroom (0–4 min):**
   - Pick up `Your Phone` (dim flashlight / emergency battery clue) and inspect `loose_note_yellow.glb` on bedside table (*"`key_iron` left by the generator/washroom sink"*).
   - Unlock chest (`key_iron.glb`) -> obtain **`Screwdriver / Breaker Fuse`** or open bedroom shutter latch.
2. **Act B — Restore Basement Power & Open the Stairwell (4–10 min):**
   - Sneak down the creaky hallway (`Closet` & under-table hide loops; **noise alert** when dropping boards or opening rusted doors).
   - Search Ground Washroom cabinet / Utility Room -> find **`Hammer (hammer.glb)`** (with audible wood-prying creak!).
   - Pry all **3 named planks** (`Plank_Top`, `Plank_Mid`, `Plank_Bot` on `boarded_door_barricade.glb`) off the **Stairwell / Attic Barricade (`020323.png`)** — prying each plank makes a loud crack that pulls Chachu toward the stairs, forcing Noor to slip into the hallway closet or loop through the kitchen!
3. **Act C — Upper Floor Master Desk & Diary Clue (10–15 min):**
   - Climb to Floor 3 (Upper Study / Attic) -> open `leather_diary_open.glb` (**Doppelgänger Basement Diary**, see 5.2) + pick up **`Brass Cellar Key (key_brass.glb)`** hidden behind framed portrait / inside jewelry box.
   - Flip attic valve / drop emergency **Circuit Fuse** down to Basement Breaker Box.
4. **Act D — Basement Generator & Branching Exit (15–25 min):**
   - Descend to Basement (`floor 0`) -> insert fuse into breaker box (lights dim cellar corridor; reveals hidden crawlspace padlock `padlock.glb` on **`chain_door_wrap.glb`**).
   - **Branch 1 (Car Escape):** Unlock chained mudroom locker with **`key_house.glb`** (earned after unlocking Basement padlock with **`Bolt Cutters / Brass Key`**) -> grab **`Your Car Keys (key_car.glb)`** -> unbolt chained side yard door -> sprint to stalled sedan along wet forest track (if caught outdoors without keys, Chachu catches Noor at `1.75x`).
   - **Branch 2 (Front Door / Police Escape):** Pry all 3 planks off **`boarded_door_barricade.glb`** on Front Door (`020431.png`), cut/unlock `padlock.glb` + `chain_door_wrap.glb`, slip through front gate into Officer Farhan's waiting patrol car!

### 5.2 Doppelgänger Story Integration (Basement Diary & End Police Card)

#### Basement Diary Entry (~120 words, legible in `diary_open.glb` / `loose_note_a4.glb`)
> **14 November — 02:40 AM**  
> Bilal came down the lane on his bike before the rain broke. I watched from the verandah as the *thing* wearing my voice called him into the shed. It wore my shawl, walked with my bad knee, and waited for the thunder to cover the iron latch.  
>  
> When I locked the cellar stairs behind it, I heard someone whispering my name from *inside* the mirror—only the reflection blinked half a second late. If anyone reaches the house after the storm cuts the wires: do not eat what sits hot on the dining table, do not follow footsteps up to the landing, and never open the door just because it sounds like family. Check the breaker. Take the car keys. Run before the skin dries.

*(125 words — grounds Bilal's crashed motorbike, the "hot dinner for two", the Doppelgänger skin/voice mimicry, and why Uncle Nadeem's monster torso tears/sheds.)*

#### End Investigation Card — Police Ending (~150 words)
> **PUNJAB POLICE — CASE DOSSIER #GL-114 / PRELIMINARY REPORT**  
> **Location:** House 14, Briar Lane, Gulshan Colony & Abandoned Outbuilding (Sector East)  
> **Responding Officer:** ASI Farhan Mahmood (Unit 04) | **Survivor:** Noor Hassan  
>  
> At `03:52 hrs`, survivor escaped via timber compound gate during severe cyclonic rainfall and was recovered by Unit 04 patrol. Inspection of the secondary farmhouse revealed padlocked cellar restraints, blood-stained tools on a timber workbench, and the charred remains of a leather ledger matching missing resident **Bilal Hassan (17)**'s motorcycle recovery `1.4 km` down the forest road.  
>  
> **Forensic Anomaly:** Partial boot prints (`size 10`) tracked back from the porch to the muddy perimeter hedge before terminating abruptly mid-stride. Inside the cellar, responders recovered an intact outer layer of shed, desiccated epidermis beside a rotary telephone off the hook. Suspect remains at large. *File sealed pending Special Branch review.*

#### End-Card Evidence Image List (`4` diegetic photos/stills for end dossier UI)
1. **`evidence_01_bike_rain.png`**: Wet asphalt cone illuminated by flashing red/blue police strobes showing Bilal's overturned motorcycle beside cardboard box (`Opening`).
2. **`evidence_02_workbench_urdu.png`**: Close-up evidence marker next to the cellar workbench (`015724.png` angle fixed with torch): `گھر والے` torn note, blood smears, and aged `key_brass.glb`.
3. **`evidence_03_boarded_door.png`**: Pried `Plank_Top/Mid/Bot` splintered boards and snapped `padlock.glb` + `chain_door_wrap.glb` hanging from the brick front jam.
4. **`evidence_04_phone_lockscreen.png`**: Forensics bag holding shattered `SAMTONG` handset showing `"Missed Call: Uncle Nadeem (02:41 AM) — Zang 4G No Signal"`.

### 5.3 Stamina Mechanics, Difficulty Scaling & Minimalist HUD Spec

Based on existing constants in `player_controller.gd:104-127` (`SPRINT_SECONDS = 7.0`, `STAMINA_RECOVERY_DELAY = 1.5`, `stamina_cooldown_duration = 5.0`, `stamina_warn_ratio = 0.30`) and `game_manager.gd:6125-6191` (`_stamina_bar_final` currently `100x18 px` pinned near screen center `PRESET_CENTER, offset_top=32` and floating visibly in wrong screen zones):

| Difficulty (`Game.selected_difficulty`) | Sprint Duration (`stamina_max`) | Regen Delay (`STAMINA_RECOVERY_DELAY`) | Regen Rate (walk / still) | Exhaustion Penalty (`stamina_cooldown_duration`) | Enemy Speed Scale (`_difficulty_speed_mult`) | HUD Visibility Rule |
|---|---|---|---|---|---|---|
| **Practice** | `14.0 s` (or infinite sprint toggle) | `0.8 s` | `3.5 / s` | `2.0 s` | Guest disabled (`guest_ai.gd:1060`) | Hidden unless `<100%` |
| **Normal** *(current `7.0 s` baseline)* | **`8.5 s`** *(+1.5 s comfort over `7.0 s`)* | `1.3 s` | `2.2 / s` | `4.0 s` | `1.0x` | Fade in only when sprinting or `<99%`; fade out `1.5 s` after full |
| **Hard** | `6.5 s` | `1.8 s` | `1.6 / s` | `5.0 s` | `1.2x` (`guest_ai.gd:2041`) | Fade in only when `<85%` or exhausted |
| **Nightmare** | `5.5 s` | `2.2 s` | `1.2 / s` | `6.0 s` | `1.4x` (`guest_ai.gd:2043`) | **Audio/vignette warn only (`<=30%`)** or thin pulse bar on exhaust |

- **HUD Placement & Styling Fix:** Move `_stamina_bar_final` off `PRESET_CENTER` (`offset_top=32`) to **Bottom-Center (`offset_bottom = -28`, width `140 px`, height `4 px` slim track)** on PC and **Bottom-Left above virtual sprint button** on Android, keeping opacity `0.0` at full stamina (`>99%`) so screenshots like `014014.png` and `015450.png` stay clean and diegetic.
