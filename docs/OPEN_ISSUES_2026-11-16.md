# Open issues: everything not done, half done, or not checked (16 Nov 2026)

Sources: the developer's playtest (`docs/PLAYTEST_2026-11-16.md`), Argon's screenshot audit (`docs/ARGON_PLAYTEST_REPORT.md`),
the automated bug hunt (`docs/BUG_HUNT.md`) and Claude's own notes. Status: **open** (not started), **partial**
(something done, not all), **unchecked** (fixed in code, never seen working in a real playthrough).
Owner: C = Claude (code), A = Argon (art / analysis), H = Hydrogen (voice / audio), D = developer (needs your eyes).

## A. Never fixed (open)
| # | Area | Problem | Owner |
|---|---|---|---|
| A1 | House | An upstairs window is pure black; textures seen from the roof look bad | A |
| A2 | House | Black wedge above the TV: **not reproduced** in a 16 Nov screenshot from the room (it may show from one angle only) - watch for it | D |
| A3 | House | Front door in the foyer: **checked** - opened it lies along the wall, a sliver at the edge of the view (the narrow foyer) | - |
| A4 | House | ~~The sofa cushions are flat bright white~~ **fixed (unchecked)**: Fabric_15 tinted worn beige, matte. Still no fabric texture | C/A |
| A5 | House | Open wardrobe / closet recess is a pitch-black void; the big wardrobe reads as a black block (014333, 015308) | C |
| A6 | House | ~~Garage shutter near-black glossy~~ **fixed (unchecked)**: painted-steel grey, matte. Floor gloss came from the wet shader (fixed earlier) | C |
| A7 | House | Yard: **checked** - readable now (grass, path, car) after the wet-ground fix | - |
| A8 | Kitchen | Pot lids: **checked** - they sit on their pots; the tea tray and cups are on the counter | - |
| A9 | Dinner | ~~Looking through the table~~ **fixed (unchecked)**: seated, the view can't tip more than 35 degrees down | C |
| A10 | Sleep | Sleepwear, Chachu without boots, a blanket: **art ordered** - docs/prompts/ARGON_ART_2026-11-16.md | A |
| A11 | Blackout | ~~Crosshair and phone badge on the black knock-out screen~~ **fixed (unchecked)**: both hide while the story fade is black or a loading screen is up | C |
| A12 | Captive | ~~Bright white doors~~ **fixed (unchecked)**: door leaves weathered darker and matte. The pack's white closets are unchanged | C |
| A13 | Captive | ~~Closet beside the stair void~~ **fixed (unchecked)**: closets with a drop of > 1.5 m beside them are not used as hiding spots. The handrail gap is the model's | C/A |
| A14 | Captive | **partial**: empty containers now describe what is in them per kind (fridge, wardrobe, box...), Urdu added; still text, no visible contents. Voice: H | C/H |
| A15 | Captive | **probably not a bug**: the hunter's grab arm is never switched on (code check); the forearm in 020606 is most likely Noor's own arm reaching for the card, which now has a sleeve. Watch for it | D |
| A16 | Captive | Washroom clothes hang badly, shower panel looks wrong | A |
| A17 | Chase | **partial (unchecked)**: his run lean (16 deg from the feet put his head 0.44 m past his capsule) is 6 deg now, and his teleports (out the door after you, behind you outside, at the gate) land on a free spot. Path planning still uses a slightly thinner capsule than his body | C |
| A18 | Chachu | ~~Stairs glide~~ **fixed (frame capture checked)**: slower on the stairs, legs slowed to match, a small dip at each tread | - |
| A19 | Voice | Two older lines have no Urdu take: aarav_hungry_v3, aarav_cellar_key_v3 - prompt ready: docs/prompts/HYDROGEN_SMALL_2026-11-16.md | H |
| A20 | Phone | ~~Phones auto-drive~~ **fixed (unchecked, needs the APK)**: touch pedals (GAS / BRAKE), steering buttons and GET OUT; taps no longer skip the drive. Still no first-person body on phones (performance) | C/D |
| A21 | Size | **partial**: ~41 MB of unused Argon files are now left out of every build (export exclude list). The APK is still large | C |

## B. Partly done
| # | Area | What is done / what is left | Owner |
|---|---|---|---|
| B1 | Hiding | Closets at their real place, under-bed spots added; enter/exit is still a simple glide, the camera can clip into furniture next to a closet (020139) | C |
| B2 | Captive doors | All start closed; a door can still be placed where there is no real doorway | C |
| B3 | Jump scare | Monster skin, no arm stretch, dimmer light; still not "terrifying" | C/A |
| B4 | Outside after escape | Mud ground, fewer cut-out trees, less rain; frame rate never measured | C/D |
| B5 | Dark doors | A fill from the door's own texture as it opens; never seen in play | D |
| B6 | Dinner | Chair pulled back, hands pose; his hands on the table never checked | D |

## C. Fixed in code, never checked in a real playthrough (watch for these when you record)
Free driving from before the station and the phone stop · getting out at the house · Chachu coming down the stairs ·
the sofa walk, pat and conversation · the window beat · the bedroom tube light burst and swing · the fridge / freezer /
microwave flow and the bowl in your hands · the tea tray · wall photos in their frames · the juicer jar · sleeves ·
first-person body · sleep poses · the escape key chain (padlocked toolbox, locked drawer, cellar) · item inspection ·
book notes · under-bed hiding · footsteps per surface and their volume · the new sound effects · frame rate in the
captive house and outside (P0 was 0-2 FPS) · the small room beside the station · ground / backyard / garage look ·
collision in the kitchen and around the sofa.

## D. Builds
- The PC build is older than the last fixes (stair arm, Urdu, Continue fixes, bug hunt). Rebuild before recording.
- The APK was last built before round 2: rebuild it when you want to test on the phone.

## E. Found and fixed while making this list (16 Nov, unchecked)
- The house's old microwave body and its plate were merged into the static render batches, so hiding them at runtime did
  nothing: the old, bigger microwave most likely drew around Argon's new one (the plain box in the screenshots). Both now
  stay out of the batches and are hidden, and the old plate no longer hangs in mid-air.

## F. Art ordered from Argon (docs/prompts/ARGON_ART_2026-11-16.md)
Sleepwear texture for Noor, Chachu without boots, a draped blanket, sofa fabric, the black upstairs window, roof textures,
the washroom clothes, a scarier monster face, the captive stair handrail gap.

## G. Rain rebuilt (16 Nov)
- The GPU particle rain (about 1,300 drops, collision heightfield, splash particles, roof / house / car shields) is gone.
  New: `scripts/fx/rain_sheets.gd`: 3 open cylinders round the camera (2 on Low) with a procedural streak shader, one draw
  call each, no particles, no collision. Near / middle layers switch off under a roof or in a room, so it never rains
  indoors; the far layer is hidden by walls, so rain shows through windows. Lightning lights the streaks. Puddles ripple
  in the ground shader (`rain_clock`). Research: `docs/RAIN_RESEARCH.md`.
- Checked: screenshots outdoors and indoors; full playthrough check passes. Not yet seen on a phone.

## H. 16 Nov evening
- Rain: light redesign (per-cycle re-seeded streaks, varied speed/length, gusts; under a roof only a 24 m far ring shows through windows). No rain at all in the captive house chapter (storm.set_raining(false)): no rain sound, no lightning. Research: docs/RAIN_TOP10.md.
- Rain drops on house window panes (assets/shaders/window_rain_glass.gdshader).
- Outside after the escape: Chachu's route search replanned every frame (7-34 fps); now a straight walk on open ground and at most 5 plans a second (57-58 fps).
- Hole check (harness "holes"): 906 spots in both houses, no holes found.
- Jump scare: Argon's monster face v2, a second metal-shriek layer, camera punch-in and roll, flickering face light, longer hold.
- Hiding: the body sits 12 cm deeper in the closet (camera no longer pokes into furniture).
- Known: a regular ~140 ms hitch in the windowed test process even with all game systems off (test setup, not game code) - check in your own play.
