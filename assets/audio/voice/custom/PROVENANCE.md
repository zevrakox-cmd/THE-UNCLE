# Voice drop provenance - assets/audio/voice/custom/

Contract: scripts/systems/audio_manager.gd::_custom_voice_override() prefers
res://assets/audio/voice/custom/<id>.ogg over the procedural synth for every
Audio.play_voice(id) call.

Downloaded and encoded 2026-11-06. Source: Mixkit (Envato) Stock Sound Free Library.
Licence: Mixkit Sound Effects Free License, https://mixkit.co/license/
  - free for commercial and non-commercial use, no attribution required.
  - NOT CC0. Not redistributable as a standalone copy or as part of a competing
    sound-effects compile. Using them inside this shipped game is permitted.
  - Replace before any store launch if a strict CC0-only asset policy is required.

Encoder: ffmpeg -ac 1 -ar 48000 -c:a libvorbis -q:a 6, loudnorm I=-16:TP=-1.5:LRA=11

## breathing.ogg
- file bytes: 130727   duration: 10.600 s   48000 Hz x 1 ch
- sha256: e8b7ef1cf1253abb874df873ad5c02e71c59ea06220b153479b8de377c6e9519
- source: Mixkit #378 "Old male gasping breath"
- source page: https://mixkit.co/free-sound-effects/download/378/
- source file: https://assets.mixkit.co/active_storage/sfx/378/378-preview.mp3
- treatment: mono downmix, loudness-normalised, 30 ms fades. Unpitched.

## cough.ogg
- file bytes: 29057   duration: 2.792 s   48000 Hz x 1 ch
- sha256: 02011cd93268d959721b5cd1737ff6bf57aa8bcbdc19fbdf1ec71026fd63b61f
- source: Mixkit #2219 "Very sick man coughing"
- source page: https://mixkit.co/free-sound-effects/download/2219/
- source file: https://assets.mixkit.co/active_storage/sfx/2219/2219-preview.mp3
- treatment: mono downmix, loudness-normalised, 20 ms fades. Unpitched.

## sigh_long.ogg
- file bytes: 27385   duration: 2.544 s   48000 Hz x 1 ch
- sha256: 9350de480657fada768b8e634991f80e447abae12ff3b3b53b6d7760d6da0cde
- source: Mixkit #2273 "Man slweepy long yawn"
- source page: https://mixkit.co/free-sound-effects/download/2273/
- source file: https://assets.mixkit.co/active_storage/sfx/2273/2273-preview.mp3
- treatment: Derived: 0.35-1.50 s voiced-exhale slice, pitch -5 semitones (asetrate 44100*0.74915), tempo 0.60 (stretch to ~2.6 s), low-pass 3.2 kHz, loudness-normalised, soft attack and long decay so it reads as a weary sigh rather than a yawn.

## Not covered
The four SPOKEN lines in the enemy-pass rendering sheet (catch, shh, door_face,
threshold_wait) are verbal dialogue and cannot come from an SFX library. They need
a recorded performer; the procedural synth remains the fallback for those ids.
