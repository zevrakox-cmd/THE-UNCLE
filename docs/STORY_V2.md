# THE UNCLE — Story V2 (Chilla's-Art-style rework)

Tone: quiet Japanese-style dread transplanted to a colony house. Long silences, mundane domestic scenes that curdle, a
monster that is *wrong in small ways* before it is dangerous. Low-res PSX presentation, harsh fog, dithered night.
Gore is rare and meaningful: the house shows the player what happened; the Uncle is never a splatter-fest.

## Beats (what exists today → what changes)
1. **Arrival** (intro car, smoothed road). Unchanged: radio bulletin about two missing residents.
2. **Dinner / TV / police knock / bedtime**. Unchanged structure. New: tiny wrongness — the Uncle never eats; the officer
   asks Aarav "is he alone in the house?" (no new mechanics, text/voice only, planned).
3. **Blackout** (flashlight, window silhouette, Uncle's empty room, the crash). Unchanged.
4. **Stealth chapter** — NEW: when it starts, the house shows its history: drag trails from Uncle's room to the stairs,
   from the kitchen to the back door, across the yard to the cellar hatch (`GoreFX.drag_trail`, `StoryQuestDirector._place_story_gore`).
5. **Cellar** — NEW dressing: pools of blood, smeared walls, handprints (cellar interior is real geometry now).
   **NEW pickup: the Uncle's sawed-off double-barrel (2 shells)** on a crate beside the bench with the bolt cutters.
6. **Shotgun rules** (`scripts/player/gun_system.gd`): `2` raises/lowers, left click fires; two shells, no reload, no pickups.
   A hit does NOT kill: the Uncle is staggered ~7.5 s (blood burst + floor splat), then gets up and hunts the shooter.
   A shot is a loud noise event, so it also draws him if he missed. Design intent: one decisive "buy an escape" moment,
   never a combat system — the game stays stealth/escape.
7. **Gate** — unchanged: cut the chain, walk out through the physical gate, ending screen.
8. **Catch** — NEW: blood splatter overlay on the screen when the Uncle grabs the player.

## Story V2 as implemented
**Premise.** The Uncle "cooks for two, always". Two residents are missing; the police log names number twelve, his house.
Aarav was invited, not visiting: the Uncle lures family and neighbours home and keeps them in the cellar.

- **Dialogue rewritten** (tools/apply_story_v2.py): sparse, domestic, slightly wrong ("Nothing is wasted in this house",
  "Everyone sleeps well here", "The house makes sounds when it is hungry"). The officer now asks whether Nadeem is
  with Aarav and tells him to call the precinct, "not your uncle".
- **Evidence**: tape 1 warns "whatever he offers you, do not eat it"; tape 2 is the police log naming number twelve.
- **New voiced beats**: blood trail discovery (aarav_blood_trail) and the shotgun pickup (aarav_shotgun_found).
- **Catch line**: "There you are, beta. Where would you go? This is your family's house. Stay."
- **Ending card**: dawn raid, open cellar, empty rooms, "the plates were still set for two".
- Voices: 38 lines generated offline with Piper (tools/piper_tts.py) into assets/audio/voice_or/ (not auditioned).

## Planned (not built yet)
- A second ending branch if the player stays hidden through a full patrol.
- A "reduced gore" accessibility toggle that disables GoreFX calls.

---

# Story V3 — "The Other House" (Granny-style captive chapter + jump scares)

Direction from the project owner: more horror, instant jump scares (Granny style), a better chase environment, and a
structure like Granny: a new door appears, the Uncle grabs the player from behind and knocks them out with a crowbar, and the
player wakes up locked in another house they must escape.

## New flow (replaces the colony-gate ending)
1. Cellar: the player takes the shotgun (optional) and the **bolt cutters**.
2. Taking the cutters makes **a door appear in the cellar wall** (stinger + red flash, "That door... was not there before").
3. Opening it: the player freezes, the Uncle steps in right behind them (**jump scare**), the **crowbar** hits (screen splatter,
   shake, red flash), black. The Uncle takes the cutters and the shotgun ("Shh. Sleep now, beta. Family stays.").
4. The player **wakes on the floor of the abandoned house** (asset pack "Abandoned House": three storeys, basement, pool,
   patio), far from the colony. The Uncle patrols a route of 9 reachable points; he has 8 s of grace.
5. **Escape rules (three things the patio gate needs):** bolt cutters (chain), padlock key, winch lever. Placed inside the house
   on floor cells proven reachable by a flood-fill. Each pickup makes noise (a soft sting + a noise event the Uncle hears).
   Using the gate with an item applies it; with all three the gate swings open and the Uncle is forced into a chase.
6. Walk through the open gate -> the existing ending screen. Closets in the house are hiding spots (same hide/search system as
   upstairs); a catch returns the player to the wake-up spot.

## Jump scares
- `JumpScareFX` (procedural stinger, flash, shake, "Uncle appears behind you", honours Reduce jump scares / flashing / shake).
- Scripted: 5.5 s after taking the cellar key; the door appearing; the abduction; the gate opening.
- Random in the other house every 50-95 s when the Uncle is not chasing and the player is not hiding: he appears right behind
  the player, and the scare counts as a noise event, so he hunts from there.

## Implementation map
- `scripts/systems/abandoned_house.gd`: loads the pack GLB, keeps only the detailed plot, trimesh collision, lamps, patio walls,
  flood-fill, spread sampling.
- `scripts/systems/captive_chapter.gd`: door, abduction cutscene, wake-up, items, gate, hiding spots, Guest route, jump scares.
- `scripts/fx/jumpscare_fx.gd`; `guest_ai.gd` gained `patrol_override`; the director gained `CAPTIVE_ESCAPE`, `respawn_point`,
  `toggle_hide_spot`.
- Verified so far: the model builds in ~0.7 s (706 meshes), the flood-fill finds ~4500 walkable cells, items/gate/Guest/hiding
  spots are placed, and screenshots show the interior and exterior. NOT yet verified: the abduction cutscene in play, the Guest
  patrolling the new house, the gate sequence end to end, and the jump-scare feel.
