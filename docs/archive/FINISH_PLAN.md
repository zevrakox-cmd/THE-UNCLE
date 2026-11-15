# THE UNCLE — finish plan (2026-11-12)

Goal: a paid Play Store release with no legal risk, no broken scenes and smooth play on a mid-range phone.
Decision (user, 2026-11-12): the house stays the American model. Everything else below gets fixed.

Owners: **Claude** = engine/3D/code. **Qoder** = text, docs, research that needs no images. **Gemini/Antigravity** = web
research, downloads, images. **User** = purchases, accounts, keys, phone test, final approvals.
Prompts to paste: `docs/prompts/NEXT_AGENT_PROMPTS.md`.

## A. Release blockers (legal and store)

| # | Problem | Best solution | Minimum to ship | Owner |
|---|---|---|---|---|
| A1 | 16 Chacha/police lines are ElevenLabs **free plan = non-commercial**. Arham (Piper) and Urdu (Edge TTS) rights unclear. | Re-voice ALL 44 lines (`docs/VOICE_LINES_FINAL.csv`) in English and Urdu with one commercially licensed source. **Recommended:** ElevenLabs paid plan (Starter/Creator; paid plans grant commercial use), one month is enough; or real Pakistani voice actors (Fiverr/Voices.com) for best Urdu. | Every shipped voice file has a written commercial licence (plan invoice or actor contract) recorded in `docs/ASSET_LICENSES.md`. | User buys / hires. Gemini writes the casting + direction sheet. Claude drops files in and re-times subtitles. |
| A2 | Most supplied packs (house, characters, arms, props, cars...) say "licence not included — confirm". | Find each pack's original page, save the licence text, record commercial use + attribution rules. Replace any pack that forbids commercial use with a CC0 one. | Every folder used by the build has a confirmed licence that allows a paid game. | Gemini (audit), Claude (any replacement). |
| A3 | Never tested on a phone. | Installable APK, test on one low and one mid phone with `docs/PLAYTEST_CHECKLIST.md`. | One full play-through on a real phone, 30+ fps in the house, no crash. | Claude builds APK; user tests. |
| A4 | Release signing key. | `keytool` command (Claude gives it), key stored outside the repo, password only in an env var. | Signed release AAB. | User makes the key; Claude wires the export. |
| A5 | Store page, screenshots, trailer, privacy policy, Data Safety form. | Analytics is local only (nothing leaves the phone), so the Data Safety answer is "no data collected". Privacy policy = one short page. | Listing text EN+UR, 4–8 screenshots, feature graphic 1024x500, icon 512, privacy-policy URL, content rating questionnaire. | Qoder (texts), Gemini (graphics), Claude (in-game screenshots), user (Play Console). |

## B. Quality (not good enough yet)

| # | Problem | Best solution | Owner |
|---|---|---|---|
| B1 | Shoes and bangle are named in the cellar box but not shown. | CC0 low-poly school shoes + glass bangles placed in the carton. | Gemini finds/downloads; Claude places. |
| B2 | D1 wall pictures / D2 Pakistani props not delivered. | Already prompted. Placement code for D1 is ready. | Gemini / Qoder; Claude places D2. |
| B3 | Characters basic (stiff, few gestures). | Acting polish: idle variation, head turns toward the player, blinks, softer start/stop on walks. Keep PSX models. | Claude |
| B4 | Captive house / patio pickups too dark to read. | Review every captive shot; give pickups a readable light pool and a short torch glint, never a glow outline. | Claude |
| B5 | Frame spikes 60–140 ms on desktop. | Find the cause (shader compile, loading on demand, GC) with the profiler; preload / warm shaders behind the intro fade. | Claude |
| B6 | Large v2 legacy code (Guest AI, tapes, easter eggs, old endings). | Remove what the v3 story never reaches, after a full-route check; keep git history. | Claude |
| B7 | Urdu never reviewed by a native speaker. | Qoder first pass (consistency, register, typos) → user / native speaker final read. | Qoder, then user |
| B8 | UI warning "non-equal opposite anchors". | Find the Control and fix its layout. | Claude |

## Order
1. Claude: A3 APK → user can start phone testing early.
2. In parallel: Gemini A2 licence audit + B1 models; Qoder A5 texts + B7 Urdu pass; user decides A1 (buy plan or hire).
3. Claude: B4, B5, B3, B6, B8, then B1/B2 placement as files arrive.
4. A1 voices arrive → Claude integrates → full route → A4 signed release build → A5 upload.

## Definition of done
- Full route (`c1_harness -- full`) 0 failures; `continues` all stages pass; no ERROR in export log.
- Every asset row in `docs/ASSET_LICENSES.md` = VERIFIED with commercial use allowed.
- Phone: 30+ fps average in the house, no stutter over 100 ms in normal play, no crash in a full play-through.
- English and Urdu: every line voiced, subtitled, reviewed.
