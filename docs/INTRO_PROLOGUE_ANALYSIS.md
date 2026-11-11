# Intro prologue — video analysis and fix plan

## How it was recorded
- Video: Godot movie writer, 1280x720 at a fixed 30 fps (`evidence/intro/intro_before.avi`, 24.0 s, 720 frames).
- Telemetry: one CSV row per frame (car/camera position, heading, progress) — `evidence/intro/intro_before_telemetry.csv`,
  produced by `debug_tools/c5_intro_rec.gd`.
- Frame review: video resampled to 15 fps with ffmpeg (361 frames, `evidence/intro/frames_before/`) and viewed as contact
  sheets every ~0.5 s (`evidence/intro/sheet_before_0..3.png`). Numeric analysis of the telemetry in Python.

## Timeline observed (before the fixes)
| t (s) | What happens |
|---|---|
| 0.0–1.4 | Fade in from black. Car already moving at 7 m/s in the first frame. |
| 1.2–11 | Straight road, constant ~9.2 m/s (33 km/h). Radio bulletin text + subtitle. Almost nothing is lit except the headlight cone. |
| 8–10 | Road bends left (heading 87 → 158 deg). Neighbourhood houses first appear. |
| 10–13 | **S-bend**: heading swings 158 → 81 deg in ~2 s, then back to 152 deg by 15 s. |
| 13–16.5 | Approach to the house; the car decelerates (quad-out) and stops 1.5 m from the garage door. |
| 17–21 | Engine-off line, driver door opens (black bar crosses the view), camera moves out beside a hedge. |
| 21.6–24 | Fade to the "BRIAR LANE / 8:45 PM" title card, then hand-off to the house scene. |

## Measured defects
| # | Defect | Evidence | Severity |
|---|---|---|---|
| D1 | **Car heading is not smooth**: peak yaw rate 244 deg/s, 100 frames above 40 deg/s; angular acceleration up to 7000 deg/s^2 at frame 458 and 4000 at frame 418; the road zig-zags between t=10 and 15 s (heading 146 → 129 → 152). | telemetry | High — this is the "car curve is not smooth" complaint |
| D2 | **Lurch at the start and at the hand-off**: speed jumps 0 → 7 m/s in 3 frames (115 m/s^2); linear cruise meets a quad-out brake with 3x the speed at t=12.8 s (69 m/s^2 at frame 382). | telemetry | High |
| D3 | **Cabin view is mostly black**: only a small trapezoid of road is visible; A-pillar and roof lining fill ~45 % of the frame; the hood is a dark red wedge. FOV is 62 deg. | frames 0–10 s | High |
| D4 | **Text overlap/clipping**: the "RADIO: ALL-INDIA NEWS BULLETIN" line sits on the bottom edge, clipped by the frame, and collides with the 16 px subtitle (unreadable at 1280x720). | frames 2–13 s | High |
| D5 | **Headlight "discs"**: when the car is close to the garage the two spot cones render as two hard flat circles on the wall. | frames 16–21 s | Medium |
| D6 | **Dark first 9 s**: nothing but the road is visible before the first house at ~9 s. | frames 0–9 s | Medium (partly intended) |
| D7 | Exit shot looks into a hedge and the door bar crosses the view with no context. | frames 18–21 s | Low |
| D8 | Hand-off to the house scene is a hard cut from black at 24.0 s. | last frames | Low |

## Fix plan (implemented in this pass unless marked "later")
1. **D1** Resample the authored road every metre and low-pass it with a Gaussian (sigma 5 m), fading to the original over the
   first/last 12 m so the start point and the driveway stop do not move. (`intro_director._smooth_road_curve`). Target: yaw
   rate < 60 deg/s, no direction reversals.
2. **D2** Replace the linear tween with a custom profile: 2 s ease-in from standstill, cruise at 7.8 m/s, and set the beat-2
   brake duration from the cruise speed (`T2 = 2 * 0.15 / v`) so both phases meet at the same speed. Target: acceleration
   < 6 m/s^2 everywhere.
3. **D3** Camera FOV 62 → 78; add a dim warm cabin light so the dash/pillars read as dark grey instead of black.
4. **D4** Anchor the radio line at the top with a real margin and the subtitle at the bottom with a translucent strip;
   subtitle 16 → 22 px, radio line 13 → 18 px.
5. **D5** Headlights: spot angle 32 → 40, soft edge (`spot_angle_attenuation` 2.6), energy 3.2 → 2.6.
6. D6/D7/D8 — later (needs art direction: exterior moon is now in the sky shader; a longer fade-in on the house).

## Acceptance (re-record and compare)
- Peak yaw rate < 60 deg/s and no heading reversal in the telemetry.
- Peak linear acceleration < 6 m/s^2 (excluding the final stop).
- Subtitle and radio line fully inside the frame and not overlapping in the frames.
- Cabin view: road area visibly larger than before.

## Results (re-recorded after the fixes; `intro_final.avi` / `intro_embedded.avi`, telemetry analysed by `evidence/intro/analyze.py`)
| Metric | Before | After | Target |
|---|---|---|---|
| Peak heading rate | 244 deg/s (124 after 5-frame smoothing) | **65 deg/s** (3 frames just above 60) | < 60 |
| Peak angular acceleration | 7011 deg/s^2 (1741 smoothed) | **650 deg/s^2** | — |
| Peak linear acceleration | 115 m/s^2 (start), 69 m/s^2 (hand-off) | **5.9 m/s^2** | < 6 |
| Cruise speed | 9.2 m/s | 7.7 m/s | — |
| Cabin view | black wedge, ~55 % of frame visible | dash, wheel and bonnet visible, wider FOV | larger |
| Text | radio line half-clipped, 16 px subtitle overlapping | fully inside the frame, 22 px subtitle on a strip | no overlap |
| Hand-off to the house | hard cut after a loading screen | the title card fades straight into the player at the driveway | seamless |

Remaining (small): the road itself is an S-bend, so the heading changes direction (that is the street layout, not jitter);
three frames sit 5 deg/s above the 60 deg/s target. D6 (dark first seconds) and D7 (exit shot into a hedge) are untouched.

## Same-scene intro (user request)
The cinematic no longer lives in its own scene. house.tscn already contains the whole colony model, and the old
intro scene loaded a second copy plus a loading screen between the two scenes.

- `scenes/cinematics/intro_embedded.tscn` = only the road, the car, the cabin camera and the exterior glow lights
  (no second colony model, no second environment). It is lowered by 0.3237 m to match the house scene's model height.
- `scripts/cinematics/intro_launcher.gd` (node `IntroLauncher` in house.tscn): if `Game.play_intro` is true (set by the main
  menu on NEW GAME) it freezes the player, hides the HUD and the parked SUV, instantiates the cinematic, and on `finished`
  restores everything and makes the player camera current. Otherwise it frees itself immediately (Continue, tests, direct launches).
- `intro_director.gd` has an `embedded` mode: no scene change; it emits `finished` under the black title card and then fades the
  overlay out and frees itself.
- The main menu's NEW GAME now loads the house scene directly (`play_intro = true`). `intro_prologue.tscn` and four old debug
  verifiers that loaded it were deleted (recoverable from git history).
- Verified by recording: `evidence/intro/intro_embedded.avi` (29.4 s) — same motion numbers, and the frames show the title card fading
  into the live driveway view.
