# The Uncle — Screenshot Visual Review

**Scope:** visual inspection of the 84 PNGs in `evidence/shots/` whose names begin `look_`, `cellar_`, `pause_`, or `menu_`. This is a screenshot-only art/readability review; no scenes, code, or runtime behavior were inspected. Areas and severity refer to what is visible in each capture. `High` means it blocks reading the focal scene or strongly breaks immersion; `Med` is plainly distracting; `Low` is a smaller polish issue.

## High severity

| File | Where in image | Problem a first-time player notices | One-line fix |
|---|---|---|---|
| `look_11_upstairs_hall_plain.png` | Nearly entire frame | The camera is pressed into a featureless, clipped cream surface; the hallway cannot be recognized. | Reposition the view back into the hall and reduce exposure until door and wall edges read. |
| `look_12_upstairs_hall_psx.png` | Nearly entire frame | Same blown-out close wall as the plain capture, now obscured further by the PSX filter. | Fix the camera/door collision framing first, then apply the PSX pass. |
| `cellar_01_blood_upstairs_trail.png` | Almost full frame | The scene is nearly black and the blood trail is not visible; only the small interaction prompt reads. | Raise low-level fill and aim the flashlight at the trail so its route is legible. |
| `cellar_02_blood_kitchen_trail.png` | Almost full frame | The room and trail disappear into black, so the clue is visually absent. | Add restrained ambient fill and frame the trail inside the useful part of the beam. |
| `cellar_18_trap_02_swing.png` | Center | A broad white flash washes out Ravi, while the oversized rigid weapon/arm silhouette further obscures the action. | Dim and shorten the flash, and refine the arm/weapon pose so the swing reads clearly. |
| `cellar_16_trap_03_cut.png` | Full frame | It is black except for the tiny reticle; there is no readable transition or focal event. | Hold the final lit pose briefly and use a deliberate short fade instead of an unexplained black hold. |
| `cellar_18_trap_03_cut.png` | Full frame | The capture is black except for the reticle, making the beat look like a rendering failure. | Show a brief readable capture silhouette before fading to the end card. |
| `cellar_19_trap_03_cut.png` | Full frame | The frame is again entirely black with only the reticle, with no visual continuity into the ending. | Use a controlled fade that leads directly into the next text card. |
| `cellar_15_window_figure_from_bedroom.png` | Center of window | A hard-edged white circular flashlight patch floats across the glass and overwhelms the distant figure. | Soften and reduce the beam edge and prevent the light volume from intersecting the camera/window plane. |
| `cellar_16_trap_00_box.png` | Center-left | The box is blown nearly white while the figure collapses into an indistinct black mass, so neither focal element reads well. | Reduce hotspot intensity and add a faint edge light that separates the figure from the background. |
| `cellar_14_trap_01_turned.png` | Center | Ravi’s realistic face and clothing clash with the angular low-poly room; the lifted arm reads stiff and the figure feels composited. | Rework the face/material and pose to share the room’s low-resolution, restrained visual language. |
| `cellar_15_trap_02_swing.png` | Center | Ravi’s raised weapon/arm silhouette looks oversized and rigid against the low-poly doorway, weakening the threat. | Shorten the visible weapon, improve the hand grip and use a more natural shoulder/arm pose. |

## Medium severity

| File | Where in image | Problem a first-time player notices | One-line fix |
|---|---|---|---|
| `cellar_01_blood_cellar_topdown.png` | Floor around chair and lower center | Blood is a few saturated, hard-edged red islands on the floor; it lacks variation and looks like flat decals. | Tint the blood toward dark maroon, soften/erode its edges and make it follow the floor lighting. |
| `cellar_01_garden_view.png` | Bottom half and hatch | The lower frame falls into a broad black void, while the hatch reads as a small lit box surrounded by a large empty dark area. | Reframe toward the hatch and give the near ground a faint readable value gradient. |
| `cellar_02_stair_top.png` | Stairwell opening | The stairs vanish into a deep black doorway and hard black wedge shapes dominate the sides. | Lift the stairwell’s ambient value slightly and clarify the opening’s architectural edges. |
| `cellar_02_blood_upstairs_trail.png` | Center-right door | The perfectly round flashlight hotspot burns out the door while the blood clue remains difficult to distinguish. | Use a softer, less intense beam and angle it to include the trail as well as the door. |
| `cellar_03_blood_kitchen_trail.png` | Center floor | The flashlight lands on the floor/wall boundary and the red trail is barely distinguishable from the dark floor. | Put the trail in the beam and add value contrast between blood and concrete. |
| `cellar_03_door_locked.png` | Door at top of stairs | The door surface disappears into the dark; thin orange trim is more visible than the door itself. | Add a low, broad fill so the panels read without making the basement bright. |
| `cellar_03_garden_view.png` | Bottom half | The basement opening is readable, but the entire foreground is an unlit black slab. | Add subtle foreground separation and keep the hatch as the clear focal point. |
| `cellar_04_garden_view.png` | Hatch, lower center | A sharply circular beam makes the hatch area look cut out and unnaturally spotlighted. | Widen the penumbra and lower the beam’s center-to-edge contrast. |
| `cellar_04_padlock_close.png` | Center | The padlock and hasp are hard to pick out against the almost black door. | Add a restrained glint and local fill on the lock so it reads as the interaction target. |
| `cellar_04_stair_top.png` | Side walls of stairs | Large black triangular side regions make the stairwell look open or unfinished rather than enclosed. | Extend the stairwell wall/fascia surfaces or adjust the camera so the side voids are not exposed. |
| `cellar_05_door_locked.png` | Door at end of stairs | The door is mostly an outline in darkness, with little visible panel/material detail. | Lift the door’s midtones and use a small warm bounce from the room below. |
| `cellar_05_door_open.png` | Doorway center | A dark chair blocks most of the opening and merges with the shadow, making the room feel cluttered and hard to parse. | Shift the chair off the doorway sightline and give its silhouette a little separation. |
| `cellar_05_stair_top.png` | Steps and doorway | The near stair geometry is very dark while the open doorway is a bright isolated patch; depth is hard to judge. | Balance stair and doorway exposure with a soft intermediate fill. |
| `cellar_06_door_locked.png` | Center door | The bright round beam washes out the door panels while the scene around it stays very dark. | Reduce hotspot intensity and broaden the light falloff. |
| `cellar_06_padlock_close.png` | Door and lock, center | The oblique close-up makes the lock small and dim; the subtitle competes with it at the bottom. | Reframe closer to the hasp and clear the subtitle when its line finishes. |
| `cellar_06_room_north.png` | Center and lower foreground | Furniture and floor objects merge into large black shapes, while the small box is not clearly grounded. | Add soft contact shadows and lift the object/floor values enough to distinguish silhouettes. |
| `cellar_07_door_open.png` | Doorway center | The chair blocks the doorway and its black back becomes the strongest shape, obscuring the room beyond. | Move the chair aside or rotate it so the doorway remains readable. |
| `cellar_07_padlock_close.png` | Center-right | A bright circular beam spills over wall and door, but the lock itself remains tiny; the old subtitle also crowds the lower frame. | Center the beam on the lock and end the subtitle with its spoken line. |
| `cellar_07_room_east.png` | Right half | A tall black vertical region reads as a missing wall/open void beside the shelving. | Close the visible gap with the intended wall/door surface or re-aim the capture. |
| `cellar_08_door_open.png` | Door/floor center | The blood reads as a bright red graphic patch rather than a stain on the surfaces, and the chair remains a dark blocker. | Blend the stain into the floor/door material and clear the doorway sightline. |
| `cellar_08_room_north.png` | Center floor and shelving | A heavy black floor shadow cuts across the center and the simple shelf geometry feels unanchored. | Soften the shadow edge and add consistent contact shading beneath the shelf and box. |
| `cellar_08_room_west.png` | Ceiling and doorway | The ceiling fixture is a flat bright disk with no visible shade, and the doorway is an abrupt dark opening. | Add a simple low-poly shade/fixture and a faint warm spill that describes the jamb. |
| `cellar_09_room_back_to_stairs.png` | Center foreground | The open door and chair obstruct the stair route; the chair is almost a black cutout. | Offset the chair from the travel path and lift its darkest surfaces slightly. |
| `cellar_09_room_east.png` | Right edge | A black wall/door plane takes up a large slice of the view without readable detail. | Give the plane a visible edge or surface response so it reads as a nearby wall rather than a hole. |
| `cellar_09_room_north.png` | Center box | The box is a near-solid glowing yellow shape with little cardboard detail. | Clamp the hotspot and add restrained low-resolution cardboard/tape variation. |
| `cellar_10_garden_figure.png` | Background near hatch | The distant person is tiny and nearly lost against the dark tree/fence silhouettes. | Separate the figure with a faint cool rim and keep its shape distinct from the bushes. |
| `cellar_10_room_east.png` | Right half | A hard white circular beam is clipped by the edge of frame and obscures the room rather than guiding the eye. | Lower the beam intensity and use a soft edge/gobo so the hotspot does not dominate. |
| `cellar_10_room_west.png` | Ceiling and furniture | The ceiling light is a white polygon disk, and several chair/table shapes merge into dark angular masses. | Add a simple fixture shade and a small amount of local bounce on furniture edges. |
| `cellar_11_room_back_to_stairs.png` | Center | The foreground chair interrupts the view through the open door and repeats the same blocked-route composition. | Clear the doorway axis and let the stairs remain the strongest depth cue. |
| `cellar_11_room_west.png` | Ceiling and lower center | The light is a bare white shape and the table/chair silhouettes collapse into one dark cluster. | Add a fixture housing and lift local contrast on the furniture. |
| `cellar_11_window_figure_from_porch.png` | Center distance | The figure is very small against the snow-bright ground, so it reads more like a speck than a person. | Increase silhouette contrast and place the figure against a darker, less busy background. |
| `cellar_12_garden_figure.png` | Center beyond hatch | The figure remains small and partly blends into the landscape; the hatch is brighter than the story beat. | Give the figure a clean silhouette and reduce hatch highlights. |
| `cellar_12_room_back_to_stairs.png` | Center stair opening | The stair treads are strongly lit against dark surroundings and the doorway has little depth separation. | Reduce step highlights and add gentle shadow gradation toward the lower landing. |
| `cellar_12_window_figure_from_bedroom.png` | Through window, center | The yard is so dark that the distant figure is difficult to locate on first glance. | Add a subtle silhouette edge or a small environmental contrast cue near the figure. |
| `cellar_13_garden_figure.png` | Center beyond hatch | The small figure competes with dark branches and fence lines and is easy to miss. | Clear the silhouette behind it and use a restrained edge light. |
| `cellar_13_trap_00_box.png` | Center | The antagonist is a featureless black cutout against the warm room, with no face or clothing read. | Add a minimal low-poly rim/value break that preserves the threat while separating body from background. |
| `cellar_13_window_figure_from_porch.png` | Center distance | The person is small and partly swallowed by bushes and dark ground. | Place the figure against a clearer patch of background and slightly raise its silhouette value. |
| `cellar_14_window_figure_from_bedroom.png` | Through window | The exterior stays very dark and the figure/yard landmark is too subtle to identify quickly. | Add a faint moonlit separation on the figure and window-side foliage. |
| `cellar_14_window_figure_from_porch.png` | Yard center | The figure is visible but very small on the bright ground, making its distance and posture ambiguous. | Increase silhouette definition and add one scale cue nearby. |
| `cellar_15_trap_00_box.png` | Center | The figure is an almost solid black block and loses its body/face shape against the trap background. | Add a narrow cool edge light and a few low-poly value breaks on the coat. |
| `cellar_16_trap_01_turned.png` | Center | The detailed realistic face still conflicts with the low-poly body and room; the arm/weapon pose reads stiff. | Match face texture detail to the environment and refine the silhouette pose. |
| `cellar_17_text_epilogue.png` | Center text | The single epilogue line is tiny and isolated in a large black field. | Increase text size and line spacing while keeping the quiet end-card composition. |
| `cellar_17_trap_01_turned.png` | Center | The same realistic face/rigid arm contrast breaks the low-poly look and makes Ravi look pasted into frame. | Use a coherent low-resolution face treatment and improve the arm/hand pose. |
| `cellar_17_trap_02_swing.png` | Center | The raised weapon is long and straight across much of the frame, reading like a rigid prop rather than a natural swing. | Shorten the silhouette and make the shoulder, elbow and grip form one believable arc. |
| `cellar_19_text_epilogue.png` | Center text | The line is legible only when enlarged; at normal play size it has too little presence. | Raise the font size and contrast modestly. |
| `cellar_20_text_caught.png` | Center text | The body copy under “CAUGHT” is very small and low contrast compared with the heading. | Increase body-copy size/value and add more vertical spacing. |
| `cellar_20_text_epilogue.png` | Center text | The epilogue line is small in a mostly empty black frame. | Scale the line up and position it nearer the visual center. |
| `cellar_21_text_caught.png` | Center text | The small gray explanation is difficult to read at the screenshot’s normal scale. | Increase body-copy contrast and size while retaining the restrained title card. |
| `look_01_porch_plain.png` | Doorway and foreground path | The porch geometry is clean and the foreground plants bunch against the step, making the entrance feel staged. | Break up the plant cluster and add wear/contact shading around the threshold. |
| `look_02_porch_psx.png` | Full frame | Dense horizontal scanlines/grain obscure the porch edges and small details; the filter competes with the scene. | Reduce grain/scanline strength so low-res shading carries the PS1 look. |
| `look_03_front_yard_plain.png` | Whole exterior | Snow, siding and driveway read like a North American suburban house; the setting needs a more coherent Pakistan foothill identity. | Retain the house footprint but replace/adjust the most location-specific exterior cues to the approved setting. |
| `look_04_front_yard_psx.png` | Whole exterior | Same strong suburban/snowy read as the plain capture, with additional filter noise softening the architecture. | Correct the location cues in the base scene, then keep the PSX treatment restrained. |
| `look_05_dining_plain.png` | Right foreground | A large pale sofa arm blocks the lower-right corner and steals attention from the dining table; several chair backs are nearly black. | Move the sofa out of the camera’s near field and lift detail in the chair backs. |
| `look_06_dining_psx.png` | Right foreground and furniture | The sofa still occludes the frame and dark chair silhouettes become harsher under the filter. | Reframe the near sofa and preserve readable chair/table values through the PSX pass. |
| `look_07_kitchen_plain.png` | Right-center refrigerator | The tall flat yellow refrigerator is oversized and featureless beside the detailed counter, making it look like a placeholder block. | Add restrained panel/handle detail and bring its scale/material into line with the cabinets. |
| `look_08_kitchen_psx.png` | Refrigerator and whole frame | The refrigerator still reads as a large blank slab, while the filter adds visible noise without improving shape readability. | Add simple refrigerator form cues and reduce filter noise. |
| `look_09_living_tv_plain.png` | Center TV and seating | The powered-off TV is a dead black rectangle; bright sofas and deep black floor/walls create harsh value islands. | Add a faint screen reflection and balance sofa/floor exposure with a soft room fill. |
| `look_10_living_tv_psx.png` | Center TV and seating | The TV remains a featureless black cutout and the PSX pass crushes the dark room around it. | Give the screen a subtle off-state reflection and lift only the room’s darkest midtones. |
| `look_13_bedroom_plain.png` | Upper-left ceiling and near-right chair | A conspicuous black ceiling void looks like missing geometry, and the close chair blocks a large part of the room. | Seal the ceiling corner and move the chair away from the camera’s main view. |
| `look_14_bedroom_psx.png` | Upper-left and near-right foreground | The black ceiling wedge and chair occlusion persist; the blanket texture reads unusually glossy/marbled for cloth. | Close the ceiling seam, reframe the chair and use a matte cloth surface. |
| `look_15_garden_plain.png` | Bottom edge and hatch | A broad wooden deck edge fills the foreground, while the hatch opening reads as a bright, simple rectangular pit. | Raise/reposition the camera and add a readable hatch rim/cover with controlled interior light. |
| `look_16_garden_psx.png` | Bottom edge and hatch | The same deck obstruction and boxy hatch remain; dither further roughens an already dark garden. | Clear the foreground obstruction and reduce dither in shadow areas. |
| `menu_01_main_menu.png` | Full frame, especially menu background | The menu text is readable, but dense scanlines and the busy dining-room background compete with the title and options. | Reduce the menu filter strength and darken/soften the background behind the menu panel. |
| `menu_02_intro_drive.png` | Road scene and bottom subtitle | Nearly all surroundings disappear into black; the small road van and low subtitle leave the intro visually empty. | Add a few readable roadside silhouettes and raise subtitle contrast/size slightly. |
| `menu_03_intro_drive_2.png` | Same composition | The van remains isolated in near-black with little sense of road depth; the news caption is very small. | Add road-edge depth cues and increase the caption’s readable screen size. |
| `menu_04_intro_drive_plain.png` | Center and lower frame | The plain image is still almost entirely black, so removing the PSX treatment does not reveal the drive or setting. | Add restrained road/landscape illumination and preserve darkness around the focal vehicle. |
| `menu_05_intro_part_materials.png` | Center vehicle and caption | The van’s red body is the only strong color in an otherwise empty black field, and the caption remains tiny. | Add a low-detail road/background silhouette and slightly strengthen caption legibility. |
| `menu_06_intro_part_lowres.png` | Road and vehicle | The low-resolution pass makes the broken yellow road stripe and tiny vehicle read as crude placeholders in empty blackness. | Rebuild the road marking as a continuous perspective cue and add restrained background silhouettes. |
| `pause_01_game.png` | Dining room, full frame | The near sofa edge cuts into the lower-right view and dark chair backs block the table; several bright surfaces clip against a dark room. | Reuse the dining camera/material fixes: clear the near sofa and balance local exposure. |
| `pause_02_pause.png` | Left menu overlay | The pause options are small over a detailed, contrasty background, so selection hierarchy is weak at a glance. | Increase menu text size/spacing and add a darker backing panel behind the options. |
| `pause_03_settings.png` | Full panel and text | The settings labels are fairly small over dense moving-looking grain, and the dark background reduces contrast. | Reduce grain behind the panel and raise label/description contrast and size modestly. |

## Low severity

| File | Where in image | Problem a first-time player notices | One-line fix |
|---|---|---|---|
| `cellar_03_garden_view.png` | Lower foreground | The dark lower field is broad but does not hide the hatch; it mainly weakens depth. | Add a subtle ground-plane gradient and a few low-contrast surface cues. |
| `cellar_07_room_east.png` | Shelving | The shelves and box have very simple straight edges that look prototype-like at close range. | Add small bevels, uneven contents and restrained wear. |
| `cellar_08_room_west.png` | Table/chair | Furniture silhouettes are readable but have very uniform, clean surfaces. | Add low-resolution scuffs and mild color variation. |
| `cellar_09_room_back_to_stairs.png` | Door trim | The trim is cleaner and brighter than surrounding masonry. | Add subtle grime and reduce the trim’s uniform brightness. |
| `cellar_10_room_west.png` | Tabletop props | The few small props look sparse against the large bare tabletop. | Add one or two purposeful low-detail objects or reduce the visible tabletop area. |
| `cellar_11_window_figure_from_porch.png` | Yard background | The snow and tree silhouettes form a simple flat backdrop. | Add two or three layers of low-detail foliage depth without adding fine texture. |
| `cellar_12_window_figure_from_bedroom.png` | Window frame | The thick dark frame draws nearly as much attention as the view. | Narrow the inner frame silhouette or lift its edge with a faint rim. |
| `cellar_14_window_figure_from_bedroom.png` | Window frame | The frame is visually heavy and the yard has little depth separation. | Add a subdued mid-distance layer and slightly reduce frame contrast. |
| `cellar_17_trap_01_turned.png` | Background masonry | The repeated brick pattern is very even and clean beside the weathered scene lighting. | Break repetition with a few low-frequency color and roughness variations. |
| `cellar_18_text_caught.png` | Center text | The end-card layout is calm, but the body line is slightly small relative to the title. | Increase the body line one step while keeping the current centered hierarchy. |
| `look_01_porch_plain.png` | Ceiling lamp | The ceiling light is visible but lacks a distinct shade/mount silhouette. | Add a small period-appropriate shade or mounting plate. |
| `look_02_porch_psx.png` | Bushes and steps | The two shrubs and flower placement look overly symmetrical and tidy. | Vary shrub shape/scale and scatter a few plants away from the stair edge. |
| `look_03_front_yard_plain.png` | Vehicle and yard | The red vehicle is clean and toy-like against the broad, uniform ground. | Add mild paint wear and a few ground patches/tracks. |
| `look_04_front_yard_psx.png` | Vehicle and roofline | Bright red bodywork and roof edges pick up noisy speckle; the silhouette otherwise reads. | Reduce grain on saturated colors and add a faint roof-edge separation. |
| `look_05_dining_plain.png` | Table surface | The food and plates are sharper and brighter than the surrounding low-poly furniture. | Reduce their texture resolution/contrast and add soft contact shading. |
| `look_06_dining_psx.png` | Table and floor | Strong dark floor patches make the room’s lighting feel uneven. | Soften the shadow transitions while retaining the warm table pool. |
| `look_07_kitchen_plain.png` | Counter appliances | The microwave/blender shapes have little button or edge detail and read as generic blocks. | Add a few low-resolution controls and bevel highlights. |
| `look_08_kitchen_psx.png` | Whole frame | Fine dither softens appliance edges more than the low-poly forms need. | Lower grain amplitude around high-contrast object edges. |
| `look_09_living_tv_plain.png` | Coffee table | Magazine art is noticeably sharper and more colorful than nearby props. | Downscale and desaturate the cover texture to match the room’s texel density. |
| `look_10_living_tv_psx.png` | Coffee table | The colorful magazine cover remains a high-frequency patch under the filter. | Reduce cover detail and saturation. |
| `look_13_bedroom_plain.png` | Bed | The blanket’s bright mottled pattern reads closer to stone than worn fabric. | Use a matte, low-frequency cloth pattern with a few broad folds. |
| `look_14_bedroom_psx.png` | Bed and floor | The bedding pattern remains busy beside the smooth low-poly room. | Simplify the cloth texture and soften the floor’s repeated plank contrast. |
| `look_15_garden_plain.png` | Distant treeline | The tree line reads as a dark flat silhouette against the sky. | Layer a few low-poly tree shapes at different depths. |
| `look_16_garden_psx.png` | Distant treeline | Dither merges the tree line into one noisy black band. | Preserve a few distinct silhouette gaps and reduce shadow grain. |
| `menu_02_intro_drive.png` | Top caption | The yellow radio-station/time text is tiny and easy to miss. | Increase its size slightly and give it a subtle dark backing or outline. |
| `menu_03_intro_drive_2.png` | Top caption | The same small yellow caption has weak readability over the dark scene. | Increase caption size/weight while keeping its restrained color. |
| `menu_04_intro_drive_plain.png` | Top caption | The top caption is small relative to the nearly empty image. | Increase type size slightly and maintain clear separation from the screen edge. |
| `menu_05_intro_part_materials.png` | Vehicle silhouette | The vehicle silhouette has little visible material separation from the black road. | Add a small red tail-light/body highlight that does not brighten the whole frame. |
| `menu_06_intro_part_lowres.png` | Bottom caption | The subtitle sits close to the lower edge and remains small. | Add a little safe-area padding and increase the subtitle size one step. |
| `pause_01_game.png` | Objective HUD | The red objective heading and gray line are small against a dark corner. | Give the HUD a subtle shadow/outline and a little more size. |
| `pause_02_pause.png` | Background room | The unblurred gameplay background remains recognizable behind the menu and draws some attention. | Apply a slight dim or blur behind the pause panel only. |
| `pause_03_settings.png` | Brightness calibration sample | The calibration symbol is very faint in the dark preview box. | Make the sample shape’s visibility step clearer without changing the surrounding dark theme. |

## Top five visual fixes

1. Correct the camera/framing and exposure in `look_11` and `look_12`; the hall currently reads as a blank wall.
2. Make the blood-trail clue readable in `cellar_01_blood_upstairs_trail` and `cellar_02_blood_kitchen_trail` with controlled fill and beam placement.
3. Replace the hard, oversized flashlight cookie seen most clearly in `cellar_15_window_figure_from_bedroom` with a softer beam that does not obscure the target.
4. Bring Ravi’s face, pose and silhouette into the same low-poly visual language as the trap-room environment.
5. Reduce the dense scanline/grain treatment on PSX captures and menu/settings UI so it supports the style without hiding composition or text.

