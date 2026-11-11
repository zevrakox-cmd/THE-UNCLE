# Tasks to hand to ChatGPT (Plus/Pro) — copy each block, attach the file named in it

I (Claude) cannot judge native Urdu tone by ear, cannot generate artwork, and cannot watch videos. These are the jobs where ChatGPT
helps most. Bring the results back and I will wire them into the game.

## 1. Native-level Urdu proofreading  (attach: data/i18n_ur.json)
> You are a Pakistani Urdu editor for a horror game. The attached JSON has English-to-Urdu game text in three sections:
> "dialogue" (spoken lines: Chacha Nadeem, his nephew Aarav, a police sub-inspector, TV/radio news), "strings" (objectives, prompts,
> menus) and "speakers". Rewrite ONLY the Urdu values so they sound like casual, realistic Pakistani Urdu spoken at home (not Hindi,
> not stiff bookish Urdu, not Roman Urdu). Keep the meaning, keep %s / %d placeholders and [E]/[2] key hints exactly, keep line lengths
> similar (the lines are voiced and subtitled), keep the creepy-polite tone of Chacha. Return the full JSON with the same keys.
> Also list any word you changed and why, and flag anything that reads as Indian rather than Pakistani.

## 2. Pakistani setting pass  (attach: docs/STORY_V2.md)
> The story currently has Indian-sounding names/places (e.g. "Shanti Enclave", "ALL-INDIA NEWS BULLETIN", "Colony Patrol",
> "Briar Lane"). Suggest a consistent Pakistani setting (city, colony name, street, news channel, police unit, ranks) that keeps the
> same syllable counts where possible, and give a replacement table (English text -> new English text -> Urdu text).

## 3. Studio logo + key art  (image generation)
> a) A transparent-background logo for "LASHARY STUDIO": hand-cut stencil lettering, off-white, subtle film-grain, works on black.
> b) Main-menu key art, 1920x1080, PSX-era horror: a dark colony street at night, a two-storey brick house with one lit window, bare trees,
>    full moon, low-poly/pixelated, no text. c) Square game icon, 512x512, the same house window glowing.
Save as PNG; I will place them in assets/ui/ and use them on the splash/menu.

## 4. Reference research (no files)
> Write a concise design report on (1) Resident Evil 2 (2019) menu/pause/inventory presentation, sound design of menu clicks and the
> safe-room theme, (2) the first-run language/brightness/legal screens in modern horror games, (3) what Chilla's Art games do for
> menus, HUD, sound and jump-scare pacing, (4) the game "Clap Clap" (Nightmare Files) — which house asset it uses and its license
> terms. Give concrete, copyable ideas (timings, volumes, layouts), not generalities.

## 5. Urdu voice acting alternatives
> List licensed TTS or voice-actor options for natural Pakistani Urdu (Azure ur-PK voices with a commercial licence, ElevenLabs Urdu,
> local studios), with price ranges, and what is allowed in a commercial game. (The current voices are edge-tts placeholders.)
