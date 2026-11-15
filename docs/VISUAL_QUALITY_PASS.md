# Opening visual repairs — 15 November 2026

User-requested follow-up to the voice/horror pass. No commit. The renderer, project/export settings, scene files and bus layout were left with their existing owners.

## Findings and changes

| Finding | Change | Implementation |
|---|---|---|
| The transparent torch cone became visible again every frame | Stop creating/re-enabling the cylinder; retain the public lighting hook. Actual spot/spill lights and the renderer's fog provide illumination | `scripts/visual/light_artist.gd` |
| The torch passed through the wrist, several centimetres away from the curled fingers | Measure the knuckle axis and palm/finger loop, align the hold around the wrist, seat the barrel in that loop, and emit from the lens along the model's actual axis | `scripts/player/player_controller.gd` |
| Narrow, pinched shoulders after retargeting | A SkeletonModifier extends the clavicle/upper-arm offsets by 18%, preserving animated rotations, skin weights, face, clothing and UVs. Render-time measurement: about 0.330m → 0.389m. It runs before the captive grab IK | `scripts/characters/uncle_posture.gd`, `character_appearance.gd`, `scripts/ai/hunter_body.gd` |
| Dinner hands were hidden in the lap; moving them up exposed an upright mitten pose | Separate dinner arm pose at the measured tabletop height, with a hand orientation correction using this model's actual single index/mitten bone chain. Sofa/remote poses retain their separate configuration | `scripts/characters/dinner_pose.gd`, `scripts/systems/story_quest_director.gd` |
| Added dinner props were at y=1.14m, below the imported table top at about 1.53m | Serve rice and mutton salan on the three imported dishes plus Chachu's plate. Move the oversized bowl out of his sight line and replace the cereal-looking surface with salan | `scripts/props/dinner_serving.gd`, `story_quest_director.gd`, two small food textures |
| TV presenter was a faceless polygon silhouette | Generated fictional Pakistani presenter in a suit, four aligned mouth/blink frames, updated only when the feed is visible. Mouth timing follows the actual TV voice duration. No extra 3D scene/viewport | `scripts/fx/tv_news_screen.gd`, `assets/story_art/tv_anchor_atlas.png` |
| Versioned voice stems missed the warm/stern facial-expression sets | Strip the current `_n2` / `_v3` suffix before selecting the existing expression | `story_quest_director.gd` |
| A photo caption made Noor 21 at his father's funeral, although Noor is 22 and it was ten years ago | Correct caption to age 12. Clarify the personal phone note's English and retain the confirmed full signature. Add matching Urdu | `story_details.gd`, `phone_story.gd`, text in `station_opening.gd`, translation JSON |

No replacement character download was necessary: the existing skinned mesh could be repaired while preserving the game's character identity. The body remains deliberately low-poly; its hand mesh is a mitten-style PSX hand, not a five-finger high-detail rig.

## Generated artwork and prompts

Built-in `image_gen` was used, followed only by technical cropping/downsampling with ffmpeg. These are generated assets under the applicable [OpenAI terms](https://openai.com/policies/row-terms-of-use/), not CC0 photographs or a likeness commissioned from a real broadcaster. Original masters remain outside the game in `G:/Games For Playstore/TheUncle_Assets/`. Each packaged file is logged in ASSET_LICENSES.md and GAME_CREDITS.txt.

- `assets/story_art/tv_anchor_atlas.png`: 768×512, four 384×256 cells. Original: `news_anchor_atlas_master_20261115.png`.
- `assets/story_art/basmati_rice_tile.png`: 256×256, left food-atlas crop.
- `assets/story_art/mutton_salan_tile.png`: 256×256, right food-atlas crop. Original: `dinner_food_atlas_master_20261115.png`.

Presenter prompt:

> Use case: game asset, fictional Pakistani local TV news bulletin. Create a clean 2 by 2 animation sprite atlas, four equal rectangular cells in a perfect grid, no margins or dividers. Each cell is exactly the same locked-off waist-up studio shot of the SAME fictional Pakistani male TV newsreader aged about 40, neat short black hair, subtle moustache, dark navy suit, white collared shirt, muted burgundy tie, small lapel microphone, seated upright behind a simple dark studio desk. Straight-on TV camera, realistic broadcast photography, late-night sober news delivery, natural human face and anatomy, calm authoritative expression, softly blurred dark blue newsroom backdrop, restrained warm studio key light. Keep the eyes, head, shoulders, camera, desk and backdrop pixel-aligned and identical across all four cells; ONLY the mouth and eyelids vary: top-left mouth gently closed with eyes open, top-right a small natural open vowel while speaking with eyes open, bottom-left lips rounded slightly while speaking with eyes open, bottom-right mouth gently closed with eyes briefly closed in a natural blink. Person centered in each frame, complete hair and shoulders visible, hands resting together on the desk at bottom. Every cell same scale and framing. No text, no channel logos, no ticker, no border, no watermark. This is a fictional generic actor, not a likeness of any real broadcaster. Format wide overall image, ideally 1536x1024 total with each cell 768x512, suitable for downsampling into a low-resolution PSX horror game's CRT TV. Polished believable human, not an illustration or faceless silhouette.

Food prompt:

> Use case: game material texture atlas. Create a wide 2 by 1 atlas made of TWO equal square seamless food surface textures edge to edge, no borders or text. LEFT square: a dense continuous surface of freshly cooked Pakistani white basmati rice, individually recognizable long thin pale ivory grains lying naturally in many directions, subtle warm cream variation, tiny soft crevice shadows. The rice covers the entire square densely without gaps, no beans, no black pepper, no plate or bowl. RIGHT square: a continuous surface of dark reddish-brown Pakistani mutton salan gravy with small irregular cooked mutton pieces and sparse tiny green coriander leaves, appetizing oily highlights, no rice. Both squares are shot perfectly top-down, flat soft diffuse neutral illumination, photorealistic material detail with no directional cast shadows, no dishes, no table, no utensils, no hands, no lettering. Seamless tileable edges within each square. These are colour/albedo textures to map onto small low-poly rice mounds and a curry bowl in a PSX horror game. Two squares of equal width; total image aspect ratio 2:1.

## Integration and review

All changes are connected automatically. No director calls are required. `TvNewsScreen.speak_for(seconds: float)` is the new internal visual API, called by the existing dialogue playback path. Extra car recordings that do not yet have event hooks remain listed in the audio report.

The presenter uses simple timed mouth/blink frames, not phoneme-level lip sync or filmed video. Food uses low-resolution textures and low-poly geometry. These choices suit the existing PSX style and keep Android cost bounded.

The separate `tools/visual_quality_check.gd` / `.tscn` uses the existing harness without editing it. It captures standing/seated Chachu, actual seated dinner view, served food, TV feed, and lit/dark torch views. It records render-time shoulder span and hand measurements. Images are under `evidence/shots/vq_*`; test logs/results are under `evidence/voice_horror_checks/`.

Run one engine instance at a time, after checking the process list:

```
python tools/run_godot_check.py visual_1280 res://tools/visual_quality_check.tscn --method gl_compatibility --timeout 180 --evidence-dir evidence/voice_horror_checks --args visual_quality en
python tools/run_godot_check.py visual_wide_ur res://tools/visual_quality_check.tscn --method gl_compatibility --timeout 180 --evidence-dir evidence/voice_horror_checks --args visual_quality wide ur
python tools/run_godot_check.py visual_pc res://tools/visual_quality_check.tscn --method forward_plus --timeout 240 --evidence-dir evidence/voice_horror_checks --args visual_quality en
```

Measured result statuses are recorded in `docs/visual_quality_manifest_2026-11-15.json`. The Forward+ station renderer diagnostic is retained in the audio report. Physical Android play, final human pronunciation/acting approval, and a full-game visual acceptance pass remain separate from these targeted checks.
