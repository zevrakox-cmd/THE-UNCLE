# Phone test — THE UNCLE review build

File: `build/the-uncle-review.apk` (debug build, arm64 phones, Android 7+).
It installs as a separate app called **The Uncle Review**, so it never clashes with the store version later.

## Install (once)
1. Copy `the-uncle-review.apk` to the phone (USB cable, Google Drive or WhatsApp "send to myself" as a document).
2. Tap the file on the phone. Android asks to allow installs from that app (Files / Drive / WhatsApp): allow it, then Install.
3. If Play Protect warns "unrecognised app", choose "Install anyway" (it's your own debug build).

Or with a USB cable and USB debugging on (from the project folder on the PC):
`adb install -r build/the-uncle-review.apk`

## While playing
- **Tap with three fingers at once** to show / hide the performance overlay (FPS, frame time, draw calls). Debug builds only.
- Use headphones once, speakers once.
- Play from New Game to an ending without skipping. Use `docs/PLAYTEST_CHECKLIST.md` for the scene-by-scene ticks.

## Tell Claude these numbers
| What | Where to look | Good | Problem |
|---|---|---|---|
| Phone model + Android version | Settings > About phone | — | — |
| FPS in the living room / dining (overlay) | three-finger tap | 30 or more | under 25 |
| FPS outside in the yard and garden | overlay | 30 or more | under 25 |
| Stutters (short freezes) | your feeling + overlay "max" | none in normal play | any freeze you notice |
| Phone gets hot after 15 min | touch | warm | too hot to hold |
| Text size (subtitles, objective, prompts) | eyes | readable at arm's length | you squint |
| Touch controls (move, look, interact buttons) | hands | comfortable | thumbs cover the screen / misses |
| Sound | ears | voices clear over ambience | voices too quiet / music too loud |
| Crash or stuck | — | none | where it happened + what you pressed |

A screenshot (Power + Volume down) of the overlay in any slow place is the most useful thing you can send.
