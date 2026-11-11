# THE UNCLE — current manual acceptance route

Developer: **ABDUL MUEED LASHARY (Mueed)**, Lashary Studio. Godot 4.7.2, GL Compatibility. This is the authored New Game route through the captive-house ending. Automated route evidence is in EXECUTED_VALIDATION.md; a human exploration pass and Android hardware checks remain separate.

## Controls

WASD move; mouse look; E interact/leave chair or closet; Shift sprint; C crouch; Space jump; F flashlight; Q throw held object; G drop; Tab recall objective; Esc pause. After taking the optional shotgun, 2 or middle mouse raises/lowers it and left mouse fires. Two shells buy time by staggering the hunter. Rebinding in Settings overrides these defaults.

## Boot, language and settings

1. Run the project or `build/windows-review/TheUncle.exe` with its PCK beside it. Complete first-run setup if shown. Confirm Lashary Studio and Abdul Mueed Lashary in Credits.
2. Test all six Settings tabs with keyboard focus and mouse. Open a modal, cancel it, reset settings and rebind Q/G. No menu should remain visible above the settings panel.
3. Select Urdu interface/subtitles/voices independently. Check joined right-to-left text and mixed numbers/key names. Return to English for the first route, then repeat with Urdu voices. Urdu linguistic/natural-voice approval still needs native listening/proofreading.
4. Test 1280×720 and 800×600 layouts. Check the five main-menu buttons and every settings control remain reachable. Brightness should change the world, not the HUD. Toggle PSX, AA, filtering, render scale and shadows; relaunch and confirm persistence.
5. Enable Reduce flashing/reduced gore and repeat the tube/window/chase beats. Confirm lamps/beacons stay steady where appropriate. Adjust Voice/Music/SFX/Ambient volumes, including while dialogue is ducking music; mute must persist.

## Arrival, dinner and police

1. New Game → Normal → Enter House. Let the arrival play. Check the brown supplied sedan has a visible cabin and transparent side/windscreen glass, realistic scale, rotating wheels, smooth braking, a hinged driver door and one parked copy after the handoff. The player camera/control should return normally.
2. Walk around the car bumper to the porch. Knock with E. Watch Nadeem approach and speak. His actual chin should move with speech; no mouth overlay. He must stand upright and look toward the conversation.
3. Enter and follow him to the dining room. Aim at the chair and sit. Let every line finish. Watch his seated posture, gestures, eyes/chin and expression as his tone changes. Stand with E when the objective permits it.
4. Use the normal television remote when prompted. Listen to the news about the missing residents. No tape pickup, counter or collection objective should appear.
5. Follow the kitchen objectives in order: fridge, leftovers, oven, timer. Walk around the island. When the officer arrives, open the front door, hear his warning/farewell, then use the deadbolt. Check his walking/standing posture and speech motion.
6. Retrieve heated food after the timer. Climb the real stairs. Wait for the hallway conversation, then go to the guest bedroom and use the bed.

## Sleep, blackout and escape from the house

1. Watch entry to bed, the preserved lying/sleeping shot on the original bedding, eye close/open transitions, waking dialogue, turn/sit/stand and return of first-person control. No extra cushion/blanket bubbles or duplicate player shadow should appear.
2. Take the flashlight from the bedside table. Check the supplied hands hold it, it toggles correctly, light follows its lens, and nearby walls/closed doors block it. Check a coherent full-body shadow in a suitable light.
3. Try the bedroom switch. The rounded tube should flicker/break once, with falling glass/sound; broken glass must not block the player or interactions. It stays dead after another press.
4. Use the bedroom window. The camera frames the road figure and returns control. Take the cellar key from Nadeem's room. Follow the crash downstairs; try the chained front door, then use the kitchen window to get outside.

## Hunter, cellar and captive house

1. Walk/crouch/sprint and observe the exposure display. The hunter should investigate actual noise, patrol, chase a visible player, lose sight behind world walls and closed doors, and physically open eligible interior doors. It must not open the front escape gate remotely.
2. Use a closet unseen, then exit with E. Try again in the hunter's view: it may investigate and open the closet once it reaches it. It must not witness entry through a closed door or behind its back. A deliberate close search can still find a hidden player.
3. Allow one real catch. Watch the recovery, wait for control, then descend the stairs and return outside. Check the cellar key/collected progress survives recovery; catches must not leave a camera lock.
4. Open the yard hatch with the key and descend the cellar. Inspect textures/blood details and collision. Take the optional shotgun; check two-hand grip, raise/lower, sound/recoil/stagger and torch stow/restore. Take the bolt cutters.
5. Use the newly appeared cellar door. Let the abduction and voiced captive wake finish. The new objective identifies three gate items: bolt cutters, padlock key and winch lever. Explore reachable rooms/stairs and find all three; use closets or sound distraction as needed.
6. Return to the gate and apply its three requirements. The gate leaf must physically open; walk through the opening to trigger the actual ending. Confirm final text, frozen movement and the Play Again/Main Menu action.

## Saves and regression detours

Quit to menu and Continue during a stable kitchen objective, after the cellar key, and after collecting/applying captive gate items. Relaunch the executable between at least two checks. Confirm the next interaction, inventory/ammo, difficulty and gate collision match the saved state; Continue must not replay the arrival. Check settings survive every relaunch. Preserve personal slots before deliberately corrupting files; the automated atomic-save fixture uses backed-up test slots.

Record the build hash, stage/objective, language/settings, steps and screenshot/audio timestamp for any defect. Desktop rendering and measured file loudness do not establish real-device audio or Android performance. Asset/voice restrictions are listed in ASSET_LICENSES.md; this local review build is not commercially cleared.
