# The Uncle — Multi-Agent Coordination Contract

This exists because **58 project files were modified within one 3-hour window** by different agents
and there is **no git** in this workspace. Without a protocol, agents silently overwrite each other.
Everything below is measured, not aspirational.

The paste-able prompt is the block between `## PROMPT START` and `## PROMPT END`.

---

## 1. Why a claim file, and what it actually guarantees

`.claims/claim.sh` is a working tool (verified on this box, 2026-11-06):

| Behaviour | Test result |
|---|---|
| Two agents claim the same path concurrently | **exactly one** `CLAIMED`, all others `HELD` (POSIX `noclobber` is atomic) |
| Claim held by someone else, < 15 min old | `exit 1`, refuse to edit |
| Same agent re-claims | `RENEWED`, timestamp bumped |
| Agent B releases Agent A's claim | `exit 2`, refused |
| Claim older than 15 min | `STALE-TAKEOVER`, `exit 4`, and the takeover is written into the file as an audit trail (`took_over_from`, `took_over_age_s`) |

**What it does NOT guarantee:** it cannot stop an agent that ignores it. That is why §3 adds an
independent mtime+hash check that catches an unclaimed-but-changed file anyway. A claim is courtesy;
the hash check is the actual safety net.

---

## 2. The collision hotspots (measured)

Four files are >200 KB and every lane touches them. They are where overwrites happen:

| File | Bytes | Rule |
|---|---|---|
| `scripts/systems/audio_manager.gd` | 310,462 | claim + surgical patch only |
| `scripts/systems/game_manager.gd` | 285,983 | claim + surgical patch only |
| `scripts/systems/dialogue_database.gd` | 243,606 | claim + surgical patch only |
| `scripts/systems/house_builder.gd` | 209,719 | claim + surgical patch only |
| `scripts/enemy/guest_ai.gd` | 133,036 | protected (see §5) |

A whole-file `Write` on any of these destroys another agent's edits, because you are writing from a
copy you read minutes ago. Patch, never rewrite.

## 3. Lanes

Pick one lane per agent. Stay in it. If you must cross, claim the other lane's file and say why.

| Lane | Owns |
|---|---|
| `audio-voice` | `scripts/systems/audio_manager.gd` (patch), `assets/audio/voice/custom/`, `scripts/ai/guest_vocalizer.gd` |
| `enemy-ai` | `scripts/enemy/guest_ai.gd`, `scripts/ai/*` |
| `house-build` | `scripts/systems/house_builder.gd`, `room_builder.gd`, `house_collision_builder.gd`, `scripts/props/*` |
| `interactables` | `scripts/interactables/*` (54 files) |
| `player-input` | `scripts/player/player_controller.gd`, `scripts/ui/accessibility.gd`, `scripts/ui/tutorial_overlay.gd` |
| `visual-fx` | `scripts/visual/*` (15 files) |
| `ui` | `scripts/ui/*` |
| `story-lore` | `scripts/systems/dialogue_database.gd`, `story_quest_director.gd`, `scripts/lore/*`, `scripts/easter_eggs/*` |
| `systems-misc` | `scripts/systems/*` not listed above |
| `ops-perf` | `scripts/ops/*`, `scripts/tools/*`, `scripts/replay/*` |

---

## PROMPT START

You are one of several agents editing `G:\Games For Playstore\the-uncle` (Godot 4.7.2, GL
Compatibility, Android target) **at the same time as the others**. There is no git. Follow this
exactly; it is what keeps other people's work alive.

### 0. Declare yourself

Choose a stable id for the session (e.g. `qoder-sonus`, `glm-enemy`) and a lane from the table in
`AGENT_CONTRACT.md`. Every command below takes that id. Never use `anonymous`.

### 1. Claim before every single write — no exceptions

```bash
cd "G:/Games For Playstore/the-uncle"
bash .claims/claim.sh claim <rel/path> <your-id> "<one-line intent>"   # exit 0/4 = you may edit
bash .claims/claim.sh check <rel/path>                                  # peek, exit 3 = free
bash .claims/claim.sh release <rel/path> <your-id>                      # when finished
bash .claims/claim.sh list                                              # who holds what
```

`exit 1` means someone else holds it **and their claim is fresh**. Do not edit. Either work around
that file, or report the conflict in your handoff. `exit 4` means the claim was stale (>15 min) and
you took it over; the tool records who you took it from — mention that in your report.

### 2. Re-verify at the moment of writing, not at read time

A claim can be missed by another agent. Immediately before every write, confirm nobody moved the
file underneath you:

```bash
before=$(sha256sum "<rel/path>" | cut -d' ' -f1)   # capture this right after you read it
# ... compose your edit ...
after=$(sha256sum "<rel/path>" | cut -d' ' -f1)
[ "$before" = "$after" ] || echo "CHANGED UNDERNEATH ME — re-read and re-apply, do not write"
```

If it changed, re-read the file and re-derive your patch against the new content. Never "resolve" it
by writing your old copy back.

### 3. Patch, never rewrite

For any file over ~1,000 lines, and always for `audio_manager.gd` / `game_manager.gd` /
`dialogue_database.gd` / `house_builder.gd` / `guest_ai.gd`:

- Use anchor-based edits (`Edit` with a unique `old_string`, or Beckett `script_patch`).
- Never emit the whole file from memory. Never use `Write` on them.
- Keep edits additive and small. A 400-line refactor of a mega-file is somebody else's lost work.

### 4. Never create these collision magnets

- Do not "tidy", reformat, re-order, or re-wrap a file you do not own — diffs become unmergeable.
- Do not touch `.godot/`, `*.import`, `*.uid`, `*.trez`, or `assets/audio/**/*.tres`.
- Do not add a dependency, a plugin, or an autoload entry without saying so in your handoff.
- Only **one** Godot MCP addon stays enabled (`beckett`). Six others are installed and disabled;
  enabling a second risks duplicate `class_name` collisions and port fights.

### 5. Protected — read only, no exceptions

- `scripts/enemy/guest_ai.gd`, `scripts/ai/guest_vocalizer.gd`, `scripts/systems/audio_manager.gd`,
  `scripts/systems/game_manager.gd` are owned by the enemy/systems lanes. If your fix genuinely has
  to live in one of them, **write the requirement into your report instead of editing it.**
- Story assets: Tape 7 / Tape 8, `assets/audio/voice/tape_for_aarav.ogg`, `Note13_Backyard`, every
  `assets/audio/**/*.tres`, `for_aarav` legacy IDs, and enum integer values.
- Never rename or delete an asset another system may reference by path.

### 6. Art and licensing rules (hard)

- **Do not generate 3D assets.** Approved pipeline is: find a real reference image → analyse it
  (HUD, lighting, objects, composition) → document it → plan → implement, using only supplied art.
- Audio sources must be **CC0 or explicitly no-attribution-required**, and every drop-in records its
  source URL, licence text, download date, processing and sha256 in
  `assets/audio/voice/custom/PROVENANCE.md`. No copyrighted rips, and no ripping video from
  YouTube/other hosts for reference either — use the rights-holder's own page (e.g. itch.io media).

### 7. Runtime evidence, and how to share the one editor

A live Godot editor is exposed over HTTP by the `beckett` addon — see the Beckett prompt for the
full tool list. Rules specific to sharing it:

- Do **not** restart or close the editor, and do not enable/disable addons; another agent's session
  may depend on it. Ask the human instead.
- Assume you are not alone: `play_scene` / `stop_scene` are global. Before playing, run
  `get_play_state`; if a game is already running that you did not start, do not stop it — verify
  headlessly with `tests/` instead.
- Only one agent holds the editor at a time: claim `res://EDITOR_SESSION` (a virtual key) before a
  play/screenshot cycle and release it after.
- The editor holds open scenes in memory and `script_auto_reload` is **off**: files you write to disk
  are not in the editor until a human reloads. A *played* game reads disk, so `play_scene` sees your
  edits; `get_scene_tree` / `set_property` may not.

### 8. Verification before you claim anything is fixed

1. `validate_script` (or `--headless --script tests/your_test.gd`) on every file you touched.
2. A test that **fails before the change and passes after it**. Fixing blind is not allowed.
3. Anything about position/visibility needs a screenshot you actually looked at.
4. Anything about audio needs a decoded duration and a check that the loader really served your file.
5. Report **confirmed** and **not-run** separately. A parse pass is not a gameplay pass, and a
   headless pass is not a human keyboard test. Say which parts you did not prove.

Headless convention in this repo: `extends SceneTree`, `_init()` → `_run.call_deferred()`, print
`"<TAG>: PASS"`, `quit(0)` / `quit(1)`. Run it with
`"G:/Games For Playstore/Godot_v4.7.2-stable_win64.exe" --headless --path . --script tests/x.gd`.
Name your file `test_<lane>_<topic>.gd` so lanes do not collide.

### 9. Leave a handoff, in your own file only

Write to `HANDOFF/<your-id>.md` — **never** a shared or summary file, that is how work gets lost.
Include: lane; claims held and released; files touched with before/after sha256; what you proved,
what you did not; requirements you are handing to another lane; and any risk you noticed and did not
fix.

### 10. When two of you want the same file

Do not both edit. Whichever agent is not holding the claim writes the *intent and the exact patch*
into `HANDOFF/<your-id>.md` under a `## Requests to other lanes` heading and moves on. The holder
applies or declines it and notes that in their own handoff. Escalate to the human only if the two
requirements genuinely conflict.

## PROMPT END

---

## 4. Optional: make this enforceable for real

The claim protocol is advisory. `git init` would make overwrites *detectable and recoverable*, which
is the actual fix. It has not been run here because it changes tooling every other agent depends on.
`git` **is** installed (`/mingw64/bin/git`), and `.godot/` alone holds 2,543 imported blobs, so the
ignore file matters:

```bash
cd "G:/Games For Playstore/the-uncle"
git init -b main
printf '.godot/\n.beckett/\ncaptures/\n' > .gitignore
git add -A && git commit -m "baseline before multi-agent work"
```

`.beckett/` must stay ignored — it holds the live MCP port and token. After that, `git status` /
`git diff` replace sha256 spot-checks, and a collision becomes a merge conflict instead of silently
deleted work.

## 4b. Network facts on this box (measured, saves everyone an hour)

- itch.io is **not** blocked. The apparent 429s are cookie handling: use a desktop Chrome UA **plus a
  persistent cookie jar** (`curl -L -A "$UA" -b jar -c jar`) and listings, searches, and game pages
  all return 200. Three-segment tag combos (`/games/free/tag-x/tag-y`) do return 403.
- Hard-blocked, do not waste time: `freesound.org` (403 on both site and CDN preview), `pixabay.com`
  (403), `commons.wikimedia.org` (TLS reset). `upload.wikimedia.org` answers but paths are not
  discoverable without the blocked API.
- Working sources: `mixkit.co` + `assets.mixkit.co` (real 254 kbps files, no login, no watermark),
  `archive.org` `advancedsearch.php` (metadata only; its `collection:freesound` mirror is empty).

## 5. Known defects found while writing this (unowned, not fixed here)

- **All 15 `assets/audio/voice/*.ogg` files outside `custom/` are 0 bytes** (created 2026-09-03,
  before any agent in this session). `assets/audio/voice/custom/` now holds 3 real recordings; the
  rest are placeholders with `valid=false` import sidecars.
  Measured consequence: `ResourceLoader.exists()` returns **true** but `load()` returns **null** and
  emits `ERROR: Failed loading resource`. Any future code that guards with `exists()` alone will get
  a null and either crash or go silent.
  Current severity is low because nothing live consumes them: `dialogue_database.gd`'s `audio_path`
  field has no consumer outside that file, and the endings/music use `.tres` resources instead. They
  are still shipping dead weight in the export.
  Fix owner: `story-lore` + `audio-voice`. Decide per file: record it, or delete it, or point the
  dialogue at the procedural synth — but do not leave 15 silently-broken imports in the export.
- `door_face` and `threshold_wait` have **no call sites** in the code, so those two lines from the
  rendering sheet cannot be heard at all regardless of who records them.
