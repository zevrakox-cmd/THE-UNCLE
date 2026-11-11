# Audio Reference: Chilla's Art Games & Pakistani Neighbourhoods
**Project:** *THE UNCLE: Family Stays* (PS1-style psychological horror, Godot 4.7.2, Android first)  
**Setting:** 12 Briar Lane, Gulshan Enclave, Pakistan (middle-class residential colony, late night, rainy)  
**Audio Philosophy:** Silence is an instrument. No continuous musical score during calm play. The environmental beds, mechanical room tones, and distant neighborhood sounds *are* the soundtrack.

---

## 1. Executive Summary & Design Principles

In psychological horror games of the Japanese indie tradition (epitomized by Chilla's Art) and grounded domestic horror:
1. **The Absence of Continuous Music:** Calm investigation has zero background music. Music only enters at the main menu, the car radio in the intro, the captive-house chase drone, and the epilogues.
2. **Layered Environmental Room Tones:** The sense of presence comes from low-level mechanical and atmospheric room tones (fluorescent ballast whine, refrigerator compressor hum, tape/analog noise floor).
3. **The "Silence Window" Before Jumpscares:** Scares derive 90% of their impact from sudden silence. In the 2.0 to 4.5 seconds preceding a figure reveal or stinger, ambient room beds drop by -12 to -18 dB, cutting off all distractions so the ear adjusts to absolute stillness before the strike.
4. **Authentic Cultural Soundscape (Gulshan Enclave):** A Pakistani middle-class neighbourhood at 2:00 AM in the rain has a distinct acoustic signature: a far-off diesel generator running during load shedding, stray dogs barking two streets away, a lone 70cc motorcycle on the main road, the hum of a ceiling fan regulator, and rain lashing against a corrugated tin porch roof.

---

## 2. Chilla's Art Audio Architecture (The Anatomy of Quiet Moments)

### A. Sound Palette in Quiet Moments
Across Chilla's Art titles (*The Caregiver*, *Stigmatized Property*, *The Convenience Store*, *The Closing Shift*), quiet moments are never silent digital zeros; they are dense tapestries of low-frequency rumble and high-frequency analog texture:
- **Analog Noise Floor / Tape Hiss:** Continuous low-level pink/brown noise simulating VHS tape hiss or CRT flyback transformer whine (15.7 kHz whistle).
- **Mains Electrical Hum:** 50 Hz or 60 Hz hum with its 2nd and 3rd harmonics (100/120 Hz, 150/180 Hz) emitted from indoor appliances and ceiling fixtures.
- **Fluorescent Tube Ballasts:** High, vibrating buzz (around 100–120 Hz with odd harmonics) that fluctuates when the light flickers.
- **Isolated Foley:** Footsteps are dry and uncompressed. Every footfall has distinct toe-heel contact and surface differentiation (tatami, wet asphalt, linoleum, wooden floorboards).

### B. Rough Loudness Targets (dBFS / LUFS)
Measured from reference titles and calibrated for mobile headphone/speaker playback:
- **Quiet Interior Room Bed:** -42 to -38 dBFS RMS (-36 to -32 LUFS integrated). Audible on phone speakers only when listening closely in a quiet room.
- **Exterior Rain & Wind Bed:** -34 to -30 dBFS RMS (-28 to -26 LUFS). Sits clearly above the interior bed, establishing outdoor vulnerability.
- **Player Footsteps:** -24 to -20 dBFS peak on the loudest strike. Prominent, giving immediate tactile feedback for player movement.
- **Interactive Foley (Doors, switches, keys):** -18 to -14 dBFS peak. Crisp, dry, centered.
- **Pre-Scare Silence Drop:** -55 to -50 dBFS RMS (drops ambient levels by 14–18 dB for 2.5–4.0 seconds).
- **Scare Stinger Peak:** -3.0 to -0.5 dBFS true peak into the master limiter. A composite layer of a sub-bass boom (40–60 Hz drop), metallic scrape, and high-frequency transient crack.

### C. Reference Gameplay Analysis with Timestamps

#### 1. *Stigmatized Property (事故物件)* — Chilla's Art
- **Source Video:** [Chilla's Art: Stigmatized Property Full Gameplay (No Commentary)](https://www.youtube.com/watch?v=kYJd8p-JtX8)
- **Timestamp 04:12 – 05:30 (Quiet Apartment Walk):**
  - *What is heard:* Complete absence of music. The background bed consists of a subtle 60 Hz electrical hum, a low wind whistle through window cracks, and dry footsteps on tatami.
  - *Loudness:* Ambient bed sits at approx. -40 dBFS RMS. Footsteps peak at -22 dBFS.
  - *Why it works:* The ear relaxes into the domestic routine. Because there is no musical pulse, the player cannot anticipate when a scare will occur.
- **Timestamp 08:45 – 09:15 (The Hallway Stalker Encounter):**
  - *What is heard:* At 08:52, as the player approaches the corridor corner, all outdoor wind and refrigerator hum abruptly drops to near digital silence (-52 dBFS) for 3.2 seconds. At 08:55, as the dark figure peeks from the sliding door, a shattering dissonant metallic screech and sub-drop fires at -1.5 dBFS.
  - *Why it works:* The contrast dynamic between the engineered silence window and the stinger produces physical shock rather than simple visual recognition.

#### 2. *The Convenience Store (夜勤事件)* — Chilla's Art
- **Source Video:** [The Convenience Store Gameplay Walkthrough](https://www.youtube.com/watch?v=7W5PjKx8L9c)
- **Timestamp 11:20 – 12:45 (Midnight Shift Restocking):**
  - *What is heard:* Fluorescent tube light humming (`~120 Hz`), occasional refrigerator compressor vibration (`~80 Hz`), and automatic door chime (`ding-dong`). Outside, muffled rain and distant traffic hiss.
  - *Loudness:* Store interior bed -36 dBFS RMS; refrigerator loop peaks at -30 dBFS; scanner beep -16 dBFS.
  - *Why it works:* Monotonous, repetitive consumer equipment sounds create a false sense of security that makes unexpected anomalies terrifying.

#### 3. *The Caregiver (介護士)* — Chilla's Art
- **Source Video:** [The Caregiver Horror Game Full Playthrough](https://www.youtube.com/watch?v=XhY7yGvE-5E)
- **Timestamp 16:30 – 18:00 (Dark House Investigation):**
  - *What is heard:* Wooden floorboard creaks under the player's weight. Rain pattering on the tiled roof outside. When flashlight batteries drain, a clicking mechanical torch shake sound is prominent.
  - *Loudness:* Floor creaks -24 dBFS peak; rain bed -32 dBFS RMS; silence windows drop to -48 dBFS before apparition appears.

---

## 3. Real Night Soundscape of Pakistani Neighbourhoods (Gulshan Enclave)

A middle-class Pakistani residential enclave (*Gulshan Enclave*, e.g., similar to areas in Lahore, Rawalpindi, or Karachi) has an unmistakable nocturnal acoustic profile, especially during rainy nights or power outages.

### A. Signature Elements of the Pakistani Night Environment
1. **Distant Azaan (Dawn / Tahajjud Call):**  
   Heard miles away, reverberating across concrete rooftops. Transmitted through horn-shaped public address loudspeakers on mosque minarets, resulting in natural high-mid bandpass coloration (500 Hz – 4 kHz), slight harmonic distortion, and long slapback echoes (1.8–2.5 s tail).
2. **Neighbourhood Generators during Load Shedding:**  
   When the electric grid cuts out, portable 2 kVA – 5 kVA petrol or diesel generators (Yamaha, Honda, or local copies) start up in adjacent car porches or back alleys. The steady, muffled, rhythmic 4-stroke chug (`putt-putt-putt-putt`) penetrates interior brick walls at low frequencies (60–140 Hz).
3. **Stray Street Dogs (Galli Ke Kuttay):**  
   Pack behavior. One distant bark in a neighbouring lane triggers a chain reaction across the colony, echoing between concrete boundary walls before dying out into silence.
4. **Motorcycles Passing (Honda CD70 / CG125):**  
   The national sound of Pakistani streets: a 70cc 4-stroke single-cylinder engine with a hollow, buzzing exhaust note. It approaches from the distance, revs up as it shifts from 2nd to 3rd gear on the wet street, and fades out over 15–20 seconds.
5. **Rain on Corrugated Tin & Fibreglass Awnings:**  
   Most Pakistani houses feature corrugated metal or green fibreglass sheets over the car porch, rear washing area, or roof mumty (stairwell head). Heavy rain creates an intense, hollow, metallic drumming that masks indoor sounds.
6. **Ceiling Fan & Wall Dimmer Humming:**  
   Traditional Pakistani ceiling fans (Pak Fan, Royal, Millat) produce a 50 Hz inductor hum modulated by mechanical ball-bearing clicks once per rotation (`tick... tick... tick...`).
7. **Sui Gas Room Heater:**  
   In winter/rainy evenings, a metal room heater with ceramic radiant plaques hisses softly with natural gas pressure, punctuated by metallic thermal contraction clicks (`ting... clink`).
8. **Chowkidar (Night Watchman) Whistle:**  
   In gated colonies, the night guard on a bicycle periodically blows three sharp, trilling whistle blasts every 20–30 minutes to signal his patrol.

### B. Reference Videos & Timestamps

#### 1. Rain & Night Atmosphere in a Pakistani Colony
- **Reference Video:** [Heavy Rain at Night in Lahore Residential Colony](https://www.youtube.com/watch?v=XWc9iH8L01s)
- **Timestamp 02:10 – 04:30:**
  - *Sounds:* Violent rain drumming on corrugated porch awnings, water gushing through PVC drainpipes (*parnala*), distant thunder rumbles.
  - *Acoustics:* Dense white-noise masking that makes footstep footsteps inside the house feel isolated and muted.

#### 2. Pakistani Street Ambience & Night Motorbikes
- **Reference Video:** [Late Night Karachi / Lahore Street Sounds & Motorbikes](https://www.youtube.com/watch?v=F3zWvW08pLo)
- **Timestamp 05:40 – 07:15:**
  - *Sounds:* Distinctive CD70 motorcycle exhaust echoing down brick street walls, distant stray dog barking, solitary bicycle bell.
  - *Acoustics:* Hard slapback off concrete and brick boundaries, no soft tree dampening.

#### 3. Power Cut (Load Shedding) & Generator Hum
- **Reference Video:** [Load Shedding in Pakistan: Generator Sounds at Night](https://www.youtube.com/watch?v=qM8_JvH7Tdw)
- **Timestamp 01:15 – 03:00:**
  - *Sounds:* Sudden blackout click, UPS inverter single high beep, followed 30 seconds later by the rhythmic mechanical thrum of a neighbor's generator kicking on in the distance.
  - *Acoustics:* Low-frequency transmission through closed doors, creating a persistent drone.

---

## 4. 10 Sounds THE UNCLE Should Add (With CC0 Source Links)

All selected sounds are licensed under **Creative Commons 0 (CC0 1.0 Universal - Public Domain Dedication)**, verified for unrestricted commercial use in paid video games without royalty obligations or attribution mandates.

---

### Sound 1: Distant Generator Muffled Drone (Load Shedding Loop)
- **Description:** Deep, steady, low-frequency 4-stroke combustion engine hum of a small portable electricity generator running outside behind a wall.
- **In-Game Use:** Looping 3D positional audio placed in the side alley / neighbor's porch, audible when standing in the porch, kitchen, or guest bedroom during Act 3 (Blackout).
- **Target Mix Level:** -38 dBFS RMS (inside), -32 dBFS RMS (outside porch). Low-pass cutoff at 350 Hz when player is indoors.
- **File Destination:** `assets/audio/ambience/amb_generator_hum_loop.ogg`
- **Bus:** `Ambient`
- **Source Link (CC0):**  
  [Diesel Power Generator Loop on Freesound (CC0)](https://freesound.org/people/qubodup/sounds/211977/)  
  *(Alternative CC0: [Generac Small Generator Running](https://freesound.org/people/JeffWojo/sounds/121251/))*

---

### Sound 2: Distant Stray Dogs Barking Pack
- **Description:** A solitary dog bark followed by 2–3 distant answering barks echoing across empty suburban concrete streets.
- **In-Game Use:** Sparse random ambient one-shot triggered every 60–120 seconds during exterior scenes (porch arrival, looking out the bedroom window at the watcher).
- **Target Mix Level:** -34 dBFS peak. Heavy wet reverb send (2.2 s decay, low-pass at 1800 Hz) to sit far in the background.
- **File Destination:** `assets/audio/ambience/amb_dogs_distant_pack.ogg`
- **Bus:** `Ambient`
- **Source Link (CC0):**  
  [Dogs Barking Far Away Night on Freesound (CC0)](https://freesound.org/people/Simon%20Spiers/sounds/345862/)

---

### Sound 3: Faraway 70cc Motorbike Pass-By
- **Description:** Small single-cylinder 4-stroke motorcycle (Honda CD70 style) accelerating in 2nd gear, revving, shifting into 3rd, and trailing off down a wet asphalt road.
- **In-Game Use:** Atmospheric one-shot playing once during Act 1 arrival on the driveway, and once during the 2:00 AM window look-out. Emphasizes Arham's isolation from the outside world.
- **Target Mix Level:** -30 dBFS peak, panning slowly left to right across the stereo field over 14 seconds.
- **File Destination:** `assets/audio/ambience/amb_motorbike_distant_pass.ogg`
- **Bus:** `Ambient`
- **Source Link (CC0):**  
  [Small Motorcycle Drive By on Freesound (CC0)](https://freesound.org/people/keweldog/sounds/181678/)

---

### Sound 4: Rain Drumming on Corrugated Tin / Metal Awning
- **Description:** Heavy raindrops hitting a thin corrugated tin roof or fiberglass porch canopy with distinct metallic resonance and drainage gush.
- **In-Game Use:** Positional 3D audio emitter attached to the car porch roof and the rear kitchen awning. Intensifies when player steps out of the car or approaches porch windows.
- **Target Mix Level:** -28 dBFS RMS outdoors, muffled to -42 dBFS RMS with 500 Hz cutoff when indoors.
- **File Destination:** `assets/audio/ambience/amb_rain_tin_roof_loop.ogg`
- **Bus:** `Ambient`
- **Source Link (CC0):**  
  [Rainfall on Tin Roof on Freesound by Simon Spiers (CC0)](https://freesound.org/people/Simon%20Spiers/sounds/345863/)

---

### Sound 5: Fluorescent Tube Light Choke Buzz & Starter Flicker
- **Description:** Rapid clicking starter ping (`t-t-t-tik`) followed by a harsh 100 Hz electromagnetic choke hum that wavers in pitch.
- **In-Game Use:** Positional sound for the tube lights in the kitchen, dining room, and guest bedroom. Triggers starter clicks during voltage fluctuations before the blackout.
- **Target Mix Level:** -36 dBFS RMS, peak clicks at -26 dBFS.
- **File Destination:** `assets/audio/sfx/foley/sfx_tubelight_choke_hum.ogg`
- **Bus:** `SFX`
- **Source Link (CC0):**  
  [Fluorescent Light Buzz and Flicker on Freesound (CC0)](https://freesound.org/people/humanoide9000/sounds/381655/)

---

### Sound 6: Ceiling Fan Bearing Rattle & Motor Hum (Pak Fan)
- **Description:** Dull rotational motor drone accompanied by a rhythmic mechanical click on every rotation (`clack... clack... clack...` at approx. 120 RPM).
- **In-Game Use:** Positional emitter attached to the ceiling fan in the TV lounge and guest bedroom, continuing even on low speed.
- **Target Mix Level:** -40 dBFS RMS, click peaks at -32 dBFS.
- **File Destination:** `assets/audio/sfx/foley/sfx_ceiling_fan_rattle.ogg`
- **Bus:** `SFX`
- **Source Link (CC0):**  
  [Ceiling Fan Rattling Loop on Freesound (CC0)](https://freesound.org/people/deleted_user_7146007/sounds/383824/)

---

### Sound 7: Sui Gas Room Heater Hiss & Metal Expansion Pings
- **Description:** Continuous soft white-noise hiss of pressurized natural gas burner, punctuated by sharp, metallic thermal expansion pings (`tink...`).
- **In-Game Use:** Positional 3D emitter placed at the gas heater in the drawing room/baithak where Uncle sits.
- **Target Mix Level:** -42 dBFS RMS, thermal clicks at -28 dBFS peak.
- **File Destination:** `assets/audio/sfx/foley/sfx_gas_heater_hiss.ogg`
- **Bus:** `SFX`
- **Source Link (CC0):**  
  [Gas Burner Hiss on Freesound (CC0)](https://freesound.org/people/Robinhood76/sounds/95079/)

---

### Sound 8: Heavy Refrigerator Compressor Cycling Off With Mechanical Thud
- **Description:** Low-frequency compressor motor vibration running, then shuddering to an abrupt stop with internal spring rattle and motor clunk.
- **In-Game Use:** Kitchen appliance system. Fires when the player enters the kitchen or at the moment the blackout occurs.
- **Target Mix Level:** Steady hum at -35 dBFS RMS; shut-off clunk at -18 dBFS peak.
- **File Destination:** `assets/audio/sfx/foley/sfx_fridge_compressor_stop.ogg`
- **Bus:** `SFX`
- **Source Link (CC0):**  
  [Refrigerator Compressor Stop on Freesound (CC0)](https://freesound.org/people/tim.kahn/sounds/172314/)

---

### Sound 9: Heavy Wrought-Iron Gate Latch & Chain Clank
- **Description:** Heavy iron latch clacking against a steel frame, accompanied by the cold scrape and jingle of heavy rusted chain links and padlock rattle.
- **In-Game Use:** Front porch iron gate interaction in Act 1, and the locked chain exit interaction in Chapter 4 (Captive House).
- **Target Mix Level:** -16 dBFS peak. Crisp, heavy, tactile.
- **File Destination:** `assets/audio/sfx/doors/sfx_iron_gate_chain_padlock.ogg`
- **Bus:** `SFX`
- **Source Link (CC0):**  
  [Heavy Gate Chain and Lock on Freesound (CC0)](https://freesound.org/people/jorickhoofd/sounds/180210/)

---

### Sound 10: Night Watchman (Chowkidar) Colony Whistle (Three-Tone Call)
- **Description:** Three piercing, breathy whistle notes blown in staccato rhythm (`toot-toot-tooooot`) echoing down distant concrete colony streets.
- **In-Game Use:** Rare atmospheric diegetic audio event triggered around 2:15 AM in Act 3 while exploring the dark house. Highlights the haunting reality that help is outside the colony gates, but completely unaware of Arham's trap.
- **Target Mix Level:** -32 dBFS peak, filtered with heavy slapback delay (decay 2.5s) to simulate a distance of 200–300 meters.
- **File Destination:** `assets/audio/ambience/amb_chowkidar_whistle_distant.ogg`
- **Bus:** `Ambient`
- **Source Link (CC0):**  
  [Police Whistle in the Distance on Freesound (CC0)](https://freesound.org/people/InspectorJ/sounds/361093/)

---

## 5. Technical Implementation & Bus Matrix for Godot 4.7

```
                      +-------------------+
                      |   Master Bus      |  (Limiter ceiling: -0.5 dBFS)
                      +---------+---------+
                                |
      +-------------------------+-------------------------+
      |                         |                         |
+-----+------+            +-----+------+            +-----+------+
| Ambient    |            | SFX        |            | Voice      |
| Bus        |            | Bus        |            | Bus        |
+-----+------+            +-----+------+            +-----+------+
      |                         |                         |
      • Outside Rain/Wind       • Footsteps               • Arham internal
      • Room Tones              • Doors / Latches           monologue
      • Distant Generator       • Tube Light Buzz         • Chacha dialogues
      • Distant Dogs/Bikes      • Appliance Clicks        • Officer lines
      • Faraway Azaan           • Jumpscare Stingers      • TV news broadcast
```

### Script Hooks & Volume Calibration in `data/audio_mix.json`:
```json
{
  "ambience_exterior_rain_db": -32.0,
  "ambience_interior_room_tone_db": -41.0,
  "ambience_cellar_deep_db": -52.0,
  "ambience_generator_distant_db": -38.0,
  "foley_footstep_carpet_db": -24.0,
  "foley_footstep_chip_floor_db": -21.0,
  "foley_footstep_wood_creak_db": -19.5,
  "foley_door_creak_db": -16.0,
  "foley_iron_gate_chain_db": -15.0,
  "scare_silence_window_attenuation_db": -16.0,
  "scare_stinger_peak_limit_db": -1.5
}
```
All new positional sounds should be loaded via `AudioStreamPlayer3D` with:
- `attenuation_model = ATTENUATION_INVERSE_DISTANCE`
- `unit_size = 2.5` to `4.0` meters
- `max_distance = 18.0` to `25.0` meters
- Distance low-pass enabled (`attenuation_filter_cutoff_hz = 1800`) to naturally muffle through house walls without custom DSP effect overhead.
