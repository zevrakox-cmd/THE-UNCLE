extends Node

## Challenge Mode System (autoload: "Challenge")
##
## Holds the *currently selected* challenge mode for the in-progress run and
## exposes modifiers consumed by:
##   - Night (shorter nights in hard mode)
##   - Game (flashlight drain multiplier, catch handling for permadeath, etc.)
##   - Tension (gain-rate multiplier in hard mode)
##   - Guest AI (per-mode speed / hearing scaling)
##   - UI (permadeath banner, speedrun splits, leaderboard)
##
## Persistence (each mode has its own .tres file under user://):
##   - user://hardcore.tres        — bool: "did you complete Hard Mode?"
##   - user://speedrun_best.tres   — float: best finishing time (seconds)
##   - user://speedrun_history.tres — Array: last N run times (for top-10% check)
##   - user://permadeath.tres      — bool: "did you complete Permadeath?"
##   - user://no_hide.tres         — bool: "did you complete No-Hide?"
##   - user://daily_<YYYYMMDD>.tres — bool: "did you complete today's daily?"
##
## Daily seed: today's date as a deterministic integer seed used by item
## randomisation, Guest patrol route variance, and scare ordering. The daily
## is "once per day" — completion is stored on disk.
##
## Note: this file does NOT add new autoloads. It piggy-backs on Game and is
## accessed via Challenge.method() from any consumer (including other
## scripts that need to query the current mode).

# Path constants --------------------------------------------------------------
const HARDCORE_PATH := "user://hardcore.tres"
const SPEEDRUN_BEST_PATH := "user://speedrun_best.tres"
const SPEEDRUN_HISTORY_PATH := "user://speedrun_history.tres"
const PERMADEATH_PATH := "user://permadeath.tres"
const NO_HIDE_PATH := "user://no_hide.tres"
const SPRINT_PATH := "user://sprint.tres"
const FLASHLIGHT_ONLY_PATH := "user://flashlight_only.tres"
const LIGHTS_OUT_PATH := "user://lights_out.tres"
const NO_TAPES_PATH := "user://no_tapes.tres"
const REVERSE_PATH := "user://reverse.tres"
const ENDLESS_PATH := "user://endless.tres"
const HARDCORE_SPEEDRUN_PATH := "user://hardcore_speedrun.tres"
const PERMADEATH_NO_HIDE_PATH := "user://permadeath_no_hide.tres"
const DAILY_SPEEDRUN_PATH := "user://daily_speedrun.tres"
const FLASHLIGHT_SPEEDRUN_PATH := "user://flashlight_speedrun.tres"
const ENDLESS_DAILY_PATH := "user://endless_daily.tres"
const ESCAPE_PATH := "user://escape.tres"
const STEALTH_PATH := "user://stealth.tres"
const SPEEDRUN_HARD_PATH := "user://speedrun_hard.tres"
const TIMELAPSE_PATH := "user://timelapse.tres"
const STEALTH_LOUD_PATH := "user://stealth_loud.tres"
const TAPE_RACE_PATH := "user://tape_race.tres"
const HIDE_MASTER_PATH := "user://hide_master.tres"
const STAMINA_PATH := "user://stamina.tres"
const HARDCORE_PLUS_PATH := "user://hardcore_plus.tres"
const SPEEDRUN_STEALTH_PATH := "user://speedrun_stealth.tres"
const DAILY_INSANE_PATH := "user://daily_insane.tres"
const NG_PLUS_INSANE_PATH := "user://ng_plus_insane.tres"
const CUSTOM_PATH := "user://custom.tres"
# Expansion variants (round 6) — Co-op / Asylum / Ghost / Marathon / Iron Chef.
const COOP_PATH := "user://coop.tres"
const ASYLUM_PATH := "user://asylum.tres"
const GHOST_PATH := "user://ghost.tres"
const MARATHON_PATH := "user://marathon.tres"
const IRON_CHEF_PATH := "user://iron_chef.tres"
# Expansion variants (round 7) — Pacifist / Invisible / Blind / Nostalgia /
# Horror. Each imposes a new rule on top of the standard run.
const PACIFIST_PATH := "user://pacifist.tres"
const INVISIBLE_PATH := "user://invisible.tres"
const BLIND_PATH := "user://blind.tres"
const NOSTALGIA_PATH := "user://nostalgia.tres"
const HORROR_PATH := "user://horror.tres"
# Per-night marathon splits (Night 2 / Night 3) so we can stamp each one as
# the player clears it during a chained 3-night run.
const MARATHON_NIGHT2_PATH := "user://marathon_night2.tres"
const MARATHON_NIGHT3_PATH := "user://marathon_night3.tres"
const DAILY_PREFIX := "user://daily_"
const DAILY_SUFFIX := ".tres"

# Mode identifiers (match what consumers compare against)
const MODE_NONE := "none"
const MODE_HARD := "hard"
const MODE_SPEEDRUN := "speedrun"
const MODE_PERMADEATH := "permadeath"
const MODE_NO_HIDE := "no_hide"
const MODE_DAILY := "daily"
const MODE_SPRINT := "sprint"
const MODE_FLASHLIGHT_ONLY := "flashlight_only"
const MODE_LIGHTS_OUT := "lights_out"
const MODE_NO_TAPES := "no_tapes"
const MODE_REVERSE := "reverse"
const MODE_ENDLESS := "endless"
# Combo modes — derived from the parent modes above. Each combo applies the
# union of its parents' modifiers (e.g. Hardcore Speedrun = Hard + Speedrun).
const MODE_HARDCORE_SPEEDRUN := "hardcore_speedrun"
const MODE_PERMADEATH_NO_HIDE := "permadeath_no_hide"
const MODE_DAILY_SPEEDRUN := "daily_speedrun"
const MODE_FLASHLIGHT_SPEEDRUN := "flashlight_speedrun"
const MODE_ENDLESS_DAILY := "endless_daily"
# Expansion variants (round 3) — Escape / Stealth / Speedrun Hard.
const MODE_ESCAPE := "escape"
const MODE_STEALTH := "stealth"
const MODE_SPEEDRUN_HARD := "speedrun_hard"
# Expansion variants (round 4) — Time-lapse / Stealth Loud / Tape Race /
# Hide Master / Stamina.
const MODE_TIMELAPSE := "timelapse"
const MODE_STEALTH_LOUD := "stealth_loud"
const MODE_TAPE_RACE := "tape_race"
const MODE_HIDE_MASTER := "hide_master"
const MODE_STAMINA := "stamina"
# Expansion variants (round 5) — Hardcore+ / Speedrun+ Stealth / Daily Insane /
# NG+ Insane / Custom Mode.
const MODE_HARDCORE_PLUS := "hardcore_plus"
const MODE_SPEEDRUN_STEALTH := "speedrun_stealth"
const MODE_DAILY_INSANE := "daily_insane"
const MODE_NG_PLUS_INSANE := "ng_plus_insane"
const MODE_CUSTOM := "custom"
# Expansion variants (round 6) — Co-op / Asylum / Ghost / Marathon / Iron Chef.
const MODE_COOP := "coop"
const MODE_ASYLUM := "asylum"
const MODE_GHOST := "ghost"
const MODE_MARATHON := "marathon"
const MODE_IRON_CHEF := "iron_chef"
# Expansion variants (round 7) — Pacifist / Invisible / Blind / Nostalgia /
# Horror. Mode identifiers consumed by select_mode() and consumer queries.
const MODE_PACIFIST := "pacifist"
const MODE_INVISIBLE := "invisible"
const MODE_BLIND := "blind"
const MODE_NOSTALGIA := "nostalgia"
const MODE_HORROR := "horror"

# Current-mode scratch (not persisted; lives only for the duration of a run)
var current_mode: String = MODE_NONE
# Daily seed used for deterministic shuffles. 0 = not a daily run.
var daily_seed: int = 0
# Daily flavour text shown on the menu (SIDE: KITCHEN, etc.). Generated from
# the seed so the player gets a fresh tagline every day.
var daily_flavour: String = ""

# Hard-mode modifiers -------------------------------------------------------
const HARD_NIGHT_SECONDS: float = 1500.0    # 25 real minutes (vs 45 default)
const HARD_GUEST_SPEED_MULT: float = 1.20   # +20% faster
const HARD_GUEST_HEARING_MULT: float = 1.30 # +30% hearing radius
const HARD_FLASHLIGHT_DRAIN_MULT: float = 2.0
const HARD_TENSION_GAIN_MULT: float = 1.5
const HARD_BED_HIDE_DISABLED: bool = true

# Sprint Mode — Guest +50% faster, player +30% faster, 15-min night.
const SPRINT_NIGHT_SECONDS: float = 900.0   # 15 real minutes
const SPRINT_GUEST_SPEED_MULT: float = 1.50
const SPRINT_PLAYER_SPEED_MULT: float = 1.30
const SPRINT_FLASHLIGHT_DRAIN_MULT: float = 1.25
# Flashlight Only — flashlight drains 3x faster but you have 5 batteries.
const FLASHLIGHT_ONLY_DRAIN_MULT: float = 3.0
const FLASHLIGHT_ONLY_BATTERY_COUNT: int = 5
# Lights Out — no lights work. You have ONE battery for the flashlight.
const LIGHTS_OUT_FLASHLIGHT_DRAIN_MULT: float = 1.0
const LIGHTS_OUT_BATTERY_COUNT: int = 1
# No Tapes — the 8 tapes are absent. TV has nothing to play. Guest is silent.
const NO_TAPES_TV_MUTED: bool = true
const NO_TAPES_GUEST_MUTED: bool = true
# Reverse Mode — clock counts backwards. 6:00 AM at start, 2:13 AM at the end.
const REVERSE_NIGHT_SECONDS: float = 2700.0  # same wall-clock duration
# Escape Mode — car keys are unlocked from the start AND the front door is
# unlocked. You can try to drive away at any time during the night.
const ESCAPE_NIGHT_SECONDS: float = 2700.0   # standard 45-min night
const ESCAPE_CAR_UNLOCKED: bool = true
const ESCAPE_FRONT_DOOR_UNLOCKED: bool = true
# Stealth Mode — Guest's hearing is halved, vision radius is halved, but Guest
# moves 50% faster. Encourages careful, slow movement to slip past.
const STEALTH_GUEST_HEARING_MULT: float = 0.50
const STEALTH_GUEST_VISION_MULT: float = 0.50
const STEALTH_GUEST_SPEED_MULT: float = 1.50
# Speedrun Mode Hard — 15 minute night with hard-mode modifiers stacked on
# top (Guest +20% speed, +30% hearing, 2x flashlight drain, 1.5x tension gain,
# bed-hide disabled). The run is timed with the speedrun split UI.
const SPEEDRUN_HARD_NIGHT_SECONDS: float = 900.0   # 15 real minutes
# Time-lapse Mode — wall-clock time flows 5x faster; finish in 9 real minutes
# (which equals 45 in-game minutes). Same 45-min night length, but every
# timer, animation, and AI tick is multiplied.
const TIMELAPSE_TIME_MULT: float = 5.0
const TIMELAPSE_TARGET_SECONDS: float = 540.0     # 9 real minutes (3:00)
# Stealth Loud Mode — no loud sounds allowed. Only "soft" sounds (whispers,
# cloth rustle, footsteps on rug) may play. Any loud sound (door slam, dropped
# item, running on hardwood, TV, tape playback) is muted or replaced.
const STEALTH_LOUD_BLOCK_LOUD: bool = true
const STEALTH_LOUD_GUEST_HEARING_MULT: float = 0.75   # Guest is a touch more attentive
# Tape Race Mode — find all 8 tapes in under 20 real minutes. Standard night
# is 20 minutes; finishing the tape hunt ends the run early with a win.
const TAPE_RACE_NIGHT_SECONDS: float = 1200.0     # 20 real minutes
const TAPE_RACE_TARGET_SECONDS: float = 1200.0     # 20 real minutes
const TAPE_RACE_TAPE_COUNT: int = 8
# Hide Master Mode — survive 30+ minutes without being caught. Guest is a
# bit slower (-10%) but his hearing is +20% (he's actively hunting). Bed-hide
# is disabled — only wardrobes / closets / under-table hide spots remain.
const HIDE_MASTER_NIGHT_SECONDS: float = 1800.0    # 30 real minutes
const HIDE_MASTER_GUEST_SPEED_MULT: float = 0.90
const HIDE_MASTER_GUEST_HEARING_MULT: float = 1.20
const HIDE_MASTER_BED_HIDE_DISABLED: bool = true
# Stamina Mode — sprinting drains stamina 3x faster (each sprint burns 3x the
# stamina) and the player's "still" (no-input) stamina regen is cut in half.
# Bed-hide is disabled so you can't easily wait out the Guest.
const STAMINA_SPRINT_DRAIN_MULT: float = 3.0
const STAMINA_REGEN_MULT: float = 0.5
const STAMINA_BED_HIDE_DISABLED: bool = true
# Hardcore+ — Hard mode (25-min night, +20% Guest speed, +30% hearing, 2x
# flashlight drain, 1.5x tension gain, bed-hide disabled) layered with
# Permadeath (one catch ends it) AND no flashlight from the start (the player
# must find batteries in darkness to ever turn the torch on).
const HARDCORE_PLUS_NIGHT_SECONDS: float = 1500.0   # 25 real minutes
const HARDCORE_PLUS_NO_FLASHLIGHT: bool = true
# Speedrun+ Stealth — 25 minute timed run with the Guest hearing reduced
# (0.70 instead of 0.50 from Stealth, so it's still tight). The speedrun
# timer + PB history are on, but you also need to be patient because the
# Guest still moves +50% faster.
const SPEEDRUN_STEALTH_NIGHT_SECONDS: float = 1500.0
const SPEEDRUN_STEALTH_GUEST_HEARING_MULT: float = 0.70
const SPEEDRUN_STEALTH_GUEST_SPEED_MULT: float = 1.50
# Daily Insane — daily seed (deterministic shuffles) combined with Hard-mode
# difficulty AND insane-tier modifiers: +35% Guest speed, +50% hearing,
# +3x flashlight drain, +2x tension gain, 25-min night. A daily that's
# also a hardcore sweat.
const DAILY_INSANE_NIGHT_SECONDS: float = 1500.0
const DAILY_INSANE_GUEST_SPEED_MULT: float = 1.35
const DAILY_INSANE_GUEST_HEARING_MULT: float = 1.50
const DAILY_INSANE_FLASHLIGHT_DRAIN_MULT: float = 3.0
const DAILY_INSANE_TENSION_GAIN_MULT: float = 2.0
# NG+ Insane — available only when NG+ level is 5 or higher. Same modifiers
# as Endless (tension starts at 0.5, no safe room, Guest +50% faster) but with
# an additional insane difficulty bump: Guest +25% hearing, flashlight drain
# 2.5x, tension gain +1.75x, infinite night that loops endlessly.
const NG_PLUS_INSANE_REQUIRED_LEVEL: int = 5
const NG_PLUS_INSANE_GUEST_HEARING_MULT: float = 1.25
const NG_PLUS_INSANE_FLASHLIGHT_DRAIN_MULT: float = 2.5
const NG_PLUS_INSANE_TENSION_GAIN_MULT: float = 1.75
# Custom Mode — the player assembles the run from a parameter dict. The dict
# is stored on the autoload and consulted by every modifier query so any
# combination of values is possible (clamped to sane ranges).
const CUSTOM_MIN_NIGHT: float = 300.0       # 5 real minutes
const CUSTOM_MAX_NIGHT: float = 5400.0     # 90 real minutes
const CUSTOM_MIN_GUEST_MULT: float = 0.5
const CUSTOM_MAX_GUEST_MULT: float = 3.0
const CUSTOM_MIN_HEARING: float = 0.25
const CUSTOM_MAX_HEARING: float = 2.5
const CUSTOM_MIN_DRAIN: float = 0.5
const CUSTOM_MAX_DRAIN: float = 5.0
const CUSTOM_MIN_TENSION: float = 0.5
const CUSTOM_MAX_TENSION: float = 3.0
# Co-op Mode — two players share the house, either split-screen (P1 left half,
# P2 right half) or pass-and-play. Both players must survive. The Guest's
# hearing is +25% because two people breathing is louder than one, but the
# night is shortened to 30 minutes so it doesn't drag.
const COOP_NIGHT_SECONDS: float = 1800.0    # 30 real minutes
const COOP_GUEST_HEARING_MULT: float = 1.25
const COOP_PLAYER_COUNT: int = 2
# Asylum Mode — the player IS the Guest. You hunt your own past run, walking
# the patrol routes you once feared. Catch the other version of yourself once
# to end the night. Tension starts at 0.0 (you are the threat) and the Guest
# AI runs at +20% speed (you're used to the layout, you can move faster).
const ASYLUM_NIGHT_SECONDS: float = 1500.0   # 25 real minutes
const ASYLUM_GUEST_SPEED_MULT: float = 1.20
const ASYLUM_TENSION_START: float = 0.0
const ASYLUM_CATCH_TARGET: int = 1
# Ghost Mode — one player hides, one player hunts. The Hider is invulnerable
# until spotted; the Hunter's "catches" end the run. Standard 20-minute night
# (one full hide-and-seek round) with both players at standard speed.
const GHOST_NIGHT_SECONDS: float = 1200.0    # 20 real minutes
const GHOST_HUNTER_ROLE_HUNTER: String = "hunter"
const GHOST_HUNTER_ROLE_HIDER: String = "hider"
const GHOST_HUNTER_CATCH_TARGET: int = 1
# Marathon Mode — chained 3 nights in a row. Night 1 standard, Night 2 with
# +15% Guest speed, Night 3 with +30% Guest speed. Clearing all 3 unlocks
# the Marathon completion flag. Each night is the standard 45 minutes but
# per-night split flags (night2 / night3) are stamped at the morning
# transition.
const MARATHON_NIGHT_SECONDS: float = 2700.0  # standard 45-min night each
const MARATHON_NIGHT2_GUEST_MULT: float = 1.15
const MARATHON_NIGHT3_GUEST_MULT: float = 1.30
const MARATHON_TOTAL_NIGHTS: int = 3
# Iron Chef Mode — reach the kitchen and make chai before the Guest finds you.
# 10-minute hard-cap night. Player speed is +25% (you're hurrying), Guest
# speed is +30% (he's hungry). On victory the run ends with the "CHAI READY"
# ending card; on Guest catch the run ends in failure.
const IRON_CHEF_NIGHT_SECONDS: float = 600.0   # 10 real minutes
const IRON_CHEF_PLAYER_SPEED_MULT: float = 1.25
const IRON_CHEF_GUEST_SPEED_MULT: float = 1.30
const IRON_CHEF_TARGET_SECONDS: float = 600.0  # 10 real minutes
const IRON_CHEF_KITCHEN_GOAL: String = "chai_ready"
# Pacifist Mode — the player must complete the run without ever making noise.
# Any loud audio event (door slam, dropped item, running on hardwood, TV,
# tape playback, sprint footstep) is treated as a strike; one strike ends
# the run with the "BROKEN SILENCE" failure banner. The night is shortened
# to 30 real minutes so the run stays tense without dragging.
const PACIFIST_NIGHT_SECONDS: float = 1800.0   # 30 real minutes
const PACIFIST_GUEST_HEARING_MULT: float = 0.85   # Guest listens a touch harder
# Invisible Mode — the Guest's vision is zeroed; he can only HEAR the player.
# Hearing is bumped slightly (+15%) to compensate for the missing sight,
# and his movement speed is unchanged so slip-past play still requires
# careful, slow movement. The player is treated as having no visible avatar
# to the Guest AI (Guest queries guest_can_see_player() which returns false
# unless overridden by an external script).
const INVISIBLE_GUEST_VISION_MULT: float = 0.0
const INVISIBLE_GUEST_HEARING_MULT: float = 1.15
# Blind Mode — the player has no flashlight. The house lights are dimmed and
# flicker unpredictably, leaving the player to navigate by ambient light,
# sound, and muscle memory. Audio cues (footstep echo, item rustle, Guest
# proximity hum) compensate for the missing torch. Bed-hide is enabled.
const BLIND_NO_FLASHLIGHT: bool = true
const BLIND_LIGHTS_DIMMED: bool = true
const BLIND_LIGHTS_FLICKER: bool = true
const BLIND_GUEST_HEARING_MULT: float = 1.10   # Guest is a touch more attentive
# Nostalgia Mode — heavy VHS filter (chromatic aberration, scanlines, drop-
# out, tape wobble, slight colour shift) applied to the camera and UI. The
# run itself uses standard difficulty so the player can focus on the
# retro presentation. Audio gets a tape-hiss layer and a slight low-pass.
const NOSTALGIA_VHS_FILTER: bool = true
const NOSTALGIA_TAPE_HISS: bool = true
const NOSTALGIA_CHROMATIC_ABERRATION: bool = true
const NOSTALGIA_SCANLINES: bool = true
# Horror Mode — the Guest is twice as fast (+100%) and every scare /
# paranormal event fires at twice the normal frequency. Tension gain is
# also doubled so the Tension meter climbs noticeably faster. Night is
# shortened to 30 minutes to keep the run focused.
const HORROR_NIGHT_SECONDS: float = 1800.0    # 30 real minutes
const HORROR_GUEST_SPEED_MULT: float = 2.0    # 2x faster
const HORROR_EVENT_FREQ_MULT: float = 2.0     # 2x more frequent events
const HORROR_TENSION_GAIN_MULT: float = 2.0   # 2x tension gain
const HORROR_GUEST_HEARING_MULT: float = 1.20   # +20% hearing on top of speed

# Persistent override for Night.night_length_real. Stored here as well so
# callers don't have to know the constant value — Night.reset_night() reads
# its own copy (see scripts/systems/night_clock.gd).

# Speedrun split labels (used by UI for the corner split display)
const SPLIT_LABELS := [
	"Basement reached",
	"All tapes found",
	"All items found",
	"Ending triggered",
]
# Speedrun internal state (set during run; read by Game / UI)
var speedrun_started_ms: int = 0        # Time.get_ticks_msec() at run start
var speedrun_split_times: Array = []    # Array[int ms] — recorded timestamps
var speedrun_completed_ms: int = 0
var speedrun_final_seconds: float = 0.0

# Permadeath state — set true on first catch
var permadeath_active: bool = false
var permadeath_game_over: bool = false

# No-hide toggle
var no_hide_active: bool = false

# Sprint-mode toggles
var sprint_active: bool = false
# Flashlight Only / Lights Out toggles
var flashlight_only_active: bool = false
var flashlight_only_batteries_spawned: bool = false
var lights_out_active: bool = false
var lights_out_lights_disabled: bool = false
# No-Tapes toggle
var no_tapes_active: bool = false
# Reverse Mode toggle
var reverse_active: bool = false
# Endless toggle (also reachable through NG+5+ modifiers)
var endless_active: bool = false
# Combo-mode toggles — let consumers (UI / Guest AI / Night) detect the combo
# state without needing to know the union of parents.
var hardcore_speedrun_active: bool = false
var permadeath_no_hide_active: bool = false
var daily_speedrun_active: bool = false
var flashlight_speedrun_active: bool = false
var endless_daily_active: bool = false
# Expansion-mode toggles (round 3).
var escape_active: bool = false
var escape_car_unlocked: bool = false
var escape_front_door_unlocked: bool = false
var stealth_active: bool = false
var speedrun_hard_active: bool = false
# Expansion-mode toggles (round 4).
var timelapse_active: bool = false
var stealth_loud_active: bool = false
var tape_race_active: bool = false
var tape_race_tapes_remaining: int = 0
var hide_master_active: bool = false
var stamina_active: bool = false
# Expansion-mode toggles (round 5).
var hardcore_plus_active: bool = false
var hardcore_plus_no_flashlight: bool = false
var speedrun_stealth_active: bool = false
var daily_insane_active: bool = false
var ng_plus_insane_active: bool = false
var custom_active: bool = false
# Expansion-mode toggles (round 6) — Co-op / Asylum / Ghost / Marathon /
# Iron Chef. Each mode uses one or more of these to expose state to
# consumers (Game, Guest, Night, UI) without forcing them to string-compare
# against current_mode.
var coop_active: bool = false
# Which player slot the local human is in Co-op (0 = P1, 1 = P2). Pass-and-
# play uses the same field; split-screen would read it for view-port setup.
var coop_local_player: int = 0
var asylum_active: bool = false
# Catches the player-as-Guest has made in Asylum. Triggers the run-end
# victory at ASYLUM_CATCH_TARGET.
var asylum_catches: int = 0
var ghost_active: bool = false
# Which role the local player is taking in Ghost Mode ("hunter" or "hider").
# Defaults to "hider" so the first frame of UI renders the hiding overlay
# even before the role-pick UI has fired.
var ghost_role: String = GHOST_HUNTER_ROLE_HIDER
var marathon_active: bool = false
# Which marathon night the player is currently on (1..3). Bumped by Night
# when morning is reached and the run is allowed to continue.
var marathon_current_night: int = 1
var iron_chef_active: bool = false
# Set true the moment the player reaches the kitchen in Iron Chef mode. Used
# by the run-end check to grant the IRON_CHEF completion flag.
var iron_chef_kitchen_reached: bool = false
# Expansion-mode toggles (round 7) — Pacifist / Invisible / Blind / Nostalgia
# / Horror. These flags expose per-run state to consumers (Game, Guest,
# Audio, Night, UI) without forcing string comparisons against current_mode.
# Pacifist — true while a Pacifist run is in progress. Combined with
# pacifist_strikes to detect when the player has broken the silence.
var pacifist_active: bool = false
# Number of loud-noise strikes accumulated in the current Pacifist run.
# Any single strike >= 1 ends the run with "BROKEN SILENCE" failure.
var pacifist_strikes: int = 0
var invisible_active: bool = false
var blind_active: bool = false
# Tracks whether the Blind-mode flicker has been armed so the lights module
# only configures itself once per run (avoiding redundant reconfigure).
var blind_lights_armed: bool = false
var nostalgia_active: bool = false
# Whether the VHS post-process overlay has been applied to the camera for
# the current Nostalgia run. UI / Camera consult this before adding the
# filter node so the overlay doesn't double-stack on scene transitions.
var nostalgia_overlay_applied: bool = false
var horror_active: bool = false
# Custom mode parameter dict — populated by set_custom_params() and consulted
# by every modifier query. Keys: night_seconds, guest_speed, guest_hearing,
# flashlight_drain, tension_gain. Defaults match a standard run so the dict
# is always well-formed.
var custom_params: Dictionary = {
	"night_seconds": 2700.0,
	"guest_speed": 1.0,
	"guest_hearing": 1.0,
	"flashlight_drain": 1.0,
	"tension_gain": 1.0,
	"permadeath": false,
	"no_flashlight": false,
	"no_hide": false,
}

# -----------------------------------------------------------------------------
# Lifecycle
# -----------------------------------------------------------------------------
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

## Reset all *current-run* state. Called when a new run begins.
func reset_run() -> void:
	current_mode = MODE_NONE
	daily_seed = 0
	daily_flavour = ""
	speedrun_started_ms = 0
	speedrun_split_times.clear()
	speedrun_completed_ms = 0
	speedrun_final_seconds = 0.0
	permadeath_active = false
	permadeath_game_over = false
	no_hide_active = false
	sprint_active = false
	flashlight_only_active = false
	flashlight_only_batteries_spawned = false
	lights_out_active = false
	lights_out_lights_disabled = false
	no_tapes_active = false
	reverse_active = false
	endless_active = false
	hardcore_speedrun_active = false
	permadeath_no_hide_active = false
	daily_speedrun_active = false
	flashlight_speedrun_active = false
	endless_daily_active = false
	escape_active = false
	escape_car_unlocked = false
	escape_front_door_unlocked = false
	stealth_active = false
	speedrun_hard_active = false
	timelapse_active = false
	stealth_loud_active = false
	tape_race_active = false
	tape_race_tapes_remaining = 0
	hide_master_active = false
	stamina_active = false
	# Round-5 mode toggles (matching the field declarations above).
	hardcore_plus_active = false
	hardcore_plus_no_flashlight = false
	speedrun_stealth_active = false
	daily_insane_active = false
	ng_plus_insane_active = false
	custom_active = false
	# Round-6 mode toggles — Co-op / Asylum / Ghost / Marathon / Iron Chef.
	coop_active = false
	coop_local_player = 0
	asylum_active = false
	asylum_catches = 0
	ghost_active = false
	ghost_role = GHOST_HUNTER_ROLE_HIDER
	marathon_active = false
	marathon_current_night = 1
	iron_chef_active = false
	iron_chef_kitchen_reached = false
	# Round-7 mode toggles — Pacifist / Invisible / Blind / Nostalgia / Horror.
	pacifist_active = false
	pacifist_strikes = 0
	invisible_active = false
	blind_active = false
	blind_lights_armed = false
	nostalgia_active = false
	nostalgia_overlay_applied = false
	horror_active = false

# -----------------------------------------------------------------------------
# Mode selection (called by main menu before scene change)
# -----------------------------------------------------------------------------
func select_mode(mode: String) -> void:
	current_mode = mode
	match mode:
		MODE_HARD:
			# Apply hard-mode night length via the Night override so
			# Night.reset_night() picks it up at run start.
			Night.night_length_override = HARD_NIGHT_SECONDS
		MODE_SPEEDRUN:
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
		MODE_PERMADEATH:
			permadeath_active = true
			permadeath_game_over = false
		MODE_NO_HIDE:
			no_hide_active = true
		MODE_DAILY:
			daily_seed = _today_seed()
			daily_flavour = _flavour_for_seed(daily_seed)
		MODE_SPRINT:
			sprint_active = true
			Night.night_length_override = SPRINT_NIGHT_SECONDS
		MODE_FLASHLIGHT_ONLY:
			flashlight_only_active = true
		MODE_LIGHTS_OUT:
			lights_out_active = true
		MODE_NO_TAPES:
			no_tapes_active = true
		MODE_REVERSE:
			reverse_active = true
			Night.night_length_override = REVERSE_NIGHT_SECONDS
		MODE_ENDLESS:
			# Endless mode runs NG+5+ modifiers without the NG+ progression:
			# tension starts at 0.5, no safe room, Guest +50% faster, infinite night.
			endless_active = true
		MODE_HARDCORE_SPEEDRUN:
			# Hard + Speedrun. Shorter night (25 min), Guest +20%/+30% hearing,
			# flashlight drain 2x, tension gain 1.5x, AND the speedrun timer +
			# split UI.
			Night.night_length_override = HARD_NIGHT_SECONDS
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
			hardcore_speedrun_active = true
		MODE_PERMADEATH_NO_HIDE:
			# Permadeath + No-Hide. One catch ends the run AND every hiding spot
			# (bed, wardrobe, closet) is disabled from the start.
			permadeath_active = true
			permadeath_game_over = false
			no_hide_active = true
			permadeath_no_hide_active = true
		MODE_DAILY_SPEEDRUN:
			# Daily + Speedrun. Today's seed determines shuffles, AND the run
			# is timed with the speedrun split UI and PB tracking.
			daily_seed = _today_seed()
			daily_flavour = _flavour_for_seed(daily_seed)
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
			daily_speedrun_active = true
		MODE_FLASHLIGHT_SPEEDRUN:
			# Flashlight Only + Speedrun. Flashlight drains 3x faster with 5
			# batteries, AND the run is timed.
			flashlight_only_active = true
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
			flashlight_speedrun_active = true
		MODE_ENDLESS_DAILY:
			# Endless + Daily. NG+5+ style modifiers (tension starts at 0.5,
			# no safe room, Guest +50% faster) layered on top of today's
			# deterministic daily seed.
			endless_active = true
			daily_seed = _today_seed()
			daily_flavour = _flavour_for_seed(daily_seed)
			endless_daily_active = true
		MODE_ESCAPE:
			# Escape — the car is unlocked from the start, the front door is
			# unlocked, you can try to drive away at any time during the night.
			# Guest and night are at standard values so the run stays tense.
			escape_active = true
			escape_car_unlocked = true
			escape_front_door_unlocked = true
			Night.night_length_override = ESCAPE_NIGHT_SECONDS
		MODE_STEALTH:
			# Stealth — Guest hears 50% less, sees 50% less, but moves 50%
			# faster. Encourages patient movement and slip-past play.
			stealth_active = true
		MODE_SPEEDRUN_HARD:
			# Speedrun Mode Hard — 15 minute night, hard mode modifiers stacked
			# on top (Guest +20%, +30% hearing, 2x flashlight drain, 1.5x
			# tension, bed-hide disabled). Speedrun timer + split UI are on.
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
			Night.night_length_override = SPEEDRUN_HARD_NIGHT_SECONDS
			speedrun_hard_active = true
		MODE_TIMELAPSE:
			# Time-lapse — wall-clock runs 5x faster. Finish before the
			# 9-real-minute timer elapses. Same in-game night length, but every
			# ticking clock advances 5x as quickly.
			timelapse_active = true
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
		MODE_STEALTH_LOUD:
			# Stealth Loud — no loud noises allowed. Loud sounds are replaced
			# or muted; only soft sounds play. Guest is slightly more attentive
			# (+25% hearing) so any whiff of sound draws him in.
			stealth_loud_active = true
		MODE_TAPE_RACE:
			# Tape Race — find all 8 tapes in under 20 real minutes. Night is
			# shortened to 20 minutes; collecting every tape ends the run with
			# a "TAPE RACE COMPLETE" victory.
			tape_race_active = true
			tape_race_tapes_remaining = TAPE_RACE_TAPE_COUNT
			Night.night_length_override = TAPE_RACE_NIGHT_SECONDS
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
		MODE_HIDE_MASTER:
			# Hide Master — survive 30 real minutes without being caught.
			# Guest is slower (-10%) but more attentive (+20% hearing). Bed-hide
			# is disabled; only wardrobes, closets, and under-table spots
			# remain.
			hide_master_active = true
			Night.night_length_override = HIDE_MASTER_NIGHT_SECONDS
		MODE_STAMINA:
			# Stamina — sprint drains stamina 3x faster, regen is halved, and
			# the bed-hide is disabled. You can't simply outlast the Guest.
			stamina_active = true
		MODE_HARDCORE_PLUS:
			# Hardcore+ — Hard-mode modifiers (25-min night, +20% Guest speed,
			# +30% hearing, 2x flashlight drain, 1.5x tension, bed-hide disabled)
			# + Permadeath (one catch ends it) + no flashlight from start. The
			# player must scrounge batteries in the dark before they ever turn
			# the torch on.
			Night.night_length_override = HARDCORE_PLUS_NIGHT_SECONDS
			permadeath_active = true
			permadeath_game_over = false
			hardcore_plus_no_flashlight = true
			hardcore_plus_active = true
		MODE_SPEEDRUN_STEALTH:
			# Speedrun+ Stealth — Speedrun timer + PB history + split UI on a
			# 25-minute night. Guest's hearing is cut to 0.70 (less harsh than
			# pure Stealth's 0.50) but he still moves +50% faster, so it
			# rewards careful slip-past play rather than hiding.
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
			Night.night_length_override = SPEEDRUN_STEALTH_NIGHT_SECONDS
			speedrun_stealth_active = true
		MODE_DAILY_INSANE:
			# Daily Insane — today's deterministic daily seed combined with
			# insane-tier difficulty (25-min night, +35% Guest speed, +50%
			# hearing, 3x flashlight drain, 2x tension gain). A daily that's
			# also a hardcore sweat.
			daily_seed = _today_seed()
			daily_flavour = _flavour_for_seed(daily_seed)
			Night.night_length_override = DAILY_INSANE_NIGHT_SECONDS
			daily_insane_active = true
		MODE_NG_PLUS_INSANE:
			# NG+ Insane — only available when NG+ level is 5 or higher. Endless
			# infinite-night loop (tension starts at 0.5, no safe room, Guest
			# +50% faster) PLUS an insane bump: +25% hearing, 2.5x flashlight
			# drain, 1.75x tension gain.
			endless_active = true
			ng_plus_insane_active = true
		MODE_CUSTOM:
			# Custom Mode — player-assembled parameters. The current
			# `custom_params` dict is consulted by every modifier query.
			# Defaults are populated in reset_run() so a fresh Custom Mode
			# behaves like a standard run until the player tweaks.
			custom_active = true
			Night.night_length_override = float(custom_params.get("night_seconds", 2700.0))
			if bool(custom_params.get("permadeath", false)):
				permadeath_active = true
				permadeath_game_over = false
		MODE_COOP:
			# Co-op — two players share the house. The session can be
			# split-screen (P1 left half, P2 right half) or pass-and-play
			# (one controller at a time). The night is shortened to 30
			# minutes so it doesn't drag — the Guest's hearing is +25%
			# because two people breathing is louder than one. Both
			# players must survive to clear the night.
			coop_active = true
			coop_local_player = 0
			Night.night_length_override = COOP_NIGHT_SECONDS
		MODE_ASYLUM:
			# Asylum — the player IS the Guest. You walk the patrol routes
			# you once feared, hunting your own past run. The Guest AI is
			# repurposed to the player avatar (you move +20% faster because
			# you know the layout) and the "prey" is an NPC echo of you
			# elsewhere in the house. One catch ends the night as a win.
			asylum_active = true
			asylum_catches = 0
			Night.night_length_override = ASYLUM_NIGHT_SECONDS
		MODE_GHOST:
			# Ghost — one player hides, one player hunts. 20-minute night.
			# The hider is invulnerable until spotted; the hunter's catch
			# ends the run. Defaults to "hider" so the first frame renders
			# the hiding overlay even before the role-pick UI has fired.
			ghost_active = true
			ghost_role = GHOST_HUNTER_ROLE_HIDER
			Night.night_length_override = GHOST_NIGHT_SECONDS
		MODE_MARATHON:
			# Marathon — chained 3 nights in a row. Night 1 standard, Night
			# 2 with +15% Guest speed, Night 3 with +30% Guest speed. The
			# night-length override is set to the standard 45 minutes
			# each; per-night bump-ups are applied via the speed query.
			marathon_active = true
			marathon_current_night = 1
			Night.night_length_override = MARATHON_NIGHT_SECONDS
		MODE_IRON_CHEF:
			# Iron Chef — 10-minute hard cap. Player +25% (you're hurrying),
			# Guest +30% (he's hungry). Speedrun timer + PB tracking on.
			# Run ends with "CHAI READY" if the kitchen is reached before
			# the Guest catches you; failure ends on Guest catch.
			iron_chef_active = true
			iron_chef_kitchen_reached = false
			Night.night_length_override = IRON_CHEF_NIGHT_SECONDS
			speedrun_started_ms = Time.get_ticks_msec()
			speedrun_split_times.clear()
			speedrun_completed_ms = 0
			speedrun_final_seconds = 0.0
		MODE_PACIFIST:
			# Pacifist — silence is the rule. The night is shortened to 30
			# real minutes so the run stays tense without dragging. Guest
			# hearing is bumped slightly (+15%) so even soft sounds matter.
			# Any loud sound detected by the audio system calls
			# register_pacifist_strike(); one strike ends the run.
			pacifist_active = true
			pacifist_strikes = 0
			Night.night_length_override = PACIFIST_NIGHT_SECONDS
		MODE_INVISIBLE:
			# Invisible — the Guest cannot see the player at all; he can
			# only hear them. Hearing is bumped (+15%) to compensate.
			# Players must rely on slow, careful movement and audio cues.
			invisible_active = true
		MODE_BLIND:
			# Blind — no flashlight from the start. House lights are dimmed
			# and flicker unpredictably. The player navigates by ambient
			# light, sound, and muscle memory. Guest hearing is +10% so the
			# darkness gives him a small advantage too.
			blind_active = true
			blind_lights_armed = false
		MODE_NOSTALGIA:
			# Nostalgia — heavy VHS filter applied to the camera and UI
			# (chromatic aberration, scanlines, drop-out, tape wobble, tape
			# hiss, slight colour shift). Standard difficulty otherwise so
			# the player can focus on the retro presentation.
			nostalgia_active = true
			nostalgia_overlay_applied = false
		MODE_HORROR:
			# Horror — Guest is 2x faster and every paranormal / scare event
			# fires at 2x the normal frequency. Tension gain is doubled so
			# the Tension meter climbs noticeably faster. Night is shortened
			# to 30 real minutes to keep the run focused.
			horror_active = true
			Night.night_length_override = HORROR_NIGHT_SECONDS
		_:
			pass

# -----------------------------------------------------------------------------
# Modifier queries — consumed by Game / Tension / Night / Guest AI
# -----------------------------------------------------------------------------
func guest_speed_mult() -> float:
	# Endless + Endless Daily layer the NG+5+ Guest speed (+50%) on top of any
	# mode's base multiplier. We multiply (rather than pick) so combos stack
	# correctly: Hardcore Speedrun = HARD_GUEST_SPEED_MULT, Flashlight Speedrun
	# leaves Guest at 1.0 unless Endless is also active, etc.
	var mult: float = 1.0
	if current_mode == MODE_HARD or current_mode == MODE_HARDCORE_SPEEDRUN:
		mult *= HARD_GUEST_SPEED_MULT
	if current_mode == MODE_SPRINT:
		mult *= SPRINT_GUEST_SPEED_MULT
	if current_mode == MODE_ENDLESS or current_mode == MODE_ENDLESS_DAILY:
		mult *= 1.50  # NG+5+ additional Guest speed
	# Stealth trades reduced perception for raw speed (+50% on top of base).
	if current_mode == MODE_STEALTH or stealth_active:
		mult *= STEALTH_GUEST_SPEED_MULT
	# Speedrun Hard stacks hard-mode Guest speed (+20%).
	if current_mode == MODE_SPEEDRUN_HARD or speedrun_hard_active:
		mult *= HARD_GUEST_SPEED_MULT
	# Hide Master — Guest is a touch slower (-10%) because he's actively
	# searching rather than chasing.
	if current_mode == MODE_HIDE_MASTER or hide_master_active:
		mult *= HIDE_MASTER_GUEST_SPEED_MULT
	# Asylum — you ARE the Guest, and you know the layout, so you move
	# +20% faster.
	if current_mode == MODE_ASYLUM or asylum_active:
		mult *= ASYLUM_GUEST_SPEED_MULT
	# Iron Chef — the Guest is hungry and rushes (+30%).
	if current_mode == MODE_IRON_CHEF or iron_chef_active:
		mult *= IRON_CHEF_GUEST_SPEED_MULT
	# Marathon — Guest speed ramps up per night. Night 1 = 1.0, Night 2 =
	# +15%, Night 3 = +30% on top of the prior nights' totals.
	if current_mode == MODE_MARATHON or marathon_active:
		if marathon_current_night >= 2:
			mult *= MARATHON_NIGHT2_GUEST_MULT
		if marathon_current_night >= 3:
			mult *= MARATHON_NIGHT3_GUEST_MULT
	# Hardcore+ stacks hard-mode Guest speed (+20%) on top of everything else.
	if current_mode == MODE_HARDCORE_PLUS or hardcore_plus_active:
		mult *= HARD_GUEST_SPEED_MULT
	# Speedrun+ Stealth — Guest still moves +50% faster despite reduced hearing.
	if current_mode == MODE_SPEEDRUN_STEALTH or speedrun_stealth_active:
		mult *= SPEEDRUN_STEALTH_GUEST_SPEED_MULT
	# Daily Insane — +35% Guest speed on top of base.
	if current_mode == MODE_DAILY_INSANE or daily_insane_active:
		mult *= DAILY_INSANE_GUEST_SPEED_MULT
	# NG+ Insane layers Endless's NG+5+ Guest speed (+50%) on top.
	if current_mode == MODE_NG_PLUS_INSANE or ng_plus_insane_active:
		mult *= 1.50
	# Horror — Guest is 2x faster. Applied last so it always scales the
	# final multiplier regardless of stacking with other modifiers.
	if current_mode == MODE_HORROR or horror_active:
		mult *= HORROR_GUEST_SPEED_MULT
	# Custom Mode — player-set Guest speed (clamped).
	if current_mode == MODE_CUSTOM or custom_active:
		mult *= clampf(float(custom_params.get("guest_speed", 1.0)), CUSTOM_MIN_GUEST_MULT, CUSTOM_MAX_GUEST_MULT)
	return mult

func guest_hearing_mult() -> float:
	var mult: float = 1.0
	if current_mode == MODE_HARD or current_mode == MODE_HARDCORE_SPEEDRUN:
		mult *= HARD_GUEST_HEARING_MULT
	# Stealth halves the Guest's hearing radius so patient movement pays off.
	if current_mode == MODE_STEALTH or stealth_active:
		mult *= STEALTH_GUEST_HEARING_MULT
	# Speedrun Hard stacks hard-mode hearing (+30%).
	if current_mode == MODE_SPEEDRUN_HARD or speedrun_hard_active:
		mult *= HARD_GUEST_HEARING_MULT
	# Stealth Loud — Guest listens a bit harder (he can't hear loud things,
	# so he compensates for soft ones).
	if current_mode == MODE_STEALTH_LOUD or stealth_loud_active:
		mult *= STEALTH_LOUD_GUEST_HEARING_MULT
	# Hide Master — Guest is actively hunting, so hearing is +20%.
	if current_mode == MODE_HIDE_MASTER or hide_master_active:
		mult *= HIDE_MASTER_GUEST_HEARING_MULT
	# Hardcore+ stacks hard-mode hearing (+30%).
	if current_mode == MODE_HARDCORE_PLUS or hardcore_plus_active:
		mult *= HARD_GUEST_HEARING_MULT
	# Speedrun+ Stealth — hearing is 0.70 (less harsh than pure Stealth).
	if current_mode == MODE_SPEEDRUN_STEALTH or speedrun_stealth_active:
		mult *= SPEEDRUN_STEALTH_GUEST_HEARING_MULT
	# Daily Insane — +50% hearing.
	if current_mode == MODE_DAILY_INSANE or daily_insane_active:
		mult *= DAILY_INSANE_GUEST_HEARING_MULT
	# NG+ Insane — +25% hearing on top of base.
	if current_mode == MODE_NG_PLUS_INSANE or ng_plus_insane_active:
		mult *= NG_PLUS_INSANE_GUEST_HEARING_MULT
	# Custom Mode — player-set hearing (clamped).
	if current_mode == MODE_CUSTOM or custom_active:
		mult *= clampf(float(custom_params.get("guest_hearing", 1.0)), CUSTOM_MIN_HEARING, CUSTOM_MAX_HEARING)
	# Co-op — two people breathing is louder than one (+25%).
	if current_mode == MODE_COOP or coop_active:
		mult *= COOP_GUEST_HEARING_MULT
	# Pacifist — Guest listens a touch harder so even soft sounds matter.
	if current_mode == MODE_PACIFIST or pacifist_active:
		mult *= PACIFIST_GUEST_HEARING_MULT
	# Invisible — Guest can't see the player, so he compensates by listening
	# more carefully (+15%).
	if current_mode == MODE_INVISIBLE or invisible_active:
		mult *= INVISIBLE_GUEST_HEARING_MULT
	# Blind — Guest is a touch more attentive because the darkness gives him
	# a small advantage (+10% hearing).
	if current_mode == MODE_BLIND or blind_active:
		mult *= BLIND_GUEST_HEARING_MULT
	# Horror — Guest hears +20% on top of his already-2x speed.
	if current_mode == MODE_HORROR or horror_active:
		mult *= HORROR_GUEST_HEARING_MULT
	return mult

func flashlight_drain_mult() -> float:
	var mult: float = 1.0
	if current_mode == MODE_HARD or current_mode == MODE_HARDCORE_SPEEDRUN:
		mult *= HARD_FLASHLIGHT_DRAIN_MULT
	if current_mode == MODE_SPRINT:
		mult *= SPRINT_FLASHLIGHT_DRAIN_MULT
	if current_mode == MODE_FLASHLIGHT_ONLY or current_mode == MODE_FLASHLIGHT_SPEEDRUN:
		mult *= FLASHLIGHT_ONLY_DRAIN_MULT
	if current_mode == MODE_LIGHTS_OUT:
		mult *= LIGHTS_OUT_FLASHLIGHT_DRAIN_MULT
	# Speedrun Hard stacks hard-mode flashlight drain (2x).
	if current_mode == MODE_SPEEDRUN_HARD or speedrun_hard_active:
		mult *= HARD_FLASHLIGHT_DRAIN_MULT
	# Hardcore+ stacks hard-mode flashlight drain (2x).
	if current_mode == MODE_HARDCORE_PLUS or hardcore_plus_active:
		mult *= HARD_FLASHLIGHT_DRAIN_MULT
	# Daily Insane — 3x flashlight drain.
	if current_mode == MODE_DAILY_INSANE or daily_insane_active:
		mult *= DAILY_INSANE_FLASHLIGHT_DRAIN_MULT
	# NG+ Insane — 2.5x flashlight drain.
	if current_mode == MODE_NG_PLUS_INSANE or ng_plus_insane_active:
		mult *= NG_PLUS_INSANE_FLASHLIGHT_DRAIN_MULT
	# Custom Mode — player-set flashlight drain (clamped).
	if current_mode == MODE_CUSTOM or custom_active:
		mult *= clampf(float(custom_params.get("flashlight_drain", 1.0)), CUSTOM_MIN_DRAIN, CUSTOM_MAX_DRAIN)
	return mult

func tension_gain_mult() -> float:
	var mult: float = 1.0
	if current_mode == MODE_HARD or current_mode == MODE_HARDCORE_SPEEDRUN:
		mult *= HARD_TENSION_GAIN_MULT
	# Endless + Endless Daily lift the tension floor (handled by Tension itself
	# via NGPlus), but we also bump the gain rate a touch to make the endless
	# run feel relentless.
	if current_mode == MODE_ENDLESS or current_mode == MODE_ENDLESS_DAILY:
		mult *= 1.25
	# Speedrun Hard stacks hard-mode tension gain (1.5x).
	if current_mode == MODE_SPEEDRUN_HARD or speedrun_hard_active:
		mult *= HARD_TENSION_GAIN_MULT
	# Hardcore+ stacks hard-mode tension gain (1.5x).
	if current_mode == MODE_HARDCORE_PLUS or hardcore_plus_active:
		mult *= HARD_TENSION_GAIN_MULT
	# Daily Insane — 2x tension gain.
	if current_mode == MODE_DAILY_INSANE or daily_insane_active:
		mult *= DAILY_INSANE_TENSION_GAIN_MULT
	# NG+ Insane — 1.75x tension gain.
	if current_mode == MODE_NG_PLUS_INSANE or ng_plus_insane_active:
		mult *= NG_PLUS_INSANE_TENSION_GAIN_MULT
	# Horror — tension gain is doubled so the meter climbs noticeably faster
	# in tandem with the doubled scare frequency.
	if current_mode == MODE_HORROR or horror_active:
		mult *= HORROR_TENSION_GAIN_MULT
	# Custom Mode — player-set tension gain (clamped).
	if current_mode == MODE_CUSTOM or custom_active:
		mult *= clampf(float(custom_params.get("tension_gain", 1.0)), CUSTOM_MIN_TENSION, CUSTOM_MAX_TENSION)
	return mult

## Player movement speed multiplier. Sprint mode bumps the player by 30%.
## Iron Chef mode bumps the player by 25% (you're hurrying to the kitchen).
func player_speed_mult() -> float:
	var mult: float = 1.0
	if current_mode == MODE_SPRINT:
		mult *= SPRINT_PLAYER_SPEED_MULT
	if current_mode == MODE_IRON_CHEF or iron_chef_active:
		mult *= IRON_CHEF_PLAYER_SPEED_MULT
	return mult

## Should the clock run backwards this run? (Reverse Mode / NG+3 backward night)
func is_clock_reversed() -> bool:
	if current_mode == MODE_REVERSE or reverse_active:
		return true
	if NGPlus and NGPlus.get_modifier("clock_backwards") > 0.0:
		return true
	return false

## True if the current mode is Endless OR any combo that includes Endless. Used
## by Game to skip the 6 AM ending trigger and loop forever.
func is_endless() -> bool:
	if endless_active:
		return true
	return current_mode == MODE_ENDLESS or current_mode == MODE_ENDLESS_DAILY

## True if a speedrun timer is active for this run (either pure speedrun or any
## combo that includes speedrun — Hardcore Speedrun, Daily Speedrun, Flashlight
## Speedrun, Speedrun Hard).
func is_speedrun_mode() -> bool:
	if current_mode == MODE_SPEEDRUN:
		return true
	if current_mode == MODE_HARDCORE_SPEEDRUN:
		return true
	if current_mode == MODE_DAILY_SPEEDRUN:
		return true
	if current_mode == MODE_FLASHLIGHT_SPEEDRUN:
		return true
	if current_mode == MODE_SPEEDRUN_HARD or speedrun_hard_active:
		return true
	# Time-lapse and Tape Race both use the wall-clock timer + split UI.
	if current_mode == MODE_TIMELAPSE or timelapse_active:
		return true
	if current_mode == MODE_TAPE_RACE or tape_race_active:
		return true
	# Speedrun+ Stealth — timed run with stealth-tier reduced hearing.
	if current_mode == MODE_SPEEDRUN_STEALTH or speedrun_stealth_active:
		return true
	return false

## Number of batteries to scatter / spawn this mode. Returns 0 unless a mode
## that grants batteries is active.
func battery_spawn_count() -> int:
	if current_mode == MODE_FLASHLIGHT_ONLY or current_mode == MODE_FLASHLIGHT_SPEEDRUN:
		return FLASHLIGHT_ONLY_BATTERY_COUNT
	if current_mode == MODE_LIGHTS_OUT:
		return LIGHTS_OUT_BATTERY_COUNT
	return 0

## Are the house lights disabled from the start? (Lights Out mode)
func are_lights_disabled() -> bool:
	return current_mode == MODE_LIGHTS_OUT or lights_out_active

## Should the TV play nothing because there are no tapes? (No-Tapes mode)
func is_tv_muted() -> bool:
	return current_mode == MODE_NO_TAPES or no_tapes_active

## Should the Guest be muted because there are no tapes to react to? (No-Tapes mode)
func is_guest_muted() -> bool:
	return current_mode == MODE_NO_TAPES or no_tapes_active

## Should the tapes be missing from the house this run? (No-Tapes mode)
func are_tapes_removed() -> bool:
	return current_mode == MODE_NO_TAPES or no_tapes_active

## Should we disable the BedHide node entirely? (Hard mode requirement)
func is_bed_hide_disabled() -> bool:
	if current_mode == MODE_HARD or current_mode == MODE_HARDCORE_SPEEDRUN:
		return HARD_BED_HIDE_DISABLED
	if current_mode == MODE_HIDE_MASTER or hide_master_active:
		return HIDE_MASTER_BED_HIDE_DISABLED
	if current_mode == MODE_STAMINA or stamina_active:
		return STAMINA_BED_HIDE_DISABLED
	# Speedrun Hard stacks the hard-mode rule that disables bed-hide.
	if current_mode == MODE_SPEEDRUN_HARD or speedrun_hard_active:
		return HARD_BED_HIDE_DISABLED
	# Hardcore+ stacks the hard-mode rule too.
	if current_mode == MODE_HARDCORE_PLUS or hardcore_plus_active:
		return HARD_BED_HIDE_DISABLED
	return false

## Should we disable ALL hiding spots? (No-Hide challenge + Permadeath No-Hide combo)
func are_all_hides_disabled() -> bool:
	if current_mode == MODE_NO_HIDE or no_hide_active:
		return true
	if current_mode == MODE_PERMADEATH_NO_HIDE or permadeath_no_hide_active:
		return true
	# Custom mode with no_hide=true behaves like No-Hide.
	if is_custom() and bool(custom_params.get("no_hide", false)):
		return true
	return false

## Guest vision / sight radius multiplier. Stealth halves it; otherwise 1.0.
func guest_vision_mult() -> float:
	if current_mode == MODE_INVISIBLE or invisible_active:
		return INVISIBLE_GUEST_VISION_MULT
	if current_mode == MODE_STEALTH or stealth_active:
		return STEALTH_GUEST_VISION_MULT
	return 1.0

## Is the car unlocked from the start? (Escape Mode)
func is_car_unlocked() -> bool:
	if current_mode == MODE_ESCAPE or escape_active or escape_car_unlocked:
		return true
	return false

## Is the front door unlocked so the player can leave at any time? (Escape Mode)
func is_front_door_unlocked() -> bool:
	if current_mode == MODE_ESCAPE or escape_active or escape_front_door_unlocked:
		return true
	return false

## Is this run an Escape Mode? UI / Guest AI can detect Escape without comparing
## against the current_mode string directly.
func is_escape_mode() -> bool:
	if current_mode == MODE_ESCAPE or escape_active:
		return true
	return false

## Is this run a Stealth Mode?
func is_stealth_mode() -> bool:
	if current_mode == MODE_STEALTH or stealth_active:
		return true
	return false

## Is this run a Speedrun Hard Mode (15-min night + hard modifiers + timer)?
func is_speedrun_hard_mode() -> bool:
	if current_mode == MODE_SPEEDRUN_HARD or speedrun_hard_active:
		return true
	return false

## Time-lapse wall-clock multiplier. 5.0 means in-game time advances 5x faster
## than real time. 1.0 outside Time-lapse mode.
func time_lapse_mult() -> float:
	if current_mode == MODE_TIMELAPSE or timelapse_active:
		return TIMELAPSE_TIME_MULT
	return 1.0

## True if loud sounds should be blocked / muted entirely (Stealth Loud mode).
func blocks_loud_sounds() -> bool:
	return current_mode == MODE_STEALTH_LOUD or stealth_loud_active

## Sprint stamina drain multiplier. Stamina mode makes sprinting burn 3x the
## stamina per tick. 1.0 outside Stamina mode.
func sprint_drain_mult() -> float:
	if current_mode == MODE_STAMINA or stamina_active:
		return STAMINA_SPRINT_DRAIN_MULT
	return 1.0

## Stamina regeneration multiplier (1.0 = baseline, 0.5 = half). Stamina mode
## halves your idle stamina recovery so you can't simply wait it out.
func stamina_regen_mult() -> float:
	if current_mode == MODE_STAMINA or stamina_active:
		return STAMINA_REGEN_MULT
	return 1.0

## True if Tape Race mode is active. The run ends when all 8 tapes are found.
func is_tape_race() -> bool:
	return current_mode == MODE_TAPE_RACE or tape_race_active

## Number of tapes remaining to collect. Called by the tape system when the
## player picks one up to decrement and check for victory.
func tape_race_count() -> int:
	return TAPE_RACE_TAPE_COUNT

## Called by the tape-pickup system when a tape is grabbed in Tape Race mode.
## Returns true if all 8 tapes have now been collected (run should end with
## victory).
func on_tape_race_collected() -> bool:
	if not tape_race_active:
		return false
	tape_race_tapes_remaining = max(0, tape_race_tapes_remaining - 1)
	return tape_race_tapes_remaining <= 0

## True if Hide Master mode is active (survive 30+ minutes without being caught).
func is_hide_master() -> bool:
	return current_mode == MODE_HIDE_MASTER or hide_master_active

## True if Stamina mode is active (sprint drains 3x faster, regen halved).
func is_stamina() -> bool:
	return current_mode == MODE_STAMINA or stamina_active

## True if Time-lapse mode is active.
func is_timelapse() -> bool:
	return current_mode == MODE_TIMELAPSE or timelapse_active

## True if Hardcore+ mode is active (Hard + Permadeath + no flashlight).
func is_hardcore_plus() -> bool:
	return current_mode == MODE_HARDCORE_PLUS or hardcore_plus_active

## True if the player must scrounge batteries before they can ever turn the
## flashlight on (Hardcore+ has no flashlight from the start, Custom mode
## can opt in too).
func is_flashlight_locked() -> bool:
	if is_hardcore_plus() and HARDCORE_PLUS_NO_FLASHLIGHT:
		return true
	if is_custom() and bool(custom_params.get("no_flashlight", false)):
		return true
	return false

## True if Speedrun+ Stealth mode is active (timed + reduced Guest hearing).
func is_speedrun_stealth() -> bool:
	return current_mode == MODE_SPEEDRUN_STEALTH or speedrun_stealth_active

## True if Daily Insane mode is active (today's daily seed + insane difficulty).
func is_daily_insane() -> bool:
	return current_mode == MODE_DAILY_INSANE or daily_insane_active

## True if NG+ Insane mode is active. Mode is selectable only when NG+ level
## is 5 or higher; check with ng_plus_insane_unlocked() before offering it.
func is_ng_plus_insane() -> bool:
	return current_mode == MODE_NG_PLUS_INSANE or ng_plus_insane_active

## Is NG+ Insane selectable right now? Requires NG+ level >= 5.
func ng_plus_insane_unlocked() -> bool:
	if not NGPlus:
		return false
	var level: int = int(NGPlus.get_modifier("ng_level")) if NGPlus.has_method("get_modifier") else 0
	if level <= 0 and "ng_level" in NGPlus:
		level = int(NGPlus.ng_level) if NGPlus.get("ng_level") != null else 0
	return level >= NG_PLUS_INSANE_REQUIRED_LEVEL

## True if Custom mode is active. The current `custom_params` dict is
## consulted by every modifier query, so callers can read custom params via
## get_custom_param().
func is_custom() -> bool:
	return current_mode == MODE_CUSTOM or custom_active

## Read a single custom-mode parameter by name. Returns the default if the
## parameter is unset or Custom mode is inactive. Keys: night_seconds,
## guest_speed, guest_hearing, flashlight_drain, tension_gain, permadeath,
## no_flashlight, no_hide.
func get_custom_param(key: String) -> Variant:
	if not is_custom():
		return custom_params.get(key)
	return custom_params.get(key)

## Set a custom-mode parameter by name. Values are clamped to the safe
## ranges defined by CUSTOM_MIN_/CUSTOM_MAX_ constants. Call this BEFORE
## select_mode(MODE_CUSTOM) to pre-load the player's choices.
func set_custom_param(key: String, value: Variant) -> void:
	match key:
		"night_seconds":
			custom_params["night_seconds"] = clampf(float(value), CUSTOM_MIN_NIGHT, CUSTOM_MAX_NIGHT)
		"guest_speed":
			custom_params["guest_speed"] = clampf(float(value), CUSTOM_MIN_GUEST_MULT, CUSTOM_MAX_GUEST_MULT)
		"guest_hearing":
			custom_params["guest_hearing"] = clampf(float(value), CUSTOM_MIN_HEARING, CUSTOM_MAX_HEARING)
		"flashlight_drain":
			custom_params["flashlight_drain"] = clampf(float(value), CUSTOM_MIN_DRAIN, CUSTOM_MAX_DRAIN)
		"tension_gain":
			custom_params["tension_gain"] = clampf(float(value), CUSTOM_MIN_TENSION, CUSTOM_MAX_TENSION)
		"permadeath":
			custom_params["permadeath"] = bool(value)
		"no_flashlight":
			custom_params["no_flashlight"] = bool(value)
		"no_hide":
			custom_params["no_hide"] = bool(value)
		_:
			pass

## Replace the entire custom_params dict at once. Useful for loading a saved
## preset. Unknown keys are ignored; numeric values are clamped.
func set_custom_params(params: Dictionary) -> void:
	for k in params.keys():
		set_custom_param(str(k), params[k])

# -----------------------------------------------------------------------------
# Round-6 mode accessors — Co-op / Asylum / Ghost / Marathon / Iron Chef
# -----------------------------------------------------------------------------
## True if Co-op mode is active (two-player session).
func is_coop() -> bool:
	return current_mode == MODE_COOP or coop_active

## Returns the local player's slot (0 = P1, 1 = P2) for Co-op. Defaults to 0.
func get_coop_local_player() -> int:
	return coop_local_player

## Set which player slot the local human is in for Co-op. Call before scene
## change so the right input bindings / view-port land correctly.
func set_coop_local_player(slot: int) -> void:
	coop_local_player = clampi(slot, 0, COOP_PLAYER_COUNT - 1)

## True if Asylum mode is active (you are the Guest).
func is_asylum() -> bool:
	return current_mode == MODE_ASYLUM or asylum_active

## Called by the AI when the player-as-Guest catches the NPC echo. Returns
## true if the run should now end as a victory.
func on_asylum_catch() -> bool:
	if not asylum_active:
		return false
	asylum_catches += 1
	return asylum_catches >= ASYLUM_CATCH_TARGET

## True if Ghost mode is active (one hides, one hunts).
func is_ghost() -> bool:
	return current_mode == MODE_GHOST or ghost_active

## True if the local player is the Hunter in Ghost mode.
func is_ghost_hunter() -> bool:
	return is_ghost() and ghost_role == GHOST_HUNTER_ROLE_HUNTER

## True if the local player is the Hider in Ghost mode.
func is_ghost_hider() -> bool:
	return is_ghost() and ghost_role == GHOST_HUNTER_ROLE_HIDER

## Assign the local player's role in Ghost mode. Defaults to "hider" so the
## first frame renders the hiding overlay even before the role-pick UI fires.
func set_ghost_role(role: String) -> void:
	if role == GHOST_HUNTER_ROLE_HUNTER or role == GHOST_HUNTER_ROLE_HIDER:
		ghost_role = role

## True if Marathon mode is active (chained 3 nights).
func is_marathon() -> bool:
	return current_mode == MODE_MARATHON or marathon_active

## Returns the current Marathon night (1..3). Bumped by Night when a morning
## transition fires and marathon_active is true.
func get_marathon_night() -> int:
	return marathon_current_night

## Called by Night when morning arrives in Marathon mode. Returns true if the
## run should advance to the next night (and the player has cleared the
## current one). The caller is expected to reset per-night scratch state
## (tapes, catches, etc.) before bumping the counter.
func on_marathon_morning() -> bool:
	if not marathon_active:
		return false
	# Stamp the per-night split flag for the night we just finished.
	if marathon_current_night == 1:
		mark_marathon_night2()
	elif marathon_current_night == 2:
		mark_marathon_night3()
	if marathon_current_night >= MARATHON_TOTAL_NIGHTS:
		return false  # Night 3 complete — caller queues the marathon-victory ending.
	marathon_current_night += 1
	return true

## True if Iron Chef mode is active (reach the kitchen + make chai).
func is_iron_chef() -> bool:
	return current_mode == MODE_IRON_CHEF or iron_chef_active

## Called by the kitchen interaction when the player reaches the stove. Sets
## the reached flag and returns true so the caller can end the run with the
## "CHAI READY" ending card.
func on_iron_chef_kitchen_reached() -> bool:
	if not iron_chef_active:
		return false
	iron_chef_kitchen_reached = true
	return true

## True if Pacifist mode is active (must never make noise to win).
func is_pacifist() -> bool:
	return current_mode == MODE_PACIFIST or pacifist_active

## Called by the audio system when a loud sound is detected during a Pacifist
## run. Returns true if this is the first strike (i.e. the run should end with
## the "BROKEN SILENCE" failure banner).
func register_pacifist_strike() -> bool:
	if not pacifist_active:
		return false
	pacifist_strikes += 1
	return pacifist_strikes >= 1

## Number of loud-noise strikes accumulated so far in the current Pacifist run.
func pacifist_strike_count() -> int:
	return pacifist_strikes

## True if Invisible mode is active (Guest can't see the player, only hears).
func is_invisible() -> bool:
	return current_mode == MODE_INVISIBLE or invisible_active

## True if Blind mode is active (no flashlight, dimmed flickering lights).
func is_blind() -> bool:
	return current_mode == MODE_BLIND or blind_active

## Should the flashlight be locked because we're in Blind mode?
func is_blind_flashlight_locked() -> bool:
	return is_blind() and BLIND_NO_FLASHLIGHT

## Should the house lights be dimmed because we're in Blind mode?
func are_blind_lights_dimmed() -> bool:
	return is_blind() and BLIND_LIGHTS_DIMMED

## Should the house lights flicker because we're in Blind mode?
func are_blind_lights_flickering() -> bool:
	return is_blind() and BLIND_LIGHTS_FLICKER

## Called by the lighting system when it has armed the flicker effect for a
## Blind run. Prevents redundant reconfigure calls across scene transitions.
func mark_blind_lights_armed() -> void:
	if blind_active:
		blind_lights_armed = true

## True if Nostalgia mode is active (heavy VHS filter).
func is_nostalgia() -> bool:
	return current_mode == MODE_NOSTALGIA or nostalgia_active

## True if the VHS post-process overlay should be applied to the camera this
## frame (camera module consults this before adding the filter node so the
## overlay doesn't double-stack on scene transitions).
func should_apply_nostalgia_overlay() -> bool:
	return is_nostalgia() and not nostalgia_overlay_applied

## Called by the camera / UI once the VHS overlay has been attached so we
## don't keep adding it across scene transitions.
func mark_nostalgia_overlay_applied() -> void:
	if nostalgia_active:
		nostalgia_overlay_applied = true

## True if Horror mode is active (Guest 2x faster, events 2x more frequent).
func is_horror() -> bool:
	return current_mode == MODE_HORROR or horror_active

## Multiplier applied to scare / paranormal event frequencies in Horror mode.
## Returns 1.0 outside Horror mode.
func event_frequency_mult() -> float:
	if current_mode == MODE_HORROR or horror_active:
		return HORROR_EVENT_FREQ_MULT
	return 1.0

## True if the player has already reached the kitchen in Iron Chef mode.
func has_iron_chef_reached_kitchen() -> bool:
	return iron_chef_kitchen_reached

# -----------------------------------------------------------------------------
# Speedrun split handling
# -----------------------------------------------------------------------------
## Record a split. `index` is 0..3 (matches SPLIT_LABELS). Safe to call
## multiple times — only the first call per index is kept.
func record_split(index: int) -> void:
	if not is_speedrun_mode():
		return
	if index < 0 or index >= SPLIT_LABELS.size():
		return
	# Pad with -1 markers so consumers can show "pending" vs "done".
	while speedrun_split_times.size() <= index:
		speedrun_split_times.append(-1)
	if int(speedrun_split_times[index]) >= 0:
		return  # already recorded
	var now_ms: int = Time.get_ticks_msec()
	var elapsed_ms: int = now_ms - speedrun_started_ms
	speedrun_split_times[index] = elapsed_ms

## Returns an Array of [label:String, ms:int] for the UI to render.
func get_split_display() -> Array:
	var out: Array = []
	for i in range(SPLIT_LABELS.size()):
		var label: String = SPLIT_LABELS[i]
		var ms_val: int = 0
		if i < speedrun_split_times.size():
			ms_val = int(speedrun_split_times[i])
		out.append([label, ms_val])
	return out

## Finalise the speedrun. Called by Game on ending. Works for pure Speedrun AND
## the Hardcore/Daily/Flashlight Speedrun combos (each has its own PB).
func finalise_speedrun() -> float:
	if not is_speedrun_mode():
		return 0.0
	speedrun_completed_ms = Time.get_ticks_msec()
	speedrun_final_seconds = float(speedrun_completed_ms - speedrun_started_ms) / 1000.0
	# Mark the "Ending triggered" split if not already.
	record_split(SPLIT_LABELS.size() - 1)
	# Update best-time record.
	var prev_best := get_speedrun_best_seconds()
	if prev_best <= 0.0 or speedrun_final_seconds < prev_best:
		_save_speedrun_best(speedrun_final_seconds)
	# Append to history for top-10% check.
	_append_speedrun_history(speedrun_final_seconds)
	return speedrun_final_seconds

## True if the run's final time is in the top 10% of all run times.
## Uses simple linear ranking against the persisted history.
func is_top_tenth_speedrun() -> bool:
	var history: Array = _load_speedrun_history()
	if history.size() < 5:
		# Need a few data points before we crown gold trophies.
		return false
	var sorted: Array = history.duplicate()
	sorted.sort()
	# Top 10% = fastest 10% of the list
	var n: int = max(1, int(round(float(sorted.size()) * 0.1)))
	var threshold: float = float(sorted[n - 1])
	return speedrun_final_seconds > 0.0 and speedrun_final_seconds <= threshold

# -----------------------------------------------------------------------------
# Permadeath flow
# -----------------------------------------------------------------------------
## Called by Game.player_caught when the catch happens inside a permadeath run.
## Returns true if the run should now end with the "PERMADEATH — ARHAM'S NIGHT
## HAS ENDED" banner.
func on_permadeath_catch() -> bool:
	if not permadeath_active:
		return false
	permadeath_game_over = true
	return true

# -----------------------------------------------------------------------------
# Persistence — completed-mode flags
# -----------------------------------------------------------------------------
func mark_hardcore_complete() -> void:
	_save_bool(HARDCORE_PATH, true)

func mark_permadeath_complete() -> void:
	_save_bool(PERMADEATH_PATH, true)

func mark_no_hide_complete() -> void:
	_save_bool(NO_HIDE_PATH, true)

func mark_sprint_complete() -> void:
	_save_bool(SPRINT_PATH, true)

func mark_flashlight_only_complete() -> void:
	_save_bool(FLASHLIGHT_ONLY_PATH, true)

func mark_lights_out_complete() -> void:
	_save_bool(LIGHTS_OUT_PATH, true)

func mark_no_tapes_complete() -> void:
	_save_bool(NO_TAPES_PATH, true)

func mark_reverse_complete() -> void:
	_save_bool(REVERSE_PATH, true)

func mark_endless_complete() -> void:
	_save_bool(ENDLESS_PATH, true)

func mark_hardcore_speedrun_complete() -> void:
	_save_bool(HARDCORE_SPEEDRUN_PATH, true)

func mark_permadeath_no_hide_complete() -> void:
	_save_bool(PERMADEATH_NO_HIDE_PATH, true)

func mark_daily_speedrun_complete() -> void:
	_save_bool(DAILY_SPEEDRUN_PATH, true)

func mark_flashlight_speedrun_complete() -> void:
	_save_bool(FLASHLIGHT_SPEEDRUN_PATH, true)

func mark_endless_daily_complete() -> void:
	_save_bool(ENDLESS_DAILY_PATH, true)

func mark_escape_complete() -> void:
	_save_bool(ESCAPE_PATH, true)

func mark_stealth_complete() -> void:
	_save_bool(STEALTH_PATH, true)

func mark_speedrun_hard_complete() -> void:
	_save_bool(SPEEDRUN_HARD_PATH, true)

func mark_timelapse_complete() -> void:
	_save_bool(TIMELAPSE_PATH, true)

func mark_stealth_loud_complete() -> void:
	_save_bool(STEALTH_LOUD_PATH, true)

func mark_tape_race_complete() -> void:
	_save_bool(TAPE_RACE_PATH, true)

func mark_hide_master_complete() -> void:
	_save_bool(HIDE_MASTER_PATH, true)

func mark_stamina_complete() -> void:
	_save_bool(STAMINA_PATH, true)

func mark_hardcore_plus_complete() -> void:
	_save_bool(HARDCORE_PLUS_PATH, true)

func mark_speedrun_stealth_complete() -> void:
	_save_bool(SPEEDRUN_STEALTH_PATH, true)

func mark_daily_insane_complete() -> void:
	_save_bool(DAILY_INSANE_PATH, true)

func mark_ng_plus_insane_complete() -> void:
	_save_bool(NG_PLUS_INSANE_PATH, true)

func mark_custom_complete() -> void:
	_save_bool(CUSTOM_PATH, true)

func mark_coop_complete() -> void:
	_save_bool(COOP_PATH, true)

func mark_asylum_complete() -> void:
	_save_bool(ASYLUM_PATH, true)

func mark_ghost_complete() -> void:
	_save_bool(GHOST_PATH, true)

func mark_marathon_complete() -> void:
	_save_bool(MARATHON_PATH, true)

func mark_iron_chef_complete() -> void:
	_save_bool(IRON_CHEF_PATH, true)

func mark_pacifist_complete() -> void:
	_save_bool(PACIFIST_PATH, true)

func mark_invisible_complete() -> void:
	_save_bool(INVISIBLE_PATH, true)

func mark_blind_complete() -> void:
	_save_bool(BLIND_PATH, true)

func mark_nostalgia_complete() -> void:
	_save_bool(NOSTALGIA_PATH, true)

func mark_horror_complete() -> void:
	_save_bool(HORROR_PATH, true)

## Per-night marathon split flags. Stamped by on_marathon_morning() when the
## player clears each chained night (night 2 stamped on first morning,
## night 3 stamped on second morning). Marathon completion flag is the
## end-of-Night-3 stamp.
func mark_marathon_night2() -> void:
	_save_bool(MARATHON_NIGHT2_PATH, true)

func mark_marathon_night3() -> void:
	_save_bool(MARATHON_NIGHT3_PATH, true)

func has_hardcore_complete() -> bool:
	return _load_bool(HARDCORE_PATH)

func has_permadeath_complete() -> bool:
	return _load_bool(PERMADEATH_PATH)

func has_no_hide_complete() -> bool:
	return _load_bool(NO_HIDE_PATH)

func has_sprint_complete() -> bool:
	return _load_bool(SPRINT_PATH)

func has_flashlight_only_complete() -> bool:
	return _load_bool(FLASHLIGHT_ONLY_PATH)

func has_lights_out_complete() -> bool:
	return _load_bool(LIGHTS_OUT_PATH)

func has_no_tapes_complete() -> bool:
	return _load_bool(NO_TAPES_PATH)

func has_reverse_complete() -> bool:
	return _load_bool(REVERSE_PATH)

func has_endless_complete() -> bool:
	return _load_bool(ENDLESS_PATH)

func has_hardcore_speedrun_complete() -> bool:
	return _load_bool(HARDCORE_SPEEDRUN_PATH)

func has_permadeath_no_hide_complete() -> bool:
	return _load_bool(PERMADEATH_NO_HIDE_PATH)

func has_daily_speedrun_complete() -> bool:
	return _load_bool(DAILY_SPEEDRUN_PATH)

func has_flashlight_speedrun_complete() -> bool:
	return _load_bool(FLASHLIGHT_SPEEDRUN_PATH)

func has_endless_daily_complete() -> bool:
	return _load_bool(ENDLESS_DAILY_PATH)

func has_escape_complete() -> bool:
	return _load_bool(ESCAPE_PATH)

func has_stealth_complete() -> bool:
	return _load_bool(STEALTH_PATH)

func has_speedrun_hard_complete() -> bool:
	return _load_bool(SPEEDRUN_HARD_PATH)

func has_timelapse_complete() -> bool:
	return _load_bool(TIMELAPSE_PATH)

func has_stealth_loud_complete() -> bool:
	return _load_bool(STEALTH_LOUD_PATH)

func has_tape_race_complete() -> bool:
	return _load_bool(TAPE_RACE_PATH)

func has_hide_master_complete() -> bool:
	return _load_bool(HIDE_MASTER_PATH)

func has_stamina_complete() -> bool:
	return _load_bool(STAMINA_PATH)

func has_hardcore_plus_complete() -> bool:
	return _load_bool(HARDCORE_PLUS_PATH)

func has_speedrun_stealth_complete() -> bool:
	return _load_bool(SPEEDRUN_STEALTH_PATH)

func has_daily_insane_complete() -> bool:
	return _load_bool(DAILY_INSANE_PATH)

func has_ng_plus_insane_complete() -> bool:
	return _load_bool(NG_PLUS_INSANE_PATH)

func has_custom_complete() -> bool:
	return _load_bool(CUSTOM_PATH)

func has_coop_complete() -> bool:
	return _load_bool(COOP_PATH)

func has_asylum_complete() -> bool:
	return _load_bool(ASYLUM_PATH)

func has_ghost_complete() -> bool:
	return _load_bool(GHOST_PATH)

func has_marathon_complete() -> bool:
	return _load_bool(MARATHON_PATH)

func has_iron_chef_complete() -> bool:
	return _load_bool(IRON_CHEF_PATH)

func has_pacifist_complete() -> bool:
	return _load_bool(PACIFIST_PATH)

func has_invisible_complete() -> bool:
	return _load_bool(INVISIBLE_PATH)

func has_blind_complete() -> bool:
	return _load_bool(BLIND_PATH)

func has_nostalgia_complete() -> bool:
	return _load_bool(NOSTALGIA_PATH)

func has_horror_complete() -> bool:
	return _load_bool(HORROR_PATH)

func has_marathon_night2_complete() -> bool:
	return _load_bool(MARATHON_NIGHT2_PATH)

func has_marathon_night3_complete() -> bool:
	return _load_bool(MARATHON_NIGHT3_PATH)

# -----------------------------------------------------------------------------
# Persistence — speedrun best + history
# -----------------------------------------------------------------------------
func get_speedrun_best_seconds() -> float:
	if not FileAccess.file_exists(SPEEDRUN_BEST_PATH):
		return 0.0
	var f := FileAccess.open(SPEEDRUN_BEST_PATH, FileAccess.READ)
	if f == null:
		return 0.0
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return 0.0
	return float((parsed as Dictionary).get("best_seconds", 0.0))

func _save_speedrun_best(seconds: float) -> void:
	var data := {
		"best_seconds": seconds,
		"recorded_iso": Time.get_datetime_string_from_system(true),
	}
	var f := FileAccess.open(SPEEDRUN_BEST_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("[Challenge] could not write %s" % SPEEDRUN_BEST_PATH)
		return
	f.store_string(JSON.stringify(data))
	f.close()

func _append_speedrun_history(seconds: float) -> void:
	var history: Array = _load_speedrun_history()
	history.append(seconds)
	# Cap history at 200 entries — keeps the top-10% computation cheap.
	if history.size() > 200:
		history = history.slice(history.size() - 200, 200)
	var f := FileAccess.open(SPEEDRUN_HISTORY_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"times": history}))
	f.close()

func _load_speedrun_history() -> Array:
	if not FileAccess.file_exists(SPEEDRUN_HISTORY_PATH):
		return []
	var f := FileAccess.open(SPEEDRUN_HISTORY_PATH, FileAccess.READ)
	if f == null:
		return []
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	var v: Variant = (parsed as Dictionary).get("times", [])
	if typeof(v) != TYPE_ARRAY:
		return []
	var out: Array = []
	for x in v:
		out.append(float(x))
	return out

# -----------------------------------------------------------------------------
# Daily challenge
# -----------------------------------------------------------------------------
## Returns today's date as YYYYMMDD integer. Used both as the daily seed and
## as the suffix for the daily save file.
func _today_seed() -> int:
	var d := Time.get_datetime_dict_from_system()
	return int(d.year) * 10000 + int(d.month) * 100 + int(d.day)

## Stable flavour text from a seed. Cycles through a fixed list so the menu
## always has something to say ("SIDE: KITCHEN", "BEDROOM", ...).
func _flavour_for_seed(seed_val: int) -> String:
	if seed_val == 0:
		return "TODAY'S NIGHT"
	var sides := [
		"SIDE: KITCHEN",
		"SIDE: BEDROOM",
		"SIDE: ATTIC",
		"SIDE: BASEMENT",
		"SIDE: HALLWAY",
		"SIDE: STUDY",
		"GUEST IS HUNGRY",
		"THE HOUSE REMEMBERS",
		"NO LIGHT TONIGHT",
		"DINNER FOR TWO",
		"DO NOT ANSWER",
		"NADEEM WAITS",
	]
	var idx: int = abs(seed_val) % sides.size()
	return sides[idx]

## Path to the daily save file for the given seed (or today by default).
func daily_path(seed_val: int = 0) -> String:
	if seed_val == 0:
		seed_val = _today_seed()
	return "%s%d%s" % [DAILY_PREFIX, seed_val, DAILY_SUFFIX]

## True if the player has already completed today's daily.
func has_daily_complete_today() -> bool:
	return _load_bool(daily_path())

func mark_daily_complete_today() -> void:
	_save_bool(daily_path(), true)

## True if a daily is currently selected.
func is_daily() -> bool:
	return current_mode == MODE_DAILY

# -----------------------------------------------------------------------------
# Low-level save helpers
# -----------------------------------------------------------------------------
func _save_bool(path: String, value: bool) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("[Challenge] could not write %s" % path)
		return
	f.store_string(JSON.stringify({"value": value}))
	f.close()

func _load_bool(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	return bool((parsed as Dictionary).get("value", false))