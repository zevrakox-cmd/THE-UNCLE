# ANIMATION SOURCING PACK — "The Uncle"

**Prepared for:** the main coding agent
**Prepared by:** research/asset-sourcing pass (no production code written)
**Date:** 2026-11-08
**Engine:** Godot 4.7, `gl_compatibility` renderer, Jolt physics, Android / Play Store target
**Status:** research + evidence only. Every claim below about *our own files* was verified by
parsing the actual GLB/OBJ binaries or reading the actual scripts. Claims about *external
sources* are from the vendors' own pages and are linked. **Nothing has been run in the editor.**

---

## 0. READ THIS FIRST — the premise "my game has no animations" is wrong

This is the single most important finding in this document.

We already own a complete, rigged, Mixamo-skeleton animation set for the enemy, and we already
have a working animation bridge in the AI script. **It animates nothing because of one wrong node
reference.** The game does not need a big animation acquisition project; it needs a ~5-line fix,
then a top-up shop.

Evidence:

| Fact | Verified how | Result |
|---|---|---|
| `assets/characters/Uncle_Ravi.fbx` is a static mesh | binary string scan | **no `Skeleton`, no `LimbNode`, no `mixamorig`, no bone/deformer data. 43 KB.** |
| `assets/animations/guest_*.glb` are rigged | GLB JSON chunk parsed | mesh `Character_01`, **1 skin / 33 joints**, full `mixamorig:` humanoid skeleton |
| The 4 enemy clips are skeleton-compatible with each other | joint list + channel-target set diffed across all 4 | **identical** — same 33 joint names, same 99 channel targets, same mesh name |
| `guest_ai.gd` already loads them | read `scripts/enemy/guest_ai.gd:2573-2632` | `_init_animation_bridge()` + `_load_enemy_clip()` copy clips into an `AnimationLibrary` |
| But the model it attaches to has no skeleton | `scenes/enemy/Guest.tscn:4,24` instances `Uncle_Ravi.fbx` | clip track paths (`Armature/mixamorig:Hips/...`) **resolve to nothing** |

**Root cause, stated plainly:** the imported `Animation` resources carry track paths relative to
the *GLB's* node tree. We copy those `Animation` objects onto an `AnimationPlayer` whose parent is
the *FBX* instance. The FBX has no `Skeleton3D`, so every track is orphaned. Clips load, play,
and visibly do nothing.

### The fix (smallest possible correction)

All four GLBs embed the *same* `Character_01` mesh, the *same* `Character_01.png` texture, and the
*same* 33-joint skeleton. So instead of retargeting anything, **instance a rigged GLB as the enemy
model** and let the existing bridge do what it was already written to do:

```
scenes/enemy/Guest.tscn
  - instance res://assets/characters/Uncle_Ravi.fbx   <-- DELETE this reference
  + instance res://assets/animations/guest_idle.glb   <-- the rigged Uncle Ravi
```

Then `_init_animation_bridge()` finds the GLB's own `AnimationPlayer`, and the three other clips
(`walk`, `chase`, `grab`) copy in with track paths that now match the live `Skeleton3D`. No
BoneMap, no SkeletonProfile, no Blender, no retargeting, no new downloads.

**Clip inventory we already own (measured durations):**

| Clip | File | Length | Channels | Intended state |
|---|---|---|---|---|
| `guest_idle` | `assets/animations/guest_idle.glb` | 9.97 s | 99 | `DORMANT`, `ENCOUNTER` |
| `guest_walk` | `assets/animations/guest_walk.glb` | 1.20 s | 99 | `PATROL`, `SEARCH` |
| `guest_chase` | `assets/animations/guest_chase.glb` | 2.57 s | 99 | `CHASE` |
| `guest_grab` | `assets/animations/guest_grab.glb` | 4.03 s | 99 | attack / jumpscare |

**Verify before trusting this:** instance the GLB in a scratch scene, press play, and confirm the
mesh deforms. Also confirm the rigged GLB's mesh is visually identical to `Uncle_Ravi.fbx` — both
use `Character_01.png`, but the FBX is 43 KB and the GLB meshes are ~300-500 KB, so **the FBX may
be a lower-poly proxy**. If the GLB is heavier, that is an Android memory/draw-call consideration,
not a blocker — but measure it.

### Also already owned and unused

| Asset | Path | State |
|---|---|---|
| 6 loose Mixamo FBX clips | `assets/raw_animations/` — `Breathing_Idle`, `Reaching_Out`, `Running`, `Standard_Walk`, `Zombie_Attack`, `Zombie_Walk` | **zero references** in any `.gd` or `.tscn`. Sizes 390 KB-1.1 MB. |
| House door swing clips | `assets/animations/door_open.glb`, `door_close.glb`, `door_open_01.glb`, `door_close_01.glb` | **zero references.** Each is mesh `Plane.466` + a 1-channel node transform animation (a hinge swing, not a skeleton). |
| Player arms rig | `assets/player/arms/arms_rig.glb` | **18 clips** (`finger_gun_*`, `grab.L/R`, `guard_*`, `jab.L/R`, `knife_*`, `push.L/R`, `relax`, `rest`). Documented at `player_controller.gd:185-192`. **Never instantiated** — `arms` stays null (`player_controller.gd:155`), so `_play_arms_clip()` (line 415) is dead code. |

Three separate animation systems are sitting in the repo disconnected. Reconnecting them is
cheaper and safer than acquiring anything new.

---

## 1. TASKS, PRIORITISED

Ordered by (impact ÷ effort). P0 items need **no downloads at all**.

### P0-1 — Make the enemy actually animate
*Files:* `scenes/enemy/Guest.tscn:4`, `scripts/enemy/guest_ai.gd:2573-2632`
*Change:* swap the model instance to a rigged GLB per §0. Then confirm `_play_state_clip()`
(`guest_ai.gd:2634`) fires on state transitions, and confirm the hand-authored procedural motion
is suppressed while a clip plays — the existing comment at `guest_ai.gd:2555-2560` already warns
that the two "would fight over model transforms". **That comment is now live:** once the clips
resolve, procedural lean/bob and skeletal animation will both write to the model transform. Pick
one authority per bone.
*Acceptance:* in a scratch scene, `DORMANT` → breathing idle, `PATROL` → 1.2 s walk loop,
`CHASE` → 2.57 s run, attack → grab. Screenshot each state (project bar is runtime evidence, not
static review).
*Risk:* the procedural motion currently *is* the enemy's whole physical presence. Removing it may
make the Guest feel worse before it feels better. Do not delete it — gate it.

### P0-2 — Car door, hood, trunk, steering wheel, pedals
**No download needed. We already own a fully-parted vehicle.**
`assets/models/vehicles/suvinterior.glb` contains 17 independent mesh nodes (parsed from the GLB):

```
Body, Interior, Hood, Trunk, LDoor, RDoor,
FLWheel, FRWheel, RLWheel, RRWheel,
SteeringWheel, Shifter, TransfercaseShifter,
Brake, Clutch, Throttle, PBrake
```

**Hinge pivots are already correct** (mesh bounding boxes measured relative to each node origin):

| Node | Node translation | Mesh bbox (local) | Hinge verdict |
|---|---|---|---|
| `LDoor` | `(0.626, 0.595, 0.645)` | X `-0.17…0.14`, Y `-0.25…0.55`, Z `-0.72…0` | origin sits at the **front/inner edge** → rotate about **local Y** to swing open. Correct. |
| `RDoor` | `(-0.626, 0.595, 0.645)` | X `-0.14…0.17`, Y `-0.25…0.55`, Z `-0.72…0` | mirrored. Rotate about local Y, opposite sign. Correct. |
| `Hood` | `(0, 0.842, 0.621)` | X `-0.54…0.54`, Y `-0.12…0.01`, Z `0…0.88` | origin at **front edge**, panel extends rearward → rotate about **local X** to lift. Correct. |
| `Trunk` | `(0, 0.405, -1.264)` | X `-0.54…0.54`, Y `0…0.43`, Z `0…0.04` | origin at **rear edge** → rotate about local X. Correct. |

*Axis caveat (important):* glTF is Y-up, Godot is Z-up. Godot's glTF importer applies a −90° X
rotation **at the root**, so children keep glTF-local axes. The axes above are glTF-local. **Verify
by nudging rotation in the editor inspector before writing any tween** — do not trust this table
blindly.

*Pre-rotated nodes:* `SteeringWheel`, `Brake`, `Clutch`, `Throttle`, `PBrake` carry a non-identity
`rotation` in the GLB. Animating them must **compose with the existing basis** (`Transform3D`
multiply or animate `rotation` offsets), never overwrite it, or the wheel will snap to axis-aligned.

*Recommended implementation:* these are rigid parts, not skinned mesh — use `create_tween()` on
`rotation` / `rotate_object_local()`, consistent with the 557 existing tween call-sites across
66 scripts. An `AnimationPlayer` is over-engineering here. Add a `StaticBody3D` + `CollisionShape3D`
per moving part only if the player can collide with an open door.

*Decision needed from the user (do not guess):* the escape car is a **different** model.
`scenes/environment/suspicious_car.tscn` instances `Suspicious Car.blend`, and
`car_escape.gd:26` loads `Suspicious Car.obj`. That OBJ's mesh names are only:
`Body_Cube.001`, `Wheel_FR_Cylinder`, `Wheels_RL_Cylinder.001`, `Wheels_FL_Cylinder.002`,
`Wheels_RR_Cylinder.003` — **no doors, no hood, no trunk. It is one welded body plus 4 wheels.**
Three options, pick one:

1. **Use `suvinterior.glb` for the escape sequence** — instant doors, but changes the car's look
   and possibly canon. `AGENT_CONTRACT.md:127` says never rename or delete an asset another system
   may reference by path.
2. **Split the Suspicious Car body in Blender** into `Body` / `LDoor` / `RDoor` / `Hood` / `Trunk`
   and re-export. Keeps canon, needs a Blender pass. `Suspicious Car.blend` already exists (841 KB).
3. **Download a CC0 part-out car** (§3, "Vehicles"). Cheapest art-wise, highest style-mismatch risk.

### P0-3 — Wire the house door clips
`door_open.glb` / `door_close.glb` are unreferenced. They are 1-channel node animations on
`Plane.466` — a hinge swing. Find the door nodes the `RoomBuilder` spawns
(`scripts/systems/room_builder.gd`) and drive them, or use them as the reference timing curve for
a tween on the real door meshes. Unrelated but nearby: `docs/KNOWN_ISSUES.md:98-103` documents a
peek/return *camera* animation that looked broken — already fixed at `player_controller.gd:439` by
gating the camera-offset write. Different subsystem; do not confuse the two.

### P0-4 — Player arms viewmodel
`arms_rig.glb` has 18 clips and is never instantiated. Either instantiate it and wire
`_play_arms_clip()`, or delete the dead code path. Leaving it half-connected is the worst option —
`player_controller.gd:654` already describes a two-layer blend that cannot run. **Ask the user
which**; do not silently delete.

### P1-1 — Main menu character animation
`scenes/ui/main_menu.gd` builds a **live 3D SubViewport diorama**: real `House.fbx` plus
`Uncle_Ravi.fbx` (`main_menu.gd:19-20`), 5 lights (MoonRim, Porch, FaceFill, 2× EyeGlow
OmniLight3D, lines 325-375), porch flicker, eye-glow pulse.

Today the Uncle's only motion is `main_menu.gd:1073-1074`:
```gdscript
var uncle_breathe := sin(_time * 1.1) * 0.015
_uncle_root.rotation.x = uncle_breathe
```
A whole-root X-rotation sine. That reads as a stiff rocking, not breathing.

*Fix:* point `UNCLE_MODEL` (`main_menu.gd:20`, loaded at line 272) at the rigged GLB and play
`guest_idle` (9.97 s, non-looping by default — set `loop_mode`). Keep the eye-glow pulse.

**Material trap:** `main_menu.gd:281` calls `_apply_charcoal_material(_uncle_root)` (defined at
line 301). The menu Uncle is **not** shown with `Character_01.png` — it is a charcoal silhouette
override. Any model swap must preserve that override, and because a rigged GLB nests its
`MeshInstance3D` deeper (under `Armature` / `Skeleton3D`) than the flat FBX does, the override must
walk the whole subtree. If `_apply_charcoal_material` only touches direct children, the swapped
model will show up fully textured and break the menu's look. **Verify this before/after.**
Also check `_global_aabb(_uncle_root)` (line 284) still frames the figure correctly — a rigged
GLB in a bind pose can have a different AABB than the FBX proxy.

**Cost warning:** a 33-bone skinned mesh with a 99-channel clip in the menu SubViewport is real CPU
on a Snapdragon 7-series. Options: (a) drop the menu clip to 15-20 fps via
`AnimationPlayer.speed_scale`, (b) bake a shortened 3 s loop, (c) keep the procedural sine and only
add a head-turn. **Measure, don't assume.**

### P1-2 — Light animations
**Nothing to download.** All lighting is already procedural and the infrastructure is good:

| Script | What it does |
|---|---|
| `scripts/systems/flicker_light.gd` | per-frame random flicker + strobe + a WAITING/DROPPING/RECOVERING dropout state machine. Attached by `room_builder.gd:209-219`. |
| `scripts/ambient/light_burnout.gd` | permanent bulb death |
| `scripts/props/procedural_chandelier_light.gd` | swinging chandelier (13 tween/flicker sites) |
| `scripts/visual/light_artist.gd` | 21 tween/flicker sites |
| `scripts/interactables/light_switch.gd`, `lantern.gd`, `match.gd`, `fuse_box.gd` | interaction-driven |
| `player_controller.gd:~181` | flashlight flicker |

Lighting is a single `DirectionalLight3D` "Sunlight" (`scenes/environment/house.tscn:148`); all
interior lights are OmniLight3D spawned at runtime by `room_builder.gd`.

*Gaps worth filling (all code, zero assets):*
- **Bulb swing** — a pendant light should sway on a damped pendulum and the OmniLight3D should
  travel with it. `procedural_chandelier_light.gd` may already do this; extend rather than fork.
- **Power surge / brownout** — a whole-house event that ramps every light's `light_energy` down
  and back, coordinated with `fuse_box.gd`.
- **Lightning flash** — a DirectionalLight3D energy spike with a double-strike envelope, tied to
  the existing audio thunder if present.
- **TV-glow spill** — memory note: the green Emissor TVs are currently unreachable because
  `House.fbx` and `RoomBuilder` are misaligned, and the model is hidden. **Do not build TV-glow
  animation until that alignment is resolved — it would be dead code.**
- **Occupancy tell** — a light that dims/brightens as the Guest approaches, tying `noise_emitted`
  (already reaching the Guest AI) to a visual signal.

*Renderer constraint (hard):* `gl_compatibility` only. That rules out SDFGI, VoxelGI, and
Forward+-only features. Whether `light_projector` (gobo/cookie textures) works on
SpotLight3D/DirectionalLight3D under Compatibility — **I did not verify this; test in the editor
before designing anything around it.**

### P2 — Top-up shopping list (only if P0/P1 leaves a gap)
See §3 for sources. Concrete wants, in priority order:

1. **Horror locomotion variants** — we have exactly one walk (1.2 s) and one chase (2.57 s). A
   single 1.2 s loop repeated for a whole game becomes hypnotic and breaks dread. Want: 2-3
   walk variants at different speeds/moods, a limp, a stumble-recover, a slow stalk.
   → Quaternius Universal Animation Library explicitly advertises **zombie locomotion**, CC0.
2. **Attack/jumpscare set** — we have one `grab`. Want: lunge, swipe, head-tilt stare,
   a "notice the player" reaction. → Quaternius UAL 2 has combat; Mixamo has `Zombie Attack`
   variants (we already own one in `assets/raw_animations/`).
3. **Idle variety** — one 9.97 s idle. Want: a fidget, a look-around, a "uncanny stillness" hold.
4. **Death/stagger** — if the player can fight back (`arms_rig.glb` has `knife_*`, `jab.L/R`,
   `push.L/R`, `finger_gun_*`, so presumably yes), the enemy needs hit-react and stagger clips.
5. **Interaction animations for the arms viewmodel** — `arms_rig.glb`'s 18 clips may already cover
   this; check before buying.

---

## 2. LICENSING — read before downloading anything

`AGENT_CONTRACT.md:129-136` ("Art and licensing rules (hard)") says:

- **Do not generate 3D assets.** Pipeline is: real reference image → analyse → document → plan →
  implement, using only supplied art.
- Audio sources must be **CC0 or explicitly no-attribution-required**, with source URL, licence
  text, download date, processing and sha256 recorded in a `PROVENANCE.md`.
- No copyrighted rips. No ripping video from YouTube or other hosts.

Note the letter of the rule constrains *audio* to CC0; for 3D it constrains us to *supplied art*.
This document is a sourcing proposal, so the user must decide whether acquired animation packs
count as "supplied art" once they hand them over. **Recommended posture: CC0-only for all new
acquisitions**, which satisfies the strictest reading and removes all attribution bookkeeping.

### The Mixamo question (we already have Mixamo assets in the repo)

Per Adobe's own pages, Mixamo is a free technology preview with **no licensing or royalty fees for
unlimited commercial or non-commercial use**, with restrictions: you may **not redistribute the raw
files** to customers or non-team members, and content must be embedded in your project — you cannot
resell the assets standalone or in an asset pack.

Consequences for us:

- ✅ Shipping "The Uncle" on the Play Store with Mixamo clips baked into the exported `.pck` is
  permitted.
- ⚠️ **The HuggingFace "Mixamo Animations and Characters" dataset (2,317 clips) is NOT a safe
  source.** It is a bulk scrape and redistribution of exactly what Adobe's terms prohibit. Do not
  pull from it for a shipped build, regardless of convenience.
- ⚠️ Mixamo is **not CC0**. If the project wants a pure-CC0 manifest, Mixamo assets are a
  different licence class and should be recorded separately in provenance.
- ⚠️ Uploading `Uncle_Ravi.fbx` to the Mixamo auto-rigger means sending user-supplied art to a
  third-party service. **Ask the user before doing that** — it may be fine, but it is their art and
  their call.

### Provenance template

Follow the existing precedent at `assets/audio/voice/custom/PROVENANCE.md`. For animations, create
`assets/animations/PROVENANCE.md` with one block per drop:

```markdown
## <clip name>
- Source URL:
- Vendor / author:
- Licence:            (CC0 | Mixamo free-commercial | CC-BY <ver> | other)
- Licence URL:
- Attribution required: no / yes -> exact credit string
- Downloaded:         YYYY-MM-DD
- Retrieved by:       (human | agent, and how)
- Format as downloaded: FBX / GLB / BLEND
- Processing applied: (none | retargeted | trimmed to Xs | re-exported as GLB)
- sha256 (as downloaded):
- sha256 (as committed):
- Destination path:
```

---

## 3. SOURCES CATALOGUE

### Tier 1 — CC0, no attribution, humanoid animation libraries (best fit for our rules)

| Source | URL | Licence | Formats | Why it matters here |
|---|---|---|---|---|
| **Quaternius — Universal Animation Library** | https://quaternius.itch.io/universal-animation-library | **CC0** ("name your own price", free tier) | FBX, GLB, BLEND | 120+ animations on a universal humanoid rig. **Explicitly advertises zombie locomotion.** Vendor states Godot compatibility and root motion included. Single best fit for the enemy top-up list. |
| **Quaternius — Universal Animation Library 2** | https://quaternius.itch.io/universal-animation-library-2 | **CC0** | FBX, GLB, BLEND | 130+ animations; combat, parkour, farming. Devlog confirms root motion added. Use for the attack / hit-react set. |
| **Quaternius — Ultimate Animated Character Pack** | https://quaternius.com/packs/ultimatedanimatedcharacter.html | **CC0** | FBX, OBJ, Blend | 50+ pre-rigged animated characters. Useful as *retarget donors* if we want a second enemy silhouette. |
| **Quaternius — Universal Base Characters** | https://quaternius.com/packs/universalbasecharacters.html | **CC0** | 26 animated formats | 6 game-ready rigged base characters on the same universal rig. |
| **KayKit — Character Pack: Adventurers** | https://kaylousberg.itch.io/kaykit-adventurers | **CC0** | glTF/FBX | Kay Lousberg. Stylised rigged characters. Style is fantasy-adventure — check it against our PSX-ish look before using. |
| **Kenney** | https://kenney.nl/assets | **CC0** | mixed | Thousands of assets. Strong for props/UI/environment, weaker for humanoid mocap. |
| **Grab3D — free rigged models** | https://grab3d.com/free-rigged-3d-models/ | **CC0**, no login | FBX, GLB, .blend | Rigged humanoids with clips. Verify per-model before trusting the blanket claim. |
| **itch.io — CC0 free animation-tagged assets** | https://itch.io/game-assets/assets-cc0/free/tag-animation | **CC0** (filtered) | mixed | Live index. Includes "8 Free Blocky Characters — Rigged & 10 Animations (CC0, GLB, FBX)". **Note `AGENT_CONTRACT.md`/`THE_AGENT_PROMPT.md`: itch.io downloads need a human account, though itch.io is reachable with a Chrome UA.** |
| **Poly Pizza** | https://poly.pizza/ | **mixed — check per model** | OBJ, FBX, glTF | Aggregator, no login. Licences vary per asset (CC0 and CC-BY both appear). Not blanket-safe. |
| **OpenGameArt** | https://opengameart.org/ | **mixed — check per submission** | mixed | Can auto-generate a credits file. Licence varies; filter to CC0. |
| **Sketchfab** | https://sketchfab.com/ | **mixed — check per model** | glTF (`.glb`) native | Has CC0 zombie/horror animated models, but each model carries its own licence. Requires login to download. Slowest path; use only for a specific missing thing. |

### Tier 2 — free commercial use, NOT CC0

| Source | URL | Licence | Notes |
|---|---|---|---|
| **Mixamo** | https://www.mixamo.com/ | Adobe free, unlimited commercial, **no raw redistribution** | Thousands of mocap clips + a **browser auto-rigger** (upload FBX/OBJ/ZIP, place chin/wrists/elbows/knees/groin markers, get a fitted skeleton). Adobe help: https://helpx.adobe.com/creative-cloud/help/mixamo-rigging-animation.html · FAQ/licence: https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html · Community licence thread: https://community.adobe.com/questions-696/mixamo-faq-licensing-royalties-ownership-eula-and-tos-589400 — **The auto-rigger is the fallback if §0's GLB swap fails.** Upload needs "embed media" on for FBX. |
| **Reallusion ActorCore AccuRIG** | https://actorcore.reallusion.com/auto-rig | free tool | Local (non-browser) auto-rigger, exports to Blender/Unity/Unreal. Alternative to Mixamo if uploading user art to Adobe is unacceptable. |
| ~~Mixamo HuggingFace dataset~~ | https://huggingface.co/datasets/tanish434/Mixamo-Animations-Characters | **DO NOT USE** | Bulk scrape of 2,317 clips. Conflicts with Adobe's redistribution restriction. Flagged so nobody "helpfully" reaches for it. |

### Tier 3 — Godot tooling for retargeting (only needed if we mix rigs)

| Tool | URL | What it does |
|---|---|---|
| **Godot docs — Retargeting 3D Skeletons** | https://docs.godotengine.org/en/4.4/tutorials/assets_pipeline/retargeting_3d_skeletons.html | Select `Skeleton3D` → Import dock → enable **Retarget** → set `retarget/bone_map` and `retarget/skeleton_profile`. `SkeletonProfileHumanoid` auto-maps a T-pose. "Overwrite Axis" unifies bone rests. |
| **Godot docs — Importing 3D scenes** | https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/index.html | Full import-dock reference incl. animation options. |
| `BoneMap` class | https://docs.godotengine.org/en/stable/classes/class_bonemap.html | Maps bone names → profile names. |
| `SkeletonProfile` class | https://docs.godotengine.org/en/stable/classes/class_skeletonprofile.html | Base for `SkeletonProfileHumanoid`. |
| **Godot4-MixamoLibraries** (jwelchgames) | https://github.com/jwelchgames/Godot4-MixamoLibraries | Provides the **Mixamo BoneMap** resource. The author removed the prebuilt libraries over Adobe ToS §6.2.E concerns but kept the bone map — read that history before using. |
| **MixaBridge** addon | https://godotassetlibrary.com/asset/SV3FDn/mixabridge | Automates Mixamo retargeting + `AnimationLibrary` construction for Godot 4.4+. **Only worth adding if we end up mixing multiple rigs.** If §0's swap works, we need zero retargeting and this addon is unnecessary complexity. |

### Tier 4 — CC0 textures/HDRI (for light + material work, not animation)

| Source | URL | Licence | Use |
|---|---|---|---|
| ambientCG | https://ambientcg.com/ | CC0 | Grunge/emissive textures for bulb fixtures, dust motes in light cones |
| Poly Haven | https://polyhaven.com/ | CC0 | HDRIs, textures. **Note: sky/HDRIs interact badly with our Compatibility-only constraint per prior project decision — do not reintroduce an SDFGI sky.** |

---

## 4. HOW TO ACTUALLY DOWNLOAD (agent-executable notes)

Project constraints recorded in `THE_AGENT_PROMPT.md:61-70`: the archive.org API works; itch.io is
reachable with a Chrome User-Agent but **downloads need a human account**.

1. **Quaternius (recommended first)** — the `quaternius.com/packs/*` pages link to itch.io.
   `quaternius.itch.io/universal-animation-library` is "name your own price"; the $0 tier is
   legitimate and CC0. **An agent cannot complete an itch.io checkout.** Ask the user to download
   and drop the archive into a staging folder, then the agent unpacks, selects clips, re-exports
   and writes provenance.
2. **Mixamo** — requires an Adobe login (free). Browser-only auto-rigger. **Agent cannot do this
   either.** Give the user an exact shopping list (see §5) and have them download
   `FBX Binary (.fbx)`, `30 fps`, and — for animation-only downloads — **"Without Skin"** so we get
   clips without a redundant mesh.
3. **Kenney / Poly Pizza / Grab3D / OpenGameArt** — direct HTTP downloads, no login. Agent-executable.
4. **Sketchfab** — login required for glTF download. User-executable.

---

## 5. EXACT MIXAMO SHOPPING LIST (if the user goes that route)

Search terms that reliably surface the right clips on mixamo.com. Download as FBX Binary, 30 fps.

| Want | Mixamo search terms | Our target clip name |
|---|---|---|
| Slow creepy walk | `Zombie Walk`, `Sad Walk`, `Old Man Walk`, `Drunk Walk` | `walk_slow` |
| Fast stalk | `Running`, `Sprint`, `Zombie Run`, `Chase` | `chase` (compare vs existing 2.57 s) |
| Uncanny idle | `Breathing Idle`, `Idle`, `Looking Around`, `Standing React Idle` | `idle_alt` |
| Notice-the-player | `Surprised`, `Reacting`, `Head Shake`, `Looking` | `notice` |
| Attack | `Zombie Attack`, `Punching`, `Swiping`, `Grabbing`, `Reaching Out` | `grab_alt`, `swipe` |
| Hit react | `Hit Reaction`, `Stumble`, `Dying`, `Death` | `hit`, `stagger` |
| Door interaction | `Opening`, `Door Open`, `Knocking`, `Turning` | `interact_door` |
| Menu-only flourish | `Salute`, `Waving`, `Talking`, `Pointing` | (optional, for menu) |

**We already own** `Breathing_Idle.fbx`, `Reaching_Out.fbx`, `Running.fbx`, `Standard_Walk.fbx`,
`Zombie_Attack.fbx`, `Zombie_Walk.fbx` in `assets/raw_animations/` — 6 of the above are already on
disk and just need importing/rig-matching. **Do these first; they are free and already downloaded.**

Caveat: those 6 FBXs were string-scanned and showed **0 `mixamorig` occurrences**. That scan is weak
evidence — FBX can store names in a compressed/encoded section. **Open one in the editor and check
whether it imports a `Skeleton3D`** before concluding anything. If they are animation-only
("Without Skin") exports, they need a rig to retarget onto — which is precisely where the
`Godot4-MixamoLibraries` BoneMap or MixaBridge earns its keep.

---

## 6. GODOT IMPORT SETTINGS THAT MATTER

Current settings, read from the `.import` files on disk:

`assets/animations/guest_idle.glb.import`
```
animation/import=true
animation/fps=30
animation/trimming=false
animation/remove_immutable_tracks=true
animation/import_rest_as_RESET=false
skins/use_named_skins=true
nodes/use_name_suffixes=true
nodes/use_node_type_suffixes=true
gltf/naming_version=2
gltf/embedded_image_handling=1
_subresources={}
```

`assets/characters/Uncle_Ravi.fbx.import`
```
animation/fps=30
animation/trimming=true          <-- differs from the GLB (false)
fbx/importer=0
fbx/allow_geometry_helper_nodes=false
fbx/embedded_image_handling=1
fbx/naming_version=2
```

Notes for the coding agent:

- `remove_immutable_tracks=true` is good — it strips the 33 scale channels that never change,
  cutting the 99 channels down substantially at import. Keep it.
- `nodes/use_name_suffixes=true` / `use_node_type_suffixes=true` means imported node names may gain
  type suffixes (e.g. `Armature` → `Armature3D`). **This is a real trap for track-path matching.**
  Since all 4 GLBs share the same import settings, they stay mutually consistent — but if you add a
  clip from a different source with different suffix settings, paths will diverge. Match settings
  across every animation file in a set.
- `animation/import_rest_as_RESET=false` means there is no auto `RESET` clip. If you adopt an
  `AnimationTree`, you will want a `RESET` — consider flipping this to `true` for the enemy set so
  `AnimationPlayer` gets a rest pose to blend from.
- `_subresources={}` is empty — no per-animation `_settings` (loop mode, clip range) are defined.
  Looping must be set either via `_subresources` in the `.import` file or at runtime
  (`animation.loop_mode = Animation.LOOP_LINEAR`). The 1.2 s walk and 2.57 s chase **must** loop;
  the 9.97 s idle probably should.
- The GLB files each embed their own copy of `Character_01.png` (295,717 bytes — byte-identical size
  to `assets/characters/Character_01.png`). Godot extracts these as
  `guest_*_Character_01.png`. **Four duplicate 289 KB textures in an Android build.** Consider
  setting `materials/extract` or pointing all four at one shared texture to cut ~870 KB from the
  `.pck`. Low priority, but free.

---

## 7. TRAPS — things that will bite

1. **Procedural vs skeletal authority.** `guest_ai.gd` has ~2,900 lines of hand-authored procedural
   motion (lean, bob, facing). The moment clips resolve, both systems write the same transforms.
   The comment at `guest_ai.gd:2555-2560` already anticipates this. Design the handoff explicitly.
2. **Do not retarget what doesn't need retargeting.** All 4 enemy GLBs are already on one identical
   33-joint skeleton. Adding a BoneMap / SkeletonProfileHumanoid to this set is pure risk — and a
   Reddit thread documents exactly that mistake ("Mixamo animation tracks turning into generic
   Node paths", https://www.reddit.com/r/godot/comments/1rcsdfz/), where applying a bone map broke
   previously-working animations. Only retarget when mixing rigs.
3. **33 joints is a reduced Mixamo rig.** Full Mixamo has ~65 bones (all fingers, `Spine3`, etc.).
   This one has only index fingers (`LeftHandIndex1-4`, `RightHandIndex1-4`) and 3 spine segments.
   **Any clip sourced from full-Mixamo or another rig will NOT drop in** — it will need retargeting
   or re-export through the Mixamo rigger against this exact skeleton. This is the strongest
   argument for sourcing from Quaternius UAL (universal rig, CC0) and re-targeting once, or for
   re-running the Mixamo auto-rigger on `Uncle_Ravi` and re-downloading the whole set consistently.
4. **`Uncle_Ravi.fbx` may be a different mesh than the GLB's `Character_01`.** Same texture name,
   very different file sizes (43 KB FBX vs 300-500 KB GLB). Confirm visual parity in the editor
   before swapping, or the enemy's silhouette changes — and `AGENT_CONTRACT.md` warns the model is
   canon-relevant.
5. **Main menu is a live 3D SubViewport.** Adding a skinned mesh + clip there costs real frame time
   on the target device. Per project memory: desktop fps numbers prove nothing; target is 60 fps on
   a Snapdragon 7-series. Measure on-device or not at all.
6. **`gl_compatibility` only.** Prior project decision (2026-11-06) to stay on GL Compatibility for
   Android. No Forward+, no SDFGI, no CEF/WebView video. Anything sourced that requires those is
   unusable — this includes some "animated texture" / video-based light effects.
7. **Shared editor.** Per `AGENT_CONTRACT.md` §7, a live Godot editor is exposed over HTTP via the
   `beckett` addon and other agents share this directory. Edit scenes through the editor, don't
   hand-write `.tscn`, and never restart the editor unasked.
8. **Don't delete the procedural systems.** They are currently the entire physical presence of the
   enemy, the lights, and the menu. Gate them behind the clip system, don't remove them.

---

## 8. SUGGESTED EXECUTION ORDER

```
Step 1  [no downloads]  Verify in editor: instance guest_idle.glb standalone. Does the mesh deform?
                        Is it visually identical to Uncle_Ravi.fbx?  -> screenshot
Step 2  [no downloads]  Open assets/raw_animations/Zombie_Walk.fbx. Does it import a Skeleton3D?
                        -> decides whether the 6 loose clips are usable as-is or need a BoneMap
Step 3  [no downloads]  P0-1: swap the Guest.tscn model reference, resolve procedural/skeletal
                        authority, screenshot all 4 states
Step 4  [no downloads]  P0-2: tween LDoor / RDoor / Hood / Trunk on suvinterior.glb in a scratch
                        scene, confirm axes, screenshot open + closed
Step 5  [no downloads]  P0-3 + P1-2: wire door_open/close clips; add the 3-4 missing light
                        behaviours as code
Step 6  [USER DECISION] Which car is canon for the escape? (§1 P0-2 options 1/2/3)
Step 7  [USER DECISION] Instantiate arms_rig.glb, or delete the dead path? (§1 P0-4)
Step 8  [USER DOWNLOAD] Quaternius Universal Animation Library (CC0) -> drop into
                        assets/animation_drops/quaternius_ual/ -> agent unpacks, selects,
                        re-exports, writes assets/animations/PROVENANCE.md
Step 9  [no downloads]  P1-1: main menu idle, measured for frame cost
Step 10 [optional]      Only if mixing rigs by this point: add Mixamo BoneMap or MixaBridge
```

Steps 1-5 deliver a visibly animated enemy, an animated car, animated doors and richer lighting
**without downloading a single file.** Do them before spending anything on acquisition.

---

## 9. OPEN QUESTIONS FOR THE USER

1. Which car is canon for the escape sequence — the welded `Suspicious Car` or the parted
   `suvinterior`? (§1 P0-2)
2. Instantiate the 18-clip `arms_rig.glb`, or remove the dead arms code? (§1 P0-4)
3. Is `Uncle_Ravi.fbx` a lower-poly proxy for the GLB's `Character_01`, or a genuinely different
   mesh? This decides whether §0's swap is safe.
4. Are you willing to upload `Uncle_Ravi` to the Mixamo auto-rigger (sends your art to Adobe), or
   should we prefer the local AccuRIG / CC0-only route?
5. Is Mixamo (free-commercial, not CC0) acceptable for new acquisitions, or CC0-only?
6. Can you download from itch.io? An agent can't complete the checkout.

---

## 10. SOURCES

Mixamo / Adobe
- [Mixamo](https://www.mixamo.com/)
- [Upload and rig 3D characters with Mixamo — Adobe Help](https://helpx.adobe.com/creative-cloud/help/mixamo-rigging-animation.html)
- [Mixamo FAQ — Creative Cloud](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html)
- [Mixamo FAQ — Licensing, Royalties, Ownership, EULA and ToS](https://community.adobe.com/questions-696/mixamo-faq-licensing-royalties-ownership-eula-and-tos-589400)
- [Mixamo characters for commercial games](https://community.adobe.com/questions-696/mixamo-characters-for-commercial-games-589934)
- [Mixamo character and animation use](https://community.adobe.com/questions-696/mixamo-character-and-animation-use-590037)
- [Mixamo license — r/gamedev](https://www.reddit.com/r/gamedev/comments/77712q/mixamo_license/)
- [Does anyone know the legality of using Mixamo animations — Unreal forums](https://forums.unrealengine.com/t/does-anyone-know-what-is-the-legality-of-using-the-mixamo-animations-in-projects/1570148)
- [Mixamo Rigging Error — Blender Artists (upload format/media notes)](https://blenderartists.org/t/mixamo-rigging-error/1460009)
- [Best Mixamo Alternatives in 2026](https://mocaponline.com/blogs/mocap-news/mixamo-alternatives)
- [Mixamo-Animations-Characters dataset (DO NOT USE — redistribution risk)](https://huggingface.co/datasets/tanish434/Mixamo-Animations-Characters)
- [Script which downloads all mixamo animations](https://gist.github.com/gnuton/ec2c3c2097f7aeaea8bb7d1256e4b212)

Quaternius (CC0)
- [Quaternius — Free Game Assets](https://quaternius.com/)
- [Universal Animation Library (itch.io)](https://quaternius.itch.io/universal-animation-library)
- [Universal Animation Library 2 (itch.io)](https://quaternius.itch.io/universal-animation-library-2)
- [Universal Animation Library (quaternius.com)](https://quaternius.com/packs/universalanimationlibrary.html)
- [UAL 2 devlog — Added Root Motion and other fixes](https://quaternius.itch.io/universal-animation-library-2/devlog/1555892/added-root-motion-and-other-fixes)
- [Ultimate Animated Character Pack](https://quaternius.com/packs/ultimatedanimatedcharacter.html)
- [Universal Base Characters](https://quaternius.com/packs/universalbasecharacters.html)
- [Ultimate Modular Men Pack](https://quaternius.com/packs/ultimatemodularcharacters.html)
- [RPG Character Pack](https://quaternius.com/packs/rpgcharacters.html)
- [Universal Animation Library on the Godot Asset Store](https://store.godotengine.org/asset/quaternius/universal-animation-library/)
- [Quaternius just dropped a high quality free 3D animation pack — r/godot](https://www.reddit.com/r/godot/comments/1jg4wtx/quaternius_just_dropped_a_high_quality_free_3d/)

Other CC0 / free asset sources
- [KayKit — Character Pack: Adventurers](https://kaylousberg.itch.io/kaykit-adventurers)
- [Kenney](https://kenney.nl/)
- [Poly Pizza](https://poly.pizza/) · [People and Characters](https://poly.pizza/explore/People-and-Characters)
- [Grab3D — Free Rigged 3D Models (CC0)](https://grab3d.com/free-rigged-3d-models/)
- [itch.io — CC0 free animation-tagged game assets](https://itch.io/game-assets/assets-cc0/free/tag-animation)
- [itch.io — free assets tagged Godot + rigged](https://itch.io/game-assets/free/tag-godot/tag-rigged)
- [OpenGameArt — CC0 low poly assets](https://opengameart.org/content/cc0-assets-3d-low-poly)
- [AssetHoard — curated CC0 catalogue](https://assethoard.com/free-game-assets)
- [Kenney vs Quaternius: Best Free CC0 Game Assets (2026)](https://3dxdev.com/kenney-vs-quaternius-the-best-free-cc0-game-assets/)
- [Best Free Rigged 3D Character Models for Games (2026)](https://app.cinevva.com/guides/free-rigged-3d-character-models)
- [I Tested Free Game Assets in Godot 4.7 (video)](https://www.youtube.com/watch?v=GDcvHA1Bz6s)

Vehicles / doors
- [itch.io — game assets tagged car + low-poly](https://itch.io/game-assets/tag-car/tag-low-poly)
- [Sketchfab — car-door-open collection](https://sketchfab.com/hamzamu/collections/car-door-open-e8bc2760029c44debac61001bbc4a2a7)
- [Sketchfab — Cars & Vehicles category](https://sketchfab.com/categories/cars-vehicles)
- [Sketchfab — open-door tag](https://sketchfab.com/tags/open-door)
- [Sketchfab — Rigged Car Mustang 1965](https://sketchfab.com/3d-models/car-3d-model-with-rigging-tools-3d-animations-3f21085a795f4b51ac9ceb6f1fd106f2)
- [BlenderSwap — 3D low poly car (103 models)](https://blendswap.com/3d/low-poly-car)
- [InnerScene — Low-poly City Car (CC0 GLB)](https://www.innerscene.com/tools/library/3d-parts/low-poly-city-car-6f062e21)
- [Low-poly CAR asset — bukkbeek (itch.io, free)](https://bukkbeek.itch.io/low-poly-car-asset-free-download)

Horror / zombie references
- [Sketchfab — Zombie Monster Walk](https://sketchfab.com/3d-models/zombie-monster-walk-a271cc8970384f5b807a73fb7d1fe09e)
- [Sketchfab — Walking zombie (Mixamo animations)](https://sketchfab.com/3d-models/walking-zombie-d276d9dfa25644beabfe2efcc4e9eb06)
- [Sketchfab — Animated Zombie Characters Walking Dead Loop](https://sketchfab.com/3d-models/animated-zombie-characters-walking-dead-loop-8088449c35634de18cbf531c58544f26)
- [Sketchfab — Horror tag](https://sketchfab.com/tags/horror) · [Zombie tag](https://sketchfab.com/tags/zombie)
- [Sketchfab — glTF format support](https://sketchfab.com/features/gltf)
- [Explore Free Zombie Animations for 3D Characters (2026)](https://www.animationshopee.com/post/the-undead-unleashed-best-zombie-motion-capture-for-3d-projects-in-2026)
- [Zombie Animation Pack overview](https://mocaponline.com/blogs/mocap-news/zombie-animation-pack)

Godot engine
- [Retargeting 3D Skeletons — Godot Docs](https://docs.godotengine.org/en/4.4/tutorials/assets_pipeline/retargeting_3d_skeletons.html)
- [Importing 3D scenes — Godot Docs](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/index.html)
- [BoneMap class reference](https://docs.godotengine.org/en/stable/classes/class_bonemap.html)
- [SkeletonProfile class reference](https://docs.godotengine.org/en/stable/classes/class_skeletonprofile.html)
- [Mixamo animation retarget — Godot forum](https://forum.godotengine.org/t/mixamo-animation-retarget/137067)
- [Godot4-MixamoLibraries (BoneMap; libraries withdrawn over Adobe ToS 6.2.E)](https://github.com/jwelchgames/Godot4-MixamoLibraries)
- [MixaBridge — Godot Asset Library](https://godotassetlibrary.com/asset/SV3FDn/mixabridge)
- [Godot 4 — Make your own Mixamo animation libraries (video)](https://www.youtube.com/watch?v=cetPEHgmATA)
- [How to Use ANY 3D Animation in Godot 4 (video)](https://www.youtube.com/watch?v=Eo0QKDzJ4eo)
- [Mixamo Godot Animation Retargeting Tutorial (video)](https://www.youtube.com/watch?v=WpSPJ_OKadM)
- [Bringing Mixamo Animations to Life in Godot](https://9to5grind.dev/posts/bringing-mixamo-animations-to-life-in-godot)
- [Blender to Godot 4 Export Checklist](https://app.cinevva.com/guides/blender-to-godot-export-checklist)
- [Fix: Godot Skeletal Animation Import from Blender Breaks Bones](https://bugnet.io/blog/fix-godot-skeletal-animation-import-blender-breaks)
- [Mixamo animation tracks turning into generic 'Node' paths — r/godot (retargeting pitfall)](https://www.reddit.com/r/godot/comments/1rcsdfz/mixamo_animation_tracks_turning_into_generic_node/)
- [Root Motion rig from Blender calculated wrong in Godot — issue #77087](https://github.com/godotengine/godot/issues/77087)
- [Mixamo Rig — Blender extension](https://extensions.blender.org/add-ons/mixamo-rig/)

Auto-rigging alternatives
- [Reallusion ActorCore AccuRIG (free local auto-rig)](https://actorcore.reallusion.com/auto-rig)
- [Mixamo Alternative: Auto-Rig 3D Characters in the Browser (2026)](https://sorceress.games/blog/mixamo-alternative-auto-rig-3d-characters-in-the-browser)
- [The Best Auto Rig Mixamo Alternative Tools](https://www.tripo3d.ai/content/en/guide/the-best-auto-rig-mixamo-alternative-tools)

Textures (CC0, for light/material work)
- [ambientCG](https://ambientcg.com/) · [Poly Haven](https://polyhaven.com/)

---

*End of document. No production code was written during this pass. All internal-file claims were
verified against the binaries and scripts named; all external claims are linked to the vendor's own
page and were not independently re-tested.*
