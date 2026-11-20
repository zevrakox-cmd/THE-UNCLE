# Android emulator self-test (21 Nov 2026)

## Setup
- **Emulator:** Android 14 x86_64 image (`system-images;android-34;default;x86_64`). AVD `UncleLowEnd`: 1640x720 landscape, 2 cores, 3 GB RAM, host GPU through the emulator's OpenGL ES 3.1 translator. AEHD acceleration.
- **Build:** the game exported as x86_64 (`build/android-emu/TheUncleEmu_x86_64.apk`), same project and settings as the review APK.
- **What it can tell us:** behaviour on Android (touch HUD, back key, background and resume, first run, layout at 20:9, the phone renderer path).
- **What it can't tell us:** Mali-G52 performance. It draws with the PC's GPU through a translator, so load times are inflated and fps means nothing.
- **How to start it again:**
  - `emulator -avd UncleLowEnd -gpu host`
  - then `adb install -r build/android-emu/TheUncleEmu_x86_64.apk`

## What works on Android
- First run: the language, voices, subtitles, brightness calibration and content warning screens all work.
- The main menu with its live 3D room, the night setup, and the RE-style loading screen.
- The intro drive with touch pedals and steering. Its fork hint and reflector posts show.
- At the station on foot:
  - the Granny-style HUD (joystick, jump, crouch, run, pause, phone)
  - the USE button appears on the pump
  - the tank fills and the objective chain advances
- In-game phone: readable, with notifications and badges.
- **Android back key:** the first press closes the phone, the second opens the pause menu, and the game never quits.
- **Home, then back to the game:** the game is paused on return, with the same session and no restart.
- No crash and no errors in the log. About 430 MB of RAM in use.

## Fixed in this pass
1. **Intro title card:** "13 November / The forest road..." covered the touch steering buttons. On touch it now sits top-left.
2. **Touch driving buttons:** almost invisible at night, because the rim used the dark fill colour. They now have bone rims, like the HUD.
3. **Station shop front and island columns:** burned flat white on the phone renderer. Station lamps are at 62% there; PC is unchanged.
4. **Interacting on touch was fiddly:** the pump nozzle took three aims. The interaction probe on phones is now 32 cm, was 15 cm. Wall and line-of-sight checks are unchanged.
5. **House static batching under the intro:** it took 10 ms of every frame for about 60 s on the emulator. Phones now work in 4 ms slices.

## Suggestions, not done yet
- **UI, for Sol** (appended to `docs/prompts/SOL_SETTINGS_PARITY_2026-11-20.md`):
  - **First run:** five screens in a row before the menu. Merge language, voices and subtitles into one screen, with defaults pre-selected.
  - **Difficulty highlight:** in "Choose your night", Practice is highlighted while ▶ marks Normal. Make the focus follow the selection.
  - **Urdu row on the language screen:** the unselected اردو row is so dim it reads as disabled. Brighten unselected rows.
  - **Voices screen:** nothing is shown as the default. Highlight "Off (recommended)".
- **Loading:** the emulator took about 100 s on the first house frame (shader compile and texture upload through the translator), behind a full loading bar. On the POCO, measure the real time. If it is over about 20 s, show a "Preparing the house..." line under the full bar so it never looks frozen.
- **Night drive darkness:** the forest drive is very dark on a phone screen. If the tester agrees, raise the headlight reach on the phone renderer.
- **Real-device numbers:** use the three-finger fps readout on the POCO, as before.
