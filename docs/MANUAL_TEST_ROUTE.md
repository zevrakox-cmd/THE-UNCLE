# THE UNCLE — Manual test route (start to ending)

**Historical route below. Use [REVIEW_BUILD_MANUAL_ROUTE.md](REVIEW_BUILD_MANUAL_ROUTE.md) for the current review build and exact acceptance checks.** Earlier wording about blanket blobs/procedural figures and testing both endings is superseded.

Run the project (`Godot --path .`) or the exported build. Tell me anything that does not behave as written here.

## 0. Boot and menus
1. Studio splash shows **LASHARY STUDIO**. First run: language screens (UI language → voice language → subtitles → policy/tips/brightness). Pick **Urdu** once and check every screen below is Urdu, then switch to English in Settings → Language.
2. Main menu → **Credits**: must read "Created, designed and directed by ABDUL MUEED LASHARY (Mueed) — Lashary Studio."
3. Settings → **Display**: Window mode, Resolution, VSync, Quality preset, Shadow quality, Anti-aliasing, Texture filtering, Render scale, PSX look, Scanlines, Vignette, Brightness. Each one must visibly change something; quit and relaunch: values persist. Changing a detail option flips the preset to "Custom".

## 1. Act 1 — arrival and dinner
1. New Game → intro → front porch. Knock. **Camera should settle on the Uncle's face** with a slow zoom while he speaks (greeting). Control returns after his lines.
2. Walk in, take the seat (E). During dinner the camera stays on his face; he breathes, glances at you, nods and gestures. Press E to stand when prompted (camera is free again).
3. Living room TV scene, Uncle goes upstairs.
4. Kitchen: walk round the island (it is now 0.3 m further west; collision matches the table exactly), fridge → leftovers → oven → timer.
5. **Police**: the officer is a textured police model who walks in from the gate, climbs the steps and knocks. Open the door: camera on his face, gesture/head animation while he talks, he walks off afterwards. Lock the deadbolt.
6. Oven ding → upstairs. Check the staircase: smooth climb, no snagging on steps.
7. Hall: the Uncle startles you. Go to the guest bedroom and use the bed: **lie down, look up, eyelids close, overhead shot of the sleeper breathing under the blanket, fade.** Power cut.

## 2. Act 2 — blackout (previously reported stuck)
1. Pick up the flashlight from the bed (hands + flashlight model from the Uncle Assets pack; the body casts a full-body shadow in the moonlight/room light).
2. **Light switch** (north wall of the bedroom by the door): the hand reaches, the lever clicks, the tube flickers, **bursts** (flash, sparks, falling glass, SFX) and stays dead; the room remains dark. Aarav: "Dead. The whole colony must be out."
3. **Window** (east end of the bedroom): the camera turns and zooms to the glass; lightning shows the figure on the road straight out of the window (centre of the frame, not off to a side).
4. Uncle's room: key. Notice no cassette tapes anywhere (system removed).
5. Rain: stays out of the porch, the corridor under the roof and the back of the house — stand under every roofed area and look at the ceiling line.

## 3. Act 3 — stealth, cellar, escape
1. Stealth HUD (bottom-left, **now semi-transparent**), Uncle patrols/chases. No red outlines on bright edges any more.
2. Back garden → hatch → cellar: **real brick/concrete textures, dried blood on the walls, streaks, prints, drag trail**. Take shotgun and bolt cutters.
3. Gate chains → ending / captive chapter (abandoned house: dried blood on the walls throughout, three items, gate).
4. Finish both endings you can reach and confirm the end screen text language follows the UI language.

## What to look at closely
* Dialogue clarity: the Uncle and the officer are new ElevenLabs lines (dry, level-matched); the Master-bus "empty room" reverb is gone (reverb now only on world SFX/ambience). Tell me if any voice still sounds wrong.
* Anything English left when Urdu is selected.
* Blood decals: finer grain, dark dried colour.
* Performance with Shadow quality High + MSAA 4x on your phone/PC target.

## Known limits (see docs/DEV_REPORT.md)
Urdu strings need native proofreading; Urdu voices are Edge-TTS placeholders; ElevenLabs is on the free plan; asset-pack licences must be confirmed.
