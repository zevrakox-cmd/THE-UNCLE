import os
path = 'scripts/enemy/guest_ai.gd'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# Replace the VARIANT_SCALE block
old = '''# Per-variant body scale. Crawler uses rotation, not scale; TALL_ONE is 1.25x
# so the head brushes the ceiling on sightlines.
const VARIANT_SCALE: Dictionary = {
	GuestVariant.WATCHER:  Vector3(1.1,  1.1,  1.1),
	GuestVariant.HIDER:    Vector3(0.85, 0.85, 0.85),
	GuestVariant.CRAWLER:  Vector3(0.95, 0.95, 0.95),
	GuestVariant.TALL_ONE: Vector3(1.25, 1.25, 1.25),
}'''
new = '''# Per-variant body scale. Crawler uses rotation, not scale; TALL_ONE is 1.25x
# so the head brushes the ceiling on sightlines. BRIDE is taller, CHILD is half.
const VARIANT_SCALE: Dictionary = {
	GuestVariant.WATCHER:  Vector3(1.1,  1.1,  1.1),
	GuestVariant.HIDER:    Vector3(0.85, 0.85, 0.85),
	GuestVariant.CRAWLER:  Vector3(0.95, 0.95, 0.95),
	GuestVariant.TALL_ONE: Vector3(1.25, 1.25, 1.25),
	GuestVariant.BRIDE:    Vector3(1.15, 1.15, 1.15),
	GuestVariant.OLD_MAN:  Vector3(1.0,  1.0,  1.0),
	GuestVariant.CHILD:    Vector3(0.5,  0.5,  0.5),
	GuestVariant.SOLDIER:  Vector3(1.05, 1.05, 1.05),
	GuestVariant.TWIN:     Vector3(1.0,  1.0,  1.0),
}'''
assert old in content, "old VARIANT_SCALE not found"
content = content.replace(old, new, 1)

# Replace the VARIANT_ROTATION_X block
old = '''# Per-variant body X-rotation (radians). Crawler lies horizontally and crawls.
const VARIANT_ROTATION_X: Dictionary = {
	GuestVariant.WATCHER:  0.0,
	GuestVariant.HIDER:    0.0,
	GuestVariant.CRAWLER:  PI / 2.0,
	GuestVariant.TALL_ONE: 0.0,
}'''
new = '''# Per-variant body X-rotation (radians). Crawler lies horizontally and crawls;
# OLD_MAN bends forward (hunched).
const VARIANT_ROTATION_X: Dictionary = {
	GuestVariant.WATCHER:  0.0,
	GuestVariant.HIDER:    0.0,
	GuestVariant.CRAWLER:  PI / 2.0,
	GuestVariant.TALL_ONE: 0.0,
	GuestVariant.BRIDE:    0.0,
	GuestVariant.OLD_MAN:  deg_to_rad(28.0),
	GuestVariant.CHILD:    0.0,
	GuestVariant.SOLDIER:  0.0,
	GuestVariant.TWIN:     0.0,
}'''
assert old in content, "old VARIANT_ROTATION_X not found"
content = content.replace(old, new, 1)

# Replace the VARIANT_TINT block
old = '''# Per-variant model tint (modulate). WATCHER is dark blue-grey, HIDER more
# saturated (warm red), CRAWLER sickly green, TALL_ONE pale cold blue.
const VARIANT_TINT: Dictionary = {
	GuestVariant.WATCHER:  Color(0.45, 0.45, 0.55, 1.0),
	GuestVariant.HIDER:    Color(1.0,  0.55, 0.55, 1.0),
	GuestVariant.CRAWLER:  Color(0.70, 0.85, 0.70, 1.0),
	GuestVariant.TALL_ONE: Color(0.85, 0.85, 0.95, 1.0),
}'''
new = '''# Per-variant model tint (modulate). WATCHER is dark blue-grey, HIDER more
# saturated (warm red), CRAWLER sickly green, TALL_ONE pale cold blue.
# BRIDE is cool ivory (white sari), OLD_MAN warm sepia, CHILD rosy, SOLDIER
# olive drab, TWIN pale lavender for the hallucination copy.
const VARIANT_TINT: Dictionary = {
	GuestVariant.WATCHER:  Color(0.45, 0.45, 0.55, 1.0),
	GuestVariant.HIDER:    Color(1.0,  0.55, 0.55, 1.0),
	GuestVariant.CRAWLER:  Color(0.70, 0.85, 0.70, 1.0),
	GuestVariant.TALL_ONE: Color(0.85, 0.85, 0.95, 1.0),
	GuestVariant.BRIDE:    Color(0.95, 0.97, 1.00, 1.0),
	GuestVariant.OLD_MAN:  Color(0.82, 0.74, 0.58, 1.0),
	GuestVariant.CHILD:    Color(1.0,  0.85, 0.82, 1.0),
	GuestVariant.SOLDIER:  Color(0.55, 0.62, 0.48, 1.0),
	GuestVariant.TWIN:     Color(0.88, 0.82, 0.95, 1.0),
}'''
assert old in content, "old VARIANT_TINT not found"
content = content.replace(old, new, 1)

# Replace VARIANT_PATROL_MULT and CHASE
old = '''const VARIANT_PATROL_MULT: Dictionary = {
	GuestVariant.WATCHER:  0.85,  # slower
	GuestVariant.HIDER:    1.0,   # normal
	GuestVariant.CRAWLER:  1.1,   # crawls fast but low
	GuestVariant.TALL_ONE: 0.95,  # tall + gangly, slightly slower
}
const VARIANT_CHASE_MULT: Dictionary = {
	GuestVariant.WATCHER:  0.9,
	GuestVariant.HIDER:    1.0,
	GuestVariant.CRAWLER:  1.15,
	GuestVariant.TALL_ONE: 1.05,  # long stride, slight chase bonus
}'''
new = '''const VARIANT_PATROL_MULT: Dictionary = {
	GuestVariant.WATCHER:  0.85,  # slower
	GuestVariant.HIDER:    1.0,   # normal
	GuestVariant.CRAWLER:  1.1,   # crawls fast but low
	GuestVariant.TALL_ONE: 0.95,  # tall + gangly, slightly slower
	GuestVariant.BRIDE:    0.92,  # graceful, measured steps
	GuestVariant.OLD_MAN:  0.75,  # cane-slow
	GuestVariant.CHILD:    1.25,  # quick skipping gait
	GuestVariant.SOLDIER:  1.05,  # marching cadence
	GuestVariant.TWIN:     1.0,   # normal pace
}
const VARIANT_CHASE_MULT: Dictionary = {
	GuestVariant.WATCHER:  0.9,
	GuestVariant.HIDER:    1.0,
	GuestVariant.CRAWLER:  1.15,
	GuestVariant.TALL_ONE: 1.05,  # long stride, slight chase bonus
	GuestVariant.BRIDE:    0.95,  # doesn't sprint, glides after you
	GuestVariant.OLD_MAN:  0.85,  # can't chase hard
	GuestVariant.CHILD:    1.30,  # skip-chase is terrifyingly fast
	GuestVariant.SOLDIER:  1.10,  # disciplined pursuit
	GuestVariant.TWIN:     1.05,  # one twin bookends the other
}'''
assert old in content, "old VARIANT_PATROL/CHASE not found"
content = content.replace(old, new, 1)

# Replace VARIANT_CATCH_LINES
old = '''const VARIANT_CATCH_LINES: Dictionary = {
	GuestVariant.WATCHER:  "I've been watching. You can run.",
	GuestVariant.HIDER:    "I was right behind you.",
	GuestVariant.CRAWLER:  "Down here. With you.",
	GuestVariant.TALL_ONE: "From up here, you look so small.",
}'''
new = '''const VARIANT_CATCH_LINES: Dictionary = {
	GuestVariant.WATCHER:  "I've been watching. You can run.",
	GuestVariant.HIDER:    "I was right behind you.",
	GuestVariant.CRAWLER:  "Down here. With you.",
	GuestVariant.TALL_ONE: "From up here, you look so small.",
	GuestVariant.BRIDE:    "He asked for you. Come.",
	GuestVariant.OLD_MAN:  "I told you not to come home.",
	GuestVariant.CHILD:    "Wanna play?",
	GuestVariant.SOLDIER:  "At ease.",
	GuestVariant.TWIN:     "Which one of us caught you?",
}'''
assert old in content, "old VARIANT_CATCH_LINES not found"
content = content.replace(old, new, 1)

# Replace VARIANT_VOCAL_ID
old = '''const VARIANT_VOCAL_ID: Dictionary = {
	GuestVariant.WATCHER:  "long_low_hum",
	GuestVariant.HIDER:    "tapping",
	GuestVariant.CRAWLER:  "different_song",
	GuestVariant.TALL_ONE: "low_moan",
}'''
new = '''const VARIANT_VOCAL_ID: Dictionary = {
	GuestVariant.WATCHER:  "long_low_hum",
	GuestVariant.HIDER:    "tapping",
	GuestVariant.CRAWLER:  "different_song",
	GuestVariant.TALL_ONE: "low_moan",
	GuestVariant.BRIDE:    "wedding_song",
	GuestVariant.OLD_MAN:  "dry_cough",
	GuestVariant.CHILD:    "nursery_rhyme",
	GuestVariant.SOLDIER:  "boot_click",
	GuestVariant.TWIN:     "double_whisper",
}'''
assert old in content, "old VARIANT_VOCAL_ID not found"
content = content.replace(old, new, 1)

# Replace the multiplier-constants block
old = '''const HIDER_VISIBLE_DURATION: float = 2.2
const CRAWLER_VIEW_DISTANCE_MULT: float = 0.85
# Tall One: extended hearing range (leans over doors, hears through walls).
const TALL_ONE_HEARING_MULT: float = 1.15'''
new = '''const HIDER_VISIBLE_DURATION: float = 2.2
const CRAWLER_VIEW_DISTANCE_MULT: float = 0.85
# Tall One: extended hearing range (leans over doors, hears through walls).
const TALL_ONE_HEARING_MULT: float = 1.15
# Old Man: shrunk hearing (deaf).
const OLD_MAN_HEARING_MULT: float = 0.75
# Bride: wide hearing (alert for any disruption of the house).
const BRIDE_HEARING_MULT: float = 1.10
# Soldier: standard hearing but extended view (trained, scans rooms).
const SOLDIER_VIEW_DISTANCE_MULT: float = 1.20
# Child: half view (short, sees the floor and the dark).
const CHILD_VIEW_DISTANCE_MULT: float = 0.80
# TWIN: wider view (two sets of eyes), one twin flickers.
const TWIN_VIEW_DISTANCE_MULT: float = 1.10'''
assert old in content, "old multiplier constants not found"
content = content.replace(old, new, 1)

# Replace VARIANT_NAMES block + add twin flicker + soldier salute state vars
old = '''# Hider visibility-flicker clock.
var _hider_flicker_timer: float = 0.0
var _hider_visible: bool = true

# Variant name lookup (used for save/load + log lines).
const VARIANT_NAMES: Dictionary = {
	GuestVariant.WATCHER:  "WATCHER",
	GuestVariant.HIDER:    "HIDER",
	GuestVariant.CRAWLER:  "CRAWLER",
	GuestVariant.TALL_ONE: "TALL_ONE",
}'''
new = '''# Hider visibility-flicker clock.
var _hider_flicker_timer: float = 0.0
var _hider_visible: bool = true

# TWIN flicker clock - when TWIN variant is active, the twin model
# flickers in/out of visibility on its own clock so the player can never
# be sure which twin is real. The real twin is the original _model; the
# hallucination twin is a sibling node under Visual (Twin).
var _twin_flicker_timer: float = 0.0
var _twin_visible: bool = true
const TWIN_FLICKER_DURATION: float = 1.7

# SOLDIER salute beat - a short Z-rotation snap when first sighting the
# player. Clock + duration so we only salute once per recognition event.
var _soldier_salute_timer: float = 0.0
const SOLDIER_SALUTE_DURATION: float = 0.6

# Variant name lookup (used for save/load + log lines).
const VARIANT_NAMES: Dictionary = {
	GuestVariant.WATCHER:  "WATCHER",
	GuestVariant.HIDER:    "HIDER",
	GuestVariant.CRAWLER:  "CRAWLER",
	GuestVariant.TALL_ONE: "TALL_ONE",
	GuestVariant.BRIDE:    "BRIDE",
	GuestVariant.OLD_MAN:  "OLD_MAN",
	GuestVariant.CHILD:    "CHILD",
	GuestVariant.SOLDIER:  "SOLDIER",
	GuestVariant.TWIN:     "TWIN",
}'''
assert old in content, "old VARIANT_NAMES block not found"
content = content.replace(old, new, 1)

# Write back atomically
tmp = path + '.tmp'
with open(tmp, 'w', encoding='utf-8') as f:
    f.write(content)
os.replace(tmp, path)
print('OK, file size:', os.path.getsize(path))