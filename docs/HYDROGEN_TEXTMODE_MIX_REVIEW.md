# Text-only mix review — 18 Nov 2026

## Capture

- Run: `hyd_text_movie`, `--args full textmode`
- Video: `evidence/video/full_playthrough_textmode.mp4` (13:46.53, 1280×720, 30 fps, H.264 CRF 26, AAC 128 kb/s)
- The full route was watched in VLC. Integrated loudness of the AAC track: **−22.5 LUFS**.
- The desktop playback surface returned video frames but no audio samples to this review. The notes below separate visual/timing observations and code-level mix findings from subjective listening. Claude should listen to the MP4 before release and confirm the items marked for listening.

## Timestamped observations and actions

| Movie time | Scene / cue | Review and action |
|---|---|---|
| 00:00–00:25 | Studio card, menu, opening | The capture begins cleanly and reaches the rainy road. There is no speech over the opening card; let the storm bed establish the scene. No gain change. |
| 01:16 | Station shop | The route moves from the wet exterior into the shop. Traffic and station loops are already wired. Keep the exterior-to-interior transition; no extra layer was added. |
| 01:56–02:20 | Attendant’s long explanation | Text is fully visible at the end of the line. The voice is muted in text mode, but `_begin_voice_duck` still ran for its duration, stacking the full music and ambience reductions. Reduced text-mode duck depth (see `audio_manager.gd`, `audio_director.gd`, and `ambience_beds.gd`). Listen for tick level against the long line. |
| 02:50–04:35 | Rainy drive and wipers | This is a long speech-free bridge. The windshield rain, wipers, and drive ambience are the cues carrying it; keep their timing and location. Claude should check that the rain/wiper bed remains audible without masking the road score. |
| 05:27 | Porch greeting | Chachu’s line types onto the caption. The line is readable while the character remains in frame. Lowered the tick by 2 dB and made speaker pitch separation clearer; listen for readability and tick audibility. |
| 06:28 | Dinner hold | The table beat has a short quiet interval with the seated uncle and the “Eat” prompt. Keep room tone and house details under the pause; do not add a new cue. |
| 07:20 | Dinner line | Chachu’s closing dinner line types across the subtitle area. The line remains legible. Text-mode duck reduction prevents the full voice-only dip from taking the room bed away during this caption. |
| 08:10 | TV news and Uncle’s reaction | The TV picture and Uncle’s caption share the beat. Keep the TV static source at its existing trim pending listening; raising it without an audible comparison could make the voice-on mix worse. Check TV static under the typed line and verify it does not compete with text. |
| 09:17 | Police knock | Farhan appears at the doorway and the next caption begins. Rain remains visible outside; no new positional cue was necessary. Listen for the knock and rain to read from their expected positions. |
| 10:07 | Hallway startle | The close-up lands without a caption visible in this sampled frame. The existing scare/voice cues are wired; no additional stinger was added. Claude should verify that the existing impact and ambience carry the beat with voices muted. |
| 11:01 | Blackout wake | Near-darkness and Noor’s “Power’s out” caption form a deliberate quiet reveal. Do not raise the whole ambience bed here; the revised lighter dialogue duck is limited to speech/caption windows. |
| 11:54 | Garden stealth | “Quiet now” accompanies the flashlight search. The low bed is intentional for stealth. Check that outdoor rain/forest detail is still perceptible on headphones. |
| 12:47 | Brass key pickup | The item card is visible and centered. The existing pickup cue owns this interaction; no new layer was added. |
| 13:38–13:46 | Escape ending / end of movie | The ending card resolves to black and VLC reaches end-of-file. Preserve the intentional closing silence. |

## Measured level

The complete AAC track measures **−22.5 LUFS integrated**. This indicates headroom in the rendered session and gives no reason for a blanket master gain increase. It cannot establish whether an individual tick, scare, or ambience layer is subjectively too loud or too quiet.

## Listening items for Claude

1. Listen to the MP4 from start to end for any quiet stretches where rain, wipers, or room tone disappear.
2. Check the 01:56–02:20 attendant line, 05:27 porch, and 07:20 dinner caption for tick audibility and fatigue.
3. Compare the 08:10 TV line with the TV static and the 10:07 startle with voice audio muted.
4. Confirm the blackout at 11:01 stays intentionally quiet while the 11:54 outdoor stealth bed remains audible.
5. Compare the same porch, dinner, and TV spans in the voices-on spot check; report any masking from the adjusted tick levels or existing TV static.
