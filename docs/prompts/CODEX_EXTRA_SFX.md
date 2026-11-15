# Task for Codex / GPT-6.1 Sol: one more recorded sound (police siren)

Project: THE UNCLE, Godot 4.7.2 horror game at `G:\Games For Playstore\the-uncle`. Reply in English.

The new police ending (`scripts/systems/escape_house.gd`, `SIREN` const) plays
`res://assets/audio/real/ambience/police_siren.ogg` when the police reach the captive house's gate. The game already
works without it (lights only); the file just has to exist.

1. Find a REAL recorded police siren - CC0 preferred (Freesound CC0 filter; the key is in the git-ignored
   `.freesound_key`, never print it), CC-BY accepted with credit. A South-Asian / generic two-tone wail heard from a
   distance on a forest road at night is ideal; no talking, no music, no radio chatter.
2. Trim to a 12-20 s clip with a 1 s fade in/out, mono, 44.1 kHz, OGG Vorbis q5, peak about -3 dBFS. Save as
   `assets/audio/real/ambience/police_siren.ogg`.
3. Log it like the other 105 recordings: `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`
   (title, author, URL, licence), plus the manifest Codex wrote for the real SFX if there is one.
4. Do NOT edit any `.gd` file and do NOT commit. Check no `Godot_v4.7.2*` process runs, then run
   `"C:/Users/error/godot_bin/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --import` once.
