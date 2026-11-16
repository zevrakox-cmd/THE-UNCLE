# THE UNCLE - Horror pacing and audio research

Scope: how acclaimed horror games pace fear and use sound, and what that means for THE UNCLE's ~30-40 minute shape (drive, station, dinner, the night, cellar, captivity, ending).

**Source quality warning.** Most GDC talks and developer postmortems were not reachable from here (several pages returned 403, and search mostly surfaced reviews). Claims below are marked by where they came from. Numbers are not from sources unless stated; anything with a number and no source is "(inferred)" and needs a tuning pass in the engine, not a citation.

## What the sources support

- **Build, then release.** A Game Developer piece argues horror "must always" alternate build-up and release. Constant action (Dead Space) and constant dread without release (A Machine for Pigs) both fail. Shocks lose force on repetition; fewer, more dangerous threats beat waves of weak ones. It gives no timings. (Read: gamedeveloper.com "the balancing act of tension in horror game design")
- **Director-style pacing.** Alien: Isolation's menace gauge rises with proximity, line of sight and tracker proximity, and an alien in a neighbouring room adds less. At peak, the director pulls the alien back to passive "backstage" roaming so the player gets a break. The alien does not know where the player is; it has to search. Designers mark areas it never checks. The campaign is 12-18 hours, so this is a pacing system, not a timer. (Read: gamedeveloper.com "the perfect organism, the AI of Alien: Isolation")
- **Hospitality horror.** The Baker dinner in Resident Evil 7 was built from acted-out recordings with paper props. Director Koshi Nakanishi says the team needed real scary experiences first; what frightened them on location was small and unexpected (a shadow at a corner, a branch cracking). (Read: gamedeveloper.com RE7 Nakanishi article, partial - the article is mostly about location research.) Reviewers praise the house's escalation and its audio. (Snippets: pcgamer.com "How a dirty house turns Resident Evil 7's Jack Baker into a true monster")
- **Radio static as an enemy warning.** Akira Yamaoka's GDC lecture (as reported by GameSpot, "GDC session: the dark spirit of Silent Hill") argues music tends to explain, so Silent Hill uses radio static to signal nearby enemies. Coverage of the remake says the static gets too loud on PS5 and wrecks the mix. (Snippets: gamespot.com; automaton-media and gosugamers pieces)
- **Hearing the unseen.** Amnesia's threat is an audio cue that stays ambiguous: footsteps and breathing could be ambient or the monster next door. Frictional's Thomas Grip says unseen things are scarier than seen ones. (Snippets: gameinformer.com Amnesia review; techradar.com; frictional commentary via search)
- **Chase audio over music.** Outlast 2's audio lead boosted pursuer screams, footsteps and breathing so pursuers still read over the chase music, even when the player is far ahead. Breathing overused becomes a disconnect for some players. (Snippets: gamedeveloper.com Outlast 2 chase article, not fully read; Game Informer Outlast interview)
- **Silence and ambience.** Iron Lung and Signalis are praised for silence that makes sudden sounds hit harder, and for layered industrial drone rather than melody. Signalis's ambient sound was credited to layered industrial drone. (Snippets: bloody-disgusting.com and destructoid.com Iron Lung reviews; bloody-disgusting Signalis preview)
- **P.T.** The looping hallway uses repetition, not a single stinger, to escalate; the audio carries the story across passes. (Snippets: Press Start academic paper on P.T.)
- **Accessibility.** The Last of Us Part II offers audio-cue toggles with a visual counterpart for each cue. Alan Wake 2 added an anti-jump-scare toggle. Xbox accessibility guidance covers photosensitivity; one source notes roughly 1 in 4,000 people can have a seizure from certain flashing patterns. (Snippets: secondary articles; check gameaccessibilityguidelines.com directly before quoting.)

**Not found:** a primary source with a jump-scare-to-tension ratio, a sawtooth timing number, or Chilla's Art / Fears to Fathom / Puppet Combo audio analysis. Any ratio below is inferred from the reading above.

## Working rules (inferred, from the sources above)

1. Alternate: at least one rest (20-40 s of low, non-threatening sound) after each real scare.
2. Keep the scare budget from data/story.md: one real startle per act at most, and a false alarm or two for each real one.
3. Don't use stingers as the main cue. Use diegetic sound (fridge, rain, pipe, door) to carry the threat.
4. No dead air longer than ~45 s without some sound change, or the room reads as a loading screen.
5. Every audio cue that warns of danger also gets a subtitle or on-screen indicator (accessibility option).

## Recommendations for THE UNCLE

Each item: moment, change, numbers, source.

1. **Drive (storm).** Radio bulletin plays over rain; cut rain to 60% during the bulletin, then bring it back up. Keeps the bulletin readable. (inferred; layering idea from Signalis/Silent Hill)
2. **Petrol station.** No music. Ambient bed only (rain + fridge hum + buzzing light) at about -18 dB below dialogue. Silence of 3 s before the attendant speaks. (inferred; Iron Lung silence)
3. **Dinner, opening.** No stingers, no scare budget (matches story table). Hold dread with diegetic house sound: clock tick, cutlery, a muffled radio, all low. Radio/TV bulletin sits under dinner at -20 dB. (inferred; RE7 hospitality horror)
4. **Dinner, end.** One small wrong detail only (a chair moved, a plate already set). No sting; just a 2 s silence after the line. (inferred; Nakanishi small-detail point)
5. **Sofa / TV news cut.** Rest beat: 25-30 s of TV hiss and the house. Then the cut to "he has gone up to bed." Release before the knock. (inferred; build-release, Game Developer)
6. **Police knock.** The knock is the scare-budget spend for Act 2. Use a single knock, then 4 s of silence before the officer's voice. Lowest-volume ambience drops out during the knock. (inferred; Silent Hill 2 silence)
7. **Upstairs hall (startle).** Creak sample plus a door that does not move. The creak is the false alarm; the hall is the real startle later. Keep the Act 2 startle under +6 dB above the ambient floor so it doesn't break the mix. (inferred; PS5 Silent Hill static complaint)
8. **Blackout / window figure.** Replace any music cue with a static hiss that rises 1.0-1.5 s before the figure appears, then drops to silence when the camera turns. This is the Silent Hill warning idea applied to a figure. (inferred; Yamaoka GDC via GameSpot)
9. **Cellar stairs.** Add two false footstep loops from the cellar stairwell that are not Chacha, then the real stick-tap. Randomize pitch +/-5% and playback offset so they don't repeat exactly. (inferred; Amnesia ambiguity)
10. **Cellar blow.** Hard cut to black, one 0.4 s low hit, no music, then 2 s of silence before the next scene. One stinger per cellar visit, no more. (inferred)
11. **Captivity (the other house) - menace gauge.** Track Chacha's proximity, line of sight to Arham, and noise from Arham's footsteps. When the gauge stays at peak for ~20 s, switch Chacha to a search state for ~30 s, with his footsteps going quiet in the next room. (inferred; Alien: Isolation menace gauge, adapted to the one-chase design)
12. **Captivity - chase audio.** Chacha's footsteps and breath get priority over music. When he is within ~15 m, duck any music bed by -6 dB. (inferred; Outlast 2 chase audio)
13. **Captivity - breathing rule.** Only Chacha breathes, only within ~8 m, and never on Arham's own breath. Overused breathing numbs players. (inferred; Outlast interview)
14. **Captivity - silence as threat.** When Chacha is within the search state, cut the ambient bed to near-silence. Silence is the cue, so the player listens for footsteps. (inferred; Iron Lung / Silent Hill silence)
15. **Escape through the gate.** Music starts only after the gate clangs open behind Arham. The gate clang is the release; the chase bed comes in afterward. (inferred; build-release)
16. **Ending (police report).** After the last report line, 4 s of silence before any credits music. The doppelganger reveal should use an audio mismatch (the voice in the report slightly out of sync with the room tone), not a stinger. (inferred; Silent Hill 2 ending silence)
17. **Accessibility toggles.** Add a "no sudden loud sounds" option that caps stingers at -6 dB and removes the cellar blow hit. Every danger cue (radio static, footsteps, breathing) gets an on-screen icon or subtitle "[footsteps behind you]". Keep blackout flicker under 3 Hz. (inferred; TLOU2 cue toggles, Alan Wake 2 toggle, photosensitivity guidance)
18. **Global loudness.** Keep the loudest scare no more than +6 dB above the ambient floor, and keep the radio/static layer under -12 dB relative to dialogue, so it never masks the voices. (inferred; Silent Hill remake PS5 complaint)

## URLs read

Read in full or in part (WebFetch):
- https://www.gamedeveloper.com/design/the-balancing-act-of-tension-in-horror-game-design
- https://gamedeveloper.com/design/how-i-resident-evil-7-i-s-devs-cultivated-horror-from-reality (partial; Nakanishi details only)
- https://www.gamedeveloper.com/design/the-perfect-organism-the-ai-of-alien-isolation

Attempted but not read (403 or wrong page):
- https://www.gamespot.com/articles/gdc-session-the-dark-spirit-of-silent-hill/1100-6120347/ (403)
- https://gamedeveloper.com/art/amnesia-the-dark-descent-birth-of-a-monster-part-1- (read, no audio content)
- https://www.cgmagonline.com/articles/how-resident-evil-requiem-tension/ (403)
- https://www.gamedeveloper.com/design/the-art-of-the-chase-level-design-and-player-orientation-in-outlast-2- (returned an index page)

Seen only as search snippets (not opened):
- https://www.pcgamer.com/uk/how-a-dirty-house-turns-resident-evil-7s-jack-baker-in-a-true-monster
- https://automaton-media.com/en/tips/the-importance-of-silent-hill-2-remake-radio-and-how-to-get-the-radio-silence-achievement/
- https://www.gameinformer.com/games/amnesia_the_dark_descent/b/pc/archive/2010/09/08/horror-done-right
- https://www.techradar.com/features/ive-been-too-scared-to-leave-the-storage-room-in-this-horror-game-for-ten-years
- https://game-wisdom.com/?p=9615
- https://bloody-disgusting.com/video-games/3707036/iron-lung-review/
- https://bloody-disgusting.com/interviews/3736935/signalis-and-the-oppressive-mechanics-of-survival-horror-hands-on-preview-interview/
- https://press-start.gla.ac.uk/press-start/article/download/121/78/700
- https://www.gamedeveloper.com/audio/the-art-of-the-chase-level-design-and-player-orientation-in-i-outlast-2-
- https://gameinformer.com (Outlast interview with Morin, via search)
- https://www.gamedeveloper.com/design/creating-horror-through-level-design-tension-jump-scares-and-chase-sequences
- https://www.cgmagonline.com/articles/how-resident-evil-requiem-tension/ (snippet)
