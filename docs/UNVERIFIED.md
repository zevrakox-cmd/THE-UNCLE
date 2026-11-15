# What is built but NOT yet verified (updated 2026-11-16)

"Verified" = seen working in a screenshot / harness run, or played. Everything below compiles; the full automated
play-through (gate ending) passes.

## Needs YOUR manual play (cannot be automated well)
- The car, side-door and police endings (only the gate ending is auto-played).
- Continue after quitting mid-captive-house (doors, items, police state, secret room, traps restored).
- Dadi's room keeps Chachu out in a real chase; Chachu opening closed doors; the HunterDirector press / retreat feel.
- Eat-or-refuse consequence, the new distinct endings, story pay-offs (Sana's phone, freezer, Imran's bag, taunts).
- Android Back on phone / bag / number lock; autosave in the captive house; the new settings (toggles, sensitivity,
  subtitle size, hold breath, quick turn, lean).
- Feel: pacing, scares, the voices (v1 rejected - v2 in progress), the new UI sounds.

## Needs a REAL PHONE (POCO C75)
- Frame rate, heat, touch controls, Urdu text size, the phone renderer (only tested on PC with the phone renderer).

## Built today, check screenshots of the running full play-through
Police car arrival + Farhan walking from it; dinner bites; Chachu's face-zoom hallway scare; the new sleep sequence;
fridge open + examine; neighbour windows opaque/reflective; Briar Lane street lamps lit + one flickering; the torch
held lens-forward; Chachu in the cellar doorway at the attack; the dash clock glance and the car exit; the new
interaction prompt; Bilal's phone beat during the real drive (seen only by a direct placement shot).

## Known issue
- Forward+ (PC) prints an internal engine warning "indexing did not unpair geometries from light" (~68 per run). Harmless
  so far; source investigation is in `docs/prompts/ANTIGRAVITY_GRAPHICS_PERF.md`.


## Added 16 Nov 2026 (Claude): seen in screenshots, but needs your play / ears

Seen in harness screenshots (PC High; phone renderer Medium for the rain/house): rain dry inside the house and car,
realistic rain streaks + far curtain, refracting drops on the windscreen + wipers, lightning bolt, storm sky, smooth
textures above Low, roadside poles / lines / undergrowth / litter, colony edges, captive pool water, Chachu and the
attendant at idle (front + side).

Not yet seen or heard in real play:
- **Station scare:** Chachu in the tree line for one lightning flash, while you fill the tank or walk to the shop
  (needs you to look at the tree line; the harness camera stays on the pump).
- **Sounds (not listened to):** the 45 CC0 recordings: flashlight / wall switch / radio knob / microwave / TV remote /
  stuck drawer / searching / keys / tools / paper pickups, tile + wet-storm footsteps, phone low-battery chirp. Some
  Freesound picks may be multi-hit or long (tube starter, one tool pickup, the landline bell) - swap any that feel wrong
  (list: docs/SFX_CC0_CREDITS.csv).
- **Re-voiced lines:** radio flood warning, Noor "roads into rivers", Farhan "drip on your doorstep" (EN + Hindi slot).
- **Gutter water** along the colony kerbs (placed by a kerb scan; subtle at night).
- **Phone drive:** still a dark night road on the phone renderer; check it reads on a real phone screen.
- **Wipers** stop when the car stops (escape car: they run only while it drives off).
- **Performance on the phone:** rain roof shells (up to 140k triangles of collision), road mist cards, the rain curtain.
- **Collision:** porch lip at a run and the captive cellar stairwell (docs/COLLISION_AUDIT.md).
