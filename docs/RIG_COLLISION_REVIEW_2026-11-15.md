# Rig and collision review — 2026-11-15

Scope: static review of the reported Chachu and petrol-station attendant poses, early upstairs scare, kitchen-window escape, cellar padlock, and house window/closet collision. No Godot launch, import, or test was performed. No rig correction was made; none could be verified from source alone.

## Character rigs

- `scripts/characters/actor_acting.gd:179-192` currently defaults both hand twists to `0` and collarbone reset to `false`. The code comments record that an 80-degree counter-twist turned palms forward and resetting collarbones pinched the shoulders. `docs/NEXT_CHAT_HANDOFF.md` also records those as corrected settings. Do not restore the old twist or collarbone reset without a current pose check.
- Chachu's appearance path installs `scripts/characters/uncle_posture.gd` from `scripts/characters/character_appearance.gd:5-7`. The modifier offsets both upper-arm bones outward by 9% of the measured shoulder line (`uncle_posture.gd:15-34`), intended to restore shoulder span while retaining animated collarbones. The current report of malformed shoulders warrants checking this modifier on the current asset, but does not establish that the modifier is the cause.
- The station attendant is spawned with `Character_29.fbx` and its own texture at `scripts/cinematics/station_opening.gd:260-270`, but `scripts/characters/officer_actor.gd:95-108` assigns police-retargeted animation clips to whichever model is supplied. Attendant and police bind poses may differ; this is a plausible source of the attendant distortion, not a confirmed diagnosis. The same actor script also adds generic procedural acting and authored-posture offsets.

### Recommended visual repro

Capture Chachu and attendant separately in the same neutral idle and speech clips, from front and three-quarter views, with both hands visible and no camera roll. Compare the shoulder line in neutral idle versus walk/talk, and inspect palms/thumb orientation in neutral idle versus speech. For Chachu, compare with `UnclePosture` disabled and enabled; for the attendant, compare the same clip on Character_29 and the police model. Record the exact clip and angle before changing rig defaults. Risks: changing the shared acting script affects all actors; changing Chachu's modifier affects all uses of the Nadeem texture; changing the attendant's clip source can alter timing and root motion.

## Story timing and escape interactions

- `scripts/systems/story_quest_director.gd:3287-3290` currently triggers `_trigger_upstairs_startle()` from the upstairs position check while the stage is `OVEN_RETRIEVED`; `_trigger_upstairs_startle()` begins at line 2094 and immediately places Chachu and runs the scare. That occurs while climbing, before the later bedroom check around `z < -10`. Gate this beat on an explicit bedroom-door attempt and call it once from that event, as requested.
- `_on_interact_kitchen_window()` is at `story_quest_director.gd:2575` in the current checkout. It treats one interaction as success, disables the interactable, and tweens the player through the window. There is no retry counter or closed/open latch state. Add a 2–4 attempt counter; keep the window closed and player in place on failed pulls; only on release open the window and move the player through. Preserve the door/window collision state transition with the animation.

## Cellar padlock

The current `scripts/world/cellar_world.gd:174-199` contains a `RigidBody3D` drop with a collision shape, detached from the swinging door. This is the current in-progress fix and is owned by the root agent; it was not runtime-verified in this review. The floor collider is in the same cellar builder and uses world collision layer 1, which the drop body masks. Verify that the body settles visibly above the floor without bouncing through it, and that it does not remain stuck to the door as it swings.

## House collision

Static collision coverage remains unverified in play. `scripts/systems/house_collision_builder.gd:14-30` builds structural trimeshes for mesh names matching `STRUCT_PREFIXES`, and furniture AABBs only for `SOLID_PREFIXES` (which includes `wardrobe` and `cupboard` prefixes). `window` is not a dedicated solid prefix; the surrounding imported wall/frame mesh may still block the opening. Closet blocking depends on the imported wardrobe mesh name matching a solid prefix. Inspect the actual imported mesh names and test walking into/out of each relevant window and closet from both sides; do not infer coverage from the prefix lists alone.

## Validation and ownership

No code or scene was edited as part of this review. The current padlock and story-director edits in the shared workspace are root-owned in-progress work and were left untouched. No runtime result is claimed.
