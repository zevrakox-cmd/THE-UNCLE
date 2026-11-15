# Captive-house escape (Granny-style loop, Resident Evil-style items)

Code: `scripts/systems/escape_house.gd` (loop), `escape_items.gd` (item database + models + recipes), `inventory.gd`,
`scripts/ui/inventory_menu.gd` (item screen), `item_sfx.gd` (interaction sounds). Hooked in `captive_chapter.gd`.
Test: `python tools/run_godot_check.py escape res://debug_tools/c1_harness.tscn --args escape` (layout, screenshots, combine,
gate, door, save capture). The full route (`--args full`) collects the three gate items from their random spots.

## Every new game
- A new random seed hides 11 items among ~32 spots on the ground floor + patio: open surfaces (tables, shelves; ~1/3)
  and searchable containers (the house's own chests / fridge / oven / wardrobes / boxes plus 12 extra boxes, low cabinets
  and sideboards from the supplied retro pack, set against walls where they cannot block a corridor). Most containers are
  empty. Searching makes noise (Game.emit_noise 0.4); prying boards is loud (0.85).
- No objective marker in the captive house. Objective: "Find a way out. Search everything. Stay quiet."
- Seed + what happened is saved in the captive checkpoint (`capture_state()["escape"]`), so Continue rebuilds the same layout.

## Exits
| Exit | Lock | Solutions |
|---|---|---|
| Patio gate | chain / padlock / seized winch bolt | bolt cutters + brass padlock key + wrench |
| Side door (west brick wall) | boards / lock | crowbar OR claw hammer, then iron key OR screwdriver (hinges) |

## Weapon
A random chest gets a real padlock (horror kit model); the small key opens it: shotgun + 1 shell. Gunpowder + empty shells
combine into 2 shells. Shells are LOADed from the item screen. A hit staggers him for 15 s (`gun_system.STAGGER_SECONDS`).

## Caught
3 catches = bad ending (unchanged). Each catch: he takes back the last item found and hides it somewhere new.

## Item screen
Tab / I / gamepad Y / touch BAG. Pauses the game. 10 slots with icons rendered from the real 3D models, the selected
item turning in 3D (drag to rotate), examine text, USE / EQUIP / LOAD, COMBINE (pick a second item).

## Known limits / next
- The abandoned house's stairs have no walkable collision, so the upper floor and basement are not used (the flood fill
  and `flood_all()` prove they do not connect). Adding stair ramps (like the main house) would open two more storeys.
- A third exit (the car beside the north wall, or the radio by the generator) can be added on the same pattern.
- Urdu: dynamic lines ("Still locked: a chain, ...") are composed in English; the fixed strings are in `data/i18n_ur.json`.
