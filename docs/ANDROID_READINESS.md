# THE UNCLE — Android / Google Play readiness checklist

Paid game, Godot 4.7.2 GL Compatibility (OpenGL ES 3), package `com.theuncle.game`. Started 2026-11-13 after the first phone test
(POCO C75, Helio G81 + Mali-G52 MC2): crash after start, no touch controls seen, no auto graphics, no logo / loading screen,
road start visible behind the car. Tick a box only when it is verified on a real phone (write the phone).

Legend: [x] done and verified · [~] done in code, not yet verified on a phone · [ ] open. Owner in brackets.

## 1. Must not crash or freeze (Play "core app quality", Android vitals)
- [ ] No crash in a full play-through on a LOW phone (Mali-G52 / 4 GB class) and a MID phone. **Crash on POCO C75 open — need logcat** [User + Claude]
- [~] Fewer long freezes: phone menu is a still image (no 2nd house in 3D), captive house built during the sleep fade, scene loads on a background thread. Remaining one-frame jobs (PC): house batch 0.75 s, collision 0.58 s, captive 2.2 s (under the sleep fade). [Claude]
- [~] Scene switches show a loading screen and load in the background (`scripts/ui/loading_screen.gd`). [Claude]
- [ ] Memory: peak under ~1.2 GB on a 4 GB phone; video memory under ~300 MB. [Claude]
- [~] Shadow maps capped at 2048 on phones (4096 = 64 MB each). [Claude]
- [ ] No shader compile freezes the first time a room / effect is seen (warm-up behind the loading screen). [Claude]
- [ ] Physics under 4 ms per frame on desktop (13 ms measured at the porch, 2026-11-13). [Claude]
- [ ] 30+ fps average in the house on the low phone, no hitch over 100 ms in normal play. [User measures, Claude fixes]
- [ ] 15 minutes of play: phone warm, not hot; no throttling drop below 25 fps. [User]

## 2. Phone behaviour
- [~] First-person hand stays in the bottom-right corner on any screen shape (arms follow the aspect ratio).
- [~] Navigation marker to the current objective (distance, edge arrow, UPSTAIRS/DOWNSTAIRS). Objectives stay 9 s.
- [~] Graphics preset chosen automatically on first start from GPU / RAM / cores (`graphics_settings.gd device_tier`). [Claude]
- [~] Back gesture opens / closes the pause menu, never kills the game (`quit_on_go_back=false`, `game_manager._notification`). [Claude]
- [~] Leaving the app (home, call, notification shade) pauses the game. [Claude]
- [~] Touch controls render at 20:9 (stick, RUN, CROUCH, JUMP, TORCH, pause; USE appears on a target). Objective moved clear of pause. Phone check open. [User]
- [~] Intro drive on phones: "The car drives itself. Tap the screen to skip." [Claude]
- [ ] Every interaction reachable by touch (prompts become the USE button label). [User verifies]
- [ ] Text readable on a 6" phone at arm's length (subtitle, objective, prompts, menus). [User]
- [ ] Notch / punch-hole and rounded corners: nothing important under them (safe area). [Claude]
- [x] Landscape only (sensor landscape), immersive full screen. 
- [ ] Audio: pauses with the app; respects phone volume; voices audible on phone speaker. [User]
- [ ] Vibration only on scares / hits, and switchable off in Settings. [Claude]
- [ ] Save / Continue survives the app being killed in the background. [Claude + User]

## 3. Build and store technical rules
- [x] 64-bit (arm64-v8a). [x] min SDK 24 (Android 7). [x] target SDK 36. (Play requires a recent target API every August — re-check before upload.)
- [ ] 16 KB memory page support (required for apps targeting Android 15+): check the Godot 4.7.2 template with `zipalign -c -P 16` / Play's App Bundle Explorer. [Claude]
- [x] Android App Bundle (.aab) for the store, 114 MB (Play base-module limit 200 MB download). Review APK for side-loading tests.
- [ ] Release keystore (not the debug key), kept outside the repo, passwords only in environment variables; Play App Signing enabled. [User creates, Claude wires]
- [ ] Decide the final package name NOW (it can never change after the first upload). Suggested: `com.lasharystudio.theuncle`. [User]
- [ ] version/code increases on every upload; version/name "1.0.0". [Claude]
- [x] Permissions: only VIBRATE. No internet, no storage, no location. (Analytics is local only.)
- [~] App icon: adaptive icon (foreground / background / monochrome 432 px) + 512 px store icon from the game's own art. [Claude]
- [~] Boot splash image + studio splash + loading screen with the logo. [Claude]
- [ ] Pre-launch report in Play Console: 0 crashes, no accessibility blockers. [User uploads, Claude fixes]

## 4. Store listing and policy (Play Console)
- [ ] Developer account. NOTE: personal accounts created after Nov 2023 must run a CLOSED TEST with at least 12 testers for
      14 days in a row before production. Start this early. [User]
- [ ] Store listing EN (+ UR): title ≤30, short ≤80, full ≤4000 characters. [Qoder Q1]
- [ ] Graphics: icon 512x512, feature graphic 1024x500, 4–8 screenshots (landscape 16:9, from the real game). [Gemini G3 + Claude]
- [ ] Privacy policy URL (even with no data collected). [Qoder Q1 writes, User hosts]
- [ ] Data safety form: "No data collected or shared". [Qoder Q1, User submits]
- [ ] Content rating questionnaire (IARC): horror, blood, violence; expect Teen/16+. [Qoder Q1, User submits]
- [ ] Target audience: 16+ / 18+, not designed for children (avoids the Families policy). [User]
- [ ] Ads: none. In-app purchases: none. Price set (paid app needs a payments profile / merchant account). [User]
- [ ] All asset and voice licences allow a paid game (FINISH_PLAN A1, A2). [Gemini G1, User]

## 5. Release gate
All boxes in sections 1–4 ticked, full route + continues pass on desktop, one full play-through on the low phone and one on a
mid phone without a crash, closed test finished, then production rollout at 20 % first.
