# Stalker AI research for Chachu

Scope: how well-known horror stalkers patrol, hear, see, search hiding spots, and keep the player scared without being unfair. Sources are listed at the end. Most primary developer material was paywalled, truncated, or not found, so several entries rest on secondary coverage and are flagged.

## What the sources support

**Alien: Isolation (Creative Assembly).** The best-documented case.
- Two layers. A Director knows the player's position but not the alien's, and it sends the alien toward the general area. The creature's own senses and a behaviour tree handle the actual hunt. The creature "has to earn its kill."
- Menace gauge. Menace rises from proximity, from the player seeing the alien, and from the alien being close on the motion tracker. Menace is slower if the alien is near but in another room. At peak, the Director pulls the alien away to vents or neighbouring areas. If menace stays peaked too long, the alien goes passive ("backstage").
- Senses. Footsteps by movement state (crouch, walk, run), gunshots far louder, short ray traces behind it for "eyes in the back of its head." Sight uses view cones (normal, focused, peripheral, close); the visual signal builds the longer the player stays in a cone. Every sensor reading decays, so the alien forgets.
- Searching. Sound pinpoints a location. Far sounds make it run. It then "stalks" a shrinking radius, sometimes a donut so it does not stand on the object the player is working on. Searches visit points in a deliberately sub-optimal order, which causes backtracking that reads as doubt.
- Difficulty. On Novice, vision and movement-sound responsiveness drop by more than a third and weapon-sound response is drastically reduced. Higher difficulty means less vent time and longer menace durations.
- Fairness. Designers can mark areas the alien never looks at. Locker and vent-escape counters only unlock after the player has repeatedly escaped by those methods, so the AI appears to learn.

**Hello Neighbor (Dynamic Pixels, lead designer Nikita Kolesnikov).**
- Estimates player location from sounds and from world changes: opened doors, broken windows, moved objects.
- Learns across attempts. Early it guesses and sets traps; later it analyses escape routes and sets better traps. After a failed chase it adjusts.
- Restores moved objects to their place, which is a readable "it is watching you" signal.
- Scaled back for fairness: the first AI was "too smart" and made early progress nearly impossible, so the early game uses a simpler AI.

**Outlast 2 (Red Barrels, Philippe Morin).**
- No fixed chase formula. Chases start from sudden attacks, silence, or player actions, and some areas have no chase at all. Varied triggers keep the shock alive.
- Chase beats alternate: let the player feel safe, then slow them so pursuers catch up. Chases should not run long, to avoid desensitisation.
- "Monkey wrench" events (remove chase music, trip the player, add a foe, collapse the route) stop chases going stale.
- Telegraphing: pursuer screams, footsteps and breathing are exaggerated and audio tracks speed, proximity and AI state, so the player can judge distance without looking back.

**Resident Evil 2 remake, Mr. X (Capcom, director Kazunori Kadoi, via PC Gamer; secondary coverage only).**
- Tyrant tracks by sound and will hunt you through rooms, unlike the 1998 original where he only broke through on scripted events (secondary).
- Footsteps are a deliberate telegraph. Reported as the basis for Resident Evil 3's Nemesis AI (secondary).
- Full technical detail was not accessible. No numbers found.

**Resident Evil 7, Jack Baker (Capcom; secondary coverage only).**
- Jack searches the house in long hunts, and hiding spots are reported as useless once he is pursuing, so the AI reads as intelligent rather than scripted (PC Gamer commentary, not developer data).
- No developer documentation on search radius or hiding-spot evaluation was found.

**Amnesia: The Bunker (Frictional; secondary coverage only).**
- Hunter-style hearing, reportedly carried over from Alien: Isolation. It reacts to knocked-over objects, running, and flashlight winding (the flashlight is the loudest source).
- Reviewers report it hears at surprising range on hard, and dislikes light. Its only reliable escape was to wait until it "gets tired and goes back into the vents." Fixed scripted spawn areas were criticised.
- Ran a hybrid of dynamic AI plus scripted events. Reviewers found repeated exposure drains its impact.

**Granny (DVloper, Dennis Vukanovic; fan wikis only, no developer source found).**
- Reported to go toward any noise, including dropped objects and creaky floors, and to chase on sight. Reports also describe her seeing through walls, so her sensing may be inconsistent. Treat as unverified.

**Not researched.** Fears to Fathom / Chilla's Art (no source found), Outlast Mars/Waldo (no GDC or postmortem found).

## Recommendations for Chachu

Each is tagged with its source. "(inferred)" marks numbers I chose, not sourced.

1. **Two-brain split: Director + senses.** Keep a Director that knows the player's room and sends Chachu to a region, never an exact position. Source: Alien: Isolation. Maps to: `guest_ai.gd` `State` plus `guest_behavior.gd`. The Director sets a target region and `guest_navigation.gd` picks the path. Chachu's own hearing and sight decide when he actually commits to a chase.

2. **Menace gauge (0-100).** Add a `menace` float. Gain while Chachu is within about 6 m walking distance and the player has line of sight to him (+12/s), half that if he is in another room but within hearing (+4/s). Decay 6/s when neither holds (inferred). Source: Alien: Isolation. Where it maps: `ENCOUNTER` state and `HuntMode` already exist, so gauge state could drive `ENCOUNTER` entry.

3. **Peak-and-retreat cycle.** At menace 80, Chachu retreats to a "backstage" hiding area (the nearest off-screen room or closet-side hallway) for 25-40 s (inferred). If menace sits at peak for more than 20 s, he goes passive and waits. Source: Alien: Isolation. This replaces the current single timed `CHASE` ending with a gauge-driven cycle.

4. **Sight: cone with a build-up timer.** Forward cone 60 degrees half-angle, range 12 m with torch on, 5 m with torch off (inferred). Detection progresses 0 to 1 over 0.8 s in cone and decays at 0.5/s out of cone, which matches Alien's "signal grows the longer you stay in the cone." Source: Alien: Isolation; numbers inferred. Maps to: existing `VIEW_DISTANCE` mults (`SOLDIER_VIEW_DISTANCE_MULT`, `CHILD_VIEW_DISTANCE_MULT`) should multiply this base, not replace it.

5. **Hearing by action (radii).** Crouch-walk 6 m (current `crouch_hearing_radius`, keep). Walk 12 m, run 18 m (current `hearing_radius`, keep for run). Searching or prying boards 22 m, matching `distraction_hearing_radius` and the 0.85 prying noise already in the escape system. Flashlight click 14 m (current value, keep). Source: sound tiers from Alien: Isolation; numbers mostly inferred. Maps to: existing constants in `guest_ai.gd`.

6. **Sensor decay.** Each noise or sight reading decays over 8-10 s (inferred) so Chachu forgets quickly unless reinforced, matching Alien's sensor decay. Maps to: `FATIGUE_THRESHOLD_SEC` (600 s) is a separate long-term system and can stay.

7. **Search as a shrinking donut.** After a noise, search a radius of 8 m around the source, shrinking by 1.5 m per pass to a minimum of 2 m, and keep a 2-m clearance from the object the player is working on (donut). Source: Alien: Isolation stalking. Maps to: `SEARCH` state; `guest_behavior.gd` spiral search should use the shrinking radius and a minimum-distance ring.

8. **Search order is deliberately imperfect.** Visit search points by visibility, but every third point is out of order so he backtracks. Source: Alien: Isolation. Maps to: the ordering in `guest_behavior.gd`.

9. **Hiding-spot checks: frequency and trigger.** When the player hides, Chachu does not search every closet. He checks a spot when (a) the player was last seen within 15 s, (b) a noise came from within 6 m of it, or (c) the Director schedules a sweep. A sweep checks each spot once, at most every 30 s (inferred). Sources: Alien: Isolation (learned counters) and RE7 commentary. Maps to: a new `_check_hiding_spot()` in `guest_behavior.gd`.

10. **Hiding is valid after a counter-check.** A closet the player has used twice in one night (count tracked per spot) is checked first on the third search, and is then ignored for the next 120 s (inferred). This matches Alien's locker and vent counters that appear only after repeated escapes. Maps to: the existing "learning" logic in `guest_behavior.gd` (prefers last-used hide spot after 3+ catches); apply the counter to spots, not whole runs.

11. **Telegraphing with sound.** Footsteps get louder and faster as the gauge rises: at menace 40+ play a close footstep every 1.2 s, at 80+ every 0.6 s, with a breath cue at 2 m. Sources: Outlast 2 (exaggerated audio tracks distance), Mr. X (footsteps as telegraph). Maps to: `guest_vocalizer.gd` and footstep timing in `guest_ai.gd`.

12. **Door behaviour.** A closed door blocks sight but not hearing. Chachu opens doors only when the Director sends him into that room, or when he is in CHASE. He never opens a door silently during SEARCH. Sources: Alien: Isolation (sight and sound are separate); Hello Neighbor (door changes are readable clues). Maps to: door handling in `guest_navigation.gd`.

13. **Difficulty.** Easy: menace gain times 0.7, sight range times 0.8, hearing radii times 0.85, backstage time times 1.5. Hard: the reverse, and the search ring shrinks faster. Source: Alien: Isolation difficulty scaling (direction only); the multipliers are inferred. Maps to: a difficulty multiplier applied in `guest_ai.gd`.

14. **Chase rhythm and cap.** Cap a single chase at 35 s (inferred). After it ends, guarantee 40 s of quiet (no hunt) before a new menace rise. Source: Outlast 2 (alternate safe and pressure beats; avoid overlong chases). Maps to: `CHASE` exit condition and the `ENCOUNTER` cooldown (`ENCOUNTER_COOLDOWN` 45 s already exists).

15. **Monkey-wrench events.** During chases, roughly one event per 60 s, chosen from: kill the lights in the next room, close a route door, trip the player (short stun), or play a distant sound to split his attention. Source: Outlast 2. Maps to: existing `DISTRACT_*` and `FREEZE_DURATION` hooks; add a small event table (inferred numbers).

## Source list

Read directly (WebFetch):
- https://www.gamedeveloper.com/design/the-perfect-organism-the-ai-of-alien-isolation
- https://www.gamedeveloper.com/design/revisiting-the-ai-of-alien-isolation
- https://www.superjumpmagazine.com/amnesia-the-bunker-takes-two-scary-steps-forward
- https://gamedeveloper.com/design/designing-a-domestic-hunter-killer-thriller-the-i-hello-neighbor-i-way
- https://www.gamedeveloper.com/audio/the-art-of-the-chase-level-design-and-player-orientation-in-i-outlast-2-i-

Found by search only, not read in full (fetch was truncated or unavailable):
- https://www.pcgamer.com/resident-evil-2s-director-talks-mr-xs-ai-scary-footsteps-and-the-dmx-mod (headline only)
- https://www.pcgamer.com/meeting-the-horrifying-baker-family-in-resident-evil-7 (search snippet)
- GDC Vault, "Building Fear in Alien: Isolation" (Alistair Hope, GDC 2015): listed in search results at gdcvault.com, but not read; no URL was confirmed.
- Granny fan wiki (slendrinahorrorgame.fandom.com, Granny character page): search snippet only; unverified.
