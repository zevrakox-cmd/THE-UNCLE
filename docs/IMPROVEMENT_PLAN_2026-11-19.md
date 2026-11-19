# THE UNCLE - improvement plan after the friends' review build (19 Nov 2026)

Based on the comparison with Chilla's Art, *Fears to Fathom*, *Granny* and *Mr. Meat*. Target: Play Store around
mid-January 2027. Owners: **C** Claude (engine, AI, animation, scares), **L** a free model (ChatGPT 6 Luna,
DeepSeek, GLM) for well-defined fixes, **D** the developer.

## Phase 1 - while friends play (now to ~1 Dec)
| # | Task | Owner | Done when |
|---|---|---|---|
| 1.1 | Test the APK on a real phone: frame rate, touch controls, start-up black screen, crash on Start | D | Notes sent to Claude |
| 1.2 | Collect friends' feedback in one list (what scared them, where they got stuck or bored, bugs) | D | List pasted into a new chat |
| 1.3 | Listen to `evidence/video/full_playthrough_textmode.mp4` at the timestamps in `docs/HYDROGEN_TEXTMODE_MIX_REVIEW.md` | D | Problems noted with time stamps |
| 1.4 | Read the Urdu lines in `docs/DIALOGUE_REVIEW_SHEET.md` | D | Corrections sent |

## Phase 2 - the two biggest fear upgrades (~1-10 Dec)
| # | Task | Owner | Done when |
|---|---|---|---|
| 2.1 | **An early hook in the first 2 minutes**: one wrong detail at the station / on the drive (a figure in the trees, the radio cutting to static on Chachu's name, a message from "Chachu" while he is on the road beside you) | C | Unease within 2 min of New Game; capture of the moment |
| 2.2 | **Chachu's signature movement**: one thing only he does - a limp, a slow head tilt when he sees you, a too-fast crawl on the stairs - layered on his stock clips (procedural, like the head tracking) | C | Visible in the startle, the chase and the catch; capture |

## Phase 3 - fixes from the review (~10-20 Dec)
| # | Task | Owner | Done when |
|---|---|---|---|
| 3.1 | Fix every bug from 1.1-1.3 (small ones to L with a prompt, engine / AI ones to C) | C + L | Bug list in `docs/POLISH_WORK_PLAN.md` all fixed |
| 3.2 | Phone performance: 30 fps or better on a mid-range phone in the house and the captive house (light / draw budget, Low tier) | C | Measured on the developer's phone |

## Phase 4 - more game (~20 Dec - 5 Jan)
| # | Task | Owner | Done when |
|---|---|---|---|
| 4.1 | **Ending gallery** in the main menu: the five endings as locked silhouettes until found (saved in the settings file) | L | Shows the endings reached |
| 4.2 | **Length to ~60 min**: a second night in the captive house with one new rule (he checks hiding spots he saw you use; a locked room opens) or a short epilogue | C | A full run takes 50-70 min and passes the full check |

## Phase 5 - release (~5-15 Jan)
| # | Task | Owner | Done when |
|---|---|---|---|
| 5.1 | ElevenLabs commercial rights confirmed (or those 5 lines re-voiced) | D | `docs/ASSET_LICENSES.md` has no open items |
| 5.2 | 30-second trailer: Chachu in the doorway, one Urdu line, the flag at the end; store screenshots; Urdu + English store text | D + L | Store page ready |
| 5.3 | Final full check, signed release AAB, internal test track on Play Console | C + D | Uploaded |

## How to work (usage)
- One new chat per phase task: a fresh chat costs far less per message.
- Claude writes the prompt for anything a free model can do; Claude does the engine / AI / scare work itself.
- No full playthrough check except before a commit of a big change and before each build.
