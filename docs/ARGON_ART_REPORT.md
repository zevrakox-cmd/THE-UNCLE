# Argon Art & Scene Diagnostics Report — THE UNCLE (16 Nov Playtest)

All 9 remaining art jobs for Claude to wire into GDScript/scenes. All new assets are CC0 1.0, phone-friendly (`<= 1,500` tris/prop, `<= 1K` textures), and logged in `docs/ASSET_LICENSES.md`, `assets/licenses/GAME_CREDITS.txt`, and per-folder `LICENSE.txt`. Neither `scripts/` nor `scenes/` was modified.

---

## 1. Sleepwear for Noor (`assets/characters/aarav/`)
- **Deliverable**: `res://assets/characters/aarav/Character_12_aarav_sleep.png` (`512x512 RGBA`, `371 KB`, `LICENSE.txt` in folder).
- **Source & UV Match**: Exact same dimensions (`512x512`), UV layout (`UVMap`), head/face, and hand skin as `res://assets/characters/aarav/Character_12_aarav_baked.png`.
- **Skeleton / Model Fit**: `res://assets/characters/aarav/Character_12.fbx` (`478` verts, `536` faces, `28` Mixamo bones `mixamorig:Hips`..`HeadTop_End`). Used in `scripts/fx/sleep_sequence.gd:52`.
- **Changes Applied**: Replaced dark grey t-shirt, exposed forearms/shins, cargo shorts, and blue flip-flop straps/soles (`foot` bone group `gy < 0.078 m`) with a soft stone-cream cotton kameez (`gy = 0.72..1.43 m`, placket & cuffs), pale oatmeal cotton shalwar (`gy = 0.078..0.72 m`), and clean olive-tan bare feet.
- **Wiring Note**: In `sleep_sequence.gd`, swap `"res://assets/characters/aarav/Character_12_aarav_baked.png"` -> `"res://assets/characters/aarav/Character_12_aarav_sleep.png"` for the sleeping mesh only.

---

## 2. Chachu Without His Boots (`assets/characters/uncle/`)
- **Deliverable**: `res://assets/characters/uncle/uncle_sleep.png` (`512x512 RGBA`, `354 KB`, `LICENSE.txt` in folder).
- **Started From**: Model `res://assets/animations/guest_idle.glb` (`Character_01`, `702` verts, `866` faces, `33` Mixamo bones `mixamorig:Hips`..`Toe_End`, mat `M_Ravi`, `UVMap`) and texture `res://assets/characters/Uncle_Nadeem_baked.png` (`512x512 RGBA`, identical UV layout to `Uncle_Ravi.fbx` / `Uncle_Nadeem.png`).
- **Changes Applied**: Kept aged head/beard/neck (`gy >= 1.462..1.490 m`) and hands (`gy < 0.902 m`) intact; replaced buttoned street shirt with a faded cream-biscuit cotton kurta (`gy = 0.74..1.486 m`) with clean wrist cuffs (`gy = 0.902 m`), charcoal loose cotton shalwar (`gy = 0.084..0.74 m`), and replaced 100% of laced boots/soles (`gy < 0.084 m`) with weathered bare feet.
- **Wiring Note**: Apply via `CharacterAppearance.apply(sleeping_uncle, "res://assets/characters/uncle/uncle_sleep.png")`.

---

## 3. Draped Pakistani Razai Blanket (`assets/props/bedding/blanket_draped.glb`)
- **Deliverable**: `res://assets/props/bedding/blanket_draped.glb` (`1,052.5 KB`, **`1,088` tris**, packed `1024x1024` CC0 Razai Color/Normal/Roughness textures, `LICENSE.txt` in folder).
- **Dimensions (Metres)**: `size = (1.920 X, 0.237 Y, 1.040 Z)` (`min = (-0.960, 0.000, -0.520)`, `max = (+0.960, +0.237, +0.520)`).
- **Pivot & Orientation**: Pivot at **exact center of underside (`y = 0.000`, `x = 0.000`, `z = 0.000`)**. Sculpted over a lying adult from chest/ribs ridge down to tented feet peak (`-X`), with a tucked **folded collar flap at `+X` (head end)** and sealed perimeter hem so edges do not show single-sided gaps.
- **Placement Hint**: Matches Chachu's bed orientation directly (`UNCLE_BED_LIE` in `story_quest_director.gd:1362`, head at `+X`); for Noor on `Bed_03` (`HEAD_SPOT` head at `-X` in `sleep_sequence.gd`), rotate `blanket_draped` by `rotation.y = PI`. Place underside `y` flush at mattress top surface.

---

## 4. Sofa Fabric PBR Set (`assets/textures/house/sofa_fabric/`)
- **Deliverables**: Tileable `1024x1024` CC0 PBR textures derived from ambientCG `Fabric081C` (`LICENSE.txt` in folder):
  - `res://assets/textures/house/sofa_fabric/Color.jpg` (warm worn beige woven cotton/linen `#C2AE94`)
  - `res://assets/textures/house/sofa_fabric/NormalGL.jpg`
  - `res://assets/textures/house/sofa_fabric/Roughness.jpg`
- **Wiring Note**: Assign on `Fabric_15` inside `scripts/systems/house_model_setup.gd` (`MAT_TOUCH["Fabric_15"]`, lines 283–286), keeping `roughness = 1.0` multiplier + `uv1_scale` `~Vector3(4, 4, 4)` (adjust per sofa UV scale).

---

## 5. Black Upstairs Window in Chachu's House (`Window_frame_010` / `Glass_003`)
- **Diagnosed Meshes**:
  - **Offending mesh**: **`Glass_003`** inside **`Window_frame_010`** in `assets/environment/house/Models/House.fbx`.
  - **Position**: `center = (-3.86, 5.46, -7.96)`, `min = (-3.88, 4.64, -8.52)`, `max = (-3.84, 6.27, -7.41)` (`Window_frame_010`: `(-3.86, 5.46, -7.96)`, size `0.14 x 1.67 x 1.19 m`), beside `bed_01` and `Desk_lamp.001` (`Screenshot 2026-11-16 014333.png`).
  - **Other 4 upstairs windows (already inside `CHACHU_HOUSE`, all have `Glass*` panes & clear sightlines)**:
    - `Window_frame_006` (`Glass_001`): `(5.42, 5.38, -13.71)` (North)
    - `Window_frame_008` (`Glass_008` area / window-seat `Home_018`): `(-1.60, 5.48, -1.79)` (South-West front; faces `Home_002` / `Home_005` roofs)
    - `Window_frame_009` (`Glass_004`): `(9.62, 5.42, -6.00)` (East)
    - `Window_frame_011` (`Glass_008`): `(5.42, 5.46, 0.58)` (South front street; faces above `Home_005` garage roof)
- **Exact Root Cause**:
  In `scripts/systems/house_model_setup.gd:91`, `const CHACHU_HOUSE := AABB(Vector3(-2.5, -3.0, -17.0), Vector3(16.0, 14.0, 22.0))` only covers `x in [-2.5, +13.5]`. Because **`Glass_003` sits at `x = -3.86`** (`1.36 m` west of `-2.5`), `CHACHU_HOUSE.has_point(bb.get_center())` returns `false`, so `_neighbour_glass()` (lines 93–117) overwrites Chachu's own upstairs bedroom window `Glass_003` with opaque black mirror glass (`Color(0.035, 0.045, 0.06)`, `metallic = 0.85`, `roughness = 0.07`, `TRANSPARENCY_DISABLED`).
- **Fix**: Expand `CHACHU_HOUSE` `position.x` from `-2.5` to `-4.5` (`size.x` from `16.0` to `18.5`) in `house_model_setup.gd:91` so `Glass_003` is recognized as Chachu's house and gets translucent `glass_window.tres`.
- **Bonus Curtain Texture**: Prepared `res://assets/textures/house/curtain_closed.png` (`1024x1024 RGB` pleated dusk-taupe cotton, `LICENSE.txt` in `assets/textures/house/`) in case you want a subtle backdrop plane behind upstairs/neighbour windows.

---

## 6. Roof Textures Seen from Bedroom Windows
- **Diagnosed Meshes & Material**:
  - Chachu's roof/porch meshes visible from upstairs bedrooms (`015151.png`, `Window_frame_008`, `Window_frame_011`):
    - `Home_005` (garage/porch roof directly below `Window_frame_011` & `Window_frame_008`): `ctr = (2.07, 4.32, -0.72)`, `min = (0.89, 3.45, -3.28)`, `max = (3.26, 5.19, 1.83)`, mats `['WoodPlanks', 'RooftilesSlate']`.
    - `Home_002` (front upper gable): `ctr = (-1.61, 7.66, -4.49)`, mats `['RooftilesSlate']`.
    - `Home_001` (`(2.80, 6.25, -6.30)`), `Home` (`(5.56, 2.19, -15.91)`), `Home_003` (`(7.86, 7.54, -6.03)`), and neighbour roofs `House`, `House.001..House.032` all share material **`RooftilesSlate`**.
  - **Root Cause**: Source texture `assets/environment/house/Textures/RooftilesSlate.jpg` is a blurry, flat `256x254` (`11 KB`) dark grey JPEG with zero normal/roughness detail, looking muddy at close range from upstairs bedroom windows.
- **Deliverables**: `res://assets/textures/house/roof/` (`1024x1024` tileable CC0 sets, `LICENSE.txt` in folder):
  - **Slate Shingles (`ambientCG RoofingTiles002`)**: `Color.jpg`, `NormalGL.jpg`, `Roughness.jpg` (matches existing `RooftilesSlate` palette).
  - **Clay Tiles (`ambientCG RoofingTiles012A`)**: `clay_Color.jpg`, `clay_NormalGL.jpg`, `clay_Roughness.jpg` (Pakistani terracotta clay tile alternative).
- **Wiring Note**: In `house_model_setup.gd`, override material `RooftilesSlate` using either set (`Color`/`NormalGL`/`Roughness` with `uv1_scale = Vector3(4, 4, 4)`, roughness multiplier `~0.92`, zero mirror metallic).

---

## 7. Captive House Washroom Clothes / Curtains (`Bañera` & `Bañera.001`)
- **Audit Finding**: Exhaustive mesh check of `assets/environment/abandoned/Abandoned_House.glb` confirms **zero meshes named `Ropa*` exist anywhere in `Abandoned_House.glb`** (`Casa` plot or outside). (Note: `Dirty _clothes` and `Dirty _clothes_01` are in `House.fbx` only.)
- **Exact Offending Washroom Cloth Meshes**:
  `captive_chapter.gd:13` places the house at `HOUSE_OFFSET = Vector3(400.0, 0.0, 0.0)`.
  - **Ground Floor Bathroom** (`Bañera` at `local = (-46.99, 0.23, -130.36)`, `world = (353.01, 0.23, -130.36)`):
    - `Cortina`: `local = (-46.92, 1.12, -131.22)` (`min = (-47.91, 0.23, -131.77)`, `max = (-45.94, 2.01, -130.66)`)
    - `Cortina.004`: `local = (-47.46, 1.11, -129.69)`
    - **`Cortina.005`**: `local = (-47.01, 1.11, -130.15)` — **cuts straight through the center of `Bañera` (`z = -130.87..-129.86`)**.
    - Nearby tub rails/pipes: `p.041` (ceiling rod `y = 2.01`), `R.001` (`(-47.79, 1.38, -130.30)`).
  - **Upper Floor Bathroom** (`Bañera.001` at `local = (-29.99, 3.85, -137.12)`, `world = (370.01, 3.85, -137.12)`):
    - `Cortina.001`: `local = (-30.61, 4.70, -137.56)`
    - **`Cortina.002`**: `local = (-30.15, 4.70, -137.11)` — **rigid flat vertical `1.79 m` plane slicing directly through the middle of `Bañera.001` (`x = -30.50..-29.49`, `Screenshot 2026-11-16 015958.png`)**.
    - `Cortina.003`: `local = (-29.08, 4.70, -137.02)`
    - Nearby tub rails/pipes: `P` (`y = 5.59`), `R` (`(-30.00, 4.96, -137.88)`).
  - *(Note: `abandoned_house.gd:69-70` currently `queue_free()`s all `cortina*` meshes, leaving the overhead shower curtain rails bare.)*
- **CC0 Replacements (`assets/props/laundry/`, `LICENSE.txt` in folder)**:
  1. `res://assets/props/laundry/bath_curtain_bunched.glb`: `1,496 tris`, size `0.372 (X) x 1.781 (Y) x 0.175 (Z) m`, **pivot bottom-center (`minY = 0`)**. Place tucked cleanly at the wall end of each tub (no tub clipping): e.g. GF `local = (-46.18, 0.22, -130.85)`, UF `local = (-30.40, 3.81, -136.28)`.
  2. `res://assets/props/laundry/washroom_clothes_pile.glb`: `240 tris`, size `0.451 (X) x 0.139 (Y) x 0.371 (Z) m`, **pivot bottom-center (`minY = 0`)**. Place on bathroom floor outside tub (e.g. UF floor `local = (-31.20, 3.381, -136.60)`, GF floor `local = (-46.10, -0.190, -129.45)`).

---

## 8. Jump Scare Face Variant (`assets/characters/Uncle_Nadeem_monster_v2.png`)
- **Deliverable**: `res://assets/characters/Uncle_Nadeem_monster_v2.png` (`1024x1024 RGBA`, `1,365 KB`, `assets/characters/LICENSE.txt`).
- **Source & UV Fit**: Derived from `Uncle_Nadeem.png` on exact `guest_idle.glb` / `Uncle_Nadeem_baked.png` normalized UVs (`1K` limit).
- **Design for `0.3 s` Warm Upward-Lit Scare**:
  - **Skin**: Drained to desiccated corpse ash-grey with mottled lividity, sunken cheekbones, dark brow creases, and grimy dried blood/soot across kurta collar and hands.
  - **Eyes**: Deep sunken pitch-black orbital hollows (`RGB(3,2,4)`) rimmed in bruised purple-charcoal with a sharp dead pinpoint glint (`RGB(210,215,205)`) in each socket + dark ichor streaks weeping down cheeks so eyes lock onto the player instantly.
  - **Mouth**: Stretched into an unnaturally wide, jaw-splitting black grin tearing outward into cheeks, lined with crooked jagged yellowed teeth and darkened clotted gums that catch warm flashlight illumination from below cleanly.

---

## 9. Stair Handrail Gap in Captive House (`020319.png`)
- **Exact Diagnosis from `Abandoned_House.glb` & `020319.png` / `020323.png`**:
  1. **Left horizontal floating boards in `020319.png`**: Were the procedural `"Boards nailed across the stairs"` (`020323.png`), already removed (`PLAYTEST_2026-11-16.md:97`). Also note `captive_chapter.gd:672-673` already suppresses the stairwell closet hide prompt leak (`Closet` at `(-29.70, 3.96, -129.15)` above stairwell).
  2. **Ground Floor Staircase (`Casa`, mat `[8] Madera1`) — Missing Balusters Under Sloped Handrail**:
     - Visible on the right in `020319.png` & `020323.png`: `Casa` (`Madera4` treads climb West from `local = (-29.83, 0.04, -127.38)` to `(-34.32, 3.11, -125.76)`).
     - `Casa` `Madera1` newel post sits at `local = (-29.59, -0.225..+1.162, -127.48)` (`world x = +370.41`), and its sloped top handrail rises to `local = (-31.23, 1.988, -127.42)` (`world = (+368.77, 1.988, -127.42)`), spanning **`1.53 m` horizontally (`~1.84 m` along `34°` slope)** with **zero vertical balusters and no bottom shoe rail** underneath before meeting kitchen wall `Pared` at `x = -31.174`.
  3. **Upper Floor Balustrade (`Barandal.003`, mat `Madera1`)**: `local min = (-34.37, 3.36, -127.39)`, `max = (-29.17, 4.74, -125.51)` — `19` balusters intact (`4.92 m` North run + `1.69 m` East return).
  4. **Basement Stair Rail (`Barandal`, mat `Madera6`)**: `local min = (-36.96, -3.84, -127.40)`, `max = (-30.54, 0.16, -127.26)` — sloped lower span `(-34.25..-30.54)` has `7` balusters; **horizontal West landing span `(-36.963..-34.247)` (`2.716 m` long at `y = -1.237..-0.829`) has two bare horizontal bars with zero vertical balusters**.
- **Deliverable (`assets/props/rail/stair_rail_section.glb`)**:
  - `res://assets/props/rail/stair_rail_section.glb`: `144 tris`, size **`1.000 (X) x 1.050 (Y) x 0.150 (Z) m`**, **pivot at bottom-center (`minY = 0`)**, textured with CC0 `Wood051` dark stained walnut (`LICENSE.txt` in folder).
  - **Tiling / Placement Hints**:
    - For the GF sloped gap under `Casa` `Madera1` rail: `position = Vector3(400 - 30.46, 0.45, -127.47)` (`~1.55 m` scale along X, `rotation_degrees.z = -33.1`, matching sloped handrail between `(-29.70, 0.99)` and `(-31.23, 1.99)`), or insert matching vertical posts below the existing `Casa` top rail.
    - For horizontal basement `Barandal` span (`2.72 m`): place `2–3` tiled `stair_rail_section.glb` instances side-by-side along `X` at `local = (-36.46..-34.75, -1.24, -127.33)` (`world X = 363.54..365.25`).
