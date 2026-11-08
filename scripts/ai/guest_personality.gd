extends Node
class_name GuestPersonality

## GuestPersonality — three smoothed attributes that drive Guest behavior,
## plus a personality ARCHETYPE that biases HOW those attributes are used.
##
## The Guest feels like a CHARACTER when these three knobs shift over time:
##   curiosity   - how interested the Guest is in finding the player
##   aggression  - how hostile / direct the Guest's pursuit is
##   patience    - how long the Guest will wait outside a hide spot
##
## All changes are gentle (per-second rates), so the Guest never feels like
## a sudden switch flipped. Behavior is read once per frame by guest_ai.gd
## (it never needs to call mutators every frame — the natural decay below
## does the smoothing automatically).
##
## -------------------------------------------------------------------------
# Personality ARCHETYPES
#
# On top of the base curiosity/aggression/patience knobs, each Guest picks
# one of five archetypes. The archetype shapes *how* the base knobs are
# used: the WATCHER biases patience up and prefers to stand still in front
# of the player; the HUNTER drives aggression past 1.0 conceptually and
# uses a faster chase multiplier; the TRICKSTER occasionally reports
# "wrong" target points; the LOVER never enters the catch state; the
# FORGETTER tracks how long it has been since the player was last seen
# and lets everything reset once that gap crosses a threshold.
#
# The enum is *additive* to the existing system — base attribute behavior
# is unchanged when the archetype is NEUTRAL (the default).
#
# Archetypes are assigned at run start via GuestPersonality.assign_archetype()
# and queried once per frame by guest_ai.gd through the public query methods
# at the bottom of this file.
enum Archetype {
    NEUTRAL,    ## No archetype override — existing default behavior.
    WATCHER,    ## Patient, watches for hours. Long patience, slow speed.
    HUNTER,     ## Aggressive, fast, persistent. High aggression bias.
    TRICKSTER,    ## Misleads the player — reports wrong chase targets.
    LOVER,      ## Never attacks, just follows. Catch logic is bypassed.
    FORGETTER,    ## Forgets the player after losing line-of-sight.
}

# --- Attribute ranges ----------------------------------------------------------

## curiosity 0..1 — 0 = barely aware, 1 = "something is in this house with me"
@export var curiosity: float = 0.05
## aggression 0..1 — 0 = passive, 1 = active hunter / chases hard
@export var aggression: float = 0.05
## patience 0..1 — 0 = no tolerance (gives up fast), 1 = waits forever
@export var patience: float = 1.0

# --- Tuning --------------------------------------------------------------------

## How fast the values relax toward their idle (drift-toward) targets.
## Smoothing is per-second; clamp() keeps us inside [0, 1].
@export var smooth_rate: float = 0.4

## Drift targets — these are where the personality "wants to be" when no
## outside stimulus is happening. Set to mildly low so the Guest is mostly
## dormant until something pokes him.
@export var idle_curiosity: float = 0.05
@export var idle_aggression: float = 0.05
@export var idle_patience: float = 0.85

## Used by guest_ai to remember the last time the Guest *saw* the player so
## we can throttle "recognition" reactions.
var last_player_seen_time: float = -10000.0

## Decay-only state (so we can throttle per-frame work). All rates are /sec.
var _noise_bump_timer: float = 0.0
var _player_still_timer: float = 0.0

# --- Reference back to the host Guest ------------------------------------------

var _guest: Node3D = null

## Currently active archetype for this Guest. NEUTRAL means the existing
## default behavior is used unmodified.
var archetype: int = Archetype.NEUTRAL

# --- Per-archetype tuning ------------------------------------------------------
#
# Each archetype biases the base attribute targets, the catch decision, and
# the chase-target picker. All bias values are designed to layer on top of
# the existing API — guest_ai.gd queries the modifiers and applies them.

## Patience floor per archetype. WATCHER floats patience up, FORGETTER
## lets it drop fast so the Guest gives up quickly when it loses sight.
const ARCHETYPE_PATIENCE_BIAS: Dictionary = {
    Archetype.NEUTRAL:   0.00,  # base
    Archetype.WATCHER:    0.40,  # long-haul stayer
    Archetype.HUNTER:     0.10,  # persistent but not patient
    Archetype.TRICKSTER:  0.00,  # base
    Archetype.LOVER:      0.20,  # patient in a friendly way
    Archetype.FORGETTER:  -0.30, # gives up fast
}

## Aggression floor per archetype. HUNTER drives aggression hard; LOVER
## keeps it pinned low so it never enters catch mode.
const ARCHETYPE_AGGRESSION_BIAS: Dictionary = {
    Archetype.NEUTRAL:   0.00,
    Archetype.WATCHER:   -0.05,  # calmer observer
    Archetype.HUNTER:    0.35,   # always pushing
    Archetype.TRICKSTER: 0.05,   # mildly chaotic
    Archetype.LOVER:     -0.20,  # never aggressive
    Archetype.FORGETTER: 0.00,
}

## Speed multiplier on top of the existing variant speeds — used by guest_ai.gd
## when picking effective chase/patrol speed.
const ARCHETYPE_CHASE_SPEED_MULT: Dictionary = {
    Archetype.NEUTRAL:   1.0,
    Archetype.WATCHER:   0.80,  # slow, deliberate
    Archetype.HUNTER:    1.25,  # fast and persistent
    Archetype.TRICKSTER: 1.05,
    Archetype.LOVER:     0.70,  # dawdles after the player
    Archetype.FORGETTER: 1.10,
}
const ARCHETYPE_PATROL_SPEED_MULT: Dictionary = {
    Archetype.NEUTRAL:   1.0,
    Archetype.WATCHER:   0.75,
    Archetype.HUNTER:    1.10,
    Archetype.TRICKSTER: 1.00,
    Archetype.LOVER:     0.65,
    Archetype.FORGETTER: 1.00,
}

## Seconds since last line-of-sight before FORGETTER fully resets its
## mental model (clears last known position, drops curiosity/aggression).
const FORGETTER_RESET_AFTER_SEC: float = 8.0

## Trickster chance per second to "swap" the target it reports to
## guest_ai.gd for a wrong nearby point (so the player sees the Guest
## walking the wrong way).
const TRICKSTER_SWAP_CHANCE_PER_SEC: float = 0.6

## --- FORGETTER state
var _seconds_since_lost_los: float = 0.0
## --- TRICKSTER state
var _trickster_swap_cooldown: float = 0.0
## --- LOVER state — once true, the Guest will not perform catch logic.
var _lover_pacifist: bool = false

func _init(guest: Node3D) -> void:
    _guest = guest

func reset_run() -> void:
    curiosity = 0.05
    aggression = 0.05
    patience = 0.85
    _noise_bump_timer = 0.0
    _player_still_timer = 0.0
    last_player_seen_time = -10000.0
    _seconds_since_lost_los = 0.0
    _trickster_swap_cooldown = 0.0
    _lover_pacifist = false

# --- Archetype assignment ------------------------------------------------------

## Assign a personality archetype for this Guest. Also re-biases the
## base attribute idle targets so the Guest settles into character over the
## next few frames of smoothing.
func assign_archetype(a: int) -> void:
    archetype = clamp(a, Archetype.NEUTRAL, Archetype.FORGETTER)
    _reapply_archetype_bias()

## Apply archetype bias to the base attribute idle targets. Called on
## assign and from _ready (so a loaded save re-applies the bias).
func _reapply_archetype_bias() -> void:
    var p_bias: float = float(ARCHETYPE_PATIENCE_BIAS.get(archetype, 0.0))
    var a_bias: float = float(ARCHETYPE_AGGRESSION_BIAS.get(archetype, 0.0))
    # Idle targets stay neutral; we bias the *current* values toward the
    # archetype's resting position so the Guest's personality snaps to
    # character without an immediate "I see you" spike.
    var target_patience: float = clampf(0.85 + p_bias, 0.0, 1.0)
    var target_aggression: float = clampf(0.05 + a_bias, 0.0, 1.0)
    idle_patience = target_patience
    idle_aggression = target_aggression
    # Snap patience/aggression so the bias is visible immediately, not
    # after several seconds of smoothing.
    patience = target_patience
    aggression = target_aggression

# --- Drift tick ----------------------------------------------------------------

## Per-frame smoothing. Cheap (one clamp + lerp per attribute).
## Called from guest_ai._physics_process so all state stays in sync.
func tick(delta: float) -> void:
    # Decay any timed bumps
    if _noise_bump_timer > 0.0:
        _noise_bump_timer = maxf(0.0, _noise_bump_timer - delta)
    # Drift toward idle targets. Use exponential smoothing so the rate is
    # frame-rate independent.
    var a: float = clampf(delta * smooth_rate * 2.0, 0.0, 1.0)
    curiosity = lerpf(curiosity, idle_curiosity, a)
    aggression = lerpf(aggression, idle_aggression, a)
    patience = lerpf(patience, idle_patience, a)
    # Archetype-specific per-frame work
    _tick_archetype(delta)

## Per-frame archetype logic. Cheap (one timer + one conditional).
func _tick_archetype(delta: float) -> void:
    match archetype:
        Archetype.FORGETTER:
            _tick_forgetter(delta)
        Archetype.TRICKSTER:
            _tick_trickster(delta)
        Archetype.LOVER:
            _tick_lover(delta)
        _:  # NEUTRAL / WATCHER / HUNTER — no per-frame work needed
            pass

# --- FORGETTER ----------------------------------------------------------------

## FORGETTER: when the Guest loses line-of-sight for FORGETTER_RESET_AFTER_SEC
## seconds, it fully resets — drops curiosity/aggression to idle and clears
## any "last known" markers. Call register_lost_los() once per frame from
## guest_ai when the player is not visible.
func _tick_forgetter(delta: float) -> void:
    _seconds_since_lost_los += delta
    if _seconds_since_lost_los >= FORGETTER_RESET_AFTER_SEC:
        _seconds_since_lost_los = 0.0
        # Reset mental state: curiosity & aggression both drop, patience
        # stays at idle. The Guest "forgets" it ever saw you.
        curiosity = idle_curiosity
        aggression = idle_aggression
        last_player_seen_time = -10000.0

## Called by guest_ai each frame: did we see the player this tick?
func register_los_state(can_see_player: bool) -> void:
    if archetype != Archetype.FORGETTER:
        return
    if can_see_player:
        _seconds_since_lost_los = 0.0
    # _tick_forgetter() bumps the clock when LOS is not held.

# --- TRICKSTER ----------------------------------------------------------------

## TRICKSTER: each tick has a small chance to swap the next chase target
## with a wrong one (a point mirrored across the Guest's position, or
## a random room corner). Call trickster_maybe_swap_target() from guest_ai
## when picking a CHASE target.
func _tick_trickster(delta: float) -> void:
    if _trickster_swap_cooldown > 0.0:
        _trickster_swap_cooldown = maxf(0.0, _trickster_swap_cooldown - delta)

## Should the next chase target be swapped with a "wrong" point? Returns
## the swapped target if so, else returns Vector3.INF (no swap).
func trickster_maybe_swap_target(target: Vector3, guest_pos: Vector3) -> Vector3:
    if archetype != Archetype.TRICKSTER:
        return Vector3.INF
    if _trickster_swap_cooldown > 0.0:
        return Vector3.INF
    if randf() < (TRICKSTER_SWAP_CHANCE_PER_SEC * 0.016):  # ~per-tick
        _trickster_swap_cooldown = 4.0  # don't swap again for a few seconds
        # "Wrong" target: reflect across the Guest so the Guest walks away
        # from the player toward a mirror-image point.
        var mirror := Vector3(
            guest_pos.x + (guest_pos.x - target.x),
            target.y,
            guest_pos.z + (guest_pos.z - target.z),
        )
        return mirror
    return Vector3.INF

# --- LOVER --------------------------------------------------------------------

## LOVER: never performs catch logic. Pacifist flag stays true once set.
func _tick_lover(_delta: float) -> void:
    if archetype == Archetype.LOVER and not _lover_pacifist:
        _lover_pacifist = true

## Should the Guest be allowed to catch the player this tick? LOVER says no.
func allows_catch() -> bool:
    if archetype == Archetype.LOVER:
        return false
    return true

# --- Public mutators -----------------------------------------------------------

## Called when the Guest hears the player (footstep / loud object). Loudness
## 0..1. A loud noise spikes curiosity to 1.0 so the Guest starts hunting.
func register_noise(loudness: float) -> void:
    if loudness >= 0.9:
        # Sprint / loud object: snap to max curiosity (smoothed to 1.0 over a
        # frame, not instant — we still let the lerp above absorb the rest).
        curiosity = maxf(curiosity, 1.0)
        _noise_bump_timer = 0.6
    else:
        # Quiet noise: bump curiosity proportionally but don't max it.
        var bump: float = clampf(loudness * 0.6, 0.05, 0.6)
        curiosity = clampf(curiosity + bump, 0.0, 1.0)
        _noise_bump_timer = 0.3

## Player sprinting wakes the Guest: force DORMANT -> PATROL and bump
## aggression (this is what makes the Guest "angry" later in the night).
func register_player_sprint() -> void:
    curiosity = maxf(curiosity, 0.9)
    aggression = clampf(aggression + 0.2, 0.0, 1.0)
    _noise_bump_timer = 0.4

## Guest just caught the player. Aggression goes up (he's getting better),
## patience goes down (he's less willing to camp outside closets).
func register_catch() -> void:
    aggression = clampf(aggression + 0.15, 0.0, 1.0)
    patience = clampf(patience - 0.1, 0.0, 1.0)

## Player has been still / hidden for a long time. Gentle weeping reaction.
func register_player_still(delta: float) -> void:
    _player_still_timer += delta

## Player has been moving. Refills patience; nudges curiosity down slightly
## (he knows the player is around but hasn't localized).
func register_player_moving() -> void:
    _player_still_timer = 0.0
    patience = clampf(patience + 0.06, 0.0, 1.0)
    curiosity = clampf(curiosity - 0.02, 0.0, 1.0)

## True once the Guest has been still-aware of the player for 60s+ — used to
## slow the Guest and trigger weeping (see guest_ai).
func player_still_seconds() -> float:
    return _player_still_timer

## Player is hiding successfully (in a hide spot). Patience drains over time.
func register_player_hiding(delta: float) -> void:
    patience = clampf(patience - 0.05 * (delta / 10.0), 0.0, 1.0)

## Player just exited a hide spot: curiosity spike, "the hunt is back on".
func register_player_exited_hide() -> void:
    curiosity = clampf(curiosity + 0.4, 0.0, 1.0)
    aggression = clampf(aggression + 0.05, 0.0, 1.0)
    _noise_bump_timer = 0.4

## Player was *just* seen (visible in cone + LOS clear). Bumps aggression in
## later acts, resets "seen gap" timer, and triggers recognition logic in
## the vocalizer when more than 30s have passed since last sight.
func register_player_seen(act3_or_later: bool) -> void:
    if act3_or_later:
        aggression = clampf(aggression + 0.02, 0.0, 1.0)
    last_player_seen_time = float(Time.get_ticks_msec()) / 1000.0
    # FORGETTER: seeing the player resets the "lost LOS" clock.
    if archetype == Archetype.FORGETTER:
        _seconds_since_lost_los = 0.0

# --- Behavior queries ----------------------------------------------------------

## Should the Guest spawn extra decoys / check more rooms?
## (Mirrors the spec: high curiosity -> more mimic decoys, checks more rooms.)
func wants_more_checks() -> bool:
    return curiosity >= 0.55

## Should the Guest break the "wait outside the closet" rule and force entry?
## High aggression = he doesn't care about the rules.
func breaks_hiding_rules() -> bool:
    return aggression >= 0.6

## Should the Guest give up the chase quickly?
## Low patience = "I checked once, nobody's home, move on."
func wants_to_give_up() -> bool:
    return patience <= 0.25

## Head-turn amplitude for the "hunting" visual reaction.
func head_turn_amplitude_rad() -> float:
    # 0..0.5 rad depending on curiosity
    return clampf(curiosity * 0.5, 0.0, 0.5)

## Body lean (forward) for the "chasing" visual reaction.
func chase_lean_x() -> float:
    # Default 0.08; high aggression pushes to 0.12
    return 0.08 + clampf(aggression * 0.04, 0.0, 0.04)

## Speed multiplier contribution from aggression.
## 1.0 at neutral, up to ~1.18 at max aggression.
func aggression_speed_bonus() -> float:
    return 1.0 + clampf(aggression * 0.18, 0.0, 0.18)

# --- Archetype query API (consumed by guest_ai.gd) -----------------------------

## Chase speed multiplier contributed by the active archetype (1.0 if
## NEUTRAL). Multiply this on top of aggression_speed_bonus() / variant
## chase mult when computing effective chase speed.
func archetype_chase_speed_mult() -> float:
    return float(ARCHETYPE_CHASE_SPEED_MULT.get(archetype, 1.0))

## Patrol speed multiplier contributed by the active archetype (1.0 if
## NEUTRAL). Stacks on top of variant patrol mult.
func archetype_patrol_speed_mult() -> float:
    return float(ARCHETYPE_PATROL_SPEED_MULT.get(archetype, 1.0))

## Should the Guest *hold position* this frame (WATCHER behavior)?
## Returns true if the archetype is WATCHER AND we have line-of-sight
## to the player (the Watcher stands still and stares for hours).
func wants_to_hold_position(can_see_player: bool) -> bool:
    if archetype != Archetype.WATCHER:
        return false
    if not can_see_player:
        return false
    # Watcher always holds when LOS is present — patience is high by design.
    return true

## Should the Guest apply a chase-persistence bias (HUNTER behavior)?
## Returns true while the archetype is HUNTER and we are in CHASE/SEARCH.
func wants_to_persist_chase() -> bool:
    if archetype != Archetype.HUNTER:
        return false
    # Hunter is always persisting — the value is what the agent multiplies
    # into chase_speed / give-up threshold.
    return true

## Has the FORGETTER fully reset its mental state this run? Returns true
## for a single frame after the reset, so callers can clear navigation
## targets etc. (Currently the reset is silent inside _tick_forgetter;
## this hook is left for future expansion.)
func forgetter_just_reset() -> bool:
    return false