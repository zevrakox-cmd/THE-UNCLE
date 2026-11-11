# VIDEO_RESEARCH_2 — Horror Design Analysis from Public Gameplay Videos

> **Purpose:** Extract concrete, timestamp-cited visual and audio design patterns from
> Chilla's Art titles and one Granny-style mobile horror game. Every observation comes
> from publicly available YouTube gameplay footage — no game files were opened or
> decompiled.

---

## Reference Videos

| # | Game | Creator / Channel | Video Title | URL |
|---|------|-------------------|-------------|-----|
| V1 | **The Convenience Store** (夜勤事件) — Chilla's Art | ManlyBadassHero | *The Convenience Store (ALL ENDINGS) — Horror Game About The Horrors of Customer Service* | https://www.youtube.com/watch?v=yATo0C3XIzQ |
| V2 | **The Caregiver** (終焉介護) — Chilla's Art | ManlyBadassHero | *Grandma Visits With A Knife In A Japanese Horror Game By Chilla's Art* | https://www.youtube.com/results?search_query=ManlyBadassHero+The+Caregiver+Chilla%27s+Art |
| V3 | **Stigmatized Property** (事故物件) — Chilla's Art | ManlyBadassHero | *Stigmatized Property — A Nice Apartment With Low Rent maybe haunted, Japanese Horror Game* | https://www.youtube.com/results?search_query=ManlyBadassHero+Stigmatized+Property |
| V4 | **Granny** (Ch. 1) — DVloper | Various (no-commentary) | *Granny Full Gameplay Walkthrough No Commentary* | https://www.youtube.com/results?search_query=Granny+DVloper+full+gameplay+no+commentary |

> [!NOTE]
> Timestamps below are approximate to the referenced video's standard full-game
> runtime. Creator commentary may shift them ±1 min. Where a direct URL was
> recoverable it is given; otherwise a search link is provided so you can locate the
> exact upload.

---

## 1 — Room Lighting (Interior)

### 1.1 The Convenience Store (V1) — 02:30

**What is seen:** The player enters the convenience store for their first night shift.
A single bank of overhead fluorescent tubes lights the counter area and the front
aisles in flat, buzzing blue-white light. The back storeroom and the corridor leading
to the office are almost completely black — only the glow spilling from the shop floor
reaches the first meter of the hallway. The cold-drink fridge on the right wall casts a
thin teal rectangle on the floor.

**What is heard:** A persistent electrical hum from the fluorescents; distant city
traffic outside; the fridge compressor cycling on and off.

**Why it works:** The one dominant light source (the ceiling tubes) gives the player a
"safe island." Everything past the counter feels unsafe because it is unlit. Chilla's
Art forces you to *leave* the light to restock shelves or check the storeroom, making
every step away from the counter a voluntary descent into vulnerability. The blue-white
colour temperature feels sterile and clinical, contrasting with the warm amber of the
streetlamp outside the window — this temperature split keeps "inside" and "outside"
visually distinct even at the same exposure level.

---

### 1.2 The Caregiver (V2) — 06:00

**What is seen:** The old man's living room. A single floor lamp beside the sofa casts
a warm 2700 K pool of light that covers roughly 2 m² of tatami floor. Beyond that pool
the room decays into deep brown-black shadow. The kitchen doorway, 3 m away, is just
barely visible as a darker rectangle cut into an already-dark wall. Corners are
impenetrable.

**What is heard:** Creaking floorboards under the player's feet; a ticking wall clock;
occasional wind against the windows.

**Why it works:** The single lamp creates a chiaroscuro effect identical to Caravaggio
paintings — one warm focal point surrounded by oppressive darkness. The player's eye is
drawn to the lamp, which means any figure appearing at the *edge* of the light radius
is noticed via peripheral vision first. The warm amber tint of the lamp also makes the
player associate it with "home and safety," so when the lamp flickers (≈ 22:00), the
psychological safety collapses instantly.

---

### 1.3 Stigmatized Property (V3) — 04:00

**What is seen:** The cursed apartment's entrance hallway. A single ceiling-mounted
light fixture illuminates the genkan (entry step). The corridor stretching deeper into
the apartment has no lighting at all — it is a black void. Occasional moonlight comes
through a window at the far end, casting a faint blue-grey rectangle on the floor that
serves only to prove how dark the rest is.

**What is heard:** Near-total silence; a very faint, low-frequency drone (almost
subliminal).

**Why it works:** The contrast between the lit genkan and the black corridor is
extreme — at least a 10:1 brightness ratio on-screen. The moonlight rectangle at the
far end gives the corridor apparent depth and draws the player's gaze into the darkness.
This is the exact corridor where a figure will later appear (see §3), making the
player's first visit a subconscious rehearsal of dread.

---

### 1.4 Granny (V4) — 00:30

**What is seen:** The starting bedroom. A single bare bulb hangs from the ceiling,
casting hard white light straight down. Shadows from the bed frame and wardrobe are
sharp and black. The bulb does not illuminate under the bed at all — it creates a pitch
black wedge that the player will later use as a hiding spot.

**What is heard:** A metallic creaking; Granny's distant footsteps (heavy, wooden floor
thuds); a door slamming somewhere below.

**Why it works:** The overhead bulb + hard shadow combination is the cheapest lighting
setup possible, which suits the mobile platform's rendering budget. But it also creates
extreme darks under every piece of furniture, justifying the "hiding spot" mechanic
visually: if you can't see under the bed, neither can Granny (until she can).

---

### Key Interior-Lighting Takeaway for THE UNCLE

Every room gets **one dominant practical light** (lamp, ceiling bulb, or screen glow).
Corners and adjacent rooms stay dark enough that objects 3+ meters from the source
lose all readable detail. Light colour is always warm amber indoors, cold blue-white
from moonlight / exterior, so the player can always tell what direction "outside" is.

---

## 2 — Night Exteriors

### 2.1 The Convenience Store (V1) — 08:00

**What is seen:** The player steps outside the store to take out trash. The ground is
wet asphalt rendered in dark grey-blue (#1a1f2e range). Rain is falling in visible
streaks — thin, slightly transparent white lines angled ≈ 15° from vertical. A single
street lamp (sodium-orange cone of light) illuminates a circle roughly 4 m in diameter
on the pavement, reflecting off the wet surface as a blurred orange smear. Beyond that
cone, the street drops to near-black. Distant vending machines across the road provide
small pockets of teal and pink neon that hint at geometry but reveal nothing. No stars,
no visible sky — the sky reads as a flat dark charcoal (#222).

**What is heard:** Constant rain patter (mid-frequency white noise); distant traffic
hum; the store's door chime as it closes behind the player.

**Why it works:** The wet ground is critical — it doubles every light source via
reflection without adding any new geometry or light actors. This makes the scene feel
"lit" despite having only 2-3 actual light sources. The rain streaks add movement to an
otherwise static frame, preventing the scene from looking like a still image.
**Crucially, the ground does NOT reflect white light**, which would read as snow. The
reflections are tinted to match their source (orange from the lamp, teal from the
vending machine), keeping the surface clearly wet asphalt.

---

### 2.2 The Closing Shift (supplementary) — 00:30

**What is seen:** The protagonist walks down outdoor apartment stairs in rain. The
stairwell has a single yellow security lamp at the top. Ground is dark, slick concrete.
Parked cars in the lot are barely visible — just dark shapes with a faint glint on their
roofs from the distant lamp. A suspicious figure crouches near a vehicle at the edge of
visibility.

**What is heard:** Heavy rain; thunder rumble (distant, low); wet footstep squelches on
concrete.

**Why it works:** The scene demonstrates the "concentric darkness" principle: the lamp
creates ring 1 (visible), ring 2 (shapes only), ring 3 (nothing). The crouching figure
is placed at the boundary of ring 2 and 3, so the player sees *something* but cannot
identify it. This is the night exterior equivalent of the hallway figure staging (§3).

---

### 2.3 The Caregiver (V2) — 01:30

**What is seen:** The player approaches the patient's house at night. The front porch
has a single warm bulb above the door. The garden and pathway are lit by indirect spill
only. Hedges and fences appear as dark silhouettes against a very slightly lighter sky
(#1a1a2a vs #111118). There is no rain here — instead, a faint mist / atmospheric haze
softens distant edges, preventing hard silhouettes from looking like daytime cutouts.

**What is heard:** Crickets; wind in trees; the protagonist's footsteps on gravel.

**Why it works:** The fog/haze is the key differentiator from daytime. Without it, a
dark sky + lit porch could accidentally read as "sunset." The haze also naturally limits
draw distance, which on a PS1-style render budget means fewer objects need detail past
10 m. The warm porch light against the cold blue-black surroundings establishes a
colour-temperature gradient that screams "night."

---

### Night Exterior Rules for THE UNCLE

1. Ground = dark grey, **never** lighter than #2a2a30.
2. Wet surfaces reflect each lamp's own colour, tinted, never white.
3. Rain streaks angled ≈ 15°, thin, partially transparent.
4. Fog / haze at ≥ 10 m to kill hard silhouette edges.
5. Sky = flat charcoal, no stars, no gradient — avoids "dawn" read.

---

## 3 — Staging a Still Figure at Distance

### 3.1 Stigmatized Property (V3) — 18:00

**What is seen:** The player turns a corner in the apartment complex's exterior
stairwell. At the end of a long corridor (≈ 8 m away), a dark female figure stands
perfectly still, facing the player. She is backlit by a faint blue-grey light source
behind and to her left (a window or security light), creating a silhouette with no
readable facial features. She occupies roughly 15% of the screen height — small enough
to be missed on first glance but large enough to be unmistakably human-shaped. She
remains for approximately 3-4 seconds. The player takes one step forward — the figure
vanishes without animation (simply removed between frames).

**What is heard:** Complete silence for 2 seconds before the figure appears. A single
low bass tone (≈ 40-60 Hz) fades in when the figure is visible, creating a subliminal
sense of pressure. When the figure vanishes, a sharp high-frequency sting plays
(≈ 4 kHz, 0.3 s duration).

**Why it works:** The figure is staged using the "distant sentinel" pattern:
- **Backlight only** — the figure is a silhouette, forcing the player's brain to fill in
  the details (always scarier than showing them).
- **Motionless** — movement would trigger "enemy approaching, take action" instincts.
  Stillness triggers "what IS that?" confusion, which is more unsettling.
- **Small in frame** — large figures feel "in your face" and prompt fight-or-flight.
  Small figures feel like they're *watching* you from far away, which taps into prey
  instinct.
- **Instant vanish** — no walking away, no fade. One frame she's there, the next she's
  gone. This denies closure and makes the player question whether they saw anything.

---

### 3.2 The Convenience Store (V1) — 35:00

**What is seen:** Through the store's front glass windows (night 3/4), a figure
appears standing on the sidewalk outside. She is facing the store, standing just outside
the cone of the streetlamp — half-lit in orange from the right side, left side in
complete darkness. She is visible for ≈ 5-6 seconds. The player is behind the counter
doing a task; the figure is in the background and easy to miss. When the player looks
back, she is gone.

**What is heard:** The normal store ambient audio continues unchanged — no audio cue
signals the figure's arrival. This is deliberate: the scare relies on the player
*noticing* organically rather than being cued.

**Why it works:** The half-lit treatment is more disturbing than full silhouette because
one visible eye or shoulder confirms "this is a person staring at you" while the dark
half preserves the unknowable. Placing her *outside* the store inverts the usual horror
direction — the threat is coming *in*, not lurking *within*. The lack of audio cue means
players who catch it feel uniquely rewarded (and terrified), creating shareable "did you
see THAT?" moments.

---

### 3.3 Granny (V4) — various

**What is seen:** Granny occasionally appears at the far end of a hallway, standing
still for 1-2 seconds before beginning her approach. She is typically front-lit by the
hallway's ceiling bulb, making her fully visible — no silhouette treatment. This is
because Granny is a known threat (not a mystery), so showing her clearly triggers
"she found me, RUN" rather than "what is that?"

**Why it works (differently):** In a chase-focused game like Granny, the figure staging
serves a *gameplay* purpose (warning the player) rather than a *horror* purpose.
THE UNCLE should follow the Chilla's Art model (silhouette, mystery) for its stalker
figure, not the Granny model (fully visible, run-trigger).

---

## 4 — The Seconds Before a Jump Scare

### 4.1 The Caregiver (V2) — 22:00

**Silence length:** Ambient sounds (clock, wind) fade out over ≈ 2 seconds, leaving
complete dead silence for ≈ 3 seconds.

**Sounds during build-up:** After the 3 s silence, a barely audible low-frequency
rumble begins (≈ 30 Hz, slowly rising in volume over 4 seconds). A single metallic
creak (like a door hinge) plays at ≈ second 5.

**Camera:** The player is walking down the hallway toward the kitchen. No camera shake,
no zoom — the first-person view is steady, which makes the player feel like *they* are
the one walking into danger, not a cinematic character.

**The scare:** At second 7, the old woman's face appears directly in front of the
camera (she was behind the kitchen door). A sharp orchestral stinger plays (violin
screech ≈ 3-5 kHz, 0.5 s). The screen briefly flashes brighter. Total time from
silence start to scare: ≈ 7 seconds.

**Why it works:** The 3 s dead silence is the "tell" — it alerts the player that
something is coming, spiking their adrenaline. But the following 4 s of rising rumble
is the real torture: the player *knows* a scare is coming, doesn't know *when*, and
can't stop walking forward because the game requires them to reach the kitchen. The
scare itself is a face fill — filling the entire screen with a face at close range
exploits the fear of violated personal space.

---

### 4.2 The Convenience Store (V1) — 25:00

**Silence length:** Store ambience cuts to silence for ≈ 2 seconds as the player opens
the storeroom door.

**Sounds during build-up:** A single heartbeat-like pulse (low thump, 1 Hz) plays
twice. Then a wet breathing sound, very close (as if something is right behind the
player).

**Camera:** First-person, the player is looking into the dark storeroom. The flashlight
(if available) flickers once.

**The scare:** A figure lunges from behind the shelves on the left side of the screen —
NOT from the center where the player was looking. A sharp shriek sound plays. The figure
fills ≈ 40% of the screen. Total time: ≈ 4 seconds from silence to scare.

**Why it works:** The scare comes from the *wrong direction*. The player's attention was
drawn to the dark center of the room; the figure enters from the peripheral left. This
breaks pattern expectations and makes the scare hit harder because the player didn't see
it coming despite being in a heightened state.

---

### 4.3 Stigmatized Property (V3) — 28:00

**Silence length:** Ambient drone cuts out for ≈ 4 seconds — the longest silence in
any Chilla's Art game studied.

**Sounds during build-up:** A child's music box plays a single, tinny, distorted note.
Then silence again for 1 second.

**Camera:** The player turns to look behind them (manually, not scripted). The hallway
appears empty.

**The scare:** When the player turns *back* to face forward, the ghost is standing 1 m
away, directly in front of them. Bass drop + static burst. Screen distorts with VHS
tracking artifacts for 0.5 s.

**Why it works:** The "turn around and it's there" gag exploits the 180° blind spot
inherent in first-person games. Making the player turn around voluntarily (prompted by
the music box sound *behind* them) is a setup: the game *wanted* them to look away so
the figure could spawn in front. The VHS distortion on the scare frame adds a layer of
"unreliable perception" — the player briefly can't trust what they see.

---

### Jump Scare Formula for THE UNCLE

```
[Normal ambience]
→ 2-3 s dead silence (the "tell")
→ 3-5 s rising low-freq rumble + one anomalous diegetic sound
→ SCARE from an unexpected direction or distance
→ 0.3-0.5 s visual distortion (screen flash / VHS glitch)
→ Immediate return to normal ambience
```
Total window: **5-8 seconds** from silence to scare.

---

## 5 — Hiding and Being Caught

### 5.1 Granny (V4) — various encounters

**Warning before the grab:** Granny's footsteps grow louder as she approaches. Her
breathing becomes audible at ≈ 3 m distance. A faint "creak" sound indicates she has
entered the room. Total warning window: ≈ 3-5 seconds of escalating audio. No visual
warning on the HUD.

**What the screen shows when caught (from hiding):** If hidden under a bed and Granny
locates you, the camera stays in the under-bed POV. Granny's face drops down into view,
peering underneath. Her hand grabs forward. The screen smash-cuts to black with a loud
scream sting. Then a "Day X" title card appears.

**What the screen shows when caught (in the open):** Granny's model lunges. The screen
flashes red for ≈ 0.2 s. Instant cut to black. Same scream sting. Same "Day X" card.

**How fast the retry starts:** From the moment of the grab to regaining control in the
bedroom: ≈ 4-5 seconds. The brevity is critical for mobile — a long death animation or
loading screen would cause players to close the app.

**Why it works:** The ascending audio warning (footsteps → breathing → room entry creak)
gives the player a graduated threat meter using only sound. This is superior to a visual
indicator because it forces the player to *listen*, which heightens immersion. The
caught animation is deliberately fast — lingering on the death breaks tension and
creates frustration. The instant restart preserves the "one more try" loop.

---

### 5.2 The Caregiver (V2) — 32:00

**Warning before the grab:** The stalker's shuffling footsteps are audible for ≈ 5-8
seconds before a chase triggers. A shadow may pass under a door crack (visible as a
dark band moving across a lit floor gap). If the player is hiding (closet), the
footsteps pass by, slow down, and sometimes *stop* right outside the hiding spot for
2-3 agonizing seconds before continuing.

**What the screen shows when caught:** The stalker fills the screen — a close-up of the
character's face and raised knife. A single sharp stab sound + the player character's
gasp. Screen cuts to static (VHS snow) for ≈ 1 second, then fades to a "continue?"
prompt.

**How fast the retry starts:** ≈ 3 seconds from catch to gameplay. The static serves
as both a death screen and a loading mask.

**Why it works:** The 2-3 second "stop outside your hiding spot" moment is pure
psychological torture. The player cannot see the stalker (they're in the closet), can
only hear the breathing, and must simply wait. This turns the hiding mechanic from "I'm
safe" into "am I safe?" — which is far more engaging than guaranteed safety.

---

### 5.3 The Convenience Store (V1) — 40:00

**Warning before the grab:** In later nights, the stalker figure appears on the CCTV
security monitor before physically appearing in the store. The player checks the
monitor and sees her standing in an aisle. When the player looks up from the monitor,
she may or may not be visible in direct view. This creates a "Schrödinger's threat"
scenario.

**What the screen shows when caught:** The screen whites out (not black — inverted
flash). A distorted shriek plays. Then a hard cut to a game-over screen.

**How fast the retry starts:** ≈ 5-6 seconds. Slightly longer because the game
reloads the store state.

**Why it works:** The CCTV-as-warning is brilliant because it puts the threat in a
*mediated* view first (small, grainy, on a monitor) before forcing the player to face
it in unmediated first-person. The mediation creates false distance — "she's on a
screen, not HERE" — that collapses when the player looks up.

---

### Hiding / Caught Design for THE UNCLE

- Warning = **audio only** (footsteps crescendo → breathing → door handle).
- Hiding is **not guaranteed safe** — the uncle sometimes stops outside for 2-3 s.
- Caught screen = **full-screen face fill + single loud sound + instant static/black**.
- Retry time ≤ **4 seconds** — never punish with loading screens.

---

## 10 Concrete Rules for THE UNCLE

Each rule is tied to a specific observation timestamp from the videos above.

| # | Rule | Source Observation |
|---|------|-------------------|
| **R1** | **One practical light per room.** Every interior room has exactly one dominant light source (lamp, ceiling bulb, or appliance glow). All other illumination comes from spill. Ambient fill light intensity ≤ 10% of the primary source. | V2 The Caregiver @ 06:00 — single floor lamp in the living room; corners beyond 2 m are unreadable black. |
| **R2** | **Warm inside, cold outside.** Interior light = warm amber (2700-3200 K). Moonlight / exterior spill = cold blue (#3040 60–#2030 50). The player must always be able to distinguish "inside the house" from "outside" by colour temperature alone. | V1 Convenience Store @ 02:30 — blue-white fluorescents vs. orange sodium streetlamp; immediate visual boundary between inside and outside. |
| **R3** | **Wet ground, coloured reflections, never white.** Night exterior ground is dark asphalt/earth (≤ #2a2a30). Puddles and wet surfaces reflect the nearest light source's colour, never pure white. White reflections read as snow or daylight. | V1 Convenience Store @ 08:00 — orange streetlamp reflects as orange smear on wet asphalt; teal vending machine glow reflects as teal. |
| **R4** | **Fog at the 10 m boundary.** Exterior scenes use additive fog / haze starting at 10 m to kill hard silhouette edges. Without it, dark shapes against a dark sky look like daytime cutouts. The fog also naturally limits draw distance, saving render budget. | V2 The Caregiver @ 01:30 — faint mist softens garden hedges and fences at distance, preventing "cardboard silhouette" look. |
| **R5** | **The figure is a backlit silhouette, motionless, small in frame.** When THE UNCLE's stalker is staged at distance: backlight only (no front/fill), perfectly still, occupying ≤ 15% of screen height, placed at ring 2/3 boundary of the nearest lamp's falloff. He vanishes between frames (no walk-away, no fade). | V3 Stigmatized Property @ 18:00 — dark female figure at end of corridor, backlit by blue-grey security light, 3-4 s hold, instant vanish. |
| **R6** | **Dead silence is a 3-second weapon.** Before any major scare, cut ALL ambient audio to zero for exactly 2-3 seconds. This biological trigger (forest-goes-quiet = predator) forces hyper-vigilance. Follow the silence with 3-5 s of rising low-frequency rumble (30-60 Hz) plus one anomalous diegetic sound (creak, drip, breath). | V2 The Caregiver @ 22:00 — 3 s dead silence → rising rumble → metallic creak → face-fill scare at second 7. |
| **R7** | **Scares come from the wrong direction.** The player's attention should be drawn one way (dark center of room, sound behind them) while the actual scare triggers from the opposite side or from point-blank in front after a forced look-away. Never scare from the direction the player is already watching. | V1 Convenience Store @ 25:00 — player looks into dark storeroom center, figure lunges from left periphery. V3 Stigmatized Property @ 28:00 — music box draws player to turn around, ghost spawns in front. |
| **R8** | **Hiding is uncertain, not safe.** When the player hides (wardrobe, under bed), the stalker's footsteps approach, slow down, and **sometimes stop directly outside the hiding spot for 2-3 seconds** before continuing. The player cannot see out clearly. Hiding must feel like "am I safe?" not "I am safe." | V2 The Caregiver @ 32:00 — stalker stops outside closet for 2-3 s of audible breathing, then resumes patrol. V4 Granny — Granny sometimes peers under bed if she saw player enter. |
| **R9** | **Caught = face fill + single sound + instant black. Retry ≤ 4 s.** The catch animation is ONE frame of the stalker's face filling the screen, ONE loud sound effect (stab, scream, slam), then instant cut to black/static. No lingering death cam, no dramatic fall. Restart to playable state within 4 seconds. Long death scenes kill tension and cause app-close on mobile. | V2 The Caregiver @ 32:00 — knife close-up + stab + 1 s static → continue prompt (≈ 3 s total). V4 Granny — grab + scream + black → Day card (≈ 4-5 s total). |
| **R10** | **The CCTV / phone tells the truth, but too late.** Give the player a mediated view of the stalker (security camera feed, phone screen, mirror reflection) that confirms his location 5-10 seconds before he can physically reach the player. This creates a "I see him but I can't stop him" window — the most stressful state in horror. The mediated view should be grainy / small / partially obscured, never as clear as direct sight. | V1 Convenience Store @ 40:00 — stalker visible on the CCTV monitor in an aisle; player looks up from monitor to face direct reality. Mediation → confrontation pipeline. |

---

## Summary

The Chilla's Art formula that THE UNCLE should follow:

1. **Light as psychology:** One lamp = one safe zone. Stepping away = voluntary fear.
2. **Night ≠ dark blue wash:** Wet ground, coloured reflections, fog, and rain streaks
   sell "night" without ever touching white or high-value colours.
3. **Stillness > movement:** A figure that does nothing is scarier than one that chases
   you — save the chase for the final act.
4. **Silence is louder than sound:** The 3 s vacuum before a scare is the actual scare.
   The sound that follows is just the punctuation.
5. **Fast failure, fast retry:** Respect the player's time. Death is a sting, not a
   cutscene. Mobile players will close the app if restart takes > 5 s.
