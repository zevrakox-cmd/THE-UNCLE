# THE UNCLE — everything still required to finish (2026-11-15)

Owner key: **C** = Claude (engine / 3D / gameplay code in this repo), **X** = Codex / GPT-6.1 (isolated code, data,
sound, research - prompts in `docs/prompts/`), **IMG** = GPT image generation (specs in
`docs/prompts/IMAGE_TASKS.md`), **U** = the developer (needs your eyes, ears, phone, accounts or money).
Status: [ ] to do, [~] in progress, [x] done.

## A. Must be right before anyone outside plays it
1. [x] C - Android crash after Start (occlusion culling) - fixed, verified on MuMu.
2. [ ] U - Real-phone performance on the POCO C75 (Mali-G52): play 15 min, note FPS feel, heat, any stutter. Settings
   start on Medium for that phone.
3. [x] X - Urdu completeness: every English string the game shows has an Urdu entry (audit + fill `data/i18n_ur.json`).
   Prompt: `docs/prompts/CODEX_URDU_AUDIT.md`.
4. [x] X - Hard-coded English that never goes through `I18N.t()` (radio newsreader line, a few cinematic captions,
   result cards): list + fix in the files named in the prompt. Prompt: `docs/prompts/CODEX_URDU_AUDIT.md` (part 2).
5. [ ] U - Choose the English voice set (Original / Deepgram / local TTS when `CODEX_LOCAL_TTS.md` is done).
6. [ ] C - One full automated play-through after every batch of changes (the harness; ~20 min, background).
7. [ ] U - A manual play-through on MuMu or the phone, start to each of the 4 endings (door, car, gate, police), noting anything odd.

## B. Art (done 2026-11-15 by GPT; 57 assisted Urdu lore passages still want a fluent proofread) (photo-like images) - IMG, wired by C
8. [x] IMG - Three MISSING-person photos (fictional faces): Bilal Ahmed 17, Sana Riaz 22, Imran Shah 31.
9. [x] IMG - Four Polaroids for the captive "family" wall (the same three people, candid, faded) + 1 empty-room shot.
10. [x] IMG - Newspaper front page "Daily Awaz" (Urdu + English headline) for the station counter.
11. [x] IMG - Phone wallpaper: an old family photo (Arham as a boy with his father and Chacha, in front of Dadi's house).
12. [ ] IMG - Store art refresh (feature graphic 1024x500, 5 phone screenshots frames) - only at release time.
13. [x] C - Station branding: "6twelve" -> "Al-Noor Filling Station" logo + price board in PKR (drawn in Python,
    exact UV layout).

## C. Gameplay / content still open
14. [x] C - Chacha learns between nights; fuse-box power; story rooms; phone story beats; fear breathing; flinch.
15. [x] C - Hand-off polish: the phone map labels for the house street names (Briar Lane) + the captive house
    ("Unknown location" with no route - he took the phone, so only if you find it again).
16. [x] C - The phone as a captive-house item (hidden like the keys): one bar upstairs near an outside wall ->
    Sub-Inspector Farhan writes, you answer, the battery dies -> survive ~150 s -> red/blue lights at the gate ->
    walk to the gate = the police ending (`ENDING_POLICE_LINES`). Saved/restored; Urdu added.
16b. [x] X - A real police-siren recording for that ending. Prompt: `docs/prompts/CODEX_EXTRA_SFX.md`.
17. [x] C - Reflection probes in the captive house (box-projected, captured once, High / Ultra only; up to 10 on
    PC, 5 on phones) - `scripts/systems/reflection_probes.gd`.
17b. [x] C - HunterDirector (two-brain AI, `scripts/ai/hunter_director.gd`): a menace level steers where Chacha wanders -
    presses toward your area after quiet stretches, retreats after chases; harsher every night. Never steers a chase.
17c. [x] C - Hidden items only in boxes the player can actually see from the floor beside them (no box behind a wall).
17d. [x] C - Dadi's room (`scripts/systems/secret_room.gd`): a doorway closed by a bookcase; pull the red book -> it
    swings open. A SAFE ROOM (Chacha never enters, sees, hears or catches you there). Inside: the gun cabinet with a
    three-wheel number lock; the code is in Dadi's diary elsewhere in the house (new every game); shotgun + 3 shells.
    Falls back to the old padlocked chest + small key when the house has no fitting doorway.
17e. [x] C - Logic audit fixes: phone found in a box starts the police route; caught items never re-hidden behind a
    closed barrier; hunter's grid forgets opened barriers; he starts on your floor; one ending only (no stacking with
    a catch); side door / police / secret room restore on Continue; phone taken back = no signal; director resets on
    a catch; 15 bag slots; no car = no car key / tyre iron hidden; door prompt after boards; Farhan's "ten minutes".
17f. [x] C - Real hinged doors in the captive house's doorways (`scripts/systems/captive_doors.gd`, supplied wooden
    leaf): ~35 % start closed, Chacha opens doors in his way (you hear it), a closed door blocks his sight; saved.
17g. [x] C - Collision: low furniture (fallen chairs, the TV, baskets, boxes) gets a smooth box collider instead of
    being walk-through.
18. [x] X - Local TTS evaluation (`docs/prompts/CODEX_LOCAL_TTS.md`) - comparison clips only.
19. [x] X - Real recorded SFX replacing all code-generated sounds (105 CC0 recordings) - done 2026-11-15.

## D. Release (only when you say)
20. [ ] U - Upload keystore + Play Console account; package name `com.theuncle.game`.
21. [ ] X - Store listing text EN/UR, privacy policy page text, content rating answers (prompt when you say).
22. [ ] C - Release build: arm64 only, ETC2/ASTC, file logging off in release, version code bump, AAB.
23. [ ] U - Closed test with 12+ testers for 14 days (Play requirement for new personal accounts).
