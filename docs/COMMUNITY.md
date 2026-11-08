# THE UNCLE — Community Hub

Welcome. This page is the front door for everyone who wants to **make stuff
for** THE UNCLE — mods, translations, art, music, level scenarios, bug
reports, or just showing off a cool run.

If you're a player who just wants to install a community mod, scroll down
to [Where to share](#where-to-share) and [Installing a mod](#installing-a-mod).

---

## Table of contents

1. [Modding guide](#modding-guide)
2. [Where to share](#where-to-share)
3. [Mod showcase template](#mod-showcase-template)
4. [Bug report template](#bug-report-template)
5. [Translation contribution guide](#translation-contribution-guide)
6. [List of approved community mods](#list-of-approved-community-mods)

---

## Modding guide

THE UNCLE exposes a small but well-documented modding API. The full
reference is in [`mods/README.md`](../mods/README.md). The TL;DR:

- Copy `mods/template/` to `mods/<your_mod_id>/`.
- Edit `mod_config.cfg` (id, name, version, author).
- Edit `mod.gd` to hook any Game signal or register content.
- Drop JSON files into `tapes/`, `items/`, `scare_events/` — the mod
  loader picks them up automatically.
- Custom challenge modes and endings are `.tres` files. Generate them
  with the editor tools:
  - `scripts/tools/tape_creator.gd`
  - `scripts/tools/challenge_creator.gd`
  - `scripts/tools/ending_creator.gd`
- Launch the game. Your mod is loaded.

### What you can change

| Area                  | How                                              |
|-----------------------|--------------------------------------------------|
| New VHS tapes         | JSON in `tapes/`                                 |
| New inventory items   | JSON in `items/`                                 |
| New scare events      | JSON in `scare_events/` (or `register_scare_event`) |
| New challenge modes   | `.tres` from `challenge_creator.gd`              |
| New endings           | `.tres` from `ending_creator.gd`                  |
| Hook any Game event   | `Game.<signal>.connect(your_handler)`            |
| Add custom UI         | Pack scenes into `scenes/`, instance from mod.gd |

### What you **cannot** change (without forking)

- Core gameplay systems (Guest AI, tension model, save format).
- Vanilla endings A/B/C/D and their cinematics.
- The shipped tapes' canonical body text.

If you need to change those, fork the repo and ship your own build. We'd
love to know about it — open a discussion and we'll link it from the
[approved list](#list-of-approved-community-mods).

---

## Where to share

We host community content in three official channels. Pick whichever
fits your style:

- **GitHub Discussions → community-mods** — best for source-level mods,
  technical feedback, and review threads.
- **Discord → `#mods-and-translations`** — best for WIP, quick questions,
  and finding collaborators.
- **Mod portal (TBD)** — we're spinning up a curated mod portal. Stay
  tuned in `#mods-and-translations` for the launch announcement.

The Discord invite and GitHub repo URLs are pinned in the in-game
**SETTINGS → COMMUNITY** panel.

---

## Mod showcase template

Copy this into your mod's `README.md`. We surface it on the community
portal and in the in-game MODS panel.

```markdown
# <Your Mod Name>

> One-line elevator pitch (max 120 chars).

## What it does

2–4 sentences. What does the player get? What does it change?

## Screenshots / clips

(Optional but encouraged — attach 1–3 images and a short clip link.)

## Compatibility

- Game version: 1.x.x
- NG+ compatible: yes / no
- Challenge mode compatible: yes / no
- Conflicts with: <other mod ids, if known>

## Installation

1. Drop the folder into `mods/` (or `user://mods/`).
2. Launch the game. The mod appears in the MODS panel.

## Credits

- Author(s): <names>
- Audio: <if you used any third-party audio, credit here>
- License: <MIT / CC-BY / etc.>

## Source

<github repo or zip>
```

---

## Bug report template

Use this when filing a bug — game-breaking or not. The clearer the report,
the faster we can fix it.

```markdown
## Summary

<One sentence: what's broken?>

## Reproduction

1. Start a fresh run.
2. <step 2>
3. <step 3>
4. <observed vs expected>

## Game version

- Build: <1.0.0>
- Platform: <Windows / macOS / Linux / Android>
- Save state: <fresh / mid-run / specific slot>

## Mods installed

<List mods or "none">

## Logs

<Paste from `user://logs/latest.log` if relevant>

## Screenshots / video

<Attach or link>
```

---

## Translation contribution guide

THE UNCLE ships with English strings in `locales/en.json`. To add a new
locale:

1. Copy `locales/en.json` to `locales/<your_locale>.json`. Locale codes use
   BCP-47 style (`de`, `fr`, `es`, `pt-BR`, `ja`, ...).
2. Translate every `value` field. Keep the `key` field identical.
3. Don't translate:
   - `id` fields (used as keys)
   - file paths in `audio`/`icon` fields
   - placeholder tags like `{player}` — only translate the surrounding
     text.
4. Run the game's locale smoke test (instructions in
   `CONTRIBUTING.md`). The smoke test fails if any key is missing.
5. Open a PR titled `i18n: add <locale>`.

### Things to keep consistent across locales

- **Tense and tone.** The game is written in a clipped, present-tense
  voice. Match that.
- **Tape body text.** Tapes are the most-translated text in the game —
  prefer literal meaning over poetic re-rendering.
- **Names.** Don't translate proper nouns (Ravi, Aarav, The Guest).
- **Length.** German and French strings tend to be longer than English.
  The UI has 8 px padding around most labels; test before you commit.

---

## Installing a mod

1. Download the mod (folder or zip).
2. Extract it so you have a folder named after the mod id:
   ```
   mods/
     my_mod/
       mod.gd
       mod_config.cfg
       ...
   ```
3. Drop that folder into:
   - `mods/` — inside your game install (overwrites on next update!), OR
   - `user://mods/` — *recommended*. On Windows this is
     `%APPDATA%/Godot/app_userdata/The Uncle/mods/`. The game loads
     `user://mods` first, so you can override shipped mods without
     touching the install.
4. Launch the game. The mod appears in the in-game MODS panel.

To **uninstall**, just delete the mod folder.

---

## Discord bot integration (analytics export)

We don't ship a Discord bot. Instead, the in-game analytics export can be
pointed at any Discord-compatible webhook URL — set the URL in
`SETTINGS → COMMUNITY → DISCORD WEBHOOK URL` and the game will POST an
analytics payload to it whenever you choose **Export to Discord** from
the COMMUNITY menu.

The bot is yours. We send the data; your bot/relay decides what to do
with it.

### Expected payload format

The export is a single POST with `Content-Type: application/json` and
the following JSON body:

```json
{
  "schema": "the-uncle/analytics/1",
  "version": "1.0.0",
  "build": "release",
  "player_id": "anon-7f3c2a1e",
  "session": {
    "started_at": "2026-09-03T01:14:22Z",
    "duration_seconds": 2734,
    "ended_at": "2026-09-03T02:00:00Z"
  },
  "runs": [
    {
      "ending": "A",
      "duration_seconds": 2415,
      "tapes_found": 8,
      "items_found": 5,
      "catches": 1,
      "challenge_mode": "none",
      "ng_level": 0
    }
  ],
  "settings": {
    "locale": "en",
    "accessibility_flags": []
  }
}
```

| Field                | Type     | Notes                                     |
|----------------------|----------|-------------------------------------------|
| `schema`             | string   | Bump on breaking changes.                 |
| `version`            | string   | Game version that produced the export.    |
| `build`              | string   | `release`, `dev`, etc.                    |
| `player_id`          | string   | Anonymous per-install identifier.         |
| `session.duration_seconds` | int | Whole-session wall-clock time.            |
| `runs[]`             | array    | One entry per completed run.              |
| `runs[].ending`      | string   | A / B / C / D / E / ...                   |
| `runs[].challenge_mode` | string | none / hard / speedrun / permadeath / no_hide / daily |
| `runs[].ng_level`    | int      | 0 for the first playthrough.             |

### Rate limits

- One POST per export. We **never** retry. If your bot is down, the
  payload is dropped silently — re-export from the menu when it's back.
- We rate-limit player-triggered exports to 1 per 5 minutes.

### Privacy

- No names, no IPs, no telemetry beyond the schema above.
- `player_id` is a random per-install UUID stored locally. Delete
  `user://analytics_id.cfg` to reset it.
- Disable analytics entirely in `SETTINGS → PRIVACY → ANALYTICS OFF`.

### Recommended webhook setup

1. Create a webhook in your server's settings (`#community-mods` works
   well).
2. In-game: `SETTINGS → COMMUNITY → DISCORD WEBHOOK URL` → paste it.
3. Use Discord → Settings → Integrations → Webhooks → "Copy Webhook URL".
4. The game stores it in `user://community.cfg`, alongside your locale
   and accessibility flags.

The export only fires if the webhook URL is set. If you don't set one,
the export menu option is hidden.

---

## List of approved community mods

> **Status: empty.** We open this list at launch. If you've published a
> mod that meets the showcase template and the modding API, open a PR
> titled `mod-latest: add <your mod>` and we'll review it.

| Mod name              | Author        | Link                            | Status     |
|-----------------------|---------------|---------------------------------|------------|
| _your mod here_       | _your handle_ | _repo or release URL_           | _pending_  |

Maintainers: append rows in PRs; keep the table sorted alphabetically by
mod name. Reject with a comment if the mod breaks any of the "what you
cannot change" rules above.

---

## Code of conduct

Be kind. Spoilers go behind tags. If you wouldn't say it to a stranger
on the bus, don't say it here. Mods that mock or harass other players
will be removed from the approved list.

Questions? Open a discussion or DM a maintainer on Discord.