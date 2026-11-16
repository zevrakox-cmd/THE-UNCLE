# THE UNCLE — Audio Mix & Mastering Rules (Part 2)

**Date:** 2026-11-16
**Authority:** `data/audio_mix.json` + `scripts/audio/audio_mix.gd` + `scripts/audio/audio_director.gd` + `tools/audio_match_levels.py`.

---

## 1. Bus Layout (`default_bus_layout.tres` — read-only)

| Index | Bus | Base Volume | Send | Built-in Effects |
|---:|---|---:|---|---|
| 0 | `Master` | 0.0 dB | — | Compressor (`-18 dB`, `+2 dB` gain, 8 us / 120 ms), LowShelf (`80 Hz`, `0 dB`), Limiter (`-0.3 dB` ceiling, `-1.5 dB` threshold) |
| 1 | `Ambient` | -4.0 dB | `Master` | Runtime `AudioEffectAmplify` (sidechain ducking + `silence_window`); Mobile: +200–800 Hz shelf |
| 2 | `Music` | 0.0 dB | `Master` | LowShelf (`100 Hz`, `0 dB`); Runtime `AudioEffectAmplify` (sidechain ducking + `silence_window` + mobile `-3 dB` trim) |
| 3 | `SFX` | 0.0 dB | `Master` | Dry/positional SFX, footsteps, doors, scares (never muted by `silence_window`) |
| 4 | `Voice` | -1.0 dB | `Master` | `AudioEffectEQ6` (clarity); drives sidechain ducking detector; never muted by `silence_window` |

---

## 2. File-Level Mastering Targets (Enforced by `tools/audio_match_levels.py`)

All targets are **ITU-R BS.1770-4 Integrated Loudness (LUFS)** and **True Peak (dBTP)** measured on the file itself (`short clips < 0.5 s` tiled to `>= 0.8 s` for gated measurement).

| Asset Class | Target LUFS | Acceptable Band | Max True Peak | Channels & Format |
|---|---:|---:|---:|---|
| **Dialogue** (`voice_final/`, `voice/`, `phone/`) | **-16.0 LUFS** | -17.5 to -14.5 | **<= -1.0 dBTP** | Mono, 44.1 kHz, Ogg Vorbis q4–5 |
| **Ambience beds** (`ambience/`, `storm/`, `real/ambience/`) | **-26.0 LUFS** | -28.0 to -24.0 | **<= -3.0 dBTP** | Stereo for wide beds, Mono for 3D point sources, 44.1 kHz (22.05 kHz allowed for sub-only drones), Ogg Vorbis |
| **Music beds** (`music/`, `real/music/`) | **-22.0 LUFS** | -23.5 to -20.5 | **<= -2.0 dBTP** | Stereo (or Mono if legacy manifest), 44.1 kHz, Ogg Vorbis q5–6 |
| **Footsteps** (`footsteps/`, `real/footsteps/`, `actor_boot_*`) | **-18.0 LUFS** | -19.5 to -16.5 | **<= -2.0 dBTP** | Mono, 44.1 kHz, Ogg Vorbis q4–5, `<= 0.35 s` |
| **One-shot SFX — Small Foley** (`foley/`, `ui*`, `real/foley/`, `real/cc0/`) | **-20.0 LUFS** | -22.0 to -18.0 | **<= -2.0 dBTP** | Mono, 44.1 kHz, Ogg Vorbis q4–5 (UI clicks `< 50 KB` may stay WAV) |
| **One-shot SFX — Doors** (`doors/`, `real/doors/`) | **-18.0 LUFS** | -19.5 to -16.5 | **<= -2.0 dBTP** | Mono, 44.1 kHz, Ogg Vorbis q4–5 |
| **One-shot SFX — Impacts & Scares** (`impacts/`, `gore/`, `weapons/`, `stinger*`) | **-14.0 LUFS** | -15.5 to -12.5 | **<= -1.5 dBTP** | Mono, 44.1 kHz, Ogg Vorbis q5 |

### Stinger Headroom Rule (Pacing Research #18)
- Any scare stinger at playback must sit **no more than +6 dB above the current ambient floor** of the moment it plays in (plus bus offset).
- `audio_mix.json` caps `sting.max_above_ambient_db = 6.0` and `AudioMix.cap_stinger_db(db)` enforces this cap at runtime.

---

## 3. Sidechain Dialogue Ducking (`AudioDirector` + `AudioMix`)

- **Dialogue always wins.** Whenever any speaker is active on the `Voice` bus (detected via `AudioServer.get_bus_peak_volume_left_db(voice_idx, 0) > -48.0` or active director/manager dialogue players):
  - `Music` and `Ambient` buses duck by **-7.0 dB** (`ducking.db = -7.0` in `data/audio_mix.json`).
  - **Attack:** `0.15 s` (`ducking.attack_s`).
  - **Release:** `0.60 s` (`ducking.release_s`).
  - **Toggle:** `"ducking": { "enabled": true, ... }` in `data/audio_mix.json`. Setting `"enabled": false` disables sidechain ducking cleanly.
- `ambience_beds.gd` coordinates with `AudioDirector` so beds do not double-duck when `AudioDirector`'s bus sidechain is active.

---

## 4. Silence as a Tool (`AudioDirector.silence_window`)

- `AudioDirector.silence_window(seconds, depth_db = -48.0, fade_s = 0.6)`:
  - Smoothly tweens every active ambience bed (`AmbienceBeds`, `NightAudio`, `Storm` beds, `CaptiveAmbience`) and every music layer (`AudioDirector` adaptive stems, `AudioManager` music bus) down to `-48 dB` (near-dead silence without click/hard cut) and smoothly back up after `seconds`.
  - **Never mutes `Voice` or `SFX`**, so dialogue and the scare impact that follows the silence window always cut through cleanly.

---

## 5. Accessibility: Gentle Scares ("No Sudden Loud Sounds")

- `AudioMix.set_gentle_scares(on: bool)` (also reads `Engine.get_meta("gentle_scares", false)`):
  - Caps all scare stingers at **-6.0 dB** (`AudioMix.cap_stinger_db()`).
  - Resolves loud scare hits (`scare_*_v*.ogg`, `stinger_*`, `fear_metal_*`, `cellar_blow*`) to their **`_soft.ogg`** variant via `AudioMix.resolve_scare_stream_path(path)` when the soft variant exists.

---

## 6. Mobile Mix Profile (`OS.has_feature("mobile")`)

- Chosen automatically when `OS.has_feature("mobile")`, `OS.has_feature("android")`, `OS.has_feature("ios")`, or `Engine.get_meta("force_mobile_mix", false)` is true (`AudioMix.is_mobile_profile()`).
- Configured in `data/audio_mix.json` under `"mobile"`:
  - **Music trim:** `-3.0 dB` on `Music` bus (`music_trim_db`).
  - **200–800 Hz presence layer:** `+4.0 dB` peaking/band boost centered around `380 Hz` on `Ambient` (and `200–800 Hz` audible content baked into all drones and thunder assets) so phone speakers reproduce dread/thunder clearly without relying on sub-100 Hz bass.
  - **Sub-bass protection:** `160 Hz` gentle low-shelf cut (`-4.0 dB`) on `Ambient` to reduce phone-speaker rattle/clipping.
  - **Master gentle compressor:** runtime `AudioEffectCompressor` on `Master` (`threshold_db: -16.0`, `ratio: 2.5`, `attack_us: 12.0`, `release_ms: 140.0`, `gain_db: 1.5`) when on mobile (kept subtle so headroom remains clean).
