# Gameplay action → animation mapping sheet

Companion to `HANDOFF/ravi-animation-pipeline.md` (which owns the root-cause and
verification evidence) and `HANDOFF/animation-sourcing.md` (which owns licensing policy and
the general sources catalogue). This file only answers: *for each gameplay action, what
should play, where does it come from, and what does it cost to get it onto Ravi's rig.*

Retarget cost legend — all skeletal clips now need the same one command
(`_asset_lab/blender/mixamo_to_ravi.py`), so "cost" means *whether a usable source exists at
all*:

- **done** — produced and container-verified this session
- **needs download** — no source in the repo or the local library; requires a human Mixamo
  login or a licensed pack
- **not skeletal** — should stay procedural / be authored another way

## Uncle Ravi / the Guest (33-joint `mixamorig:` rig, `Character_01.fbx`)

| Gameplay action | Recommended animation | Source | Licence | Retarget requirement | Status |
|---|---|---|---|---|---|
| idle / standing | `guest_idle` | `assets/raw_animations/Breathing_Idle.fbx` | Mixamo free-commercial (see §3 of animation-sourcing.md; **not re-verified**) | unit + world-space bake + in-place | **done** |
| walk | `guest_walk` | `Standard_Walk.fbx` | " | " | **done** |
| chase / sprint | `guest_chase` | `Running.fbx` | " | " | **needs download** — `Running.fbx` is a dive: source head drops 1.509 m → 0.105 m. File exists but is unusable |
| grab / reach / open door | `guest_grab` | `Reaching_Out.fbx` | " | " | **done** |
| slow shamble / stalking | `guest_lurk` | `Zombie_Walk.fbx` | " | " | **done — was never converted by the old script** |
| attack / strike | `guest_attack` | `Zombie_Attack.fbx` | " | " | **done — was never converted by the old script** |
| sit (dinner table, sofa) | — | none in repo or `TheUncle_Assets` | — | — | **needs download**: Mixamo `Sitting Down`, `Sit To Stand`, `Standing Idle` (chair) |
| stand up from sit | — | none | — | — | **needs download** |
| hide (under bed / in cupboard) | — | none | — | — | **needs download**: `Crawl`, `Rolling`, or author crouch; a hard-surface camera trick may be cheaper than a clip |
| search / rummage drawers | — | none | — | — | **needs download**: `Searching A Box`, `Pick Up`, `Kneel` |
| sleep / bed | — | none | — | — | **needs download**: `Sleep`, `Get Up From Ground` |
| door open / close (hands) | — | `assets/animations/door_open.glb`, `door_close.glb` exist but have **zero runtime references**; doors are tweened in code | — | not skeletal; either wire the clips or keep the tween | decision for Gemini |
| horror reaction / fear | — | none | — | — | **needs download**: `Falling Back`, `Injured Right`, `Dying`, `Scream` |
| key in lock | — | none | — | — | **needs download**: `Unlock`-type clip, or keep first-person arms (below) |
| eating / kitchen | — | none | — | — | **needs download**: `Eating`, `Drink`, `Chug`; or first-person arms only |

## Player first-person arms (52-bone IK rig, `arms_rig.glb`)

**Mixamo clips cannot be used on this rig.** It is `root` + `handIK.R/L` + `elbowIK.R/L` +
`hand.R` — not `mixamorig:` — so it is structurally incompatible, and it should stay that
way: it already carries 18 authored first-person clips, confirmed from the GLB JSON:

`finger_gun_broken`, `finger_gun_fire`, `finger_gun_fix`, `finger_gun_idle`, `grab.L`,
`grab.R`, `guard_draw`, `guard_idle`, `jab.L`, `jab.R`, `knife_draw`, `knife_hit_01`,
`knife_hit_02`, `knife_idle`, `push.L`, `push.R`, `relax`, `rest`

| Gameplay action | Recommended clip | Status |
|---|---|---|
| empty hand idle | `relax` or `rest` | authored, unused |
| grab object / open door | `grab.L` / `grab.R` | authored, unused |
| push (drawer, door) | `push.L` / `push.R` | authored, unused |
| hold/guard weapon | `guard_idle`, `guard_draw` | authored, unused |
| melee | `jab.L/R`, `knife_*` | authored, unused |
| point / gesture | `finger_gun_*` | authored, unused |

So the first-person animation gap is **not a content gap — it is a wiring gap.** Note
`arms_rig.glb` uses `KHR_materials_specular`, which should be dropped for a PSX look.

## Police officer (`Character_17_Police.fbx`, same 33-joint rig)

| Gameplay action | Recommended animation | Status |
|---|---|---|
| idle / walk / lurk / attack / grab | `police_idle`, `police_walk`, `police_lurk`, `police_attack`, `police_grab` | **done** (container-verified; not yet rendered or run in engine) |

Replaces the procedural `CapsuleMesh` at `story_quest_director.gd:965-979`. Also available on
the same rig with matching textures: `Character_18..22_Police.fbx`, 6 female police,
firefighter and doctor variants, `Character_Sheriff_N`.

## Rules that came out of the measurement

1. **Do not copy channels between these rigs.** All 33 shared bones differ in rest
   orientation (Hips/Neck/Head ≈ 0, arms ≈ 70–85°, feet ≈ 65°). Unit-corrected channel
   copying produces a walking figure with both arms stuck straight out in front — see
   `shots/naive_walk_t036.png`.
2. **Retarget with world-space constraints + visual bake.** That is now the pipeline, and it
   reproduces the source's Hips trajectory to 0.0000 m and bone orientations to 0.0 rad.
3. **Prefer real motion clips over procedurally rotating bones** — but keep the existing
   procedural limb systems and gate them behind the clip system rather than deleting them.
4. **Judge every new clip by eye.** `guest_chase` passed every numeric gate while being a
   dive. Only the rendered still caught it.
