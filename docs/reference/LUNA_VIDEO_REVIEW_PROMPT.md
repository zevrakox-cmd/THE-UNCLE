# Prompt to paste into a video-capable model (e.g. Luna 6) — reference review of the playthrough

Video: https://www.youtube.com/watch?v=xUTkSVHbmmo  (Chilla's Art "Stigmatized Property", Live Insaan playthrough, ~34 min)

Watch the whole video (use the model's native video input, not single frames). Return ONE Markdown document with exactly these sections, short and factual, timestamps as mm:ss. Paraphrase; do not copy dialogue or long text.

1. **Beat sheet** - table: time | location | what the player does | what the threat does | camera / lighting | sound (ambience, music, silence, stinger).
2. **Story** - plot in 10-15 lines, characters, the twist, how the ending is reached, every ending you can identify, the final 2 minutes beat by beat.
3. **Scares** - every scare/jump-scare: time, setup (how long calm before it, what warns the player), payoff, what happens after (aftermath / breathing room).
4. **Pacing** - average seconds between scares, longest calm stretch, where tension is built only with sound/silence.
5. **Visual language** - resolution/pixelation, palette, lighting sources, fog, camera behaviour, post effects, HUD/UI, how the ghost/monster is framed (distance, silhouette, motion).
6. **Audio language** - ambience layers, when music appears, use of silence, stingers, voice, loudness jumps (say clearly what you actually hear vs guess).
7. **Mechanics loop** - what the player repeatedly does, how objectives are shown, how hiding/escaping works.
8. **Top 15 reusable rules** - concrete, numbered, each one sentence, written as instructions for a developer making a similar Godot PSX horror game (no game-specific content to copy).

Save the answer as `docs/reference/stigmatized_property/LUNA_REVIEW.md` in the project.

---
## Which model (researched 2026-11-11)
- GPT-6 Luna and GPT-6.1 Sol: text + image input only, NO video (OpenAI model pages). Use them with frame sheets, or for writing the final rules file.
- Qwen3.8 Flash and Qwen3.8 Max (Qoder): text + image + VIDEO input (Alibaba Cloud/third-party docs). Max scored higher on vision benchmarks (Roboflow: 84% vs 70% for Flash); Flash is ~13x cheaper. Qwen3.8-Omni-Flash also handles audio.
- MiniMax M3 (Qoder): native text + image + video input (released 2026-06-01).
- OpenCode free models (Beam, Big Pickle, Flint 40B, Iceman, DeepSeek V4.1 Flash, GLM-5.3-Flash): vision/video support unverified - test first.
Recommended order: (1) Qwen3.8 Flash or MiniMax M3 with the YouTube video/file directly (cheap first pass); (2) Qwen3.8 Max only to redo sections that look wrong; (3) if a model cannot take video, give it contact sheets of 30 frames (6x5 grid, 1 frame/s, timestamp burned in), ~5 sheets per request, plus captions. Verify 5 random timestamps against the sheets; discard the output if 3+ are wrong.
