# THE UNCLE — Google Play Store Assets Checklist

Everything Google Play needs for the **THE UNCLE** listing. Sources, dimensions,
and exact copy are listed below so the marketing build pipeline (and CI) can
produce them deterministically.

> **Placeholder convention:** anything wrapped in `<<…>>` is a value to be
> filled in before submission. Don't ship placeholders to the Play Console.

---

## 1. App identity

| Field                | Value                                                        |
|----------------------|--------------------------------------------------------------|
| App name             | The Uncle                                                    |
| Short name (30 char) | The Uncle                                                    |
| Package              | `com.theuncle.game`                                          |
| Default language     | English (United States) — `en-US`                            |
| Category             | Game → Adventure / Horror (Play: `GAME_ADVENTURE`)           |
| Content rating       | Teen / PEGI 12 (mild horror, no graphic violence)            |
| Version              | 1.0.0 (version/code bumps per release)                       |

---

## 2. Current app description (v1.0.0)

These are the live strings for the Google Play listing as of v1.0.0.

### Short description (≤ 80 characters)

```
Survive the night in your uncle's house. The Guest is waiting.
```

### Full description (≤ 4000 characters)

```
You are twelve years old. It is 1987. Your uncle has been dead for nine years.

THE UNCLE is a single-session first-person horror game about a night you
should not have spent in the house on Briar Lane. The tapes are in the
attic. The Guest remembers every one of them.

EXPLORE
Move room to room through a house that knows you are coming back. Six
chapters, six rooms. The front hall. The dining room. The kitchen. The
study. The bathroom. The hallway outside your old bedroom. Each one
holds something you tried to forget.

LISTEN
Your uncle was a sound recordist. Half the game is on audio. Find the
tapes. Press play. The voices on them are not all his. Some of them are
yours, recorded years from now, in a house that does not exist yet.

HIDE
The Guest walks when the lights are off. It walks toward the rooms you
are loudest in. Crouch under tables. Close doors quietly. Do not let it
hear you breathing. Do not let it see the flashlight.

CHOOSE
There is no single ending. There are four. Some of them you can earn.
Some of them you have to deserve. None of them explain everything.

FEATURES
- Six chapters, one night, roughly 90 minutes of play
- First-person exploration with stealth and inventory puzzles
- VHS-style audio logs that react to your choices
- Four distinct endings, each gated by what you chose to listen to
- New Game+ with random item locations and Guest patrol variance
- Five challenge modes: Hardcore, Speedrun, Permadeath, No-Hide, Daily
- 21 achievements with persistent progress
- Six-language localization (English, French, German, Spanish, Japanese, Chinese)
- Mobile touch controls + keyboard + gamepad
- Built in Godot 4.7 — runs on any modern Android phone

THE UNCLE contains no microtransactions, no ads, and no online
components. Your save file lives on your device. The house does not
phone home.

A note on content: the game deals with grief and the supernatural. There
is no graphic violence. There are no jump scares built around gore. The
horror is in the things the house already knows about you.

Made by one person with a microphone, a flashlight, and a lot of tape.
```

---

## 3. Screenshots list

All screenshots: 16:9, 1920 x 1080 px (or 1080 x 1920 portrait for phone).
Upload JPG/PNG, <= 8 MB each, no transparency. Phone and 7" tablet form
factors must each be covered.

The eight required shots are listed in narrative order. Treat them as
story beats, not just visuals — they have to convince someone to tap
"Install" within three seconds.

| #  | Filename                          | Story / function                                                       | Source                                                |
|----|-----------------------------------|------------------------------------------------------------------------|-------------------------------------------------------|
| 1  | `01_main_menu.png`                | Main menu. Cassette tape motif, "PRESS PLAY" prompt, dim phosphor text.| In-editor capture of `scenes/ui/main_menu.tscn`.      |
| 2  | `02_entry_hall.png`               | First-person view of the entry hall. Coat rack, stairwell, front door ajar. Soft static overlay. | Player spawn point in `house.tscn`. |
| 3  | `03_dining_room.png`              | Dining room. Long table, single place setting, photo frame face-down.  | "dining" room in `house.tscn`.                        |
| 4  | `04_tape_playing.png`             | Tape deck UI close-up. Tape mid-spool. The waveform matches the VHS art heartbeat. | `tv_static_overlay.gd` + `Game.show_tape(...)`. |
| 5  | `05_guest_encounter.png`          | The Guest in the doorway — silhouette only, eyes not visible. Player crouched behind an armchair. Tension moment. | Trigger scare `_play_scene("hallway_glance")`. |
| 6  | `06_hiding.png`                   | POV crouched under a table, flashlight off, the Guest's feet visible at the door. Subtitle: "Don't breathe." | `Interactable = hiding_spot`, guest patrolling. |
| 7  | `07_ending_a.png`                 | Ending A: the front door, dawn visible through it. Player has escaped. Title card overlay "THE GUEST LET YOU GO". | `ending_sequences.gd::play_ending_a`. |
| 8  | `08_ending_d.png`                 | Ending D: the recording booth. Microphone, red light, the house visible through the window — backwards. Bleak. | `ending_sequences.gd::play_ending_d`. |

> Tip: in-engine, set the window to 1920 x 1080 and
> `stretch/mode=canvas_items`, then `take_screenshot()` from a debug binding.
> Keep an in-editor hotkey (`F12`) wired up so screenshots are reproducible
> per build. Output paths should be `store_assets/<name>.png`.

[PLACEHOLDER: storyboard of all 8 screenshots side-by-side in order]

---

## 4. Feature graphic spec

The feature graphic is the banner Google Play shows above the screenshot
carousel. It is required.

### Dimensions

- **Path**: `store_assets/feature_graphic_1024x500.png`
- **Size**: 1024 x 500 px (exact)
- **Format**: PNG or JPG
- **File size**: <= 1 MB
- **Aspect ratio**: locked at 2.048:1 — do not crop

### Composition

- **Left two-thirds**: a VHS cassette on a dim, plum-coloured surface.
  Show the label with a hand-written title in grandma's handwriting —
  unreadable, but the kind of handwriting the player already recognises.
- **Right one-third**: large serif title **"THE UNCLE"** in off-white,
  with the tagline **"Survive the night."** underneath in a lighter weight.
- **Background**: deep plum gradient (#2a1a2a → #0d0810) overlaid with a
  subtle static-noise texture at low opacity.
- **No UI mockups** — Play rejects feature graphics that imitate phone
  chrome (status bars, navigation, app UI).
- **No text overlays beyond the title + tagline** (no "Now on Android",
  no logos, no screenshots inside the graphic).

### Source files

Design in Figma / Photoshop at the master resolution (2048 x 1000 px, then
export at 1024 x 500). Keep the editable source next to the export at
`store_assets/source/feature_graphic_master.fig` /
`feature_graphic_master.psd`.

[PLACEHOLDER: the feature graphic itself, 1024 x 500 PNG, plum background,
VHS cassette on the left, serif title on the right.]

---

## 5. App icon

Already produced from `icon.svg` by `scripts/build/gen_icons.gd`:

- `assets/icons/main_192x192.png` — legacy launcher icon (required)
- `assets/icons/main_512x512.png` — Play Store high-res graphic (required)
- `assets/icons/main_1024x1024.png` — source master, kept for marketing re-use
- `assets/icons/adaptive_foreground_432x432.png` — Android 8+ adaptive icon
- `assets/icons/adaptive_background_432x432.png` — adaptive backdrop
- `assets/icons/adaptive_monochrome_432x432.png` — themed icon variant

Regenerate any time `icon.svg` changes:

```bash
godot --headless --script scripts/build/gen_icons.gd
```

[PLACEHOLDER: 512 x 512 master icon rendered, plum background, white VHS silhouette.]

---

## 6. Promo graphic (optional)

- **Size**: 1024 x 500 px (same as feature graphic; Play will accept either).
- Skip for v1.0.0; add once marketing spend is in play.

---

## 7. Video (optional)

A 30-second trailer is strongly recommended. YouTube URL goes in the
"Video" field on the Play Console. Skip for v1.0.0 if bandwidth is tight.

---

## 8. Privacy & compliance

### Privacy policy URL (REQUIRED)

```
<<https://your-domain.example/the-uncle/privacy>>
```

Even though the game collects **nothing** and has **no network calls**, the
Play Console rejects submissions without a working privacy URL. Host a
single static page that says so:

> THE UNCLE does not collect, transmit, store, or share any personal
> data. The game runs entirely on your device. Save files are written to
> the application's private storage and are deleted when you uninstall
> the app. No analytics SDK is included. No advertising SDK is included.
> No network requests are made at runtime.
>
> Contact: `<<privacy@your-domain.example>>`

### Data safety form (Play Console)

Answer all questions truthfully. Suggested answers for this game:

| Question                                            | Answer        |
|-----------------------------------------------------|---------------|
| Does the app collect or share any of the required data? | No         |
| Is all of the user data collected by your app encrypted in transit? | N/A    |
| Do you provide a way for users to request that their data is deleted? | N/A |
| Does your app use any advertising IDs?              | No            |
| Does your app use any data for analytics?           | No            |
| Does your app use any data for fraud prevention, security, or compliance? | No |

### Content rating questionnaire

Filled in via Play Console → "Content rating". Self-certifies as
**Teen / PEGI 12** because of:

- Mild supernatural horror (no graphic violence)
- References to grief and death of a family member

It does **not** trigger the violence / language / drugs categories.

### Government declarations

App is not designed primarily for children → set "Not designed primarily
for children" = true and "Designed primarily for children" = false.
Age range for non-child app: 13+.

---

## 9. Localization

| Code  | Language                | Translation file            | Notes                                |
|-------|-------------------------|------------------------------|--------------------------------------|
| en    | English (United States) | `locales/en.json`            | Default. Voice lines recorded in English. |
| fr    | French                  | `locales/fr.json`            | UI only.                             |
| de    | German                  | `locales/de.json`            | UI only.                             |
| es    | Spanish                 | `locales/es.json`            | UI only.                             |
| ja    | Japanese                | `locales/ja.json`            | UI only.                             |
| zh    | Simplified Chinese      | `locales/zh.json`            | UI only.                             |

The Play Console listing ships in `en-US` only at v1.0.0. Additional
listing locales can be added once the audio pipeline is settled (the
voice recordings are in English).

---

## 10. Asset generation workflow

```bash
# Icons (regenerate every time icon.svg changes)
godot --headless --script scripts/build/gen_icons.gd

# Screenshots: capture from inside the running game
# (F12 in editor, or scripted capture_scene() per scene)

# Bundle into a submission-ready zip (manual):
cd store_assets && zip -r ../build/play-store-assets.zip .
```

---

## Final pre-submission checklist

- [ ] All 8 screenshots saved at 1920 x 1080 (or 1080 x 1920)
- [ ] Feature graphic at 1024 x 500
- [ ] App icon at 512 x 512
- [ ] Short description <= 80 chars
- [ ] Full description <= 4000 chars
- [ ] Privacy policy URL reachable
- [ ] Data safety form completed
- [ ] Content rating questionnaire completed
- [ ] AAB is signed with the production keystore
- [ ] `version/code` is higher than the previous submission

When every box is checked: **ready for Play Store submission**.