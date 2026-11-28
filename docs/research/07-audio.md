# 07 - Horror audio quality and mobile audio performance

Scope: a read-only review of the audio code, the bus layout, the import settings and the shipped audio data. Godot was not run, so nothing here has been profiled on a device.

## 1. Current state

**Buses** (`default_bus_layout.tres`)
- Master: Compressor (thr -18, attack 8 us, release 120 ms, +2 dB), then LowShelf 80 Hz (gain 0, so it does nothing), then Limiter (-0.3 ceiling).
- Ambient -4 dB. Music has a LowShelf at 100 Hz with gain 0, which also does nothing. SFX 0 dB. Voice -1 dB with an EQ6 that is left at its defaults (flat).
- At runtime `scripts/audio/audio_director.gd` (around line 58) adds one AudioEffectAmplify per bus for sidechain ducking, plus a second Amplify for the "silence window".
- Taken together, most buses carry DSP effects that do no work but still cost CPU on every mix block.

**Mix data**
- `scripts/audio/audio_mix.gd` and `data/audio_mix.json` keep every level in one place. They hold LUFS targets, ducking (-7 dB, attack 0.15 s, release 0.6 s), the silence window (-52 dB), gentle scares (accessibility) and a `mobile.music_trim_db` setting.
- This is a good, central design.

**Voice**
- `scripts/ai/chacha_voice.gd` uses one AudioStreamPlayer3D: unit_size 5, max_distance 45, low-pass at 3.5 kHz and -18 dB through walls. Story barks duck by -12 dB (in 45 ms, out 250 ms) while story VO plays.
- `scripts/audio/packaged_dialogue.gd` and `voice_language_cache.gd` handle dialogue playback and language selection.
- The audio manager's `_audio_dialogue` player carries the story VO.

**SFX**
- `scripts/audio/recorded_sfx.gd` (31 KB) and `recorded_sfx_loader.gd` keep a catalogue of recorded takes.
- `scripts/systems/audio_manager.gd` (autoload `Audio`) runs these fixed pools:
  - footsteps: 3 x 3D
  - creaks: 2 x 3D
  - vocal: 3D
  - music crossfade: 2
  - ambient one-shots: 4
  - per-key reflection pools
  - single players for sfx, stinger, ambient, wind and TV static
- Separately, `scripts/audio/ambience_beds.gd`, `night_audio.gd`, `cellar_tension.gd` and `scripts/ambient/captive_ambience.gd` create their own players.

**Player creation**
- There are about 114 `AudioStreamPlayer*.new()` calls and tscn player nodes across `scripts/` and `scenes/`.
- `project.godot` sets `limits/max_voices=32`. This key does not appear to be a Godot 4 project setting, so it probably does nothing. Godot 4 has no global voice cap. Polyphony is set per player with `max_polyphony`, and no game script sets it.

**Footsteps**
- `scripts/audio/actor_footsteps.gd` gives the Uncle (Chachu) and the other walking characters their own 3D player each. Steps fire by stride, with surface sets for wood, tile, stone, gravel and drag, and get louder with the `hunter_menace` value. This is good.
- The Guest is different. `scripts/ai/guest_vocalizer.gd`, `_play_thump()`, uses a random timer instead of stride and always plays the `"wood"` sound. It goes through `Audio.play_footstep()`, which uses the shared 3-player pool that the player's own steps also use.

**Imports**
- About 2,371 .ogg files are imported as `oggvorbisstr`, which is compressed and streamed. 68 of them are marked `loop=true`.
- WAVs in `assets/` add up to only 82 KB (UI only), so WAV memory is a small problem.
- Procedural `AudioStreamWAV`s are generated at runtime by `guest_vocalizer.gd`, `water_drip.gd`, `weather.gd` and `captive_ambience.gd` (which also forces LOOP_FORWARD). These are uncompressed PCM held in RAM.

**Footprint**
- Voice: `assets/audio/voice_final/en` 11.9 MB, `en_dg` 10.4 MB, `ur` 13.5 MB, plus `voice_or` 2.6 MB and `voice` 1.7 MB.
- Music: `real/music` 4.2 MB. Storm: `storm` 3.9 MB.
- `export_presets.cfg` does not exclude `en_dg`, `voice_or` or the legacy `voice/` folder, so all of them ship.

## 2. Risks (highest first)

1. **Guest footsteps give weak spatial cues.**
   - Steps come on a timer, not on movement, so the rhythm does not match the Guest's speed, and it is always the wood sound.
   - The shared 3-voice pool steals voices. When the player runs and the Guest moves at the same time, the Guest's steps get cut off or the player's own steps mask them.
   - On headphones the Guest's position is the main threat cue, and right now it is unreliable.
2. **Voice and SFX clash.** Ducking only lowers Ambient and Music. Stingers, the TV, storm one-shots and the Guest's hum all play on SFX and are not ducked, so they can cover subtitled story lines, especially in Urdu, where the voice files are longer.
3. **Too many players in one place.** The room beds, night audio, cellar drone, captive beds, the reflection pools, the 4 ambient one-shots and the storm can stack to 25-40 voices or more in the house at night.
   - Godot mixes all of them. Each 3D player computes panning and attenuation and runs its own low-pass filter, and each streamed OGG is decoded on the CPU.
   - On low-end Android this risks crackle and underruns.
4. **Unused effects still cost CPU.** The two zero-gain LowShelfs and the flat EQ6 run on the mixer thread for nothing. The Master compressor at 8 us attack can also "pump" low drones and flatten scare dynamics; horror needs headroom.
5. **Android latency.** Godot's default `audio/driver/output_latency` is 15 ms, and Android devices often add 40-100 ms or more on top. Bluetooth headphones add 150-250 ms. Stingers synced to jump-scare frames will land late. Nothing in the project compensates or tunes for this.
6. **APK/AAB size and RAM.**
   - About 22 MB of duplicate or alternative voice sets (`en_dg`, `voice_or`, legacy `voice/`) ship for nothing.
   - The procedural WAVs (the Guest's 25 hum variants, weather, drip) sit in RAM as PCM, possibly several MB.
   - On first use these generators also write to `res://`, which is read-only on Android. That generation path either fails silently or has to fall back.
7. **Streaming tiny SFX is slower to start.** Streaming suits long beds. For short one-shots (footsteps, clicks) it adds decode setup and seek costs and can delay the first frame of the sound.
8. **Losing focus on Android.** It is not clear that audio pauses or ducks on `NOTIFICATION_APPLICATION_FOCUS_OUT` or when a phone call comes in. Check this.

## 3. Prioritized fixes

| # | File / place | Change | Gain | Effort |
|---|---|---|---|---|
| 1 | `scripts/ai/guest_vocalizer.gd` `_play_thump` | Replace the timer with a child `actor_footsteps.gd` (stride-based, picks the surface from the floor). Give it its own 3D player, unit_size about 3, `attenuation_filter_cutoff_hz` about 4 kHz, `panning_strength` 1.2-1.5. | Reliable left/right and distance cues for where the Guest is | S |
| 2 | `scripts/systems/audio_manager.gd` | Split the footstep pool into player and NPC pools, or give NPCs priority. Never steal a Guest step to play a player step. | No dropped threat cues | S |
| 3 | `scripts/audio/audio_director.gd` | Extend the sidechain duck to SFX with a separate, lighter amount (-4 dB), but not to Guest steps and Uncle barks (gameplay-critical). Raise the duck by about 2 dB when the language is Urdu or subtitles are off. | Clear dialogue | S |
| 4 | `default_bus_layout.tres` | Remove the two zero-gain LowShelfs and the flat EQ6, or actually tune the EQ6 (+2 dB at 2-3 kHz, cut below 120 Hz). Set the Master compressor attack to 5-10 ms, ratio 2-3, threshold about -14. | Less DSP CPU, more dynamic scares | S |
| 5 | `export_presets.cfg` exclude_filter | Add `assets/audio/voice_final/en_dg/*,assets/audio/voice_or/*`, and the legacy `assets/audio/voice/*` once you have confirmed nothing uses it. | About 15-22 MB smaller AAB | S |
| 6 | `project.godot` | Remove `limits/max_voices`. Add `audio/driver/output_latency.android` (try 20-30 ms; lower values risk crackle). | Clean config, steadier mixing | S |
| 7 | Short SFX `.import` files (footsteps, ui, impacts, doors under 1 s) | Re-import as WAV with QOA compression (Godot 4.3+), or keep them as Ogg. Use `max_polyphony` 2-3 on reused players instead of more players. | Faster start, less CPU decoding | M |
| 8 | `guest_vocalizer.gd`, `weather.gd`, `water_drip.gd` | Bake the procedural WAVs offline into .ogg/QOA assets and stop writing to `res://` at runtime. Load them lazily. | Lower RAM, nothing breaks on Android | M |
| 9 | New voice budget in `audio_manager.gd` | Count the active players. Beyond about 20, cull the quietest ambience and reflection players. Disable the reflection pools when `mobile` profile is active. | No underruns on low-end devices | M |
| 10 | `audio_manager.gd` `_notification` | Pause or mute the Master bus on `NOTIFICATION_APPLICATION_FOCUS_OUT` and `PAUSED`. | Correct behaviour for Play Store review | S |
| 11 | Scare timing | Schedule stingers about 50 ms before the visual frame, using `AudioServer.get_output_latency()` (measured at runtime). Add a "Bluetooth audio" setting that adds +150 ms. | Scares land on time | M |
| 12 | `chacha_voice.gd` | Add a `chacha_voice` occlusion raycast (walls, then low-pass at 1.5 kHz and -6 dB) instead of distance alone. | More convincing "he is in the next room" | M |

## 4. How to verify (when allowed)
- On a low-end Android device, use the Godot remote profiler and watch the Audio monitor while counting voices in the house at night with a storm.
- On headphones, ask a blind tester to point toward the Guest while it walks around them. Aim for 80% or better correct.
- Check the export size before and after fix 5.

## 5. Notes from Godot 4.x Android behaviour (background)
- Android uses the OpenSL ES driver. Output latency depends on the device, and `get_output_latency()` returns the real value at runtime.
- 3D low-pass attenuation costs one filter per player. Doppler is off by default; keep it off.
- Godot reads `max_polyphony` per player, and a voice that plays in a player with polyphony above 1 counts as a separate mixed voice.
- QOA (Godot 4.3+) is cheaper to decode than Vorbis and smaller than PCM, which makes it a good fit for short mobile SFX.
