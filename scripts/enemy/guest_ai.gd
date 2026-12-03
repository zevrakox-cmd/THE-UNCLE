extends CharacterBody3D

## THE GUEST â€” the uncle's shape. Living, hunting presence.
##
## Architecture:
##   - State machine: DORMANT -> PATROL -> SEARCH -> CHASE -> (catch)
##   - Navigation: NavigationMesh baked at runtime from HouseCollision;
##     a NavigationAgent3D drives pathfinding. The Guest can navigate around
##     furniture, climb the stairwell, and use the basement hatch teleport.
##   - Behavior: scripts/ai/guest_behavior.gd adds investigation (spiral
##     search), patience (waiting outside hide spots), stalking (circling),
##     and learning (prefers last-used hide spot after 3+ catches).
##
## The Guest speaks exactly 3 lines total:
##   1. Catch line ("There you are. Dinner's getting cold.") â€” already.
##   2. Front-door line ("You left the door open, Arham.") â€” after idling
##      near the front door 60s, only if it hasn't been opened yet.
##   3. Bed line ("Shh. He's sleeping.") â€” when loudness > 0.7 AND we're
##      near Ravi's bed (existing logic).
##
## Catch memory (catches_per_run): the Guest *learns you* across a single run.
## Dialogue and behavior escalate so the house feels less random and more personal.
## Tier map:
##   * 1st  â€” carries you to your bedroom; whispers "There you are. Dinner's getting cold."
##   * 2nd  â€” carries you to the dining room, sits you in YOUR chair; silence.
##   * 3rd  â€” Ending B (loop). GameManager owns the cinematic.
##   * 4-5  â€” Guest is faster (+18%, +28% chase) and remembers your last hide spot.
##   * 6-9  â€” Guest speaks more often; starts using your name in 2nd-person lines.
##   * 10+  â€” Warm "Welcome home" on every catch. It knows you now.
## `catches_per_run` resets via reset_run_memory() â€” wired into Game.reset_run()
## so each new night starts fresh.

const GuestNavigation := preload("res://scripts/ai/guest_navigation.gd")
const GuestBehavior := preload("res://scripts/ai/guest_behavior.gd")
const GuestPersonality := preload("res://scripts/ai/guest_personality.gd")
# GuestVocalizer is loaded lazily at runtime so a parse error in
# guest_vocalizer.gd does not cascade into a compile failure here.
static var _GuestVocalizerScript: GDScript = null
static func _make_vocalizer(body: Node3D) -> Node:
	if _GuestVocalizerScript == null:
		var s: Resource = load("res://scripts/ai/guest_vocalizer.gd")
		if s is GDScript:
			_GuestVocalizerScript = s
	if _GuestVocalizerScript == null:
		return null
	return _GuestVocalizerScript.new(body)

enum State { DORMANT, PATROL, CHASE, SEARCH, ENCOUNTER }

# --- Guest variants -------------------------------------------------------------
## Each run picks one of nine Guest personas (the same man, remembered wrong
## at a different hour-mark of Arham's life). Grounded refit per the approved
## canon register (L01â€“L07): no supernatural bodies, no doppelgangers, no
## crawlers â€” the differences are scale-memory, a body pitch, a tint cast,
## pace, ambient vocal, and the catch line. The enum INTS are the save-format
## contract: never renumber them (save_guest_variant persists ints).
##
##   WATCHER   â€” "The Watcher." The doorway vigil. Slightly larger, patient.
##   HIDER     â€” "The Hider." The man ducking behind furniture. Smaller, still.
##   CRAWLER   â€” "The Sick Man." Post-hospital weeks: hunched 14Â°, slow, weak.
##   TALL_ONE  â€” "The Long Shadow." How he loomed over an eight-year-old.
##   BRIDE     â€” "The Mourned." Funeral-suit memory. Ivory, measured, hollow.
##   OLD_MAN   â€” "The Older Memory." Aged further than he ever got. Hunched.
##   CHILD     â€” "The Younger Man." Ravi when he still laughed. Quick gait.
##   SOLDIER   â€” "The Marcher." The duty-shaped man. Correct posture, salutes.
##   TWIN      â€” "The Twice-Seen." He was in two rooms at once of the corner
##              of the eye â€” a sight memory, not a second body.
enum GuestVariant { WATCHER, HIDER, CRAWLER, TALL_ONE, BRIDE, OLD_MAN, CHILD, SOLDIER, TWIN }

# Variant selection: 0 = random per run, 1 = based on day of week.
const VARIANT_SELECTION_RANDOM := 0
const VARIANT_SELECTION_DAY_OF_WEEK := 1
@export var variant_selection: int = VARIANT_SELECTION_RANDOM

# Per-variant body scale. Grounded refit: the Guest is always the same adult
# man â€” memory distortion bends him Â±12% at most (watching him "loom" when
# you were eight reads as 1.12x, never 1.25x; nobody shrinks to 0.5x).
const VARIANT_SCALE: Dictionary = {
	GuestVariant.WATCHER:  Vector3(1.08, 1.08, 1.08),  # doorway vigil, fills the frame
	GuestVariant.HIDER:    Vector3(0.94, 0.94, 0.94),  # folding himself smaller
	GuestVariant.CRAWLER:  Vector3(1.00, 1.00, 1.00),  # illness reads in posture, not size
	GuestVariant.TALL_ONE: Vector3(1.12, 1.12, 1.12),  # the childhood loom-memory
	GuestVariant.BRIDE:    Vector3(1.05, 1.05, 1.05),  # the suit made him taller
	GuestVariant.OLD_MAN:  Vector3(0.98, 0.98, 0.98),  # age has folded him
	GuestVariant.CHILD:    Vector3(0.92, 0.92, 0.92),  # younger, thinner
	GuestVariant.SOLDIER:  Vector3(1.03, 1.03, 1.03),  # squared shoulders
	GuestVariant.TWIN:     Vector3(1.00, 1.00, 1.00),  # exactly himself
}
# Per-variant model-root forward pitch (a stance, not a body-horror float).
# The 90-degree CRAWLER flop is retired â€” no un-animated horizontal man.
const VARIANT_ROTATION_X: Dictionary = {
	GuestVariant.WATCHER:  0.0,
	GuestVariant.HIDER:    0.0,
	GuestVariant.CRAWLER:  deg_to_rad(14.0),  # backend-hospital stoop
	GuestVariant.TALL_ONE: 0.0,
	GuestVariant.BRIDE:    0.0,
	GuestVariant.OLD_MAN:  deg_to_rad(18.0),  # bent, but the body still stands
	GuestVariant.CHILD:    0.0,
	GuestVariant.SOLDIER:  0.0,
	GuestVariant.TWIN:     0.0,
}
# Per-variant tint cast â€” a perception color, not a costume. These multiply
# into the model's material albedo at persona apply-time; all stay inside a
# believable room-lighting range (no pure red "HIDER" / sick green bodies).
const VARIANT_TINT: Dictionary = {
	GuestVariant.WATCHER:  Color(0.62, 0.62, 0.70, 1.0),  # cold doorframe blue
	GuestVariant.HIDER:    Color(0.82, 0.70, 0.62, 1.0),  # hunched warmth in shadow
	GuestVariant.CRAWLER:  Color(0.74, 0.80, 0.74, 1.0),  # hospital-days pallor
	GuestVariant.TALL_ONE: Color(0.78, 0.78, 0.88, 1.0),  # that high-ceiling chill
	GuestVariant.BRIDE:    Color(0.92, 0.93, 0.95, 1.0),  # the funeral suit
	GuestVariant.OLD_MAN:  Color(0.78, 0.72, 0.60, 1.0),  # sepia memory-warmth
	GuestVariant.CHILD:    Color(0.90, 0.84, 0.78, 1.0),  # lamp-lit skin of then
	GuestVariant.SOLDIER:  Color(0.68, 0.70, 0.62, 1.0),  # duty drab
	GuestVariant.TWIN:     Color(0.80, 0.76, 0.86, 1.0),  # one look with the other
}

# Per-variant speed multipliers applied to effective_patrol / chase speed.
const VARIANT_PATROL_MULT: Dictionary = {
	GuestVariant.WATCHER:  0.85,  # unhurried; he has all night
	GuestVariant.HIDER:    1.0,   # normal
	GuestVariant.CRAWLER:  0.80,  # the sick shuffle
	GuestVariant.TALL_ONE: 0.95,  # long stride, unhurried
	GuestVariant.BRIDE:    0.92,  # measured steps
	GuestVariant.OLD_MAN:  0.75,  # cane-slow
	GuestVariant.CHILD:    1.08,  # quick, lively stride
	GuestVariant.SOLDIER:  1.05,  # marching cadence
	GuestVariant.TWIN:     1.0,   # normal pace
}
const VARIANT_CHASE_MULT: Dictionary = {
	GuestVariant.WATCHER:  0.9,
	GuestVariant.HIDER:    1.0,
	GuestVariant.CRAWLER:  0.75,  # illness has withdrawn his sprint
	GuestVariant.TALL_ONE: 1.05,  # long stride, slight chase bonus
	GuestVariant.BRIDE:    0.95,  # doesn't sprint, glides after you
	GuestVariant.OLD_MAN:  0.85,  # can't chase hard
	GuestVariant.CHILD:    1.10,  # younger man, quick but not superhuman
	GuestVariant.SOLDIER:  1.10,  # disciplined pursuit
	GuestVariant.TWIN:     1.05,  # he is "everywhere you look" tonight
}

# Per-variant catch dialogue â€” chosen at run start with the persona.
const VARIANT_CATCH_LINES: Dictionary = {
	GuestVariant.WATCHER:  "I've been watching. You can run.",
	GuestVariant.HIDER:    "I was right behind you.",
	GuestVariant.CRAWLER:  "Down here. With you.",
	GuestVariant.TALL_ONE: "From up here, you look so small.",
	GuestVariant.BRIDE:    "He asked for you. Come.",
	GuestVariant.OLD_MAN:  "I told you not to come home.",
	GuestVariant.CHILD:    "Can I sit with you?",
	GuestVariant.SOLDIER:  "At ease.",
	GuestVariant.TWIN:     "One of us was always going to stay.",
}

# Per-variant ambient vocalization pin. Every id MUST exist in
# audio_manager's VOCAL_IDS set (the loader falls back to null otherwise,
# which plays nothing). Remapped to valid ids during the grounded refit.
const VARIANT_VOCAL_ID: Dictionary = {
	GuestVariant.WATCHER:  "long_low_hum",
	GuestVariant.HIDER:    "tapping",
	GuestVariant.CRAWLER:  "cough",
	GuestVariant.TALL_ONE: "sigh_long",
	GuestVariant.BRIDE:    "different_song",
	GuestVariant.OLD_MAN:  "mutter",
	GuestVariant.CHILD:    "hum_walk",
	GuestVariant.SOLDIER:  "tap",
	GuestVariant.TWIN:     "whisper_miss",
}

# Persona perception ranges (grounded). CRAWLER is now The Sick Man â€” his
# view is reduced (head bowed, watching the floor). The old "visibility
# flicker" (HIDER) and "hallucinated doppelganger" (TWIN) mechanics were
# REMOVED with the grounded refit; their consts/vars below are kept so the
# save format and any external readers keep parsing. Do not re-wire them.
const HIDER_VISIBLE_DURATION: float = 2.2
const CRAWLER_VIEW_DISTANCE_MULT: float = 0.85
# The Long Shadow: extended hearing range (leans over doors â€” you hear more
# of the house than the player thinks).
const TALL_ONE_HEARING_MULT: float = 1.15
# The Older Memory: shrunk hearing (deaf).
const OLD_MAN_HEARING_MULT: float = 0.75
# The Mourned: wide hearing (alert to any disruption of the house).
const BRIDE_HEARING_MULT: float = 1.10
# The Marcher: standard hearing but extended view (trained, scans rooms).
const SOLDIER_VIEW_DISTANCE_MULT: float = 1.20
# The Younger Man: half view (looking down at things the whole time).
const CHILD_VIEW_DISTANCE_MULT: float = 0.80
# The Twice-Seen: slightly wider view (you keep noticing him where you
# already looked).
const TWIN_VIEW_DISTANCE_MULT: float = 1.10

# Currently active variant for this run. Assigned on _ready, persisted.
var _variant: GuestVariant = GuestVariant.WATCHER
var _variant_assigned: bool = false

# Personality archetype (GuestPersonality.Archetype) is layered on top of the
# visual variants at _ready. The persona enum is owned by guest_personality.gd
# and resolved at runtime via GuestPersonality.assign_archetype(); we don't
# need a compile-time const here, so we deliberately avoid referencing
# GuestPersonality.Archetype.* (which fails to load on first pass).

# --- DEPRECATED with the grounded refit (kept for format compat only) ---------
# The old HIDER visibility flicker clock. No longer consumed by anything.
var _hider_flicker_timer: float = 0.0
var _hider_visible: bool = true

# The old TWIN hallucination-flicker clock. No twin model exists and none
# should be built: the Guest is one man. Kept only so external readers of
# these fields keep resolving.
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
}

# --- Encounter types ---------------------------------------------------------
## 8 unique scripted encounters that fire at Act 3+, max 1x per type per run.
## Each encounter is a short "scene" the Guest plays out: it walks to a target,
## plays a bespoke animation for a few seconds, and returns to DORMANT. These
## make every encounter with the Guest feel unique instead of identical
## patrol-to-chase loops.
enum EncounterType {
	CLOSET,      # approaches a closet, player inside holds breath
	BATHROOM,    # walks past bathroom, slows down, leaves
	WINDOW,      # looks out a window (player watches)
	RADIO,       # turns on the radio, static, turns it off
	PICTURE,     # looks at a picture frame, tilts head
	CHAIR,       # sits in the dining chair for 5s, gets up
	STAIRS,      # walks up/down the stairs (visible through door crack)
	DOOR,        # stands at the front door, doesn't open it, leaves
}

# Per-run tracking: which encounters have already played this run. The bit
# flag also prevents the same encounter from firing twice in one night.
var _encounters_fired_mask: int = 0
const _ENCOUNTER_BIT := {
	EncounterType.CLOSET: 1 << 0,
	EncounterType.BATHROOM: 1 << 1,
	EncounterType.WINDOW: 1 << 2,
	EncounterType.RADIO: 1 << 3,
	EncounterType.PICTURE: 1 << 4,
	EncounterType.CHAIR: 1 << 5,
	EncounterType.STAIRS: 1 << 6,
	EncounterType.DOOR: 1 << 7,
}

# Active encounter state â€” set when we transition into ENCOUNTER state.
var _active_encounter: int = -1  # EncounterType value, or -1 for none
var _encounter_target: Vector3 = Vector3.INF
var _encounter_target_node: Node3D = null
var _encounter_timer: float = 0.0
var _encounter_phase: int = 0  # sub-phase within an encounter script
var _encounter_started_at: float = 0.0

# Per-encounter tuning knobs (seconds). Kept short so encounters never overstay
# their welcome â€” the Guest is back to patrol within ~10s.
const ENC_CLOSET_DURATION: float = 6.0
const ENC_BATHROOM_DURATION: float = 5.5
const ENC_WINDOW_DURATION: float = 5.0
const ENC_RADIO_DURATION: float = 4.5
const ENC_PICTURE_DURATION: float = 4.5
const ENC_CHAIR_SIT_TIME: float = 5.0
const ENC_STAIRS_DURATION: float = 6.0
const ENC_DOOR_DURATION: float = 5.0

# Chance per tick to roll a new encounter while idle in Act 3+. Very low so
# encounters feel rare and earned.
const ENCOUNTER_ROLL_CHANCE: float = 0.004  # ~once every 250 ticks (4s)
const ENCOUNTER_MIN_IDLE: float = 8.0       # seconds idle before rolling

# How long the Guest must wait between encounters (so we don't fire two in
# rapid succession after a quick reset).
const ENCOUNTER_COOLDOWN: float = 45.0
var _encounter_last_fire_time: float = -10000.0

# Tracks how long the Guest has been continuously idle (DORMANT or in PATROL
# without an active navigation target). Used to gate encounter rolls so we
# don't trigger them mid-walk.
var _encounter_idle_clock: float = 0.0

# --- Hunt modes ---------------------------------------------------------------
## Hunt modes are escalating "modes" the Guest enters when the player has been
## careless. Each mode has its own timer (how long it persists), an aggression
## level (added to the personality module's aggression so existing checks pick
## it up), and a unique entry condition. Multiple modes can stack â€” the Guest
## gets more dangerous the more the player misbehaves.
enum HuntMode { NONE, DORMANT_HUNT, CORRIDOR_HUNT, HIDE_HUNT }

# Per-mode persistence timers (seconds before the mode auto-clears).
const HUNT_DORMANT_DURATION: float = 180.0   # room hunt: 3 minutes
const HUNT_CORRIDOR_DURATION: float = 120.0  # corridor sweep: 2 minutes
const HUNT_HIDE_DURATION: float = 90.0       # hide-spot sweep: 90 seconds

# Per-mode aggression boosts â€” fed into the personality module's aggression
# field so existing checks (curiosity, breaks_hiding_rules, etc.) react.
const HUNT_DORMANT_AGGRESSION: float = 0.25
const HUNT_CORRIDOR_AGGRESSION: float = 0.30
const HUNT_HIDE_AGGRESSION: float = 0.20

# Hunt-mode tracking â€” one slot per mode so they stack.
var _active_hunt_mode: HuntMode = HuntMode.NONE
var _hunt_dormant_timer: float = 0.0
var _hunt_corridor_timer: float = 0.0
var _hunt_hide_timer: float = 0.0

# DORMANT_HUNT state â€” the room (point) the player camped in, plus
# when we last entered the room (for cycling patrol targets).
var _hunt_dormant_room_center: Vector3 = Vector3.INF
var _hunt_dormant_visit_time: float = -10000.0

# CORRIDOR_HUNT state â€” queue of door positions to sweep, plus an index into
# the queue. We sweep them in order; on completion we re-queue and re-sweep
# until the timer expires.
var _hunt_corridor_targets: Array[Vector3] = []
var _hunt_corridor_index: int = 0

# HIDE_HUNT state â€” the noise origin (near a hide spot), the focus hide spot,
# and a list of nearby hide spots we'll patrol between.
var _hunt_hide_origin: Vector3 = Vector3.INF
var _hunt_hide_focus: Node3D = null
var _hunt_hide_targets: Array[Node3D] = []

# --- Player-stillness in a "room" (for DORMANT_HUNT) ---
## The Guest learns the room the player camps in: when the player stays within
## ROOM_STILL_RADIUS meters of a fixed point for ROOM_STILL_TIME seconds, the
## Guest flags that point as a camp and enters DORMANT_HUNT.
const ROOM_STILL_RADIUS: float = 3.0
const ROOM_STILL_TIME: float = 300.0  # 5 minutes â€” DORMANT_HUNT trigger
var _room_camp_anchor: Vector3 = Vector3.INF
var _room_camp_timer: float = 0.0

# --- CORRIDOR_HUNT trigger ----------------------------------------------------
## CORRIDOR_HUNT kicks in after the player has triggered this many noise
## events in a short window. Once it's running, the Guest sweeps between
## every door in the house.
const CORRIDOR_HUNT_NOISE_COUNT: int = 3
const CORRIDOR_HUNT_NOISE_WINDOW: float = 60.0  # 3 noises within 60s
var _recent_noise_times: Array[float] = []

# Story.md Â§5: "The Guest never enters your old bedroom." Arham's bedroom is
# his safe room; the Guest politely stays out. We enforce this with an AABB
# keep-out test that overrides every movement target the AI picks. NG+3 can
# disable this via the NGPlus bedroom_unsafe modifier â€” see ng_plus.gd.
# Coordinates match paranoid_events.gd's bedroom area check: x in [4..10],
# y > 3.0 (upstairs), z in [0..8] (the upstairs hallway + bedroom).
# C.3: the safe "childhood bedroom" is the real front bedroom (bed_03): x 3.0..7.4, z -3.9..0.6 on the 2nd floor,
# entered through a doorway at x ~5.8 on its north (-Z) wall (measured from collision cells). The old box
# (-4..0, -8..-4) was the west bedroom of the removed procedural layout.
const BEDROOM_MIN := Vector3(3.0, 3.0, -3.9)
const BEDROOM_MAX := Vector3(7.4, 6.5, 0.6)
const BEDROOM_THRESHOLD := Vector3(5.8, 3.97, -4.8)

# Friendly state-name table (passed into the vocalizer so it can pick the
# right sound category â€” weeping only in DORMANT, etc).
const STATE_NAMES := {
	State.DORMANT: "DORMANT",
	State.PATROL: "PATROL",
	State.CHASE: "CHASE",
	State.SEARCH: "SEARCH",
	State.ENCOUNTER: "ENCOUNTER",
}

@export_group("Movement")
@export var patrol_speed: float = 1.6
@export var chase_speed: float = 4.2   # slower than sprinting player (4.0 walk * 1.8)
@export var gravity: float = 12.0

@export_group("Senses")
@export var view_distance: float = 14.0
@export var view_angle_deg: float = 100.0
@export var hearing_radius: float = 18.0
@export var catch_distance: float = 1.7
# He can HEAR the player crouch â€” at close range the fabric on the floor or the
# scrape of knees on tile is unmistakable. Smaller than the global hearing
# radius so it feels like a personal/intimate signal, not a house-wide one.
@export var crouch_hearing_radius: float = 6.0
# He can HEAR the flashlight click. The mechanical click of a switch is louder
# in a silent house than most footsteps; treat it like a noise event with a
# moderate radius.
@export var flashlight_click_hearing_radius: float = 14.0
# He gets TIRED â€” after this many seconds with no contact (sight, sound,
# chase, catch) the Guest slows down. 10 minutes = 600 seconds.
const FATIGUE_THRESHOLD_SEC: float = 600.0
# Slowdown factor applied to patrol + chase speed when fatigued.
const FATIGUE_SPEED_MULT: float = 0.75   # retired by P1-10 (fatigue_speed_mult returns 1.0)
## [P1-10] seconds after a catch during which he will not start a new chase from sight (see _enter_chase)
const CATCH_MERCY_SEC: float = 10.0
# He can be DISTRACTED â€” thrown objects send a softer impulse than real
# "noise": the Guest walks to where the item landed but doesn't go into
# full chase mode. Cap the loudness so the existing noise path doesn't
# escalate it into a sprint.
const DISTRACT_LOUDNESS_CAP: float = 0.45
# Distraction timer â€” once a throw is heard, this is how long the Guest
# investigates the landing spot (instead of moving on to a hunt target).
const DISTRACT_INVESTIGATE_SEC: float = 12.0
# Distraction hearing radius â€” the Guest hears a thrown object over a wider
# area than footsteps (the object bounces/clatters). Wider than global
# hearing_radius, so throws work as a deliberate distraction mechanic.
@export var distraction_hearing_radius: float = 22.0

@export_group("Patrol")
## Leave empty to auto-wander around the spawn point.
@export var patrol_points: Array[Vector3] = []
@export var wander_radius: float = 10.0
@export var dormant_time: Vector2 = Vector2(8.0, 20.0)  # min/max seconds standing still

@export_group("Lines")
@export var line_catch: String = "There you are. Dinner's getting cold."
@export var line_front_door: String = "You left the door open, Noor."
@export var line_shh: String = "Shh. He's sleeping."

# Memory-tier lines. The Guest says one of these on the catch flash for tier >=
# MEMORY_SPEAKS_TIER. Lower tiers get line_catch ("There you areâ€¦"). 10th+
# unlocks the warm "Welcome home" line. Empty strings fall back to line_catch.
@export var line_catch_second: String = "..."                # silent beat â€” empty by design
@export var line_catch_warm: String = "Welcome home."

# --- Catch-memory system (per-run) ------------------------------------------
## Derived view of GuestBehavior's authoritative per-run catch count.
## Used by existing dialogue and movement tiers; never incremented here.
var catches_per_run: int = 0
var _catch_recovery_timer: Timer = null
var _catch_recovery_pending: bool = false

# Tier thresholds (catches at which a new tier kicks in).
const MEMORY_TIER_WARM := 10            # 10+: warm "Welcome home."
const MEMORY_TIER_NAMESPEAK := 6        # 6-9: front-door line uses your name twice
const MEMORY_TIER_VERBAL := 4           # 4-5: faster, remembers last hide
const CATCH_RECOVERY_SECONDS: float = 4.0
# Legacy catch-ending comments are not an executable threshold or trigger.

# Speed bumps applied on top of _speed_multiplier. Tier 4 = +18%, tier 5 = +28%.
# Higher tiers inherit the highest bump (the Guest doesn't get slower again).
const MEMORY_CHASE_BUMP_BY_COUNT := {
	4: 1.18,
	5: 1.28,
}

# Where to relocate the player on each catch (overtaken Game._respawn_player):
#   tier 1: respawn point = upstairs bedroom, sheet already turned down.
#   tier 2+: the dining chair (their chair).
# We override the respawn position from this side via Game.set_respawn_override()
# before Game.on_player_caught() fires its respawn tween.
var _respawn_override: Vector3 = Vector3.INF

var state: State = State.DORMANT
var _target_point: Vector3
var _state_timer: float = 6.0
var _dormant_facing: Vector3 = Vector3.FORWARD
var _gravity_vel: float = 0.0
var _last_shh_time: float = -10000.0  # Game-time of last shh, for 5-min gate
var _anim_time: float = 0.0  # Procedural animation clock for the model.

# Line #2 (front door) tracking
var _idle_near_front_door: float = 0.0
const FRONT_DOOR_LINE_IDLE_THRESHOLD := 60.0
const FRONT_DOOR_LINE_PROXIMITY := 4.5

# Sub-systems (initialized in _ready)
var _nav: GuestNavigation
var _behavior: GuestBehavior
var _personality: GuestPersonality
# _vocalizer is a Node (not strictly typed to GuestVocalizer) because the
# vocalizer script is loaded lazily; the strict preload would propagate
# parse errors from that file into a compile failure here.
var _vocalizer: Node = null

# Player stillness tracking â€” used to trigger weeping (dormant) and the
# "guest slows 20%" behavior.
var _last_player_pos: Vector3 = Vector3.INF
var _player_still_timer: float = 0.0
const PLAYER_STILL_THRESHOLD := 60.0  # seconds the player hasn't moved

# --- New Guest behaviors -------------------------------------------------------
# 1) Crouch-hearing: was the player crouching last tick? If so, alert.
var _player_was_crouching: bool = false
# 2) Flashlight-click hearing: was the flashlight on last tick? Flips alert.
var _player_flashlight_was_on: bool = false
# 3) Fatigue clock: seconds since the Guest last had any contact with the
#    player (sight, noise, chase, catch). When > FATIGUE_THRESHOLD_SEC the
#    Guest slows down via FATIGUE_SPEED_MULT.
var _seconds_since_contact: float = 0.0
# 4) Distraction: thrown-object landing spot to walk to (Vector3.INF = none)
#    and a countdown for how long we keep investigating it.
var _distract_target: Vector3 = Vector3.INF
var _distract_timer: float = 0.0
# 5) Silent door opening: gates whether door.gd will play a creak when the
#    Guest is the one opening the door. Per-request, Guest doors are silent.
var _silent_door_opens: bool = true

# --- Improvement-set #5: group coordination ------------------------------------
# When more than one Guest is alive (challenge mode, NG+ modifiers, scripted
# spawns), each Guest gets a numeric id so the lead Guest can assign flank
# targets to the others. The lead is whichever Guest has the lowest id and
# has a current target. Other Guests override their wander with the assigned
# flank target until the assignment expires.
var _guest_id: int = -1
var _group_assignment_expire: float = -10000.0
var _last_group_pick_time: float = -10000.0
const GROUP_ASSIGNMENT_LIFETIME: float = 15.0
const GROUP_PICK_INTERVAL: float = 3.0
const GROUP_FLANK_OFFSET: float = 5.0

# --- Behavior-variety behaviors (the uncle) ----------------------------------
# Five additional behaviors that make the Guest feel like a living presence
# rather than a single chase-AI loop. Each one is gated by its own timer +
# trigger condition so they fire rarely and feel earned, like the existing
# encounter system. They never override CHASE state â€” the Guest only
# performs these when DORMANT / PATROL / SEARCH.

# (1) Turn lights on / off. The Guest reaches the nearest active light switch
# and flips it. Houses darken and re-illuminate on their own â€” sometimes
# while the player is right outside the room. Uses the "light_switch" group.
const LIGHT_FLIP_MIN_INTERVAL: float = 35.0
const LIGHT_FLIP_PROXIMITY: float = 1.6
const LIGHT_FLIP_PLAYER_GUARD: float = 4.0
var _next_light_flip_time: float = -10000.0
var _lights_are_off: bool = false

# (2) Knock on walls. While patrolling, the Guest occasionally "taps" a wall
# three times (a procedurally timed series of creaks at the Guest's position).
# Implies someone is *right there*, on the other side. Cooldown so it stays
# rare and never overlaps with a chase.
const WALL_KNOCK_MIN_INTERVAL: float = 22.0
const WALL_KNOCK_PLAYER_PROXIMITY: float = 6.0
var _next_wall_knock_time: float = -10000.0

# (3) Whisper through closed doors. While in PATROL or DORMANT and standing
# within 1.5m of a CLOSED door, occasionally push a short whispered line via
# Game.show_message â€” delivered as if from the other side of the door.
const DOOR_WHISPER_MIN_INTERVAL: float = 30.0
const DOOR_WHISPER_PROXIMITY: float = 1.5
const DOOR_WHISPER_LINES: Array[String] = [
	"shh.",
	"i'm here.",
	"don't move.",
	"still here.",
	"where did you go.",
	"i can hear you.",
]
var _next_door_whisper_time: float = -10000.0

# (4) Write messages in steam on mirrors. While near a mirror (bathroom or
# grandma's) AND the player isn't in the bathroom, write a short breath-fog
# message on the mirror that fades after a few seconds. Implies the Guest
# was in the room moments ago. Implemented as a brief on-screen overlay via
# Game.show_message so it doesn't require any new scene-tree nodes.
const STEAM_WRITE_MIN_INTERVAL: float = 45.0
const STEAM_WRITE_PROXIMITY: float = 3.5
const STEAM_WRITE_LINES: Array[String] = [
	"i was here",
	"don't look",
	"behind you",
	"smile",
	"almost",
	"i see you",
	"come find me",
]
var _next_steam_write_time: float = -10000.0

# (5) Rearrange small objects. While patrolling, the Guest occasionally
# nudges a small interactable by ~0.45m so the player comes back to find
# something has moved. Targets pickup_item / coffee_cup / book / pillow /
# match / note groups â€” anything small enough that a person could slide
# across a table. Each object has a per-object cooldown so the same cup
# isn't nudged twice in one night.
const REARRANGE_MIN_INTERVAL: float = 28.0
const REARRANGE_PROXIMITY: float = 2.0
const REARRANGE_MAX_OFFSET: float = 0.45
var _next_rearrange_time: float = -10000.0
var _rearranged_objects: Dictionary = {}

# Recognition-freeze: when the Guest first sees the player after a long gap
# the body freezes for ~0.4s, then resumes.
var _freeze_until: float = 0.0
const FREEZE_DURATION := 0.4

# Door-test detection: when we approach a door we already know is closed.
# We periodically scan for the nearest door and check its is_open state.
var _last_door_check_time: float = -10000.0
const DOOR_CHECK_INTERVAL := 2.0
var _last_door_position: Vector3 = Vector3.INF

# Stalk / patience flags (tracked locally so we can sync with the behavior module)
var _stalking: bool = false
var _patience_for_player: bool = false
var _last_known_player_pos: Vector3 = Vector3.INF
var _search_started_at: float = 0.0

@onready var _visual: Node3D = $Visual
@onready var _head: Node3D = $Visual/Head
@onready var _model: Node3D = $Visual/Model

# --- Guest visual effects -----------------------------------------------------
## Five atmospheric visuals layered onto the Guest so they read as more
## "presence" than a plain rigged body. Each effect is created in code
## (no scene-tree edits required) so the .tscn stays small:
##   1. Eye glow   â€” faint red OmniLight3D on the head; activates Act 3+.
##   2. Trail      â€” periodic dark ground quads dropped as the Guest moves;
##                   fade & queue_free after a few seconds.
##   3. Wall shadow â€” a flat dark quad billboarded under the head that reads
##                   as a silhouette when the Guest is next to a wall.
##   4. Footprint  â€” small dark floor imprints left every step interval.
##   5. Breath     â€” soft puff quads in front of the mouth, only in cold
##                   rooms (basement / front porch / unheated wing).
## Each visual is owned by a single Node3D container so we can free all of
## them on reset_run_memory() without leaking.

const VISUAL_EYE_GLOW_COLOR := Color(0.85, 0.10, 0.08, 1.0)
const VISUAL_EYE_GLOW_ENERGY := 1.4
const VISUAL_TRAIL_INTERVAL := 0.22   # seconds between trail drops
const VISUAL_TRAIL_LIFETIME := 4.5    # seconds before trail quads fade out
const VISUAL_FOOTPRINT_INTERVAL := 0.55  # seconds between footprints
const VISUAL_FOOTPRINT_LIFETIME := 6.0   # seconds before footprints fade
const VISUAL_BREATH_INTERVAL_MIN := 3.5  # min seconds between puffs
const VISUAL_BREATH_INTERVAL_MAX := 6.5  # max seconds between puffs
const VISUAL_BREATH_COLD_Y_MAX := 0.6    # basement / porch threshold

var _eye_glow: OmniLight3D = null
var _wall_shadow: MeshInstance3D = null
var _trail_root: Node3D = null
var _footprint_root: Node3D = null
var _breath_root: Node3D = null
var _trail_timer: float = 0.0
var _footprint_timer: float = 0.0
var _breath_timer: float = 0.0
var _breath_next_interval: float = 5.0
var _visuals_ready: bool = false

# --- 5 Guest visual details (passive horror cues) ------------------------------
# Each detail has its own timer / state so it integrates with the existing
# physics_process tick. The cues are intentionally subtle: they happen whether
# the Guest is visible or not, so the player learns to feel the Guest's
# presence even when they're not looking at him.

# 1) Eye glow at distance â€” the OmniLight3D is already created in
#    _build_guest_visuals() below; we just modulate its energy based on how
#    far the player is, so the eyes read as faintly red even across the room.
const VISUAL_EYE_GLOW_DISTANCE_MIN := 2.0   # full intensity below this
const VISUAL_EYE_GLOW_DISTANCE_MAX := 18.0  # zero intensity past this

# 2) Mist around feet â€” soft sprite/quad puffs pooled under the Guest. A
#    simple timer + offset is enough to read as low fog.
const VISUAL_MIST_INTERVAL: float = 0.30
var _mist_root: Node3D = null
var _mist_timer: float = 0.0

# 3) Candles flicker when Guest passes â€” periodically scan for any node in the
#    "candle" group and dim/brighten a nearby light. We don't modify the
#    scene's candle script, just modulate an OmniLight3D we add to the room.
const VISUAL_CANDLE_RADIUS: float = 6.0
const VISUAL_CANDLE_SCAN_INTERVAL: float = 0.4
var _candle_scan_timer: float = 0.0

# 4) Books on shelves shift â€” when the Guest is within BOOK_SHIFT_RADIUS of
#    any "bookshelf" node we nudge the rotation/position of nearby "book"
#    children back and forth. Stored per-book offset so it returns to rest.
const VISUAL_BOOK_SHIFT_RADIUS: float = 5.0
const VISUAL_BOOK_SCAN_INTERVAL: float = 0.5
var _book_scan_timer: float = 0.0
var _book_rest_positions: Dictionary = {}

# 5) Windows fog up where the Guest looks through â€” when facing a node in the
#    "window_view" group within fog_radius, we toggle a fogged quad in front
#    of the window. The quad slowly clears after the Guest looks away.
const VISUAL_WINDOW_FOG_RADIUS: float = 4.5
const VISUAL_WINDOW_FOVAL_INTERVAL: float = 0.25
var _window_scan_timer: float = 0.0
var _window_fogged: Dictionary = {}  # window_node -> MeshInstance3D overlay

# --- Guest visual effect implementations -------------------------------------
## Five atmospheric visuals are created once in _build_guest_visuals() and
## updated per-frame in _tick_guest_visuals():
##   1. Eye glow       â€” OmniLight3D parented to the head, faint red, only
##                       at Act 3+ (Night.phase >= 2). Modulated by player
##                       distance so it reads across the room.
##   2. Trail          â€” every VISUAL_TRAIL_INTERVAL seconds while moving, a
##                       small dark unlit quad is dropped at the Guest's
##                       feet; fades & queue_frees over VISUAL_TRAIL_LIFETIME.
##   3. Wall shadow    â€” a flat black unlit quad billboarded horizontally
##                       under the head. Its alpha + scale depend on how
##                       close the nearest wall is (read via a raycast down
##                       + a forward proximity check), so it looks like a
##                       shadow spilling onto a wall.
##   4. Footprint      â€” every VISUAL_FOOTPRINT_INTERVAL seconds while moving,
##                       a small dark oval quad is left on the floor under
##                       the Guest; fades & queue_frees over its lifetime.
##   5. Breath         â€” every VISUAL_BREATH_INTERVAL_MIN..MAX seconds, a
##                       small soft white sphere puff appears in front of
##                       the head and slowly rises + fades. Only emitted in
##                       "cold" rooms (basement y < VISUAL_BREATH_COLD_Y_MAX,
##                       or the front porch if we can detect a `cold_room`
##                       group node within 4m).
## Reset hook: visuals are owned by Node3D containers under `self` and are
## freed at queue_free of the Guest, so we don't need explicit teardown.

func _build_guest_visuals() -> void:
	return
	# Container roots â€” keeping each effect in its own Node3D makes it easy
	# to find + free them all if we ever need to reset mid-run.
	_trail_root = Node3D.new()
	_trail_root.name = "GuestTrail"
	add_child(_trail_root)
	_footprint_root = Node3D.new()
	_footprint_root.name = "GuestFootprints"
	add_child(_footprint_root)
	_breath_root = Node3D.new()
	_breath_root.name = "GuestBreath"
	add_child(_breath_root)

	# (1) Eye glow â€” OmniLight3D on the head. Starts disabled; we only
	# enable it once we hit Act 3 (Night.phase >= 2).
	if _head:
		_eye_glow = OmniLight3D.new()
		_eye_glow.name = "GuestEyeGlow"
		_eye_glow.light_color = VISUAL_EYE_GLOW_COLOR
		_eye_glow.light_energy = 0.0
		_eye_glow.omni_range = 2.4
		_eye_glow.omni_attenuation = 1.6
		_eye_glow.shadow_enabled = false
		_eye_glow.position = Vector3(0.0, 0.0, -0.18)  # in front of the face
		_head.add_child(_eye_glow)
	else:
		_eye_glow = null

	# (3) Wall shadow â€” flat black unlit quad, parented to self (not head)
	# so it sits at chest height and reads as a "shadow on the wall".
	# Billboarded around Y so it always faces the nearest wall, not the camera.
	_wall_shadow = MeshInstance3D.new()
	_wall_shadow.name = "GuestWallShadow"
	var qmesh := QuadMesh.new()
	qmesh.size = Vector2(0.9, 1.6)
	_wall_shadow.mesh = qmesh
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.0, 0.0, 0.0, 0.55)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	smat.no_depth_test = true
	_wall_shadow.material_override = smat
	_wall_shadow.position = Vector3(0.0, 0.9, 0.0)
	_wall_shadow.visible = false
	add_child(_wall_shadow)

func _get_night_phase() -> int:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var st := loop as SceneTree
		if st.root and st.root.has_node("Night"):
			var n: Node = st.root.get_node("Night")
			if n and "phase" in n:
				return int(n.get("phase"))
	return 0

func _tick_guest_visuals(delta: float) -> void:
	if _eye_glow == null and _wall_shadow == null and _trail_root == null:
		return

	# --- (1) Eye glow: enabled at Act 3+ (Night.phase >= 2).
	# Energy is also faded by player distance so it reads as a faint gleam.
	if _eye_glow:
		var act3: bool = _get_night_phase() >= 2
		_eye_glow.visible = act3
		if act3:
			var pulse: float = 0.85 + 0.15 * sin(_anim_time * 2.2)
			var base: float = VISUAL_EYE_GLOW_ENERGY * pulse
			# Distance falloff to player (if any).
			var dist_falloff: float = 1.0
			if Game and Game.player:
				var d: float = global_position.distance_to(Game.player.global_position)
				if d <= VISUAL_EYE_GLOW_DISTANCE_MIN:
					dist_falloff = 1.0
				elif d >= VISUAL_EYE_GLOW_DISTANCE_MAX:
					dist_falloff = 0.25
				else:
					var t: float = (d - VISUAL_EYE_GLOW_DISTANCE_MIN) / maxf(0.001, (VISUAL_EYE_GLOW_DISTANCE_MAX - VISUAL_EYE_GLOW_DISTANCE_MIN))
					dist_falloff = 1.0 - 0.75 * t
			_eye_glow.light_energy = base * dist_falloff
		else:
			_eye_glow.light_energy = 0.0

	# --- (2) Trail: while moving fast enough, drop a dark quad every interval.
	var moving: bool = Vector2(velocity.x, velocity.z).length() > 0.25
	if _trail_root:
		_trail_timer -= delta
		if moving and _trail_timer <= 0.0:
			_trail_timer = VISUAL_TRAIL_INTERVAL
			_spawn_trail_quad()
		_fade_and_free_children(_trail_root, delta, VISUAL_TRAIL_LIFETIME)

	# --- (4) Footprint: every VISUAL_FOOTPRINT_INTERVAL seconds while moving.
	if _footprint_root:
		_footprint_timer -= delta
		if moving and _footprint_timer <= 0.0:
			_footprint_timer = VISUAL_FOOTPRINT_INTERVAL
			_spawn_footprint_quad()
		_fade_and_free_children(_footprint_root, delta, VISUAL_FOOTPRINT_LIFETIME)

	# --- (5) Breath: only in cold rooms, puffs on a randomised cadence.
	if _breath_root:
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			_breath_timer = randf_range(VISUAL_BREATH_INTERVAL_MIN, VISUAL_BREATH_INTERVAL_MAX)
			if _is_in_cold_room():
				_spawn_breath_puff()
		_fade_and_free_children(_breath_root, delta, 2.5)

	# --- (3) Wall shadow: always tracked; visibility depends on the nearest
	# wall in front of the Guest. We shoot a short ray from chest height and
	# scale + alpha the shadow based on distance.
	if _wall_shadow:
		_wall_shadow_t -= get_physics_process_delta_time()
		if _wall_shadow_t <= 0.0:
			_wall_shadow_t = 0.1   # [20 Nov perf] 4 rays at 10 Hz, not every physics tick
			_update_wall_shadow()

## Spawn a single dark ground quad at the Guest's feet that will fade out
## and queue_free itself. Used by the trail effect.
## [20 Nov perf] one mesh and one material per kind of mark (trail, footprint, breath), shared by every instance.
static var _fx_meshes := {}
static var _fx_mats := {}

static func _fx_mesh(kind: String) -> Mesh:
	if not _fx_meshes.has(kind):
		var m: Mesh
		match kind:
			"trail":
				m = QuadMesh.new()
				(m as QuadMesh).size = Vector2(0.55, 0.55)
			"foot":
				m = QuadMesh.new()
				(m as QuadMesh).size = Vector2(0.22, 0.34)
			_:
				m = SphereMesh.new()
				(m as SphereMesh).radius = 0.10
				(m as SphereMesh).height = 0.20
				(m as SphereMesh).radial_segments = 6
				(m as SphereMesh).rings = 3
		_fx_meshes[kind] = m
	return _fx_meshes[kind]

static func _fx_mat(kind: String, col: Color) -> StandardMaterial3D:
	if not _fx_mats.has(kind):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_fx_mats[kind] = m
	return _fx_mats[kind]

func _spawn_trail_quad() -> void:
	if _trail_root == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _fx_mesh("trail")
	mi.position = global_position + Vector3(0.0, 0.02, 0.0)
	# Face up (QuadMesh is XY by default; rotate to lie flat on XZ).
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.material_override = _fx_mat("trail", Color(0.02, 0.02, 0.04, 0.42))
	mi.set_meta("lifetime", VISUAL_TRAIL_LIFETIME)
	mi.set_meta("age", 0.0)
	_trail_root.add_child(mi)

## Spawn a small dark oval imprint at the Guest's feet (used for the
## footprint effect). Slightly elongated so it reads as a foot.
func _spawn_footprint_quad() -> void:
	if _footprint_root == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _fx_mesh("foot")
	# Place the footprint just under the Guest and rotate it to face the
	# direction of motion so the long axis aligns with the foot.
	var pos: Vector3 = global_position + Vector3(0.0, 0.015, 0.0)
	mi.position = pos
	var yaw: float = 0.0
	var v2 := Vector2(velocity.x, velocity.z)
	if v2.length() > 0.05:
		yaw = atan2(v2.x, v2.y)
	mi.rotation_degrees = Vector3(-90.0, rad_to_deg(yaw), 0.0)
	mi.material_override = _fx_mat("foot", Color(0.0, 0.0, 0.0, 0.85))
	mi.set_meta("lifetime", VISUAL_FOOTPRINT_LIFETIME)
	mi.set_meta("age", 0.0)
	_footprint_root.add_child(mi)

## Spawn a soft breath puff in front of the head. It will rise and fade.
func _spawn_breath_puff() -> void:
	if _breath_root == null or not is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _fx_mesh("breath")
	mi.material_override = _fx_mat("breath", Color(0.95, 0.96, 0.98, 0.55))
	var fwd := -global_transform.basis.z
	mi.set_meta("lifetime", 2.5)
	mi.set_meta("age", 0.0)
	mi.set_meta("rise", Vector3(fwd.x * 0.3, 0.45, fwd.z * 0.3))
	_breath_root.add_child(mi)
	if _head and _head.is_inside_tree():
		mi.global_transform = _head.global_transform
		mi.global_position += -_head.global_transform.basis.z * 0.35 + Vector3(0.0, -0.05, 0.0)
	else:
		mi.global_position = global_position + Vector3(0.0, 1.5, 0.0)

## Per-frame: walk the children of `root`, age them, fade their alpha, and
## queue_free them once their age exceeds their lifetime. Breath puffs also
## drift upward via the `rise` meta vector.
func _fade_and_free_children(root: Node3D, delta: float, default_lifetime: float) -> void:
	for c in root.get_children():
		if not (c is MeshInstance3D):
			continue
		var mi: MeshInstance3D = c
		var age: float = float(mi.get_meta("age", 0.0)) + delta
		var life: float = float(mi.get_meta("lifetime", default_lifetime))
		mi.set_meta("age", age)
		# Drift (breath only): rise meta is set.
		if mi.has_meta("rise"):
			var rise: Vector3 = mi.get_meta("rise")
			mi.position += rise * delta
			# Expand gently.
			var s: float = 1.0 + age * 0.4
			mi.scale = Vector3.ONE * s
		# [20 Nov perf] the fade is per instance (shared mesh + material, no material write per mark per tick)
		var t: float = clampf(1.0 - (age / maxf(0.001, life)), 0.0, 1.0)
		mi.transparency = 1.0 - t * t * t
		if age >= life:
			mi.queue_free()

## Cast a short ray forward from the Guest's chest and orient the wall
## shadow quad to face the wall we hit. If we hit something close, the
## shadow grows + darkens (more visible on the wall).
var _wall_shadow_t := 0.0

func _update_wall_shadow() -> void:
	if _wall_shadow == null:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		_wall_shadow.visible = false
		return
	var origin: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	# Cast in 4 horizontal directions; pick the closest hit. We do this so
	# the shadow appears regardless of which side of the Guest the player is
	# looking from.
	var best_d: float = 4.0
	var best_pt: Vector3 = origin
	var best_norm: Vector3 = Vector3(0.0, 0.0, 1.0)
	var dirs: Array[Vector3] = [
		Vector3(0, 0, -1),
		Vector3(0, 0, 1),
		Vector3(1, 0, 0),
		Vector3(-1, 0, 0),
	]
	for d in dirs:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + d * 4.0, 1)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			continue
		var dist: float = float(hit.position.distance_to(origin))
		if dist < best_d:
			best_d = dist
			best_pt = hit.position
			if hit.has("normal"):
				best_norm = hit.normal
	# If nothing close, hide the shadow.
	if best_d >= 4.0 or best_d <= 0.05:
		_wall_shadow.visible = false
		return
	# Position the shadow just in front of the wall, oriented to face it.
	_wall_shadow.visible = true
	# Pull the shadow back from the wall a tiny bit to avoid z-fighting.
	var offset: Vector3 = best_norm * 0.02
	_wall_shadow.global_position = best_pt + offset
	# Yaw the quad so its face is parallel to the wall normal.
	if absf(best_norm.y) < 0.95:
		var look_target: Vector3 = best_pt + best_norm
		_wall_shadow.look_at(look_target, Vector3.UP)
	# Scale + alpha by proximity (closer = darker, larger shadow).
	var proximity: float = 1.0 - clampf((best_d - 0.4) / 3.6, 0.0, 1.0)
	var sx: float = lerp(0.4, 1.2, proximity)
	var sy: float = lerp(0.7, 1.9, proximity)
	_wall_shadow.scale = Vector3(sx, sy, 1.0)
	var m: StandardMaterial3D = _wall_shadow.material_override as StandardMaterial3D
	if m:
		m.albedo_color = Color(0.0, 0.0, 0.0, lerp(0.20, 0.65, proximity))

## Returns true if the Guest is currently standing in a "cold" room â€” used
## to gate the visible breath effect. Heuristic: low world-Y (basement /
## porch) OR a `cold_room` group node is within 4m.
func _is_in_cold_room() -> bool:
	if global_position.y <= VISUAL_BREATH_COLD_Y_MAX:
		return true
	# Check for a `cold_room` group node in the scene (basements, unheated
	# wings, porches). Tag nodes in your scene with add_to_group("cold_room")
	# to opt in. We scan once per tick only if no recent hit.
	if get_tree():
		for n in get_tree().get_nodes_in_group("cold_room"):
			if not (n is Node3D):
				continue
			if global_position.distance_to((n as Node3D).global_position) <= 4.0:
				return true
	return false

# --- Variant selection / application -----------------------------------------
## NOTE: The actual variant functions (`_assign_variant_for_run`,
## `_apply_variant_visuals`, `_apply_variant_audio`, `_tick_variant`,
## `_variant_patrol_mult`, `_variant_chase_mult`, `get_guest_variant`,
## `save_guest_variant`, etc.) live at the bottom of this file in the
## "Guest variants" section. The helper constants (VARIANT_SCALE, VARIANT_TINT,
## VARIANT_ROTATION_X, VARIANT_CATCH_LINES, HIDER_VISIBLE_DURATION,
## CRAWLER_VIEW_DISTANCE_MULT, TALL_ONE_HEARING_MULT, etc.) are still
## owned here, just above this block.

## Variant-aware catch line lookup. Returns the variant's line, or "" so the
## caller can fall back to the default `line_catch`.
func _variant_catch_line() -> String:
	if VARIANT_CATCH_LINES.has(_variant):
		return String(VARIANT_CATCH_LINES[_variant])
	return ""

func _ready() -> void:
	add_to_group("guest")
	# Improvement #5: assign this Guest a numeric id based on position among
	# all currently-spawned guests (lowest id = "lead"). Used to coordinate
	# flank targets when more than one Guest is alive.
	var _existing: Array = get_tree().get_nodes_in_group("guest")
	_guest_id = _existing.size()

	# Build sub-systems FIRST so _pick_new_wander() can read learned state.
	_nav = GuestNavigation.new(self)
	_nav.name = "GuestNavigation"
	add_child(_nav)
	_nav.setup()

	_behavior = GuestBehavior.new(self)
	_behavior.name = "GuestBehavior"
	add_child(_behavior)

	# Personality + vocalizer sub-systems. The personality drives behavior
	# choices; the vocalizer generates the procedural non-speech sounds.
	_personality = GuestPersonality.new(self)
	_personality.name = "GuestPersonality"
	add_child(_personality)

	_vocalizer = _make_vocalizer(self)
	if _vocalizer:
		_vocalizer.name = "GuestVocalizer"
		add_child(_vocalizer)

	# Bind personality into the behavior module so spiral/stalk/patience
	# can read curiosity/aggression/patience.
	_behavior.bind_personality(_personality)

	# Pick a Guest variant for this run. If a save already pinned a variant
	# (loaded save), honour it; otherwise randomise and persist.
	_assign_variant_for_run()

	# Granny-style pre-game difficulty: disable the Guest entirely on PRACTICE,
	# and scale patrol/chase speed on HARD / NIGHTMARE.
	_apply_difficulty_settings()

	# Build the five atmospheric visuals (eye glow, trail, wall shadow,
	# footprint, breath) â€” done after the variant so visuals inherit the same
	# scale/rotation applied by _apply_variant().
	_build_guest_visuals()
	_visuals_ready = true

	_pick_new_wander()
	_state_timer = randf_range(2.0, 5.0)

	# Start the humming lullaby - it follows the Guest position. Skipped in
	# PRACTICE mode (Uncle Nadeem is not home — no phantom hum).
	if not _practice_mode and not Game.is_authored_story_active():
		Audio.start_humming(global_position, null)  # plug in stream later

	# Seed player position so stillness tracking starts clean
	if Game.player:
		_last_player_pos = Game.player.global_position

	# Connect to GameManager noise signal bridge so world sound events alert Guest
	if Game != null and Game.has_signal("noise_emitted"):
		if not Game.noise_emitted.is_connected(on_noise):
			Game.noise_emitted.connect(on_noise)

	# Animation bridge: play embedded FBX clips when the import carries them;
	# otherwise the hand-authored procedural motion continues to drive the
	# model (see enemy-pass manifest Â§6.2 for the clip contracts).
	_init_animation_bridge()

func _exit_tree() -> void:
	if Game != null and Game.has_signal("noise_emitted"):
		if Game.noise_emitted.is_connected(on_noise):
			Game.noise_emitted.disconnect(on_noise)

func _physics_process(delta: float) -> void:
	_tick_gait()
	# Recognition freeze (set when we *just* saw the player after a long gap).
	# While frozen we don't apply movement / facing rotation; the body just
	# sits and stares for FREEZE_DURATION seconds.
	if _freeze_until > 0.0:
		var now: float = float(Time.get_ticks_msec()) / 1000.0
		if now < _freeze_until:
			# Even while frozen, let gravity settle us on the floor.
			if not is_on_floor():
				_gravity_vel -= gravity * delta
				velocity.y = _gravity_vel
			else:
				_gravity_vel = 0.0
				velocity.y = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
			# First-look reveal: hold still AND hold the look.
			if _reveal_face_player and Game.player != null:
				var to_p: Vector3 = Game.player.global_position - global_position
				rotation.y = lerp_angle(rotation.y, atan2(-to_p.x, -to_p.z), 8.0 * delta)
			move_and_slide()
			return
		# The freeze has ended: any reveal pose is over.
		if _reveal_face_player:
			_reveal_face_player = false

	# Gravity
	if not is_on_floor():
		_gravity_vel -= gravity * delta
		velocity.y = _gravity_vel
	else:
		_gravity_vel = -0.5
		velocity.y = -0.5

	# C.5: shotgun stagger - the Guest reels (no AI, no catch) until the timer runs out, then hunts the shooter.
	if _stagger_t > 0.0:
		_stagger_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		move_and_slide()
		if _stagger_t <= 0.0:
			_end_stagger()
		return

	# --- Personality + vocalizer (cheap; runs every frame) -------------------
	# Tick personality smoothing first so reads below see current values.
	if _personality:
		_personality.tick(delta)
	_track_player_stillness(delta)
	_tick_hunt_modes(delta)
	if _vocalizer and is_blackout_active():
		var moving_speed_now: float = Vector2(velocity.x, velocity.z).length()
		_vocalizer.tick(delta, moving_speed_now > 0.1, STATE_NAMES[state])

	# --- Guest variant tick: HIDER flicker + Crawler view modifier -----------
	_tick_variant(delta)

	# --- New Guest behaviors: hear crouch, hear flashlight, fatigue clock,
	# distraction timer, silent-door flag ------------------------------
	_tick_new_behaviors(delta)

	match state:
		State.DORMANT:
			_do_dormant(delta)
		State.PATROL:
			_do_patrol(delta)
		State.CHASE:
			_do_chase(delta)
		State.SEARCH:
			_do_search(delta)
		State.ENCOUNTER:
			_do_encounter(delta)

	# Encounter trigger (only when idle enough + not already in a hunt).
	# The check runs outside the match so we can roll the dice regardless of
	# which state is currently active (other than CHASE / ENCOUNTER, which
	# have explicit guards in _maybe_start_encounter).
	_maybe_start_encounter(delta)
	_tick_menace(delta)

	# If we got stuck, kick the agent to replan.
	if is_on_floor() and get_slide_collision_count() > 0:
		var real_v := get_real_velocity()
		if _nav.has_reachable_target() and state != State.DORMANT and state != State.ENCOUNTER and Vector2(real_v.x, real_v.z).length() < 0.3:
			# Body is wedged. Force a target re-set so the agent re-plans.
			_nav.navigate_to(_target_point)

	# Root travel of a playing one-shot (P1-08): the authored lunge or search step sets his horizontal velocity for this
	# step, in place of the chase velocity. It moves the body only. The catch is still decided by the catch check below.
	var travel := _shot_travel_for_step(delta)
	if travel != Vector3.ZERO:
		velocity.x = travel.x
		velocity.z = travel.z
	# the threshold of the hidden room: he stops there and turns away
	if not safe_cells.is_empty() and Vector2(velocity.x, velocity.z).length() > 0.05:
		var ahead := global_position + Vector3(velocity.x, 0, velocity.z).normalized() * 0.7
		if in_safe_zone(ahead):
			velocity.x = 0.0
			velocity.z = 0.0
			if state == State.CHASE or state == State.SEARCH:
				state = State.PATROL
			_pick_new_wander()
			_nav.navigate_to(_target_point)
	var desired_dir := Vector3(velocity.x, 0, velocity.z)
	move_and_slide()

	# Face movement direction (or dormant facing). When in HUNTING (high
	# curiosity) the head turns side to side rather than facing movement.
	var look_dir := Vector3(velocity.x, 0, velocity.z)
	# C.3: if the body is blocked its post-slide velocity is ~0, so it never turned and (with the chase lean
	# tilting the capsule toward the OLD facing) stayed jammed against the porch ramp forever. Face where the
	# AI is trying to go.
	if look_dir.length() < 0.1 and desired_dir.length() > 0.1 and state != State.DORMANT:
		look_dir = desired_dir
	if state == State.DORMANT:
		look_dir = _dormant_facing
	var hunting_head_turn: float = 0.0
	if _personality and state == State.SEARCH:
		hunting_head_turn = sin(_anim_time * 1.2) * _personality.head_turn_amplitude_rad()
	if look_dir.length() > 0.1:
		var target_angle := atan2(-look_dir.x, -look_dir.z) + hunting_head_turn
		rotation.y = lerp_angle(rotation.y, target_angle, 6.0 * delta)
	else:
		# Even when standing still, let hunting curvature spin the head.
		if absf(hunting_head_turn) > 0.001:
			rotation.y += hunting_head_turn * delta * 1.5

	# --- Animations: clip bridge, procedural fallback -----------------------
	# _sync_animation_state plays mapped FBX clips when the model carries an
	# AnimationPlayer, and runs the hand-authored procedural motion otherwise.
	# Persona accents (sick stagger / soldier salute) compose on the model
	# root in BOTH paths; the lean below stays on the body node either way.
	_anim_time += delta
	_sync_animation_state(delta)
	var target_lean_x: float = 0.0
	if state == State.CHASE:
		target_lean_x = deg_to_rad(6.0)  # a forward lurch; 16 deg from the feet put his head 0.44 m past the capsule, through walls (16 Nov)
	# Slow the body by 20% when the player has been still for 60s+ â€” affects
	# lean oscillation, not the patrol speed (which the sub-system sees via
	# effective_patrol_speed). Implemented as a damped lean amplitude.
	var still_factor: float = 1.0
	if _personality and _player_still_timer > PLAYER_STILL_THRESHOLD:
		still_factor = 0.8
	# C.3: lean the VISUAL only. Tilting the CharacterBody3D tilted its collision capsule 16 deg and wedged the
	# Guest against the porch ramp/ceiling (it stood still in CHASE forever).
	rotation.x = 0.0
	var visual_node := get_node_or_null("Visual") as Node3D
	if visual_node != null:
		visual_node.rotation.x = lerp(visual_node.rotation.x, target_lean_x * still_factor, clamp(5.0 * delta, 0.0, 1.0))

	# Catch check
	var player = Game.player
	if player and state == State.CHASE:
		# Story.md Â§5: the Guest never enters the bedroom â€” if the player ran
		# inside and the Guest is still outside the threshold, the catch
		# fails. The player is safe in their childhood room.
		var dist := global_position.distance_to(player.global_position)
		if dist <= catch_distance and _windup_left <= 0.0:
			if _is_bedroom_safe() and _point_in_bedroom(player.global_position):
				# Lose direct chase: player reached safe childhood room.
				# Uncle Nadeem holds threshold outside the door, watching, before giving up.
				state = State.SEARCH
				_state_timer = 5.0
				_last_known_player_pos = _clamp_outside_bedroom(player.global_position)
				_target_point = _last_known_player_pos
				if _nav.is_navigation_ready():
					_nav.navigate_to(_target_point)
				Game.show_message("Uncle Nadeem stops at the door... \"I can wait, Noor.\"", 3.5)
				if _vocalizer and _vocalizer.has_method("play_door_jiggle"):
					_vocalizer.play_door_jiggle(_target_point)
			elif not _player_is_hidden() and not _player_safe() and _has_clear_line_to_player():
				_catch_player()

	# Player-seen bookkeeping (used by vocalizer recognition + personality).
	if player and _can_see_player():
		if _personality:
			var act3: bool = _get_night_phase() >= 2
			_personality.register_player_seen(act3)
		# Seeing the player is contact â€” reset the fatigue clock so the Guest
		# doesn't tire out from a long quiet stretch right before a chase.
		_register_guest_contact()
		# Recognition "oh" if >30s since last sight
		if _vocalizer:
			_vocalizer.try_recognize()
		# Run-scoped first look takes precedence over the stale-gap blip,
		# so the two freezes never compose into a stutter.
		var now: float = float(Time.get_ticks_msec()) / 1000.0
		var did_reveal := _maybe_first_look_reveal(now)
		# Body freezes for 0.4s when the LOS gap is large (recognition beat).
		if not did_reveal and (now - _personality.last_player_seen_time) > 30.0:
			_freeze_until = now + (STARE_SEC if _gait != null else FREEZE_DURATION)
			if _variant == GuestVariant.SOLDIER:
				_soldier_salute_timer = SOLDIER_SALUTE_DURATION
		# Improvement #3: feed the last-seen direction snapshot so the Guest
		# can retrace if it loses sight. Improvement #4 uses this same data
		# to predict the player's next position.
		if _behavior:
			var pvel: Vector3 = player.velocity if "velocity" in player else Vector3.ZERO
			_behavior.note_player_visible(player.global_position, pvel, now)

	# Per-frame: line #2 (idle near front door). The Guest needs to have been
	# standing near the front door for 60 seconds without the player opening it.
	_track_front_door_line(delta)

	# Door test: if we're within 2m of a closed door, occasionally play a
	# doorknob jiggle.
	_check_door_test(delta)

	# --- Guest visual effects (eye glow, trail, wall shadow, footprint, breath)
	if _visuals_ready:
		_tick_guest_visuals(delta)

# --- States -------------------------------------------------------------------

var _sqd_ref: Node = null
var _sqd_look_ms := -100000

func is_blackout_active() -> bool:
	# [20 Nov perf] cached: this ran a whole-scene find_child several times per physics tick per Guest
	if (_sqd_ref == null or not is_instance_valid(_sqd_ref)) and Time.get_ticks_msec() - _sqd_look_ms > 2000:
		_sqd_look_ms = Time.get_ticks_msec()
		_sqd_ref = get_tree().get_first_node_in_group("story_director")
		if _sqd_ref == null:
			_sqd_ref = get_tree().root.find_child("StoryQuestDirector", true, false)
	var sqd = _sqd_ref if is_instance_valid(_sqd_ref) else null
	if sqd != null and "current_stage" in sqd:
		return int(sqd.get("current_stage")) >= 6
	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("is_blackout_active"):
		return Game.is_blackout_active()
	return false

func _do_dormant(delta: float) -> void:
	velocity.x = 0
	velocity.z = 0
	_state_timer -= delta
	if not is_blackout_active():
		return
	# Wake up on noise or when the player is seen
	if _can_see_player():
		_enter_chase()
	elif _state_timer <= 0.0:
		state = State.PATROL
		_pick_new_wander()
		_nav.navigate_to(_target_point)

func _do_patrol(delta: float) -> void:
	_state_timer -= delta
	if _can_see_player():
		_enter_chase()
		return
	# Pick a new target if we don't have one, or if we've arrived.
	if _nav.is_navigation_ready() and not _nav.has_reachable_target():
		_pick_new_wander()
		_nav.navigate_to(_target_point)
	# Move via navigation agent. Aggression still nudges patrol speed (he's
	# eager even when not chasing). Curiosity widens the patrol range by
	# spreading the wander radius below.
	var patrol_spd: float = _effective_patrol_speed()
	patrol_spd *= _variant_patrol_mult()
	if _personality:
		patrol_spd *= (1.0 + _personality.aggression * 0.1)
	# CORRIDOR_HUNT: Guest moves faster while traversing corridors.
	if _active_hunt_mode == HuntMode.CORRIDOR_HUNT:
		patrol_spd *= 1.35
	# When the player has been still for 60s+ the Guest slows by 20% â€” gives
	# the player a chance to reposition without being hunted down.
	if _player_still_timer > PLAYER_STILL_THRESHOLD:
		patrol_spd *= 0.8
	var vel: Vector3 = _nav.tick_movement(patrol_spd, delta)
	velocity.x = vel.x
	velocity.z = vel.z
	# Re-plan if the player has moved enough.
	if Game.player:
		_nav.maybe_repath(Game.player.global_position)
	# Arrived -> dormant.
	if _nav.has_reachable_target() and _nav.is_navigation_finished():
		state = State.DORMANT
		_dormant_facing = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		_state_timer = randf_range(dormant_time.x, dormant_time.y)

func _do_chase(delta: float) -> void:
	var player = Game.player
	if player == null:
		state = State.PATROL
		return
	var seen := _can_see_player()
	# C.3: while already hunting, the field-of-view cone alone dropped sight the instant the path bent away from
	# the player (CHASE lasted 0.1 s). Keep sight on a clear line within view range regardless of facing, and
	# allow a short grace period before giving up to SEARCH.
	if not seen and _has_clear_line_to_player():
		seen = true
	if _player_is_hidden() or _player_safe():
		seen = false
		_chase_lost_t = CHASE_LOST_GRACE
	if seen:
		_chase_lost_t = 0.0
		_last_known_player_pos = player.global_position
	else:
		_chase_lost_t += delta
	# Grace keeps the chase state briefly; it does not grant sight through walls.
	if seen or _chase_lost_t < CHASE_LOST_GRACE:
		_target_point = _last_known_player_pos if _last_known_player_pos != Vector3.INF else global_position
		_stalking = false
		_patience_for_player = false
		_behavior.end_patience()
		_behavior.stop_stalk()
		# Re-plan toward the visible or last known position.
		# Story.md Â§5: never enter Arham's bedroom â€” clamp the chase target so
		# the Guest politely waits at the door.
		var chase_target: Vector3 = _clamp_outside_bedroom(_target_point)
		if _nav.is_navigation_ready():
			_nav.navigate_to(chase_target)
			_nav.maybe_repath(chase_target)
	else:
		_chase_lost_t = 0.0
		# Forced chase with no sight or sound memory must still search somewhere valid.
		if _last_known_player_pos == Vector3.INF:
			_last_known_player_pos = global_position
		# Lost sight. Switch to SEARCH around the last known position.
		_lunging = false
		if not _stalking and not _patience_for_player:
			# First frame of "lost sight": start a stalk + patience check.
			_stalking = true
			_patience_for_player = true
			_behavior.start_stalk(_last_known_player_pos)
			# If the player is in a hiding spot we can see, wait outside it.
			var spot: Node3D = _behavior.nearest_hiding_spot(_last_known_player_pos)
			if spot and _saw_hide_entry and _player_is_hidden() and global_position.distance_to(spot.global_position) < 10.0:
				# C.4: only wait outside a spot when the Guest actually watched the player go in.
				_behavior.begin_patience(spot)
				_behavior.note_player_hiding(spot)
			else:
				_build_spot_queue(_last_known_player_pos)
			_search_started_at = float(Time.get_ticks_msec()) / 1000.0
			state = State.SEARCH
			_state_timer = 18.0
			return
		_stalking = false
		_patience_for_player = false
		state = State.SEARCH
		_state_timer = 18.0
		return

	# Move via navigation agent at chase speed. Aggression contributes a
	# small speed bonus so the Guest gets visibly faster as he gets angrier.
	# C.3: lunge (attack clip) when close enough to strike, one-shot, before the catch resolves.
	var pursuit_distance: float = global_position.distance_to(_target_point)
	if seen and not _lunging and pursuit_distance <= catch_distance * 1.9:
		_lunging = true
		_play_clip_direct(&"attack", false)
		# H9 anticipation: he plants his weight - the floor groans, he checks for a beat - then he springs. The beat is
		# the player's chance to read it and dodge; the grab can't land until it is over.
		_windup_left = LUNGE_WINDUP_SEC
		var creak: AudioStreamPlayer3D = preload("res://scripts/audio/recorded_sfx.gd").play_at(self, "wood_creak_a", -6.0)
		if creak != null:
			creak.pitch_scale = 0.72
	elif _lunging and pursuit_distance > catch_distance * 2.6:
		_lunging = false   # player broke away: abandon the lunge and resume the run cycle
		_cut_lunge_clip()
	var chase_spd: float = _effective_chase_speed()
	chase_spd *= _variant_chase_mult()
	if _personality:
		chase_spd *= _personality.aggression_speed_bonus()
	# CORRIDOR_HUNT also accelerates the chase slightly â€” the Guest is
	# moving with intent to cut off the player's exit, not just react.
	if _active_hunt_mode == HuntMode.CORRIDOR_HUNT:
		chase_spd *= 1.15
	# 100x plan, item 2: every few seconds while you are well ahead, a 0.4 s burst with no limp at all
	if _gait != null:
		_burst_cd -= delta
		if _burst_left <= 0.0 and _burst_cd <= 0.0 and not _lunging and _windup_left <= 0.0 and pursuit_distance > BURST_MIN_DIST:
			_burst_left = BURST_SEC
			_burst_cd = randf_range(3.0, 6.0)
		if _burst_left > 0.0:
			_burst_left -= delta
			chase_spd = maxf(chase_spd * 1.35, 5.0)   # ~2 m in 0.4 s
		_gait.set("limp", 0.0 if _burst_left > 0.0 else 1.0)
	if _windup_left > 0.0:
		_windup_left -= delta
		chase_spd *= 0.3          # the gather (then his normal chase speed: the wind-up gives the player a beat, it never
								  # makes him faster - a 120 % spring caught players who were already clear, 17 Nov run)
	chase_spd = _fair_speed(chase_spd)
	last_chase_speed = chase_spd
	var vel: Vector3 = _nav.tick_movement(chase_spd, delta)
	velocity.x = vel.x
	velocity.z = vel.z

# --- C.4: hiding-spot search ---------------------------------------------------------------------------
## Probability that a check of an occupied hiding spot actually finds the player (1.0 = always).
var search_check_chance: float = 0.5
const SPOT_SEARCH_RADIUS: float = 10.0
const SPOT_INVESTIGATE_SECONDS: float = 4.0     # first investigate the last-known position
const SPOT_CHECK_SECONDS: float = 2.5
var _saw_hide_entry: bool = false
var _spot_queue: Array = []
var _spot_current: Node3D = null
var _spot_wait: float = 0.0
var _search_elapsed: float = 0.0
var spot_checks_log: Array = []   # debug / test evidence: [{spot, occupied, found}]

## Called by the story hide spot the moment the player conceals themselves.
func on_player_hide_started(_spot: Node3D) -> void:
	_saw_hide_entry = _can_see_player_raw()
	# [P1-10] a sound made just before the player went in (a crouch, a flashlight click, a noise) counts as heard
	_heard_hide_entry = float(Time.get_ticks_msec()) / 1000.0 - _last_heard_t <= HIDE_ENTRY_HEARD_WINDOW


## [P1-10] Did he watch or hear the player go into the hiding place?
func _hide_entry_witnessed() -> bool:
	return _saw_hide_entry or _heard_hide_entry

var _heard_hide_entry: bool = false
var _last_heard_t: float = -1000.0   # last time a crouch or noise reached him (seconds, ticks clock)
const HIDE_ENTRY_HEARD_WINDOW := 4.0

## Sight test that ignores the hidden flag (used only to decide whether the Guest watched the player hide).
func _can_see_player_raw() -> bool:
	var player = Game.player
	if player == null:
		return false
	var d: float = player.global_position.distance_to(global_position)
	if d > view_distance:
		return false
	var to_player: Vector3 = player.global_position-global_position
	var horizontal := Vector3(to_player.x,0,to_player.z)
	if horizontal.length() > .001 and rad_to_deg((-global_basis.z).angle_to(horizontal.normalized())) > view_angle_deg*.5:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), player.global_position + Vector3(0, 1.2, 0), 1 | Interactable.SOLID_BLOCK_LAYER)
	return space.intersect_ray(q).is_empty()

func _build_spot_queue(around: Vector3) -> void:
	_spot_queue.clear()
	_spot_current = null
	_search_elapsed = 0.0
	var spots: Array = []
	for n in get_tree().get_nodes_in_group("hiding_spot"):
		if n is Node3D and around.distance_to((n as Node3D).global_position) <= SPOT_SEARCH_RADIUS and not in_safe_zone((n as Node3D).global_position):
			spots.append(n)
	# remembered hiding places first (HunterMemory between nights; this night: a place used twice), even a little
	# farther away
	for n in get_tree().get_nodes_in_group("hiding_spot"):
		if n is Node3D and _spot_suspected(n) and not spots.has(n) and around.distance_to((n as Node3D).global_position) <= SPOT_SEARCH_RADIUS * 2.0 and not in_safe_zone((n as Node3D).global_position):
			spots.append(n)
	# a place he opened in the last two minutes and found empty: he leaves it alone (unless he has learned it)
	var now_s := float(Time.get_ticks_msec()) / 1000.0
	spots = spots.filter(func(n) -> bool:
		return n.has_meta("hunter_remembers") or now_s - float(n.get_meta("hunter_checked_at", -1000.0)) > SPOT_RECHECK_SEC)
	spots.sort_custom(func(a, b):
		var ra: bool = _spot_suspected(a)
		var rb: bool = _spot_suspected(b)
		if ra != rb:
			return ra
		return around.distance_to(a.global_position) < around.distance_to(b.global_position))
	_spot_queue = spots

const SPOT_RECHECK_SEC := 120.0

## He thinks you hide here: learned between nights (HunterMemory), or you used it twice tonight (story_hide_spot).
func _spot_suspected(n: Node) -> bool:
	return n.has_meta("hunter_remembers") or n.has_meta("hunter_suspects")


func _spot_phase_active() -> bool:
	return (_spot_current != null or not _spot_queue.is_empty()) and _search_elapsed >= SPOT_INVESTIGATE_SECONDS

func _spot_stand_point(spot: Node3D) -> Vector3:
	if spot.has_method("get_search_point"):
		return spot.call("get_search_point")
	return spot.global_position

func _tick_spot_check(delta: float) -> void:
	if _spot_current == null:
		_spot_current = _spot_queue.pop_front()
		_spot_wait = 0.0
	var stand: Vector3 = _spot_stand_point(_spot_current)
	var flat: float = Vector2(global_position.x - stand.x, global_position.z - stand.z).length()
	if flat > 1.0 or absf(global_position.y - stand.y) >= 1.5:
		_target_point = stand
		if _nav.is_navigation_ready():
			_nav.navigate_to(stand)
		return
	# At the spot: stop, face it, open it and look inside.
	_nav.navigate_to(global_position)
	if _spot_wait == 0.0:
		# a low spot (under a bed, a cupboard's bottom) -> he stoops; anything else -> he pulls it open
		var low := _spot_current.global_position.y - global_position.y < 0.7
		_play_clip_direct(&"search_low" if low else &"search_door", false, 0.25)
	_spot_wait += delta
	var to: Vector3 = _spot_current.global_position - global_position
	to.y = 0.0
	if to.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 6.0 * delta)
	if _spot_wait < SPOT_CHECK_SECONDS:
		return
	var occupied: bool = _player_is_hidden() and _spot_current.has_method("is_player_inside") and bool(_spot_current.call("is_player_inside"))
	# [P1-10] deterministic, no dice roll: he finds you if he saw or heard you go in, if he has learned this
	# hiding place, or if your breath ran out. An unseen, unheard hider in a place he has not learned stays hidden.
	var pl = Game.player
	var gasping: bool = pl != null and bool(pl.get("_breath_exhausted"))
	var found: bool = occupied and (_hide_entry_witnessed() or _spot_current.has_meta("hunter_remembers") or gasping)
	_spot_current.set_meta("hunter_checked_at", float(Time.get_ticks_msec()) / 1000.0)
	if not found and _spot_current.has_meta("hunter_suspects"):
		_spot_current.remove_meta("hunter_suspects")   # looked, nothing: the suspicion is spent
	spot_checks_log.append({"spot": String(_spot_current.name), "occupied": occupied, "found": found})
	print("[GUEST] checked hiding spot %s occupied=%s found=%s" % [_spot_current.name, str(occupied), str(found)])
	var spot := _spot_current
	_spot_current = null
	if found:
		_spot_queue.clear()
		if spot.has_method("reveal_player"):
			spot.call("reveal_player")
		_saw_hide_entry = false
		_heard_hide_entry = false
		_enter_chase()

func _do_search(delta: float) -> void:
	_state_timer -= delta
	_search_elapsed += delta
	if _can_see_player():
		_enter_chase()
		return

	# If we know the player is hiding, wait outside the spot and creep closer.
	if _patience_for_player and _behavior.is_patience_active():
		var pt: Vector3 = _behavior.tick_patience(delta)
		if pt != Vector3.INF and _nav.is_navigation_ready():
			_nav.navigate_to(pt)
		# Drain patience in personality (0.05 / 10s while successfully hidden).
		if _personality:
			_personality.register_player_hiding(delta)
		# If patience is fully satisfied and we still can't see the player,
		# escalate: we're "at" the door. Trigger a brief peek into the spot
		# by raycasting â€” if we see the player we switch to CHASE.
		# C.4: patience_satisfied() compares against the un-scaled patience_max while the clock is capped at the
		# personality-scaled value, so it could never fire; also open the spot after 8 s of waiting.
		if _behavior.patience_satisfied() or _behavior.get_patience_seconds() >= 8.0 or (_personality and _personality.wants_to_give_up()):
			var ptgt: Node3D = _behavior.get_patience_target()
			var at_door: bool = ptgt != null and global_position.distance_to(_spot_stand_point(ptgt)) < 1.2
			# C.4: the Guest WATCHED the player go in, so once its patience runs out it opens the spot and drags them out.
			if ptgt != null and at_door and _player_is_hidden() and _saw_hide_entry:
				print("[GUEST] patience over - opening %s (player seen going in)" % ptgt.name)
				if ptgt.has_method("reveal_player"):
					ptgt.call("reveal_player")
				_saw_hide_entry = false
				_behavior.end_patience()
				_patience_for_player = false
				_enter_chase()
				return
			if ptgt and _can_see_player_through_hide():
				_behavior.end_patience()
				_patience_for_player = false
				_enter_chase()
				return
	elif _spot_phase_active():
		_tick_spot_check(delta)
	elif _stalking and _behavior.is_stalking():
		# Circle the last known position rather than beelining.
		var pt: Vector3 = _behavior.tick_stalk(delta)
		if pt != Vector3.INF and _nav.is_navigation_ready():
			_nav.navigate_to(pt)
	else:
		# Fallback: expanding spiral at the last noise / sight position.
		if not _behavior.is_searching():
			var center: Vector3 = _last_known_player_pos if _last_known_player_pos != Vector3.INF else global_position
			_behavior.start_spiral_search(center)
		var next: Vector3 = _behavior.next_spiral_point()
		if next == Vector3.INF:
			# Spiral complete: idle into dormant.
			state = State.DORMANT
			_dormant_facing = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
			_state_timer = randf_range(dormant_time.x, dormant_time.y)
			return
		_target_point = next
		if _nav.is_navigation_ready():
			_nav.navigate_to(next)

	# Apply movement.
	var vel: Vector3 = _nav.tick_movement(_fair_speed(_effective_patrol_speed() * 1.4), delta)
	velocity.x = vel.x
	velocity.z = vel.z

	if _state_timer <= 0.0 or (_personality and _personality.wants_to_give_up()):
		# Search timed out (or low patience forced an early give-up) â€”
		# back to dormant. The Guest "gave up" for now.
		_behavior.end_patience()
		_behavior.stop_stalk()
		_stalking = false
		_patience_for_player = false
		state = State.DORMANT
		_dormant_facing = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		_state_timer = randf_range(dormant_time.x, dormant_time.y)

## Encounter-state handler â€” the eight declared scenes, implemented.
## Phase 0: slow deliberate walk to the discovered prop. Phase 1: the bespoke
## beat (door jiggle / radio knob / chair gaze) with body level facing.
## Phase 2: turnaway leave. Beats are LOOK-only â€” the Guest never calls
## interact() on world objects, so encounters fire no noise events. He never
## speaks during an encounter (the 3-line canon cap stays).
const ENCOUNTER_WALK_TIMEOUT: float = 8.0  # seconds allowed to reach the prop
var _encounter_beat_done: bool = false

func _do_encounter(delta: float) -> void:
	_encounter_timer -= delta
	match _encounter_phase:
		0:
			# Slow deliberate approach. Half patrol speed: the walk itself is
			# the message (he is not sneaking, not charging â€” he is going
			# somewhere on purpose).
			var walk_speed: float = _effective_patrol_speed() * _variant_patrol_mult() * 0.55
			var vel: Vector3 = _nav.tick_movement(walk_speed, delta)
			velocity.x = vel.x
			velocity.z = vel.z
			if _encounter_target_node == null or not is_instance_valid(_encounter_target_node):
				_end_encounter()
				return
			var d_prop: float = global_position.distance_to(_encounter_target_node.global_position)
			var arrived: bool = d_prop <= 1.6 \
				or (_nav.is_navigation_ready() and _nav.is_navigation_finished())
			if arrived:
				velocity.x = 0.0
				velocity.z = 0.0
				_encounter_phase = 1
				_encounter_timer = _encounter_beat_seconds(int(_active_encounter))
			elif _encounter_timer <= 0.0:
				# Couldn't reach the prop in time â€” quietly abort to patrol.
				_end_encounter()
		1:
			velocity.x = 0.0
			velocity.z = 0.0
			# Face the prop while the scene plays.
			if _encounter_target_node != null and is_instance_valid(_encounter_target_node):
				var to_prop: Vector3 = _encounter_target_node.global_position - global_position
				rotation.y = lerp_angle(rotation.y, atan2(-to_prop.x, -to_prop.z), 4.0 * delta)
			_encounter_beat()
			if _encounter_timer <= 0.0:
				_encounter_phase = 2
				# Turnaway target: five meters away, away from the player's
				# side of the room when possible. No glance back.
				var away := global_position - (Game.player.global_position if Game.player else global_position)
				away.y = 0.0
				if away.length() < 0.5:
					away = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
				_target_point = _clamp_outside_bedroom(global_position + away.normalized() * 5.0)
				if _nav.is_navigation_ready():
					_nav.navigate_to(_target_point)
				_encounter_timer = 8.0
		2:
			# Leave: calm walk-out at 70% patrol speed.
			var vel2: Vector3 = _nav.tick_movement(_effective_patrol_speed() * 0.7, delta)
			velocity.x = vel2.x
			velocity.z = vel2.z
			if _encounter_timer <= 0.0 \
					or (_nav.is_navigation_ready() and _nav.is_navigation_finished()):
				_end_encounter()
		_:
			_end_encounter()


## The bespoke beat, fired once per scene via _encounter_beat_done.
func _encounter_beat() -> void:
	if _encounter_beat_done:
		return
	_encounter_beat_done = true
	var prop: Vector3 = (Vector3.INF if _encounter_target_node == null
		else _encounter_target_node.global_position)
	match _active_encounter:
		EncounterType.CLOSET:
			# Checks a closet: three metallic jiggle clicks against the door.
			if _vocalizer:
				_vocalizer.play_door_jiggle(prop)
		EncounterType.RADIO:
			# Knob turn: a soft clack â€” he stands with the static a beat.
			if Audio != null and Audio.has_method("play_sfx_by_id"):
				Audio.call("play_sfx_by_id", "metal_clank", -18.0, 1.4)
		EncounterType.DOOR:
			# Holds the front-door handle. Doesn't turn it.
			if _vocalizer:
				_vocalizer.play_door_jiggle(prop)
			if Audio != null and Audio.has_method("play_creak"):
				Audio.play_creak(prop, 0.8)
		EncounterType.CHAIR:
			# Rests a hand on the chair back. No sit clip shipped yet â€” the
			# hold IS the scene; upgrade when manifest clips land.
			pass
		_:
			pass


func _encounter_beat_seconds(enc: int) -> float:
	match enc:
		EncounterType.CLOSET: return ENC_CLOSET_DURATION
		EncounterType.BATHROOM: return ENC_BATHROOM_DURATION
		EncounterType.WINDOW: return ENC_WINDOW_DURATION
		EncounterType.RADIO: return ENC_RADIO_DURATION
		EncounterType.PICTURE: return ENC_PICTURE_DURATION
		EncounterType.CHAIR: return ENC_CHAIR_SIT_TIME
		EncounterType.STAIRS: return ENC_STAIRS_DURATION
		EncounterType.DOOR: return ENC_DOOR_DURATION
		_: return 4.5


func _end_encounter() -> void:
	_active_encounter = -1
	_encounter_target_node = null
	_encounter_phase = 0
	_encounter_beat_done = false
	state = State.PATROL
	_pick_new_wander()
	if _nav != null and _nav.is_navigation_ready():
		_nav.navigate_to(_target_point)
	_state_timer = randf_range(6.0, 12.0)


## Encounter roll. Act 3+ only, requires mutual quiet awareness (player seen,
## 4â€“16 m), no active hunt (hunt modes already have their own scenes), never
## while chasing/in one. Each type fires at most once per run (mask); a 45 s
## cooldown separates consecutive scenes.
func _maybe_start_encounter(delta: float) -> void:
	if not is_blackout_active():
		return
	if state == State.CHASE or state == State.ENCOUNTER:
		_encounter_idle_clock = 0.0
		return
	_encounter_idle_clock += delta
	if _get_night_phase() < 2:  # Act 3+ only
		return
	if _active_hunt_mode != HuntMode.NONE:
		return
	if _behavior != null and _behavior.is_hide_hunt_active():
		return
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if now - _encounter_last_fire_time < ENCOUNTER_COOLDOWN:
		return
	if _encounter_idle_clock < ENCOUNTER_MIN_IDLE:
		return
	var player = Game.player
	if player == null or not _can_see_player():
		return
	var d := global_position.distance_to(player.global_position)
	if d < 4.0 or d > 16.0:
		return
	# Very low roll per tick (the ~250-tick cadence from the declared consts).
	if randf() > ENCOUNTER_ROLL_CHANCE:
		return
	_start_encounter()


func _start_encounter() -> void:
	var pick: Variant = _pick_available_encounter()
	if pick == null:
		return
	_active_encounter = pick.type
	_encounter_target_node = pick.node
	_encounter_target = (pick.node as Node3D).global_position
	_encounters_fired_mask |= _ENCOUNTER_BIT[_active_encounter]
	_encounter_last_fire_time = float(Time.get_ticks_msec()) / 1000.0
	_encounter_phase = 0
	_encounter_beat_done = false
	_encounter_timer = ENCOUNTER_WALK_TIMEOUT
	_encounter_idle_clock = 0.0
	state = State.ENCOUNTER
	if _nav != null and _nav.is_navigation_ready():
		_nav.navigate_to(_encounter_target)
	# Scene opening: one low pinned vocal, then vocal discipline (the
	# vocalizer holds hums during the standoff â€” see guest_vocalizer.tick).
	if Audio != null and Audio.has_method("play_guest_vocalization") and not Game.is_authored_story_active():
		Audio.play_guest_vocalization(
			String(VARIANT_VOCAL_ID.get(_variant, "hum")), global_position, -14.0)


## Nearest unused prop across the scene-group probe list. Types whose group
## is empty this run are simply skipped â€” encounters degrade gracefully
## until level groups (window / picture / stairs / dinner_chair) arrive.
func _pick_available_encounter() -> Variant:
	var known: Array = [
		[EncounterType.CLOSET, "hiding_spot"],
		[EncounterType.RADIO, "radio"],
		[EncounterType.DOOR, "front_door"],
		[EncounterType.CHAIR, "dinner_chair"],
		[EncounterType.WINDOW, "window"],
		[EncounterType.PICTURE, "picture"],
		[EncounterType.STAIRS, "stairs"],
	]
	var pick: Variant = null
	var best_d: float = INF
	for entry in known:
		var enc: int = entry[0]
		if _encounters_fired_mask & _ENCOUNTER_BIT[enc]:
			continue
		var group: String = String(entry[1])
		var nodes := get_tree().get_nodes_in_group(group)
		var nearest: Node3D = null
		var d_min: float = INF
		for n in nodes:
			if n is Node3D:
				var d3: float = global_position.distance_to((n as Node3D).global_position)
				if d3 < d_min:
					d_min = d3
					nearest = n as Node3D
		if nearest == null or d_min > 20.0:
			continue
		if d_min < best_d:
			best_d = d_min
			pick = {"type": enc, "node": nearest}
	return pick

# --- Helpers -------------------------------------------------------------------
## C.5: explicit patrol route (captive chapter: the abandoned house has no RoomBuilder waypoints or doors).
var patrol_override: Array = []
## Safe room (the captive house's hidden room behind the bookcase, secret_room.gd): cell keys on the 0.6 m flood grid
## (x, z, y / 2). He never walks in, never sees or catches you in there, and ignores noise from inside.
var safe_cells: Dictionary = {}

func in_safe_zone(p: Vector3) -> bool:
	return not safe_cells.is_empty() and safe_cells.has(Vector3i(roundi(p.x / 0.6), roundi(p.z / 0.6), roundi(p.y / 2.0)))

func _player_safe() -> bool:
	return not safe_cells.is_empty() and Game.player != null and in_safe_zone((Game.player as Node3D).global_position)

func _pick_new_wander() -> void:
	if not patrol_override.is_empty():
		for _try in 6:
			_target_point = patrol_override[randi() % patrol_override.size()]
			if not in_safe_zone(_target_point):
				break
		if in_safe_zone(_target_point):
			_target_point = global_position
		return
	# Improvement #5: if the lead has assigned this Guest a flank target and
	# it's still fresh, use it as the wander target. Followers coordinate
	# this way (improvement #5).
	if consume_group_target_for_patrol():
		return
	# Hunt modes take priority over normal wander selection.
	# DORMANT_HUNT: patrol around the player's camped room.
	if _active_hunt_mode == HuntMode.DORMANT_HUNT:
		var ht: Vector3 = _hunt_dormant_target()
		if ht != Vector3.INF:
			_target_point = ht
			return
	# CORRIDOR_HUNT: sweep through every door in the house.
	if _active_hunt_mode == HuntMode.CORRIDOR_HUNT:
		var ct: Vector3 = _hunt_corridor_next_target()
		if ct != Vector3.INF:
			_target_point = ct
			return
	# HIDE_HUNT: cycle through nearby hiding spots.
	if _active_hunt_mode == HuntMode.HIDE_HUNT:
		var hh: Vector3 = _hunt_hide_next_target()
		if hh != Vector3.INF:
			_target_point = hh
			return
	# When curiosity is high, prefer choke points: doorways / hide spots /
	# corners (handled by navigation.pick_choke_point). This is the Guest's
	# "checks more rooms" behavior.
	if _personality and _personality.wants_more_checks() and _nav:
		var choke: Vector3 = _nav.pick_choke_point(global_position, _last_known_player_pos)
		if choke != Vector3.INF and randf() < 0.55:
			# Mix the choke with a small offset so we don't always end up
			# on the exact same spot.
			var jitter := Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
			_target_point = _clamp_outside_bedroom(choke + jitter)
			return
	if _behavior and _behavior.learned_escape_routes():
		var learned: Vector3 = _behavior.learned_escape_target()
		if learned != Vector3.INF:
			_target_point = _clamp_outside_bedroom(learned)
			return
	if patrol_points.size() > 0:
		_target_point = _clamp_outside_bedroom(patrol_points[randi() % patrol_points.size()])
	else:
		var offset := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(2.0, wander_radius)
		_target_point = _clamp_outside_bedroom(global_position + offset)
	if in_safe_zone(_target_point):
		_target_point = global_position

## Story.md Â§5 â€” "The Guest never enters your old bedroom." If a chosen target
## falls inside the bedroom AABB, clamp it to the bedroom's south threshold so
## the Guest waits politely outside the door. NG+3's `bedroom_unsafe` modifier
## disables this behavior.
func _is_bedroom_safe() -> bool:
	if NGPlus and NGPlus.has_method("get_modifier"):
		var ngu := NGPlus.get_modifier("bedroom_unsafe")
		if ngu >= 1.0:
			return false
	return true

func _point_in_bedroom(p: Vector3) -> bool:
	return p.x >= BEDROOM_MIN.x and p.x <= BEDROOM_MAX.x \
		and p.y >= BEDROOM_MIN.y and p.y <= BEDROOM_MAX.y \
		and p.z >= BEDROOM_MIN.z and p.z <= BEDROOM_MAX.z

func _clamp_outside_bedroom(p: Vector3) -> Vector3:
	if not _is_bedroom_safe():
		return p
	if not _point_in_bedroom(p):
		return p
	# Push the target just south of the bedroom doorway (z = ROOM_SIZE * 2.0)
	# so the Guest lingers at the threshold instead of crossing it.
	return BEDROOM_THRESHOLD

func _can_see_player() -> bool:
	var player = Game.player
	if player == null:
		return false
	if _player_safe():
		return false   # the hidden room: he will not look in there
	var stealth_mult: float = _player_stealth_mult(player)
	if stealth_mult <= 0.0:
		return false   # C.4: hidden in a closet - cannot be seen
	var to_player: Vector3 = player.global_position - global_position
	var dist: float = to_player.length()
	if dist > view_distance * stealth_mult * _senses_mult(global_position):
		return false
	# Field of view
	var fwd := -global_transform.basis.z
	if rad_to_deg(fwd.angle_to(Vector3(to_player.x, 0, to_player.z).normalized())) > view_angle_deg * 0.5:
		return false
	# World surfaces and the solid blockers on closed interactive doors.
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.5, 0),
		player.global_position + Vector3(0, _player_sight_height(player), 0),
		1 | Interactable.SOLID_BLOCK_LAYER)
	var hit := space.intersect_ray(query)
	return hit.is_empty()

## [P2-05] The one hook for the Chilla dulling: 1.0 unless a ChillaMechanic is in the tree and this Guest stands in a room
## where a diya was snuffed or a knot cut. Scales sight range and hearing radius only.
func _senses_mult(at: Vector3) -> float:
	if not is_inside_tree():
		return 1.0
	var m := get_tree().get_first_node_in_group("chilla_mechanic")
	return 1.0 if m == null else float(m.call("senses_mult", at))

## C.4: crouching / hiding shrink how far away the player can be noticed.
func _player_stealth_mult(player: Node) -> float:
	if player != null and player.has_method("get_stealth_visibility"):
		return float(player.call("get_stealth_visibility"))
	return 1.0

func _player_sight_height(player: Node) -> float:
	if player != null and player.has_method("get_sight_height"):
		return float(player.call("get_sight_height"))
	return 1.2

func _player_is_hidden() -> bool:
	var player = Game.player
	return player != null and bool(player.get("hidden_in_spot"))

const CHASE_LOST_GRACE: float = 1.5
var _chase_lost_t: float = 0.0

## Clear world line to the player within view range, ignoring the facing cone (used only while chasing).
func _has_clear_line_to_player() -> bool:
	var player = Game.player
	if player == null:
		return false
	var sm: float = _player_stealth_mult(player)
	if sm <= 0.0 or global_position.distance_to(player.global_position) > view_distance * maxf(sm, 0.6):
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), player.global_position + Vector3(0, _player_sight_height(player), 0), 1 | Interactable.SOLID_BLOCK_LAYER)
	return space.intersect_ray(q).is_empty()

## Like _can_see_player but ignores layer 1 occlusion â€” used when the Guest is
## right outside the player's hide spot (doorway peek).
func _can_see_player_through_hide() -> bool:
	var player = Game.player
	if player == null or not bool(player.get("hidden_in_spot")) or not _saw_hide_entry:
		return false
	var to_player: Vector3 = player.global_position - global_position
	if to_player.length() > 4.0:
		return false
	var fwd := -global_transform.basis.z
	if rad_to_deg(fwd.angle_to(Vector3(to_player.x, 0, to_player.z).normalized())) > view_angle_deg * 0.5:
		return false
	return _can_see_player_raw()

func _enter_chase() -> void:
	if not is_blackout_active():
		return
	# the guaranteed quiet after a chase or a retreat: he searches, he does not run you down again (unless you walk into him)
	if state != State.CHASE and Time.get_ticks_msec() / 1000.0 < _quiet_until and Game.player != null \
			and global_position.distance_to(Game.player.global_position) > 3.0:
		return
	if state != State.CHASE:
		state = State.CHASE
		_lunging = false
		_behavior.end_patience()
		_behavior.stop_stalk()
		_stalking = false
		_patience_for_player = false

## Pacing, after Alien: Isolation's menace gauge and Outlast 2's chase rhythm (docs/research/STALKER_AI.md, items 2, 3,
## 13, 14). The menace rises while he is close and seen (+12/s) or chasing (+20/s) and falls 5/s otherwise. A chase ends
## after CHASE_CAP_SEC, or at full menace he breaks off and searches somewhere else; then CHASE_QUIET_SEC (or a 25-40 s
## retreat) with no new chase, so the hunt has rests instead of one exhausting run. Shared as Engine meta
## "hunter_menace" (0..100) for the sound.
const CHASE_CAP_SEC := 35.0
const CHASE_QUIET_SEC := 40.0
var menace: float = 0.0
var _chase_t: float = 0.0
var _quiet_until: float = 0.0
var _menace_ray_t: float = 0.0
var _menace_seen: bool = false
var _head_look: SkeletonModifier3D = null
## Chachu's signature movement (scripts/characters/uncle_gait.gd): limp, the head tilt before the chase, the bursts.
const STARE_SEC := 0.8          # his recognition freeze: long enough for the whole tilt (other guests: FREEZE_DURATION)
const TILT_HOLD_SEC := 2.0
const BURST_SEC := 0.4
const BURST_MIN_DIST := 4.0     # never a burst that decides a catch: only while you are well ahead
var _gait: SkeletonModifier3D = null
var _burst_left := 0.0
var _burst_cd := 3.0
var _anim_scale_base := 1.0
var _tilt_until := 0.0


## The tilt rides the sight freezes (the first look, the recognition beat): it rolls in while he stands and stares and
## holds TILT_HOLD_SEC into the chase. Out of a chase the limp is back and the burst clock rewinds.
func _tick_gait() -> void:
	if _gait == null or not is_instance_valid(_gait):
		return
	var now := float(Time.get_ticks_msec()) / 1000.0
	if now < _freeze_until:
		_tilt_until = _freeze_until + TILT_HOLD_SEC
	_gait.set("tilt", now < _tilt_until)
	if state != State.CHASE:
		_burst_left = 0.0
		_burst_cd = randf_range(2.5, 4.0)
		_gait.set("limp", 1.0)

func _menace_gain_mult() -> float:
	var diff: String = str(Game.selected_difficulty) if Game != null else "normal"
	match diff:
		"practice", "easy":
			return 0.7
		"hard":
			return 1.3
		"nightmare":
			return 1.5
	return 1.0


func _tick_menace(delta: float) -> void:
	var player = Game.player if Game != null else null
	if player == null or not is_blackout_active():
		return
	var d: float = global_position.distance_to((player as Node3D).global_position)
	_menace_ray_t -= delta
	if _menace_ray_t <= 0.0:
		_menace_ray_t = 0.2   # the line-of-sight ray 5 times a second, not every frame
		_menace_seen = d < 6.0 and _has_clear_line_to_player()
	if _head_look != null and is_instance_valid(_head_look):
		# eyes on you while he sees you (and through a chase); a quick glance back when you are close and he isn't
		var watch := _menace_seen or state == State.CHASE or (d < 3.0 and state != State.DORMANT)
		_head_look.set("want", 1.0 if watch else 0.0)
		_head_look.set("target", (player as Node3D).global_position + Vector3(0, 1.55, 0))
	var gain := 20.0 if state == State.CHASE else (12.0 if _menace_seen else 0.0)
	menace = clampf(menace + (gain * _menace_gain_mult() if gain > 0.0 else -5.0) * delta, 0.0, 100.0)
	Engine.set_meta("hunter_menace", menace)
	if state != State.CHASE:
		_chase_t = 0.0
		return
	_chase_t += delta
	if d < 3.0:
		return   # within reach: the chase ends in a catch, not a retreat
	if _chase_t > CHASE_CAP_SEC or menace >= 100.0:
		_break_off(menace >= 100.0)


## He stops running: searches away from the player for a while (a retreat at full menace, a quiet spell after a long chase).
func _break_off(retreat: bool) -> void:
	var now := float(Time.get_ticks_msec()) / 1000.0
	var hold := randf_range(25.0, 40.0) if retreat else CHASE_QUIET_SEC
	hold /= _menace_gain_mult()   # easy: longer rests, hard: shorter
	_quiet_until = now + hold
	menace = 35.0
	_chase_t = 0.0
	_lunging = false
	_stalking = false
	_patience_for_player = false
	var player = Game.player
	var away: Vector3 = global_position
	if player != null:
		var off: Vector3 = global_position - (player as Node3D).global_position
		off.y = 0.0
		away = global_position + (off.normalized() * 6.0 if off.length() > 0.1 else Vector3.ZERO)
	_build_spot_queue(away)
	_search_started_at = now
	state = State.SEARCH
	_state_timer = minf(hold, 18.0)


## Multiplier applied to patrol_speed + chase_speed at runtime. Called from
## scare_scheduler via call_group("guest", "set_speed_multiplier", 1.15) when
## we enter Act 4, and from guest_behavior difficulty scaling when NG+ is on.
var _speed_multiplier: float = 1.0
# Granny-style pre-game difficulty speed scale (set in _ready from
# Game.selected_difficulty). Multiplies into the effective speeds independent
# of _speed_multiplier so Act-4 / NG+ scaling can't overwrite it.
var _difficulty_speed_mult: float = 1.0
# True in PRACTICE mode — the Guest is disabled entirely (Uncle Nadeem is not home).
var _practice_mode: bool = false
func set_speed_multiplier(mul: float) -> void:
	_speed_multiplier = maxf(0.1, mul)

## Granny-style pre-game difficulty (set by main_menu's setup panel). PRACTICE
## removes the Guest from the world entirely so the player can explore safely;
## HARD / NIGHTMARE scale the effective patrol + chase speed.
func _apply_difficulty_settings() -> void:
	var diff := "normal"
	if Game != null:
		diff = str(Game.selected_difficulty)
	match diff:
		"practice":
			_practice_mode = true
			visible = false
			set_physics_process(false)
			collision_layer = 0
			collision_mask = 0
		"hard":
			_difficulty_speed_mult = 1.2
		"nightmare":
			_difficulty_speed_mult = 1.4
		_:
			_difficulty_speed_mult = 1.0

## Memory-tier chase bump. Tier 4 catches = +18%, tier 5 = +28%. Higher tiers
## stay at +28% (the Guest doesn't keep accelerating indefinitely â€” just stays
## "faster than before"). The bump stacks on top of _speed_multiplier.
func _memory_chase_bump() -> float:
	if catches_per_run >= MEMORY_TIER_VERBAL:
		return 1.28
	if catches_per_run >= MEMORY_TIER_VERBAL - 1:
		return 1.18
	return 1.0

func _effective_patrol_speed() -> float:
	# Patrol speed gets a tiny memory bump too so the Guest feels more "on you"
	# in the late game without becoming unfair.
	var mem_bump: float = 1.0
	if catches_per_run >= MEMORY_TIER_VERBAL:
		mem_bump = 1.05
	# Fatigue stacks last: once tired, the Guest gets slower regardless of how
	# aggressive hunt state has made him otherwise.
	return patrol_speed * _speed_multiplier * _difficulty_speed_mult * mem_bump * fatigue_speed_mult()

func _effective_chase_speed() -> float:
	return chase_speed * _speed_multiplier * _difficulty_speed_mult * _memory_chase_bump() * fatigue_speed_mult()

## [P0-09] Every chase must be winnable: whatever stacks on top (difficulty, memory bump, variant, personality,
## corridor hunt, the no-limp burst), he never moves faster than CHASE_SPRINT_CAP x the player's full sprint.
## Nightmare at 3 catches used to reach 4.2 x 1.4 x 1.18 = 6.9 m/s against a 4.76 m/s sprint.
const CHASE_SPRINT_CAP := 0.88
var last_chase_speed: float = 0.0   # the speed applied on the last chase tick (fairness checks read it)

func player_sprint_speed() -> float:
	var p: Node = Game.player if Game != null else null
	if p != null and is_instance_valid(p) and p.get("walk_speed") != null and p.get("sprint_multiplier") != null:
		return float(p.get("walk_speed")) * float(p.get("sprint_multiplier"))
	return 2.8 * 1.7   # player_controller.gd defaults

func chase_speed_cap() -> float:
	return CHASE_SPRINT_CAP * player_sprint_speed()

func _fair_speed(v: float) -> float:
	return minf(v, chase_speed_cap())

## C.5: called by the shotgun. The Guest is knocked back, plays the grab/flinch clip and is helpless for `seconds`.
var _stagger_t: float = 0.0
func stagger(seconds: float, from_pos: Vector3 = Vector3.INF) -> void:
	_stagger_t = maxf(_stagger_t, seconds)
	_lunging = false
	if from_pos != Vector3.INF:
		var away := global_position - from_pos
		away.y = 0.0
		if away.length() > 0.01:
			velocity.x = away.normalized().x * 5.0
			velocity.z = away.normalized().z * 5.0
	# The flinch plays, but its step-back is not added to the physics: the knockback above already owns velocity for the
	# stagger, and a step-back on top of it would cut the shotgun knock short.
	_play_clip_direct(&"flinch", false, 0.08)
	print("[GUEST] staggered for %.1fs" % seconds)

func _end_stagger() -> void:
	_stagger_t = 0.0
	var player = Game.player
	if player != null:
		_last_known_player_pos = player.global_position
		_stalking = false
		_patience_for_player = false
		state = State.CHASE   # he gets back up and comes straight for the shooter
		_target_point = player.global_position

func _catch_player() -> void:
	if bool(get_meta("story_cinematic_lock", false)):
		return
	# [20 Nov bug hunt] one catch at a time: his physics comes back ~1 s into the catch card and the 4 s recovery ran
	# out while the player still stood in front of him - a second catch (audio replayed, catches double-counted, on
	# the last night the bad ending re-triggered)
	is_blackout_active()   # refreshes the cached director
	if is_instance_valid(_sqd_ref) and (bool(_sqd_ref.get("_catch_active")) or bool(_sqd_ref.get("game_ended"))):
		return
	if _player_safe():
		return
	# The director runs PROCESS_MODE_ALWAYS, so its proximity grab still reaches here
	# while the note reader / keypad / pause menu owns the tree pause.
	if Game != null and Game.has_method("is_ui_open") and Game.is_ui_open():
		return
	# Proximity callbacks also reach here: distance alone permits grabs through
	# a closed door or the floor above the cellar stairs.
	if not _has_clear_line_to_player():
		return
	if _stagger_t > 0.0:
		return
	if _player_is_hidden():
		return   # C.4: a concealed player cannot be grabbed until the Guest actually finds them
	# Arm the local recovery before state changes, counter updates, or the
	# GameManager handoff can interrupt this sequence.
	if not _schedule_catch_recovery():
		return

	# Do not advertise an active chase while the Guest is recovering.
	state = State.DORMANT
	_stalking = false
	_patience_for_player = false
	set_physics_process(false)
	_play_clip_direct(&"grab", false)

	# GuestBehavior owns the only catch increment. This field is derived for
	# the existing tier helpers and is not an independent counter.
	_behavior.note_player_caught()
	catches_per_run = _behavior.catch_count()
	if _personality:
		_personality.register_catch()
	# Catch is the strongest "contact" possible â€” reset the fatigue clock so
	# the next night doesn't start with the Guest already tired.
	_register_guest_contact()
	# [P1-10] mercy window: after a catch he searches instead of running you down again for a few seconds
	# (unless the player walks right back into him, see _enter_chase)
	_quiet_until = maxf(_quiet_until, float(Time.get_ticks_msec()) / 1000.0 + CATCH_MERCY_SEC)
	_notify_tutorial("on_first_catch")   # [P1-11] a catch costs the item in hand: taught once

	# Preserve the existing tiered line and destination selection.
	var line: String = _catch_line_for_tier(catches_per_run)
	# Variant override: each Guest variant has its own whispered catch line
	# (Watcher, Hider, Crawler). Only override on the first catch (tier 1)
	# so memory-tier escalation still rules the late game.
	if catches_per_run <= 1:
		var variant_line: String = _variant_catch_line()
		if variant_line != "":
			line = variant_line
	_respawn_override = _respawn_for_tier(catches_per_run)
	# The setters remain optional until the respawn handoff contract is settled.
	if Game != null and Game.has_method("set_catch_respawn_override"):
		Game.call("set_catch_respawn_override", _respawn_override)

	# Contact moment: his voice speaks at the blackout's edge. The "catch" id
	# routes through Audio's override loader, so a recorded
	# voice/custom/catch.ogg replaces the procedural synth with no code edits.
	preload("res://scripts/audio/recorded_sfx.gd").play_at(self, "monster_catch_shift", -4.0)
	if Audio != null and Audio.has_method("play_voice"):
		Audio.call("play_voice", "catch", -2.0)

	# C.3: while the story director is running its stealth chapter it owns the catch presentation and the
	# checkpoint respawn (Game.on_player_caught would send the player back to the world spawn point).
	var director = get_tree().root.find_child("StoryQuestDirector", true, false)
	# [P0-09] one catch path: from UPSTAIRS_STARTLE (13) on, the director owns every catch (card, strike budget in the
	# captive chapter, story-aware respawn); Game.on_player_caught only handles the early stages.
	if director != null and director.has_method("on_guest_caught") and int(director.get("current_stage")) >= 13:
		director.call("on_guest_caught")
	elif Game != null and Game.has_method("on_player_caught"):
		Game.call("on_player_caught", line)
	else:
		push_warning("[GuestAI] No catch handler available (Game.on_player_caught / StoryQuestDirector.on_guest_caught).")


func _schedule_catch_recovery() -> bool:
	if _catch_recovery_pending:
		return false
	if _catch_recovery_timer == null or not is_instance_valid(_catch_recovery_timer):
		_catch_recovery_timer = Timer.new()
		_catch_recovery_timer.name = "CatchRecoveryTimer"
		_catch_recovery_timer.one_shot = true
		_catch_recovery_timer.wait_time = CATCH_RECOVERY_SECONDS
		_catch_recovery_timer.ignore_time_scale = true
		_catch_recovery_timer.timeout.connect(_recover_after_catch)
		add_child(_catch_recovery_timer)
	else:
		_catch_recovery_timer.stop()
	_catch_recovery_timer.start(CATCH_RECOVERY_SECONDS)
	_catch_recovery_pending = true
	return true


func _recover_after_catch() -> void:
	if not _catch_recovery_pending:
		return
	_catch_recovery_pending = false
	if _catch_recovery_timer != null and is_instance_valid(_catch_recovery_timer):
		_catch_recovery_timer.stop()
	if not is_inside_tree():
		return
	if Game != null and bool(Game.get("_story_ending_active")):
		return
	state = State.DORMANT
	_lunging = false
	_state_timer = randf_range(dormant_time.x, dormant_time.y)
	# Re-enable physics before optional cleanup calls so no later failure can
	# leave the Guest permanently disabled.
	set_physics_process(true)
	if _behavior:
		_behavior.end_patience()
		_behavior.stop_stalk()
	_stalking = false
	_patience_for_player = false
	_respawn_override = Vector3.INF
	if Game != null and Game.has_method("clear_catch_respawn_override"):
		Game.call("clear_catch_respawn_override")

## Tier-aware catch dialogue. Returns the line the Guest whispers (or, on
## tier 2, the silent beat that will be skipped by Game.show_message when the
## string is empty).
func _catch_line_for_tier(n: int) -> String:
	if n >= MEMORY_TIER_WARM and line_catch_warm != "":
		return line_catch_warm
	if n == 2:
		# 2nd catch: no spoken line. The chair, the plate, the silence.
		# Return an empty string so Game.show_message quietly queues nothing.
		return line_catch_second
	# Tier 1, 3 (Ending B), 4-9 â€” fall back to the canonical catch line.
	return line_catch

## Tier-aware respawn destination. Tier 1 = bedroom; tier 2+ = the dining
## chair. Returns Vector3.INF if no specific target (Game uses the respawn
## point as the default).
func _respawn_for_tier(n: int) -> Vector3:
	if n <= 1:
		# Bed â€” use the respawn_point group if present (set up in house.tscn).
		var respawn: Node = get_tree().get_first_node_in_group("respawn_point")
		if respawn is Node3D:
			return (respawn as Node3D).global_position
		return Vector3.INF
	# Tier 2+: dining chair.
	var chair: Node = get_tree().get_first_node_in_group("dinner_chair")
	if chair is Node3D:
		return (chair as Node3D).global_position
	# [P0-09] no hard-coded chair position (it is not a valid spot in the captive house): Vector3.INF lets the catch
	# handler use its own respawn point.
	push_warning("[GuestAI] no dinner_chair node: the catch uses the handler's own respawn point")
	return Vector3.INF

## Public reset hook â€” called by Game.reset_run() at the start of every new
## night so the Guest forgets the previous run's catch count.
func reset_run_memory() -> void:
	catches_per_run = 0
	_respawn_override = Vector3.INF
	# Run-scoped scene state: encounters restart their once-per-run budget,
	# and the first-look reveal is available again for the new night.
	_encounters_fired_mask = 0
	_encounter_last_fire_time = -10000.0
	_encounter_idle_clock = 0.0
	_active_encounter = -1
	_encounter_phase = 0
	_encounter_beat_done = false
	_first_look_done = false
	_reveal_face_player = false
	_soldier_salute_timer = 0.0

# --- First-look reveal (once per run) --------------------------------------------
## The first time both of them register each other this run: the Guest stops,
## turns his whole body toward the player, holds the look for ~1.6 s, fires
## the recognition "oh" (non-verbal â€” the 3-line spoken cap stands), then
## moves again. Replaces the tiny 0.4s stale-gap freeze blip for that one
## moment; the blip stays for every later recognition.
const FIRST_LOOK_RANGE_M: float = 12.0
const FIRST_LOOK_HOLD_S: float = 1.6
var _first_look_done: bool = false
var _reveal_face_player: bool = false


## Returns true when the reveal fired this frame (so the caller can suppress
## the 0.4 s blip rather than double-freezing the body).
func _maybe_first_look_reveal(now: float) -> bool:
	if _first_look_done:
		return false
	var player = Game.player
	if player == null:
		return false
	if not _can_see_player():
		return false
	if global_position.distance_to(player.global_position) > FIRST_LOOK_RANGE_M:
		return false
	_first_look_done = true
	_reveal_face_player = true
	_freeze_until = now + FIRST_LOOK_HOLD_S
	if _vocalizer:
		_vocalizer.try_recognize()
	if _variant == GuestVariant.SOLDIER:
		_soldier_salute_timer = SOLDIER_SALUTE_DURATION
	return true

## State snapshot for paranoid_events / debug overlays. Backwards-compatible:
## legacy code expects the bare state name ("DORMANT"/"CHASE"/...), so we prefix
## the count only when the call site opts in via has_method("get_state_extended")
## or by checking for the catches field directly.
func get_state() -> String:
	var raw = STATE_NAMES.get(state, "UNKNOWN")
	var base: String = str(raw)
	return base
## Extended snapshot â€” string with catch count appended (e.g. "CHASE|3").
## Systems that want to react to the catch-memory tier can call this instead.
func get_state_extended() -> String:
	var base := get_state()
	return "%s|%d" % [base, catches_per_run]

# --- Hunt Modes ------------------------------------------------------------------
## Tick all 3 hunt modes each frame:
##   - DORMANT_HUNT: triggers when player camps 5min in a small area
##   - CORRIDOR_HUNT: triggers when 3+ noise events fire within 60s
##   - HIDE_HUNT: triggers when a noise comes from a hiding spot
## Each mode runs for its duration, boosts personality aggression, and biases
## the patrol / chase target selection. Modes stack (Guest gets meanier).
func _tick_hunt_modes(delta: float) -> void:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	# --- DORMANT_HUNT trigger: player camping in one place for 5+ minutes
	if state != State.CHASE and Game.player:
		var p_pos: Vector3 = Game.player.global_position
		if _room_camp_anchor == Vector3.INF:
			_room_camp_anchor = p_pos
			_room_camp_timer = 0.0
		elif p_pos.distance_to(_room_camp_anchor) <= ROOM_STILL_RADIUS:
			_room_camp_timer += delta
			if _room_camp_timer >= ROOM_STILL_TIME:
				# Player has been in this room for 5 minutes â€” the Guest
				# learns the room and starts patrolling it preferentially.
				_hunt_dormant_room_center = _room_camp_anchor
				if _active_hunt_mode != HuntMode.DORMANT_HUNT:
					_enter_hunt_mode(HuntMode.DORMANT_HUNT)
					_hunt_dormant_timer = HUNT_DORMANT_DURATION
		else:
			# Player moved outside the camp radius â€” reset anchor.
			_room_camp_anchor = p_pos
			_room_camp_timer = 0.0
	# Drop expired mode timers.
	if _active_hunt_mode == HuntMode.DORMANT_HUNT:
		_hunt_dormant_timer -= delta
		if _hunt_dormant_timer <= 0.0:
			_exit_hunt_mode(HuntMode.DORMANT_HUNT)
	elif _active_hunt_mode == HuntMode.CORRIDOR_HUNT:
		_hunt_corridor_timer -= delta
		if _hunt_corridor_timer <= 0.0:
			_exit_hunt_mode(HuntMode.CORRIDOR_HUNT)
	elif _active_hunt_mode == HuntMode.HIDE_HUNT:
		_hunt_hide_timer -= delta
		if _hunt_hide_timer <= 0.0:
			_exit_hunt_mode(HuntMode.HIDE_HUNT)
	# Prune the noise window (used by CORRIDOR_HUNT trigger) â€” keep only
	# entries within CORRIDOR_HUNT_NOISE_WINDOW seconds.
	while not _recent_noise_times.is_empty() and (now - _recent_noise_times[0]) > CORRIDOR_HUNT_NOISE_WINDOW:
		_recent_noise_times.remove_at(0)

## Enter a hunt mode: bump personality aggression and clear any prior mode
## (we only track one active mode at a time â€” Guest picks the most dangerous).
func _enter_hunt_mode(mode: HuntMode) -> void:
	if _active_hunt_mode == mode:
		return
	# Exit the prior mode cleanly so we don't stack aggression boosts.
	if _active_hunt_mode != HuntMode.NONE:
		_exit_hunt_mode(_active_hunt_mode)
	_active_hunt_mode = mode
	if _personality:
		match mode:
			HuntMode.DORMANT_HUNT:
				_personality.aggression = clampf(_personality.aggression + HUNT_DORMANT_AGGRESSION, 0.0, 1.0)
			HuntMode.CORRIDOR_HUNT:
				_personality.aggression = clampf(_personality.aggression + HUNT_CORRIDOR_AGGRESSION, 0.0, 1.0)
			HuntMode.HIDE_HUNT:
				_personality.aggression = clampf(_personality.aggression + HUNT_HIDE_AGGRESSION, 0.0, 1.0)

## Exit a hunt mode: drop the aggression boost and reset mode-specific state.
func _exit_hunt_mode(mode: HuntMode) -> void:
	if _active_hunt_mode != mode:
		return
	if _personality:
		match mode:
			HuntMode.DORMANT_HUNT:
				_personality.aggression = clampf(_personality.aggression - HUNT_DORMANT_AGGRESSION, 0.0, 1.0)
				_hunt_dormant_room_center = Vector3.INF
			HuntMode.CORRIDOR_HUNT:
				_personality.aggression = clampf(_personality.aggression - HUNT_CORRIDOR_AGGRESSION, 0.0, 1.0)
				_hunt_corridor_targets.clear()
				_hunt_corridor_index = 0
			HuntMode.HIDE_HUNT:
				_personality.aggression = clampf(_personality.aggression - HUNT_HIDE_AGGRESSION, 0.0, 1.0)
				_hunt_hide_origin = Vector3.INF
				_hunt_hide_focus = null
				_hunt_hide_targets.clear()
				if _behavior and _behavior.has_method("end_hide_hunt"):
					_behavior.end_hide_hunt()
	_active_hunt_mode = HuntMode.NONE

## DORMANT_HUNT â€” returns a target near the player's camped room. The Guest
## patrols around the camp, swaying between a few anchor points.
func _hunt_dormant_target() -> Vector3:
	if _hunt_dormant_room_center == Vector3.INF:
		return Vector3.INF
	# Cycle through 3 jittered points around the camp so we don't just
	# stand still at one spot. Refresh every HUNT_DORMANT_DURATION / 3 seconds.
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if (now - _hunt_dormant_visit_time) >= (HUNT_DORMANT_DURATION / 3.0):
		_hunt_dormant_visit_time = now
	# Pick an angle slot (3 slots around the camp).
	var slot: int = int(now / (HUNT_DORMANT_DURATION / 3.0)) % 3
	var angle: float = (float(slot) / 3.0) * TAU
	var offset: Vector3 = Vector3(cos(angle), 0, sin(angle)) * 2.5
	return _clamp_outside_bedroom(_hunt_dormant_room_center + offset)

## CORRIDOR_HUNT â€” pick the next door position in the queue to head to.
## Returns Vector3.INF if the queue is empty.
func _hunt_corridor_next_target() -> Vector3:
	if _hunt_corridor_targets.is_empty():
		# Re-queue every door in the house.
		_hunt_corridor_targets.clear()
		_hunt_corridor_index = 0
		for n in get_tree().get_nodes_in_group("door"):
			if n is Node3D:
				_hunt_corridor_targets.append((n as Node3D).global_position)
		if _hunt_corridor_targets.is_empty():
			return Vector3.INF
	if _hunt_corridor_index >= _hunt_corridor_targets.size():
		_hunt_corridor_index = 0  # loop
	var pt: Vector3 = _hunt_corridor_targets[_hunt_corridor_index]
	_hunt_corridor_index += 1
	return _clamp_outside_bedroom(pt)

## Public: which hunt mode is currently active (or NONE).
func get_active_hunt_mode() -> HuntMode:
	return _active_hunt_mode

## Force-enter a hunt mode (test seam / scare scheduler hook).
func trigger_hunt_mode(mode: HuntMode) -> void:
	match mode:
		HuntMode.DORMANT_HUNT:
			if _hunt_dormant_room_center == Vector3.INF and Game.player:
				_hunt_dormant_room_center = Game.player.global_position
			_enter_hunt_mode(HuntMode.DORMANT_HUNT)
			_hunt_dormant_timer = HUNT_DORMANT_DURATION
		HuntMode.CORRIDOR_HUNT:
			_enter_hunt_mode(HuntMode.CORRIDOR_HUNT)
			_hunt_corridor_timer = HUNT_CORRIDOR_DURATION
		HuntMode.HIDE_HUNT:
			_enter_hunt_mode(HuntMode.HIDE_HUNT)
			_hunt_hide_timer = HUNT_HIDE_DURATION

## Record a noise event so the CORRIDOR_HUNT trigger can count them in a window.
func _record_noise_event() -> void:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	_recent_noise_times.append(now)
	# Drop entries outside the window â€” keeps the array small.
	while not _recent_noise_times.is_empty() and (now - _recent_noise_times[0]) > CORRIDOR_HUNT_NOISE_WINDOW:
		_recent_noise_times.remove_at(0)
	# Trigger CORRIDOR_HUNT when we hit the count threshold inside the window.
	if _recent_noise_times.size() >= CORRIDOR_HUNT_NOISE_COUNT and _active_hunt_mode != HuntMode.CORRIDOR_HUNT:
		_enter_hunt_mode(HuntMode.CORRIDOR_HUNT)
		_hunt_corridor_timer = HUNT_CORRIDOR_DURATION

## Check whether a noise came from a hiding spot and, if so, start HIDE_HUNT
## to patrol nearby hiding spots for the duration of the mode timer.
func _check_hide_hunt_trigger(noise_pos: Vector3, loudness: float) -> void:
	# Only react to medium-loud noises (a footstep isn't enough; knocking yes).
	if loudness < 0.4:
		return
	# Find the nearest hiding spot to the noise origin.
	var best: Node3D = null
	var best_d: float = INF
	for n in get_tree().get_nodes_in_group("hiding_spot"):
		if not (n is Node3D):
			continue
		var d: float = noise_pos.distance_to((n as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = n
	# Only trigger if the noise was close to a hide spot (within 6m).
	if best == null or best_d > 6.0:
		return
	_hunt_hide_origin = noise_pos
	_hunt_hide_focus = best
	# Build the local list used by _hunt_hide_next_target (kept in sync with
	# the behavior module so wander fallback has it too).
	_hunt_hide_targets.clear()
	for n in get_tree().get_nodes_in_group("hiding_spot"):
		if not (n is Node3D):
			continue
		var nd: float = noise_pos.distance_to((n as Node3D).global_position)
		if nd <= 12.0:
			_hunt_hide_targets.append(n)
	# Engage HIDE_HUNT (delegate cluster build to the behavior module so the
	# patrol cluster and its cycling live there).
	if _behavior and _behavior.has_method("begin_hide_hunt"):
		_behavior.begin_hide_hunt(noise_pos, best)
	_enter_hunt_mode(HuntMode.HIDE_HUNT)
	_hunt_hide_timer = HUNT_HIDE_DURATION

## HIDE_HUNT â€” pick the next hide spot in the patrol queue (cycling). Returns
## Vector3.INF if the queue is empty.
func _hunt_hide_next_target() -> Vector3:
	if _hunt_hide_targets.is_empty():
		return Vector3.INF
	# Round-robin based on current time so we keep moving between spots.
	var idx: int = int(float(Time.get_ticks_msec()) / 1000.0) % _hunt_hide_targets.size()
	var spot: Node3D = _hunt_hide_targets[idx]
	if spot == null:
		return Vector3.INF
	return _clamp_outside_bedroom(spot.global_position)

# --- Noise ----------------------------------------------------------------------
## [P1-11] Forward a first-use teaching moment to the tutorial overlay (it shows each hint once).
func _notify_tutorial(method: String) -> void:
	if Game == null or not Game.has_method("get_tutorial_overlay"):
		return
	var ov: Object = Game.call("get_tutorial_overlay")
	if ov != null and ov.has_method(method):
		ov.call(method)


## Called by Game.emit_noise() â€” footprints, sprinting, loud objects.
func on_noise(position: Vector3, loudness: float) -> void:
	if in_safe_zone(position):
		return
	_last_heard_t = float(Time.get_ticks_msec()) / 1000.0   # [P1-10] heard, for the hide-entry check
	if loudness >= 0.5:
		_notify_tutorial("on_first_noise")   # [P1-11] a sound he can hear: taught once
	# Always feed personality: sprint / loud objects spike curiosity to 1.0
	# and bump aggression. Quiet footsteps only nudge curiosity.
	if _personality:
		_personality.register_noise(loudness)
		if loudness >= 1.0:
			_personality.register_player_sprint()
	# Hunt-mode triggers: feed CORRIDOR_HUNT + HIDE_HUNT detectors.
	_record_noise_event()
	_check_hide_hunt_trigger(position, loudness)
	# Improvement #2: feed the sound-triangulation buffer so the Guest can
	# estimate the source when multiple noises arrive.
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if _behavior:
		_behavior.record_sound_sample(position, loudness, now)
	if state == State.CHASE:
		return
	# Apply difficulty escalation.
	var hear: float = hearing_radius
	if _behavior.times_caught_seen >= 2:
		hear += 2.0
	# Persona hearing: the Long Shadow leans over doors; the Older Memory
	# misses what every outsider catches; the Mourned hears everything.
	hear *= _variant_hearing_mult()
	hear *= _senses_mult(global_position)
	var dist := global_position.distance_to(position)
	var effective := hear * loudness
	if dist <= effective:
		# Improvement #2: prefer the triangulated source when we have enough
		# samples (the weighted centroid is closer to the true origin).
		var source_pos: Vector3 = position
		if _behavior:
			var tri: Vector3 = _behavior.triangulate_sound_source()
			if tri != Vector3.INF:
				source_pos = tri
		_target_point = source_pos
		_last_known_player_pos = source_pos
		_behavior.note_noise_event()
		# Switch to SEARCH so we spiral / stalk / wait instead of beelining.
		state = State.SEARCH
		_state_timer = 14.0
		_behavior.start_spiral_search(source_pos)
		_behavior.end_patience()
		_behavior.stop_stalk()
		_stalking = false
		_patience_for_player = false
		# Also: if the player has used the same hide spot multiple times,
		# go there first after 3+ catches.
		var pref: Node3D = _behavior.preferred_first_check()
		if pref != null:
			_behavior.begin_patience(pref)
			_patience_for_player = true
			_behavior.start_spiral_search(pref.global_position)
			_state_timer = 18.0
		if _nav.is_navigation_ready():
			_nav.navigate_to(source_pos)

	# Story line #3: "Shh. He's sleeping." â€” if the noise is loud enough AND
	# we're near Ravi's medical bed (group "ravi_bed"; may not exist yet).
	if loudness > 0.7:
		_maybe_shh_line(position)

func _maybe_shh_line(noise_pos: Vector3) -> void:
	# 5-minute gate (run-clock based, 300s)
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if (now - _last_shh_time) < 300.0:
		return
	# Only if there's a node in the ravi_bed group AND we're within 8m of it.
	var bed_group := get_tree().get_nodes_in_group("ravi_bed")
	if bed_group.is_empty():
		return
	var bed: Node3D = bed_group[0] as Node3D
	if bed == null:
		return
	if global_position.distance_to(bed.global_position) > 8.0:
		return
	_last_shh_time = now
	Game.show_message(line_shh, 2.5)

## Public: trigger the shh line on demand (e.g. from scare_scheduler).
## Returns true if the line fired.
func shh_line() -> bool:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if (now - _last_shh_time) < 300.0:
		return false
	var bed_group := get_tree().get_nodes_in_group("ravi_bed")
	if bed_group.is_empty():
		return false
	var bed: Node3D = bed_group[0] as Node3D
	if bed == null:
		return false
	if global_position.distance_to(bed.global_position) > 8.0:
		return false
	_last_shh_time = now
	Game.show_message(line_shh, 2.5)
	return true

## Story line #2 ("You left the door open, Arham.") â€” fires once per run if
## the player idles near the front door for 60s without opening it. The Guest
## doesn't need to be "near" the door for this gate; only the player does â€”
## the line is the Guest's comment on the player's behavior.
var _front_door_line_fired: bool = false
func _track_front_door_line(delta: float) -> void:
	if _front_door_line_fired:
		return
	var front := get_tree().get_first_node_in_group("front_door")
	if front == null or not (front is Node3D):
		return
	var player = Game.player
	if player == null:
		return
	# Only if player is near the front door.
	if player.global_position.distance_to((front as Node3D).global_position) > FRONT_DOOR_LINE_PROXIMITY:
		_idle_near_front_door = 0.0
		return
	_idle_near_front_door += delta
	if _idle_near_front_door >= FRONT_DOOR_LINE_IDLE_THRESHOLD:
		_front_door_line_fired = true
		_idle_near_front_door = 0.0
		# Deliver from the Guest's Model position so it feels like a whisper.
		Game.show_message(line_front_door, 3.0)

# --- Personality / vocalizer hooks -------------------------------------------

## Tracks how long the player has been still. When the threshold is crossed
## the Guest slows 20% and the vocalizer plays a weep (handled inside
## guest_vocalizer when DORMANT + within 4m). Also feeds the personality
## module so curiosity has somewhere to decay from.
## Also tracks hide-spot exits: when the player teleports from inside a
## hiding_spot to outside (>0.5m jump), bump curiosity / aggression.
func _track_player_stillness(delta: float) -> void:
	var player = Game.player
	if player == null:
		_last_player_pos = Vector3.INF
		return
	var pos: Vector3 = player.global_position
	if _last_player_pos == Vector3.INF:
		_last_player_pos = pos
		return
	# Detect large "exit hide" teleport (crawl-out is a real world-space jump).
	if pos.distance_to(_last_player_pos) > 0.7:
		# Big delta while the Guest is hunting = curiosity spike.
		if _personality and (_behavior.is_searching() or state == State.SEARCH):
			_personality.register_player_exited_hide()
	# Anything >0.05m/s counts as "moving" (idle bob is still >0 but tiny).
	if pos.distance_to(_last_player_pos) > 0.25:
		_player_still_timer = 0.0
		_last_player_pos = pos
		if _personality:
			_personality.register_player_moving()
		return
	_player_still_timer += delta
	_last_player_pos = pos
	if _personality:
		_personality.register_player_still(delta)

## Periodically (every DOOR_CHECK_INTERVAL seconds) check the nearest door.
## If it's closed and we're within 2m, play a doorknob jiggle. Also emits a
## recognition that the Guest "tried" the door â€” feeds patience drain.
func _check_door_test(delta: float) -> void:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if (now - _last_door_check_time) < DOOR_CHECK_INTERVAL:
		return
	_last_door_check_time = now
	# Find closest door
	var best_d: float = INF
	var best_node: Node3D = null
	for n in get_tree().get_nodes_in_group("door"):
		if not (n is Node3D):
			continue
		var d: float = global_position.distance_to((n as Node3D).global_position)
		if d < best_d:
			best_d = d
			best_node = n
	if best_node == null:
		return
	if best_d > 2.0:
		return
	# Closed?
	if "is_open" in best_node and bool(best_node.get("is_open")):
		return
	# Play a jiggle + nudge patience.
	if _vocalizer:
		_vocalizer.play_door_jiggle(best_node.global_position)
	if _personality:
		_personality.register_player_hiding(0.0)  # gentle patience drain

## Public: which variant is active this run (for debug overlays / save).
func get_guest_variant() -> int:
	return int(_variant)

## Public: human-readable name of the active variant.
func get_guest_variant_name() -> String:
	return String(VARIANT_NAMES.get(_variant, "UNKNOWN"))

## Pick the persona for this run. Grounded read: each night Arham remembers
## the Guest differently. Weighted random keeps the two plainest memories
## (Watcher/Hider) the most common; the intense distortions stay rarer. The
## enum ints are the save format â€” this only ever stores an existing member,
## never a new number.
func _assign_variant_for_run() -> void:
	if _variant_assigned:
		return
	_variant_assigned = true
	if variant_selection == VARIANT_SELECTION_DAY_OF_WEEK:
		# Deterministic per weekday: returning to the house on the same
		# weekday repeats the persona. Still an int from the enum set.
		var members: Array = GuestVariant.values()
		_variant = members[int(Time.get_datetime_dict_from_system()["weekday"]) % members.size()]
	else:
		# Weighted draw: WATCHER 3 / HIDER 3 / SICK 2 / LONG 1 / MOURNED 1 /
		# OLDER 2 / YOUNGER 2 / MARCHER 1 / TWICE-SEEN 1.
		var pool: Array[int] = [0, 0, 0, 1, 1, 1, 2, 2, 3, 4, 5, 5, 6, 6, 7, 8]
		_variant = pool[randi() % pool.size()]
	_apply_variant()


## Apply the active persona to the body: whole-rig scale on Visual, a
## ground-honest forward pitch on the model root, per-surface tint casts on
## the FBX materials, and the pinned ambient vocalization id. All values are
## memory-distortion safe: body horror mechanics (90Â° flop / hidden clone /
## visibility flicker) were retired, not re-implemented elsewhere.
func _apply_variant() -> void:
	if Game.is_authored_story_active():
		# Chachu keeps his authored human proportions and skin/costume materials.
		var story_visual: Node3D = get_node_or_null("Visual") as Node3D
		if story_visual != null:
			story_visual.scale = Vector3.ONE
		if _model != null:
			_model.rotation.x = 0.0
		if _vocalizer != null:
			_vocalizer.call("set_vocal_id", "breath")
		return
	var sc: Vector3 = VARIANT_SCALE.get(_variant, Vector3.ONE)
	var vis := get_node_or_null("Visual") as Node3D
	if vis != null:
		vis.scale = sc
	if _model != null:
		# A rigid model pitch after the facing correction tips the whole body
		# sideways and lifts its feet. Skeletal clips own the actual posture.
		_model.rotation.x = 0.0 if _anim_player != null else float(VARIANT_ROTATION_X.get(_variant, 0.0))
		var tint: Color = VARIANT_TINT.get(_variant, Color(1, 1, 1, 1))
		for child in _model.find_children("*", "MeshInstance3D", true, false):
			_apply_tint_to_mesh(child as MeshInstance3D, tint)
	if _vocalizer != null and _vocalizer.has_method("set_vocal_id"):
		_vocalizer.set_vocal_id(String(VARIANT_VOCAL_ID.get(_variant, "")))


var _ravi_shader_mats: Array[ShaderMaterial] = []

const RAVI_LIMB_SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float min_up = 0.0;
uniform float char_height = 1.8;
uniform float char_width = 0.6;
uniform float walk_phase = 0.0;
uniform float walk_amount = 0.0;
uniform vec3 tint_color = vec3(0.85, 0.82, 0.80);

varying float v_ny;
varying float v_nx;

void vertex() {
	float h = max(char_height, 0.001);
	float w = max(char_width * 0.5, 0.001);
	float ny = clamp((VERTEX.y - min_up) / h, 0.0, 1.0);
	float nx = VERTEX.x / w;
	v_ny = ny;
	v_nx = nx;

	vec3 p = VERTEX;
	float side = (p.x >= 0.0) ? 1.0 : -1.0;

	// Subtle outer-arm swing during walk/chase (arms are already relaxed at sides)
	if (ny > 0.46 && ny < 0.78 && abs(nx) > 0.55) {
		float sh_y = min_up + h * 0.76;
		float arm_w = smoothstep(0.55, 0.85, abs(nx)) * smoothstep(0.78, 0.50, ny);
		float arm_swing = -sin(walk_phase) * side * walk_amount * 0.22 * arm_w;
		float cs = cos(arm_swing);
		float ss = sin(arm_swing);
		float dy = p.y - sh_y;
		float dz = p.z;
		p.y = sh_y + dy * cs - dz * ss;
		p.z = dy * ss + dz * cs;
	}

	// Smooth lower-leg stride below knee/hip (ny < 0.38)
	if (ny < 0.38) {
		float hip_y = min_up + h * 0.38;
		float leg_w = smoothstep(0.38, 0.04, ny) * smoothstep(0.0, 0.12, abs(nx));
		float stride = sin(walk_phase) * side * walk_amount * 0.24 * leg_w;
		float cl = cos(stride);
		float sl = sin(stride);
		float ldy = p.y - hip_y;
		float ldz = p.z;
		p.y = hip_y + ldy * cl - ldz * sl;
		p.z = ldy * sl + ldz * cl;
	}

	VERTEX = p;
}

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	vec3 base = (tex.a > 0.05) ? tex.rgb : vec3(0.35, 0.28, 0.24);
	ALBEDO = base * tint_color;
	ROUGHNESS = 0.82;
	SPECULAR = 0.18;
}
"""

const RAVI_TEXTURE_PATH := "res://assets/characters/Uncle_Nadeem_monster_baked.png"
var face: Node = null

func _apply_tint_to_mesh(mesh_node: MeshInstance3D, tint: Color) -> void:
	if mesh_node == null or mesh_node.mesh == null:
		return
	var aabb: AABB = mesh_node.mesh.get_aabb()
	var sh := Shader.new()
	sh.code = RAVI_LIMB_SHADER_CODE
	var ravi_tex: Texture2D = null
	if ResourceLoader.exists(RAVI_TEXTURE_PATH):
		ravi_tex = load(RAVI_TEXTURE_PATH)
	for si in mesh_node.mesh.get_surface_count():
		var smat := ShaderMaterial.new()
		smat.shader = sh
		smat.set_shader_parameter("min_up", aabb.position.y)
		smat.set_shader_parameter("char_height", maxf(aabb.size.y, 0.001))
		smat.set_shader_parameter("char_width", maxf(aabb.size.x, 0.001))
		smat.set_shader_parameter("walk_phase", 0.0)
		smat.set_shader_parameter("walk_amount", 0.0)
		smat.set_shader_parameter("tint_color", Vector3(tint.r, tint.g, tint.b))
		if ravi_tex != null:
			smat.set_shader_parameter("albedo_texture", ravi_tex)
		mesh_node.set_surface_override_material(si, smat)
		if not _ravi_shader_mats.has(smat):
			_ravi_shader_mats.append(smat)


func _tick_variant(delta: float) -> void:
	if _soldier_salute_timer > 0.0:
		_soldier_salute_timer = maxf(0.0, _soldier_salute_timer - delta)


## Variant-aware patrol speed multiplier.
func _variant_patrol_mult() -> float:
	return float(VARIANT_PATROL_MULT.get(_variant, 1.0))


## Variant-aware chase speed multiplier.
func _variant_chase_mult() -> float:
	return float(VARIANT_CHASE_MULT.get(_variant, 1.0))


## Persona hearing ranges (the long-shadow leans over doors; the aged memory
## misses things every outsider hears).
func _variant_hearing_mult() -> float:
	match _variant:
		GuestVariant.TALL_ONE:
			return TALL_ONE_HEARING_MULT
		GuestVariant.OLD_MAN:
			return OLD_MAN_HEARING_MULT
		GuestVariant.BRIDE:
			return BRIDE_HEARING_MULT
		_:
			return 1.0


# --- Animation clip bridge ------------------------------------------------------
## If the model carries an AnimationPlayer (an FBX import may embed clips),
## the bridge plays a name-mapped clip per state and the hand-authored
## procedural motion is suppressed (the two would fight over model
## transforms). Clip names come from the enemy-pass manifest Â§6.2:
## TheUncle_AI_Review_Pack/07_ENEMY_SYSTEMS_PASS/03_GLM/. A missing or empty
## clip list is never an error â€” code-facing/lean/bob keeps the build alive.
var _anim_player: AnimationPlayer = null
var _anim_current: StringName = &""
var _lunging: bool = false
const LUNGE_WINDUP_SEC := 0.38
var _windup_left := 0.0

## P1-07 / P1-08: the AnimationTree driver (scripts/characters/uncle_anim_driver.gd), its LOD throttle
## (scripts/systems/anim_lod.gd) and the foot IK (scripts/characters/foot_ik.gd). With USE_ANIM_TREE off, or when any of
## them fails to load or set up, _anim_driver stays null and the clip bridge below drives the model exactly as before.
const USE_ANIM_TREE := true
const ANIM_DRIVER_SCRIPT := "res://scripts/characters/uncle_anim_driver.gd"
const ANIM_LOD_SCRIPT := "res://scripts/systems/anim_lod.gd"
const FOOT_IK_SCRIPT := "res://scripts/characters/foot_ik.gd"
var _anim_driver: Node = null
var _anim_lod: Node = null

const ANIM_CLIP_NAMES := {
	State.CHASE:     ["run", "sprint", "chase", "fast"],
	State.PATROL:    ["walk", "patrol"],
	State.SEARCH:    ["walk", "patrol"],
	State.DORMANT:   ["idle", "stand", "breath"],
	State.ENCOUNTER: ["idle", "stand", "stare"],
}


func _init_animation_bridge() -> void:
	if _model == null:
		return
	# C.2: the Mixamo model faces +X at identity (measured from the hip L-R vector) but this body moves
	# and looks along -Z (rotation.y = atan2(-x, -z)), so the Guest walked/chased sideways. Yaw the model
	# +90 deg so its front is the body's -Z.
	_model.rotation.y = deg_to_rad(90.0)
	for ap in _model.find_children("*", "AnimationPlayer", true, false):
		_anim_player = ap as AnimationPlayer
		break

	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "GuestAnimationPlayer"
		_model.add_child(_anim_player)

	_load_enemy_clip("idle", "res://assets/animations/guest_idle.glb")
	_load_enemy_clip("walk", "res://assets/animations/guest_walk.glb")
	_load_enemy_clip("chase", "res://assets/animations/guest_chase.glb")
	_load_enemy_clip("grab", "res://assets/animations/guest_grab.glb")
	# C.2: attack / lurk clips existed but were never loaded. Loaded now so they can be played
	# (play via _play_clip_direct("attack") / ("lurk")).
	_load_enemy_clip("attack", "res://assets/animations/guest_attack.glb")
	_load_enemy_clip("lurk", "res://assets/animations/guest_lurk.glb")
	# Retargeted locomotion/crouch keeps feet grounded; retain original grab
	# and attack articulation without the legacy sideways lurking pose.
	var library := _anim_player.get_animation_library("")
	for pair in [["idle", "idle"], ["walk", "walk"], ["chase", "run"], ["lurk", "crouch_idle"]]:
		if library.has_animation(pair[0]):
			library.remove_animation(pair[0])
		library.add_animation(pair[0], load("res://assets/animations/retargeted/uncle_%s.tres" % pair[1]) as Animation)
	# one-shots on the same retargeted rig: he opens a hiding place, stoops to look under / check the floor, flinches
	for pair in [["search_door", "open_door"], ["search_low", "pick_up"], ["flinch", "hit"]]:
		var extra := load("res://assets/animations/retargeted/uncle_%s.tres" % pair[1]) as Animation
		if extra != null and not library.has_animation(pair[0]):
			library.add_animation(pair[0], extra)
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		face = (load("res://scripts/characters/face_rig.gd") as GDScript).new()
		_model.add_child(face)
		face.call("setup", _model, skeletons[0] as Skeleton3D, RAVI_TEXTURE_PATH)
		face.set("expression", "stern")
		# his head follows you while he can see you (polish plan H2; eased, limited, set in _tick_menace)
		_head_look = (load("res://scripts/characters/head_look.gd") as GDScript).new() as SkeletonModifier3D
		_head_look.name = "HeadLook"
		(skeletons[0] as Skeleton3D).add_child(_head_look)
		# his walk: the limp, the tilt, the bursts - before HeadLook, so the eyes still find you through the lurch
		_gait = (load("res://scripts/characters/uncle_gait.gd") as GDScript).new() as SkeletonModifier3D
		_gait.name = "UncleGait"
		_gait.set("anim", _anim_player)
		(skeletons[0] as Skeleton3D).add_child(_gait)
		(skeletons[0] as Skeleton3D).move_child(_gait, _head_look.get_index())
	var skel: Skeleton3D = (skeletons[0] as Skeleton3D) if not skeletons.is_empty() else null
	_setup_anim_tree(skel)

## Whether the AnimationTree driver is in charge of the model. False means the clip bridge (legacy path) is.
func _driver_on() -> bool:
	return _anim_driver != null and is_instance_valid(_anim_driver)

## True while a one-shot (grab, lunge, door, stagger) plays, on either path.
func _shot_playing() -> bool:
	if _driver_on():
		return bool(_anim_driver.call("is_oneshot_playing"))
	return _anim_current in ONE_SHOT_CLIPS and _anim_player != null and _anim_player.is_playing()

## The AI state as the driver's state key. Dormant and encounter stand still on the idle blend.
func _driver_state_key() -> StringName:
	match state:
		State.CHASE:
			return &"chase"
		State.SEARCH:
			return &"search"
		State.PATROL:
			return &"patrol"
		State.ENCOUNTER:
			return &"encounter"
	return &"dormant"

## Feeds the AnimationTree once per AI tick: the state picks the locomotion or lurk node and the blend speed, and the
## uncle gait's step timing rides the clock. The driver leaves a playing one-shot alone.
func _drive_anim_tree() -> void:
	var spd := Vector2(velocity.x, velocity.z).length()
	var stalk := state == State.SEARCH and (_patience_for_player or _stalking)
	_anim_driver.call("drive", _driver_state_key(), spd, stalk)
	var step := float(_gait.call("step_scale")) if _gait != null and is_instance_valid(_gait) else 1.0
	_anim_driver.call("set_gait_multiplier", step)

## Starts a one-shot on the driver, or cuts the lunge (the attack) when the target is gone.
func _cut_lunge_clip() -> void:
	if _driver_on():
		_anim_driver.call("stop_oneshot")
	elif _anim_current == &"attack" and _anim_player != null:
		_anim_player.stop()
		_anim_current = &""

## Caps a root-travel velocity (m/s) at the chase cap, so root travel never makes him faster than CHASE_SPRINT_CAP x sprint.
## Pure apart from reading the player's sprint speed.
func root_travel_capped(v: Vector3) -> Vector3:
	var l := v.length()
	var cap := chase_speed_cap()
	return v if l <= cap else v * (cap / l)

## Horizontal velocity (m/s) of the playing one-shot's authored travel for the next physics step, or zero. The travel
## runs along the Guest's facing: the body's -Z, since the model's +90 deg yaw turns its mesh front to -Z. Zero when the
## step would leave the navmesh (the driver checks it), and capped at the chase cap.
func _shot_travel_for_step(dt: float) -> Vector3:
	if not _driver_on() or not bool(_anim_driver.call("is_oneshot_playing")):
		return Vector3.ZERO
	var fwd := -global_transform.basis.z
	var rm: Vector3 = _anim_driver.call("safe_shot_travel", fwd, get_world_3d().navigation_map, global_position, dt)
	return root_travel_capped(rm)

## Builds the AnimationTree driver, the LOD throttle and the foot IK on this Guest's rig. Each part is checked before it is
## committed. The driver's setup is the one step that changes the AnimationPlayer, and it returns false before changing
## anything when the tree or the library will not load. Any failure leaves the clip bridge in charge.
func _setup_anim_tree(skel: Skeleton3D) -> void:
	if not USE_ANIM_TREE or skel == null or _anim_player == null or _model == null:
		return
	var driver_script := load(ANIM_DRIVER_SCRIPT) as GDScript
	var lod_script := load(ANIM_LOD_SCRIPT) as GDScript
	if driver_script == null or lod_script == null:
		push_warning("[GuestAI] anim tree scripts did not load; keeping the clip bridge")
		return
	var lod := lod_script.new() as Node
	if lod == null:
		return
	var drv := driver_script.new() as Node
	if drv == null:
		lod.free()
		return
	drv.name = "UncleAnimDriver"
	_model.add_child(drv)
	if not bool(drv.call("setup", _anim_player)):
		_model.remove_child(drv)
		drv.free()
		lod.free()
		push_warning("[GuestAI] anim tree setup refused; keeping the clip bridge")
		return
	# Foot IK is optional. It sits after the gait and before the head look, so the legs solve after the limp.
	var foot: SkeletonModifier3D = null
	var foot_script := load(FOOT_IK_SCRIPT) as GDScript
	if foot_script != null:
		var f := foot_script.new() as SkeletonModifier3D
		if f != null:
			f.name = "FootIK"
			skel.add_child(f)
			if _head_look != null and _head_look.get_parent() == skel:
				skel.move_child(f, _head_look.get_index())
			if bool(f.call("setup", self)):
				f.active = false   # anim_lod.gd turns it on at T0 only
				foot = f
			else:
				skel.remove_child(f)
				f.free()
	add_child(lod)
	lod.call("setup", drv, self, foot, _head_look)
	if _gait != null and is_instance_valid(_gait):
		# the limp reads "walking" from the locomotion blend: an AnimationTree never sets AnimationPlayer.current_animation
		_gait.set("walking_probe", Callable(drv, "is_locomotion_walking"))
	_anim_driver = drv
	_anim_lod = lod

func _load_enemy_clip(clip_name: String, glb_path: String) -> void:
	if _anim_player == null or not ResourceLoader.exists(glb_path):
		return
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return
	var scene_root := packed.instantiate() as Node
	var found_ap: AnimationPlayer = null
	for c in scene_root.get_children():
		if c is AnimationPlayer:
			found_ap = c as AnimationPlayer
			break
	if found_ap == null:
		found_ap = _find_animation_player(scene_root)
	if found_ap == null:
		scene_root.queue_free()
		return

	var lib: AnimationLibrary = null
	if _anim_player.has_animation_library(""):
		lib = _anim_player.get_animation_library("")
	else:
		lib = AnimationLibrary.new()
		_anim_player.add_animation_library("", lib)

	var skel_for_bake: Skeleton3D = null
	for sk in scene_root.find_children("*", "Skeleton3D", true, false):
		skel_for_bake = sk as Skeleton3D
		break

	var anim_list := found_ap.get_animation_list()
	for clip in anim_list:
		var anim := found_ap.get_animation(clip)
		_bake_zeroed_hips(anim, skel_for_bake)
		if anim != null and lib != null:
			var target_name: StringName = StringName(clip_name if clip_name != "" else clip)
			if not lib.has_animation(target_name):
				lib.add_animation(target_name, anim)
	scene_root.queue_free()

## C.2: the in-place idle/walk Mixamo clips ship with the hips position track baked to (0,0,0), which
## collapses the pelvis onto the body origin (waist-deep in the floor, feet ~0.9 m underground). If a
## hips position track is entirely zero, bake in the skeleton's standing hips position. Idempotent, and
## it no longer depends on another script having fixed the shared Animation resource first.
func _bake_zeroed_hips(anim: Animation, skel: Skeleton3D) -> void:
	if anim == null or skel == null:
		return
	var hips := skel.find_bone("mixamorig_Hips")
	if hips < 0:
		return
	var rest_pos: Vector3 = skel.get_bone_rest(hips).origin
	for t in range(anim.get_track_count()):
		if anim.track_get_type(t) != Animation.TYPE_POSITION_3D:
			continue
		if String(anim.track_get_path(t)).to_lower().find("hips") == -1:
			continue
		var all_zero := true
		for k in range(anim.track_get_key_count(t)):
			if (anim.track_get_key_value(t, k) as Vector3).length() > 0.01:
				all_zero = false
				break
		if all_zero:
			for k in range(anim.track_get_key_count(t)):
				anim.track_set_key_value(t, k, rest_pos)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var found := _find_animation_player(c)
		if found != null:
			return found
	return null


const ONE_SHOT_CLIPS := [&"grab", &"attack", &"search_door", &"search_low", &"flinch"]
var _still_t := 0.0     # seconds he has stood still on patrol (a fidget every so often)

func _play_clip_direct(clip_name: StringName, loop: bool = false, blend: float = -1.0) -> void:
	if _driver_on() and not loop:
		_anim_driver.call("play_oneshot", clip_name)
		return
	if _anim_player == null:
		return
	var list := _anim_player.get_animation_list()
	for cn in list:
		if String(cn).to_lower().contains(String(clip_name)):
			var anim := _anim_player.get_animation(cn)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
			if not loop:
				# A one-shot can start between animation ticks. Never inherit walk/chase cadence.
				_anim_scale_base = 1.0
				_anim_player.speed_scale = 1.0
			_anim_player.play(cn, blend)
			_anim_current = StringName(cn)
			return

var _clip_memo := {}

func _play_state_clip() -> void:
	if _anim_player == null:
		return
	var candidates: Array = ANIM_CLIP_NAMES.get(state, [])
	# C.3: lurking posture while the Guest waits/creeps outside a hiding spot or circles the last-known
	# position; falls back to the walk clip if it is actually travelling.
	var spd := Vector2(velocity.x, velocity.z).length()
	if state == State.SEARCH and (_patience_for_player or _stalking):
		candidates = ["lurk"] if spd < 0.35 else ["walk", "patrol"]
	elif (state == State.PATROL or state == State.SEARCH) and spd < (0.12 if String(_anim_current).to_lower().contains("walk") else 0.3):
		candidates = ["idle", "stand", "breath"]   # stopped at a waypoint: stand, never walk in place
	elif state == State.CHASE and spd < (0.2 if String(_anim_current).to_lower().contains("chase") else 0.45):
		candidates = ["lurk", "idle"]               # planning / blocked for a moment: crouched and tense, never running in place
	if candidates.is_empty():
		return
	# [20 Nov perf] the usual tick (already playing the right clip) returns before listing and lower-casing every clip
	var memo_key := "|".join(candidates)
	if _clip_memo.has(memo_key) and _anim_current == _clip_memo[memo_key]:
		return
	var list := _anim_player.get_animation_list()
	for key in candidates:
		for clip_name in list:
			if String(clip_name).to_lower().contains(String(key)):
				_clip_memo[memo_key] = StringName(clip_name)
				if _anim_current == StringName(clip_name):
					return
				# Locomotion/stand names loop; the rest keep import flags.
				var loop_names := ["walk", "run", "stand", "idle", "breath",
					"sprint", "chase", "patrol", "fast", "lurk"]
				var anim := _anim_player.get_animation(clip_name)
				if anim != null:
					anim.loop_mode = (Animation.LOOP_LINEAR if key in loop_names
						else Animation.LOOP_NONE)
				_anim_player.play(clip_name, 0.22)
				_anim_current = StringName(clip_name)
				return

## Per-frame animation dispatch. Plays state-mapped clips when the model
## carries an AnimationPlayer; otherwise runs the hand-authored procedural
## motion exactly as previously shipped. Persona accents ride on
## _model.rotation.z in BOTH paths, so the salute / sick stagger composes
## with (or substitutes for, when clips come later) the walk cycle.
func _sync_animation_state(delta: float) -> void:
	var base_z: float = 0.0
	if _variant == GuestVariant.CRAWLER:
		base_z += sin(_anim_time * 4.6) * 0.02
	if _variant == GuestVariant.SOLDIER and _soldier_salute_timer > 0.0:
		var sal := sin((1.0 - _soldier_salute_timer / SOLDIER_SALUTE_DURATION) * PI)
		base_z += sal * 0.22

	var has_clips := _anim_player != null and not _anim_player.get_animation_list().is_empty()
	if has_clips:
		# C.3: one-shot clips (grab on catch, attack lunge) own the model until they finish.
		var one_shot_active: bool = _shot_playing()
		if _driver_on():
			_drive_anim_tree()   # the driver holds a playing one-shot itself
		elif not one_shot_active:
			_play_state_clip()
		if not one_shot_active:
			# standing at a waypoint for a while: now and then he stoops and checks the floor (a trap? your footprints?)
			var still := state == State.PATROL and Vector2(velocity.x, velocity.z).length() < 0.15
			_still_t = _still_t + delta if still else 0.0
			if _still_t > 4.0 and randf() < delta * 0.25:
				_still_t = 0.0
				_play_clip_direct(&"search_low", false, 0.3)

	var moving_speed: float = Vector2(velocity.x, velocity.z).length()
	# the legacy clip path owns the playback speed; with the tree, the driver's own gait clock does
	if has_clips and _anim_player != null and not _driver_on():
		# Feet match the ground: the walk / chase clips play at the speed he really moves (measured natural speeds of the
		# clips: walk 1.27 m/s, chase 2.94 m/s). Everything else plays at its own speed.
		var cur := String(_anim_current).to_lower()
		var ref := 1.27 if (cur.contains("walk") or cur.contains("patrol")) else (2.94 if (cur.contains("chase") or cur.contains("run")) else 0.0)
		if ref <= 0.0:
			# Idle and authored gestures use their own clock, not a gait speed settling toward 1x.
			_anim_scale_base = 1.0
			_anim_player.speed_scale = 1.0
		else:
			var want_scale := clampf(moving_speed / ref, 0.55, 1.75) if moving_speed > 0.12 else 1.0
			_anim_scale_base = lerpf(_anim_scale_base, want_scale, clampf(6.0 * delta, 0.0, 1.0))
			# The limp still modifies step timing, but only inside locomotion.
			_anim_player.speed_scale = _anim_scale_base * (float(_gait.call("step_scale")) if _gait != null and is_instance_valid(_gait) else 1.0)

	if not has_clips:
		var target_walk_amt: float = clampf(moving_speed / 2.2, 0.0, 1.35) if moving_speed > 0.08 else 0.0
		var stride_freq: float = 9.5 if state == State.CHASE else 5.2
		for smat in _ravi_shader_mats:
			if smat != null:
				smat.set_shader_parameter("walk_phase", _anim_time * stride_freq)
				var cur_amt: float = float(smat.get_shader_parameter("walk_amount"))
				smat.set_shader_parameter("walk_amount", lerpf(cur_amt, target_walk_amt, clampf(8.0 * delta, 0.0, 1.0)))
	else:
		for smat in _ravi_shader_mats:
			if smat != null and float(smat.get_shader_parameter("walk_amount")) > 0.001:
				smat.set_shader_parameter("walk_amount", 0.0)

	if _model == null:
		return

	if not has_clips:
		if moving_speed > 0.1:
			var bob_freq: float = 6.2 if state == State.CHASE else 2.8
			var bob_amp: float = 0.10 if state == State.CHASE else 0.04
			_model.position.y = abs(sin(_anim_time * bob_freq)) * bob_amp
		else:
			_model.position.y = lerp(_model.position.y, 0.0, clamp(6.0 * delta, 0.0, 1.0))
		var sway_amp: float = 0.0
		if state == State.CHASE:
			sway_amp = 0.08
		elif state == State.PATROL or state == State.SEARCH:
			sway_amp = 0.03
		var target_z: float = sin(_anim_time * 3.2) * sway_amp + base_z
		_model.rotation.z = lerp(_model.rotation.z, target_z, clamp(8.0 * delta, 0.0, 1.0))
	else:
		_model.position.y = lerp(_model.position.y, 0.0, clamp(8.0 * delta, 0.0, 1.0))
		_model.rotation.x = 0.0
		_model.rotation.z = 0.0

	# Head accents (procedural only â€” a clip owns the head when present).
	if _head != null:
		if state == State.DORMANT and _personality:
			var d_to_player: float = global_position.distance_to(
				Game.player.global_position if Game.player else global_position)
			if d_to_player < 4.0 and _personality.aggression < 0.4:
				_head.rotation.x = lerp(_head.rotation.x, deg_to_rad(12.0), clamp(3.0 * delta, 0.0, 1.0))
			else:
				_head.rotation.x = lerp(_head.rotation.x, 0.0, clamp(3.0 * delta, 0.0, 1.0))
		elif state == State.CHASE:
			# Unsettling rapid head twitch when sprinting down the corridor.
			var twitch := sin(_anim_time * 26.0) * 0.06 if (int(_anim_time * 5.0) % 2 == 0) else 0.0
			_head.rotation.z = twitch
			_head.rotation.y = sin(_anim_time * 14.0) * 0.04

## Public: re-pick a variant (for the main menu's "New Run" button).
func reset_guest_variant() -> void:
	_variant_assigned = false
	_assign_variant_for_run()

## Persist the current variant to the save dict. Called by the save manager
## at save time. Returns the int value of the variant (saves as a number).
func save_guest_variant() -> int:
	return int(_variant)

## Variant-aware effective view distance (persona perception ranges; values
## are believable room-scan differences, not monster prescience).
func _effective_view_distance() -> float:
	match _variant:
		GuestVariant.CRAWLER:
			return view_distance * CRAWLER_VIEW_DISTANCE_MULT
		GuestVariant.SOLDIER:
			return view_distance * SOLDIER_VIEW_DISTANCE_MULT
		GuestVariant.CHILD:
			return view_distance * CHILD_VIEW_DISTANCE_MULT
		GuestVariant.TWIN:
			return view_distance * TWIN_VIEW_DISTANCE_MULT
		_:
			return view_distance

# --- New Guest behaviors (5 additions) ---------------------------------------
## Per-frame tick for the 5 new behaviors:
##   1) hear crouch â€” rising-edge crouch within crouch_hearing_radius
##   2) hear flashlight click â€” rising-edge on flashlight within
##      flashlight_click_hearing_radius
##   3) fatigue â€” accumulate _seconds_since_contact, apply FATIGUE_SPEED_MULT
##      to patrol/chase when threshold is exceeded
##   4) distraction â€” chase the _distract_target while _distract_timer > 0
##   5) silent door opens â€” already silent by default; flag is exposed so
##      door.gd (or another system) can ask before playing a creak
func _tick_new_behaviors(delta: float) -> void:
	# Reset contact clock each frame; the helper functions below set it to 0
	# whenever the Guest registers a real contact (sight, noise, catch).
	_seconds_since_contact += delta

	# Behaviors 1, 2, 4 are spatial checks on the player; 3 is a clock; 5 is
	# a passive flag the Guest itself reads/writes.
	_check_hear_crouch()
	_check_hear_flashlight_click()
	_update_distraction(delta)
	# Improvement-set #5: group coordination (flank assignments from the lead).
	_tick_group_coordination(delta)

	# --- Behavior-variety behaviors (5 additions) -----------------------------
	# These only fire outside CHASE so the chase loop stays deterministic.
	if state == State.CHASE:
		return
	var _now: float = float(Time.get_ticks_msec()) / 1000.0
	if _now >= _next_light_flip_time:
		_maybe_flip_light_switch(_now)
	if _now >= _next_wall_knock_time:
		_maybe_knock_wall(_now)
	if _now >= _next_door_whisper_time:
		_maybe_door_whisper(_now)
	if _now >= _next_steam_write_time:
		_maybe_write_steam(_now)
	if _now >= _next_rearrange_time:
		_maybe_rearrange_object(_now)

# 1) If the player just started crouching near the Guest, treat it like a
#    small noise event: register, mark contact, and start searching the spot.
func _check_hear_crouch() -> void:
	var player = Game.player
	if player == null:
		_player_was_crouching = false
		return
	var crouching_now: bool = bool(player.get("is_crouching"))
	# Rising edge: was up last tick, down this tick.
	if crouching_now and not _player_was_crouching:
		var d: float = global_position.distance_to(player.global_position)
		if d <= crouch_hearing_radius:
			_register_guest_contact()
			_last_heard_t = float(Time.get_ticks_msec()) / 1000.0   # [P1-10] heard, for the hide-entry check
			# Treat as a soft noise â€” alert and spiral at the player's spot.
			_target_point = player.global_position
			_last_known_player_pos = player.global_position
			if _behavior:
				_behavior.note_noise_event()
				_behavior.start_spiral_search(player.global_position)
			if state != State.CHASE and state != State.SEARCH:
				state = State.SEARCH
				_state_timer = 10.0
			if _nav.is_navigation_ready():
				_nav.navigate_to(player.global_position)
			if _personality:
				_personality.register_noise(0.35)
	_player_was_crouching = crouching_now

# 2) Flashlight click is a discrete, mechanical sound. We detect the
#    rising/falling edge and call on_noise() with a moderate loudness so the
#    existing noise pipeline (CORRIDOR_HUNT, HIDE_HUNT, search spiral) takes
#    care of the reaction.
func _check_hear_flashlight_click() -> void:
	var player = Game.player
	if player == null:
		_player_flashlight_was_on = false
		return
	var on_now: bool = false
	if player.has_method("is_flashlight_on"):
		on_now = bool(player.call("is_flashlight_on"))
	# Edge in either direction. The click of a switch is loud; report it.
	if on_now != _player_flashlight_was_on:
		var d: float = global_position.distance_to(player.global_position)
		if d <= flashlight_click_hearing_radius:
			_register_guest_contact()
			# Reuse on_noise so all hunt-mode triggers (CORRIDOR, HIDE) fire.
			on_noise(player.global_position, 0.6)
	_player_flashlight_was_on = on_now

# 3) Fatigue: once 10 minutes pass without a "contact" event, slow down by
#    FATIGUE_SPEED_MULT. Any contact (sight, noise, catch) resets the clock.
func _update_fatigue() -> void:
	# Speed mult is read live by _effective_patrol_speed/_effective_chase_speed
	# via fatigue_speed_mult() below. The clock is advanced in
	# _tick_new_behaviors() and reset by _register_guest_contact().
	pass

## Speed multiplier stacked onto patrol + chase when fatigued. 1.0 means no
## slowdown; FATIGUE_SPEED_MULT (0.75) means -25% when over the threshold.
## [P1-10] Fatigue is retired: a long session no longer makes him slower. Escalation stays readable; after a catch the
## mercy window (CATCH_MERCY_SEC, see _catch_player) is the breather instead.
func fatigue_speed_mult() -> float:
	return 1.0

func _is_fatigued() -> bool:
	return _seconds_since_contact >= FATIGUE_THRESHOLD_SEC

## Reset the fatigue / no-contact clock. Called from the helpers below and
## from the existing on_noise / sight paths via _register_guest_contact().
func _register_guest_contact() -> void:
	_seconds_since_contact = 0.0

# 4) Distraction: a thrown object lands somewhere, the Guest walks there but
#    doesn't escalate to a full chase. The actual impulse is delivered via
#    notify_throw_landed(); here we just tick the timer + route movement.
func _update_distraction(delta: float) -> void:
	if _distract_target == Vector3.INF:
		return
	_distract_timer -= delta
	# While investigating, walk to the landing spot at patrol speed. We do
	# NOT promote to CHASE â€” distraction is a "what was that?" not a hunt.
	if state == State.DORMANT or state == State.PATROL:
		_target_point = _distract_target
		if _nav.is_navigation_ready():
			_nav.navigate_to(_distract_target)
	# Arrived?
	if _nav.has_reachable_target() and _nav.is_navigation_finished():
		_distract_target = Vector3.INF
		_distract_timer = 0.0
		return
	# Timer ran out without arrival â€” give up.
	if _distract_timer <= 0.0:
		_distract_target = Vector3.INF
		_distract_timer = 0.0

## Public hook for thrown-object systems (player_controller.throw_item, an
## AI controller, or scripted scares). Routes the throw into the Guest as a
## distraction rather than a full noise event.
func notify_throw_landed(position: Vector3, loudness: float = 0.5) -> void:
	_notify_tutorial("on_first_throw")   # [P1-11]
	if global_position.distance_to(position) > distraction_hearing_radius:
		return
	_distract_target = position
	_distract_timer = DISTRACT_INVESTIGATE_SEC
	# Tag it as a soft noise (under DISTRACT_LOUDNESS_CAP) so existing
	# hunt-mode triggers don't escalate it into a sprint / chase.
	var capped: float = minf(loudness, DISTRACT_LOUDNESS_CAP)
	# We deliberately don't call on_noise here â€” that path goes through the
	# full hunt-mode trigger stack and would punch a CORRIDOR_HUNT. Instead
	# we just nudge personality and register contact.
	if _personality:
		_personality.register_noise(capped)
	_register_guest_contact()

# 5) Silent door opens. The Guest does not produce a creak when he opens a
#    door. door.gd can ask door_should_creak() before playing Audio.play_creak,
#    or open_door_silently(door) will swing the door with our private flag set.
## Returns true if a door SHOULD play a creak. door.gd can short-circuit
## Audio.play_creak() when this returns false (e.g. the Guest is opening it).
func door_should_creak(_door: Node3D = null) -> bool:
	return not _silent_door_opens

## Open a door the Guest's way: silent, scripted swing, no noise event.
## Uses the door's own interact() but with our silent flag active. The Guest
## never creaks a door â€” that's a player/scripted sound only.
func open_door_silently(door: Node3D) -> bool:
	if door == null:
		return false
	if not (door is Node) or not door.has_method("interact"):
		return false
	# Flip the silent flag for the duration of the call so any sub-system
	# that asks door_should_creak during this frame gets the right answer.
	var prev_silent: bool = _silent_door_opens
	_silent_door_opens = true
	door.call("interact")
	_silent_door_opens = prev_silent
	_register_guest_contact()
	return true

# ------------------------------------------------------------------------------
# Behavior-variety helpers â€” the 5 additions
# ------------------------------------------------------------------------------

## (1) Light switch flip. Walks up to the nearest "light_switch" node and
## calls its interact() so the whole house flips on/off. Gated so it doesn't
## flip right in front of the player (that would feel cheap) and so it's
## rare (LIGHT_FLIP_MIN_INTERVAL seconds between flips, jittered).
func _maybe_flip_light_switch(now: float) -> void:
	var switches := get_tree().get_nodes_in_group("light_switch")
	if switches.is_empty():
		_next_light_flip_time = now + LIGHT_FLIP_MIN_INTERVAL
		return
	var best: Node3D = null
	var best_d: float = INF
	for s in switches:
		if not (s is Node3D):
			continue
		var d: float = global_position.distance_to((s as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = s
	if best == null or best_d > LIGHT_FLIP_PROXIMITY:
		# Not in range yet â€” try again in a few seconds; if the Guest is
		# already moving toward a switch the next tick will catch us closer.
		_next_light_flip_time = now + 5.0
		return
	# Don't flip right in front of the player.
	if Game.player and global_position.distance_to(Game.player.global_position) < LIGHT_FLIP_PLAYER_GUARD:
		_next_light_flip_time = now + 8.0
		return
	if best.has_method("interact"):
		best.call("interact")
		_lights_are_off = not _lights_are_off
		print("[Guest] behavior: flipped the lights (%s)" % ("off" if _lights_are_off else "on"))
	_next_light_flip_time = now + randf_range(LIGHT_FLIP_MIN_INTERVAL, LIGHT_FLIP_MIN_INTERVAL * 2.0)

## (2) Wall knock. Three quick creaks at the Guest's position via
## Audio.play_creak. Each tap is scheduled with a SceneTreeTimer so they
## fire in a 0.18s rhythm. Gated so it only fires when the player is
## within earshot (otherwise nobody hears it and it would be wasted).
func _maybe_knock_wall(now: float) -> void:
	# Only knock if the player is close enough to plausibly hear the taps.
	# If nobody is nearby, postpone so the knock is meaningful.
	if Game.player == null or global_position.distance_to(Game.player.global_position) > WALL_KNOCK_PLAYER_PROXIMITY:
		_next_wall_knock_time = now + 6.0
		return
	# Three knocks at 0.18s spacing. Schedule timers rather than waiting
	# synchronously so the Guest keeps patrolling between taps.
	for i in range(3):
		var t := get_tree().create_timer(0.18 * float(i))
		t.timeout.connect(_play_wall_knock.bind(global_position))
	_next_wall_knock_time = now + randf_range(WALL_KNOCK_MIN_INTERVAL, WALL_KNOCK_MIN_INTERVAL * 1.7)
	print("[Guest] behavior: knocking on the wall")

func _play_wall_knock(where: Vector3) -> void:
	if Audio and Audio.has_method("play_creak"):
		Audio.play_creak(where, 1.0)

## (3) Door whisper. Find the nearest closed door within 1.5m and push a
## short whispered line through Game.show_message â€” as if the Guest is on
## the other side. Door stays closed (we don't open it), the message is
## the only sign the Guest is right there.
func _maybe_door_whisper(now: float) -> void:
	var doors := get_tree().get_nodes_in_group("door")
	if doors.is_empty():
		_next_door_whisper_time = now + DOOR_WHISPER_MIN_INTERVAL
		return
	var best: Node3D = null
	var best_d: float = INF
	for d in doors:
		if not (d is Node3D):
			continue
		var dd: float = global_position.distance_to((d as Node3D).global_position)
		if dd < best_d:
			best_d = dd
			best = d
	if best == null or best_d > DOOR_WHISPER_PROXIMITY:
		_next_door_whisper_time = now + 4.0
		return
	# Only whisper at CLOSED doors. Walking through an open one isn't
	# theatrical â€” the player would just see the Guest.
	if "is_open" in best and bool(best.get("is_open")):
		_next_door_whisper_time = now + 4.0
		return
	var line: String = DOOR_WHISPER_LINES[randi() % DOOR_WHISPER_LINES.size()]
	Game.show_message("(from the other side...) %s" % line, 2.5)
	print("[Guest] behavior: whispered through a door")
	_next_door_whisper_time = now + randf_range(DOOR_WHISPER_MIN_INTERVAL, DOOR_WHISPER_MIN_INTERVAL * 2.0)

## (4) Steam on mirror. Near a mirror (bathroom or grandma's), and the player
## is NOT nearby, "write" a short message in the steam. We use
## Game.show_message with a steam-flavoured prefix so the player reads it
## the next time they look in the mirror, even if the Guest has already
## left. Mirrors are found by group "grandma_mirror" + script-path scan for
## bathroom_mirror.gd (the bathroom mirror doesn't add itself to a group).
func _maybe_write_steam(now: float) -> void:
	var mirrors: Array[Node] = []
	for m in get_tree().get_nodes_in_group("grandma_mirror"):
		mirrors.append(m)
	# The bathroom mirror script is attached directly; it doesn't add itself
	# to a group, so we walk the scene tree once and look for its script.
	var root := get_tree().current_scene
	if root:
		var stack: Array[Node] = [root]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			var script_obj = n.get_script()
			if script_obj and script_obj.resource_path.find("bathroom_mirror") != -1:
				mirrors.append(n)
	if mirrors.is_empty():
		_next_steam_write_time = now + STEAM_WRITE_MIN_INTERVAL
		return
	var best: Node3D = null
	var best_d: float = INF
	for m in mirrors:
		if not (m is Node3D):
			continue
		var d: float = global_position.distance_to((m as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = m
	if best == null or best_d > STEAM_WRITE_PROXIMITY:
		_next_steam_write_time = now + 4.0
		return
	# Don't write while the player is in the room â€” that would be visible.
	if Game.player and global_position.distance_to(Game.player.global_position) < STEAM_WRITE_PROXIMITY:
		_next_steam_write_time = now + 6.0
		return
	var msg: String = STEAM_WRITE_LINES[randi() % STEAM_WRITE_LINES.size()]
	Game.show_message("(steam on the mirror)\n\"%s\"" % msg, 3.5)
	print("[Guest] behavior: wrote '%s' in steam on the mirror" % msg)
	_next_steam_write_time = now + randf_range(STEAM_WRITE_MIN_INTERVAL, STEAM_WRITE_MIN_INTERVAL * 2.0)

## (5) Rearrange small objects. Pick the nearest small interactable and
## slide it 0.15-0.45m along a random horizontal direction. Per-object
## 180s cooldown so the same cup isn't nudged twice in a row. We only
## move small groups (pickup_item / coffee_cup / book / pillow / match /
## note) â€” never doors, drawers, or anything heavy.
func _maybe_rearrange_object(now: float) -> void:
	var groups: Array[String] = [
		"pickup_item",
		"coffee_cup",
		"book",
		"pillow",
		"match",
		"note",
	]
	var candidates: Array[Node3D] = []
	for g in groups:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D:
				candidates.append(n)
	if candidates.is_empty():
		_next_rearrange_time = now + REARRANGE_MIN_INTERVAL
		return
	var nearest: Node3D = null
	var nearest_d: float = INF
	for c in candidates:
		var d: float = global_position.distance_to(c.global_position)
		if d < nearest_d:
			nearest_d = d
			nearest = c
	if nearest == null or nearest_d > REARRANGE_PROXIMITY:
		_next_rearrange_time = now + 4.0
		return
	# Don't move anything while the player is right next to it.
	if Game.player and nearest.global_position.distance_to(Game.player.global_position) < 1.5:
		_next_rearrange_time = now + 6.0
		return
	# Per-object cooldown.
	if _rearranged_objects.has(nearest):
		var last: float = float(_rearranged_objects[nearest])
		if (now - last) < 180.0:
			_next_rearrange_time = now + 6.0
			return
	# Pick a small offset within the cap.
	var angle: float = randf() * TAU
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.15, REARRANGE_MAX_OFFSET)
	nearest.global_position += offset
	_rearranged_objects[nearest] = now
	print("[Guest] behavior: rearranged a %s by %.2f m" % [nearest.name, offset.length()])
	_next_rearrange_time = now + randf_range(REARRANGE_MIN_INTERVAL, REARRANGE_MIN_INTERVAL * 1.8)

# === IMPROVEMENT SET #5: GROUP COORDINATION ==================================
##
## When more than one Guest is in the "guest" group (challenge mode / NG+
## modifiers / scripted spawns), the lowest-id Guest acts as "lead" and
## periodically assigns each follower a flank target near the player. The
## follower overrides its wander target with the assigned flank while the
## assignment is fresh. This way two Guests don't both beeline to the same
## closet â€” one goes straight in, the other comes around the side.
##
## The lead also shares its last-seen direction with followers so the
## predictive pathing (improvement #4) works for everyone.

## Returns the count of Guests currently in the "guest" group (1 = solo).
func _group_size() -> int:
	return get_tree().get_nodes_in_group("guest").size()

## True if there is at least one other Guest besides us.
func _has_group_mates() -> bool:
	return _group_size() > 1

## Per-frame group tick. The lead (lowest id) updates flank assignments;
## followers read their assignment and route toward it during PATROL.
func _tick_group_coordination(delta: float) -> void:
	if not _has_group_mates():
		# No coordination needed; clear any leftover assignment.
		if _behavior and _behavior.get_group_target() != Vector3.INF:
			_behavior.clear_group_target()
		return
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	# Expire stale assignments.
	if now > _group_assignment_expire and _behavior:
		_behavior.clear_group_target()
	# Only the lead assigns; everyone else just obeys.
	if _guest_id == 0:
		_tick_group_lead(now)

## Lead logic: every GROUP_PICK_INTERVAL seconds, look at the player position
## and assign each follower a flank offset (perpendicular to the player's
## last-seen direction). Followers consume those assignments on their own tick.
func _tick_group_lead(now: float) -> void:
	if (now - _last_group_pick_time) < GROUP_PICK_INTERVAL:
		return
	_last_group_pick_time = now
	var player = Game.player
	if player == null:
		return
	# Find the lead's last-seen direction; fall back to a random angle.
	var flank_dir: Vector3 = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if _behavior and _behavior.last_seen_player_dir != Vector3.ZERO:
		flank_dir = _behavior.last_seen_player_dir
	# For each other guest in the group, pick a perpendicular flank.
	var followers: Array = get_tree().get_nodes_in_group("guest")
	var perp: Vector3 = Vector3(-flank_dir.z, 0, flank_dir.x)
	var count: int = 0
	for n in followers:
		if not (n is Node) or n == self:
			continue
		var follower = n
		# Alternate left/right for the first two followers; subsequent ones
		# stack farther out on the same axis.
		var sign: float = 1.0 if (count % 2 == 0) else -1.0
		var offset_mag: float = GROUP_FLANK_OFFSET * (1.0 + float(count) * 0.5)
		var flank: Vector3 = player.global_position + perp * sign * offset_mag
		# Only assign to follower Guests that have the behavior module.
		if follower.has_method("get_behavior_module") and follower.get_behavior_module() != null:
			follower.get_behavior_module().assign_group_target(flank, _guest_id, now)
		# Fall back: try a direct script call (works when follower is a
		# CharacterBody3D with a child GuestBehavior).
		elif follower.get("_behavior") != null:
			var fb = follower.get("_behavior")
			if fb != null and fb.has_method("assign_group_target"):
				fb.assign_group_target(flank, _guest_id, now)
		count += 1
	_group_assignment_expire = now + GROUP_ASSIGNMENT_LIFETIME

## Public read of the Guest's id (used by the lead to look up its followers
## and by callers that need to know which is "first").
func get_guest_id() -> int:
	return _guest_id

## Public read of the active group target (for debug / test seams).
func get_group_target() -> Vector3:
	if _behavior == null:
		return Vector3.INF
	return _behavior.get_group_target()

## Consume the group target into the Guest's actual patrol target. Called by
## the wander / patrol loop so a follower's wander is replaced by the
## assigned flank when one is active.
func consume_group_target_for_patrol() -> bool:
	if _behavior == null:
		return false
	var t: Vector3 = _behavior.get_group_target()
	if t == Vector3.INF:
		return false
	# Don't override a live CHASE.
	if state == State.CHASE:
		return false
	_target_point = _clamp_outside_bedroom(t)
	if _nav.is_navigation_ready():
		_nav.navigate_to(_target_point)
	return true
