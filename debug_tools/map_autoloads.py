import re

autoloads = ["A11y", "Audio", "Challenge", "Game", "Leaderboard", "ModLoader", "NGPlus", "Night", "Perf", "ScareDiversity", "Tension"]
files = {
    "A11y": "scripts/ui/accessibility.gd",
    "Audio": "scripts/systems/audio_manager.gd",
    "Challenge": "scripts/systems/challenge_mode.gd",
    "Game": "scripts/systems/game_manager.gd",
    "Leaderboard": "scripts/systems/leaderboard.gd",
    "ModLoader": "scripts/systems/mod_loader.gd",
    "NGPlus": "scripts/systems/ng_plus.gd",
    "Night": "scripts/systems/night_clock.gd",
    "Perf": "scripts/systems/perf_monitor.gd",
    "ScareDiversity": "scripts/systems/scare_diversity.gd",
    "Tension": "scripts/systems/tension_manager.gd"
}

for name, relpath in sorted(files.items()):
    with open("G:/Games For Playstore/the-uncle/" + relpath, "r", encoding="utf-8", errors="ignore") as f:
        content = f.read()
    refs = set()
    for other in autoloads:
        if other != name and re.search(r"\b" + other + r"\b", content):
            refs.add(other)
    print(f"{name:15} -> {sorted(list(refs))}")
