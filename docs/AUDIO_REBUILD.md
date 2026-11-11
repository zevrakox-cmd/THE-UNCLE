# Audio rebuild

## Why
`tools/audio_audit.py` (duration, peak, RMS, clipping, spectral centroid/flatness, share of energy above 4 kHz) found real problems
in the in-engine procedural audio:
- `music/intro_theme`: 50 % of samples at full scale (heavily clipped, RMS 0.71).
- `music/act2_theme`, `amb_electric_hum`, `tv_static`, all `weather_*`, `footstep`, several stingers: hissy white-noise spectra
  (centroid 4.8-5.5 kHz, 55-64 % of energy above 4 kHz).
- Stingers / SFX that clipped: clock chime (4.7 % clipped), heart stop, phone ring, metal clank, drip.
- Many ambience loops were near-white noise (rain, wind, fan, pipes) instead of shaped, tilted noise.

## What was done
- `tools/audio_forge.py` re-renders the audio with proper DSP (band-limited detuned pads, FM bells, sub drones, pink/brown noise
  with tilt, gust modulation, synthetic-room reverb, seamless equal-power loop crossfades) and writes AudioStreamWAV `.tres`
  files under the SAME names, so `audio_manager.gd` (which only generates a stream when its file is missing) uses them unchanged.
  Groups: music (17 tracks: menu, intro, acts 1-4, four endings, tension layers, panic strings), amb (rain, wind, hum, fan, fridge,
  pipes, water, chimes, clocks), weather (rain heavy/light, snow, fog, leaves, storm, thunder), steps (5 surfaces) + clank/chime/
  heart/phone/drip stingers, and a fix pass (soft limiter for any remaining clipping, gentle low-pass for hissy streams).
- `tools/audio_match_levels.py` rescales every regenerated file to the RMS of its original (git HEAD) version so the hand-tuned
  mix levels in `audio_manager.gd` / `tension_manager.gd` keep their balance (e.g. rain roof x0.48, chimney wind x0.21).
- Menus: procedural UI sounds (hover tick, click, back) on every Chilla-style button; the main menu now plays the new menu theme.
- Result of the audit after the rebuild: no clipped streams, no hissy (>50 % above 4 kHz) streams, music centroids 0.5-2.7 kHz.

## Not done / honest limits
- Nobody has LISTENED to these yet (audit + spectra only). Piper voices are also unauditioned.
- Real recorded foley / music would still beat synthesis: sources worth licensing or downloading (CC0): Kenney audio packs,
  OpenGameArt horror ambience, Sonniss GDC bundles. The forge is the fallback and the mixing reference.
- Reverb/wet amounts and the music layer volumes are first-pass values.
