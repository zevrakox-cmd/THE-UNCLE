# Next agent prompts (2026-11-12)

## QODER — (nothing open) C2 cellar box reveal and the wall_photo.gd captions were done by Claude on 2026-11-12.

## ANTIGRAVITY / GEMINI — PACKAGE D1 (wall pictures) — still not delivered
Paste PACKAGE D1 from docs/AGENT_PACKAGES.md as-is. Add:
```
Output must exist as files in assets/textures/props/house/ (PNG, max 256 px, transparent around flat objects) plus README.md.
Most important first: family_dadi.png, family_chacha_young.png, ayat_ul_kursi.png, calendar_urdu.png. Check every Urdu word.
```

## GEMINI or QODER — PACKAGE D2 (Pakistani home models) — still not delivered
Paste PACKAGE D2 from docs/AGENT_PACKAGES.md as-is. Most important first: ceiling fan, monobloc plastic chair, water cooler,
gas heater, charpai, prayer mat, rehal. Files go to G:\Games For Playstore\TheUncle_Assets\Sourced_CC0\<name>\ + docs/MODEL_SOURCES.md.
(D1 and D2 were given out on 2026-11-12.)

---------------------------------------------------------------------------------------------------------------------------
# FINISH PLAN PROMPTS (2026-11-12) — see docs/FINISH_PLAN.md
Order to paste: G1 + G2 to Gemini/Antigravity, Q1 + Q2 to Qoder, G4 to Gemini when you decide on voices, G3 last.

## GEMINI / ANTIGRAVITY — G1: asset licence audit (release blocker A2)
```
Project G:\Games For Playstore\the-uncle (THE UNCLE, a PAID Android horror game). Supplied packs are in
G:\Games For Playstore\TheUncle_Assets\01_House ... 30_Fp hands and \new. Licence log: docs/ASSET_LICENSES.md.
Do NOT commit. Do NOT edit any .gd/.tscn/.tres/.import file. Do NOT run Godot. Do NOT delete or move any asset.

Task: for EVERY pack the game uses (rows in docs/ASSET_LICENSES.md marked "confirm" or SUPPLIED, plus any pack folder whose
files appear under the project's assets/ folder), find the ORIGINAL publisher page (itch.io, Sketchfab, OpenGameArt,
Unity Asset Store, Kenney, etc.) and read its licence.

Write one row per pack in a new file docs/LICENSE_AUDIT_2.md:
| pack folder | used in game (project path) | original URL | author | licence name | commercial use in a PAID game? yes/no/unclear |
| attribution required? exact credit text | redistribution limits | evidence (quote under 15 words + date checked) |

Rules:
- Only the publisher's own page counts. No forum posts, no re-uploads, no guessing from the file name.
- "Free" is not a licence. If no licence is stated, mark "unclear" and write what the page says.
- Save each licence text you find to G:\Games For Playstore\TheUncle_Assets\<pack>\LICENSE_FOUND.txt (with URL + date).
- Never type the user's name or e-mail into any website, form or search.
- For every pack that is "no" or "unclear": list 1-3 CC0 replacement candidates (URL, licence, triangle count, style match).
MINIMUM: every pack used by the game has a row with a yes/no/unclear answer and evidence.
RECOMMENDED: CC0 replacements for the "no"/"unclear" packs already downloaded into
G:\Games For Playstore\TheUncle_Assets\Sourced_CC0\<name>\ with a licence.txt.
Report: how many yes / no / unclear, and the exact list of packs that block release.
```

## GEMINI / ANTIGRAVITY — G2: cellar box models (B1)
```
Project G:\Games For Playstore\the-uncle. Do NOT commit, do NOT edit game files, do NOT run Godot.
Find and download CC0 3D models for the cardboard box in the cellar (the things of a missing 14-year-old boy and a woman):
1. a pair of school shoes (black, worn) - sneakers if no school shoes exist
2. glass bangles (a few thin rings, red/green) - or one metal bangle
Requirements:
- Licence: CC0 only (Poly Pizza, Kenney, Quaternius, OpenGameArt CC0, Sketchfab with the CC0 filter). No CC-BY-NC,
  no "personal use only", no ripped game assets.
- Format: .glb preferred (.gltf / .fbx / .obj accepted).
- MINIMUM: under 3,000 triangles per model, textures 512 px or smaller, real-world size written down.
- RECOMMENDED: under 1,500 triangles, 256 px textures, low-poly / PS1 look, one material.
- Save to G:\Games For Playstore\TheUncle_Assets\Sourced_CC0\<name>\ with licence.txt (URL, author, licence, date).
- Add rows to docs/MODEL_SOURCES.md (name, folder, URL, author, licence, triangles, texture size).
Report: what you found, preview image if any, anything missing.
```

## QODER — Q1: store texts, privacy policy, Data Safety, rating (A5)
```
Project G:\Games For Playstore\the-uncle. Read docs/STORE_LISTING_DRAFT.md, docs/RELEASE_CHECKLIST.md, data/story.md (v3)
and scripts/systems/analytics.gd. Claude found that analytics only keeps counts on the phone and sends nothing: verify it
yourself (search scripts/ for HTTPRequest, HTTPClient, http, upload) and list anything you find.
Do NOT commit. Do NOT edit .gd/.tscn files. Do NOT run Godot.
Write:
1. docs/store/LISTING_EN.md and docs/store/LISTING_UR.md: app name (max 30 chars), short description (max 80 chars),
   full description (max 4000 chars). Urdu must be natural Pakistani Urdu, not word-for-word.
2. docs/store/PRIVACY_POLICY.md: plain language; the game collects no personal data, works offline, saves only on the
   device; developer "Lashary Studio". No personal e-mail in the file: leave CONTACT_EMAIL as a placeholder.
3. docs/store/DATA_SAFETY.md: the answers for Play Console's Data safety form, question by question.
4. docs/store/CONTENT_RATING.md: answers for the IARC questionnaire (violence, blood, fear; no gambling, no user content,
   no purchases inside the game).
MINIMUM: all four files within Play's character limits (write the counts).
RECOMMENDED: two alternative short descriptions in each language.
Report: files written, character counts, anything in the code that contradicts "no data collected".
```

## QODER — Q2: Urdu first-pass review (B7)
```
Project G:\Games For Playstore\the-uncle. Files: data/i18n_ur.json ("speakers", "dialogue" keyed by voice stem, "strings"
keyed by the English text), docs/VOICE_LINES_FINAL.csv (all 44 voiced lines, English + Urdu), docs/URDU_REVIEW.md.
Do NOT commit. Do NOT run Godot. You MAY edit data/i18n_ur.json VALUES only (never the keys) and it must stay valid JSON.
Check every Urdu value: same meaning as the English; natural spoken Pakistani Urdu (Arham is 20; Chacha is old, warm and
quietly wrong; the officer is formal); the same word every time for the same thing (torch, Chacha, cellar, deadbolt);
no Hindi-only words; correct spelling and Urdu punctuation; names spelled the same everywhere (Arham, Nadeem,
Farhan Ali, Gulshan Enclave, Briar Lane).
Write docs/URDU_REVIEW_2.md: a table of every change (key, old, new, reason) and a list of lines you are unsure about.
MINIMUM: every string and dialogue value checked.
RECOMMENDED: shorter subtitle versions proposed for lines over 70 characters (in the review file, not in the JSON).
Validate after editing: python -c "import json;json.load(open('data/i18n_ur.json',encoding='utf-8'))"
```

## GEMINI — G4: voice casting sheet (A1). The USER buys or hires; you only prepare.
```
Project G:\Games For Playstore\the-uncle. Read docs/VOICE_LINES_FINAL.csv (44 lines), docs/VOICE_DIRECTION.md, data/story.md.
Do NOT commit, do NOT edit game files, do NOT sign up for or buy anything, never type the user's details anywhere.
Write docs/VOICE_CASTING.md:
1. Characters: Arham (20, Pakistani, English + Urdu), Uncle Nadeem / Chacha (60s, warm, slow, wrong),
   Sub-Inspector Farhan Ali (40s, formal, tired), TV anchor, radio announcer: age, accent, pace, reference adjectives.
2. Option A - ElevenLabs PAID plan (commercial use): the cheapest plan that covers 44 lines x 2 languages (count the
   characters in the CSV), whether the recommended model supports Urdu (cite ElevenLabs' own docs page and the date),
   voice-library picks for each character, settings.
3. Option B - human voice actors (Fiverr / Voices.com): the brief to post, expected price range, and the licence wording
   the user must get in writing ("full commercial buyout for a paid video game, worldwide, perpetual").
4. Delivery spec for either option: WAV 44.1 kHz mono 16-bit or better, one file per line named exactly <stem>.wav from the
   CSV, no music or effects, 0.2 s silence at head and tail, peak -3 dBFS.
MINIMUM: both options with costs and the exact licence proof the user must keep.
RECOMMENDED: a 3-line audition script per character.
```

## GEMINI / ANTIGRAVITY — G3: store graphics (A5), last
```
Project G:\Games For Playstore\the-uncle. Read docs/STORE_LISTING_DRAFT.md, docs/STORE_SCREENSHOTS_PLAN.md,
docs/CAPSULE_ART.md, data/story.md (v3). Do NOT commit, do NOT edit game files.
Make for Google Play:
- Feature graphic 1024x500 PNG (no transparency): "THE UNCLE", dark PS1 horror look, a house at night; no real person's
  face, nothing copied from other games.
- App icon 512x512 PNG (32-bit), still readable at 48 px.
- Save to assets/store_assets/ (excluded from the game build) with a README.md: tool used, prompt, and the tool's terms
  for commercial use of its output.
MINIMUM: both files at the exact sizes. RECOMMENDED: 3 variants of each for the user to pick.
Gameplay screenshots come from the game itself (Claude makes them); never draw fake gameplay screenshots.
```
