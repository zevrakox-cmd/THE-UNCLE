# THE UNCLE — Agent roles (agreed 2026-11-12)

One owner per kind of work, so no two agents edit the same file and expensive usage goes where only that agent can work.

## Claude Code (Opus, high thinking) — engine and 3D, the work only it can do
- Everything that needs the Godot engine running: 3D scenes, lighting, materials, shaders, characters and poses,
  animation, cameras, physics, performance, the story director's game logic.
- Verification with the engine: screenshots, the route checker (`c1_harness -- full`), audio measurement.
- Final review of other agents' work before it counts as done.
- Owns: `scripts/` (except the files listed under Qoder), `scenes/`, `assets/shaders/`, `debug_tools/`, `project.godot`.

## Qoder (Qwen / its strongest models, ultimate mode) — everything that does not need the engine
- Research (references, CC0 assets, licences, design reviews from gameplay video), writing (story lines, Urdu,
  store text, docs, checklists), voice generation with the tools in `tools/` (keys only from environment variables).
- Isolated UI/script tasks Claude hands over with an explicit file list (e.g. `scripts/ui/mobile_controls.gd`,
  `scripts/ui/settings_menu.gd`, `scripts/ui/mobile/*`).
- Never runs Godot, never commits, never edits files outside its task's list. Ends every task with a short report at
  the bottom of `docs/NEXT_CHAT_HANDOFF.md`.
- Owns: `docs/` (except ROADMAP/IMPLEMENTATION_PLAN), `data/i18n_ur.json` (adds keys), `tools/` voice scripts, files
  named in its task.

## Other free models (OpenCode etc.) — read-only research
- Reviews and research that write one new file under `docs/`, nothing else.

## Developer (Mueed) — decisions and real play
- Playtests (PC and Android), approves every commit, owns accounts, keys and the store.

## How work is handed over
1. Claude writes the task as a prompt (goal, allowed files, rules, report line) and gives it to the developer.
2. The developer pastes it into Qoder and says "done" when it finishes.
3. Claude checks the result with the engine and wires anything that touches its own files.
