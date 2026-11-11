# Uncle Ravi animation pipeline — root cause, fix, and verification

Prepared in the isolated worktree `feature/asset-animation-pipeline`.
Nothing here was merged, cherry-picked, or written into the main project tree at
`G:\Games For Playstore\the-uncle`. **Gemini integrates; this package only hands over.**

Produced by: Qoder agent (session model as configured; the brief's "Qwen3.8-Max / XHigh"
label was not observable from inside this session, so it is not asserted here).

---

## 1. Bottom line

`guest_idle.glb`, `guest_walk.glb`, `guest_chase.glb` and `guest_grab.glb` are broken for
**two independent reasons**, and fixing only the first one still leaves a visibly wrong
character.

| # | Defect | Effect in engine | Status |
|---|--------|------------------|--------|
| A | Centimetre animation channels reinterpreted as metres | Character is thrown 12–436 m away from the room; below the floor | **fixed + verified** |
| B | Source clips authored against a T-pose rig, target rig rests in A-pose facing a different direction | Both arms stuck straight out forward — a permanent "embrace/zombie" pose | **fixed + verified** |

Defect B is the one that matters most for review, because a unit-only fix (which is what
`process_and_export_assets.py` would need, and what my first iteration did) passes every
numeric gate and still looks wrong on screen. It was only caught by rendering.

---

## 2. Defect A — the unit-space mismatch

Measured, not inferred:

| | armature object scale | Hips rest head | 
|---|---|---|
| Mixamo FBX (`Standard_Walk.fbx`) | `0.01` | `Y = 99.7919` (cm) |
| Library rig (`Character_01.fbx`) | `1.0` | `Y = 1.013039` (m) |

`process_and_export_assets.py` section 3 does:

```python
anim_action = source_arm.animation_data.action
anim_action.name = item["clip_name"]
target_arm.animation_data.action = anim_action   # no unit conversion
```

Rotation and scale channels are unitless and survive. **Location channels do not.** Blender
confirmed the shipped GLB channels are numerically identical to the source FBX channels
(`guest_walk` max `174.8197` in both; `guest_chase` `418.0601` vs `418.0602`), so the
centimetre values were written straight through into a metre-scale rig.

Godot 4.7.2 world-space measurement of the **shipped** files (`_asset_lab/godot_probe`,
frame-ticking `BoneAttachment3D`, 16 samples per clip):

| clip | hips horizontal drift | hips height range | verdict |
|---|---|---|---|
| guest_idle | 12.18 m | −2.674 … −0.220 m | FAIL |
| guest_walk | 159.50 m | −5.177 … 0.108 m | FAIL |
| guest_chase | 436.47 m | −88.323 … −8.476 m | FAIL |
| guest_grab | 2.50 m | −0.200 … 0.225 m | FAIL |

Negative height means the hips are under the floor. All four are only correct at t=0, which
matches `Master Prompt.md:27` ("animation data may exist but is not properly attached … or
visible in actual gameplay").

---

## 3. Defect B — the rigs do not share a rest pose

`_asset_lab/reports/rest_compare_running.json` compares rest orientations of the 33 shared
bones. **All 33 differ**, and by how much is the story:

| bone group | max orientation delta | reading |
|---|---|---|
| Hips, Neck, Head | 0.00009 | effectively identical |
| Spine / Spine1 / Spine2 | 0.140 | ~8° |
| LeftArm / RightArm | 1.234 / 1.133 | ~70° |
| LeftForeArm / RightForeArm | 1.158 / 1.369 | ~75° |
| LeftHand / RightHand | 1.142 / 1.415 | ~85° |
| LeftFoot / RightFoot | 1.317 / 0.950 | ~65° |
| Toes, Index fingers | 0.92 – 1.36 | large |

The geometry behind those numbers:

- source `LeftArm`: head `(0.188, 1.436, −0.062)` → tail `(0.462, 1.436, −0.062)` — extends
  laterally at constant height ⇒ **T-pose**
- target `LeftArm`: head `(−0.077, 1.388, −0.164)` → tail `(−0.045, 1.138, −0.228)` — extends
  downward ⇒ **A-pose**
- source legs spread along X, target legs spread along Z ⇒ the two rigs also face different
  directions

So copying channels is not a retarget. The reduced 33-joint rig is the same *topology* as
Mixamo's but a different *rest pose*.

### The fix

World-space constraints + a visual bake, which lets Blender solve the rest-pose delta
instead of us hand-computing it:

- `COPY_ROTATION` (`owner_space=WORLD`, `target_space=WORLD`, `mix_mode=REPLACE`) on every
  one of the 33 shared bones — rotation-only on limbs preserves the target's proportions
- `COPY_LOCATION` on the root only, so root motion transfers in metres
- `bpy.ops.nla.bake(..., visual_keying=True, clear_constraints=True, bake_types={'POSE'})`

Before baking, the source armature is normalised with `transform_apply(scale=True)`. Note
the measured gotcha: **that rescales the rest data (hips 99.79 → 0.998) but leaves action
fcurves untouched** (`_asset_lab/reports/api_probe.json`), so the location channels still
have to be multiplied by the unit factor by hand.

### Proof the retarget is exact

`_asset_lab/reports/retarget_walk.json`:

- Hips world position matches the source **exactly** — `0.0000 m` difference at every sampled
  frame
- Bone orientation agreement — `0.0 rad` max error on Hips, Head, LeftHand, RightHand,
  LeftFoot, LeftArm, LeftForeArm
- Limb *endpoints* differ by 0.10–0.14 m, which is correct and expected: rotation-only
  retargeting keeps the target's own bone lengths

### Proof it is right on screen

Rendered stills in `_asset_lab/godot_probe/shots/` (isolated project, GL Compatibility):

| image | what it shows |
|---|---|
| `naive_walk_t036.png` | unit-fix only — arms extended straight out in front of the chest |
| `retarget_walk_t036.png` | constraint retarget — arms bent and hanging at the sides, normal stride |
| `retarget_grab_t200.png` | standing reach, anatomy coherent, feet on the floor |
| `retarget_chase_t100.png` | body nearly horizontal — see §5, this is the *source* clip |

Track counts did **not** regress: the retargeted GLBs import into Godot with 30–32 tracks
(the shipped ones have 31–61), because Blender's glTF exporter already drops constant
channels. Measured, not assumed — I expected ~99 and was wrong.

---

## 4. Corrected output — 11 GLBs ready for integration

All in `_asset_lab/output/`, all pass the container gate, all 33-joint `mixamorig:` rigs,
single skinned mesh, no `extensionsUsed`.

### Uncle Ravi — `_asset_lab/output/ravi_clips_retargeted/`

| file | sha256 (first 16) | bytes | source clip | hips drift | loop |
|---|---|---|---|---|---|
| `guest_idle.glb` | `e1e55e37698a7770` | 512292 | Breathing_Idle | 0.123 m | 9.97 s |
| `guest_walk.glb` | `f53825028c396c36` | 390168 | Standard_Walk | 0.063 m | 1.20 s |
| `guest_chase.glb` | `02a3a3b72a6a794d` | 406860 | Running | 0.703 m | 2.57 s |
| `guest_grab.glb` | `3d0e9535faf1754b` | 429704 | Reaching_Out | 0.020 m | 4.03 s |
| `guest_lurk.glb` | `eed26eacb0dcecb3` | 418636 | Zombie_Walk | 0.309 m | 4.07 s |
| `guest_attack.glb` | `4aeb37f016d0aafbe` | 438528 | Zombie_Attack | 0.163 m | 4.67 s |

`guest_lurk` and `guest_attack` are **new** — `Zombie_Walk.fbx` and `Zombie_Attack.fbx` are
committed in `assets/raw_animations/` but `process_and_export_assets.py`'s `anim_map` never
covered them. Two authored animations were simply left on the floor.

### Police officer — `_asset_lab/output/police_clips/`

| file | sha256 (first 16) | source rig |
|---|---|---|
| `police_idle.glb` | `c349ed7839e5979b` | `Character_17_Police.fbx` |
| `police_walk.glb` | `caa1ea3d9638ee68` | " |
| `police_lurk.glb` | `c08f9f5254a3e068` | " |
| `police_attack.glb` | `2dbc37d3569d94c0` | " |
| `police_grab.glb` | `f273c0d95f731efb` | " |

`Character_17_Police.fbx` carries the **same 33-bone `mixamorig:` rig** as Ravi, so the
pipeline runs unmodified — only `--target` and `--texture` change. That closes the police
animation gap: the game currently draws the officer as a procedural `CapsuleMesh`
(`story_quest_director.gd:965-979`, "SubInspectorFarhanAli"). The library also holds
`Character_18..22_Police.fbx`, 6 female police, firefighter and doctor variants, all on the
same rig, with matching textures in `02_Characters/Textures/`.

Evidence level for the police GLBs: **container-verified only** (33 joints, correct mesh,
drift within limit). They have not been rendered or run in Godot yet.

---

## 5. Unresolved issues — do not treat these as done

1. **`guest_chase` is unusable content.** `Running.fbx` is not a run cycle. In the source's
   *own* native playback the head drops from 1.509 m to **0.105 m** while travelling 1.9 m
   forward, then recovers — a dive/fall. Measured in
   `_asset_lab/reports/pose_running.json`, so this is authored, not a pipeline artefact.
   A real chase needs a new download; see §6.
2. **`02_Characters` has no licence file.** This pack is the source of Ravi *and* every
   police character. Across all 28 packs in `TheUncle_Assets` there are only 6 `.txt` files,
   none of them a licence for `02_Characters`. Verified separately: pack 18 (PSX UI) is
   **CC0 1.0 Universal** with a full `legalcode.txt`; packs 21 and 26 (3Dexter) have readmes
   but no licence; pack 07 (sodaraptor) is a PSX jewel-case model pack, not music, and states
   no licence. `docs/asset_provenance.csv` has only 3 rows (2 Google Fonts OFL 1.1, Kenney UI
   CC0). **The provenance of the main character art is unknown.**
3. **Mixamo's terms were not re-verified by me.** `HANDOFF/animation-sourcing.md:256-274`
   already states Adobe's position (free technology preview, no licence or royalty fees for
   unlimited commercial use, raw files not redistributable, not CC0, and the HuggingFace
   "Mixamo Animations and Characters" bulk dataset is therefore unsafe). I could not confirm
   this independently — `helpx.adobe.com/mixamo/help/mixamo-faq.html` returned **403** and the
   community FAQ page rendered as an empty category. Treat that section as *documented, not
   re-verified*. Do not pull from the HuggingFace dataset regardless.
4. **`arms_rig.glb` cannot use any of this.** It is a 52-bone Blender IK rig (`root`,
   `handIK.R/L`, `elbowIK.R/L`, `hand.R`), not `mixamorig:`. Mixamo clips are structurally
   inapplicable. Its 18 authored first-person clips (confirmed from the GLB JSON) are
   `finger_gun_broken/fire/fix/idle`, `grab.L/R`, `guard_draw/idle`, `jab.L/R`,
   `knife_draw/hit_01/hit_02/idle`, `push.L/R`, `relax`, `rest` — and are already the right
   answer for the viewmodel. It also uses `KHR_materials_specular`, which is unwanted for a
   PSX look.
5. **Both background research agents died on the credit limit** (4.69 M and 3.69 M subagent
   tokens, 0 findings returned). Phases 1, 4 and 5 were therefore done by me directly and are
   **incomplete**: no source was actually downloaded in this session. `quaternius.com`
   returned an ambiguous "© Quaternius / attribution required" summary that contradicts its
   well-known CC0 posture, so I am recording it as **unverified** rather than pick a claim.
6. **Four duplicate 289 KB `Character_01.png` extracts** (`guest_*_Character_01.png`) ship
   the same texture four times into the Android build. `Uncle_Ravi.fbx` is an unused static
   mesh carrying two duplicate 512×512 images. `door_open/close.glb` have zero runtime
   references — doors are tweened in code.

---

## 6. Exact manual actions required from the owner

1. **Mixamo download (needs a human Adobe login — I could not and did not fake it).**
   For the chase, export from `mixamo.com` with: *Format FBX for Binary (*.fbx)*,
   *Skin: With Skin*, *Frames Rate: 30*, *Keyframe Reduction: None*, **uncheck In Place**
   (the pipeline converts to in place itself, and keeping root motion preserves the option to
   use it). Suggested clip names to search: `Running`, `Fast Run`, `Run Forward`,
   `Injured Run`, `Sprint Start`. Verify by watching the export — reject anything where the
   torso goes horizontal.
2. **Decide the licence posture for `02_Characters`.** Either obtain written terms from the
   pack's author, or accept the existing art as "supplied art" per `AGENT_CONTRACT.md` and
   record that decision explicitly. This is a store-listing risk, not a code problem.
3. **Confirm whether acquired packs count as "supplied art"** under the "do not generate 3D
   assets" rule, before any new purchase or download.
4. **Re-confirm Mixamo terms from a browser session** (my fetches were blocked).

---

## 7. What Gemini has to do (integration is out of my scope)

The runtime grafts `AnimationLibrary` clips directly — there is **no AnimationTree, no
BoneMap and no SkeletonProfile anywhere in the project**, so nothing needs a retarget map in
Godot. Drop-in steps:

1. Replace the four `assets/animations/guest_*.glb` with the `ravi_clips_retargeted/` files
   and add `guest_lurk.glb` / `guest_attack.glb`. Do **not** rename anything; other systems
   reference these by path.
2. Re-run the import so the `.glb.import` sidecars regenerate. `.import`, `.uid` and
   `.godot/` are engine-owned and outside my remit.
3. Add the two new clip names to whatever table selects guest animations, and gate the
   procedural limb systems behind the clip system rather than deleting them —
   `HANDOFF/animation-sourcing.md` is right that the procedural work is authority-bearing.
4. Consider `police_*.glb` to replace the `CapsuleMesh` officer.
5. `main_menu.gd:438-450 _retarget_animation_tracks()` is defined but never called, and
   `IDLE_FBX` / `REACH_FBX` are declared but never loaded, which is why `"gesture_hall"`
   always falls back to procedural. Both are now unnecessary if the clips above are used.

---

## 8. Reproduce everything

```bash
B="C:/Program Files/Blender Foundation/Blender 5.2/blender.exe"   # 5.2.1 LTS
W="C:/Users/error/.qoder/worktrees/app/4a822d/the-uncle"

# 1. Ravi clips (unit fix + constraint retarget + in-place + self-verify)
"$B" --background --factory-startup --python "$W/_asset_lab/blender/mixamo_to_ravi.py" -- \
  --target "G:/Games For Playstore/TheUncle_Assets/02_Characters/Models/Rig/Male/Character_01.fbx" \
  --texture "$W/assets/characters/Character_01.png" \
  --out-dir "$W/_asset_lab/output/ravi_clips_retargeted" \
  --report "$W/_asset_lab/reports/retarget_report.json" --in-place --fps 30 \
  --clip guest_idle="$W/assets/raw_animations/Breathing_Idle.fbx" \
  --clip guest_walk="$W/assets/raw_animations/Standard_Walk.fbx" \
  --clip guest_grab="$W/assets/raw_animations/Reaching_Out.fbx" \
  --clip guest_lurk="$W/assets/raw_animations/Zombie_Walk.fbx" \
  --clip guest_attack="$W/assets/raw_animations/Zombie_Attack.fbx"

# 2. numerical verification in an ISOLATED Godot project (own .godot cache)
G="G:/Softwares/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
cd "$W/_asset_lab/godot_probe"
"$G" --headless --path . --import
"$G" --headless --path . res://probe_node.tscn --quit-after 3000

# 3. visual verification
"$G" --path . res://render_probe.tscn --quit-after 400    # writes shots/*.png
```

Scripts: `mixamo_to_ravi.py` (pipeline), `rig_audit.py`, `anim_probe.py`, `axes_probe.py`,
`rest_compare.py`, `pose_probe.py`, `api_probe.py`, `retarget_probe.py`.
Reports: `retarget_report.json`, `rest_compare_running.json`, `axes_walk.json`,
`pose_running.json`, `api_probe.json`, `retarget_walk.json`, `world_space_report.json`.

Two claims in this package are **corrections of my own earlier findings** and are recorded as
such: I first reported a "stray unskinned Icosphere" in the shipped GLBs (false — it is
injected by Blender's glTF *importer* and exists in no file), and I first gated verification
on absolute hips translation (also false — glTF translation channels are absolute and carry
the ~1.01 m rest offset, so that gate was measuring hip height, not drift). The gate now
measures deviation from rest, and it correctly **fails all four shipped files and passes all
eleven corrected ones**.
