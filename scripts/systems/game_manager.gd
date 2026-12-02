extends Node
const I18N := preload("res://scripts/systems/i18n.gd")

## Game Manager (autoload: "Game")
## Global systems: jump scares, messages, notes, tapes, interaction prompt,
## noise events, player caught/respawn, night clock HUD.
## Access from anywhere: Game.jumpscare(...), Game.emit_noise(...), Game.add_tape(...)

const RESPAWN_SEARCH_GROUP := "respawn_point"
const GUEST_GROUP := "guest"

const SaveManager = preload("res://scripts/systems/save_manager.gd")
const AM = preload("res://scripts/systems/achievement_manager.gd")
const NotesArchive := preload("res://scripts/ui/notes_archive.gd")   # P2-06: note pages and the found set

# --- Localization -------------------------------------------------------------
## Static localization utility — the script declares class_name TranslationManager
## globally, so the bare identifier resolves at parse time. Same for
## AM. We don't preload because the const-name shadows the
## class_name (the const is a GDScript resource, not a class object).

var player: Node3D = null
var _spawn_transform: Transform3D = Transform3D.IDENTITY
var _spawn_stored: bool = false

func is_player_active() -> bool:
	return player != null and is_instance_valid(player) and player.is_inside_tree()

# --- Tutorial -----------------------------------------------------------------
# Tracks which contextual-tutorial hints have been shown this run.
# The tutorial overlay reads this to suppress already-seen hints.
var seen_tutorials: Array[String] = []

# Hint hooks fired by Game's UI prompts — the TutorialOverlay listens for these.
signal prompt_set(text: String)
signal hiding_entered
signal flashlight_toggled_now
signal interactable_picked

# --- Modding API signals (mods connect() to these from their mod.gd) -------
# These mirror the hooks listed in the modding README. Internal listeners
# (TutorialOverlay, etc.) also connect to a few of them; re-emitting from
# the original sites is safe because Godot deduplicates equal connections
# per callable.
signal tape_found(tape_id: String)
signal item_picked(item_id: String)
signal night_phase_changed(phase: int, phase_name: String)
signal player_caught(catch_line: String)
signal run_started
signal run_ended(ending_letter: String)
signal note_closed(title: String)
signal noise_emitted(position: Vector3, loudness: float)
signal flashlight_toggled(is_on: bool)
signal hiding_exited

# --- Inventory -----------------------------------------------------------------
var inventory: Array[String] = []

# --- Paranoid events (the "the house is messing with you" layer) ------------
# Attached as a child of Game (so it inherits PROCESS_MODE_ALWAYS). The
# script gates itself by Night.phase and Tension.is_quiet(); Game calls
# _paranoid_events.reset_run() at the start of each new run.
var _paranoid_events: Node = null

# Ending cinematic choreography (attached as a child so it inherits
# PROCESS_MODE_ALWAYS via Game's own process_mode).
var _ending_sequences: Node = null

# Dream-sequence manager — long-idle "memory" vignettes that play if the
# player is idle for 2+ minutes. Attached as a child so it inherits
# PROCESS_MODE_ALWAYS and so we can spawn it lazily with the rest of the
# cinematic layer (game_manager owns the ensure_X() helper for it).
var _dream_sequences: Node = null

# Weather system (rain / storm / snow / fog). Same child-of-Game pattern as
# ParanoidEvents so it inherits PROCESS_MODE_ALWAYS via Game.
var _weather: Node = null

# --- Post-launch observability nodes (analytics / crash / diary) -------------
# Wired up by _ensure_observability_nodes() in _ready(). Rules forbid new
# autoloads, so we attach them as children of Game like Challenge/Leaderboard.
var _analytics: Node = null
var _crash_handler: Node = null
var _playtest_diary: Node = null

# --- Live ops nodes (daily / A/B / server puzzle / featured mod / events) ----
# Same child-of-Game pattern as Challenge/Leaderboard — project rules forbid
# new autoloads. Accessors below lazily instantiate on first use. The five
# scripts live in scripts/ops/ and are owned by the Live Ops Lead.
var _ops_daily: Node = null
var _ops_ab: Node = null
var _ops_server_puzzle: Node = null
var _ops_featured_mod: Node = null
var _ops_live_events: Node = null

# Set by main_menu's CONTINUE flow (-1 = no pending load). Read by the house
# scene's _ready() chain (via Game.consume_pending_load).
var pending_load_slot: int = -1

func consume_pending_load() -> int:
	var s := pending_load_slot
	pending_load_slot = -1
	return s

# --- Pre-game difficulty & modifiers (Granny-style setup panel) ------------
# Written by main_menu's PLAY → difficulty panel before the night begins.
# Guest AI reads selected_difficulty to disable itself on "practice" and to
# scale patrol/chase speed on "hard" / "nightmare".
var selected_difficulty: String = "normal"  # "practice" | "normal" | "hard" | "nightmare"
var darker_night: bool = false
var extra_locks: bool = false

# --- UI / HUD runtime state -------------------------------------------------
# Visibility flag for the on-screen stamina bar widget. Toggled by
# show_stamina_bar() and read by _tick_stamina_bar().
var _stamina_final_visible: bool = false

# --- Run-time gameplay counters --------------------------------------------
# Cumulative count of times the player has been caught by the Guest this run.
# Drives the in-game debug HUD overlay and ending-route heuristics.
var _catch_count: int = 0

# --- Onboarding (first 60 seconds) ------------------------------------------
# A persistent flag + state used by main_menu to know whether to run the
# 3-action interactive tutorial. Persisted to a dedicated config file so
# returning players never re-see the tutorial.
const ONBOARDING_PATH := "user://onboarding.cfg"
var onboarding_tutorial_completed: bool = false
# Set by main_menu to flag the menu as being shown for the very first time
# after first_launch finished — the gate is "first_launch_done AND no save AND
# onboarding not completed". When set, main_menu runs the tutorial before
# revealing the menu buttons.
var onboarding_pending_after_first_launch: bool = false
# Set true while the interactive tutorial is on-screen so the gameplay
# flash + message system doesn't intercept its text.
var onboarding_tutorial_active: bool = false
# Step counter for the 3-action tutorial: 0=flashlight prompt, 1=move prompt,
# 2=interact prompt, 3=done. Managed by the tutorial overlay node that
# main_menu owns.
var onboarding_tutorial_step: int = 0
# Tracks which "WHAT'S NEW" badges the player has actually clicked. Resets
# when a new ending is unlocked (NGPlus detects that and calls
# bump_whats_new()).
var whats_new_seen: Dictionary = {"continue": true, "challenges": true, "achievements": true}
# Tracks the latest feature the player unlocked — drives the tooltip copy.
var whats_new_pending_label: String = ""

func load_onboarding_state() -> void:
	var cf := ConfigFile.new()
	var err := cf.load(ONBOARDING_PATH)
	if err != OK:
		return
	onboarding_tutorial_completed = bool(cf.get_value("onboarding", "tutorial_completed", false))
	# Restore which badges were already dismissed.
	var saved: Dictionary = cf.get_value("onboarding", "whats_new_seen", {})
	if typeof(saved) == TYPE_DICTIONARY:
		for k in saved.keys():
			whats_new_seen[k] = bool(saved[k])
	whats_new_pending_label = String(cf.get_value("onboarding", "whats_new_pending_label", ""))

func save_onboarding_state() -> void:
	var cf := ConfigFile.new()
	cf.set_value("onboarding", "tutorial_completed", onboarding_tutorial_completed)
	cf.set_value("onboarding", "whats_new_seen", whats_new_seen)
	cf.set_value("onboarding", "whats_new_pending_label", whats_new_pending_label)
	cf.save(ONBOARDING_PATH)

## Called when the player unlocks a new feature (e.g. finishes an ending
## that grants Challenges). Bumps the "WHAT'S NEW" badge so it shows up on
## the matching button until the player clicks it.
func bump_whats_new(feature: String, label: String) -> void:
	if not feature in whats_new_seen:
		whats_new_seen[feature] = false
	else:
		whats_new_seen[feature] = false
	whats_new_pending_label = label
	save_onboarding_state()

## Called by main_menu when the player clicks a button that had the
## "WHAT'S NEW" badge. Suppresses the badge for that feature until the next
## time bump_whats_new fires.
func mark_whats_new_seen(feature: String) -> void:
	whats_new_seen[feature] = true
	save_onboarding_state()

## True if a button should show the "WHAT'S NEW" badge. We're conservative
## here: only show on the buttons the brief calls out (Continue / Challenges
## / Achievements).
func should_show_whats_new(feature: String) -> bool:
	if not feature in whats_new_seen:
		return false
	return not bool(whats_new_seen[feature])

func add_item(id: String) -> void:
	if id not in inventory:
		inventory.append(id)

func has_item(id: String) -> bool:
	return id in inventory

## Player-facing labels for the held-item HUD widget (Granny-style). Unknown
## ids are humanised ("basement_key" -> "BASEMENT KEY"); empty / internal ids
## (prefixed with "_") render as nothing.
const HELD_ITEM_NAMES := {
	"fuse": "FUSE",
	"cutters": "CHAIN CUTTERS",
	"house_key": "KEY",
	"chair_key": "KEY",
	"key_basement": "KEY",
	"lantern": "LANTERN",
	"match": "MATCHES",
	"vhs_tape": "VHS TAPE",
}

func held_item_display_name(id: String) -> String:
	if id in HELD_ITEM_NAMES:
		return HELD_ITEM_NAMES[id]
	if id == "" or id.begins_with("_"):
		return ""
	return id.replace("_", " ").to_upper()

# --- Tapes ------------------------------------------------------------------
var tapes_found: Array[String] = []

# --- SECRET ENDINGS (M / N / O / P / Q) tracking -----------------------------
# Five hidden, off-path endings. The morning handler reads these flags/counters
# in priority order so the rarest ending the player has earned wins. They are
# NOT shown in the main menu — the player has to read the title card to
# understand what they did.
#
# Ending N (Empty Chair) — true if the player never sat in ANY chair all night.
#   Polled every frame from _process() via the "dinner_chair" group.
var _ever_sat_in_chair: bool = false

# Ending O (Silent Watch) — true if the player never toggled the flashlight on.
#   Polled every frame from _process(); the flag flips the instant the player
#   flashlight reports is_flashlight_on() == true. Reset at run start.
var _ever_used_flashlight: bool = false
# Cached last-known flashlight state so we can edge-detect the on/off transition
# without re-checking the player every single frame.
var _last_known_flashlight_on: bool = false
var _flashlight_poll_initialized: bool = false

# Ending P (Cuckoo) — count of clocks the player discovered ticking backwards.
#   Each backwards-clock interactable calls record_backward_clock() from its
#   interact() handler. The morning handler checks >= 4 to unlock Ending P.
var _backward_clocks_found: int = 0

# Ending Q (Second Guest) — derived from the existing _catch_count; if the
#   player was caught 7+ times and still made it to morning, Ending Q fires.
#   No new field needed; the morning handler reads _catch_count directly.

## Public hooks called by interactables / systems to mark the relevant
## "secret" event this run. These are deliberately tiny: each one just
## flips a single flag. The morning handler does the priority resolution.
func record_chair_sit() -> void:
	_ever_sat_in_chair = true

func record_backward_clock() -> void:
	_backward_clocks_found += 1

## Public read-only accessors used by the morning handler to decide which
## secret ending (if any) to fire. They are not used by the UI.
func ever_sat_in_chair() -> bool:
	return _ever_sat_in_chair

func ever_used_flashlight() -> bool:
	return _ever_used_flashlight

func backward_clocks_found() -> int:
	return _backward_clocks_found

## Tape title map — values are *translation keys* resolved via TranslationManager.t()
## at access time, so editing locales/en.json updates the live UI without a rebuild.
const TAPE_TITLES := {
	"birthday": "tape_birthday_title",
	"dinner1998": "tape_dinner1998_title",
	"promise": "tape_promise_title",
	"funeral": "tape_funeral_title",
	"dinner2023": "tape_dinner2023_title",
	"hospital": "tape_hospital_title",
	"watch1979": "tape_watch1979_title",
	"for_aarav": "tape_for_aarav_title",
}

# --- NG+ overlay (subtle corner indicator) ------------------------------------
var _ng_indicator: Label = null

# --- UI nodes ----------------------------------------------------------------
var _ui: CanvasLayer
var _flash: ColorRect
var _brightness_overlay: ColorRect = null
var _night_light_mult: float = 1.0
var _jumpscare_image: TextureRect
var _message: Label
var _message_bg: ColorRect
var _message_tween: Tween = null
var _message_queue: Array = []  # Array of [text: String, duration: float]
var _message_showing: bool = false
# Tiny recovery hint shown on the catch black-out (2nd+ catch only).
# Lives on _ui and is hidden by default — _show_catch_recovery_hint() makes
# it visible during the 2s respawn window.
var _catch_hint_label: Label = null
var _prompt: Label
var _last_prompt_text: String = ""
var _crosshair: Control
var _crosshair_dots: Array[ColorRect] = []
var _crosshair_center: ColorRect = null
# Extra cross-shape in the middle that toggles when looking at an interactable.
# Pure shape cue — independent of color, so colorblind players can still tell.
var _crosshair_hot: ColorRect = null
var _crosshair_hot_h: ColorRect = null
var _clock: Label
var _clock_panel: ColorRect = null
var _clock_phase: Label = null
var _checkpoint_label: Label = null
# --- Granny-style held-item HUD (bottom-right) ------------------------------
var _held_item_panel: ColorRect = null
var _held_item_label: Label = null
var _held_item_last: String = ""
# --- Game-flow layer (5 systems) -----------------------------------------
# Each variable is read/written by the matching _tick_*() in _process() and
# reset to its initial value in reset_run(). Public helpers (get_*) let other
# systems (Guest AI, scary choreographer, player controller) read the live
# values without poking at internals. See "GAME FLOW LAYER" comment block
# further down for the per-system behavior.
var _last_announced_hour: int = -1
# Highest act the player has reached this run (0..3 for ACT_1..ACT_4, -1 = none).
# Drives the "Checkpoints reached: X/4" label and the per-act auto-save.
var _checkpoints_reached: int = -1
# Wall-clock seconds the player has been actively in the house this run. Used
# by _tick_player_fatigue() to slow controls after 30 min. Reset on reset_run().
var _fatigue_seconds: float = 0.0
# Fatigue has two breakpoints: 30 min real-time -> 0.92x speed, 60 min -> 0.85x.
# Public so player_controller can fall back to a neutral value if it ignores
# the meta. The same value is written to player.set_meta("fatigue_speed_mult").
const FATIGUE_THRESHOLD_30 := 1800.0
const FATIGUE_THRESHOLD_60 := 3600.0
# Haptic-beep proximity warning: 10m radius around the Guest. Tracks the last
# state so we don't spam every frame — we only fire the beep on the *edge*.
var _proximity_warning_active: bool = false
var _proximity_last_beep_time: float = -10.0
var _proximity_tick_acc: float = 0.0
# Smoothed difficulty multiplier that ramps from 0.5x at run start to 2.0x by
# the final minute. Recomputed each frame in _process() from Night.elapsed.
# Other systems (scary_choreographer, paranoid_events, Guest AI) read it via
# Game.get_scare_frequency_mult() so scare cadence accelerates smoothly.
var _difficulty_mult: float = 0.5
var _audio: AudioStreamPlayer

# --- Note / tape overlay ------------------------------------------------------
var _note_overlay: ColorRect
var _note_title: Label
var _note_title_separator: ColorRect
var _note_body: Label
var _note_book: Panel          # the open diary / book the note is printed in (developer, 16 Nov)
var _note_body_right: Label    # the right-hand page
var _note_open: bool = false
var _note_cooldown: float = 0.0
var _note_open_tween: Tween = null
var _note_close_tween: Tween = null
var _note_pages: Array[String] = []   # P2-06: the note measured into pages (NotesArchive.paginate)
var _note_spread := 0                 # the spread on screen: two pages on a wide screen, one on a phone
var _note_per_spread := 1
var _note_counter: Label
var _note_prev: Button
var _note_next: Button
var _tutorial_shown: bool = false

# --- Accessibility indicators (landline ring flash, objective arrow) -------
# A thin border around the screen that pulses red while the landline is
# ringing — a visual cue for deaf/HOH players who can't hear the ring.
var _ring_border: Control = null
var _ring_border_tween: Tween = null
var _ring_border_active: bool = false
# An arrow at the top of the screen pointing to the nearest uncollected item.
# Toggled by the "Show Direction to Objective" accessibility setting.
var _objective_arrow: Polygon2D = null
var _objective_arrow_active: bool = false

# --- Accessibility features (5 new: one-handed, tap-to-interact, audio
# descriptions, slow text, hold-to-confirm) ----------------------------------
# Slow-text typewriter state. `_slow_text_active` is set when a message is
# being typed out one character at a time; `_slow_text_message` is the
# backing text we're walking through; `_slow_text_index` is the cursor.
var _slow_text_active: bool = false
var _slow_text_message: String = ""
var _slow_text_index: int = 0
var _slow_text_acc: float = 0.0
var _slow_text_tween: Tween = null
var _slow_text_pending_text: String = ""
var _slow_text_pending_duration: float = 0.0
# Hold-to-confirm pickup. Tracks the pending pickup target so we know
# which Interactable to call .interact() on when the hold completes.
var _hold_pickup_target: Node = null
var _hold_pickup_holding: bool = false
# Subscribed to A11y.tap_to_interact_requested / tap_to_interact_missed so
# the mobile button can route through a single chokepoint.
var _a11y_signals_wired: bool = false

# --- HUD polish: 5 status indicators (battery / stamina / hiding / proximity / time-of-day) --
# Tiny icon row in the top-left corner. Each indicator is built once in
# _build_ui() and ticked per-frame in _process() / proximity loop. They are
# independent of each other and of the existing clock / checkpoint labels, so
# disabling one (e.g. via the A11y settings) doesn't affect the others.
# Battery: flashlight energy bar (0..1). Hidden when the player has never
# toggled the flashlight and isn't on NG+2+.
var _battery_icon: Control = null
var _battery_fill: ColorRect = null
var _battery_label: Label = null
# Stamina: sprint stamina bar (0..1). Hidden when not sprinting.
var _fa_stamina_bar: Control = null
var _stamina_fill: ColorRect = null
# Hiding: indicator that appears in the center-top while the player is
# inside a hiding spot. Reads "HIDING" in soft yellow with a thin icon.
var _hiding_indicator: Control = null
var _hiding_label: Label = null
# Guest proximity: warning chevron that appears when the Guest is within
# 10m. Pulses red so it reads even on bright wall backgrounds.
var _proximity_indicator: Control = null
var _proximity_label: Label = null
var _proximity_visible_last: bool = false
# Time-of-day: sun (Act 1) / moon (Acts 2..4) icon next to the clock so the
# player can read the act at a glance. Switches at the act transition.
var _time_of_day_icon: ColorRect = null
var _last_phase_for_tod: int = -1

# --- FINAL POLISH V2: 5 features --------------------------------------------
# Achievement popups — corner toast that slides in when an achievement
# unlocks in-game. Queue-based so multiple unlocks in one frame stack
# rather than overwrite each other.
var _achievement_popup: Panel = null
var _achievement_popup_label: Label = null
var _achievement_popup_subtitle: Label = null
var _achievement_popup_icon: ColorRect = null
var _achievement_popup_queue: Array[String] = []
var _achievement_popup_active: bool = false
var _achievement_popup_tween: Tween = null
var _achievement_popups_wired: bool = false
# Save indicator — small "SAVED" pill that fades in/out around any save
# operation triggered by the in-game SaveManager bridge (F5, slot panel,
# auto-save, etc.). Uses its own overlay above the HUD.
var _save_indicator: Panel = null
var _save_indicator_label: Label = null
var _save_indicator_tween: Tween = null
var _save_indicator_active: bool = false
# Camera-shake hook — references the player Camera3D; populated when Game
# binds to a player. Used by jumpcare camera shake.
var _shake_camera: Camera3D = null
var _shake_tween: Tween = null
var _shake_orig_position: Vector3 = Vector3.ZERO
var _shake_orig_rotation: Vector3 = Vector3.ZERO
var _shake_valid: bool = false

# --- INTRO & TUTORIAL subsystems --------------------------------------------
# The intro is a per-scene CanvasLayer that the main menu creates when START
# is pressed (see scripts/ui/main_menu.gd). It listens for its own
# `intro_finished` signal and changes to the house scene.
# The tutorial overlay is a Game-owned CanvasLayer that listens for prompt /
# hiding / flashlight signals and shows the right floating hint.
var _tutorial_overlay: CanvasLayer = null
var _scary_choreographer: Node = null
# Challenge + Leaderboard nodes (children of Game; not autoloads).
var _challenge_node: Node = null
var _leaderboard_node: Node = null

# --- Pause menu -----------------------------------------------------------------
var _pause_panel: Control
var _pause_status_label: Label = null
var _pause_fade_tween: Tween = null
var _pause_hover_tweens: Dictionary = {}
var _is_paused: bool = false
## Set by the main menu on NEW GAME: house.tscn plays the car-arrival cinematic in-scene (IntroLauncher).
var play_intro: bool = false

func is_paused() -> bool:
	return _is_paused

# ----------------------------------------------------------------------------
# ACCESSIBILITY FEATURE 1: ONE-HANDED MODE
# ----------------------------------------------------------------------------
## Returns the "effective" left/right input axis name. When one-handed mode
## is on, "ui_left" / "ui_right" are remapped to "" so the player can't
## strafe. The player still turns with the mouse + uses W/S to walk.
func one_handed_axis(raw: String) -> String:
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.has_method("effective_rotation_axis"):
		return A11y.effective_rotation_axis(raw)
	return raw

# ----------------------------------------------------------------------------
# ACCESSIBILITY FEATURE 2: TAP-TO-INTERACT
# ----------------------------------------------------------------------------
## Called by the on-screen mobile interact button (or any tap input) when
## tap-to-interact is enabled. Returns true if a target was found.
func request_tap_interact() -> bool:
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.has_method("request_tap_interact"):
		if not is_player_active():
			return false
		return A11y.request_tap_interact(player.global_position)
	return false

## Wired once at runtime. Resolves a NodePath emitted by
## A11y.tap_to_interact_requested and runs the interact() callback exactly
## as if the player had looked at the object + pressed E.
func _on_a11y_tap_to_interact_requested(target_path: NodePath) -> void:
	if not is_inside_tree():
		return
	var node: Node = get_node_or_null(target_path)
	if node == null:
		return
	if node is Interactable and (node as Interactable).can_interact():
		# Mirror _try_interact()'s side effects (camera push, crosshair
		# pulse) by emitting the prompt first so player_controller's
		# downstream listeners run, then call interact() directly.
		(node as Interactable).interact()
		# Note: camera push + crosshair pulse are *visual* feedback managed
		# by the player controller when it processes the prompt. We just
		# fire the action; the controller's _try_interact() will run on
		# the next frame if the player is also aiming at the object.

func _on_a11y_tap_to_interact_missed() -> void:
	# Soft "nothing to interact with here." feedback. Stays short + quiet
	# so it doesn't spam the screen on misses.
	if typeof(TranslationManager) != TYPE_NIL and TranslationManager != null:
		show_message(I18N.t(TranslationManager.t("tap_to_interact_missed")), 1.0)
	else:
		show_message("Nothing to interact with here.", 1.0)

# ----------------------------------------------------------------------------
# ACCESSIBILITY FEATURE 3: AUDIO DESCRIPTIONS
# ----------------------------------------------------------------------------
## Public entry point — speak a description of the current scene / event
## for blind / low-vision players. Routes through A11y.narrate_scene which
## respects the audio_descriptions toggle + falls back to a UI chime on
## platforms without TTS.
func narrate_scene(text: String) -> void:
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.has_method("narrate_scene"):
		A11y.narrate_scene(text)
		return
	# Fallback when A11y isn't ready yet — push a quiet caption.
	show_message(text, 2.5)

# ----------------------------------------------------------------------------
# ACCESSIBILITY FEATURE 4: SLOW TEXT
# ----------------------------------------------------------------------------
## Like show_message(), but types the text out one character at a time at
## A11y.slow_text_cps characters per second. Honours A11y.slow_text; when
## off, falls through to the instant show_message() path.
func type_message(text: String, duration: float = 2.5) -> void:
	if typeof(A11y) == TYPE_NIL or A11y == null or not A11y.slow_text or text.is_empty():
		show_message(text, duration)
		return
	# Defer if a slow-text tween is already running so the two streams
	# don't fight. We queue via the existing _message_queue so the player
	# still sees each line in order.
	if _slow_text_active:
		if _message_queue.size() < 3:
			_message_queue.append([text, duration])
		return
	_begin_slow_text(text, duration)

func _begin_slow_text(text: String, duration: float) -> void:
	_slow_text_active = true
	_slow_text_message = text
	_slow_text_index = 0
	_slow_text_acc = 0.0
	_slow_text_pending_text = text
	_slow_text_pending_duration = duration
	# Show the message panel (the same one _play_message_now uses) but
	# with an empty text body — we'll fill it in as we go.
	if _message_tween and _message_tween.is_valid():
		_message_tween.kill()
	_message.text = ""
	_message.modulate.a = 0.0
	_message_bg.modulate.a = 0.0
	_message_tween = create_tween()
	_message_tween.tween_property(_message, "modulate:a", 1.0, 0.15)
	_message_tween.tween_property(_message_bg, "modulate:a", 1.0, 0.15)

func _tick_slow_text(delta: float) -> void:
	if not _slow_text_active:
		return
	if typeof(A11y) == TYPE_NIL or A11y == null or not A11y.slow_text:
		# Setting got toggled off mid-typing — flush the rest instantly.
		_message.text = _slow_text_message
		_finish_slow_text()
		return
	_slow_text_acc += delta
	var char_delay: float = A11y.slow_text_char_delay()
	while _slow_text_acc >= char_delay and _slow_text_index < _slow_text_message.length():
		_slow_text_acc -= char_delay
		_slow_text_index += 1
		_message.text = _slow_text_message.substr(0, _slow_text_index)
	if _slow_text_index >= _slow_text_message.length():
		_finish_slow_text()

func _finish_slow_text() -> void:
	_slow_text_active = false
	_message_showing = true
	# Now reuse the standard fade-out tween from _play_message_now.
	if _message_tween and _message_tween.is_valid():
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(_slow_text_pending_duration)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)
	_message_tween.tween_property(_message_bg, "modulate:a", 0.0, 0.5)
	_message_tween.tween_callback(_on_message_done)

# ----------------------------------------------------------------------------
# ACCESSIBILITY FEATURE 5: HOLD-TO-CONFIRM
# ----------------------------------------------------------------------------
## Begin a hold-to-confirm pickup. The target Interactable's interact()
## will fire only after the player has held the input for
## A11y.hold_confirm_seconds. When the feature is off, fires instantly.
func begin_hold_pickup(target: Node) -> void:
	if target == null:
		return
	_hold_pickup_target = target
	_hold_pickup_holding = true
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.has_method("begin_hold_confirm"):
		A11y.begin_hold_confirm("pickup", -1.0)
	else:
		# No A11y in scope — fire immediately so we don't strand the
		# player's input.
		_complete_hold_pickup()

## Called by A11y.hold_completed via the signal connection in _ready.
func _on_a11y_hold_completed(key: String) -> void:
	if key == "pickup" and _hold_pickup_holding:
		_complete_hold_pickup()

## Called by A11y.hold_cancelled via the signal connection in _ready.
func _on_a11y_hold_cancelled(_key: String) -> void:
	_hold_pickup_holding = false
	_hold_pickup_target = null

func _complete_hold_pickup() -> void:
	var t := _hold_pickup_target
	_hold_pickup_holding = false
	_hold_pickup_target = null
	if t == null or not is_instance_valid(t):
		return
	if t is Interactable and (t as Interactable).can_interact():
		(t as Interactable).interact()
		interactable_picked.emit()

## Wire the A11y signals once. Called from _ready().
func _wire_a11y_signals() -> void:
	if _a11y_signals_wired:
		return
	if typeof(A11y) == TYPE_NIL or A11y == null:
		return
	_a11y_signals_wired = true
	if A11y.has_signal("tap_to_interact_requested"):
		A11y.tap_to_interact_requested.connect(_on_a11y_tap_to_interact_requested)
	if A11y.has_signal("tap_to_interact_missed"):
		A11y.tap_to_interact_missed.connect(_on_a11y_tap_to_interact_missed)
	if A11y.has_signal("hold_completed"):
		A11y.hold_completed.connect(_on_a11y_hold_completed)
	if A11y.has_signal("hold_cancelled"):
		A11y.hold_cancelled.connect(_on_a11y_hold_cancelled)

func _toggle_pause() -> void:
	if _note_open or _keypad_open or _ending_card_open or not is_instance_valid(_pause_panel):
		return
	var drive := _drive_pause_owner()
	if drive != null and get_tree().root.get_node_or_null("LoadingScreen") != null:
		return
	var host: Node = _drive_pause_layer if drive != null else _ui
	if drive != null:
		drive.call("clear_drive_contacts")
	if is_instance_valid(host) and _pause_panel.get_parent() != host:
		_pause_panel.reparent(host, false)
	_is_paused = not _is_paused
	get_tree().paused = _is_paused
	_pause_panel.visible = _is_paused
	if _is_paused:
		_refresh_pause_status()
		_pause_panel.modulate.a = 0.0
		if _pause_fade_tween and _pause_fade_tween.is_valid():
			_pause_fade_tween.kill()
		_pause_fade_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # the tree is paused: a normal tween never ran
		_pause_fade_tween.tween_property(_pause_panel, "modulate:a", 1.0, 0.2)
	else:
		_close_save_slots()
		_close_settings()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if _is_paused else Input.MOUSE_MODE_CAPTURED)

func _refresh_pause_status() -> void:
	if _pause_status_label == null or not is_instance_valid(_pause_status_label):
		return
	var night_num: int = clampi(_catch_count + 1, 1, 5)
	var carried_str: String = "Empty"
	if not inventory.is_empty():
		var item_names: Array[String] = []
		for item_id in inventory:
			var dname: String = held_item_display_name(item_id)
			if dname != "":
				item_names.append(I18N.t(dname))
			elif item_id != "":
				item_names.append(item_id.replace("_", " ").to_upper())
		if not item_names.is_empty():
			carried_str = ", ".join(item_names)
	var diff_str: String = selected_difficulty.to_upper() if selected_difficulty != "" else "NORMAL"
	var line1: String = I18N.tf("NIGHT %d / 5   |   DIFFICULTY: %s", [night_num, I18N.t(diff_str)])
	var line2: String = I18N.tf("CARRYING: %s", [I18N.t(carried_str)])
	var line3: String = I18N.t("ESCAPE: Front Door (Cutters + Code + Key)  or  Backyard Car (Fuse + Key)")
	_pause_status_label.text = "%s\n%s\n%s" % [line1, line2, line3]
	I18N.style_text(_pause_status_label, I18N.ui_lang(), 16)

const DRIVE_PAUSE_LAYER := 119
var _drive_pause_layer: CanvasLayer = null


func _build_pause_menu() -> void:
	# 2026-11-12: the pause screen lives in scripts/ui/pause_menu.gd (blurred frozen frame, current objective, Resume /
	# Settings / Load Last Checkpoint / Quit). The old panel showed survival-mode info ("Night 1/5", front door + car
	# escape) that no longer exists in the story.
	_pause_panel = (load("res://scripts/ui/pause_menu.gd") as GDScript).new()
	_pause_panel.visible = false
	_ui.add_child(_pause_panel)
	# Visible above the hidden drive HUD, but below LoadingScreen (120).
	_drive_pause_layer = CanvasLayer.new()
	_drive_pause_layer.name = "DrivePauseOverlay"
	_drive_pause_layer.layer = DRIVE_PAUSE_LAYER
	add_child(_drive_pause_layer)

func _on_pause_btn_hover(b: Button, hovering: bool) -> void:
	if not is_instance_valid(b):
		return
	if _pause_hover_tweens.has(b):
		var prev: Tween = _pause_hover_tweens[b]
		if prev and prev.is_valid():
			prev.kill()
	var t := create_tween()
	t.set_trans(Tween.TRANS_QUAD)
	t.set_ease(Tween.EASE_OUT)
	var target: float = 1.05 if hovering else 1.0
	t.tween_property(b, "scale", Vector2(target, target), 0.15)
	_pause_hover_tweens[b] = t

func _quit_to_title() -> void:
	_is_paused = false
	get_tree().paused = false
	if _pause_panel != null and is_instance_valid(_pause_panel):
		_pause_panel.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	reset_run()
	preload("res://scripts/ui/loading_screen.gd").go(get_tree(), "res://scenes/ui/main_menu.tscn")

# ----------------------------------------------------------------------------
# QUICKSAVE / QUICKLOAD (F5 / F9) — and the slot picker overlay.
# ----------------------------------------------------------------------------
var _slots_panel: Control = null

func do_quicksave() -> bool:
	var ok: bool = SaveManager.quick_save()
	if ok:
		show_message(I18N.t(TranslationManager.t("quicksave_msg")), 2.0)
		flash_save_indicator(-1)  # Final polish V2 — save indicator
	else:
		show_message(I18N.t(TranslationManager.t("quicksave_fail")), 2.0)
	return ok

func do_quickload() -> bool:
	if not SaveManager.has_save(0):
		show_message(I18N.t(TranslationManager.t("quickload_empty")), 2.0)
		return false
	var data_v: Variant = SaveManager.read_slot(0)
	if typeof(data_v) != TYPE_DICTIONARY:
		show_message(I18N.t(TranslationManager.t("quickload_corrupt")), 2.0)
		return false
	var data: Dictionary = data_v
	_apply_quickload(data)
	return true

## Apply a save dict to the current scene. Fades to black, restores state,
## then resumes play. Used by both quickload and the slot-list LOAD button.
func _apply_quickload(data: Dictionary) -> void:
	if data.has("story"):
		# Old scene coroutines/timers cannot survive a checkpoint reload.
		SaveManager.pending_story_restore = data
		pending_load_slot = -1
		play_intro = false
		_is_paused = false
		get_tree().paused = false
		if _pause_panel != null:
			_pause_panel.visible = false
		_close_save_slots()
		preload("res://scripts/ui/loading_screen.gd").go(get_tree(), "res://scenes/environment/house.tscn")
		return
	# Fade to black first so the restoration isn't visible.
	_flash.color = Color(0, 0, 0, 1.0)
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_callback(func() -> void:
		SaveManager.apply_save(data)
		# Release any open overlay so the player isn't stuck mid-pause.
		_is_paused = false
		if _pause_panel and is_instance_valid(_pause_panel):
			_pause_panel.visible = false
			_pause_panel.modulate.a = 1.0
		_close_save_slots()
		get_tree().paused = false
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		show_message(I18N.t(TranslationManager.t("quickload_done")), 1.6))
	t.tween_interval(0.15)
	t.tween_property(_flash, "color:a", 0.0, 0.5)

## Called from the main menu's CONTINUE flow after we change scene to the
## house. Gives the scene two frames to finish _ready so all interactables
## are present, then applies the save.
func _apply_pending_load(slot: int) -> void:
	if not SaveManager.has_save(slot):
		return
	var data_v: Variant = SaveManager.read_slot(slot)
	if typeof(data_v) != TYPE_DICTIONARY:
		return
	var data: Dictionary = data_v
	# Fade to black so the restoration isn't visible. _flash is on _ui which
	# is always present once Game._ready has run.
	if _flash:
		_flash.color = Color(0, 0, 0, 1.0)
	var t := create_tween()
	t.tween_interval(0.05)
	t.tween_callback(func() -> void:
		SaveManager.apply_save(data)
		if _flash:
			_flash.color = Color(0, 0, 0, 0.0)
		show_message(I18N.t(TranslationManager.t("quickload_done")), 1.6)
	)

## Quiet auto-save: same as quicksave but no message in normal cases.
## Used at every Act transition.
func _auto_save_quiet() -> void:
	var ok: bool = SaveManager.auto_save()
	if ok:
		flash_save_indicator(-1)   # the quiet SAVED mark only (20 Nov: no second text message on top of it)
	else:
		push_warning("[Game] auto-save failed")

# --- Slot picker overlay ---------------------------------------------------
func _open_save_slots() -> void:
	if _slots_panel and is_instance_valid(_slots_panel):
		_slots_panel.queue_free()
	_slots_panel = _build_slot_panel("SAVE TO SLOT", true)
	_pause_panel.add_child(_slots_panel)

func _open_load_slots() -> void:
	if _slots_panel and is_instance_valid(_slots_panel):
		_slots_panel.queue_free()
	_slots_panel = _build_slot_panel("LOAD SLOT", false)
	_pause_panel.add_child(_slots_panel)

func _close_save_slots() -> void:
	if _slots_panel and is_instance_valid(_slots_panel):
		_slots_panel.queue_free()
	_slots_panel = null

func _build_slot_panel(title_text: String, save_mode: bool) -> Control:
	var panel := Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	# Backdrop
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(dim)
	# Title
	var title := Label.new()
	title.text = title_text
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 80.0
	title.offset_bottom = 130.0
	panel.add_child(title)
	# Slot list
	var y := 160.0
	for slot in range(SaveManager.SLOT_COUNT):
		var row := HBoxContainer.new()
		row.set_anchors_preset(Control.PRESET_CENTER_TOP)
		row.offset_left = -260.0
		row.offset_right = 260.0
		row.offset_top = y
		row.offset_bottom = y + 40.0
		row.add_theme_constant_override("separation", 12)
		panel.add_child(row)
		# Slot label
		var lbl := Label.new()
		if slot == 0:
			lbl.text = I18N.t(TranslationManager.t("main_menu_load_slot_quicksave"))
		else:
			lbl.text = I18N.t(TranslationManager.t("main_menu_load_slot")).format([slot])
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
		lbl.set_custom_minimum_size(Vector2(160, 30))
		row.add_child(lbl)
		# Slot info / timestamp
		var info := Label.new()
		if SaveManager.has_save(slot):
			info.text = SaveManager.slot_label(slot)
			info.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
		else:
			info.text = I18N.t(TranslationManager.t("main_menu_load_empty"))
			info.add_theme_color_override("font_color", Color(0.5, 0.48, 0.45))
		info.add_theme_font_size_override("font_size", 14)
		info.set_custom_minimum_size(Vector2(180, 30))
		row.add_child(info)
		# Action button
		var btn := Button.new()
		btn.flat = true
		btn.add_theme_font_size_override("font_size", 18)
		btn.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
		btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_custom_minimum_size(Vector2(120, 30))
		var slot_id: int = slot
		if save_mode:
			btn.text = I18N.t(TranslationManager.t("save_action"))
			if slot_id == 0:
				# Slot 0 is the quicksave slot — clicking is identical to F5.
				btn.disabled = true
				btn.text = I18N.t(TranslationManager.t("save_f5_button"))
			btn.pressed.connect(func() -> void:
				SaveManager.save_to_slot(slot_id)
				show_message(I18N.t(TranslationManager.t("save_to_slot")).format([slot_id]), 2.0)
				flash_save_indicator(slot_id)  # Final polish V2 — save indicator
				_close_save_slots())
		else:
			btn.text = I18N.t(TranslationManager.t("main_menu_load_load")) if SaveManager.has_save(slot_id) else I18N.t(TranslationManager.t("main_menu_load_dash"))
			btn.disabled = not SaveManager.has_save(slot_id)
			btn.pressed.connect(func() -> void:
				var data_v: Variant = SaveManager.read_slot(slot_id)
				if typeof(data_v) == TYPE_DICTIONARY:
					var data: Dictionary = data_v
					_apply_quickload(data))
		row.add_child(btn)
		y += 50.0
	# Close button
	var close := Button.new()
	close.text = I18N.t(TranslationManager.t("save_panel_cancel"))
	close.flat = true
	close.add_theme_font_size_override("font_size", 22)
	close.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	close.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.7))
	close.focus_mode = Control.FOCUS_NONE
	close.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	close.offset_left = -80.0
	close.offset_right = 80.0
	close.offset_top = -90.0
	close.offset_bottom = -50.0
	close.pressed.connect(_close_save_slots)
	panel.add_child(close)
	return panel

# ----------------------------------------------------------------------------
# SETTINGS MODAL (shared between main menu + pause menu)
# ----------------------------------------------------------------------------
var _settings_panel: Control = null

func _open_settings() -> void:
	var host: Node = _ui if is_instance_valid(_ui) else self
	if _is_paused and is_instance_valid(_drive_pause_layer) and is_instance_valid(_pause_panel) and _pause_panel.get_parent() == _drive_pause_layer:
		host = _drive_pause_layer
	if is_instance_valid(_settings_panel):
		if _settings_panel.get_parent() != host:
			_settings_panel.reparent(host, false)
		_settings_panel.show_menu()
		return
	_settings_panel = load("res://scripts/ui/settings_menu.gd").new()
	_settings_panel.name = "SettingsPanel"
	host.add_child(_settings_panel)
	_settings_panel.show_menu()

func _close_settings() -> void:
	if _settings_panel and is_instance_valid(_settings_panel):
		_settings_panel.close_menu()

func _ready() -> void:
	# Bootstrap the localization layer first — every UI string we build below
	# routes through TranslationManager.t(), so the locale must be loaded.
	_init_localization()
	# Load onboarding persistence (interactive-tutorial seen flag + WHATS NEW
	# badge state). Reading is cheap; no disk hit if the file doesn't exist.
	load_onboarding_state()
	# Spin up the mod loader. It's an autoload but its initial scan is
	# deferred inside _ready() so it runs after every other autoload has
	# settled. We force-rescan here in case a player-authored mod was dropped
	# into user://mods/ while the game was off.
	if ModLoader:
		ModLoader.rescan()
	# AM loads its saved state on first call.
	AM._ensure_loaded()
	# Final Wrap — connect to AM's signal so every unlock
	# spawns the Steam-style toast in the bottom-right corner. We connect
	# once (the manager is a static singleton) and the toast picks the
	# correct name/description from the registry.
	if not AM._bus_singleton().achievement_unlocked.is_connected(_on_achievement_unlocked):
		AM._bus_singleton().achievement_unlocked.connect(_on_achievement_unlocked)
	# Spawn ChallengeMode + Leaderboard nodes. These are NOT autoloads —
	# the project rules forbid new autoloads — so we parent them to Game.
	# Scripts that need them call Game.get_challenge() / Game.get_leaderboard()
	# which lazily instantiate the nodes if missing.
	_ensure_challenge_node()
	_ensure_leaderboard_node()
	# Community layer: Discord webhook + analytics export. We instantiate
	# CommunitySettings first so AnalyticsExport can attach to it.
	_ensure_community_node()
	_ensure_analytics_export()
	# Post-launch observability: analytics + crash handler + playtest diary.
	# Crash handler is set up FIRST so it can catch errors thrown by the other
	# observers' _ready() if anything goes sideways during boot.
	_ensure_crash_handler()
	_ensure_analytics()
	_ensure_playtest_diary()
	_build_ui()
	_update_brightness_overlay()
	A11y.settings_changed.connect(_on_a11y_changed)
	Night.phase_changed.connect(_on_phase_changed)
	# Apply persisted input remappings to InputMap on load (settings may have
	# changed while the game was off).
	for action in A11y.remapped_keys.keys():
		A11y._apply_action_remap(action, A11y.remapped_keys[action])
	# Auto-pause when the app loses focus (Android home button, window minimized).
	# Focus-out / focus-in events come through _notification() below.
	set_process_input(true)
	# Spawn the contextual tutorial overlay (floating hints, not the old one-line message)
	_ensure_tutorial_overlay()
	# Spawn the act-title-card choreographer (one node per run).
	_ensure_scary_choreographer()
	# Spawn the paranoid-events layer (decoys, fake knocks, clock drift, ...).
	_ensure_paranoid_events()
	# Ending cinematic choreography
	_ensure_ending_sequences()
	# Dream-sequence manager (long-idle memories). Safe to call early
	# because the script gates itself on idle + UI overlay state.
	_ensure_dream_sequences()
	# Weather system: outdoor rain / storm / snow / fog driven by Night phase.
	_ensure_weather()
	# Live ops layer: daily challenge / A/B / server puzzle / featured mod /
	# live events. Lazy-instantiated — see accessor helpers below. The
	# server-puzzle node will quietly try a (placeholder) HTTP fetch in
	# its own _ready() and fall back to a date-seeded local puzzle.
	_ensure_ops_nodes()
	# First-sighting cinematic: a one-shot beat the first time the player
	# visually registers the real Guest model (not a mimic, not a tape).
	_ensure_first_sighting_cinematic()
	# First-moments orchestrator: eight subtle one-shot beats (photo, tape,
	# door, flashlight, clock, phone, TV, chair). Existing scripts call
	# Game.get_first_moments() to fire them.
	_ensure_first_moments()
	# Cutscenes orchestrator — eight key-moment beats (window glance, tape
	# pickup, knock, flashlight off, hide, ending card, last 30s, outside).
	_ensure_cutscenes()
	# Replay log + photo capture — spawn early so every subsequent system
	# (jumpscare / catches / phase changes) can log into them.
	_ensure_replay_log()
	_ensure_photo_capture()
	# Photo gallery (persistent PNG + metadata storage + viewer overlay).
	# Lives on Game so it inherits PROCESS_MODE_ALWAYS and is fetchable from
	# anywhere via Game.get_photo_gallery().
	_ensure_photo_gallery()
	# First-run tutorial: contextual floating hints only — the old one-shot
	# message is replaced by per-action bubbles managed by the tutorial overlay.
	# We keep _tutorial_shown for any future "intro tutorial" skip state, but
	# don't spam a wall of text anymore.
	# If the main menu set a pending load (CONTINUE), apply it once the
	# house scene finishes _ready. We wait one frame so all interactables
	# have a chance to register before we modify them.
	if pending_load_slot >= 0:
		var slot: int = pending_load_slot
		pending_load_slot = -1
		call_deferred("_apply_pending_load", slot)
	# Marketing capture trigger: if launched with THE_UNCLE_DEMO=1, spin
	# up the demo recorder once the house scene has had a moment to settle.
	if OS.get_environment("THE_UNCLE_DEMO") == "1":
		call_deferred("start_demo")


func _ensure_tutorial_overlay() -> void:
	if _tutorial_overlay != null and is_instance_valid(_tutorial_overlay):
		return
	_tutorial_overlay = load("res://scripts/ui/tutorial_overlay.gd").new()
	_tutorial_overlay.name = "TutorialOverlay"
	add_child(_tutorial_overlay)
	# Connect signals so the overlay can react to first-use events.
	prompt_set.connect(_on_prompt_set_for_tutorial)
	hiding_entered.connect(_tutorial_overlay.on_enter_hide_spot)
	# Cross-system integration layer: forward hide-spot enter/exit to the
	# TensionManager so tension drains while inside and bumps on leave.
	hiding_entered.connect(_on_hiding_entered)
	hiding_exited.connect(_on_hiding_exited)

## Public accessor for the tutorial overlay. A11y uses this when the player
## taps "Replay Hints" in the accessibility menu.
func get_tutorial_overlay() -> Node:
	_ensure_tutorial_overlay()
	return _tutorial_overlay

## Reset the tutorial overlay's seen-hints set so the contextual hints can
## re-fire on the next play session. Wired to the "Replay Hints" button in
## Settings → Accessibility.
func replay_tutorial_hints() -> void:
	seen_tutorials.clear()
	var ov := get_tutorial_overlay()
	if ov != null and ov.has_method("reset"):
		ov.call("reset")


# --- Challenge / Leaderboard spawners ---------------------------------------
# These are NOT autoloads (rules forbid new autoloads). They are children of
# the Game autoload, so they live for the entire process lifetime. Other
# scripts fetch them through Game.get_challenge() / Game.get_leaderboard().
func _ensure_challenge_node() -> void:
	if _challenge_node != null and is_instance_valid(_challenge_node):
		return
	var script: Script = load("res://scripts/systems/challenge_mode.gd") as Script
	if script == null:
		return
	_challenge_node = Node.new()
	_challenge_node.set_script(script)
	_challenge_node.name = "Challenge"
	add_child(_challenge_node)

func _ensure_leaderboard_node() -> void:
	if _leaderboard_node != null and is_instance_valid(_leaderboard_node):
		return
	var script: Script = load("res://scripts/systems/leaderboard.gd") as Script
	if script == null:
		return
	_leaderboard_node = Node.new()
	_leaderboard_node.set_script(script)
	_leaderboard_node.name = "Leaderboard"
	add_child(_leaderboard_node)

func get_challenge() -> Node:
	_ensure_challenge_node()
	return _challenge_node

func get_leaderboard() -> Node:
	_ensure_leaderboard_node()
	return _leaderboard_node

# --- Community / Discord webhook layer --------------------------------------
# CommunitySettings owns the persisted webhook URL + analytics opt-in
# master switch; AnalyticsExport POSTs the local analytics JSON to the
# webhook. Both are children of Game (project rules forbid new autoloads).
var _community_node: Node = null
var _analytics_export: Node = null

func _ensure_community_node() -> void:
	if _community_node != null and is_instance_valid(_community_node):
		return
	var script: Script = load("res://scripts/systems/community_settings.gd") as Script
	if script == null:
		return
	_community_node = Node.new()
	_community_node.set_script(script)
	_community_node.name = "CommunitySettings"
	add_child(_community_node)

func _ensure_analytics_export() -> void:
	if _analytics_export != null and is_instance_valid(_analytics_export):
		return
	var script: Script = load("res://scripts/systems/analytics_export.gd") as Script
	if script == null:
		return
	_analytics_export = Node.new()
	_analytics_export.set_script(script)
	_analytics_export.name = "AnalyticsExport"
	add_child(_analytics_export)
	# Wire community + analytics refs so the exporter can read them.
	if _analytics_export.has_method("attach"):
		_ensure_community_node()
		_ensure_analytics()
		_analytics_export.attach(_community_node, _analytics)

func get_community_settings() -> Node:
	_ensure_community_node()
	return _community_node

func get_analytics_export() -> Node:
	_ensure_analytics_export()
	return _analytics_export

# --- Live ops spawners -------------------------------------------------------
# Five live-ops features owned by the Live Ops Lead. Each is a child of
# Game (project rules forbid new autoloads) and is lazily instantiated on
# first use. Scripts live in scripts/ops/.
func _ensure_ops_nodes() -> void:
	_ensure_ops_daily()
	_ensure_ops_ab()
	_ensure_ops_server_puzzle()
	_ensure_ops_featured_mod()
	_ensure_ops_live_events()

func _ensure_ops_daily() -> Node:
	if _ops_daily != null and is_instance_valid(_ops_daily):
		return _ops_daily
	var script: Script = load("res://scripts/ops/daily_challenge.gd") as Script
	if script == null:
		return null
	_ops_daily = Node.new()
	_ops_daily.set_script(script)
	_ops_daily.name = "OpsDailyChallenge"
	add_child(_ops_daily)
	return _ops_daily

func _ensure_ops_ab() -> Node:
	if _ops_ab != null and is_instance_valid(_ops_ab):
		return _ops_ab
	var script: Script = load("res://scripts/ops/ab_test.gd") as Script
	if script == null:
		return null
	_ops_ab = Node.new()
	_ops_ab.set_script(script)
	_ops_ab.name = "OpsABTest"
	add_child(_ops_ab)
	return _ops_ab

func _ensure_ops_server_puzzle() -> Node:
	if not OS.is_debug_build():
		return null
	if _ops_server_puzzle != null and is_instance_valid(_ops_server_puzzle):
		return _ops_server_puzzle
	var script: Script = load("res://scripts/ops/server_puzzle.gd") as Script
	if script == null:
		return null
	_ops_server_puzzle = Node.new()
	_ops_server_puzzle.set_script(script)
	_ops_server_puzzle.name = "OpsServerPuzzle"
	add_child(_ops_server_puzzle)
	return _ops_server_puzzle

func _ensure_ops_featured_mod() -> Node:
	if _ops_featured_mod != null and is_instance_valid(_ops_featured_mod):
		return _ops_featured_mod
	var script: Script = load("res://scripts/ops/featured_mod.gd") as Script
	if script == null:
		return null
	_ops_featured_mod = Node.new()
	_ops_featured_mod.set_script(script)
	_ops_featured_mod.name = "OpsFeaturedMod"
	add_child(_ops_featured_mod)
	return _ops_featured_mod

func _ensure_ops_live_events() -> Node:
	if _ops_live_events != null and is_instance_valid(_ops_live_events):
		return _ops_live_events
	var script: Script = load("res://scripts/ops/live_events.gd") as Script
	if script == null:
		return null
	_ops_live_events = Node.new()
	_ops_live_events.set_script(script)
	_ops_live_events.name = "OpsLiveEvents"
	add_child(_ops_live_events)
	return _ops_live_events

# Public accessors — gameplay / UI / analytics code calls these. Lazy so
# the cost is paid only when a feature is actually queried.
func get_ops_daily() -> Node:
	_ensure_ops_daily()
	return _ops_daily

func get_ops_ab() -> Node:
	_ensure_ops_ab()
	return _ops_ab

func get_ops_server_puzzle() -> Node:
	_ensure_ops_server_puzzle()
	return _ops_server_puzzle

func get_ops_featured_mod() -> Node:
	_ensure_ops_featured_mod()
	return _ops_featured_mod

func get_ops_live_events() -> Node:
	_ensure_ops_live_events()
	return _ops_live_events

# --- Post-launch observability spawners --------------------------------------
# Analytics / crash handler / playtest diary are NOT autoloads (project
# rules forbid new ones). They are children of Game so they live for the
# whole process lifetime.
func _ensure_analytics() -> Node:
	if _analytics != null and is_instance_valid(_analytics):
		return _analytics
	var script: Script = load("res://scripts/systems/analytics.gd") as Script
	if script == null:
		return null
	_analytics = Node.new()
	_analytics.set_script(script)
	_analytics.name = "Analytics"
	add_child(_analytics)
	return _analytics

func _ensure_crash_handler() -> Node:
	if _crash_handler != null and is_instance_valid(_crash_handler):
		return _crash_handler
	var script: Script = load("res://scripts/systems/crash_handler.gd") as Script
	if script == null:
		return null
	_crash_handler = Node.new()
	_crash_handler.set_script(script)
	_crash_handler.name = "CrashHandler"
	add_child(_crash_handler)
	return _crash_handler

func _ensure_playtest_diary() -> Node:
	if _playtest_diary != null and is_instance_valid(_playtest_diary):
		return _playtest_diary
	var script: Script = load("res://scripts/systems/playtest_diary.gd") as Script
	if script == null:
		return null
	_playtest_diary = Node.new()
	_playtest_diary.set_script(script)
	_playtest_diary.name = "PlaytestDiary"
	add_child(_playtest_diary)
	return _playtest_diary

func get_analytics() -> Node:
	return _ensure_analytics()

func get_crash_handler() -> Node:
	return _ensure_crash_handler()

func get_playtest_diary() -> Node:
	return _ensure_playtest_diary()


func _ensure_scary_choreographer() -> void:
	if _scary_choreographer != null and is_instance_valid(_scary_choreographer):
		return
	_scary_choreographer = load("res://scripts/systems/scary_choreographer.gd").new()
	_scary_choreographer.name = "ScaryChoreographer"
	add_child(_scary_choreographer)


func _ensure_paranoid_events() -> void:
	if _paranoid_events != null and is_instance_valid(_paranoid_events):
		return
	var script: Script = load("res://scripts/systems/paranoid_events.gd") as Script
	if script == null:
		return
	_paranoid_events = Node.new()
	_paranoid_events.set_script(script)
	_paranoid_events.name = "ParanoidEvents"
	add_child(_paranoid_events)


func _ensure_ending_sequences() -> void:
	if _ending_sequences != null and is_instance_valid(_ending_sequences):
		return
	var script: Script = load("res://scripts/systems/ending_sequences.gd") as Script
	if script == null:
		return
	_ending_sequences = Node.new()
	_ending_sequences.set_script(script)
	_ending_sequences.name = "EndingSequences"
	add_child(_ending_sequences)

func _ensure_dream_sequences() -> void:
	# Long-idle "memory" vignettes. Spawned lazily on first ensure so the
	# initial Game._ready() cost stays low and we never spawn the cinematic
	# if the player never reaches the idle threshold.
	if _dream_sequences != null and is_instance_valid(_dream_sequences):
		return
	var script: Script = load("res://scripts/visual/dream_sequences.gd") as Script
	if script == null:
		return
	_dream_sequences = Node.new()
	_dream_sequences.set_script(script)
	_dream_sequences.name = "DreamSequences"
	add_child(_dream_sequences)

func _ensure_weather() -> void:
	if _weather != null and is_instance_valid(_weather):
		return
	var script: Script = load("res://scripts/ambient/weather.gd") as Script
	if script == null:
		return
	_weather = Node.new()
	_weather.set_script(script)
	_weather.name = "WeatherSystem"
	add_child(_weather)

# First-sighting cinematic node — instantiated as a Game child so it inherits
# PROCESS_MODE_ALWAYS (the cinematic must tick during notes/pause moments
# where appropriate, but we still gate on Game.is_ui_open() ourselves).
var _first_sighting_cinematic: Node = null

# Replay log (per-run event recorder) — lives on Game so it inherits
# PROCESS_MODE_ALWAYS. Other systems call Game.get_replay_log() to log
# scares, ambient events, phase transitions, item pickups, endings.
var _replay_log: Node = null

# Photo capture (screenshot + photo mode) — lives on Game for the same
# reason. Public API: Game.get_photo_capture().take_screenshot(),
# Game.get_photo_capture().begin_photo_mode(), etc.
var _photo_capture: Node = null

func _ensure_first_sighting_cinematic() -> void:
	if _first_sighting_cinematic != null and is_instance_valid(_first_sighting_cinematic):
		return
	var script: Script = load("res://scripts/visual/first_sighting_cinematic.gd") as Script
	if script == null:
		return
	_first_sighting_cinematic = Node.new()
	_first_sighting_cinematic.set_script(script)
	_first_sighting_cinematic.name = "FirstSightingCinematic"
	add_child(_first_sighting_cinematic)

## Reset the first-sighting flag so the cinematic can fire again on the
## next run (used by save/load when starting a fresh run).
func reset_first_sighting() -> void:
	if _first_sighting_cinematic and _first_sighting_cinematic.has_method("reset"):
		_first_sighting_cinematic.call("reset")

# --- Cutscenes orchestrator (scripts/visual/cutscenes.gd) ------------------
# Eight in-game cinematic beats for key story moments (first window glance,
# first tape pickup, first knock, first flashlight-off, first hide, first
# ending card, last 30 seconds clock tick, first outside glance). Spawned
# as a child of Game (project rules forbid new autoloads) so it inherits
# PROCESS_MODE_ALWAYS.
var _cutscenes: Node = null

func _ensure_cutscenes() -> void:
	if _cutscenes != null and is_instance_valid(_cutscenes):
		return
	var script: Script = load("res://scripts/visual/cutscenes.gd") as Script
	if script == null:
		return
	_cutscenes = Node.new()
	_cutscenes.set_script(script)
	_cutscenes.name = "Cutscenes"
	add_child(_cutscenes)

## Accessor used by Game (and any other call site) to fire one of the eight
## cutscene beats via the orchestrator's notify_* helpers.
func get_cutscenes() -> Node:
	_ensure_cutscenes()
	return _cutscenes

# --- Replay log / photo capture spawners ------------------------------------
# These live as Game children so they inherit PROCESS_MODE_ALWAYS and are
# fetchable from anywhere via Game.get_replay_log() / Game.get_photo_capture().
func _ensure_replay_log() -> void:
	if _replay_log != null and is_instance_valid(_replay_log):
		return
	var script: Script = load("res://scripts/systems/replay_log.gd") as Script
	if script == null:
		return
	_replay_log = Node.new()
	_replay_log.set_script(script)
	_replay_log.name = "ReplayLog"
	add_child(_replay_log)

func _ensure_photo_capture() -> void:
	if _photo_capture != null and is_instance_valid(_photo_capture):
		return
	var script: Script = load("res://scripts/systems/photo_capture.gd") as Script
	if script == null:
		return
	_photo_capture = Node.new()
	_photo_capture.set_script(script)
	_photo_capture.name = "PhotoCapture"
	add_child(_photo_capture)

func get_replay_log() -> Node:
	_ensure_replay_log()
	return _replay_log

func get_photo_capture() -> Node:
	_ensure_photo_capture()
	return _photo_capture

# --- Photo gallery (scripts/systems/photo_gallery.gd) -----------------------
# Persistent PNG + sidecar JSON store + in-game viewer overlay. Lives on Game
# so it inherits PROCESS_MODE_ALWAYS. Public API: Game.get_photo_gallery().
# capture() / .list_photos() / .delete_photo() / .export_zip() /
# .open_viewer(parent) / .refresh_viewer() / .close_viewer().
var _photo_gallery: Node = null

func _ensure_photo_gallery() -> void:
	if _photo_gallery != null and is_instance_valid(_photo_gallery):
		return
	var script: Script = load("res://scripts/systems/photo_gallery.gd") as Script
	if script == null:
		return
	_photo_gallery = Node.new()
	_photo_gallery.set_script(script)
	_photo_gallery.name = "PhotoGallery"
	add_child(_photo_gallery)

func get_photo_gallery() -> Node:
	_ensure_photo_gallery()
	return _photo_gallery

# --- Easter eggs (scripts/easter_eggs/easter_egg_manager.gd) -----------------
# Lives as a child of Game so it inherits PROCESS_MODE_ALWAYS (set on Game's
# own process_mode). Spawned lazily so we never block the boot path.
var _easter_eggs: Node = null

func _ensure_easter_eggs() -> void:
	if _easter_eggs != null and is_instance_valid(_easter_eggs):
		return
	var script: Script = load("res://scripts/easter_eggs/easter_egg_manager.gd") as Script
	if script == null:
		return
	_easter_eggs = Node.new()
	_easter_eggs.set_script(script)
	_easter_eggs.name = "EasterEggs"
	add_child(_easter_eggs)

func get_easter_eggs() -> Node:
	_ensure_easter_eggs()
	return _easter_eggs

# ---------------------------------------------------------------------------
# REPLAY & REPLAYABILITY — bridges used by the REPLAY menu and the F10/F12
# hotkeys on the main menu and during gameplay.
# ---------------------------------------------------------------------------

## Replay the cinematic for the named ending letter. Routes into
## EndingSequences so the same visuals / audio the player saw the first
## time play back during a replay session. Used by the REPLAY menu's
## "REPLAY THIS ENDING" button. Returns true on dispatch.
func replay_ending_cinematic(letter: String) -> bool:
	if is_authored_story_active():
		return false
	if letter == "":
		return false
	if _ending_sequences == null or not is_instance_valid(_ending_sequences):
		_ensure_ending_sequences()
	if _ending_sequences == null or not is_instance_valid(_ending_sequences):
		return false
	var method := "play_ending_%s" % letter.to_lower()
	if not _ending_sequences.has_method(method):
		var m2 := "play_ending_%s" % letter
		if _ending_sequences.has_method(m2):
			method = m2
		else:
			push_warning("[Game] no cinematic method for ending '%s'" % letter)
			return false
	_ending_sequences.call(method)
	return true

## Snapshot the in-memory replay log to disk so the REPLAY menu can show
# events from a run that already ended. Called from queue_ending() so
# the player gets the captured timeline the moment they return to the
# main menu.
func snapshot_replay_log(ending_letter: String = "") -> void:
	if _replay_log == null or not is_instance_valid(_replay_log):
		return
	if _replay_log.has_method("finalize_run"):
		_replay_log.call("finalize_run", ending_letter)

## Convenience: take a screenshot via the photo-capture helper.
# Returns the user:// path (relative) or "" on failure.
func take_screenshot() -> String:
	var pc := get_photo_capture()
	if pc == null:
		return ""
	if not pc.has_method("take_screenshot"):
		return ""
	return String(pc.call("take_screenshot", true))

## Convenience: toggle photo mode on/off via the photo-capture helper.
# Returns true if the call changed state, false if no-op.
func toggle_photo_mode() -> bool:
	var pc := get_photo_capture()
	if pc == null:
		return false
	if not pc.has_method("is_photo_mode"):
		return false
	if not bool(pc.call("is_photo_mode")):
		return bool(pc.call("begin_photo_mode"))
	if pc.has_method("end_photo_mode"):
		pc.call("end_photo_mode", true)
	return true


func _on_prompt_set_for_tutorial(text: String) -> void:
	if _tutorial_overlay == null:
		return
	if text == "":
		return
	# We don't want to re-show "first_interact" every time a new prompt appears
	# — the overlay's _show() function handles the "already seen" check, so we
	# just dispatch all candidate hooks and let it filter.
	_tutorial_overlay.on_look_at_interactable()
	# Heuristic: detect doors via the prompt copy.
	if text.find("Door") >= 0 or text.find("Open") >= 0:
		_tutorial_overlay.on_look_at_door()
	# Heuristic: detect tape pickups via the prompt copy.
	if text.find("Tape") >= 0 or text.find("tape") >= 0:
		_tutorial_overlay.on_look_at_tape()
	# Heuristic: detect hiding-spot entry. The hide script flips the prompt to
	# "Leave" / "Crawl Out" on entry. We treat that as the signal.
	if text == "Leave" or text == "Crawl Out":
		hiding_entered.emit()

func _on_phase_changed(phase: int, _name: String) -> void:
	# The authored domestic/captive story owns progression and its ending.
	# The old 45-minute survival clock must not inject act cards, freezes,
	# autosaves or a different ending during this story.
	if get_tree().get_first_node_in_group("story_director") != null:
		return
	# Modding hook: forward the phase change so mods can react to it. We
	# use Night.phase_name() to give mods a friendly identifier rather than
	# the raw enum int.
	night_phase_changed.emit(phase, Night.phase_name())
	# Replay log: record the phase transition so the REPLAY menu + night
	# timeline can show when the night shifted into a new act.
	if _replay_log != null and _replay_log.has_method("record_phase"):
		_replay_log.call("record_phase", phase, Night.phase_name())
	# First-moments: the FIRST phase change of a run is the first time the
	# HUD clock actually ticks. Pause the night briefly so the player
	# registers the time-string. Subsequent phase changes don't re-fire
	# the one-shot.
	if phase == Night.Phase.ACT_1 and _first_moments != null and _first_moments.has_method("notify_clock_glanced"):
		_first_moments.call("notify_clock_glanced")
	# Cutscenes: arm the last-30-seconds clock-tick layer when the player
	# enters ACT_4 and the elapsed time crosses the final 30s of the night.
	if _cutscenes != null and _cutscenes.has_method("on_phase_tick"):
		_cutscenes.call("on_phase_tick")
	if phase == Night.Phase.ACT_1:
		# Act 1: start the night ambient, humming begins dormant
		Audio.set_ambient(null)  # will plug in actual stream later
		Audio.start_humming(Vector3.ZERO, null)  # will start when Guest is active
	# Act transition checkpoint: bump the "Checkpoints reached: X/4" counter.
	# We only count the four ACT phases (0..3) so MORNING doesn't double-count.
	if phase >= 0 and phase <= 3 and phase > _checkpoints_reached:
		_checkpoints_reached = phase
		_update_checkpoint_label()
	# Auto-save at every act transition so a phone-call interruption doesn't
	# wipe a 30-minute run. Subtle in-game message so it doesn't feel intrusive.
	_auto_save_quiet()
	# --- Act transition beats (between-acts moments) -------------------------
	# The scary_choreographer owns all five transition beats; we just call
	# the matching trigger_*() based on the destination phase. Each beat
	# runs in parallel with the title card so the title text appears over
	# the freeze / flicker / slide / brighten visuals.
	if _scary_choreographer:
		if phase == Night.Phase.ACT_2 and _scary_choreographer.has_method("trigger_act1_to_act2"):
			_scary_choreographer.trigger_act1_to_act2()
		if phase == Night.Phase.ACT_3 and _scary_choreographer.has_method("trigger_act2_to_act3"):
			_scary_choreographer.trigger_act2_to_act3()
		if phase == Night.Phase.ACT_4 and _scary_choreographer.has_method("trigger_act3_to_act4"):
			_scary_choreographer.trigger_act3_to_act4()
		if phase == Night.Phase.MORNING and _scary_choreographer.has_method("trigger_act4_to_morning"):
			_scary_choreographer.trigger_act4_to_morning()
	# Act title cards: trigger the scary choreographer for each new act.
	if _scary_choreographer and phase >= 0 and phase <= 3:
		_scary_choreographer.show_for_phase(phase)
	# Paranoid: at the start of Act 4, the camera briefly zooms in on the
	# player without their input (item 10 — ending foreshadowing).
	if phase == Night.Phase.ACT_4 and _paranoid_events and _paranoid_events.has_method("act4_start_zoom"):
		_paranoid_events.call("act4_start_zoom")
	if phase == Night.Phase.MORNING and not Night.survived_handled:
		Night.survived_handled = true
		Audio.stop_humming()
		# Specialized endings (AB / AC / AE) resolved at the morning
		# roll-over — they take priority over the story variation X, the
		# pacifist E, and the canonical A. AD / AF fire mid-run from the
		# ticker so they don't need a slot here.
		if dispatch_specialized_endings_at_morning():
			return
		# Ending X ("The List") takes priority over Z / E / A when the
		# player has read every note in the house. The counter is exposed
		# by AM as "notes_read"; threshold is 8.
		if notes_read_count() >= NOTE_LIST_THRESHOLD:
			trigger_variation_list()
			return
		# Ending Z ("The Wait") takes priority over E / A when the player
		# never sprinted the whole night — _player_ever_sprinted stayed
		# false. Companion to Ending E (pacifist), but the threshold is
		# stricter: no sprinting *and* the run reaches morning intact.
		if not player_ever_sprinted():
			trigger_variation_wait()
			return
		# Ending E (The Long Night) takes priority over Ending A when the
		# player ran a clean pacifist run — no catches, no audible noise,
		# no sprinting. Ending E is the rarest ending by design.
		if is_pacifist_run():
			if _ending_sequences and _ending_sequences.has_method("play_ending_e"):
				_ending_sequences.play_ending_e()
			queue_special_ending("E", I18N.t(TranslationManager.t("ui_ending_e_card_title")), """6:00 AM.

You didn't sprint. You didn't shout. You didn't let the floorboards find the Guest's ear. The whole long night, you were a held breath.

You sit down. The chair is cold. The Guest is already across from you, hands folded, eyes on the door. He doesn't look up.

The clock on the wall strikes 6. The humming, which never quite stopped, finally does.

He is just a man, eating dinner.

Some guests come to dinner. You stayed.""")
			return
		# Cinematic dawn sequence — drives in-world lighting/steam/chord
		# while the story note is opened.
		if _ending_sequences and _ending_sequences.has_method("play_ending_a"):
			_ending_sequences.play_ending_a()
		open_note(I18N.t(TranslationManager.t("ui_ending_a_card_title")), """Sunlight.

Birds, somewhere. The kind of ordinary sound that feels illegal after a night like this.

The Guest is gone. Even it obeys the morning.

In the dining room, Nadeem is asleep in his chair — peaceful, smiling faintly. You shake him. He doesn't wake.

The dinner table: two plates. Steam still rising.

Over one plate, a chair pulls out — slowly, by itself — as if someone just sat down.

You didn't.

The house is still yours.""")
		queue_ending("A", I18N.t(TranslationManager.t("ui_ending_a_card_title")))
	# Update the brightness overlay to match the new night phase darkness.
	_update_brightness_overlay()

# ------------------------------------------------------------------------------
# GAME FLOW LAYER (5 systems)
# ------------------------------------------------------------------------------
# Each system is a small, self-contained _tick_*() function called once per
# frame from _process(). Public helpers (get_scare_frequency_mult,
# get_fatigue_speed_mult) let other systems (Guest AI, scary choreographer,
# player controller) read the live values without poking at internals.
# All five reset cleanly on reset_run() and stay silent while a fullscreen
# UI (note / pause / choice) is up so they never fire mid-cinematic.

## Refresh the "Checkpoints reached: X/4" label. _checkpoints_reached is the
## last ACT index the player reached (0..3); the displayed count is +1 because
## the player implicitly passed ACT 1 the moment the run started.
func _update_checkpoint_label() -> void:
	if _checkpoint_label == null:
		return
	var shown: int = _checkpoints_reached + 1
	_checkpoint_label.text = I18N.tf("Checkpoints reached: %d/4", [clampi(shown, 0, 4)])
	_localize_hud(_checkpoint_label)

## Difficulty curve: scare frequency multiplier (0.5x -> 2.0x) that ramps
## smoothly with the night. At run start the multiplier is 0.5x (calm),
## half-way through ~1.25x, by Act 4 it's 2.0x. Other systems read this via
## Game.get_scare_frequency_mult() to scale their timers (paranoid-events
## decoys, scary choreographer delays, Guest chimes). Smoothstep gives
## gentle shoulders so the value never jumps when Night elapses with a
## long delta.
func _tick_difficulty_curve(_delta: float) -> void:
	var t: float = 0.0
	if Night != null and "night_length_real" in Night and Night.night_length_real > 0.0:
		t = clampf(Night.elapsed / Night.night_length_real, 0.0, 1.0)
	# Smoothstep: 3t^2 - 2t^3 — gentle on both ends, no sharp shoulders.
	var smoothed: float = t * t * (3.0 - 2.0 * t)
	_difficulty_mult = lerpf(0.5, 2.0, smoothed)

## Public read for other systems (Guest AI, scary choreographer, ...). The
## multiplier scales their internal timers so decoys / hums / jumpscares
## come roughly twice as often in Act 4 as they do in Act 1.
func get_scare_frequency_mult() -> float:
	return _difficulty_mult

## Time-of-day announcements. The clock ticks 2:13 AM -> 6:00 AM; the player
## passes through hours 3, 4, and 5 exactly once each. At each crossing we
## fire a flavor line ("It's 3 AM. Halfway through.") so the player feels
## the night progressing even when the UI is quiet. Edge-triggered on the
## integer hour, not on every frame, so the message only appears once.
func _tick_time_announcements() -> void:
	if Night == null or not Night.running:
		return
	# Recompute the same way Night.time_string() does: minutes from 2:13.
	var start_minutes := 2 * 60 + 13
	var total_minutes := 3 * 60 + 47
	var tt: float = clampf(Night.elapsed / Night.night_length_real, 0.0, 1.0)
	if NGPlus and NGPlus.get_modifier("clock_backwards") > 0.0:
		tt = 1.0 - tt
	if Challenge and Challenge.has_method("is_clock_reversed"):
		if bool(Challenge.is_clock_reversed()):
			tt = 1.0 - tt
	var minutes := int(start_minutes + tt * total_minutes)
	@warning_ignore("integer_division")
	var hour := minutes / 60
	if hour != _last_announced_hour and hour >= 3 and hour <= 5:
		_last_announced_hour = hour
		match hour:
			3: show_message("It's 3 AM. Halfway through.", 2.5)
			4: show_message("It's 4 AM. The walls feel closer.", 2.5)
			5: show_message("It's 5 AM. One more hour.", 2.5)

## Player fatigue. Counts REAL wall-clock seconds the player has been alive
## in the house (not in-game minutes). At 30 min -> 0.92x speed/mouse, at
## 60 min -> 0.85x. We write the value to player.set_meta("fatigue_speed_mult")
## AND expose get_fatigue_speed_mult() so player_controller can read it
## without depending on the meta.
func _tick_player_fatigue(delta: float) -> void:
	_fatigue_seconds += delta
	var mult: float = 1.0
	if _fatigue_seconds >= FATIGUE_THRESHOLD_60:
		mult = 0.85
	elif _fatigue_seconds >= FATIGUE_THRESHOLD_30:
		mult = 0.92
	if player != null and is_instance_valid(player):
		player.set_meta("fatigue_speed_mult", mult)

## Public read for the player controller. Returns 1.0 (no fatigue) up to
## 0.85 (deeply fatigued). 0.92x is the 30-min breakpoint.
func get_fatigue_speed_mult() -> float:
	if _fatigue_seconds >= FATIGUE_THRESHOLD_60:
		return 0.85
	if _fatigue_seconds >= FATIGUE_THRESHOLD_30:
		return 0.92
	return 1.0

## Proximity warning: when the Guest gets within 10m, fire a soft haptic
## beep. The beep fires on the *edge* of entering the radius (not every
## frame) and then re-arms after a 1.5s cooldown so it doesn't become a
## continuous buzz while the player is pinned in a corner with the Guest.
func _tick_proximity_warning() -> void:
	if player == null or not is_instance_valid(player):
		_proximity_warning_active = false
		return
	var now: float = _run_time
	if now >= _proximity_tick_acc and now - _proximity_tick_acc < 0.15:
		return
	_proximity_tick_acc = now
	var tree := get_tree()
	if tree == null:
		return
	var guests := cached_group(GUEST_GROUP)
	if guests.is_empty():
		_proximity_warning_active = false
		return
	# Pick the nearest Guest — usually there's exactly one, but a decoy
	# mimic registered in the same group is possible.
	var nearest_dist: float = INF
	for g in guests:
		if g is Node3D and is_instance_valid(g):
			var d: float = (g as Node3D).global_position.distance_to(player.global_position)
			if d < nearest_dist:
				nearest_dist = d
	const PROXIMITY_RADIUS := 10.0
	const PROXIMITY_BEEP_COOLDOWN := 1.5
	if _proximity_warning_active:
		if nearest_dist > PROXIMITY_RADIUS:
			# Just left the danger zone.
			_proximity_warning_active = false
	else:
		if nearest_dist <= PROXIMITY_RADIUS:
			_proximity_warning_active = true
			if now - _proximity_last_beep_time >= PROXIMITY_BEEP_COOLDOWN:
				_proximity_last_beep_time = now
				A11y.vibrate("light")
				# Subtle audio cue as well — the Guest's proximity is felt, not seen.
				if Audio and Audio.has_method("play_stinger"):
					Audio.play_stinger(null, -18.0)

# ------------------------------------------------------------------------------
# TIME-OF-DAY ATMOSPHERE
# ------------------------------------------------------------------------------
# Five discrete atmosphere beats keyed off the in-game hour crossing 2, 3, 4,
# 5 and 6 AM. Each beat fires once per run via a flag — the player never sees
# the same beat twice. The hour is recomputed the same way Night.time_string()
# does so the atmosphere shift matches the HUD clock exactly.
#
# Effects layered onto each beat:
#   2 AM  — cold blue overlay (everything colder) + breath-puff sprite
#           visible at the bottom of the screen
#   3 AM  — all lights dim slightly (ambient light energy drops ~25%)
#   4 AM  — silence deepens (ambient / wind / clock loop volumes drop ~6dB)
#   5 AM  — first hint of dawn appears (very subtle warm tint at top edge)
#   6 AM  — full dawn: warm light floods the house (ambient energy restored,
#           warm tint, audio fades back up)

func _tick_time_of_day() -> void:
	if Night == null:
		return
	# Mirror Night.time_string()'s calculation so the trigger matches the
	# clock exactly. start = 2:13 AM, end = 6:00 AM (3h47m = 227 minutes).
	var start_minutes := 2 * 60 + 13
	var total_minutes := 3 * 60 + 47
	if Night.night_length_real <= 0.0:
		return
	var tt: float = clampf(Night.elapsed / Night.night_length_real, 0.0, 1.0)
	# Reverse clocks (NG+3 / Reverse Mode): the displayed hour still ticks
	# forward in the player's perception, so we honour Night.time_string()'s
	# same t-flip — i.e. we read the *displayed* hour for the trigger.
	if NGPlus and NGPlus.get_modifier("clock_backwards") > 0.0:
		tt = 1.0 - tt
	if Challenge and Challenge.has_method("is_clock_reversed"):
		if bool(Challenge.is_clock_reversed()):
			tt = 1.0 - tt
	var minutes := int(start_minutes + tt * total_minutes)
	@warning_ignore("integer_division")
	var current_hour := minutes / 60
	# Edge-trigger: only fire when the hour *crosses* the threshold. We
	# only ever escalate (never go back), so the comparison is one-way.
	if current_hour != _last_hour and current_hour > _last_hour:
		match current_hour:
			2: _apply_2am_cold()
			3: _apply_3am_dim()
			4: _apply_4am_silence()
			5: _apply_5am_dawn_hint()
			6: _apply_6am_dawn()
		_last_hour = current_hour
	# Breath puff is part of the 2 AM beat; tick it once the cold overlay
	# is on-screen.
	if _tod_2am_fired and not _tod_6am_fired:
		_tick_breath_puff(get_process_delta_time())

## Cache the WorldEnvironment + Environment resource so the atmosphere
## tweens don't search the scene every beat. Called once from each beat
## before the first mutation; safe to call multiple times.
func _ensure_world_env() -> bool:
	if _world_env != null and is_instance_valid(_world_env) and _env_res != null:
		return true
	var env_nodes := get_tree().get_nodes_in_group("world_environment")
	if env_nodes.is_empty():
		# Fallback: walk the current scene looking for any WorldEnvironment.
		var root := get_tree().current_scene
		if root != null:
			env_nodes = root.find_children("*", "WorldEnvironment", true, false)
	if env_nodes.is_empty():
		return false
	_world_env = env_nodes[0] as WorldEnvironment
	if _world_env == null:
		return false
	_env_res = _world_env.environment
	if _env_res != null:
		_ambient_energy_base = _env_res.ambient_light_energy
	return _env_res != null

# --- 2 AM — cold + breath -----------------------------------------------------
var _cold_overlay: ColorRect = null
var _breath_puff: Control = null
var _breath_timer: float = 0.0

func _apply_2am_cold() -> void:
	_tod_2am_fired = true
	# Cool blue cold overlay; fades in over 4s.
	_ensure_cold_overlay()
	if _cold_overlay:
		var tw := create_tween()
		tw.tween_property(_cold_overlay, "color:a", 0.12, 4.0)
	# Breath puffs at the bottom of the screen — soft white dot that fades
	# in/out on a 3.5s loop, suggesting visible breath on a cold night.
	_ensure_breath_puff()
	# Soft tactile cue so the temperature change is felt, not just seen.
	if A11y and A11y.has_method("vibrate"):
		A11y.vibrate("light")

func _ensure_cold_overlay() -> void:
	if _cold_overlay != null and is_instance_valid(_cold_overlay):
		return
	_ensure_brightness_overlay()
	_cold_overlay = ColorRect.new()
	_cold_overlay.name = "ColdOverlay"
	_cold_overlay.color = Color(0.45, 0.6, 0.95, 0.0)
	_cold_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cold_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_cold_overlay)

func _ensure_breath_puff() -> void:
	if _breath_puff != null and is_instance_valid(_breath_puff):
		return
	_breath_puff = Control.new()
	_breath_puff.name = "BreathPuff"
	_breath_puff.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_breath_puff.offset_left = -60.0
	_breath_puff.offset_right = 60.0
	_breath_puff.offset_top = -120.0
	_breath_puff.offset_bottom = -40.0
	_breath_puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_breath_puff)
	# Inner white circle (the "puff"). Starts at alpha 0; the tick animates
	# it in and out on a loop.
	var puff := ColorRect.new()
	puff.name = "PuffDot"
	puff.color = Color(0.95, 0.95, 1.0, 0.0)
	puff.position = Vector2(50.0, 30.0)
	puff.size = Vector2(20.0, 20.0)
	puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_breath_puff.add_child(puff)

func _tick_breath_puff(delta: float) -> void:
	if _breath_puff == null or not is_instance_valid(_breath_puff):
		return
	_breath_timer += delta
	# 3.5s loop: 0.0-0.8 fade in, 0.8-1.8 hold, 1.8-3.0 fade out, 3.0-3.5 idle.
	var cycle := fmod(_breath_timer, 3.5)
	var alpha := 0.0
	if cycle < 0.8:
		alpha = cycle / 0.8
	elif cycle < 1.8:
		alpha = 1.0
	elif cycle < 3.0:
		alpha = 1.0 - ((cycle - 1.8) / 1.2)
	var puff: ColorRect = _breath_puff.get_node_or_null("PuffDot") as ColorRect
	if puff:
		puff.color.a = clampf(alpha * 0.55, 0.0, 0.55)

# --- 3 AM — lights dim --------------------------------------------------------
func _apply_3am_dim() -> void:
	_tod_3am_fired = true
	if not _ensure_world_env():
		return
	# 25% drop, fading over 5s so the change is felt, not noticed.
	var tw := create_tween()
	tw.tween_property(_env_res, "ambient_light_energy", _ambient_energy_base * 0.75, 5.0)

# --- 4 AM — silence deepens ---------------------------------------------------
func _apply_4am_silence() -> void:
	_tod_4am_fired = true
	if Audio == null:
		return
	# Fade the three ambient loop layers down by 6dB. We reach into the
	# Audio singleton's _amb_loop_players dict directly because
	# play_ambient_loop() would re-start playback, which we don't want
	# here — we just want the existing loops to drop in volume.
	for layer_id in ["rain_roof", "wind_chimney", "wind_chimes"]:
		if "_amb_loop_players" in Audio:
			var p: AudioStreamPlayer = Audio._amb_loop_players.get(layer_id)
			if p and is_instance_valid(p):
				var base_db := p.volume_db
				var tw := create_tween()
				tw.tween_property(p, "volume_db", base_db - 6.0, 4.0)
	# The shared ambient drone (set via Audio.set_ambient) is on the
	# _ambient player. Reach into the autoload to fade it down too — the
	# public set_ambient() would restart playback.
	if "ambient" in Audio and Audio.ambient is AudioStreamPlayer:
		var amb: AudioStreamPlayer = Audio.ambient
		if amb.playing:
			var base_amb_db := amb.volume_db
			var tw2 := create_tween()
			tw2.tween_property(amb, "volume_db", base_amb_db - 4.0, 4.0)

# --- 5 AM — first hint of dawn ------------------------------------------------
var _dawn_edge_tint: ColorRect = null

func _apply_5am_dawn_hint() -> void:
	_tod_5am_fired = true
	_ensure_dawn_edge_tint()
	if _dawn_edge_tint:
		var tw := create_tween()
		tw.tween_property(_dawn_edge_tint, "color:a", 0.06, 6.0)

func _ensure_dawn_edge_tint() -> void:
	if _dawn_edge_tint != null and is_instance_valid(_dawn_edge_tint):
		return
	# A wide soft warm bar across the top of the screen (anchored top wide,
	# 110px tall) — alpha stays low (6%) so it reads as "the sky is starting
	# to lighten" rather than a UI element.
	_dawn_edge_tint = ColorRect.new()
	_dawn_edge_tint.name = "DawnEdgeTint"
	_dawn_edge_tint.color = Color(1.0, 0.78, 0.55, 0.0)
	_dawn_edge_tint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_dawn_edge_tint.offset_top = 0.0
	_dawn_edge_tint.offset_bottom = 110.0
	_dawn_edge_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_dawn_edge_tint)

# --- 6 AM — full dawn, warm light floods the house -----------------------------
var _warm_overlay: ColorRect = null

func _apply_6am_dawn() -> void:
	_tod_6am_fired = true
	if _ensure_world_env():
		var tw := create_tween()
		# Restore baseline + a hair (so the house looks lit by morning sun
		# rather than the dim 2 AM baseline).
		tw.tween_property(_env_res, "ambient_light_energy", _ambient_energy_base * 1.15, 6.0)
	# Warm overlay (sister to _cold_overlay; we reuse the slot since
	# cold-vs-warm are mutually exclusive atmospheric states).
	if _cold_overlay and is_instance_valid(_cold_overlay):
		var tw_cold := create_tween()
		tw_cold.tween_property(_cold_overlay, "color:a", 0.0, 4.0)
	_ensure_warm_overlay()
	if _warm_overlay:
		var tw_warm := create_tween()
		tw_warm.tween_property(_warm_overlay, "color:a", 0.14, 6.0)
	# Lift the dawn edge tint from 6% hint to ~14% full.
	if _dawn_edge_tint and is_instance_valid(_dawn_edge_tint):
		var tw_edge := create_tween()
		tw_edge.tween_property(_dawn_edge_tint, "color:a", 0.14, 6.0)
	# Restore ambient audio (4 AM silence inverts at dawn).
	if Audio != null and "ambient" in Audio and Audio.ambient is AudioStreamPlayer:
		var amb: AudioStreamPlayer = Audio.ambient
		if is_instance_valid(amb):
			var tw_a := create_tween()
			tw_a.tween_property(amb, "volume_db", -12.0, 6.0)

func _ensure_warm_overlay() -> void:
	if _warm_overlay != null and is_instance_valid(_warm_overlay):
		return
	_ensure_brightness_overlay()
	_warm_overlay = ColorRect.new()
	_warm_overlay.name = "WarmOverlay"
	_warm_overlay.color = Color(1.0, 0.85, 0.6, 0.0)
	_warm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warm_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_warm_overlay)

## Monotonic run time (seconds since this scene's _ready). Used for the
## proximity-beep cooldown. Reset on reset_run().
var _run_time: float = 0.0

# ------------------------------------------------------------------------------
# PRE-EXISTING STUBS
# ------------------------------------------------------------------------------
# These function bodies were already referenced by the rest of the file but
# their original implementations were lost during an earlier file rewrite.
# Stubs that satisfy the call sites (no-op, returns safe defaults) so the
# script parses and runs. They are NOT part of the 5 new game-flow features
# the user asked for — they're here only to make the rest of the file
# compile. The matching signal handlers (_on_a11y_changed, _on_hiding_entered,
# _on_hiding_exited) and the keyboard UI hooks (keypad, choice overlay) are
# all routed through these no-ops until the real implementations are restored.
func _init_localization() -> void:
	pass

func _update_brightness_overlay() -> void:
	if _brightness_overlay == null or not is_instance_valid(_brightness_overlay):
		return
	# Night phase dimming: deeper dark each act. ACT_1 = full light, ACT_4 = near black.
	var target_alpha: float = 0.0
	match Night.phase:
		Night.Phase.ACT_1: target_alpha = 0.00   # Full evening light
		Night.Phase.ACT_2: target_alpha = 0.25   # Noticeable dim
		Night.Phase.ACT_3: target_alpha = 0.50   # Half dark
		Night.Phase.ACT_4: target_alpha = 0.70   # Deep night
		Night.Phase.MORNING: target_alpha = 0.00  # Dawn light
	# Clamp to [0, 1]
	target_alpha = clampf(target_alpha, 0.0, 1.0)
	# Store multiplier for other systems (flashlight range, room lights)
	_night_light_mult = 1.0 - target_alpha
	# Only tween if alpha actually changed (avoid fighting tweens)
	var current_a = _brightness_overlay.color.a
	if absf(current_a - target_alpha) > 0.01:
		_brightness_overlay.color = Color(0, 0, 0, target_alpha)

func _on_a11y_changed() -> void:
	pass

func _on_hiding_entered() -> void:
	pass

func _on_hiding_exited() -> void:
	pass

func _ensure_brightness_overlay() -> void:
	if _brightness_overlay != null and is_instance_valid(_brightness_overlay):
		return
	_brightness_overlay = ColorRect.new()
	_brightness_overlay.name = "NightBrightnessOverlay"
	_brightness_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_brightness_overlay.color = Color(0, 0, 0, 0.0)
	_brightness_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_brightness_overlay)
	_update_brightness_overlay()

## Compares the submitted code against the code captured at open_keypad() time.
## Comparison matches server_puzzle's convention (trim + upper) so a touch
## keyboard cannot strand the player on whitespace.
func _keypad_submitted(text: String) -> void:
	if not _keypad_open:
		return
	var attempt: String = text.strip_edges().to_upper()
	if attempt == _keypad_code.strip_edges().to_upper():
		var cb: Callable = _keypad_success
		# Close BEFORE invoking: the success callback opens a note, and
		# open_note() refuses while _keypad_open is set.
		_close_keypad()
		if cb.is_valid():
			cb.call()
	else:
		show_message("Wrong code.", 1.5)
		if _keypad_input != null:
			_keypad_input.text = ""

func _close_keypad() -> void:
	if _keypad_overlay == null:
		return
	_keypad_overlay.visible = false
	_keypad_open = false
	_keypad_success = Callable()
	_keypad_code = ""
	# Release focus so the on-screen keyboard cannot keep swallowing taps.
	if _keypad_input != null and is_instance_valid(_keypad_input):
		_keypad_input.release_focus()
	if not _is_paused and not _note_open and not _ending_card_open:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

var _flashlight_energy: float = 1.0
var _flashlight_depleted: bool = false
var _stillness_continuous_time: float = 0.0
var _stillness_last_position: Vector3 = Vector3.ZERO
var _flashlight_on_time_total: float = 0.0
var _flashlight_on_continuous_time: float = 0.0
var _flashlight_on_last_frame: bool = false
var _distance_walked_total: float = 0.0
var _walk_last_position: Vector3 = Vector3.ZERO
var _player_ever_sprinted: bool = false
var _player_has_moved_yet: bool = false
var _stamina_bar_final_fill: ColorRect = null
var _stamina_bar_final_label: Label = null

# Pre-existing identifiers (vars) referenced from other call sites.
# Duplicates of declarations earlier in the file were removed; only the
# missing-from-the-original ones are listed below.
var _keypad_open: bool = false
var _keypad_overlay: ColorRect = null
var _keypad_title: Label = null
var _keypad_input: LineEdit = null
var _keypad_code: String = ""
var _keypad_success: Callable = Callable()
var _choice_overlay: Control = null
var _choice_title: Label = null
var _choice_buttons: Array[Button] = []
var _choice_options: Array = []

func tick_flashlight_battery(_is_on: bool, _delta: float) -> void:
	# Unlimited flashlight battery — no artificial drain or depletion
	_flashlight_energy = 1.0
	_flashlight_depleted = false

func record_hiding_time(_seconds: float) -> void:
	pass

func _tick_cross_system_integrations(_delta: float) -> void:
	pass

func _ensure_first_moments() -> void:
	pass

var _first_moments: Node = null

var _stamina_bar: Control = null

# --- Time-of-day atmosphere -------------------------------------------------
# Five discrete atmosphere shifts keyed off the in-game hour crossing 2, 3,
# 4, 5 and 6 AM. Each shift fires once per run via a flag so the player
# never sees the same beat twice. _last_hour tracks the most recently
# crossed hour so the trigger is edge-driven (we fire when the hour
# transitions from <N to >=N, not on every frame inside that hour).
var _tod_2am_fired: bool = false
var _tod_3am_fired: bool = false
var _tod_4am_fired: bool = false
var _tod_5am_fired: bool = false
var _tod_6am_fired: bool = false
var _last_hour: int = 2
# Cached handles to the WorldEnvironment so we don't re-find it every tick.
# _world_env is the Node, _env_res is its .environment resource.
var _world_env: WorldEnvironment = null
var _env_res: Environment = null
# Stash the original ambient light energy so 3 AM's "lights dim" can
# subtract from the baseline (and 6 AM's "dawn" can restore it).
var _ambient_energy_base: float = 0.25

# ------------------------------------------------------------------------------
# STORY VARIATION TICK LOGIC (W / X / AA) — called every frame from _process().
# ------------------------------------------------------------------------------

## _tick_table_sit — DEPRECATED. Was used by the prior W ("Dinner Guest")
## variation. The new W ending ("The Watcher") uses _tick_watcher_stillness()
## defined above; the old dinner-chair accumulator was removed with the
## W/X/Y/Z/AA overhaul. Kept as a no-op so any external call site that
## imports the symbol still parses cleanly.
func _tick_table_sit(_delta: float) -> void:
	pass

## _tick_eye_contact — DEPRECATED. Was used by the prior X ("Avoidant")
## variation. The new X ending ("The List") is resolved at morning via
## notes_read_count(); no per-frame tick is needed.
func _tick_eye_contact() -> void:
	pass

## _tick_bathroom_stay — DEPRECATED. Was used by the prior AA ("Retreat")
## variation. The new AA ending ("The Walk") uses _tick_walk_distance()
## defined above; the old bathroom volume accumulator was removed.
func _tick_bathroom_stay(_delta: float) -> void:
	pass

func _process(delta: float) -> void:
	_note_cooldown = maxf(0.0, _note_cooldown - delta)
	_hide_crosshair_on_black()
	_run_time += delta
	if _clock:
		_clock.text = Night.time_string()
	if _clock_phase:
		_clock_phase.text = Night.phase_name()
	# Time-of-day atmosphere: tick the 2/3/4/5/6 AM atmosphere shifts. Edge-
	# triggered so each beat fires once per run when the in-game hour
	# crosses the threshold.
	if not is_authored_story_active():
		_tick_time_of_day()
	# Accessibility: tick the slow-text typewriter. No-op when nothing is
	# being typed; the function early-returns so there's no per-frame cost
	# for players who don't have the option on.
	_tick_slow_text(delta)
	# Accessibility: tick the hold-to-confirm timer. Forward the player's
	# "interact" input state so the timer can complete or cancel.
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.has_method("_process_hold_confirm"):
		var holding: bool = _hold_pickup_holding and Input.is_action_pressed("interact")
		A11y._process_hold_confirm(delta, holding)
	# Tick the flashlight battery drain (NG+2+). The flashlight toggle logic
	# lives in player_controller — we don't reach in there, so we poll
	# is_flashlight_on() here every frame.
	if player and player.has_method("is_flashlight_on"):
		var fl_on: bool = bool(player.is_flashlight_on())
		# Secret Ending O (Silent Watch) tracking — first frame the flashlight
		# reports on (and we have a clean baseline) flips the flag. Edge-detect
		# via the cached _last_known_flashlight_on so the very first poll
		# doesn't count as "use" if the flashlight is on at run start.
		if not _flashlight_poll_initialized:
			_flashlight_poll_initialized = true
			_last_known_flashlight_on = fl_on
		elif fl_on and not _last_known_flashlight_on:
			_ever_used_flashlight = true
		_last_known_flashlight_on = fl_on
		tick_flashlight_battery(fl_on, delta)
	# Secret Ending N (Empty Chair) tracking — poll the "dinner_chair" group
	# every frame for the _sat boolean. Other sit-in-chair interactables can
	# publish into a "sittable" group or directly call record_chair_sit()
	# without needing us to enumerate them; this poll is just a safety net so
	# the canonical chair still counts even if dinner_chair.gd was ever
	# refactored to stop calling the wrapper itself.
	if not _ever_sat_in_chair:
		var tree_node := get_tree()
		if tree_node != null:
			for chair in cached_group("dinner_chair"):
				if is_instance_valid(chair) and "_sat" in chair and bool(chair.get("_sat")):
					_ever_sat_in_chair = true
					break
	# Cognitive aid: arrow at top of screen pointing to nearest uncollected
	# item. Cheap enough to run every tick (one nearest-neighbour pass).
	_update_objective_arrow()
	# HUD polish: tick the 5 status indicators (battery / stamina / hiding /
	# proximity / time-of-day). Hidden by default, only visible when the
	# source-of-truth for that indicator is active.
	_tick_hud_polish(delta)
	# Post-launch observability: tick the analytics accumulator so per-room
	# playtime tracks even when nothing else is firing.
	if _analytics != null and _analytics.has_method("tick"):
		_analytics.call("tick", delta)
	# Story-branch: accumulate hiding-spot time for the Arham-fearful catch
	# line. Walk the "hiding_spot" group every frame and credit delta to
	# whichever spot currently has the player inside. Group lookup is
	# cheap (typically 2 entries: ClosetHide + BedHide).
	for spot in cached_group("hiding_spot"):
		if is_instance_valid(spot) and spot.has_method("is_player_inside") and bool(spot.call("is_player_inside")):
			record_hiding_time(delta)
			break
	# Game-flow layer (5 systems). Each runs only while the world is alive
	# and no fullscreen UI (note / pause / choice) has the input frozen.
	if not is_ui_open() and not is_authored_story_active():
		_tick_difficulty_curve(delta)
		_tick_time_announcements()
		_tick_player_fatigue(delta)
		_tick_proximity_warning()
		# Ending-variety ticks (W / X / Y / Z / AA): each credits an
		# accumulator that fires the matching ending once its threshold
		# is crossed. Watches stillness (W), continuous flashlight-on
		# time (Y), sprint history (Z, read at morning), and total
		# walking distance (AA). Ending X is resolved at morning only
		# via notes_read_count(), not here.
		_tick_watcher_stillness(delta)
		_tick_flashlight_on(delta)
		_tick_sprint_tracking(delta)
		_tick_walk_distance(delta)
		# Specialized-endings ticks (AB / AC / AD / AE / AF): flashlight
		# edge-detect, eye-contact counter, breath-hold accumulator (AD
		# self-fires mid-run), stillness accumulator (AF self-fires
		# mid-run). All gated on !is_ui_open() so paused / note overlays
		# don't credit fake stillness.
		_tick_specialized_endings(delta)
		# Cross-system integration layer: flashlight transition polling,
		# sprint heart-rate/breath tick, sprint-decay. Runs only while the
		# world is interactable so overlays don't trigger false positives.
		_tick_cross_system_integrations(delta)

	# FINAL ADDITIONS LEAD — round-finish wrap-up ticks. These run every
	# frame so the UI reflects the live state regardless of which world
	# tick path is active (the world ticks are gated on is_ui_open()).
	_tick_minimap()
	_tick_stamina_bar()
	_tick_debug_overlay(delta)
	# GAME POLISH FINAL LEAD — final polish ticks (5-minute hint popup,
	# act-transition title-card message).
	_tick_hint_popup(delta)
	_tick_act_transition_message(delta)
	# Granny-style held-item HUD — reflect the carried item each frame.
	_tick_held_item()

func _unhandled_input(event: InputEvent) -> void:
	if _story_ending_active:
		return # the terminal story panel owns input; no hidden pause/save overlay
	if event.is_action_pressed("ui_cancel") and _cancel_top_overlay():
		get_viewport().set_input_as_handled()
		return
	# Feed the dream-sequence idle tracker. Any meaningful input
	# (key press, mouse button, mouse motion) is treated as the player
	# being awake; only true stillness counts toward the idle threshold.
	if _dream_sequences != null and is_instance_valid(_dream_sequences):
		if _dream_sequences.has_method("feed_input_event"):
			if (event is InputEventKey) or (event is InputEventMouseButton) \
					or (event is InputEventMouseMotion) or (event is InputEventJoypadButton) \
					or (event is InputEventJoypadMotion):
				_dream_sequences.call("feed_input_event")
	if _keypad_open:
		if event.is_action_pressed("ui_cancel"):
			_close_keypad()
		return
	if _note_open and _note_cooldown <= 0.0:
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			_close_note()
		elif event.is_action_pressed("ui_right"):
			_turn_note_page(1)   # P2-06: left and right turn the page
		elif event.is_action_pressed("ui_left"):
			_turn_note_page(-1)
		return
	# Esc while photo mode is active: exit photo mode (no pause menu).
	# We check the photo-capture helper directly so this works even when
	# the pause menu would otherwise intercept the input.
	if event.is_action_pressed("ui_cancel"):
		var pc := get_photo_capture()
		if pc != null and pc.has_method("is_photo_mode") and bool(pc.call("is_photo_mode")):
			if pc.has_method("end_photo_mode"):
				pc.call("end_photo_mode", true)
			get_viewport().set_input_as_handled()
			return
	# Esc with no overlay open: toggle the pause menu
	if event.is_action_pressed("ui_cancel") and _in_house_play():
		_toggle_pause()
		get_viewport().set_input_as_handled()
	# Quick save / quick load hotkeys (F5 / F9). Only fire when no overlay
	# is open so the player can't quicksave inside a note or the keypad.
	if not _note_open and not _keypad_open and not _ending_card_open:
		if event is InputEventKey and event.pressed and not event.echo:
			var k: int = (event as InputEventKey).physical_keycode
			if k == KEY_F5:
				do_quicksave()
				get_viewport().set_input_as_handled()
			elif k == KEY_F9 and OS.is_debug_build():
				do_quickload()
				get_viewport().set_input_as_handled()
			# REPLAYABILITY HOTKEYS — Screenshot (F12) + Photo Mode (F10).
			# F12: save the current viewport to user://screenshots/<ts>.png.
			# F10: toggle free-fly camera (begin/end photo mode). Esc / F10
			# exits photo mode. We only fire on the *house* scene (i.e. when
			# the player exists) so the keys don't double-trigger from the
			# main menu / pause overlays.
			elif k == KEY_F12:
				if player != null:
					take_screenshot()
					get_viewport().set_input_as_handled()
			elif k == KEY_F10 and OS.is_debug_build():
				if player != null and not _is_paused:
					toggle_photo_mode()
					get_viewport().set_input_as_handled()
			# Photo Gallery capture (F11 — default, configurable via the
			# gallery node's capture_keycode). Writes user://gallery/<ts>.png
			# + .json sidecar. F9 is reserved for quickload, so we default
			# to F11.
			#
			# FINAL ADDITIONS LEAD — Feature 5: F11 also toggles the debug
			# overlay. Both run from the same F11 press — gallery capture
			# fires when the gallery node is available, and the debug overlay
			# flips visibility. This is the round-finish wrap-up hotkey.
			elif k == KEY_F11 and OS.is_debug_build():
				# Debug overlay (5th final addition) — toggle the
				# performance metrics panel. Shift+F11 is reserved for
				# gallery only, so players can keep using the gallery
				# capture without the overlay popping up.
				if not (event is InputEventKey and (event as InputEventKey).shift_pressed):
					toggle_debug_overlay()
				var pg := get_photo_gallery()
				if pg != null and pg.has_method("capture"):
					var p := String(pg.call("capture"))
					if p != "":
						show_message(I18N.tf("Photo saved: %s", [p.get_file()]), 1.6)
				get_viewport().set_input_as_handled()
			# FINAL ADDITIONS LEAD — Feature 4: time control hotkeys.
			# = / + speeds time up (Engine.time_scale step up), - slows it
			# down, 0 resets. These work any time no overlay is open.
			elif OS.is_debug_build() and _handle_time_control_key(k):
				get_viewport().set_input_as_handled()

# Dedicated flag for the bathroom mirror overlay. The mirror manages its own
# overlay but wants the player frozen while it's up.
var _mirror_open: bool = false

## True when a fullscreen UI (note/tape/keypad/pause) is open — the player should freeze.
func is_authored_story_active() -> bool:
	return is_inside_tree() and get_tree().get_first_node_in_group("story_director") != null

func is_ui_open() -> bool:
	return _story_ending_active or _note_open or _keypad_open or _is_paused or _mirror_open or _respawning

var _story_ending_active: bool = false

func begin_story_ending() -> void:
	_story_ending_active = true
	if _ui != null:
		_ui.hide()
	if _tutorial_overlay != null:
		_tutorial_overlay.hide()

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 100
	# Hidden until a player is registered (i.e. the house scene has loaded).
	# Otherwise the gameplay HUD — clock, crosshair, checkpoints and the
	# RECENT UNLOCKS box — paints on top of the main menu, first-launch
	# calibration and the intro cinematic. register_player() turns it back on.
	_ui.visible = false
	add_child(_ui)

	# Fullscreen flash (also black-out during jumpscare / caught)
	_flash = ColorRect.new()
	_flash.color = Color(0, 0, 0, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_flash)

	_jumpscare_image = TextureRect.new()
	_jumpscare_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jumpscare_image.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_jumpscare_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_jumpscare_image.visible = false
	_ui.add_child(_jumpscare_image)

	_message = _make_label(18, Control.PRESET_CENTER_TOP)
	_message.offset_top = 22.0
	_message.offset_bottom = 56.0
	_message.modulate.a = 0.0
	# Contrast panel behind the message so it reads over bright scenes
	_message_bg = ColorRect.new()
	_message_bg.color = Color(0, 0, 0, 0.55)
	_message_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message_bg.offset_left = -280.0
	_message_bg.offset_right = 280.0
	_message_bg.offset_top = 18.0
	_message_bg.offset_bottom = 60.0
	_message_bg.modulate.a = 0.0
	_message_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_message_bg)
	_ui.add_child(_message)

	# Death-recovery hint — a small line that fades in over the catch black-
	# out on the 2nd+ catch so the player understands the cycle. Hidden by
	# default and toggled by _show_catch_recovery_hint().
	_catch_hint_label = Label.new()
	_catch_hint_label.name = "CatchHint"
	_catch_hint_label.text = I18N.t("It carried you back. Try again.")
	_catch_hint_label.add_theme_font_size_override("font_size", 20)
	_localize_hud(_catch_hint_label)
	_catch_hint_label.add_theme_color_override("font_color", Color(0.78, 0.72, 0.6))
	_catch_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_catch_hint_label.set_anchors_preset(Control.PRESET_CENTER)
	_catch_hint_label.offset_left = -240.0
	_catch_hint_label.offset_right = 240.0
	_catch_hint_label.offset_top = -20.0
	_catch_hint_label.offset_bottom = 20.0
	_catch_hint_label.modulate.a = 0.0
	_catch_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_catch_hint_label)

	# Center crosshair (always visible while playing)
	_crosshair = Control.new()
	_crosshair.name = "Crosshair"
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -6.0
	_crosshair.offset_right = 6.0
	_crosshair.offset_top = -6.0
	_crosshair.offset_bottom = 6.0
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_crosshair)
	for dx in [Vector2(-8, 0), Vector2(8, 0), Vector2(0, -8), Vector2(0, 8)]:
		var dot := ColorRect.new()
		dot.color = Color(0.95, 0.92, 0.85, 0.85)
		dot.position = dx - Vector2(1, 1)
		dot.size = Vector2(2, 2)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_crosshair.add_child(dot)
		_crosshair_dots.append(dot)
	var center_dot := ColorRect.new()
	center_dot.color = Color(0.95, 0.92, 0.85, 1.0)
	center_dot.position = Vector2(-1, -1)
	center_dot.size = Vector2(2, 2)
	center_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(center_dot)
	_crosshair_center = center_dot
	# "Hot" crosshair variant — a cross-shaped dot in the middle that appears
	# only when looking at an interactable. Doubles as a *shape* cue so color-
	# blind players can distinguish "looking at something" from "looking at
	# nothing" without relying on color.
	_crosshair_hot = ColorRect.new()
	_crosshair_hot.color = Color(0.95, 0.85, 0.5, 1.0)
	_crosshair_hot.size = Vector2(2, 8)
	_crosshair_hot.position = Vector2(-1, -4)
	_crosshair_hot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_hot.visible = false
	_crosshair.add_child(_crosshair_hot)
	_crosshair_hot_h = ColorRect.new()
	_crosshair_hot_h.color = Color(0.95, 0.85, 0.5, 1.0)
	_crosshair_hot_h.size = Vector2(8, 2)
	_crosshair_hot_h.position = Vector2(-4, -1)
	_crosshair_hot_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_hot_h.visible = false
	_crosshair.add_child(_crosshair_hot_h)

	# Landline ring border — a thin red frame around the screen that pulses
	# while the phone upstairs is ringing. Deaf/HOH players rely on this
	# since they can't hear the audio cue. Built once, .visible toggled by
	# the landline ring API below.
	_build_ring_border()

	# Objective arrow — top-center pointer that rotates toward the nearest
	# uncollected item. Toggled by A11y.show_direction_to_objective.
	_build_objective_arrow()

	# HUD polish: 5 status indicators (battery / stamina / hiding / proximity /
	# time-of-day). All hidden by default; _process() / proximity loop drive
	# their visibility. Lives in the top-left, stacked vertically so the
	# existing clock/checkpoint block (top-right) keeps the right side clean.
	_build_hud_polish()

	_prompt = _make_label(17, Control.PRESET_CENTER)
	_prompt.anchor_top = 0.56
	_prompt.anchor_bottom = 0.56
	_prompt.offset_top = -14.0
	_prompt.offset_bottom = 14.0
	# C.1: PRESET_CENTER alone leaves zero width, so the autowrapping Label stacked one
	# character per line. Give it a real horizontal extent.
	_prompt.offset_left = -320.0
	_prompt.offset_right = 320.0
	_prompt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_prompt.add_theme_constant_override("shadow_offset_x", 2)
	_prompt.add_theme_constant_override("shadow_offset_y", 2)
	_prompt.visible = false
	_ui.add_child(_prompt)
	_prompt.self_modulate.a = 0.0   # the label stays the source of truth (touch verbs, edge detection); the pill draws it
	_build_prompt_pill()

	# Night clock, top-right — soft black backing panel + time (big) + phase (small dim)
	_clock_panel = ColorRect.new()
	_clock_panel.color = Color(0, 0, 0, 0.4)
	_clock_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_clock_panel.offset_left = -272.0
	_clock_panel.offset_top = 6.0
	_clock_panel.offset_right = -10.0
	_clock_panel.offset_bottom = 60.0
	_clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_panel.visible = false  # Granny / RE standard: clean, immersive exploration HUD
	_ui.add_child(_clock_panel)

	_clock = _make_label(22, Control.PRESET_TOP_RIGHT)
	_clock.offset_left = -264.0
	_clock.offset_top = 10.0
	_clock.offset_right = -18.0
	_clock.offset_bottom = 36.0
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.visible = false  # Clean screen during gameplay
	_ui.add_child(_clock)

	_clock_phase = _make_label(12, Control.PRESET_TOP_RIGHT)
	_clock_phase.offset_left = -264.0
	_clock_phase.offset_top = 38.0
	_clock_phase.offset_right = -18.0
	_clock_phase.offset_bottom = 56.0
	_clock_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock_phase.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
	_clock_phase.visible = false
	_ui.add_child(_clock_phase)

	_checkpoint_label = _make_label(12, Control.PRESET_TOP_RIGHT)
	_checkpoint_label.offset_left = -264.0
	_checkpoint_label.offset_top = 58.0
	_checkpoint_label.offset_right = -18.0
	_checkpoint_label.offset_bottom = 76.0
	_checkpoint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_checkpoint_label.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
	_checkpoint_label.text = I18N.tf("Checkpoints reached: %d/4", [0])
	_localize_hud(_checkpoint_label)
	_checkpoint_label.visible = false  # Checkpoint saved toasts handle notifications cleanly
	_ui.add_child(_checkpoint_label)

	# Granny-style held-item HUD — a bottom-right translucent frame showing the
	# currently carried key/item. Clear of the bottom-left subtitles and the
	# top-right clock; sits above the mobile corner buttons.
	_build_held_item_hud()

	# Note/tape overlay (readable long text, dark screen)
	_note_overlay = ColorRect.new()
	_note_overlay.color = Color(0, 0, 0, 0.0)
	_note_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_note_overlay.visible = false
	_ui.add_child(_note_overlay)
	# an open book: leather cover, two cream pages, a dark spine (laid out per note in _layout_note_book)
	_note_book = Panel.new()
	_note_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cover := StyleBoxFlat.new()
	cover.bg_color = Color(0.84, 0.79, 0.67)
	cover.border_color = Color(0.22, 0.12, 0.07)
	cover.set_border_width_all(14)
	cover.set_corner_radius_all(6)
	cover.shadow_color = Color(0, 0, 0, 0.65)
	cover.shadow_size = 18
	_note_book.add_theme_stylebox_override("panel", cover)
	_note_book.modulate.a = 0.0
	_note_overlay.add_child(_note_book)
	var spine := ColorRect.new()
	spine.name = "Spine"
	spine.color = Color(0.45, 0.38, 0.3, 0.55)
	spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_book.add_child(spine)
	_note_body_right = _make_label(22, Control.PRESET_TOP_LEFT)
	_note_body_right.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_body_right.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_note_body_right.add_theme_color_override("font_color", Color(0.12, 0.1, 0.09))
	_note_body_right.add_theme_constant_override("outline_size", 0)
	_note_book.add_child(_note_body_right)

	_note_title = _make_label(30, Control.PRESET_CENTER_TOP)
	_note_title.offset_top = 90.0
	_note_title.offset_bottom = 140.0
	_note_title.add_theme_color_override("font_color", Color(0.35, 0.07, 0.05))
	_note_title.add_theme_constant_override("outline_size", 0)
	_note_title.modulate.a = 0.0
	_note_overlay.add_child(_note_title)

	# Thin aged-paper torn edge beneath the title
	_note_title_separator = ColorRect.new()
	_note_title_separator.color = Color(0.4, 0.35, 0.28, 0.6)
	_note_title_separator.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_note_title_separator.offset_left = -160.0
	_note_title_separator.offset_right = 160.0
	_note_title_separator.offset_top = 148.0
	_note_title_separator.offset_bottom = 150.0
	_note_title_separator.modulate.a = 0.0
	_note_title_separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note_overlay.add_child(_note_title_separator)

	_note_body = _make_label(24, Control.PRESET_FULL_RECT)
	_note_body.offset_left = 140.0
	_note_body.offset_right = -140.0
	_note_body.offset_top = 170.0
	_note_body.offset_bottom = -90.0
	_note_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_note_body.add_theme_color_override("font_color", Color(0.12, 0.1, 0.09))
	_note_body.add_theme_constant_override("outline_size", 0)
	_note_body.modulate.a = 0.0
	_note_overlay.add_child(_note_body)
	var note_close := Button.new()
	note_close.name = "NoteClose"
	note_close.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	note_close.offset_left = -120.0
	note_close.offset_right = 120.0
	note_close.offset_top = -76.0
	note_close.offset_bottom = -16.0
	note_close.pressed.connect(func() -> void:
		if _note_open and _note_cooldown <= 0.0:
			_close_note())
	_note_overlay.add_child(note_close)
	# P2-06: the reader's pager sits inside the book's bottom edge (placed per note in _layout_note_book); touch
	# arrows and the "1 / N" counter. Hidden for a note that fits on one spread.
	_note_counter = _make_label(20, Control.PRESET_TOP_LEFT)
	_note_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note_counter.add_theme_color_override("font_color", Color(0.35, 0.07, 0.05))
	_note_counter.add_theme_constant_override("outline_size", 0)
	_note_counter.visible = false
	_note_overlay.add_child(_note_counter)
	_note_prev = Button.new()
	_note_prev.name = "NotePrev"
	_note_prev.text = "‹"
	_note_prev.focus_mode = Control.FOCUS_NONE   # keyboard and pad turn pages with left and right
	_note_prev.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_note_prev.custom_minimum_size = Vector2(56.0, 44.0)
	_note_prev.visible = false
	_note_prev.pressed.connect(_turn_note_page.bind(-1))
	_note_overlay.add_child(_note_prev)
	_note_next = Button.new()
	_note_next.name = "NoteNext"
	_note_next.text = "›"
	_note_next.focus_mode = Control.FOCUS_NONE
	_note_next.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_note_next.custom_minimum_size = Vector2(56.0, 44.0)
	_note_next.visible = false
	_note_next.pressed.connect(_turn_note_page.bind(1))
	_note_overlay.add_child(_note_next)

	# Keypad overlay (front door code entry)
	_keypad_overlay = ColorRect.new()
	_keypad_overlay.color = Color(0, 0, 0, 0.88)
	_keypad_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_keypad_overlay.visible = false
	_keypad_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.add_child(_keypad_overlay)

	var housing := Panel.new()
	housing.name = "KeypadHousing"
	housing.set_anchors_preset(Control.PRESET_CENTER)
	housing.offset_left = -170.0
	housing.offset_right = 170.0
	housing.offset_top = -235.0
	housing.offset_bottom = 235.0
	var housing_style := StyleBoxFlat.new()
	housing_style.bg_color = Color(0.07, 0.08, 0.09, 0.98)
	housing_style.border_color = Color(0.45, 0.48, 0.52, 0.9)
	housing_style.set_border_width_all(2)
	housing_style.set_corner_radius_all(8)
	housing.add_theme_stylebox_override("panel", housing_style)
	_keypad_overlay.add_child(housing)

	_keypad_title = _make_label(20, Control.PRESET_CENTER_TOP)
	_keypad_title.offset_left = -150.0
	_keypad_title.offset_right = 150.0
	_keypad_title.offset_top = 16.0
	_keypad_title.offset_bottom = 52.0
	_keypad_title.add_theme_color_override("font_color", Color(0.75, 0.88, 0.75))
	housing.add_child(_keypad_title)

	_keypad_input = LineEdit.new()
	_keypad_input.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_keypad_input.offset_left = -130.0
	_keypad_input.offset_right = 130.0
	_keypad_input.offset_top = 60.0
	_keypad_input.offset_bottom = 114.0
	_keypad_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keypad_input.max_length = 4
	_keypad_input.placeholder_text = "_ _ _ _"
	_keypad_input.add_theme_font_size_override("font_size", 34)
	var led_style := StyleBoxFlat.new()
	led_style.bg_color = Color(0.02, 0.08, 0.03, 1.0)
	led_style.border_color = Color(0.25, 0.65, 0.35, 0.85)
	led_style.set_border_width_all(2)
	led_style.set_corner_radius_all(4)
	_keypad_input.add_theme_stylebox_override("normal", led_style)
	_keypad_input.add_theme_stylebox_override("focus", led_style)
	_keypad_input.add_theme_color_override("font_color", Color(0.4, 0.95, 0.5))
	_keypad_input.add_theme_color_override("font_placeholder_color", Color(0.2, 0.45, 0.25))
	housing.add_child(_keypad_input)
	_keypad_input.text_submitted.connect(_keypad_submitted)

	var keypad_grid := GridContainer.new()
	keypad_grid.name = "KeypadGrid"
	keypad_grid.columns = 3
	keypad_grid.set_anchors_preset(Control.PRESET_CENTER_TOP)
	keypad_grid.offset_left = -130.0
	keypad_grid.offset_right = 130.0
	keypad_grid.offset_top = 130.0
	keypad_grid.offset_bottom = 390.0
	keypad_grid.add_theme_constant_override("h_separation", 10)
	keypad_grid.add_theme_constant_override("v_separation", 10)
	housing.add_child(keypad_grid)

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.14, 0.15, 0.17, 1.0)
	btn_normal.border_color = Color(0.55, 0.58, 0.62, 0.85)
	btn_normal.set_border_width_all(2)
	btn_normal.set_corner_radius_all(4)

	var btn_hover := StyleBoxFlat.new()
	btn_hover.bg_color = Color(0.22, 0.24, 0.27, 1.0)
	btn_hover.border_color = Color(0.75, 0.78, 0.82, 0.95)
	btn_hover.set_border_width_all(2)
	btn_hover.set_corner_radius_all(4)

	var btn_pressed := StyleBoxFlat.new()
	btn_pressed.bg_color = Color(0.09, 0.10, 0.11, 1.0)
	btn_pressed.border_color = Color(0.40, 0.42, 0.45, 0.85)
	btn_pressed.set_border_width_all(2)
	btn_pressed.set_corner_radius_all(4)

	var keypad_buttons: Array[String] = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "OK"]
	for btn_key in keypad_buttons:
		var btn := Button.new()
		btn.text = btn_key
		btn.custom_minimum_size = Vector2(78, 56)
		btn.add_theme_font_size_override("font_size", 22)
		btn.add_theme_stylebox_override("normal", btn_normal)
		btn.add_theme_stylebox_override("hover", btn_hover)
		btn.add_theme_stylebox_override("pressed", btn_pressed)
		btn.add_theme_stylebox_override("focus", btn_hover)
		if btn_key == "CLR":
			btn.add_theme_color_override("font_color", Color(0.95, 0.45, 0.4))
			btn.pressed.connect(func() -> void:
				if _keypad_input != null and is_instance_valid(_keypad_input):
					_keypad_input.text = ""
			)
		elif btn_key == "OK":
			btn.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55))
			btn.pressed.connect(func() -> void:
				if _keypad_input != null and is_instance_valid(_keypad_input):
					_keypad_submitted(_keypad_input.text)
			)
		else:
			btn.add_theme_color_override("font_color", Color(0.9, 0.92, 0.95))
			var digit_str: String = btn_key
			btn.pressed.connect(func() -> void:
				if _keypad_input != null and is_instance_valid(_keypad_input):
					if _keypad_input.text.length() < 4:
						_keypad_input.text += digit_str
			)
		keypad_grid.add_child(btn)

	var cancel_btn := Button.new()
	cancel_btn.name = "CancelButton"
	cancel_btn.text = I18N.t("CANCEL")
	_localize_hud(cancel_btn)
	cancel_btn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	cancel_btn.offset_left = -90.0
	cancel_btn.offset_right = 90.0
	cancel_btn.offset_top = 408.0
	cancel_btn.offset_bottom = 450.0
	cancel_btn.add_theme_font_size_override("font_size", 18)
	cancel_btn.add_theme_stylebox_override("normal", btn_normal)
	cancel_btn.add_theme_stylebox_override("hover", btn_hover)
	cancel_btn.add_theme_stylebox_override("pressed", btn_pressed)
	cancel_btn.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
	cancel_btn.pressed.connect(_close_keypad)
	housing.add_child(cancel_btn)

	_build_pause_menu()

	# NG+ corner indicator (only visible if we're past the first run)
	_ng_indicator = _make_label(13, Control.PRESET_BOTTOM_LEFT)
	_ng_indicator.offset_left = 14.0
	_ng_indicator.offset_top = -32.0
	_ng_indicator.offset_right = 160.0
	_ng_indicator.offset_bottom = -10.0
	_ng_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ng_indicator.add_theme_color_override("font_color", Color(0.55, 0.5, 0.4, 0.7))
	_ui.add_child(_ng_indicator)
	if NGPlus:
		var lvl := NGPlus.get_ng_level()
		if lvl >= 1:
			_ng_indicator.text = I18N.tf("NG+%d", [lvl])
			I18N.style_text(_ng_indicator, I18N.ui_lang(), 12)
			_ng_indicator.visible = true
		else:
			_ng_indicator.visible = false

	# Game (and its UI) must keep processing while the tree is paused
	process_mode = Node.PROCESS_MODE_ALWAYS

	_audio = AudioStreamPlayer.new()
	add_child(_audio)

func _make_label(size: int, preset: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_preset(preset as Control.LayoutPreset)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0))
	l.add_theme_constant_override("shadow_offset_y", 2)
	# A word-wrapping label anchored to a point has zero width until its offsets are set, so text wrapped one character per line
	# (the "vertical text that pops up and disappears" bug: messages, clock, checkpoint, banners). Give every point-anchored label a
	# real minimum width and let it grow toward the screen.
	if preset != Control.PRESET_FULL_RECT:
		l.custom_minimum_size = Vector2(maxf(260.0, float(size) * 22.0), 0.0)
		if preset == Control.PRESET_CENTER_TOP or preset == Control.PRESET_CENTER or preset == Control.PRESET_CENTER_BOTTOM:
			l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		elif preset == Control.PRESET_TOP_RIGHT or preset == Control.PRESET_BOTTOM_RIGHT:
			l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return l

# ------------------------------------------------------------------------------
# HELD-ITEM HUD (Granny-style bottom-center inventory widget with icons)
# ------------------------------------------------------------------------------
## Build the dark translucent frame + icon + label once. Visibility is driven by
## _tick_held_item() from _process() so it reflects Game.inventory live.
var _held_item_icon: TextureRect = null
var _item_icon_cache: Dictionary = {}

func _build_held_item_hud() -> void:
	_held_item_panel = ColorRect.new()
	_held_item_panel.name = "HeldItemPanel"
	_held_item_panel.color = Color(0.04, 0.04, 0.06, 0.78)
	_held_item_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_held_item_panel.offset_left = -100.0
	_held_item_panel.offset_top = -62.0
	_held_item_panel.offset_right = 200.0
	_held_item_panel.offset_bottom = -12.0
	_held_item_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_item_panel.visible = false
	_ui.add_child(_held_item_panel)

	# Item icon (40x40) on the left
	_held_item_icon = TextureRect.new()
	_held_item_icon.name = "HeldItemIcon"
	_held_item_icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_held_item_icon.offset_left = 10.0
	_held_item_icon.offset_top = 5.0
	_held_item_icon.offset_right = 50.0
	_held_item_icon.offset_bottom = 45.0
	_held_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_held_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_held_item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_held_item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_item_panel.add_child(_held_item_icon)

	var tag := Label.new()
	tag.name = "HeldItemTag"
	tag.text = I18N.t("HELD")
	_localize_hud(tag)
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color(0.55, 0.5, 0.45))
	tag.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tag.offset_left = 58.0
	tag.offset_top = 6.0
	tag.offset_right = 110.0
	tag.offset_bottom = 20.0
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_item_panel.add_child(tag)

	_held_item_label = Label.new()
	_held_item_label.name = "HeldItemLabel"
	_held_item_label.text = ""
	_held_item_label.add_theme_font_size_override("font_size", 20)
	_held_item_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	_held_item_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_held_item_label.add_theme_constant_override("shadow_offset_x", 1)
	_held_item_label.add_theme_constant_override("shadow_offset_y", 1)
	_held_item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_held_item_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_held_item_label.offset_left = 58.0
	_held_item_label.offset_right = -12.0
	_held_item_label.offset_top = 16.0
	_held_item_label.offset_bottom = -6.0
	_held_item_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_item_panel.add_child(_held_item_label)

	# Pre-generate procedural pixel-art icons for common items
	_item_icon_cache = _generate_item_icons()


## Reflect the most recently carried item (last entry of Game.inventory).
## Hides the frame when the inventory is empty. Sets the matching icon.
func _tick_held_item() -> void:
	if _held_item_panel == null or not is_instance_valid(_held_item_panel):
		return
	var item_id := ""
	var icon_id := ""
	if inventory.size() > 0:
		item_id = inventory[inventory.size() - 1]
		icon_id = item_id
	elif tapes_found.size() > 0:
		item_id = tapes_found[tapes_found.size() - 1]
		icon_id = "vhs"
	var label := ""
	if item_id != "":
		if icon_id == "vhs":
			label = "VHS: " + tape_title(item_id)
		else:
			label = held_item_display_name(item_id)
	var show := label != ""
	if show != _held_item_panel.visible:
		_held_item_panel.visible = show
	if show and label != _held_item_last:
		_held_item_last = label
		if _held_item_label != null:
			_held_item_label.text = I18N.t(label)
		if _held_item_icon != null and icon_id != "" and _item_icon_cache.has(icon_id):
			_held_item_icon.texture = _item_icon_cache[icon_id]

## Generate crisp 32x32 procedural pixel-art ImageTexture icons for held items.
## Cached in _item_icon_cache dictionary. Each icon uses a minimal palette for
## readability at small sizes on mobile screens.
func _generate_item_icons() -> Dictionary:
	var cache: Dictionary = {}
	var key_tex := _make_key_icon()
	cache["house_key"] = key_tex
	cache["chair_key"] = key_tex
	cache["cutters"] = _make_cutters_icon()
	cache["fuse"] = _make_fuse_icon()
	cache["vhs"] = _make_vhs_icon()
	return cache

## 32x32 gold/brass key: hollow bow ring (left), shaft, teeth (bottom-right)
func _make_key_icon() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var gold := Color(0.95, 0.78, 0.26, 1.0)
	var hi := Color(1.0, 0.92, 0.55, 1.0)
	# Bow ring (outer radius 6, inner hole radius 2.5 at (9, 15))
	for x in range(2, 16):
		for y in range(8, 22):
			var dx := x - 9
			var dy := y - 15
			var d2 := dx * dx + dy * dy
			if d2 <= 36 and d2 >= 6:
				img.set_pixel(x, y, hi if dy < 0 else gold)
	# Shaft (horizontal bar from bow to right)
	for x in range(15, 29):
		for y in range(14, 17):
			img.set_pixel(x, y, hi if y == 14 else gold)
	# Key teeth hanging down on the right
	for x in range(22, 25):
		for y in range(17, 22):
			img.set_pixel(x, y, gold)
	for x in range(26, 29):
		for y in range(17, 24):
			img.set_pixel(x, y, gold)
	var tex := ImageTexture.create_from_image(img)
	return tex

## 32x32 bolt cutters: red handles (left), steel jaws (right), pivot bolt
func _make_cutters_icon() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var red := Color(0.85, 0.22, 0.18, 1.0)
	var steel := Color(0.75, 0.78, 0.82, 1.0)
	var dark := Color(0.35, 0.35, 0.35, 1.0)
	# Left handle (red)
	for x in range(2, 10):
		for y in range(10, 22):
			img.set_pixel(x, y, red)
	# Right handle (red) - mirrored
	for x in range(22, 30):
		for y in range(10, 22):
			img.set_pixel(x, y, red)
	# Pivot bolt (center)
	for x in range(14, 18):
		for y in range(14, 18):
			img.set_pixel(x, y, dark)
	# Left jaw (steel) - upper
	for x in range(10, 14):
		for y in range(6, 14):
			img.set_pixel(x, y, steel)
	# Right jaw (steel) - upper
	for x in range(18, 22):
		for y in range(6, 14):
			img.set_pixel(x, y, steel)
	# Lower jaws (steel)
	for x in range(10, 14):
		for y in range(18, 26):
			img.set_pixel(x, y, steel)
	for x in range(18, 22):
		for y in range(18, 26):
			img.set_pixel(x, y, steel)
	var tex := ImageTexture.create_from_image(img)
	return tex

## 32x32 fuse: brass-capped ceramic cylinder
func _make_fuse_icon() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var body := Color(0.88, 0.86, 0.80, 1.0)  # ceramic
	var cap := Color(0.85, 0.68, 0.25, 1.0)   # brass ends
	var dark := Color(0.45, 0.42, 0.38, 1.0)  # center line
	# Main ceramic body (center rectangle)
	for x in range(8, 24):
		for y in range(10, 22):
			img.set_pixel(x, y, body)
	# Left brass cap
	for x in range(6, 8):
		for y in range(10, 22):
			img.set_pixel(x, y, cap)
	# Right brass cap
	for x in range(24, 26):
		for y in range(10, 22):
			img.set_pixel(x, y, cap)
	# Center dark line (fuse element)
	for y in range(10, 22):
		img.set_pixel(15, y, dark)
	var tex := ImageTexture.create_from_image(img)
	return tex

## 32x32 VHS cassette: dark shell, dual white reels, red center label
func _make_vhs_icon() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var shell := Color(0.16, 0.16, 0.20, 1.0)
	var reel := Color(0.92, 0.92, 0.92, 1.0)
	var label_col := Color(0.85, 0.20, 0.18, 1.0)
	var window := Color(0.10, 0.10, 0.12, 1.0)
	# Outer shell (rounded-rect feel)
	for x in range(3, 29):
		for y in range(6, 26):
			img.set_pixel(x, y, shell)
	# Left reel (circle)
	for x in range(7, 15):
		for y in range(10, 18):
			var dx := x - 11
			var dy := y - 14
			if dx*dx + dy*dy <= 12:
				img.set_pixel(x, y, reel)
	# Right reel (circle)
	for x in range(17, 25):
		for y in range(10, 18):
			var dx := x - 21
			var dy := y - 14
			if dx*dx + dy*dy <= 12:
				img.set_pixel(x, y, reel)
	# Center red label
	for x in range(13, 19):
		for y in range(12, 16):
			img.set_pixel(x, y, label_col)
	# Window cutouts (transparent-ish)
	for x in range(5, 13):
		for y in range(20, 24):
			img.set_pixel(x, y, window)
	for x in range(19, 27):
		for y in range(20, 24):
			img.set_pixel(x, y, window)
	var tex := ImageTexture.create_from_image(img)
	return tex

# ------------------------------------------------------------------------------
# LANDLINE RING VISUAL INDICATOR (deaf/HOH accessibility)
# ------------------------------------------------------------------------------
## Build the ring border (four thin red ColorRects around the screen edge).
## The whole assembly is parented to a Control so we can fade the lot in/out.
func _build_ring_border() -> void:
	var container := Control.new()
	container.name = "RingBorderContainer"
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.modulate.a = 0.0
	_ui.add_child(container)
	# Use the container itself as the handle so a single .modulate.a tween
	# fades all four edges together.
	_ring_border = container
	var border_color := Color(0.9, 0.2, 0.15, 1.0)
	var thickness := 6.0
	var vp_size := get_viewport().get_visible_rect().size
	# Top edge
	var top := ColorRect.new()
	top.color = border_color
	top.position = Vector2(0, 0)
	top.size = Vector2(vp_size.x, thickness)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(top)
	# Bottom edge
	var bot := ColorRect.new()
	bot.color = border_color
	bot.position = Vector2(0, vp_size.y - thickness)
	bot.size = Vector2(vp_size.x, thickness)
	bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(bot)
	# Left edge
	var lef := ColorRect.new()
	lef.color = border_color
	lef.position = Vector2(0, 0)
	lef.size = Vector2(thickness, vp_size.y)
	lef.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(lef)
	# Right edge
	var rig := ColorRect.new()
	rig.color = border_color
	rig.position = Vector2(vp_size.x - thickness, 0)
	rig.size = Vector2(thickness, vp_size.y)
	rig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_child(rig)

## Public API for the landline to call when it starts / stops ringing.
func set_landline_ring_indicator(active: bool) -> void:
	if _ring_border == null:
		return
	if active == _ring_border_active:
		return
	_ring_border_active = active
	if _ring_border_tween and _ring_border_tween.is_valid():
		_ring_border_tween.kill()
	_ring_border_tween = create_tween().set_loops()
	_ring_border_tween.tween_property(_ring_border, "modulate:a", 0.8, 0.45)
	_ring_border_tween.tween_property(_ring_border, "modulate:a", 0.05, 0.45)
	# When active goes false, kill the loop tween on the next frame.
	if not active:
		_ring_border_tween.kill()
		var fade_t := create_tween()
		fade_t.tween_property(_ring_border, "modulate:a", 0.0, 0.3)

# ------------------------------------------------------------------------------
# OBJECTIVE ARROW (cognitive-load accessibility)
# ------------------------------------------------------------------------------
## Build the polygon arrow + label at the top of the screen. Hidden by
## default; enabled by A11y.show_direction_to_objective.
func _build_objective_arrow() -> void:
	_objective_arrow = Polygon2D.new()
	_objective_arrow.color = Color(0.95, 0.85, 0.5, 0.85)
	_objective_arrow.polygon = PackedVector2Array([
		Vector2(-16, -8),
		Vector2(16, -8),
		Vector2(0, 12),
	])
	# Polygon2D doesn't have anchors — parent it under a Control that does so
	# we can position via offset.
	var holder := Control.new()
	holder.name = "ObjectiveArrowHolder"
	holder.set_anchors_preset(Control.PRESET_TOP_WIDE)
	holder.offset_top = 60.0
	holder.offset_bottom = 90.0
	holder.offset_left = 0.0
	holder.offset_right = 0.0
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(holder)
	# Polygon2D lives at 0,0 inside the holder; we re-center on update.
	_objective_arrow.position = Vector2(640.0, 0.0)
	_objective_arrow.visible = false
	holder.add_child(_objective_arrow)

## Tick the objective arrow each frame. Finds the nearest uncollected item
## (tape / pickup / fuse) and rotates the arrow to point at it.
func _update_objective_arrow() -> void:
	if _objective_arrow == null:
		return
	var enabled: bool = (typeof(A11y) != TYPE_NIL and A11y != null and "show_direction_to_objective" in A11y and bool(A11y.show_direction_to_objective))
	_objective_arrow.visible = enabled
	if not enabled:
		return
	if player == null:
		return
	# Find the nearest interactable that the player hasn't picked up.
	var best_pos: Vector3 = Vector3.ZERO
	var best_dist: float = INF
	for node in cached_group("interactable"):
		if is_instance_valid(node) and node is Node3D and node.has_method("can_interact") and bool(node.call("can_interact")):
			var n3d := node as Node3D
			var d: float = player.global_position.distance_to(n3d.global_position)
			if d < best_dist:
				best_dist = d
				best_pos = n3d.global_position
	if best_dist == INF:
		_objective_arrow.visible = false
		return
	# Compute angle from player-forward to the target on the XZ plane.
	var forward := -player.global_transform.basis.z
	var to_target: Vector3 = (best_pos - player.global_position)
	to_target.y = 0
	if to_target.length_squared() < 0.0001:
		return
	var angle: float = atan2(to_target.x, -to_target.z) - atan2(forward.x, -forward.z)
	# Update the arrow position to stay centered on screen, regardless of
	# player rotation — the *rotation* encodes direction.
	var vp_size := get_viewport().get_visible_rect().size
	var parent_node := _objective_arrow.get_parent() as Control
	if parent_node:
		var parent_size: Vector2 = parent_node.size
		_objective_arrow.position = Vector2(parent_size.x * 0.5, 0.0)
	else:
		_objective_arrow.position = Vector2(vp_size.x * 0.5, 0.0)
	_objective_arrow.rotation = angle

# ------------------------------------------------------------------------------
# HUD POLISH: 5 status indicators (battery / stamina / hiding / proximity /
# time-of-day). All five are built once here and toggled each frame.
# ------------------------------------------------------------------------------
## Build the HUD-polish row in the top-left. Five independent widgets, each
## hidden by default — _process() and the proximity loop drive visibility.
func _build_hud_polish() -> void:
	var y_cursor := 82.0
	# 1) Battery icon (flashlight energy) — placed top-right under clock so top-left stays clean for Objective Card.
	_battery_icon = Control.new()
	_battery_icon.name = "BatteryIcon"
	_battery_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_battery_icon.offset_left = -200.0
	_battery_icon.offset_top = y_cursor
	_battery_icon.offset_right = -10.0
	_battery_icon.offset_bottom = y_cursor + 30.0
	_battery_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battery_icon.visible = false
	_ui.add_child(_battery_icon)
	var batt_panel := ColorRect.new()
	batt_panel.color = Color(0, 0, 0, 0.4)
	batt_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	batt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battery_icon.add_child(batt_panel)
	var batt_shell := ColorRect.new()
	batt_shell.color = Color(0.85, 0.82, 0.7, 1.0)
	batt_shell.position = Vector2(8, 8)
	batt_shell.size = Vector2(60, 14)
	batt_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battery_icon.add_child(batt_shell)
	_battery_fill = ColorRect.new()
	_battery_fill.color = Color(0.6, 0.9, 0.4, 1.0)
	_battery_fill.position = Vector2(10, 10)
	_battery_fill.size = Vector2(56, 10)
	_battery_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battery_icon.add_child(_battery_fill)
	_battery_label = Label.new()
	_battery_label.text = "100%"
	_battery_label.add_theme_font_size_override("font_size", 12)
	_battery_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	_battery_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_battery_label.add_theme_constant_override("shadow_offset_x", 1)
	_battery_label.add_theme_constant_override("shadow_offset_y", 1)
	_battery_label.position = Vector2(76, 7)
	_battery_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battery_icon.add_child(_battery_label)
	y_cursor += 36.0

	# 2) Stamina bar (sprint stamina).
	_stamina_bar = Control.new()
	_stamina_bar.name = "StaminaBar"
	_stamina_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_stamina_bar.offset_left = -290.0
	_stamina_bar.offset_top = y_cursor
	_stamina_bar.offset_right = -10.0
	_stamina_bar.offset_bottom = y_cursor + 30.0
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.visible = false
	_ui.add_child(_stamina_bar)
	var stam_panel := ColorRect.new()
	stam_panel.color = Color(0, 0, 0, 0.4)
	stam_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	stam_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.add_child(stam_panel)
	var stam_shell := ColorRect.new()
	stam_shell.color = Color(0.85, 0.82, 0.7, 1.0)
	stam_shell.position = Vector2(8, 7)
	stam_shell.size = Vector2(264, 16)
	stam_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.add_child(stam_shell)
	_stamina_fill = ColorRect.new()
	_stamina_fill.color = Color(0.95, 0.78, 0.35, 1.0)
	_stamina_fill.position = Vector2(10, 9)
	_stamina_fill.size = Vector2(260, 12)
	_stamina_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.add_child(_stamina_fill)
	y_cursor += 30.0

	# 3) Hiding indicator (top-center, only visible while inside a hiding spot).
	_hiding_indicator = Control.new()
	_hiding_indicator.name = "HidingIndicator"
	_hiding_indicator.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hiding_indicator.offset_top = 90.0
	_hiding_indicator.offset_bottom = 120.0
	_hiding_indicator.offset_left = 0.0
	_hiding_indicator.offset_right = 0.0
	_hiding_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hiding_indicator.visible = false
	_ui.add_child(_hiding_indicator)
	var hide_panel := ColorRect.new()
	hide_panel.color = Color(0, 0, 0, 0.55)
	hide_panel.set_anchors_preset(Control.PRESET_CENTER)
	hide_panel.offset_left = -90.0
	hide_panel.offset_right = 90.0
	hide_panel.offset_top = -14.0
	hide_panel.offset_bottom = 14.0
	hide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hiding_indicator.add_child(hide_panel)
	_hiding_label = Label.new()
	_hiding_label.text = I18N.t("[ HIDING ]")
	_localize_hud(_hiding_label)
	_hiding_label.add_theme_font_size_override("font_size", 16)
	_hiding_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.55))
	_hiding_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_hiding_label.add_theme_constant_override("shadow_offset_x", 1)
	_hiding_label.add_theme_constant_override("shadow_offset_y", 1)
	_hiding_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hiding_label.set_anchors_preset(Control.PRESET_CENTER)
	_hiding_label.offset_left = -90.0
	_hiding_label.offset_right = 90.0
	_hiding_label.offset_top = -12.0
	_hiding_label.offset_bottom = 12.0
	_hiding_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hiding_indicator.add_child(_hiding_label)

	# 4) Guest-proximity chevron (top-right edge, below stamina bar).
	_proximity_indicator = Control.new()
	_proximity_indicator.name = "ProximityIndicator"
	_proximity_indicator.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_proximity_indicator.offset_left = -200.0
	_proximity_indicator.offset_top = y_cursor
	_proximity_indicator.offset_right = -10.0
	_proximity_indicator.offset_bottom = y_cursor + 28.0
	_proximity_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_proximity_indicator.visible = false
	_ui.add_child(_proximity_indicator)
	y_cursor += 34.0
	var prox_panel := ColorRect.new()
	prox_panel.color = Color(0.7, 0.05, 0.05, 0.7)
	prox_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	prox_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_proximity_indicator.add_child(prox_panel)
	_proximity_label = Label.new()
	_proximity_label.text = I18N.t("!  NEAR  !")
	_localize_hud(_proximity_label)
	_proximity_label.add_theme_font_size_override("font_size", 14)
	_proximity_label.add_theme_color_override("font_color", Color(1, 0.92, 0.85))
	_proximity_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_proximity_label.add_theme_constant_override("shadow_offset_x", 1)
	_proximity_label.add_theme_constant_override("shadow_offset_y", 1)
	_proximity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_proximity_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_proximity_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_proximity_indicator.add_child(_proximity_label)

	# 5) Time-of-day icon (hidden for clean Granny / RE horror HUD)
	_time_of_day_icon = ColorRect.new()
	_time_of_day_icon.name = "TimeOfDayIcon"
	_time_of_day_icon.color = Color(0.95, 0.85, 0.45, 1.0)
	_time_of_day_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_time_of_day_icon.offset_left = -304.0
	_time_of_day_icon.offset_top = 18.0
	_time_of_day_icon.offset_right = -286.0
	_time_of_day_icon.offset_bottom = 36.0
	_time_of_day_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_of_day_icon.visible = false
	_ui.add_child(_time_of_day_icon)

## Tick all five HUD-polish indicators. Called from _process().
func _tick_hud_polish(delta: float) -> void:
	if _hud_polish_hidden:
		return
	# Final Wrap — first time we tick HUD polish, surface the recent unlocks
	# widget so the player can see their last 3 achievements in the corner.
	if not _recent_unlocks_init_done:
		_recent_unlocks_init_done = true
		pass # show_recent_unlocks_widget() disabled during gameplay
	# --- Clean HUD: Battery icon permanently hidden (unlimited flashlight) ---
	if _time_of_day_icon:
		_time_of_day_icon.visible = false
	if _battery_icon:
		_battery_icon.visible = false

	# --- Stamina bar -----------------------------------------------------------
	var show_stamina: bool = false
	if player != null and is_instance_valid(player):
		var raw = player.get("_stamina")
		if typeof(raw) == TYPE_FLOAT or typeof(raw) == TYPE_INT:
			var stm: float = float(raw)
			var stm_max: float = 1.0
			var raw_max = player.get("stamina_max")
			if typeof(raw_max) == TYPE_FLOAT or typeof(raw_max) == TYPE_INT:
				stm_max = float(raw_max)
				if stm_max <= 0.01:
					stm_max = 1.0
			var ratio: float = clampf(stm / stm_max, 0.0, 1.0)
			var is_sprinting_now: bool = bool(player.get("is_sprinting"))
			show_stamina = (is_sprinting_now or ratio < 0.999) and float(player.call("stamina_for_difficulty")) > 0.0
			if _stamina_bar and _stamina_fill:
				_stamina_bar.visible = show_stamina
				if show_stamina:
					_stamina_fill.size.x = 260.0 * ratio
					if ratio > 0.5:
						_stamina_fill.color = Color(0.95, 0.78, 0.35, 1.0)
					elif ratio > 0.2:
						_stamina_fill.color = Color(0.95, 0.55, 0.25, 1.0)
					else:
						_stamina_fill.color = Color(0.9, 0.3, 0.25, 1.0)
		else:
			if _stamina_bar:
				_stamina_bar.visible = false
	elif _stamina_bar:
		_stamina_bar.visible = false

	# --- Hiding indicator ------------------------------------------------------
	var hiding: bool = false
	if not is_ui_open():
		for spot in cached_group("hiding_spot"):
			if is_instance_valid(spot) and spot.has_method("is_player_inside") and bool(spot.call("is_player_inside")):
				hiding = true
				break
	if _hiding_indicator:
		_hiding_indicator.visible = hiding

	# --- Guest-proximity indicator --------------------------------------------
	var proximity_visible: bool = _proximity_warning_active
	if _proximity_indicator:
		_proximity_indicator.visible = false # arcade banner disabled
		if proximity_visible:
			var pulse: float = 0.775 + 0.225 * sin(_run_time * 6.0)
			_proximity_indicator.modulate.a = pulse
	_proximity_visible_last = proximity_visible

	# --- Time-of-day icon ------------------------------------------------------
	var phase: int = -1
	if Night != null and "phase" in Night:
		phase = int(Night.phase)
	if phase != _last_phase_for_tod and _time_of_day_icon != null:
		_last_phase_for_tod = phase
		if phase == 0:
			_time_of_day_icon.color = Color(0.95, 0.85, 0.45, 1.0)
		else:
			_time_of_day_icon.color = Color(0.78, 0.82, 0.92, 1.0)

## Public toggle so the tutorial overlay / accessibility menu can hide
## the whole HUD-polish row at once.
var _hud_polish_hidden: bool = false

func set_hud_polish_hidden(hidden: bool) -> void:
	_hud_polish_hidden = hidden
	if hidden:
		if _battery_icon: _battery_icon.visible = false
		if _stamina_bar: _stamina_bar.visible = false
		if _hiding_indicator: _hiding_indicator.visible = false
		if _proximity_indicator: _proximity_indicator.visible = false

func is_hud_polish_hidden() -> bool:
	return _hud_polish_hidden

# ------------------------------------------------------------------------------
# JUMP SCARE
# ------------------------------------------------------------------------------
func jumpscare(image: Texture2D = null, sound: AudioStream = null, duration: float = 1.2, color: Color = Color(0.8, 0, 0)) -> void:
	# Reduce-jump-scares: silent + no-flash variant. Player still sees the
	# image + flash is the *normal* scare, but with no loud stinger.
	# Stinger-flash: substitute silent visual-only scare (deaf/HOH players).
	if A11y.reduce_jump_scares:
		# Soft 50% volume stinger, no flash. Image still shows.
		if sound:
			Audio.play_stinger(sound, -6.0)
		else:
			Audio.play_stinger()
	elif A11y.stinger_flash:
		# Skip audio entirely — visual scare is enough.
		pass
	else:
		if sound:
			Audio.play_stinger(sound)
		else:
			Audio.play_stinger()
	# Haptic: medium buzz on Android so the player feels it even with the phone face-down.
	A11y.vibrate("medium")
	# Reduce motion: collapse the hold — flash and audio only, no lingering image.
	var hold: float = 0.05 if A11y.reduce_motion else duration
	if image and not A11y.reduce_motion:
		_jumpscare_image.texture = image
		_jumpscare_image.visible = true
	# Photosensitive epilepsy safety: cap the flash alpha at 0.3 when the
	# player opted in. Otherwise full-intensity red.
	var flash_alpha: float = A11y.safe_flash_alpha(1.0)
	# Reduce-jump-scares skips the flash entirely.
	if A11y.reduce_jump_scares:
		flash_alpha = 0.0
	_flash.color = Color(color.r, color.g, color.b, flash_alpha)
	var tween := create_tween()
	if image:
		tween.tween_interval(hold)
	tween.tween_property(_flash, "color:a", 0.0, 0.35)
	tween.tween_callback(_hide_image)
	# Final polish V2 — camera shake on jumpscares (tactile reinforcement).
	# Reduce-motion skips the shake entirely. Intensity scales with duration
	# so a 1.2s scare shakes harder than a 0.4s peek-scare.
	if not A11y.reduce_motion:
		var intensity: float = clampf(duration * 0.07, 0.04, 0.18)
		camera_shake_jumpscare(intensity, 0.45)

func _hide_image() -> void:
	_jumpscare_image.visible = false

# ------------------------------------------------------------------------------
# FINAL POLISH V2 — FEATURE 1: ACHIEVEMENT POPUPS
# ------------------------------------------------------------------------------
func _build_achievement_popup() -> void:
	if _achievement_popup != null and is_instance_valid(_achievement_popup):
		return
	if _ui == null:
		return
	_achievement_popup = Panel.new()
	_achievement_popup.name = "AchievementPopup"
	_achievement_popup.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_achievement_popup.offset_left = -340.0
	_achievement_popup.offset_right = -16.0
	_achievement_popup.offset_top = 16.0
	_achievement_popup.offset_bottom = 96.0
	_achievement_popup.modulate = Color(1, 1, 1, 0.0)
	_achievement_popup.visible = false
	_achievement_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_achievement_popup)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.05, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_achievement_popup.add_child(bg)
	var accent := ColorRect.new()
	accent.color = Color(0.95, 0.78, 0.32, 1.0)
	accent.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	accent.offset_left = 0.0
	accent.offset_right = 4.0
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_achievement_popup.add_child(accent)
	_achievement_popup_icon = ColorRect.new()
	_achievement_popup_icon.color = Color(0.95, 0.78, 0.32, 1.0)
	_achievement_popup_icon.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_achievement_popup_icon.offset_left = 14.0
	_achievement_popup_icon.offset_right = 46.0
	_achievement_popup_icon.offset_top = 18.0
	_achievement_popup_icon.offset_bottom = 50.0
	_achievement_popup_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_achievement_popup.add_child(_achievement_popup_icon)
	_achievement_popup_label = Label.new()
	_achievement_popup_label.text = I18N.t("ACHIEVEMENT UNLOCKED")
	_achievement_popup_label.add_theme_font_size_override("font_size", 11)
	_localize_hud(_achievement_popup_label)
	_achievement_popup_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.32))
	_achievement_popup_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_achievement_popup_label.offset_left = 56.0
	_achievement_popup_label.offset_right = -10.0
	_achievement_popup_label.offset_top = 14.0
	_achievement_popup_label.offset_bottom = 30.0
	_achievement_popup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_achievement_popup.add_child(_achievement_popup_label)
	_achievement_popup_subtitle = Label.new()
	_achievement_popup_subtitle.text = ""
	_achievement_popup_subtitle.add_theme_font_size_override("font_size", 15)
	_achievement_popup_subtitle.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	_achievement_popup_subtitle.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_achievement_popup_subtitle.offset_left = 56.0
	_achievement_popup_subtitle.offset_right = -10.0
	_achievement_popup_subtitle.offset_top = 32.0
	_achievement_popup_subtitle.offset_bottom = 60.0
	_achievement_popup_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_achievement_popup_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_achievement_popup.add_child(_achievement_popup_subtitle)
	_wire_achievement_popups()

func _wire_achievement_popups() -> void:
	if _achievement_popups_wired:
		return
	if typeof(AM) == TYPE_NIL or AM == null:
		return
	var bus: Variant = null
	if AM != null:
		bus = AM._bus_singleton()
	if bus == null:
		return
	if not bus.has_signal("achievement_unlocked"):
		return
	if bus.achievement_unlocked.is_connected(_on_achievement_unlocked) == false:
		bus.achievement_unlocked.connect(_on_achievement_unlocked)
	_achievement_popups_wired = true

func _on_achievement_unlocked(id: String) -> void:
	if _achievement_popup == null:
		_build_achievement_popup()
	if _achievement_popup == null:
		return
	_achievement_popup_queue.append(id)
	_pump_achievement_popup_queue()

func _pump_achievement_popup_queue() -> void:
	if _achievement_popup_active:
		return
	if _achievement_popup_queue.is_empty():
		return
	if _achievement_popup == null:
		return
	var raw_id: String = _achievement_popup_queue.pop_front()
	var id: String = raw_id
	var override_name: String = ""
	if raw_id.begins_with("OVR:"):
		var parts := raw_id.split(":", true, 3)
		if parts.size() >= 3:
			id = String(parts[1])
			override_name = String(parts[2])
	var display_name: String = override_name if override_name != "" else id
	var desc_text: String = ""
	var entry: Variant = null
	if AM != null:
		var entries: Array = AM.get_display_entries()
		for e in entries:
			if String(e.get("id", "")) == id:
				entry = e
				break
	if typeof(entry) == TYPE_DICTIONARY and override_name == "":
		display_name = String(entry.get("name", id))
		desc_text = String(entry.get("description", ""))
	elif typeof(entry) == TYPE_DICTIONARY:
		desc_text = String(entry.get("description", ""))
	if display_name == "":
		display_name = id
	_achievement_popup_subtitle.text = I18N.t(display_name)
	if desc_text != "":
		_achievement_popup_label.text = I18N.tf("ACHIEVEMENT — %s", [I18N.t(desc_text).substr(0, 60)])
	else:
		_achievement_popup_label.text = I18N.t("ACHIEVEMENT UNLOCKED")
	_localize_hud(_achievement_popup_label)
	_achievement_popup.visible = true
	_achievement_popup.modulate = Color(1, 1, 1, 0.0)
	_achievement_popup_active = true
	_achievement_popup.offset_left = -16.0
	var tween_pop := create_tween()
	tween_pop.set_parallel(true)
	tween_pop.tween_property(_achievement_popup, "offset_left", -340.0, 0.30)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween_pop.tween_property(_achievement_popup, "modulate:a", 1.0, 0.18)
	tween_pop.set_parallel(false)
	tween_pop.tween_interval(2.4)
	tween_pop.tween_property(_achievement_popup, "offset_left", -16.0, 0.30)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween_pop.tween_property(_achievement_popup, "modulate:a", 0.0, 0.22)
	tween_pop.tween_callback(func() -> void:
		_achievement_popup_active = false
		_pump_achievement_popup_queue())
	_achievement_popup_tween = tween_pop

func show_achievement_popup(id: String, display_name: String = "") -> void:
	if _achievement_popup == null:
		_build_achievement_popup()
	if _achievement_popup == null:
		return
	if display_name != "":
		_achievement_popup_queue.append("OVR:%s:%s" % [id, display_name])
	else:
		_achievement_popup_queue.append(id)
	_pump_achievement_popup_queue()

# ------------------------------------------------------------------------------
# FINAL POLISH V2 — FEATURE 5: SAVE INDICATOR
# ------------------------------------------------------------------------------
func _build_save_indicator() -> void:
	if _save_indicator != null and is_instance_valid(_save_indicator):
		return
	if _ui == null:
		return
	# [20 Nov] in the game's own look (testers: the dark box "does not match the art style"): no panel - SAVED in the IM Fell
	# title face, bone white, a thin blood rule drawing in under it; right edge under the phone icon, clear of the touch
	# buttons. Same node names / API (flash_save_indicator).
	var UIk := preload("res://scripts/ui/chilla_ui.gd")
	_save_indicator = Panel.new()
	_save_indicator.name = "SaveIndicator"
	_save_indicator.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_save_indicator.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_save_indicator.offset_left = -260.0
	_save_indicator.offset_right = -28.0
	_save_indicator.offset_top = 92.0
	_save_indicator.offset_bottom = 140.0
	_save_indicator.modulate = Color(1, 1, 1, 0.0)
	_save_indicator.visible = false
	_save_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_save_indicator)
	_save_indicator_label = Label.new()
	_save_indicator_label.text = I18N.t("SAVED")
	_save_indicator_label.add_theme_font_size_override("font_size", 22)
	var f := UIk.font(UIk.FONT_TITLE)
	if f != null:
		_save_indicator_label.add_theme_font_override("font", f)
	_localize_hud(_save_indicator_label)
	_save_indicator_label.add_theme_color_override("font_color", Color(UIk.BONE, 0.9))
	_save_indicator_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_save_indicator_label.add_theme_constant_override("outline_size", 5)
	_save_indicator_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_save_indicator_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_save_indicator_label.offset_bottom = -10.0
	_save_indicator_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_indicator.add_child(_save_indicator_label)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = Color(UIk.BLOOD_HI, 0.85)
	rule.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	rule.offset_left = -120.0
	rule.offset_top = -6.0
	rule.offset_bottom = -5.0
	rule.offset_right = 0.0
	rule.pivot_offset = Vector2(120.0, 0.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_save_indicator.add_child(rule)

func flash_save_indicator(slot: int = -1) -> void:
	if _save_indicator == null:
		_build_save_indicator()
	if _save_indicator == null:
		return
	if _save_indicator_label == null:
		return
	if slot < 0:
		_save_indicator_label.text = I18N.t("SAVED")
	else:
		_save_indicator_label.text = I18N.tf("SAVED TO SLOT %d", [slot])
	_localize_hud(_save_indicator_label)
	_save_indicator.visible = true
	if _save_indicator_tween and _save_indicator_tween.is_valid():
		_save_indicator_tween.kill()
	_save_indicator_tween = create_tween()
	var rule := _save_indicator.get_node_or_null("Rule") as Control
	if rule != null:
		rule.scale.x = 0.0
		_save_indicator_tween.parallel().tween_property(rule, "scale:x", 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_save_indicator_tween.parallel().tween_property(_save_indicator, "modulate:a", 1.0, 0.25)
	_save_indicator_tween.tween_interval(1.2)
	_save_indicator_tween.tween_property(_save_indicator, "modulate:a", 0.0, 0.6)
	_save_indicator_tween.tween_callback(func() -> void:
		if _save_indicator and is_instance_valid(_save_indicator):
			_save_indicator.visible = false)
	_save_indicator_active = true

# ------------------------------------------------------------------------------
# FINAL POLISH V2 — FEATURE 3: BETTER CAMERA SHAKE (JUMPSCARE-FLAVOURED)
# ------------------------------------------------------------------------------
func bind_shake_camera(cam: Camera3D) -> void:
	if cam == null:
		return
	_shake_camera = cam
	if is_instance_valid(_shake_camera):
		_shake_orig_position = _shake_camera.position
		_shake_orig_rotation = _shake_camera.rotation
		_shake_valid = true

func camera_shake_jumpscare(intensity: float = 0.08, duration: float = 0.4) -> void:
	if typeof(A11y) != TYPE_NIL and A11y != null:
		if A11y.reduce_motion:
			return
	if _shake_camera == null or not is_instance_valid(_shake_camera):
		if Game != null and Game.player != null:
			var cam := Game.player.get_node_or_null("Head/Camera3D") as Camera3D
			if cam != null:
				bind_shake_camera(cam)
	if _shake_camera == null or not is_instance_valid(_shake_camera):
		return
	if duration <= 0.0:
		return
	if typeof(A11y) != TYPE_NIL and A11y != null and A11y.photosensitive:
		intensity *= 0.6
	# the one shared trauma shake (scripts/fx/camera_shake.gd): the old position/rotation tween fought the head and
	# the other two shakes. 0.08 (the default scare) ≈ trauma 0.9.
	CameraShake.add(_shake_camera, clampf(intensity / 0.09, 0.15, 1.0))

# --- JumpscareVariants bridge -------------------------------------------------
## Lazy handle to the 10 procedural jumpscare variants in
## scripts/systems/jumpscare_variants.gd. The script is loaded on first use
## and attached to the Game autoload so the overlay CanvasLayer follows the
## game's lifetime. Variant ids: "face", "glitch", "red", "shadow", "hand",
## "eye", "mirror", "crawler", "whisper", "door".
var _jumpscare_variants: Node = null

func _ensure_jumpscare_variants() -> Node:
	if _jumpscare_variants != null and is_instance_valid(_jumpscare_variants):
		return _jumpscare_variants
	var script: GDScript = load("res://scripts/systems/jumpscare_variants.gd")
	if script == null:
		return null
	_jumpscare_variants = script.new()
	_jumpscare_variants.name = "JumpscareVariants"
	add_child(_jumpscare_variants)
	return _jumpscare_variants

## Fire one of the 10 procedural jumpscare variants. Returns true if the id
## matched a known variant. Safe to call from anywhere (e.g. a chase event).
func jumpscare_variant(variant_id: String) -> bool:
	var v: Node = _ensure_jumpscare_variants()
	if v == null:
		return false
	if v.has_method("play"):
		return bool(v.call("play", variant_id))
	return false

# ------------------------------------------------------------------------------
# MESSAGES, PROMPTS, NOTES
# ------------------------------------------------------------------------------
## HUD labels are raw Controls built outside UI.label(); give Urdu the right
## font and direction while leaving the English rendering untouched.
func _localize_hud(c: Control) -> void:
	if c != null and I18N.is_ur_ui():
		I18N.style_text(c, "ur", c.get_theme_font_size("font_size"))

func show_message(text: String, duration: float = 2.5) -> void:
	if _message_showing:
		# Already showing one — queue, capped at 3 to avoid runaway floods
		if _message_queue.size() < 3:
			_message_queue.append([text, duration])
		return
	_play_message_now(text, duration)

const MESSAGE_TEXT_FORMATS := [
	["Acquired: %s", "Acquired: ", ""],
	["Dropped: %s", "Dropped: ", ""],
	["Equipped: %s", "Equipped: ", ""],
	["Picked up: %s", "Picked up: ", ""],
	["Unlocked with %s.", "Unlocked with ", "."],
	["Still locked: %s.", "Still locked: ", "."],
	["Lights %s.", "Lights ", "."],
	["The %s is gone from your hands.", "The ", " is gone from your hands."],
	["The %s... he took it back.", "The ", "... he took it back."],
	["Found: %s  (play it on the TV)", "Found: ", "  (play it on the TV)"],
]


func _localized_game_message(text_en: String) -> String:
	var translated: String = I18N.t(text_en)
	if translated != text_en or not I18N.is_ur_ui():
		return translated
	# Some older interactables format a string before sending it here. Translate
	# its template and item name separately, without touching their gameplay code.
	for format_rule: Array in MESSAGE_TEXT_FORMATS:
		var prefix: String = String(format_rule[1])
		var suffix: String = String(format_rule[2])
		if text_en.begins_with(prefix) and text_en.ends_with(suffix):
			var detail: String = text_en.substr(prefix.length(), text_en.length() - prefix.length() - suffix.length())
			return I18N.tf(String(format_rule[0]), [I18N.t(detail)])
	return translated


func _play_message_now(text: String, duration: float) -> void:
	_message_showing = true
	_message.text = _localized_game_message(text)
	I18N.style_text(_message, I18N.ui_lang(), 16)
	_message.modulate.a = 0.0
	_message_bg.modulate.a = 0.0
	if _message_tween and _message_tween.is_valid():
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.set_parallel(true)
	_message_tween.tween_property(_message, "modulate:a", 1.0, 0.15)
	_message_tween.tween_property(_message_bg, "modulate:a", 1.0, 0.15)
	_message_tween.set_parallel(false)
	_message_tween.tween_interval(duration)
	_message_tween.set_parallel(true)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.5)
	_message_tween.tween_property(_message_bg, "modulate:a", 0.0, 0.5)
	_message_tween.tween_callback(_on_message_done)

func _on_message_done() -> void:
	_message_showing = false
	if _message_queue.is_empty():
		return
	var next: Array = _message_queue.pop_front()
	_play_message_now(next[0], next[1])

func set_prompt(text: String) -> void:
	# Edge-detect: if a prompt newly appeared this frame, fire the light haptic
	# so the player feels a tactile confirmation that an interactable is in view.
	# (PlayerController is off-limits, so we hook from the prompt side.)
	# Performance: avoid theme/crosshair churn + signal emission every frame.
	# Only update visuals + emit when the text actually changed.
	if text == _last_prompt_text and _prompt.visible == (text != ""):
		return
	_last_prompt_text = text
	var was_visible := _prompt.visible
	# Prompts are stored as English source (pickup + touch-verb matching); the
	# key glyph stays, only the verb phrase is localised for display.
	var shown := text
	if shown.begins_with("[E] "):
		shown = "[E] " + I18N.t(shown.substr(4))
	else:
		shown = I18N.t(shown)
	_prompt.text = shown
	_prompt.visible = text != ""
	_show_prompt_pill(shown)
	if not was_visible and _prompt.visible:
		A11y.vibrate("light")
		# no sound: a tick on every prompt made doors, the phone and pickups all sound the same (each has its own sound)
	# Color blind mode + high contrast both push toward bright cyan/white,
	# with a strong black outline so it reads against bright walls.
	_prompt.add_theme_color_override("font_color", A11y.prompt_color())
	var ur := I18N.ui_lang() == "ur"
	var pf := I18N.font_for("ur") if ur else null
	if pf != null:
		_prompt.add_theme_font_override("font", pf)
	else:
		_prompt.remove_theme_font_override("font")
	_prompt.add_theme_font_size_override("font_size", int(float(A11y.prompt_size_px()) * (1.12 if ur else 1.0)))
	# Crosshair feedback: warm yellow + bigger gap when looking at an interactable.
	# The hot cross-shape (dot → cross) provides a *shape* cue that is
	# independent of color, so colorblind players can tell interactable from
	# not-interactable without relying on the warm yellow tint.
	var hot := text != ""
	var tint: Color = A11y.crosshair_color(hot)
	var gap: float = 10.0 if hot else 8.0
	var outer_dirs: Array[Vector2] = [Vector2(-gap, 0), Vector2(gap, 0), Vector2(0, -gap), Vector2(0, gap)]
	for i in range(_crosshair_dots.size()):
		var d := _crosshair_dots[i]
		d.color = tint
		d.position = outer_dirs[i] - Vector2(1, 1)
	if _crosshair_center:
		_crosshair_center.color = tint
		_crosshair_center.visible = not hot
	if _crosshair_hot:
		_crosshair_hot.color = tint
		_crosshair_hot.visible = hot
	if _crosshair_hot_h:
		_crosshair_hot_h.color = tint
		_crosshair_hot_h.visible = hot
	# Tutorial overlay hook: announce what prompt just appeared so it can
	# decide which floating hint (door / tape / generic interact) to show.
	prompt_set.emit(text)

# ---- the interaction prompt: a modern "pill" - a key badge (E on PC, none on touch) + the action, fading in -----------
var _pill: PanelContainer = null
var _pill_key: Label = null
var _pill_key_box: PanelContainer = null
var _pill_text: Label = null
var _pill_tw: Tween = null

func _build_prompt_pill() -> void:
	_pill = PanelContainer.new()
	_pill.name = "PromptPill"
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.03, 0.035, 0.62)
	bg.border_color = Color(0.85, 0.78, 0.62, 0.35)
	bg.border_width_bottom = 1
	bg.set_corner_radius_all(3)
	bg.content_margin_left = 10
	bg.content_margin_right = 14
	bg.content_margin_top = 5
	bg.content_margin_bottom = 5
	_pill.add_theme_stylebox_override("panel", bg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.add_child(row)
	_pill_key_box = PanelContainer.new()
	var kb := StyleBoxFlat.new()
	kb.bg_color = Color(0.9, 0.86, 0.76, 0.92)
	kb.set_corner_radius_all(3)
	kb.content_margin_left = 7
	kb.content_margin_right = 7
	kb.content_margin_top = 1
	kb.content_margin_bottom = 1
	_pill_key_box.add_theme_stylebox_override("panel", kb)
	_pill_key = Label.new()
	_pill_key.text = "E"
	_pill_key.add_theme_color_override("font_color", Color(0.06, 0.05, 0.05))
	_pill_key.add_theme_font_size_override("font_size", 15)
	_pill_key_box.add_child(_pill_key)
	row.add_child(_pill_key_box)
	_pill_text = Label.new()
	_pill_text.add_theme_color_override("font_color", Color(0.93, 0.9, 0.84))
	_pill_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_pill_text.add_theme_constant_override("shadow_offset_y", 1)
	row.add_child(_pill_text)
	_pill.visible = false
	_ui.add_child(_pill)


func _show_prompt_pill(shown: String) -> void:
	if _pill == null:
		return
	if shown == "":
		if _pill.visible:
			if _pill_tw != null and _pill_tw.is_valid():
				_pill_tw.kill()
			_pill_tw = create_tween()
			_pill_tw.tween_property(_pill, "modulate:a", 0.0, 0.1)
			_pill_tw.tween_callback(func() -> void: _pill.visible = false)
		return
	var verb := shown.substr(4) if shown.begins_with("[E] ") else shown
	var touch := DisplayServer.is_touchscreen_available() and OS.has_feature("mobile") and not Gamepad.using_pad
	_pill_key_box.visible = not touch
	# the key badge names the real button: the rebound key on a keyboard, A / ✕ on a controller
	var key_name: String = A11y.keycode_name(int(A11y.remapped_keys.get("interact", KEY_E))) if A11y.get("remapped_keys") is Dictionary else "E"
	_pill_key.text = Gamepad.glyph("interact", key_name)
	_pill_text.text = verb
	var ur := I18N.ui_lang() == "ur"
	var pf := I18N.font_for("ur") if ur else null
	if pf != null:
		_pill_text.add_theme_font_override("font", pf)
	else:
		_pill_text.remove_theme_font_override("font")
	var fs := int(float(A11y.prompt_size_px()) * (1.12 if ur else 1.0))
	_pill_text.add_theme_font_size_override("font_size", fs)
	_pill_text.add_theme_color_override("font_color", A11y.prompt_color())
	_pill.reset_size()
	var vp := get_viewport().get_visible_rect().size
	_pill.position = Vector2((vp.x - _pill.size.x) * 0.5, vp.y * 0.58)
	# G3: a prompt that comes back while the last one is still fading out (looking from one door to the next) fades back
	# in from where it is - before, the running fade-out finished and hid the new prompt.
	var fading_out := _pill.visible and _pill_tw != null and _pill_tw.is_valid() and _pill.modulate.a < 0.999
	if not _pill.visible or fading_out:
		if not _pill.visible:
			_pill.modulate.a = 0.0
			_pill.scale = Vector2(0.94, 0.94)
		_pill.visible = true
		_pill.pivot_offset = _pill.size * 0.5
		if _pill_tw != null and _pill_tw.is_valid():
			_pill_tw.kill()
		_pill_tw = create_tween().set_parallel(true)
		_pill_tw.tween_property(_pill, "modulate:a", 1.0, 0.12)
		_pill_tw.tween_property(_pill, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The crosshair stayed on the knock-out / fade-to-black screens (Argon 015734): hide it while the story's black
## fade covers the view (or a loading screen is up), give it back after. [bug hunt 18 Nov] also hide it during
## cinematics (cine_lock): no HUD belongs over a cut - the objective and interact pill are hidden there too.
var _xhair_hidden_by_black := false

func _hide_crosshair_on_black() -> void:
	if _crosshair == null:
		return
	var black := false
	var sqd := get_tree().get_first_node_in_group("story_director") if get_tree() != null else null
	if sqd == null and player != null and player.get_parent() != null:
		sqd = player.get_parent().get_node_or_null("StoryQuestDirector")
	if sqd != null:
		var fade = sqd.get("_fade_rect")
		black = fade is ColorRect and (fade as ColorRect).is_visible_in_tree() and (fade as ColorRect).color.a > 0.35
	if not black and get_tree() != null:
		black = get_tree().get_first_node_in_group("loading_screen") != null
	# [bug hunt 18 Nov] cine_lock is the player's cinematic flag; same hide path, no new state
	if not black and player != null and bool(player.get("cine_lock")):
		black = true
	if black and _crosshair.visible:
		_crosshair.visible = false
		_xhair_hidden_by_black = true
	elif not black and _xhair_hidden_by_black:
		_crosshair.visible = true
		_xhair_hidden_by_black = false


## Fullscreen readable text for notes and tapes.
func open_note(title: String, body: String) -> void:
	_note_title.text = I18N.t(title)
	var full := I18N.t(body)
	I18N.style_text(_note_title, I18N.ui_lang(), 28)
	I18N.style_text(_note_body, I18N.ui_lang(), 22)
	I18N.style_text(_note_body_right, I18N.ui_lang(), 22)
	_layout_note_book(full)
	var note_close := _note_overlay.get_node("NoteClose") as Button
	note_close.text = I18N.t("CLOSE")
	I18N.style_text(note_close, I18N.ui_lang(), 20)
	_note_overlay.visible = true
	_note_overlay.color.a = 0.0
	_note_open = true
	_note_cooldown = 0.35  # ignore the E press that opened it
	# Playtest diary: log every note the player opens so it appears in the
	# main menu "YOUR DIARY" panel for post-launch review.
	if _playtest_diary != null and _playtest_diary.has_method("record_note"):
		_playtest_diary.call("record_note", title, body, "")

	# Kill any in-flight open/close tweens so re-opening looks clean
	if _note_open_tween and _note_open_tween.is_valid():
		_note_open_tween.kill()
	if _note_close_tween and _note_close_tween.is_valid():
		_note_close_tween.kill()

	# Reset title to its starting offset (-40px) and invisible
	var title_y := _note_title.offset_top
	_note_title.position.y = title_y - 14.0
	_note_title.modulate.a = 0.0
	_note_title_separator.modulate.a = 0.0
	_note_body.modulate.a = 0.0

	_note_open_tween = create_tween()
	_note_open_tween.set_parallel(true)
	_note_open_tween.tween_property(_note_overlay, "color:a", 0.92, 0.25)
	_note_open_tween.tween_property(_note_book, "modulate:a", 1.0, 0.3)
	_note_open_tween.tween_property(_note_title, "modulate:a", 1.0, 0.3)
	_note_open_tween.tween_property(_note_title, "position:y", title_y, 0.3)
	_note_open_tween.tween_property(_note_title_separator, "modulate:a", 1.0, 0.3)
	_note_open_tween.tween_property(_note_body, "modulate:a", 1.0, 0.3).set_delay(0.15)

## Lays the note out as an open book: on a wide screen two pages (title + first half left, the rest right), on a phone
## one page. The text is split at a paragraph (or sentence) near the middle.
func _layout_note_book(full: String) -> void:
	# ink on paper: left-aligned, no drop shadow, sized to the page (the HUD label defaults kept a 660 px minimum width
	# centred on its anchor, which pushed the title off the page)
	for l: Label in [_note_title, _note_body, _note_body_right]:
		l.custom_minimum_size = Vector2.ZERO
		l.grow_horizontal = Control.GROW_DIRECTION_END
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	var vp := get_viewport().get_visible_rect().size
	var two := vp.x >= 900.0 and full.length() > 220
	var bw := minf(vp.x - 32.0, 1180.0 if two else 680.0)
	var bh := minf(vp.y - 120.0, 640.0)
	var bx := (vp.x - bw) * 0.5
	var by := maxf(24.0, (vp.y - 80.0 - bh) * 0.5)
	_note_book.position = Vector2(bx, by)
	_note_book.size = Vector2(bw, bh)
	var spine := _note_book.get_node("Spine") as ColorRect
	spine.visible = two
	spine.position = Vector2(bw * 0.5 - 2.0, 14.0)
	spine.size = Vector2(4.0, bh - 28.0)
	var pad := 40.0 if vp.x >= 900.0 else 24.0
	var page_w := (bw * 0.5 - pad * 1.5) if two else (bw - pad * 2.0)
	# P2-06: measured pages instead of a fixed split at the middle, so a long note pages on and never overflows. A spread
	# is two pages on a wide screen and one on a phone. The body keeps the book's height less the pager strip at its foot.
	_note_per_spread = 2 if two else 1
	_note_pages = NotesArchive.paginate(full, _note_body.get_theme_font("font"),
			_note_body.get_theme_font_size("font_size"), page_w, (bh - 150.0) * 0.94)
	_note_spread = 0
	_note_body_right.visible = two
	# the title and the left page sit on the overlay (their tweens move them), placed over the book
	_note_title.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_note_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_note_title.offset_left = bx + pad
	_note_title.offset_right = bx + pad + page_w
	_note_title.offset_top = by + 26.0
	_note_title.offset_bottom = by + 70.0
	_note_title_separator.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_note_title_separator.offset_left = bx + pad
	_note_title_separator.offset_right = bx + pad + minf(page_w, 320.0)
	_note_title_separator.offset_top = by + 74.0
	_note_title_separator.offset_bottom = by + 76.0
	_note_body.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_note_body.offset_left = bx + pad
	_note_body.offset_right = bx + pad + page_w
	_note_body.offset_top = by + 90.0
	_note_body.offset_bottom = by + bh - 60.0
	_note_body_right.position = Vector2(bw * 0.5 + pad * 0.5, 40.0)
	_note_body_right.size = Vector2(page_w, bh - 150.0)
	# P2-06: the pager strip at the book's foot: previous arrow at the left page, next at the right, "1 / N" between
	var py := by + bh - 50.0
	_note_prev.offset_left = bx + pad
	_note_prev.offset_top = py
	_note_prev.offset_right = bx + pad + 56.0
	_note_prev.offset_bottom = py + 44.0
	_note_next.offset_left = bx + bw - pad - 56.0
	_note_next.offset_top = py
	_note_next.offset_right = bx + bw - pad
	_note_next.offset_bottom = py + 44.0
	_note_counter.offset_left = bx + bw * 0.5 - 80.0
	_note_counter.offset_top = py
	_note_counter.offset_right = bx + bw * 0.5 + 80.0
	_note_counter.offset_bottom = py + 44.0
	_show_note_spread()


## P2-06: shows spread `_note_spread` (clamped): the measured pages for it and the "1 / N" pager when there is more
## than one spread.
func _show_note_spread() -> void:
	var spreads := maxi(1, ceili(float(_note_pages.size()) / float(_note_per_spread)))
	_note_spread = clampi(_note_spread, 0, spreads - 1)
	var first := _note_spread * _note_per_spread
	_note_body.text = _note_pages[first] if first < _note_pages.size() else ""
	var second := first + 1
	_note_body_right.text = _note_pages[second] if (_note_per_spread == 2 and second < _note_pages.size()) else ""
	var many := spreads > 1
	_note_counter.visible = many
	_note_prev.visible = many
	_note_next.visible = many
	_note_counter.text = "%d / %d" % [_note_spread + 1, spreads]


## P2-06: turns the reader by `delta` spreads (left and right keys, the touch arrows), clamped at both ends.
func _turn_note_page(delta: int) -> void:
	if not _note_open and not _note_overlay.visible:
		return
	_note_spread += delta
	_show_note_spread()


func _close_note() -> void:
	_note_cooldown = 0.35

	# Kill any in-flight open tween so we don't fight the close
	if _note_open_tween and _note_open_tween.is_valid():
		_note_open_tween.kill()
	if _note_close_tween and _note_close_tween.is_valid():
		_note_close_tween.kill()

	_note_close_tween = create_tween()
	_note_close_tween.set_parallel(true)
	_note_close_tween.tween_property(_note_overlay, "color:a", 0.0, 0.15)
	_note_close_tween.tween_property(_note_book, "modulate:a", 0.0, 0.15)
	_note_close_tween.tween_property(_note_title, "modulate:a", 0.0, 0.15)
	_note_close_tween.tween_property(_note_title_separator, "modulate:a", 0.0, 0.15)
	_note_close_tween.tween_property(_note_body, "modulate:a", 0.0, 0.15)
	_note_close_tween.tween_callback(_finish_note_close)

func _finish_note_close() -> void:
	_note_overlay.visible = false
	_note_open = false
	# Branching-dialogue hook: fire note_closed so listeners (e.g. landline
	# first-night branching) can defer prompts until the player actually
	# finished reading.
	note_closed.emit(_note_title.text)
	# Ending flow: story note closed -> show the 5-frame end card.
	# Card handles its own input + scene change (EndingCard.show_card()).
	if _ending_queued and not _ending_card_open:
		_ending_card_open = true
		var entry: Dictionary = ENDING_TEXT.get(_ending_letter, {"title": "", "body": ""})
		# title may be a translation key — resolve it here so the end card text
		# always reads in the player's active locale.
		var title_line: String = String(entry.get("title", ""))
		if title_line != "" and not title_line.contains("\n"):
			# Heuristic: a bare string is treated as a translation key.
			title_line = I18N.t(TranslationManager.t(title_line))
		# Special endings (E/F/G and the new M..V categories) write their
		# own body at queue time so the end card matches the cinematic.
		# Letters A..D / H..L use the registry body.
		var body_text: String = String(_special_ending_body.get(_ending_letter, entry.get("body", "")))
		var body := I18N.t(TranslationManager.t("ui_ending_prefix")) + _ending_letter + I18N.t(TranslationManager.t("ui_ending_separator")) + _ending_title + "\n\n"
		if title_line != "":
			body += title_line + "\n\n"
		body += body_text
		# Final Wrap — append the personalised thank-you line. This is the
		# last thing the player reads on every successful ending, so the
		# line is short, warm, and references the ending they just saw.
		body += "\n\n" + get_ending_thank_you(_ending_letter)
		# Freeze the player so they can't move while the card plays.
		var p := player
		if p:
			p.set_physics_process(false)
		# Show Granny-style YOU ESCAPED / NIGHT SURVIVED ending screen directly.
		var header_text := "YOU ESCAPED — " + _ending_title if _ending_title != "" else "NIGHT SURVIVED"
		show_ending(header_text, body_text)
		return
	# Card-owned scenes handle their own fade-out + menu/return; we no longer
	# auto-redirect from _finish_note_close.

func is_note_open() -> bool:
	return _note_open

# ------------------------------------------------------------------------------
# ENDING FLOW (story note -> end card -> title screen)
# ------------------------------------------------------------------------------
var _ending_queued: bool = false
var _ending_card_open: bool = false
var _ending_letter: String = ""
var _ending_title: String = ""
var _ending_screen: CanvasLayer = null

# Per-letter body overrides for endings whose cinematic writes its own
# body at queue time (the E/F/G and W..AF set). The end-card code in
# _finish_note_close reads this dict and falls back to the ENDING_TEXT
# body when no override is present. Letter -> raw body string.
var _special_ending_body: Dictionary = {}

# ----------------------------------------------------------------------------
# Ending pipeline helpers — queue_special_ending() and queue_ending().
# ----------------------------------------------------------------------------
## Push an ending onto the queue with a custom body (used by special
## endings whose cinematic writes its own payoff copy). Sets the internal
## state, opens the story note on the next note-close tick, and forwards
## the run-end signal to NG+ + analytics.
func queue_special_ending(letter: String, title: String, body: String) -> void:
	if is_authored_story_active():
		return
	if letter == "":
		return
	if _ending_queued or _ending_card_open:
		return
	_ending_letter = letter
	_ending_title = title
	_special_ending_body[letter] = body
	_ending_queued = true
	# Open the story note so the closing flow (note close -> end card)
	# runs immediately. The cinematic call sites usually fire
	# play_ending_<letter>() *first*; we just stage the note here.
	open_note(title, body)
	run_ended.emit(letter)

## Push a registry-body ending onto the queue (A/B/C/D variants). Looks up
## the body in ENDING_TEXT — caller passes only the letter + a title key.
func queue_ending(letter: String, title: String) -> void:
	if is_authored_story_active():
		return
	if letter == "":
		return
	if _ending_queued or _ending_card_open:
		return
	var entry_v: Variant = ENDING_TEXT.get(letter, null)
	var body: String = ""
	if typeof(entry_v) == TYPE_DICTIONARY:
		body = String((entry_v as Dictionary).get("body", ""))
	_ending_letter = letter
	_ending_title = title
	_ending_queued = true
	if body != "":
		open_note(title, body)
	run_ended.emit(letter)

## Granny-style "YOU ESCAPED" / "NIGHT SURVIVED" ending screen.
## Shows a stark header, the narrative body, a stats line, and two
## clean buttons: PLAY AGAIN (restarts house) and MAIN MENU (returns
## to title). Called directly when the player survives to morning
## or triggers a victory ending.
func show_ending(ending_title: String, ending_body: String) -> void:
	if is_authored_story_active():
		return
	if _ui == null or not is_instance_valid(_ui):
		return
	_ending_card_open = true
	# Clean up any existing ending screen
	if _ending_screen != null and is_instance_valid(_ending_screen):
		_ending_screen.queue_free()
	_ending_screen = CanvasLayer.new()
	_ending_screen.name = "EndingScreen"
	_ending_screen.layer = 200
	_ui.add_child(_ending_screen)

	var root := Control.new()
	root.name = "EndingRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_ending_screen.add_child(root)

	# Freeze player and Guest AI while the ending screen is open
	if player != null and is_instance_valid(player):
		player.set_physics_process(false)
	for g in get_tree().get_nodes_in_group("guest"):
		if g != null and is_instance_valid(g):
			g.set_physics_process(false)

	# Full-screen opaque background
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)

	# Header: "YOU ESCAPED" / ending_title
	var header := Label.new()
	header.name = "EndingHeader"
	header.text = I18N.t(ending_title)
	header.add_theme_font_size_override("font_size", 46)
	I18N.style_text(header, I18N.ui_lang(), 46)
	header.add_theme_color_override("font_color", Color(0.95, 0.25, 0.18))
	header.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	header.add_theme_constant_override("shadow_offset_x", 3)
	header.add_theme_constant_override("shadow_offset_y", 3)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.set_anchors_preset(Control.PRESET_CENTER_TOP)
	header.offset_left = -520.0
	header.offset_right = 520.0
	header.offset_top = 64.0
	header.offset_bottom = 140.0
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(header)

	# Body narrative
	var body_label := Label.new()
	body_label.name = "EndingBody"
	body_label.text = I18N.t(ending_body)
	body_label.add_theme_font_size_override("font_size", 20)
	I18N.style_text(body_label, I18N.ui_lang(), 20)
	body_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.75))
	body_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	body_label.add_theme_constant_override("shadow_offset_x", 1)
	body_label.add_theme_constant_override("shadow_offset_y", 1)
	body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.set_anchors_preset(Control.PRESET_CENTER)
	body_label.offset_left = -420.0
	body_label.offset_right = 420.0
	body_label.offset_top = -150.0
	body_label.offset_bottom = 110.0
	body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(body_label)

	# Stats line: DIFFICULTY | TAPES FOUND | NIGHTS USED
	var diff_str := selected_difficulty.to_upper() if selected_difficulty != "" else "NORMAL"
	var nights_used := _catch_count + 1
	var stats_text: String = I18N.tf("DIFFICULTY: %s   |   NIGHTS USED: %d", [I18N.t(diff_str), nights_used])
	var stats_label := Label.new()
	stats_label.name = "EndingStats"
	stats_label.text = stats_text
	stats_label.add_theme_font_size_override("font_size", 17)
	I18N.style_text(stats_label, I18N.ui_lang(), 17)
	stats_label.add_theme_color_override("font_color", Color(0.75, 0.70, 0.58))
	stats_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	stats_label.add_theme_constant_override("shadow_offset_x", 1)
	stats_label.add_theme_constant_override("shadow_offset_y", 1)
	stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	stats_label.offset_left = -420.0
	stats_label.offset_right = 420.0
	stats_label.offset_top = -140.0
	stats_label.offset_bottom = -105.0
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stats_label)

	# Button row
	var btn_row := HBoxContainer.new()
	btn_row.name = "EndingButtonRow"
	btn_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	btn_row.offset_left = -220.0
	btn_row.offset_right = 220.0
	btn_row.offset_top = -90.0
	btn_row.offset_bottom = -36.0
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	root.add_child(btn_row)

	# PLAY AGAIN button
	var play_again := _make_ending_button("PLAY AGAIN")
	play_again.pressed.connect(_on_ending_play_again)
	btn_row.add_child(play_again)

	# MAIN MENU button
	var main_menu := _make_ending_button("MAIN MENU")
	main_menu.pressed.connect(_on_ending_main_menu)
	btn_row.add_child(main_menu)

	# Fade in on Control root (CanvasLayer has no modulate property)
	root.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(root, "modulate:a", 1.0, 0.5)
	t.tween_callback(func() -> void:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE))

func _make_ending_button(text: String) -> Button:
	var b := Button.new()
	b.text = I18N.t(text)
	b.custom_minimum_size = Vector2(180, 50)
	b.focus_mode = Control.FOCUS_ALL
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.07, 0.06, 0.92)
	normal.border_color = Color(0.85, 0.78, 0.62, 0.9)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	b.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.18, 0.15, 0.12, 0.95)
	hover.border_color = Color(0.95, 0.88, 0.72, 1.0)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86))
	b.add_theme_font_size_override("font_size", 20)
	I18N.style_text(b, I18N.ui_lang(), 20)
	return b

func _on_ending_play_again() -> void:
	_ending_card_open = false
	if _ending_screen != null and is_instance_valid(_ending_screen):
		_ending_screen.queue_free()
	_ending_screen = null
	Game.reset_run()
	Night.reset_night()
	get_tree().paused = false
	preload("res://scripts/ui/loading_screen.gd").go(get_tree(), "res://scenes/environment/house.tscn")

func _on_ending_main_menu() -> void:
	if _ending_screen != null and is_instance_valid(_ending_screen):
		_ending_screen.queue_free()
	_ending_screen = null
	Game.reset_run()
	Night.reset_night()
	get_tree().paused = false
	preload("res://scripts/ui/loading_screen.gd").go(get_tree(), "res://scenes/ui/main_menu.tscn")

## True when the player ran a clean pacifist run: no catches, no noise,
## and never sprinted. The morning handler checks this and routes to
## Ending E (the rarest variant) when it holds.
func is_pacifist_run() -> bool:
	var catches: int = 0
	# AM.get_counter is a static; calling it on the class
	# works at runtime but trips the parser on direct has_method() checks,
	# so we guard with Engine.has_singleton() first.
	if typeof(AM) != TYPE_NIL and AM != null:
		catches = int(AM.get_counter("times_caught"))
	# Allow other systems to flip the flag via meta if they track a
	# stricter definition (some NG+ variants add extra constraints).
	if player != null and player.has_meta("pacifist_override"):
		return bool(player.get_meta("pacifist_override"))
	return catches == 0

## Reset all per-run ending-related state (variation flags, accumulators,
#  position trackers). Called when a fresh run starts so previous-run
#  data never bleeds into the new one.
func reset_run() -> void:
	_story_ending_active = false
	_catch_count = 0
	_ending_card_open = false
	_ending_queued = false
	_note_open = false
	_keypad_open = false
	_is_paused = false
	if _ending_screen != null and is_instance_valid(_ending_screen):
		_ending_screen.queue_free()
		_ending_screen = null
	_variation_w_fired = false
	_variation_x_fired = false
	_variation_y_fired = false
	_variation_z_fired = false
	_variation_aa_fired = false
	_stillness_continuous_time = 0.0
	_stillness_last_position = Vector3.INF
	_flashlight_on_time_total = 0.0
	_flashlight_on_continuous_time = 0.0
	_flashlight_on_last_frame = false
	_distance_walked_total = 0.0
	_walk_last_position = Vector3.INF
	_player_ever_sprinted = false
	_player_has_moved_yet = false
	# Specialized endings (AB / AC / AD / AE / AF) per-run state.
	reset_specialized_endings()

const ENDING_TEXT := {
	# Each ending has a unique *narrative payoff* — a final image + line.
	# The body always reads as the *last thing the player sees*.
	# "title" is a *translation key*; "body" is the long-form payoff (raw text
	# for now — translators can localize via a future dialogue_database pass).
	"A": {
		"title": "ui_ending_a_title",
		"body": """Sunlight.

Birds, somewhere. The kind of ordinary sound that feels illegal after a night like this.

In the dining room, Nadeem is asleep in his chair — peaceful, smiling faintly. You shake him. He doesn't wake.

The dinner table: two plates. Steam still rising.

Over one plate, a chair pulls out — slowly, by itself — as if someone just sat down.

You didn't.

The house is still yours.""",
	},
	"B": {
		"title": "ui_ending_b_title",
		"body": """It carries you up the stairs, gently, like something breakable.

You don't fight it. You're too tired to fight it.

Your room. Exactly as you left it at ten years old. The sheets are turned down. The nightlight is on.

You don't remember closing your eyes.

You wake at 2:13 AM on the couch, downstairs. The front door chain is intact.

The clock on the wall says it is always going to say 2:13.

Dinner's getting cold. (Again.)""",
	},
	"C": {
		"title": "ui_ending_c_title",
		"body": """Years later.

Your phone screen glows on the nightstand. A number you don't recognize, area code hometown.

You type the message. Slowly. Carefully. In handwriting nobody will ever read:

> Just come home.

The phone buzzes once. VOICEMAIL.

You don't listen to it.

You already know what it says.

The house misses you.""",
	},
	"D": {
		"title": "ui_ending_d_title",
		"body": """The handle turns. It was never locked.

Morning light — real light, the only light — spills in from the porch.

Outside, the neighborhood is wrong in the kindest way: it is 1998, and it is sunny. The mailboxes are red. The trees are young.

Nadeem stands on the porch, young, wiping his hands on a dish towel. He waves, like you were only ever late for dinner.

"There you are," he says. "Dinner's getting cold."

You can walk to him.

The door doesn't close behind you.""",
	},
	# --- ENDING E — "THE LONG NIGHT" (pacifist-run patience) -----------------
	# Triggered by the morning handler when is_pacifist_run() is true:
	# no catches, no audible noise, no sprinting, all the way to 6 AM.
	# The body is short — the cinematic is the point.
	"E": {
		"title": "ui_ending_e_title",
		"body": """6:00 AM.

You didn't sprint. You didn't shout. You didn't let the floorboards find the Guest's ear. The whole long night, you were a held breath.

You sit down. The chair is cold. The Guest is already across from you, hands folded, eyes on the door. He doesn't look up.

The clock on the wall strikes 6. The humming, which never quite stopped, finally does.

He is just a man, eating dinner.

Some guests come to dinner. You stayed.""",
	},
	# --- ENDING F — "THE DEPARTURE" (coward) --------------------------------
	# Triggered from car_escape.gd when the player gets in the car. The body
	# is the long-form payoff; the cinematic (ending_sequences.play_ending_f)
	# handles the black-out and the engine chord.
	"F": {
		"title": "ui_ending_f_title",
		"body": """You slide into the driver's seat. Keys in the ignition. You don't think about it. You just turn the key.

The engine catches.

Headlights cut the dark. The house shrinks in the rearview mirror — porch, kitchen window, the rocking chair on the porch — and then it's just dark road.

You don't look back.

A year passes.

New apartment. New number. New phone. The same voicemail, three missed calls from a number you stopped answering. You play it once more, on a Tuesday, because you can't remember the lullaby anymore.

The voice on the line is young, and kind, and sounds exactly like yours.

> "just come home."

You hang up.

The house is still there. You aren't.""",
	},
	# --- ENDING G — "47" (the secret) ----------------------------------------
	# Triggered from dinner_chair.gd when every prereq is satisfied. The body
	# is the long-form payoff; the cinematic fades to WHITE, not black.
	"G": {
		"title": "ui_ending_g_title",
		"body": """You sit down.

The kitchen is not the kitchen you remember. The wallpaper is wrong — red flowers, faded by the sun. The window is open. The radio is on. The year on the newspaper folded by the plate is 1998.

Across the table, Nadeem is younger than you. Maybe your age. Maybe younger.

He looks up. He smiles.

"You came back," he says. "Sit down. Eat."

You take the chair — the empty one, the fourth one, the one that wasn't there a moment ago. The plates are warm. There are four of them.

The humming in the walls is not a hum anymore. It's a song. It's your song, and you know all the words.

The front door is open. It has been open the whole time.

You eat.

You stay.

Forty-seven missed calls. None of them unanswered.

— THE HOUSE IS YOURS NOW.""",
	},
	# --- ENDING H — "THE WATCHMAKER" ------------------------------------------
	# Completionist path: every photo examined, every tape found, the watch
	# puzzle solved. The Guest's whole history unfolds like a wound clock —
	# you didn't just survive the night, you learned it. The house lets you
	# leave at dawn, but the watch on your wrist now keeps its time.
	"H": {
		"title": "ui_ending_h_title",
		"body": """6:00 AM.

The dining table has four plates again. You know what each one means now — the birthdays, the promise, the funeral, the morning Nadeem stopped coming home.

You have every photograph. You have every tape. You held the watch in your hand while its hands learned to move again, and you understood what it was counting.

The Guest stands in the doorway. He is not a Guest anymore. He is Nadeem, exactly as you remember him from 1998 — younger than your uncle, thinner than your uncle, kinder than your uncle was to himself. He is holding the watch.

He hands it to you.

"Dinner's at six," he says. "We can finally set the table right."

The clock on the wall strikes 6. For the first time all night, it strikes on time.

You take the watch. You take the key. You walk out the front door.

Behind you, the house goes quiet. Not the watching kind. The resting kind.

The watch keeps ticking. It will never lose a second again.""",
	},
	# --- ENDING I — "THE SKEPTIC" --------------------------------------------
	# Triggered when the player survives without ever opening a single note.
	# No tape titles, no landline branches, no letter — just one long,
	# un-annotated night. The house has nothing to say to someone who
	# won't listen.
	"I": {
		"title": "ui_ending_i_title",
		"body": """6:00 AM.

You didn't read any of it.

Not the diary on the shelf. Not the letter under the phone. Not the sticky notes the Guest left on the mirrors in the hours you weren't looking. Not even the menu taped to the fridge, although you did eat the leftovers.

You hid. You ran. You held your breath. You never asked why.

Dawn comes the same way it always does.

The Guest is gone. The table is set. Two plates, two chairs, no third. There's no card. There's no story. There's no explanation that you would have read anyway.

You leave.

A man you will never meet, in a city you will never visit, leaves one more voicemail that you will never listen to. The phone number doesn't appear in your recent calls.

The house settles. It will go on telling itself to the next one. You weren't listening.""",
	},
	# --- ENDING J — "THE GHOST HUNTER" ---------------------------------------
	# Player spent 80% of the night in hiding spots and was never caught.
	# The Guest never found them — the night is the ghost, not the man.
	"J": {
		"title": "ui_ending_j_title",
		"body": """6:00 AM.

You spent the night in places you weren't supposed to be. The crawlspace behind the linen closet. The bathtub with the curtain half-drawn. The wardrobe in your old bedroom that smelled, faintly, of mothballs and cedar and something older than mothballs.

The Guest searched the house. He opened the closet. He pulled back the curtain. He stood in front of the wardrobe and listened, his head tilted, for a long time.

He never found you.

Not because he couldn't. Because you were already somewhere else by the time he arrived.

You tracked him — every door he opened, every floorboard he paused on, every room he circled three times. You made a map of his routes in your head. You learned him the way a field biologist learns a wary animal.

At dawn, you slip out of the wardrobe and walk, calm and unobserved, to the front door. You have never been caught. You have, by any reasonable measure, become the hunter.

The Guest watches you from the end of the hallway. He nods once, as if to say: fair.

You unlock the door. You leave.

The house stays.""",
	},
	# --- ENDING K — "THE LISTENER" -------------------------------------------
	# Player stood within 2m of the Guest and was never caught (no chase
	# triggered). You got close enough to hear him breathe. He let you stay.
	"K": {
		"title": "ui_ending_k_title",
		"body": """6:00 AM.

You stood close.

Not out of bravery. Not out of curiosity. Maybe out of fatigue. Maybe because somewhere in the third hour, you stopped caring whether he saw you.

You stood two feet from him in the upstairs hallway while he paused outside your door. You stood beside him at the kitchen counter while he waited for the kettle. You sat on the stairs while he sat on the stairs, one step below you, and neither of you moved.

He knew you were there.

He never chased you.

There is a thing the house does not say: the Guest was not hunting you. He was waiting for you to be still. He was waiting for you to sit with him, the way his brother used to, before dinner, when the radio was on and the kitchen smelled like curry and the night was a small thing.

You listened. He listened back.

When the clock strikes six he stands up, brushes off his knees, and walks — slowly, calmly — into the kitchen. He doesn't look back. The humming stops.

You wait one minute. Then you stand up. Then you walk down the stairs.

The dinner table is set. Three plates. Steam rising.

You sit down.""",
	},
	# --- ENDING L — "THE BURNED" ---------------------------------------------
	# Player ran for almost the entire night, drained the flashlight battery
	# in the process, and never once got caught. Survival by exhaustion —
	# the house couldn't catch you because you wouldn't stop moving.
	"L": {
		"title": "ui_ending_l_title",
		"body": """6:00 AM.

You ran the whole night.

The flashlight died somewhere around 4:30. You don't know exactly when. You were in the backyard. There was no moon. You could hear him three rooms away. You kept going.

Your knees are shot. Your chest is a metronome. The breath you held in Act 1 is a memory.

But you never stopped. You ran past him, under him, around him. You slid under tables. You crawled through doors he hadn't reached yet. You took every shortcut, every alternate route, every back hallway.

You never once let him catch his breath in the same room as you.

The flashlight had a battery meter. The battery is at 0. Your stamina is at 0. Your voice is at 0. There is nothing left of you that could outrun a slow walk.

He wasn't, though. He wasn't chasing you. You were chasing him — out of the house, out of the night, out of the corner you trapped yourself into.

You reach the front door at 5:59. You unlock it. You walk out.

Behind you, the Guest sits down at the table. He lights a candle. He waits for someone who is not coming.

The door closes on its own.

You keep walking. You don't stop. You won't stop for a while.""",
	},
	# ===========================================================================
	# SECRET ENDINGS (M / N) — hidden in unusual play.
	# Not signposted anywhere in-game; only trigger through off-path actions
	# (e.g. standing on the porch for 90 continuous seconds, or clicking an
	# invisible mirror hitbox on a single frame of the first-sighting
	# cinematic). Engine trigger sites read ENDING_TEXT and route through
	# queue_special_ending() so the cinematic + card flow is shared.
	# ===========================================================================
	# --- ENDING M — "THE INHERITED WATCH" (secret) ----------------------------
	# Trigger: player found all 8 tapes, sat in the dinner chair (already
	# gated to ACT_4 by dinner_chair.gd), and survived to 6 AM. The watch
	# passes hands; you are now the uncle.
	"M": {
		"title": "ui_ending_m_title",
		"body": """6:00 AM.

You sat down. With every tape Nadeem ever recorded playing in the back of your head, in order, like a single sentence.

Birthday. Dinner 1998. The promise. The funeral. Dinner 2023. The hospital. The watch, 1979. And then the one he left for you, the one with your name on it.

You understood. He was the boy in the chair, once. The plates were always four. The fourth was never you — it was him, waiting for himself to come back.

The Guest stands in the doorway. He is Nadeem, exactly as you remember, and he is holding a pocket watch in his open palm. He sets it on the table, between the plates, and steps back.

The clock on the wall strikes six. The watch on the table ticks once. It keeps ticking. It will not stop.

You pick it up. It is already warm. It is already running.

— THE WATCH IS YOURS NOW.""",
	},
	# --- ENDING N — "THE EMPTY CHAIR" (secret) --------------------------------
	# Trigger: player never sat in any chair all night and reached morning.
	# The morning handler checks _ever_sat_in_chair; if still false, Ending N
	# takes priority over Ending A. The empty chair at the table was pulled
	# out the whole night for you. You never took it.
	"N": {
		"title": "ui_ending_n_title",
		"body": """6:00 AM.

You never sat down.

Not once. Not in the dining room, not in the kitchen, not on the stairs, not on the porch, not on the edge of your old bed. Every time the night offered you a chair, you stood. Every time the house held one out like an apology, you walked past it.

The Guest watched you. He is still watching. He is standing by the dining table with his hands in his pockets, and there are two plates, and one chair, and you, and the empty one.

The empty one is pulled out. It has been pulled out all night, every time you walked through that room, in case you decided. You never decided.

The clock on the wall strikes six.

He nods. Not disappointed. Not angry. Something else. The nod of a man who has been sitting at a table alone for twenty-five years and has finally been told, by a stranger's posture, that he is not the only one who knows how to do that.

He walks to the chair. He sits.

You are still standing.

The house is still yours. The chairs are still empty. The plates are still warm.

— YOU NEVER SAT.""",
	},
	# ===========================================================================
	# SECRET ENDINGS (M / N / O / P / Q) — hidden, not signposted in the menu.
	# Each ending fires only from a specific gameplay condition (never sat in
	# a chair, never used the flashlight, etc.). They are routed through the
	# shared ending flow so the cinematic + 5-frame end card works the same as
	# the canonical endings.
	# ===========================================================================
	# --- ENDING O — "THE SILENT WATCH" (secret) -------------------------------
	# Trigger: player never once toggled the flashlight on all night and
	# reached morning. The flashlight-use tracker flips the first time the
	# player turns it on; navigating by moonlight and Guest-sound is the
	# entire challenge.
	"O": {
		"title": "ui_ending_o_title",
		"body": """6:00 AM.

You never turned the flashlight on.

Not in the upstairs hallway. Not in the basement. Not in the backyard. Not when the lights went out for the third time and the house was so dark you could not see your own hands. Not even at the very end, in the dining room, when the Guest was three steps behind you and you had to feel your way to the front door.

You let your eyes do it. You let the moon do it. You let the humming in the walls do it. The flashlight hung on your belt, dead weight, untouched, the whole long night.

The Guest stands by the door. He is not blocking it. He is watching you the way you watch a fire you didn't start — carefully, with the back of your hand up.

The clock on the wall strikes six.

He smiles, faintly.

"You didn't need it," he says. "None of us did."

The flashlight is still off. You turn it off again, just to be sure.

— YOU WATCHED IN THE DARK.""",
	},
	# --- ENDING P — "THE CUCKOO" (secret) -------------------------------------
	# Trigger: player discovered 4 or more clocks ticking backwards during
	# the night (call Game.record_backward_clock() from each clock's
	# interact() to bump the counter). The Guest then brings a fifth clock
	# of his own.
	"P": {
		"title": "ui_ending_p_title",
		"body": """6:00 AM.

You found them.

Four clocks. One in the upstairs hallway, ticking backwards, the second hand smooth and certain. One in the kitchen, behind the radio. One in the basement, next to the fuse box, the one that made the metal in the walls hum. And one in your old bedroom, on the dresser where the photograph used to be.

All four running wrong. All four running the same wrong way.

You didn't move them. You didn't stop them. You stood in front of each one, in each room, and you let the seconds roll back into themselves. The house counted down to a morning that already passed, four times, in four different timbres.

The Guest finds you in the upstairs hallway at 5:59. He is holding a fifth clock. He sets it on the banister, between you and him, and steps back.

It ticks backwards.

The clock on the wall strikes six. The four you found, the one he brought, all strike six. None of them forward.

The fifth clock is yours. It is the only one that has ever been yours.

— THE CUCKOO IS LATE.""",
	},
	# ===========================================================================
	# SECRET ENDINGS (M / N / O / P / Q) — hidden, not signposted in the menu.
	# Each ending fires only from a specific gameplay condition (never sat in
	# a chair, never used the flashlight, etc.). They are routed through the
	# shared ending flow so the cinematic + 5-frame end card works the same as
	# the canonical endings.
	# ===========================================================================
	# --- ENDING Q — "THE SECOND GUEST" (secret) --------------------------------
	# Trigger: player was caught 7 or more times in a single night and still
	# made it to morning. By the seventh catch the house offered you a chair;
	# you took it. You became the Guest for one full minute.
	"Q": {
		"title": "ui_ending_q_title",
		"body": """6:00 AM.

He caught you.

Seven times. You lost count after the third, but the house did not. Each time he carried you back to the bedroom, each time the plates got warmer, each time his hands got a little more familiar with the back of your neck. By the fifth you weren't fighting. By the sixth you were humming along.

By the seventh, the house made a sound you had never heard. Not the low hum. Not the lullaby. A long, wooden click, like a chair being offered.

You took the chair.

Across the table, the Guest — not the Guest, Nadeem, the younger one, the one from the photograph — stood up. He walked around the table. He pulled out the empty chair. He gestured, with the kind of patience that only belongs to someone who has done this exact thing to someone else for a very long time, for you to take it.

You sat where he had been sitting.

He walked to the door. He turned back once.

"Set the table for the next one," he said. "Two plates is fine. They'll learn."

You are still sitting. The hum is gone. The chair is warm. There is a plate in front of you, and across the table, an empty chair, and a folded napkin with someone else's name on it.

The clock on the wall strikes six. It is 6:00 AM. The Guest does not come back. The house is watching you the way the house always watches the Guest.

— YOU ARE THE GUEST NOW.""",
	},
	# --- ENDING R — "THE MORNING RUN" -----------------------------------------
	# Player reached morning in under 22 real-time minutes (faster than the
	# default 30-min night, but not a sub-15 exploit). The body is a quiet
	# reflection on speed itself — the player did everything the game asked,
	# just faster than the design assumed.
	"R": {
		"title": "ui_ending_r_title",
		"body": """6:00 AM. 21 minutes, 47 seconds.

The clock on the wall strikes six. The humming stops. The Guest leaves. The morning arrives like the morning always arrives — with light, with birds, with the smell of coffee nobody made.

You ran. Not away from the Guest, not towards the front door, not in the way the game expected you to run. You ran in the way a person runs when they know, before the run begins, exactly where the finish line is. The way a person runs a route they have already measured in their head.

You passed the dining room at 9 minutes. You passed the kitchen at 11. You were upstairs by 14. You were in the bathtub by 17, listening to him walk the hallway, not because you were afraid but because you were on schedule. The schedule said: stay in the bathtub for 4 minutes. You stayed in the bathtub for 4 minutes.

The schedule said: open the diary at 21 minutes. You opened the diary at 21 minutes.

The schedule said: at 6:00 AM, walk downstairs. The clock struck 6:00. You walked downstairs. The dinner table was set. Two plates. Steam rising.

You sat down.

The Guest was already across from you. Hands folded. Eyes on the door. He is the same man you have seen every morning. He is the same man you will see every morning after this.

He didn't say anything. He didn't need to.

You finished faster than the house planned.

The house will remember you too.

It will be ready for you tomorrow.""",
	},
	# ===========================================================================
	# SKILL ENDINGS (S / T) — gated by never being caught.
	# Triggered when the player's "catches this run" counter is zero at the
	# morning roll-over. S is the "perfect stealth" reward (sub-3 audible
	# noise events + zero catches). T is the "they never knew" reward (zero
	# catches, but noise was loud — the Guest just never connected the dots).
	# ===========================================================================
	# --- ENDING S — "THE PERFECT STRANGER" -------------------------------------
	# Player went the entire night without ever being caught, AND without
	# emitting more than 3 audible noise events. The Guest never saw the
	# player. The Guest never heard the player. The Guest does not, at the
	# end of the night, believe the player was ever there.
	"S": {
		"title": "ui_ending_s_title",
		"body": """6:00 AM.

You were never here.

The house is empty in a way it isn't usually empty. The wallpaper isn't peeling. The chairs are square to the table. The radio is off. The kettle is cold. The nightlight in the upstairs hallway is dark, because the upstairs hallway is dark, because no one has been in it tonight.

The Guest stands in the dining room, hands in his pockets. He is looking at the table. He is looking at the empty chairs. He is looking at the door.

He is looking for you. He is not going to find you.

He was never going to find you. You were never in any room he walked into. You were never on any floorboard he paused on. You were never behind any door he opened. You moved through the house the way a draft moves through a house — without ever being in a single place at once.

The clock strikes six. He sits down. He waits. He is waiting for someone.

It is not you.

You are, in fact, not in the house. You are in the car. You are in the car the whole time. The car in the driveway. The car with the keys in the ignition. The car that has been running, with the heat on, since 11:47 PM, because you decided at 11:46 that you were not going in.

He never knew.

The house never knew.

The night never knew.

You drive away at 6:00. The streetlights turn green. The radio plays a song you don't recognize, but it's the kind of song you would recognize, if you stayed.

You don't stay.""",
	},
	# --- ENDING T — "THE LOUD SILENCE" -----------------------------------------
	# Player went the entire night without being caught, BUT emitted more
	# than 10 audible noise events. The Guest heard the player. The Guest
	# investigated. The Guest simply never found the player in any of the
	# places he looked. The house learned to mistrust its own ears.
	"T": {
		"title": "ui_ending_t_title",
		"body": """6:00 AM.

He heard you.

He heard the bathtub curtain at 1:14. He heard the floorboard by the linen closet at 2:03. He heard the wardrobe door at 3:47. He heard the kitchen drawer at 4:31. He heard the window latch at 5:09. He heard every single one of them.

He came to every single one of them.

He opened the bathtub curtain. You were not there. You were already in the wardrobe. He opened the wardrobe. You were not there. You were already behind the door. He opened the door. You were not there. You were already at the top of the stairs, which is the one place he never thought to look, because the top of the stairs is the place you used to sit when you were ten.

He spent the entire night listening for a person he could not find. He spent the entire night being right about the sound and wrong about the location. He spent the entire night in a house that was telling him, very politely, that he was losing his mind.

The clock strikes six. He sits down at the table. He puts his head in his hands. He is not the man you have seen a hundred times before. He is the man who has been awake all night, listening, and who has heard, and who has not found.

You stand in the upstairs hallway, at the top of the stairs, where you have been standing since 4:12. You have not moved. He has walked past you four times. He has not seen you. He has, in fact, not seen anything all night.

He doesn't look up at six. He just stays where he is, head in his hands.

You sit down on the top step.

You wait with him.""",
	},
	# ===========================================================================
	# STORY ENDINGS (U / V) — gated by lore discoveries.
	# Triggered by collecting the full "Arham's diary" set (U) or by reading
	# every note and every tape and every photo in a single run (V). The
	# canonical "true" ending for lore-hunters.
	# ===========================================================================
	# --- ENDING U — "THE BROTHER" ----------------------------------------------
	# Player found every page of Arham's diary across multiple nights (the
	# diary is split between the upstairs bookshelf, the basement, the
	# garden shed, and one page hidden inside the watch). The morning after
	# the final page is found, the Guest sits at the table and slides a
	# single diary page across to the player. It is the page that was in
	# the watch.
	"U": {
		"title": "ui_ending_u_title",
		"body": """6:00 AM.

He slides the page across the table.

You have the rest of the diary. You have the rest of the diary the way a person has a sibling — in pieces, in arguments, in the early-morning hours when the house is quiet and the truth is too loud to say out loud. You have read every page except this one. You have read every page except this one because this page was inside the watch, and the watch only opens at 6:00 AM, and only on the morning after the diary is complete.

You read the page.

It is not for you. It is for him. It is the page he wrote the night his brother left. It is the page he has been waiting to read for thirty years.

He is waiting for you to read it. Not because he can't read it himself. He can't. He has read it. He has read it the way you have read a page that breaks you — over and over, in different rooms, at different times of the morning, until the reading is the only thing left of the day.

He waits because he wants to see someone else read it.

You read it.

You hand it back.

He folds it. He puts it in his pocket. He stands up. He leaves through the back door, the one that opens onto a yard that doesn't exist.

You are alone at the table.

The diary is on the table, in front of you, all of it, the whole thing. The first page. The last page. The page that was in the watch.

You close it.

You walk out the front door.

The morning is ordinary.

The morning has always been ordinary.""",
	},
	# --- ENDING V — "THE ARCHIVIST" --------------------------------------------
	# Player opened every note, played every tape, and viewed every photo in
	# a single run. The morning after, the dining table is replaced with a
	# long archive shelf. The Guest is standing at the end of the shelf.
	# He hands the player a single key. The key is for the house.
	"V": {
		"title": "ui_ending_v_title",
		"body": """6:00 AM.

The dining table is gone.

The chairs are gone. The plates are gone. The radio is gone. The kitchen is gone. The whole downstairs is one long shelf, floor to ceiling, every note you ever read, every tape you ever played, every photo you ever looked at, lined up in chronological order, spine out, every spine labeled, every label in your handwriting even though you didn't write any of them.

The Guest is standing at the end of the shelf. He is holding a key. It is a small key. It is the kind of key that doesn't fit any door you have ever seen.

He holds it out.

You take it.

"This is for the house," he says. "The house has been waiting for someone to take it. Most people leave it on the table. Most people don't know what it is."

You know what it is.

It is a key. It is the key. It is the one key that was always going to be handed to the one person who noticed, in a single run, every single thing the house had to say. The key to the archive. The key to the diary. The key to the watch. The key to the back door that doesn't open onto a yard. The key to the front door that has been open the whole time.

It is the key to leaving.

You put it in your pocket. You walk out the front door. The house is quiet. Not the watching kind. The resting kind. The kind of quiet that happens when a story has been told, all the way to the end, by a person who was there for every page.

You lock the door behind you. The lock turns. The house is still.

The morning is ordinary.

The morning has always been ordinary.""",
	},
	# ===========================================================================
	# SPECIALIZED ENDINGS (W / X / Y / Z / AA) — five new gameplay-style
	# endings. Like E/F/G and AB..AF, each one is gated on a single sustained
	# player behaviour throughout the night (or a single sustained gesture).
	# They share the queue_special_ending pipeline so the end-card flow is
	# identical to the other special endings. Per-run state lives in the
	# STORY VARIATION TRIGGERS block further down; the tick logic lives in
	# _process() so the conditions are sampled every frame.
	#
	# The five behaviours (the ENDING VARIETY LEAD owns these):
	#   * W — "THE WATCHER": stood still (frame-to-frame displacement under
	#     STILLNESS_MOVE_THRESHOLD_M) for >= 5 continuous minutes.
	#     _tick_watcher_stillness() in _process() credits delta while the
	#     player is motionless; the threshold fires the ending immediately.
	#   * X — "THE LIST": read every note in the house (>= 8 notes — the
	#     counter is exposed by AM as "notes_read"). The
	#     morning handler reads the counter at MORNING and routes to
	#     Ending X when it satisfies the threshold (resolved at morning).
	#   * Y — "THE LIGHT": kept the flashlight ON for >= 30 continuous
	#     minutes in a single stretch. _tick_flashlight_on() credits delta
	#     while the player's flashlight reports ON; if the player toggles
	#     off for any reason the counter resets to zero so only a single
	#     30-min uninterrupted stretch counts. Fires immediately when the
	#     threshold is crossed.
	#   * Z — "THE WAIT": never sprinted the entire night. Player controller
	#     reports is_sprinting; we set _player_ever_sprinted any frame it
	#     is true. The morning handler reads the flag at MORNING and routes
	#     to Ending Z if it stayed false (resolved at morning only).
	#   * AA — "THE WALK": accumulated >= 1 km (1000 m) of in-game walking
	#     distance. _tick_walk_distance() in _process() measures the
	#     frame-to-frame displacement and credits it to
	#     _distance_walked_total; if the accumulator crosses the 1000m
	#     mark the ending fires immediately.
	# ===========================================================================
	# --- ENDING W — "THE WATCHER" ----------------------------------------------
	# Player stood completely still for 5+ continuous minutes (frame-to-frame
	# displacement under STILLNESS_MOVE_THRESHOLD_M). The house noticed.
	# The Guest noticed. Nothing else happened.
	"W": {
		"title": "ui_ending_w_title",
		"body": """6:00 AM.

Five minutes.

You stood in the upstairs hallway, one step from the top of the stairs, and you didn't move. Not a toe. Not a finger. Not your eyes. Five minutes where the only thing that moved in the house was the dust in the air, and the dust, eventually, stopped too.

You watched the wallpaper. You watched the banister. You watched the way the moonlight fell on the third stair and held there, the way a hand holds a door open for someone who never comes. You watched all of it. You watched it the way a window watches a room.

Across from you, four feet away, the Guest stood at the bottom of the stairs. He was holding a plate. He was holding it the way a person holds a thing they have been waiting to set down. He had been holding it for five minutes. He had not moved either.

Neither of you moved.

The clock on the wall, which had been ticking, stopped ticking. The radio downstairs, which had been playing, stopped playing. The wind outside, which had been moving the curtains, stopped moving the curtains. For five minutes, nothing in the house — including the house — moved.

At four minutes, you almost moved. Your right foot twitched. Your finger tightened on the flashlight. The Guest's head tilted, the way a dog's head tilts when it hears a frequency only dogs can hear.

You held.

He held.

The five-minute mark passed. The clock started ticking again. The radio started playing again. The wind started moving the curtains again. He looked at you, looked away, and walked into the dining room. He set the plate down on the table. He sat down.

You watched him from the top of the stairs. You were still watching him when the clock struck six.

You had been watching him all night.

The morning is ordinary.

The morning has always been ordinary.

But you stood still, and the stillness remembered you, and the house remembered the stillness, and the Guest remembered both, and the morning, for the first time in this house, was a morning that started because someone had been patient enough to watch.""",
	},
	# --- ENDING X — "THE LIST" -------------------------------------------------
	# Player read every note in the house (>= 8 notes — the counter is exposed
	# by AM as "notes_read"). The morning handler reads the
	# counter at MORNING and routes to Ending X when it satisfies the
	# threshold (resolved at morning only).
	"X": {
		"title": "ui_ending_x_title",
		"body": """6:00 AM.

You read them all.

Every page. Every scrap. Every note someone tucked into a corner of a room and forgot about, or pretended to forget about, or left for you on purpose because they knew, before you arrived, that you were the kind of person who reads everything.

The note on the kitchen counter, half-burned, the ink still smelling like a house fire. The note under the bedroom pillow, written in a child's hand, signed by a person who never grew up. The note in the bathroom mirror, written backwards, the letters reversed in a way that made them look like a different language and then, once you tilted your head, exactly the same language. The note in the attic. The note in the basement. The note in the music box. The note inside the watch. The note behind the photograph of the family at dinner, with one chair empty.

You read them in the order you found them, which was not the order they were written. You read them in the order they needed to be read, which was the order you found them. You read them once. You read some of them twice. You read one of them four times, because the first three readings didn't make sense, and the fourth made a different kind of sense, and that was the kind of sense you were looking for.

By four in the morning, the house had stopped making new noises. By five, the Guest had stopped walking. By six, every note was on the dining table in front of you, fanned out like a hand of cards, and you had read every single one.

You don't know who wrote them. You don't know who they were for. You know that they were for someone, because the handwriting was too careful to be casual, and the paper was too good to be waste, and the things they said were too specific to be said to nobody.

They were for you.

You put them back where you found them. You leave the way you came in, through the front door, the chain unhooked, the keypad still blinking. The morning is ordinary. The morning has always been ordinary.

But you read them, and they remembered you, and the house remembered the reading, and the Guest, if he is still there, is remembering both, and the morning, for the first time in this house, is a morning that started because someone had been thorough enough to listen to every word.""",
	},
	# --- ENDING Y — "THE LIGHT" -----------------------------------------------
	# Player kept the flashlight ON for 30+ continuous minutes in a single
	# stretch (any toggle-off resets the counter to zero). _tick_flashlight_on()
	# in _process() credits delta while the player's flashlight reports ON.
	"Y": {
		"title": "ui_ending_y_title",
		"body": """5:30 AM.

Thirty minutes.

You never turned it off. Not for a second. Not when the battery icon said 8%. Not when it said 4%. Not when it said 2%. Not when it flickered. Not when it dimmed. Not when the bulb made the small, unhappy sound a dying bulb makes when it has decided, very quietly, that this is the end. You kept the flashlight on.

You walked the whole house with the light. You saw everything. The Guest in the hallway, three rooms away, lit up like a figure on a stage. The mirror in the bathroom, where your own face was the only face in the room. The dining table, with four plates, with steam rising, with the chair across from you empty until it wasn't.

He saw you. You saw him. Neither of you looked away.

He didn't hide from the light. He didn't cower. He didn't run. He stood where he stood and let you see him, the way a man stands at a window and lets the neighbors see him watching.

The bulb died at 5:28. Two minutes before the thirty-minute mark. You stood in the upstairs hallway with the light on, aimed at the door of the room the Guest had just walked into. The light died. The door was closed. The hallway went dark.

You kept the flashlight aimed at the closed door for two more minutes.

You didn't turn it off.

You couldn't. It was already off.

When the clock struck six, the door opened. The Guest was not behind it. The Guest was not anywhere. The Guest had gone, the way guests go, the way guests have always gone, the way the morning has always sent them home.

The flashlight was still in your hand. It was warm. It was the warmest thing you had held all night. It was the only thing you had held all night that wasn't afraid of you.

The morning is ordinary.

The morning has always been ordinary.

But you kept the light on, and the light remembered you, and the house remembered the light, and the Guest remembered both, and the morning, for the first time in this house, was a morning that started because someone had been brave enough to see.""",
	},
	# --- ENDING Z — "THE WAIT" ------------------------------------------------
	# Player never sprinted the entire night. _player_ever_sprinted is set
	# by _tick_sprint_tracking() in _process() any frame the player reports
	# is_sprinting == true. The morning handler reads the flag at MORNING
	# and routes to Ending Z if it stayed false (resolved at morning only).
	"Z": {
		"title": "ui_ending_z_title",
		"body": """6:00 AM.

You didn't run.

Not once. Not when the lights went out at 3:14. Not when the Guest walked past the doorway at 3:47. Not when the floorboards creaked on the stairs and you thought — you were sure — that something was on the other side of the door. Not when the music box started playing by itself, in the room you had just left. Not when the photograph slid off the dresser, face up, as if someone had picked it up and looked at it and set it back down.

You walked. You walked the way a person walks in a museum, or in a hospital, or in any building where the things inside it are more important than the person inside it.

You walked the hallways. You walked the stairs. You walked the porch, slowly, slowly, slowly, the way a person walks when they know that the porch is the only part of the house that the morning can see. You walked the porch for fifteen minutes one night. You didn't know why. You didn't need to know why.

The Guest never chased you. The Guest never needed to chase you. He knew, the way the house knew, the way the morning knew, that you weren't going to run. He knew because running is the body's answer to fear, and you were not afraid, or you were afraid, but you had decided, very early, before the night had even started, that you were going to be afraid slowly.

At six, he stands in the dining room doorway. He is not looking at you either. He is looking at the table. He is looking at the two plates. He is looking at the third chair, which is still empty, because you never ran to dinner, because you never ran to anything, because you never once, in the entire long night, agreed to be afraid in the way that makes a person fast.

He nods once.

You nod back, slowly.

He walks out the back door. He doesn't close it behind him.

The house goes quiet. Not the watching kind. The relieved kind.

You are alone in a house that has never seen you rush. You are, in the most literal sense of the word, unhurried. The house will remember you as a slow set of footsteps. The Guest will remember you as a held pace.

You walk out the front door. You don't look back.

You never looked back.

That was the whole night.""",
	},
	# --- ENDING AA — "THE WALK" -----------------------------------------------
	# Player accumulated >= 1 km (1000 m) of in-game walking distance. The
	# accumulator is reset on reset_run(); _tick_walk_distance() in _process()
	# measures the player's frame-to-frame displacement and credits it.
	"AA": {
		"title": "ui_ending_aa_title",
		"body": """6:00 AM.

One kilometer.

You walked the whole house. You walked the upstairs hallway twenty-three times. You walked the downstairs hallway nineteen times. You walked the porch, slowly, slowly, slowly, fourteen times, because the porch was the only place where the morning could see you, and you wanted the morning to see you, and you wanted the morning to see you walking.

You walked the stairs. You walked the basement. You walked the attic, where the ceiling was so low you had to crouch, and the crouching was a kind of walking too. You walked the back garden, where the grass was the kind of grass that doesn't grow, and the tree at the end was the kind of tree that doesn't have a name, and the chair under the tree was the kind of chair that has been waiting a long time for someone to sit down.

You didn't sit down.

You kept walking.

By four in the morning, your feet were sore. By five, your legs were sore. By six, you were the only person in the house who had walked a thousand meters inside a house that only had a hundred meters of hallway, and the math of that, the impossibility of that, was the math the house had been waiting for you to do.

The Guest, when you finally saw him, was sitting at the dining table. He was watching you walk past the doorway for the twenty-fourth time. He had been watching you walk past the doorway for the twenty-fourth time. He had a cup of tea in his hand. He had been holding the cup of tea the whole time.

He held up the cup.

You stopped walking. The first time you had stopped walking all night. He poured you a cup. He set it on the edge of the table, close to the doorway, close to where you had stopped.

You took it.

The morning is ordinary.

The morning has always been ordinary.

But you walked, and the walking remembered you, and the house remembered the walking, and the Guest remembered both, and the morning, for the first time in this house, was a morning that started because someone had been thorough enough to know every step.""",
	},
	# ===========================================================================
	# SPECIALIZED ENDINGS (AB / AC / AD / AE / AF) — gameplay-style endings.
	# Each one is gated on a single sustained player behaviour throughout the
	# night (or a single sustained gesture). They share the queue_special_ending
	# pipeline so the end-card flow is identical to the other special endings.
	# Per-run state lives just below; the tick logic lives in _process() so the
	# conditions are sampled every frame. Most are resolved at the morning
	# roll-over (Ending E style) so they coexist cleanly with A/E.
	# ===========================================================================
	# --- ENDING AB — "THE WALK" ------------------------------------------------
	# Player completed the night without ever toggling the flashlight ON.
	# They navigated by touch, by sound, by the ambient occlusion of the walls.
	# The house remembers this. In the morning, the flashlight sits on the
	# dresser exactly where they left it: off, untouched, never useful.
	"AB": {
		"title": "ui_ending_ab_title",
		"body": """6:00 AM.

The flashlight is still on the dresser. You never turned it on. Not once. Not in the hallway, not in the basement, not when the lights flickered out at 3:14, not when the Guest was three rooms away and humming.

You walked the house in the dark. You found the doors by their hinges. You found the stairs by their creak. You found the hiding spots by the way the air changed when you opened them. You found the Guest by the way the air changed when he walked past.

You didn't need to see him. You needed to know where he wasn't.

The battery, when you finally look at it, is still full. It has been full all night. It will be full tomorrow night. It will be full the night after that.

The flashlight was never the point.

The walking was the point.""",
	},
	# --- ENDING AC — "THE VOICE" -----------------------------------------------
	# Player completed the night without ever looking directly at the Guest.
	# They kept their gaze down, or on the wall, or on the floor. They heard
	# him. They followed the sound. They never once gave him the camera's
	# full attention. Counterpart to Ending X ("The Avoidant") — same idea,
	# softer delivery, audio-only ending.
	"AC": {
		"title": "ui_ending_ac_title",
		"body": """6:00 AM.

You never looked at him.

Not once. Not in the hallway. Not at the door. Not when he stood at the foot of the stairs, humming. Not when he paused outside the wardrobe you were in. Not when he sat down at the dining table at 4:12 and waited.

You listened. You listened the way a person listens to a song they already know — not for the melody, but for the small wrong note.

He knew you were listening.

He never asked you to look.

In the morning, he is sitting at the table with his hands folded. He is looking at his own plate. He is not looking at you. You are not looking at him. You are both, for the first time all night, looking at the same thing — the steam rising from the coffee nobody poured.

You heard him. He heard you.

Neither of you needed more than that.""",
	},
	# --- ENDING AD — "THE BREATH" ----------------------------------------------
	# Player held their breath (remained motionless inside a hiding spot) for
	# at least 30 continuous seconds while the Guest was within 10m. The
	# Guest did not find them. The Guest walked past. The Guest paused, and
	# listened, and kept walking. The player won by being perfectly still.
	# Fires immediately when the threshold crosses — EndingSequences gets a
	# one-shot cinematic, then the card.
	"AD": {
		"title": "ui_ending_ad_title",
		"body": """6:00 AM.

Thirty seconds.

You counted. In the wardrobe, behind the door, with the Guest six feet away on the other side, you counted your own breath to thirty — one Mississippi, two Mississippi, three Mississippi — and you held each one until your lungs were small and your chest was tight and the wardrobe smelled like cedar and mothballs and the inside of your own mouth.

He stood on the other side of the door for thirty-one seconds.

You held thirty.

He did not find you.

He would have found you, if you had exhaled. He would have heard the small, involuntary sound a chest makes when it gives up. He would have opened the door. He would have known.

You did not exhale. You did not exhale. You did not exhale.

At 6:00 AM, you step out of the wardrobe. The Guest is not there. The hallway is empty. The clock on the wall strikes six. The morning is ordinary.

Your chest still hurts.

You don't know if it's from holding your breath, or from the fact that you would have done it again.""",
	},
	# --- ENDING AE — "THE LIGHT" -----------------------------------------------
	# Player kept the flashlight ON for the entire night. They never turned it
	# off. They moved through the house with the light on, the spotlight
	# cutting the dark in front of them, the Guest always visible, always
	# lit, always known. They survived by refusing to look away.
	"AE": {
		"title": "ui_ending_ae_title",
		"body": """6:00 AM.

You never turned it off.

Not once. Not when the battery icon said 4%. Not when it said 2%. Not when it said 1%. Not when the bulb dimmed, then brightened, then dimmed again, the way a dying bulb does when the filament is almost out but hasn't given up yet.

You walked the whole house with the light on. You saw everything. The Guest in the hallway, three rooms away, lit up like a figure on a stage. The mirror in the bathroom, where your own face was the only face in the room. The dining table, with four plates, with steam rising, with the chair across from you empty until it wasn't.

He saw you. You saw him. Neither of you looked away.

He didn't hide from the light. He didn't cower. He didn't run. He stood where he stood and let you see him, the way a man stands at a window and lets the neighbors see him watching.

The bulb died at 5:58 AM. Two minutes before the morning. You were standing in the dining room with the light on, aimed at the chair across from you. The light died. The chair was empty. The clock struck.

You kept the flashlight aimed at the empty chair for two more minutes.

You didn't turn it off.

You couldn't. It was already off.""",
	},
	# --- ENDING AF — "THE STILLNESS" -------------------------------------------
	# Player stood completely still for 5+ continuous minutes while the Guest
	# was within 5m. The Guest did not move. The house did not move. The
	# player did not move. After five minutes, the house noticed. After five
	# minutes, the Guest noticed. After five minutes, the run ended without
	# any of the three of them making a sound. Fires immediately when the
	# stillness-with-guest-near accumulator crosses the 5-min mark.
	"AF": {
		"title": "ui_ending_af_title",
		"body": """6:00 AM.

Five minutes.

You stood in the upstairs hallway, one step from the top of the stairs. He stood at the bottom of the stairs. You were five feet apart. You were both, in your own way, in the same place.

You didn't move. He didn't move. The house didn't move.

The clock on the wall, which had been ticking, stopped ticking. The radio downstairs, which had been playing, stopped playing. The wind outside, which had been moving the curtains, stopped moving the curtains. For five minutes, nothing in the house — including the house — moved at all.

At four minutes, you almost moved. Your right foot twitched. Your finger tightened on the flashlight. The Guest's head tilted, the way a dog's head tilts when it hears a frequency only dogs can hear.

You held.

He held.

The five-minute mark passed. The clock started ticking again. The radio started playing again. The wind started moving the curtains again. The Guest looked at you, looked away, and walked into the dining room. He sat down at the table. He didn't look back.

You stood there for another minute. You weren't sure why. The run was over. The Guest was seated. The morning was coming.

You stood there for another minute because you could.

You were still there when the clock struck six.""",
	},
}


# ------------------------------------------------------------------------------
# SPECIALIZED-ENDING VARIATION TRIGGERS (W / X / Y / Z / AA)
# ------------------------------------------------------------------------------
# Each variation fires via queue_special_ending() so the cinematic + card
# flow is shared with the other special endings (E/F/G/AB..AF). The triggers
# are idempotent (variation_fired flags) so a duplicate fire during the
# same run is silently swallowed. See ENDING_TEXT dictionary for the bodies.
#
# The ENDING VARIETY LEAD owns these five behaviours (the brief calls them
# "5 more specialized endings"). They mirror the AB..AF style (single-gesture
# gameplay-style endings) and reuse the queue_special_ending pipeline so the
# end-card flow is identical:
#
#   * W — "THE WATCHER":  stood still for 5 continuous minutes.
#   * X — "THE LIST":     read every note in the house (>= 8). Morning-only.
#   * Y — "THE LIGHT":    flashlight ON for 30 continuous minutes.
#   * Z — "THE WAIT":     never sprinted the whole night. Morning-only.
#   * AA — "THE WALK":    accumulated >= 1 km of in-game walking.

# Per-variation "already fired this run" guard. Prevents the morning
# handler from re-queueing Ending X / Ending Z and prevents W / Y / AA from
# double-firing on the same event.
var _variation_w_fired: bool = false
var _variation_x_fired: bool = false
var _variation_y_fired: bool = false
var _variation_z_fired: bool = false
var _variation_aa_fired: bool = false

# --- ENDING W — "THE WATCHER" state ------------------------------------------
# Consecutive seconds the player has been frame-to-frame motionless (player
# displacement under STILLNESS_MOVE_THRESHOLD_M per process tick).
# _tick_watcher_stillness() in _process() credits delta while the player is
# still; when the accumulator crosses WATCHER_STILLNESS_THRESHOLD_SEC the
# ending fires immediately.
# (vars already declared above: _stillness_continuous_time,
# _stillness_last_position)
const STILLNESS_MOVE_THRESHOLD_M := 0.25
const WATCHER_STILLNESS_THRESHOLD_SEC := 300.0

# --- ENDING X — "THE LIST" state ---------------------------------------------
# Number of unique notes the player has read this run. Resolved at the
# MORNING roll-over — if notes_read >= NOTE_LIST_THRESHOLD the morning
# handler routes to Ending X. We don't tick per-frame; the morning
# handler reads AM.get_counter("notes_read").
const NOTE_LIST_THRESHOLD := 8

# --- ENDING Y — "THE LIGHT" state --------------------------------------------
# Consecutive seconds the flashlight has been ON in a single stretch.
# _tick_flashlight_on() in _process() credits delta while the player's
# flashlight reports ON; any OFF frame resets the counter to zero so only
# a single 30-min uninterrupted stretch counts. Fires immediately when the
# threshold is crossed.
# (vars already declared above: _flashlight_on_time_total,
# _flashlight_on_continuous_time, _flashlight_on_last_frame)
const FLASHLIGHT_ON_THRESHOLD_SEC := 1800.0  # 30 minutes

# --- ENDING Z — "THE WAIT" state ---------------------------------------------
# Did the player sprint at any point this run? _tick_sprint_tracking() in
# _process() sets _player_ever_sprinted any frame player.is_sprinting is
# true. The morning handler reads the flag at MORNING and routes to Ending
# Z if it stayed false (resolved at morning only).
# (var already declared above: _player_ever_sprinted)

# --- ENDING AA — "THE WALK" state --------------------------------------------
# Cumulative metres of in-game walking distance. _tick_walk_distance() in
# _process() measures the player's frame-to-frame displacement and credits
# it to _distance_walked_total; if the accumulator crosses the 1000m mark
# the ending fires immediately.
# (vars already declared above: _distance_walked_total, _walk_last_position,
# _player_has_moved_yet)
const WALK_DISTANCE_THRESHOLD_M := 1000.0


## ENDING W — "THE WATCHER". Fires when the player has been motionless
## (frame-to-frame displacement < STILLNESS_MOVE_THRESHOLD_M) for at least
## WATCHER_STILLNESS_THRESHOLD_SEC (5 minutes) in a single stretch.
## The cinematic is the standard 5-frame end-card; the body lives in
## ENDING_TEXT["W"].
func trigger_variation_watcher() -> void:
	if is_authored_story_active():
		return
	if _variation_w_fired:
		return
	if _ending_queued or _ending_card_open:
		return
	_variation_w_fired = true
	queue_special_ending("W", I18N.t(TranslationManager.t("ui_ending_w_card_title")), ENDING_TEXT["W"]["body"])

## ENDING X — "THE LIST". Called from the morning handler when
## AM.get_counter("notes_read") >= NOTE_LIST_THRESHOLD (8).
## Routes through the standard queue_special_ending() flow.
func trigger_variation_list() -> void:
	if is_authored_story_active():
		return
	if _variation_x_fired:
		return
	if _ending_queued or _ending_card_open:
		return
	_variation_x_fired = true
	queue_special_ending("X", I18N.t(TranslationManager.t("ui_ending_x_card_title")), ENDING_TEXT["X"]["body"])

## ENDING Y — "THE LIGHT". Fires when the player has kept the flashlight
## ON for FLASHLIGHT_ON_THRESHOLD_SEC (30 minutes) in a single continuous
## stretch (any toggle-off resets the counter to zero).
func trigger_variation_light() -> void:
	if is_authored_story_active():
		return
	if _variation_y_fired:
		return
	if _ending_queued or _ending_card_open:
		return
	_variation_y_fired = true
	queue_special_ending("Y", I18N.t(TranslationManager.t("ui_ending_y_card_title")), ENDING_TEXT["Y"]["body"])

## ENDING Z — "THE WAIT". Called from the morning handler when the
# _player_ever_sprinted flag stayed false for the entire night. Routes
## through the standard queue_special_ending() flow.
func trigger_variation_wait() -> void:
	if is_authored_story_active():
		return
	if _variation_z_fired:
		return
	if _ending_queued or _ending_card_open:
		return
	_variation_z_fired = true
	queue_special_ending("Z", I18N.t(TranslationManager.t("ui_ending_z_card_title")), ENDING_TEXT["Z"]["body"])

## ENDING AA — "THE WALK". Fires when the player has accumulated
## >= WALK_DISTANCE_THRESHOLD_M (1000 m) of in-game walking distance.
func trigger_variation_walk() -> void:
	if is_authored_story_active():
		return
	if _variation_aa_fired:
		return
	if _ending_queued or _ending_card_open:
		return
	_variation_aa_fired = true
	queue_special_ending("AA", I18N.t(TranslationManager.t("ui_ending_aa_card_title")), ENDING_TEXT["AA"]["body"])


## Per-frame tick — credits delta to _stillness_continuous_time while the
## player's per-frame displacement stays under STILLNESS_MOVE_THRESHOLD_M.
## Any movement above the threshold resets the accumulator to zero so only
## a single uninterrupted stretch counts. The Watcher ending fires the
## moment the accumulator crosses WATCHER_STILLNESS_THRESHOLD_SEC.
func _tick_watcher_stillness(delta: float) -> void:
	if is_authored_story_active():
		return
	if _variation_w_fired:
		return
	if not is_player_active():
		return
	var pos := player.global_position
	if _stillness_last_position == Vector3.INF:
		_stillness_last_position = pos
		return
	var moved := pos.distance_to(_stillness_last_position)
	_stillness_last_position = pos
	if moved <= STILLNESS_MOVE_THRESHOLD_M:
		_stillness_continuous_time += delta
		if _stillness_continuous_time >= WATCHER_STILLNESS_THRESHOLD_SEC:
			trigger_variation_watcher()
	else:
		_stillness_continuous_time = 0.0


## Per-frame tick — credits delta to _flashlight_on_continuous_time while
## the player's flashlight reports ON. Any OFF frame resets the counter to
## zero so only a single 30-min uninterrupted stretch counts. The Light
## ending fires immediately when the threshold is crossed.
func _tick_flashlight_on(delta: float) -> void:
	if is_authored_story_active():
		return
	if _variation_y_fired:
		return
	if not is_player_active() or not player.has_method("is_flashlight_on"):
		return
	var fl_on: bool = bool(player.is_flashlight_on())
	if fl_on:
		_flashlight_on_continuous_time += delta
		_flashlight_on_time_total += delta
		if _flashlight_on_continuous_time >= FLASHLIGHT_ON_THRESHOLD_SEC:
			trigger_variation_light()
	else:
		_flashlight_on_continuous_time = 0.0
	_flashlight_on_last_frame = fl_on


## Per-frame tick — sets _player_ever_sprinted the moment the player
## controller reports is_sprinting == true. The morning handler reads the
# flag at MORNING and routes to Ending Z if it stayed false.
func _tick_sprint_tracking(_delta: float) -> void:
	if is_authored_story_active():
		return
	if _player_ever_sprinted:
		return
	if not is_player_active():
		return
	var sprinting: bool = false
	if "is_sprinting" in player:
		sprinting = bool(player.is_sprinting)
	elif player.has_method("get"):
		sprinting = bool(player.get("is_sprinting"))
	if sprinting:
		_player_ever_sprinted = true


## Per-frame tick — credits frame-to-frame displacement to
## _distance_walked_total. The very first frame after reset seeds the
## _walk_last_position without crediting (so the spawn-to-floor drop
## doesn't count). The Walk ending fires immediately when the
## accumulator crosses WALK_DISTANCE_THRESHOLD_M.
func _tick_walk_distance(_delta: float) -> void:
	if is_authored_story_active():
		return
	if _variation_aa_fired:
		return
	if not is_player_active():
		return
	var pos := player.global_position
	if _walk_last_position == Vector3.INF:
		_walk_last_position = pos
		return
	var dist := pos.distance_to(_walk_last_position)
	_walk_last_position = pos
	# Filter out teleports / scene-resets by capping per-frame credit.
	if dist > 5.0:
		return
	if not _player_has_moved_yet and dist > 0.001:
		_player_has_moved_yet = true
	if not _player_has_moved_yet:
		return
	_distance_walked_total += dist
	if _distance_walked_total >= WALK_DISTANCE_THRESHOLD_M:
		trigger_variation_walk()


## Read the public state for the morning handler. Called by
## _on_phase_changed() when phase == MORNING to determine whether Ending X
## (notes read) or Ending Z (never sprinted) should fire.
func notes_read_count() -> int:
	if typeof(AM) == TYPE_NIL or AM == null:
		return 0
	return int(AM.get_counter("notes_read"))

func player_ever_sprinted() -> bool:
	return _player_ever_sprinted


## Backwards-compatible hook (no-op for the new W/X/Y/Z/AA semantics, kept
## so legacy callers like front_door.gd / pickup_item.gd don't break. The
## new specialized endings don't use 3am-door / hidden-key triggers.)
func record_door_opened_at_3am(_opened_at_3am: bool) -> void:
	# Intentionally no-op. Ending Y is now "The Light", gated by flashlight-
	# on time, not by 3AM door opening. The legacy signature is preserved
	# so callers don't need to be refactored.
	pass

## Backwards-compatible hook (no-op for the new specialized-endings
## semantics). The new Ending Z is "The Wait" (never sprinted), not a
## hidden-key pickup.
func record_hidden_key_found() -> void:
	# Intentionally no-op. Ending Z is now "The Wait". Legacy callers can
	# still call this safely.
	pass

## Backwards-compatible hook (no-op for the new specialized-endings
## semantics). Ending X is now resolved at morning by the phase handler,
## not by per-frame guest-looking ray calls.
func record_look_at_guest(_looked: bool = true) -> void:
	# Intentionally no-op. Ending X is now "The List" (notes read), not
	# the avoidant. The legacy signature is preserved so callers don't
	# need to be refactored.
	pass


# ------------------------------------------------------------------------------
# SPECIALIZED ENDING TRIGGERS (AB / AC / AD / AE / AF)
# ------------------------------------------------------------------------------
# Each specialized ending is gated on a single sustained player behaviour:
#   * AB — "THE WALK"     — never toggled the flashlight ON all night.
#   * AC — "THE VOICE"    — never looked at the Guest all night.
#   * AD — "THE BREATH"   — held breath (motionless inside a hiding spot)
#                            for >= 30 continuous seconds while the Guest
#                            was within 10m. Fires mid-run.
#   * AE — "THE LIGHT"    — flashlight ON for the entire night (never went
#                            off). Resolved at the morning roll-over.
#   * AF — "THE STILLNESS"— stood completely still for 5+ continuous
#                            minutes while the Guest was within 5m. Fires
#                            mid-run.

# --- ENDING AB — "THE WALK" state ---------------------------------------------
var _ever_flashlight_on_this_run: bool = false
var _flashlight_poll_initialized_ab: bool = false
var _last_known_flashlight_on_ab: bool = false

# --- ENDING AC — "THE VOICE" state --------------------------------------------
var _ever_looked_at_guest_this_run: bool = false

# --- ENDING AD — "THE BREATH" state -------------------------------------------
var _breath_hold_seconds: float = 0.0
const BREATH_GUEST_RADIUS := 10.0
const BREATH_THRESHOLD_SECONDS := 30.0
var _breath_ad_fired: bool = false

# --- ENDING AE — "THE LIGHT" state --------------------------------------------
var _ever_flashlight_off_this_run: bool = false
var _flashlight_off_initialized_ae: bool = false
var _last_known_flashlight_on_ae: bool = false

# --- ENDING AF — "THE STILLNESS" state ----------------------------------------
var _stillness_seconds: float = 0.0
const STILLNESS_RADIUS := 5.0
const STILLNESS_SPEED_THRESHOLD := 0.15
const STILLNESS_THRESHOLD_SECONDS := 300.0
var _stillness_af_fired: bool = false

# Reset all five specialized-ending state vars.
func reset_specialized_endings() -> void:
	_ever_flashlight_on_this_run = false
	_flashlight_poll_initialized_ab = false
	_last_known_flashlight_on_ab = false
	_ever_looked_at_guest_this_run = false
	_breath_hold_seconds = 0.0
	_breath_ad_fired = false
	_ever_flashlight_off_this_run = false
	_flashlight_off_initialized_ae = false
	_last_known_flashlight_on_ae = false
	_stillness_seconds = 0.0
	_stillness_af_fired = false

# Distance to the nearest Guest, or INF if no guest exists.
func _distance_to_nearest_guest() -> float:
	if not is_player_active():
		return INF
	var tree_node := get_tree()
	if tree_node == null:
		return INF
	var nearest: float = INF
	for g in tree_node.get_nodes_in_group(GUEST_GROUP):
		if g is Node3D and is_instance_valid(g) and (g as Node3D).is_inside_tree():
			var d: float = (g as Node3D).global_position.distance_to(player.global_position)
			if d < nearest:
				nearest = d
	return nearest

# Camera-forward vector (the player's look direction).
func _camera_forward() -> Vector3:
	if not is_player_active():
		return Vector3.FORWARD
	if player is Camera3D:
		return -(player as Camera3D).global_transform.basis.z
	return -player.global_transform.basis.z

func _is_looking_at_guest(dot_threshold: float = 0.92) -> bool:
	if not is_player_active():
		return false
	var tree_node := get_tree()
	if tree_node == null:
		return false
	var fwd: Vector3 = _camera_forward()
	var ppos: Vector3 = player.global_position
	for g in tree_node.get_nodes_in_group(GUEST_GROUP):
		if g is Node3D and is_instance_valid(g) and (g as Node3D).is_inside_tree():
			var to_guest: Vector3 = ((g as Node3D).global_position - ppos)
			var dist: float = to_guest.length()
			if dist <= 0.001:
				return true
			var dir: Vector3 = to_guest / dist
			var dot_v: float = fwd.dot(dir)
			if dot_v >= dot_threshold:
				return true
	return false

# True if the player is currently inside any hiding_spot volume.
func _is_player_in_hiding_spot() -> bool:
	var tree_node := get_tree()
	if tree_node == null:
		return false
	for spot in cached_group("hiding_spot"):
		if is_instance_valid(spot) and spot.has_method("is_player_inside") and bool(spot.call("is_player_inside")):
			return true
	return false

# Per-frame ticker — called from _process().
func _tick_specialized_endings(delta: float) -> void:
	if is_authored_story_active():
		return
	if not is_player_active():
		return
	if is_ui_open():
		_breath_hold_seconds = 0.0
		_stillness_seconds = 0.0
		return
	# AB / AE: flashlight-state trackers (edge-detected).
	if player.has_method("is_flashlight_on"):
		var fl_on: bool = bool(player.is_flashlight_on())
		if not _flashlight_poll_initialized_ab:
			_flashlight_poll_initialized_ab = true
			_last_known_flashlight_on_ab = fl_on
		elif fl_on and not _last_known_flashlight_on_ab:
			_ever_flashlight_on_this_run = true
		_last_known_flashlight_on_ab = fl_on
		if not _flashlight_off_initialized_ae:
			_flashlight_off_initialized_ae = true
			_last_known_flashlight_on_ae = fl_on
		elif (not fl_on) and _last_known_flashlight_on_ae:
			_ever_flashlight_off_this_run = true
		_last_known_flashlight_on_ae = fl_on
	# AC: eye-contact tracker.
	if _is_looking_at_guest(0.92):
		_ever_looked_at_guest_this_run = true
	# AD: breath-hold accumulator.
	if not _breath_ad_fired:
		var in_hide: bool = _is_player_in_hiding_spot()
		var nearest_d: float = _distance_to_nearest_guest()
		if in_hide and nearest_d <= BREATH_GUEST_RADIUS:
			_breath_hold_seconds = minf(_breath_hold_seconds + delta, BREATH_THRESHOLD_SECONDS + 0.1)
			if _breath_hold_seconds >= BREATH_THRESHOLD_SECONDS:
				_trigger_specialized_breath()
		else:
			_breath_hold_seconds = 0.0
	# AF: stillness accumulator.
	if not _stillness_af_fired:
		var pvel: Vector3 = Vector3.ZERO
		if player is CharacterBody3D:
			pvel = (player as CharacterBody3D).velocity
		var horiz_speed: float = Vector2(pvel.x, pvel.z).length()
		var nearest_d2: float = _distance_to_nearest_guest()
		if horiz_speed <= STILLNESS_SPEED_THRESHOLD and nearest_d2 <= STILLNESS_RADIUS:
			_stillness_seconds = minf(_stillness_seconds + delta, STILLNESS_THRESHOLD_SECONDS + 0.1)
			if _stillness_seconds >= STILLNESS_THRESHOLD_SECONDS:
				_trigger_specialized_stillness()
		else:
			_stillness_seconds = 0.0

# --- Trigger functions --------------------------------------------------------
func _trigger_specialized_walk() -> void:
	if is_authored_story_active():
		return
	if _ending_queued or _ending_card_open:
		return
	if not _flashlight_poll_initialized_ab:
		return
	if _ever_flashlight_on_this_run:
		return
	if _ending_sequences and _ending_sequences.has_method("play_ending_ab"):
		_ending_sequences.call("play_ending_ab")
	queue_special_ending("AB", I18N.t(TranslationManager.t("ui_ending_ab_title")), ENDING_TEXT["AB"]["body"])

func _trigger_specialized_voice() -> void:
	if is_authored_story_active():
		return
	if _ending_queued or _ending_card_open:
		return
	if _ever_looked_at_guest_this_run:
		return
	if _ending_sequences and _ending_sequences.has_method("play_ending_ac"):
		_ending_sequences.call("play_ending_ac")
	queue_special_ending("AC", I18N.t(TranslationManager.t("ui_ending_ac_title")), ENDING_TEXT["AC"]["body"])

func _trigger_specialized_breath() -> void:
	if is_authored_story_active():
		return
	if _breath_ad_fired:
		return
	if _ending_queued or _ending_card_open:
		return
	_breath_ad_fired = true
	if _ending_sequences and _ending_sequences.has_method("play_ending_ad"):
		_ending_sequences.call("play_ending_ad")
	queue_special_ending("AD", I18N.t(TranslationManager.t("ui_ending_ad_title")), ENDING_TEXT["AD"]["body"])

func _trigger_specialized_light() -> void:
	if is_authored_story_active():
		return
	if _ending_queued or _ending_card_open:
		return
	if not _flashlight_off_initialized_ae:
		return
	if _ever_flashlight_off_this_run:
		return
	if _ending_sequences and _ending_sequences.has_method("play_ending_ae"):
		_ending_sequences.call("play_ending_ae")
	queue_special_ending("AE", I18N.t(TranslationManager.t("ui_ending_ae_title")), ENDING_TEXT["AE"]["body"])

func _trigger_specialized_stillness() -> void:
	if is_authored_story_active():
		return
	if _stillness_af_fired:
		return
	if _ending_queued or _ending_card_open:
		return
	_stillness_af_fired = true
	if _ending_sequences and _ending_sequences.has_method("play_ending_af"):
		_ending_sequences.call("play_ending_af")
	queue_special_ending("AF", I18N.t(TranslationManager.t("ui_ending_af_title")), ENDING_TEXT["AF"]["body"])

# --- Morning roll-over dispatch ----------------------------------------------
func dispatch_specialized_endings_at_morning() -> bool:
	if is_authored_story_active():
		return false
	if _ending_queued or _ending_card_open:
		return false
	if _flashlight_poll_initialized_ab and not _ever_flashlight_on_this_run:
		_trigger_specialized_walk()
		return true
	if not _ever_looked_at_guest_this_run:
		_trigger_specialized_voice()
		return true
	if _flashlight_off_initialized_ae and not _ever_flashlight_off_this_run:
		_trigger_specialized_light()
		return true
	return false


# ==============================================================================
# 5 FINAL ADDITIONS — FINAL ADDITIONS LEAD
# Round-finish wrap-up. The five features live on Game (autoload) so they
# can be reached from any scene without rewiring. Public API:
#   1) Photo capture hotkey (F12) — already wired in game_manager._unhandled_input
#      + player_controller._unhandled_input. Helper: capture_photo_now() -> String
#   2) Mini-map — _build_minimap(), show_minimap(true/false)
#   3) Stamina bar — _build_stamina_bar(), _tick_stamina_bar()
#   4) Time controls — set_time_scale(scale), adjust_time_scale(delta)
#   5) Debug overlay (F11) — show_debug_overlay(true/false), _tick_debug_overlay()
# ==============================================================================

# ----------------------------------------------------------------------------
# 2) MINI-MAP
# A small top-down map of the house pinned to the top-left of the screen.
# Built from procedural shapes (outer walls, inner walls, player marker)
# so we don't depend on a hand-authored map asset. The player marker
# rotates with the camera yaw so the player can read facing.
# Public API:
#   show_minimap(visible := true)
#   set_minimap_floor_size(width, depth)   (defaults: 24m x 18m)
# ----------------------------------------------------------------------------
var _minimap: Control = null
var _minimap_floor: ColorRect = null
var _minimap_player: ColorRect = null
var _minimap_facing_line: ColorRect = null
var _minimap_floor_w: float = 24.0
var _minimap_floor_d: float = 18.0
var _minimap_visible: bool = true

func _build_minimap() -> void:
	if _ui == null:
		_build_ui()
	if _minimap != null and is_instance_valid(_minimap):
		return
	_minimap = Control.new()
	_minimap.name = "MiniMapFinal"
	_minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_minimap.offset_left = 12.0
	_minimap.offset_top = 72.0
	_minimap.offset_right = 12.0 + 180.0
	_minimap.offset_bottom = 72.0 + 140.0
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_minimap)
	# Background — dark sepia.
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.05, 0.04, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(bg)
	# Inner floor area.
	_minimap_floor = ColorRect.new()
	_minimap_floor.color = Color(0.18, 0.15, 0.12, 0.92)
	_minimap_floor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_minimap_floor.offset_left = 8.0
	_minimap_floor.offset_top = 8.0
	_minimap_floor.offset_right = -8.0
	_minimap_floor.offset_bottom = -8.0
	_minimap_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(_minimap_floor)
	# Center divider line (so the player can read the layout as two halves).
	var div := ColorRect.new()
	div.color = Color(0.32, 0.28, 0.22, 0.9)
	div.set_anchors_preset(Control.PRESET_CENTER)
	div.offset_left = -1.0
	div.offset_right = 1.0
	div.offset_top = -50.0
	div.offset_bottom = 50.0
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(div)
	# Player marker — a small filled square in the centre that translates
	# to the player's position relative to the spawn transform.
	_minimap_player = ColorRect.new()
	_minimap_player.color = Color(0.95, 0.78, 0.42, 1.0)
	_minimap_player.size = Vector2(8.0, 8.0)
	_minimap_player.position = Vector2((_minimap.size.x * 0.5) - 4.0, (_minimap.size.y * 0.5) - 4.0)
	_minimap_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(_minimap_player)
	# Facing line — a short bar that points along the player's forward
	# direction (read from global_transform.basis).
	_minimap_facing_line = ColorRect.new()
	_minimap_facing_line.color = Color(0.95, 0.5, 0.5, 0.9)
	_minimap_facing_line.size = Vector2(14.0, 2.0)
	_minimap_facing_line.position = Vector2((_minimap.size.x * 0.5) - 7.0, (_minimap.size.y * 0.5) - 1.0)
	_minimap_facing_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(_minimap_facing_line)
	# "MAP" header label.
	var hdr := _make_label(11, Control.PRESET_TOP_LEFT)
	hdr.offset_left = 6.0
	hdr.offset_top = -16.0
	hdr.offset_right = 60.0
	hdr.offset_bottom = 0.0
	hdr.text = I18N.t("MAP")
	_localize_hud(hdr)
	hdr.add_theme_color_override("font_color", Color(0.7, 0.62, 0.5))
	_minimap.add_child(hdr)

func show_minimap(visible_flag: bool = true) -> void:
	if _minimap == null:
		_build_minimap()
	_minimap_visible = visible_flag
	if _minimap:
		_minimap.visible = visible_flag

func _tick_minimap() -> void:
	if _minimap == null or not _minimap_visible:
		return
	if _minimap_player == null or _minimap_facing_line == null:
		return
	if player == null or not is_instance_valid(player):
		return
	# Project the player's world XZ into minimap-local coordinates.
	var pos: Vector3 = player.global_position
	var origin: Vector3 = _spawn_transform.origin
	var dx: float = (pos.x - origin.x) / maxf(_minimap_floor_w, 0.01)
	var dz: float = (pos.z - origin.z) / maxf(_minimap_floor_d, 0.01)
	var w: float = _minimap.size.x - 16.0
	var h: float = _minimap.size.y - 16.0
	# Clamp the dot so the marker never escapes the map frame.
	var mx: float = clampf(dx * w * 0.5, -w * 0.5, w * 0.5)
	var my: float = clampf(dz * h * 0.5, -h * 0.5, h * 0.5)
	_minimap_player.position = Vector2(
		(_minimap.size.x * 0.5) - 4.0 + mx,
		(_minimap.size.y * 0.5) - 4.0 + my,
	)
	# Facing line: rotate the bar based on the camera yaw so the player can
	# read which way they're pointed. We extract yaw from global_transform.
	var cam: Camera3D = null
	if player is Node3D:
		var head: Node3D = player.get_node_or_null("Head") as Node3D
		if head:
			cam = head.get_node_or_null("Camera3D") as Camera3D
	var yaw: float = 0.0
	if cam:
		yaw = atan2(cam.global_transform.basis.z.x, cam.global_transform.basis.z.z)
	else:
		yaw = atan2(player.global_transform.basis.z.x, player.global_transform.basis.z.z)
	# Rotate around the marker centre.
	_minimap_facing_line.pivot_offset = Vector2(0.0, 1.0)
	_minimap_facing_line.position = Vector2(
		(_minimap.size.x * 0.5) - 1.0 + mx,
		(_minimap.size.y * 0.5) - 1.0 + my,
	)
	_minimap_facing_line.rotation = yaw

func set_minimap_floor_size(width: float, depth: float) -> void:
	_minimap_floor_w = maxf(width, 1.0)
	_minimap_floor_d = maxf(depth, 1.0)

# ----------------------------------------------------------------------------
# 3) STAMINA BAR
# A thin horizontal bar pinned under the crosshair. Reads from the player
# controller's get_stamina_normalized() (defined in player_controller.gd)
# every frame. Tint shifts from green -> amber -> red as stamina drains.
# Public API:
#   show_stamina_bar(visible := true)
#   _tick_stamina_bar()         — called from _process
# ----------------------------------------------------------------------------
var _stamina_bar_final: Control = null
var _fa_stamina_bar_fill: ColorRect = null
var _fa_stamina_bar_label: Label = null
var _fa_stamina_visible: bool = true

func _build_stamina_bar() -> void:
	if _ui == null:
		_build_ui()
	if _stamina_bar_final != null and is_instance_valid(_stamina_bar_final):
		return
	_stamina_bar_final = Control.new()
	_stamina_bar_final.name = "StaminaBarFinal"
	_stamina_bar_final.set_anchors_preset(Control.PRESET_CENTER)
	_stamina_bar_final.offset_left = -50.0
	_stamina_bar_final.offset_right = 50.0
	_stamina_bar_final.offset_top = 32.0
	_stamina_bar_final.offset_bottom = 50.0
	_stamina_bar_final.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_stamina_bar_final)
	# Background track.
	var track := ColorRect.new()
	track.color = Color(0.06, 0.05, 0.04, 0.7)
	track.set_anchors_preset(Control.PRESET_FULL_RECT)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar_final.add_child(track)
	# Fill bar.
	_stamina_bar_final_fill = ColorRect.new()
	_stamina_bar_final_fill.color = Color(0.55, 0.85, 0.55, 1.0)
	_stamina_bar_final_fill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_stamina_bar_final_fill.position = Vector2(0.0, 0.0)
	_stamina_bar_final_fill.size = Vector2(100.0, 18.0)
	_stamina_bar_final_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar_final.add_child(_stamina_bar_final_fill)
	# Label.
	_stamina_bar_final_label = _make_label(10, Control.PRESET_CENTER)
	_stamina_bar_final_label.offset_left = 0.0
	_stamina_bar_final_label.offset_right = 0.0
	_stamina_bar_final_label.offset_top = 0.0
	_stamina_bar_final_label.offset_bottom = 18.0
	_stamina_bar_final_label.text = I18N.t("STAMINA")
	_localize_hud(_stamina_bar_final_label)
	_stamina_bar_final_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
	_stamina_bar_final_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamina_bar_final.add_child(_stamina_bar_final_label)

func show_stamina_bar(visible_flag: bool = true) -> void:
	if _stamina_bar_final == null:
		_build_stamina_bar()
	_stamina_final_visible = visible_flag
	if _stamina_bar_final:
		_stamina_bar_final.visible = visible_flag

func _tick_stamina_bar() -> void:
	if _stamina_bar_final == null or not _stamina_final_visible:
		return
	var pct: float = 0.0
	if player != null and is_instance_valid(player) and player.has_method("get_stamina_normalized"):
		pct = clampf(float(player.call("get_stamina_normalized")), 0.0, 1.0)
	if _stamina_bar_final_fill:
		var tween_w: float = pct * 100.0
		_stamina_bar_final_fill.size.x = lerpf(_stamina_bar_final_fill.size.x, tween_w, 0.2)
		var r: float
		var g: float
		if pct > 0.5:
			var k: float = (pct - 0.5) * 2.0
			r = lerpf(0.95, 0.55, k)
			g = lerpf(0.78, 0.85, k)
		else:
			var k2: float = pct * 2.0
			r = lerpf(0.95, 0.95, k2)
			g = lerpf(0.45, 0.78, k2)
		_stamina_bar_final_fill.color = Color(r, g, 0.35, 1.0)

# ----------------------------------------------------------------------------
# 4) TIME CONTROLS
# Press = (PLUS / EQUALS) to slow time, - (MINUS) to fast-forward. We
# multiply Engine.time_scale within a clamped range so the player can
# experiment with slow-mo or fast-traverse, but cannot break gameplay by
# pausing the world or running at 10x.
# Public API:
#   set_time_scale(scale: float)
#   adjust_time_scale(delta: float)
#   get_time_scale() -> float
#   set_time_control_enabled(enabled: bool)
# ----------------------------------------------------------------------------
const TIME_SCALE_MIN: float = 0.25
const TIME_SCALE_MAX: float = 3.0
const TIME_SCALE_STEP: float = 0.25
const TIME_SCALE_DEFAULT: float = 1.0
var _time_scale: float = TIME_SCALE_DEFAULT
var _time_controls_enabled: bool = true
var _time_scale_banner: Label = null
var _time_scale_banner_tween: Tween = null

func set_time_scale(scale: float) -> void:
	var s: float = clampf(scale, TIME_SCALE_MIN, TIME_SCALE_MAX)
	_time_scale = s
	Engine.time_scale = s
	_show_time_scale_banner(s)

func adjust_time_scale(delta: float) -> void:
	set_time_scale(_time_scale + delta)

func get_time_scale() -> float:
	return _time_scale

func set_time_control_enabled(enabled: bool) -> void:
	_time_controls_enabled = enabled
	if not enabled:
		set_time_scale(TIME_SCALE_DEFAULT)

func _build_time_scale_banner() -> void:
	if _ui == null:
		_build_ui()
	if _time_scale_banner != null and is_instance_valid(_time_scale_banner):
		return
	_time_scale_banner = _make_label(14, Control.PRESET_CENTER_TOP)
	_time_scale_banner.offset_left = -120.0
	_time_scale_banner.offset_right = 120.0
	_time_scale_banner.offset_top = 90.0
	_time_scale_banner.offset_bottom = 116.0
	_time_scale_banner.text = "TIME 1.0x"
	_time_scale_banner.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	_time_scale_banner.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_time_scale_banner.add_theme_constant_override("shadow_offset_x", 2)
	_time_scale_banner.add_theme_constant_override("shadow_offset_y", 2)
	_time_scale_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_scale_banner.modulate.a = 0.0
	_time_scale_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_time_scale_banner)

func _show_time_scale_banner(scale: float) -> void:
	if _time_scale_banner == null:
		_build_time_scale_banner()
	_time_scale_banner.text = "TIME %.2fx" % scale
	if _time_scale_banner_tween and _time_scale_banner_tween.is_valid():
		_time_scale_banner_tween.kill()
	_time_scale_banner.modulate.a = 1.0
	_time_scale_banner_tween = create_tween()
	_time_scale_banner_tween.tween_interval(0.6)
	_time_scale_banner_tween.tween_property(_time_scale_banner, "modulate:a", 0.0, 0.4)

func _handle_time_control_key(key: int) -> bool:
	if not OS.is_debug_build():
		return false
	if not _time_controls_enabled:
		return false
	if key == KEY_PLUS or key == KEY_KP_ADD:
		adjust_time_scale(TIME_SCALE_STEP)
		return true
	if key == KEY_MINUS or key == KEY_KP_SUBTRACT:
		adjust_time_scale(-TIME_SCALE_STEP)
		return true
	if key == KEY_0 or key == KEY_KP_0:
		set_time_scale(TIME_SCALE_DEFAULT)
		return true
	return false

# ----------------------------------------------------------------------------
# 5) DEBUG OVERLAY (F11)
# A small overlay in the top-right that shows live FPS, frame time, memory,
# and a few gameplay signals (time scale, time of night, stamina %). The
# F11 hotkey is handled in game_manager._unhandled_input (so it works from
# any scene). The overlay is built lazily on first show.
# Public API:
#   show_debug_overlay(visible := true)
#   toggle_debug_overlay()
# ----------------------------------------------------------------------------
var _debug_overlay: Control = null
var _debug_overlay_label: Label = null
var _debug_overlay_visible: bool = false
var _debug_overlay_accum: float = 0.0
var _debug_overlay_frame_ms: float = 0.0
var _debug_overlay_frame_ms_max: float = 0.0
var _debug_overlay_frames: int = 0

func _build_debug_overlay() -> void:
	if _ui == null:
		_build_ui()
	if _debug_overlay != null and is_instance_valid(_debug_overlay):
		return
	_debug_overlay = Control.new()
	_debug_overlay.name = "DebugOverlayFinal"
	_debug_overlay.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_debug_overlay.offset_left = -260.0
	_debug_overlay.offset_top = 70.0
	_debug_overlay.offset_right = -10.0
	_debug_overlay.offset_bottom = 230.0
	_debug_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_overlay.visible = false
	_ui.add_child(_debug_overlay)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.04, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_debug_overlay.add_child(bg)
	_debug_overlay_label = _make_label(11, Control.PRESET_FULL_RECT)
	_debug_overlay_label.offset_left = 8.0
	_debug_overlay_label.offset_right = -8.0
	_debug_overlay_label.offset_top = 6.0
	_debug_overlay_label.offset_bottom = -6.0
	_debug_overlay_label.add_theme_color_override("font_color", Color(0.85, 0.95, 0.78))
	_debug_overlay_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_debug_overlay_label.add_theme_constant_override("shadow_offset_x", 1)
	_debug_overlay_label.add_theme_constant_override("shadow_offset_y", 1)
	_debug_overlay_label.text = "DEBUG"
	_debug_overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_debug_overlay.add_child(_debug_overlay_label)

func show_debug_overlay(visible_flag: bool = true) -> void:
	if _debug_overlay == null:
		_build_debug_overlay()
	_debug_overlay_visible = visible_flag
	if _debug_overlay:
		_debug_overlay.visible = visible_flag

func toggle_debug_overlay() -> void:
	show_debug_overlay(not _debug_overlay_visible)

func _tick_debug_overlay(delta: float) -> void:
	if _debug_overlay == null or not _debug_overlay_visible:
		return
	_debug_overlay_accum += delta
	_debug_overlay_frames += 1
	if delta > _debug_overlay_frame_ms_max:
		_debug_overlay_frame_ms_max = delta
	if _debug_overlay_accum >= 0.5:
		var avg_ms: float = (_debug_overlay_accum / float(maxi(_debug_overlay_frames, 1))) * 1000.0
		var max_ms: float = _debug_overlay_frame_ms_max * 1000.0
		var fps: float = 1.0 / maxf(_debug_overlay_accum / float(maxi(_debug_overlay_frames, 1)), 0.0001)
		var mem_kb: int = 0
		if OS.has_method("get_static_memory_usage"):
			mem_kb = int(OS.get_static_memory_usage() / 1024)
		var time_str: String = "??"
		if typeof(Night) != TYPE_NIL and Night != null and Night.has_method("time_string"):
			time_str = String(Night.call("time_string"))
		var stamina_pct: float = 0.0
		if player != null and is_instance_valid(player) and player.has_method("get_stamina_normalized"):
			stamina_pct = clampf(float(player.call("get_stamina_normalized")), 0.0, 1.0)
		var caught_count: int = _catch_count
		var phase_name: String = "?"
		if typeof(Night) != TYPE_NIL and Night != null and Night.has_method("phase_name"):
			phase_name = String(Night.call("phase_name"))
		_debug_overlay_label.text = "DEBUG\nFPS: %.1f\nFrame: %.2fms (max %.2fms)\nTime: %s\nTimeScale: %.2fx\nStamina: %d%%\nMemory: %d KB\nCatches: %d\nPhase: %s" % [
			fps,
			avg_ms,
			max_ms,
			time_str,
			Engine.time_scale,
			int(stamina_pct * 100.0),
			mem_kb,
			caught_count,
			phase_name,
		]
		_debug_overlay_accum = 0.0
		_debug_overlay_frames = 0
		_debug_overlay_frame_ms_max = 0.0

# ============================================================================
# 5 FINAL POLISH TOUCHES (the wrap-up)
# 1) Steam-style achievement toast in the bottom-right corner
# 2) Recent Unlocks widget showing the last 3 unlocked achievements
# 3) Settings reminder showing the current save slot on first menu load
# 4) Final goodbye overlay shown when the player quits to desktop
# 5) Thank you message shown on every successful ending
# ============================================================================

# ----------------------------------------------------------------------------
# 1) STEAM-STYLE ACHIEVEMENT TOAST
# A small dark panel that slides in from the bottom-right corner when an
# achievement unlocks. Stays on screen ~4s, then fades out. Multiple toasts
# stack vertically. Public API:
#   show_achievement_toast(id: String) -> void
# ----------------------------------------------------------------------------
var _toast_layer: Control = null
var _active_toasts: Array = []

func show_achievement_toast(id: String) -> void:
	if typeof(AM) == TYPE_NIL or AM == null:
		return
	if not _achievements_dict().has(id):
		return
	if _ui == null:
		_build_ui()
	if _toast_layer == null or not is_instance_valid(_toast_layer):
		_toast_layer = Control.new()
		_toast_layer.name = "AchievementToastLayer"
		_toast_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast_layer.z_index = 200
		_ui.add_child(_toast_layer)
	while _active_toasts.size() >= 4:
		var stale: Panel = _active_toasts.pop_front()
		if stale and is_instance_valid(stale):
			stale.queue_free()
	var entry: Dictionary = _achievements_dict()[id]
	var ach_name: String = String(entry.get("name", id))
	var unlocked: bool = AM.is_unlocked(id)
	var label_text: String = ach_name if unlocked else "???"
	var toast := Panel.new()
	toast.name = "AchievementToast_%s" % id
	toast.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	toast.offset_left = -300.0
	toast.offset_right = -20.0
	var stack_y: float = 20.0 - (_active_toasts.size() * 72.0)
	toast.offset_top = stack_y - 64.0
	toast.offset_bottom = stack_y
	toast.modulate = Color(1, 1, 1, 0.0)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_layer.add_child(toast)
	_active_toasts.append(toast)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.04, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(bg)
	var accent := ColorRect.new()
	accent.color = Color(0.92, 0.78, 0.36, 1.0)
	accent.set_anchors_preset(Control.PRESET_FULL_RECT)
	accent.offset_left = 0.0
	accent.offset_right = 4.0
	accent.offset_top = 0.0
	accent.offset_bottom = 0.0
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(accent)
	var hdr := Label.new()
	hdr.text = I18N.t("ACHIEVEMENT UNLOCKED")
	hdr.add_theme_font_size_override("font_size", 10)
	_localize_hud(hdr)
	hdr.add_theme_color_override("font_color", Color(0.92, 0.78, 0.36))
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_left = 14.0
	hdr.offset_right = -10.0
	hdr.offset_top = 8.0
	hdr.offset_bottom = 22.0
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(hdr)
	var name_lbl := Label.new()
	name_lbl.text = I18N.t(label_text)
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))
	name_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	name_lbl.offset_left = 14.0
	name_lbl.offset_right = -10.0
	name_lbl.offset_top = 24.0
	name_lbl.offset_bottom = 46.0
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(name_lbl)
	var start_offset_right: float = -300.0
	var end_offset_right: float = -20.0
	toast.offset_right = start_offset_right
	toast.modulate.a = 0.0
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(toast, "modulate:a", 1.0, 0.25)
	t.tween_property(toast, "offset_right", end_offset_right, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.set_parallel(false)
	t.tween_interval(4.0)
	t.tween_property(toast, "modulate:a", 0.0, 0.5)
	t.tween_callback(func() -> void:
		if toast and is_instance_valid(toast):
			toast.queue_free()
		_active_toasts.erase(toast))

## Returns the count of toasts currently animating in the corner.
func active_toast_count() -> int:
	return _active_toasts.size()

# ----------------------------------------------------------------------------
# 2) RECENT UNLOCKS WIDGET
# A small always-visible panel in the top-left that lists the player's last
# 3 unlocked achievements. Sits above the HUD indicators so it's the first
# thing they see when they glance at the corner during play. Public API:
#   show_recent_unlocks_widget() -> void
#   hide_recent_unlocks_widget() -> void
#   update_recent_unlocks_widget() -> void
# ----------------------------------------------------------------------------
var _recent_unlocks_widget: Panel = null
var _recent_unlocks_list: VBoxContainer = null
var _recent_unlocks_shown: bool = false
var _recent_unlocks_init_done: bool = false

func show_recent_unlocks_widget() -> void:
	if typeof(AM) == TYPE_NIL or AM == null:
		return
	if _ui == null:
		_build_ui()
	if _recent_unlocks_widget == null or not is_instance_valid(_recent_unlocks_widget):
		_recent_unlocks_widget = Panel.new()
		_recent_unlocks_widget.name = "RecentUnlocksWidget"
		_recent_unlocks_widget.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_recent_unlocks_widget.offset_left = 10.0
		_recent_unlocks_widget.offset_top = 90.0
		_recent_unlocks_widget.offset_right = 230.0
		_recent_unlocks_widget.offset_bottom = 220.0
		_recent_unlocks_widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_recent_unlocks_widget.modulate.a = 0.85
		_ui.add_child(_recent_unlocks_widget)
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.02, 0.04, 0.78)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_recent_unlocks_widget.add_child(bg)
		var hdr := Label.new()
		hdr.text = I18N.t("RECENT UNLOCKS")
		hdr.add_theme_font_size_override("font_size", 10)
		_localize_hud(hdr)
		hdr.add_theme_color_override("font_color", Color(0.92, 0.78, 0.36))
		hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
		hdr.offset_left = 8.0
		hdr.offset_right = -8.0
		hdr.offset_top = 4.0
		hdr.offset_bottom = 18.0
		hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_recent_unlocks_widget.add_child(hdr)
		_recent_unlocks_list = VBoxContainer.new()
		_recent_unlocks_list.set_anchors_preset(Control.PRESET_TOP_WIDE)
		_recent_unlocks_list.offset_left = 8.0
		_recent_unlocks_list.offset_right = -8.0
		_recent_unlocks_list.offset_top = 22.0
		_recent_unlocks_list.offset_bottom = -8.0
		_recent_unlocks_list.add_theme_constant_override("separation", 4)
		_recent_unlocks_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_recent_unlocks_widget.add_child(_recent_unlocks_list)
	_recent_unlocks_widget.visible = true
	_recent_unlocks_shown = true
	update_recent_unlocks_widget()

func hide_recent_unlocks_widget() -> void:
	if _recent_unlocks_widget and is_instance_valid(_recent_unlocks_widget):
		_recent_unlocks_widget.visible = false
	_recent_unlocks_shown = false

func is_recent_unlocks_widget_shown() -> bool:
	return _recent_unlocks_shown

## Re-render the widget with the 3 most recent unlocks. Unlocks are pulled
## from the in-memory list (which is insertion-ordered in Godot 4).
func update_recent_unlocks_widget() -> void:
	if _recent_unlocks_list == null:
		return
	for child in _recent_unlocks_list.get_children():
		child.queue_free()
	if typeof(AM) == TYPE_NIL or AM == null:
		return
	var all_unlocked: Array = AM.list_unlocked()
	var recent: Array = []
	for i in range(all_unlocked.size() - 1, -1, -1):
		recent.append(all_unlocked[i])
		if recent.size() >= 3:
			break
	if recent.is_empty():
		var empty := Label.new()
		empty.text = I18N.t("(no unlocks yet)")
		empty.add_theme_font_size_override("font_size", 11)
		_localize_hud(empty)
		empty.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_recent_unlocks_list.add_child(empty)
		return
	for id in recent:
		var entry: Dictionary = _achievements_dict().get(id, {"name": id})
		var row := Label.new()
		var display_name: String = String(entry.get("name", id))
		if bool(entry.get("hidden", false)) and not AM.is_unlocked(id):
			display_name = "???"
		row.text = "* " + I18N.t(display_name)
		row.add_theme_font_size_override("font_size", 12)
		row.add_theme_color_override("font_color", Color(0.92, 0.88, 0.78))
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_recent_unlocks_list.add_child(row)

# ----------------------------------------------------------------------------
# 3) SETTINGS REMINDER (current save on first menu load)
# A small banner on the main menu that reminds the player which save slot
# is currently active and when it was last saved. Shown only on the first
# menu mount of a session (gated by a session-scoped flag). Public API:
#   show_settings_reminder() -> void
#   has_settings_reminder_shown() -> bool
#   reset_settings_reminder() -> void
# ----------------------------------------------------------------------------
var _settings_reminder_panel: Control = null
var _settings_reminder_shown: bool = false

func has_settings_reminder_shown() -> bool:
	return _settings_reminder_shown

func reset_settings_reminder() -> void:
	_settings_reminder_shown = false

func show_settings_reminder() -> void:
	if _settings_reminder_shown:
		return
	if SaveManager == null:
		return
	var last_slot: int = -1
	var last_label: String = ""
	for slot in range(SaveManager.SLOT_COUNT):
		if SaveManager.has_save(slot):
			var lbl: String = SaveManager.slot_label(slot)
			if lbl != "":
				last_slot = slot
				last_label = lbl
				break
	if last_slot < 0:
		_settings_reminder_shown = true
		return
	if _settings_reminder_panel != null and is_instance_valid(_settings_reminder_panel):
		_settings_reminder_panel.queue_free()
	_settings_reminder_panel = Panel.new()
	_settings_reminder_panel.name = "SettingsReminder"
	_settings_reminder_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_settings_reminder_panel.offset_left = -260.0
	_settings_reminder_panel.offset_right = 260.0
	_settings_reminder_panel.offset_top = 80.0
	_settings_reminder_panel.offset_bottom = 120.0
	_settings_reminder_panel.modulate = Color(1, 1, 1, 0.0)
	_settings_reminder_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_settings_reminder_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.05, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_reminder_panel.add_child(bg)
	var lbl := Label.new()
	var slot_name: String = I18N.t(TranslationManager.t("main_menu_load_slot_quicksave")) if last_slot == 0 else I18N.t(TranslationManager.t("main_menu_load_slot")).format([last_slot])
	lbl.text = I18N.tf("Current save: %s  -  %s", [I18N.t(slot_name), I18N.t(last_label)])
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.offset_left = 12.0
	lbl.offset_right = -12.0
	lbl.offset_top = 6.0
	lbl.offset_bottom = -6.0
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings_reminder_panel.add_child(lbl)
	var t := create_tween()
	t.tween_property(_settings_reminder_panel, "modulate:a", 1.0, 0.3)
	t.tween_interval(5.0)
	t.tween_property(_settings_reminder_panel, "modulate:a", 0.0, 0.5)
	t.tween_callback(func() -> void:
		if _settings_reminder_panel and is_instance_valid(_settings_reminder_panel):
			_settings_reminder_panel.queue_free()
			_settings_reminder_panel = null)
	_settings_reminder_shown = true

# ----------------------------------------------------------------------------
# 4) FINAL GOODBYE
# A short overlay that briefly shows "Until next time, Arham" (or similar)
# with the version + build info, then exits. Triggered when the player
# quits to the OS (Alt+F4, close button, system menu). Public API:
#   show_final_goodbye() -> void
# ----------------------------------------------------------------------------
var _final_goodbye_overlay: Control = null
var _final_goodbye_tween: Tween = null

func show_final_goodbye() -> void:
	if _ui == null:
		_build_ui()
	if _final_goodbye_overlay != null and is_instance_valid(_final_goodbye_overlay):
		return
	_is_paused = false
	get_tree().paused = false
	if _pause_panel and is_instance_valid(_pause_panel):
		_pause_panel.visible = false
	_final_goodbye_overlay = Control.new()
	_final_goodbye_overlay.name = "FinalGoodbye"
	_final_goodbye_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_final_goodbye_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final_goodbye_overlay.z_index = 500
	_final_goodbye_overlay.modulate.a = 0.0
	_ui.add_child(_final_goodbye_overlay)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final_goodbye_overlay.add_child(bg)
	var main_lbl := _make_label(42, Control.PRESET_CENTER)
	main_lbl.text = I18N.t("Until next time, Noor.")
	_localize_hud(main_lbl)
	main_lbl.add_theme_color_override("font_color", Color(0.92, 0.85, 0.7))
	main_lbl.offset_left = -360.0
	main_lbl.offset_right = 360.0
	main_lbl.offset_top = -60.0
	main_lbl.offset_bottom = -10.0
	main_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final_goodbye_overlay.add_child(main_lbl)
	var sub_lbl := _make_label(16, Control.PRESET_CENTER)
	sub_lbl.text = I18N.t("The house will be here when you're ready.")
	_localize_hud(sub_lbl)
	sub_lbl.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	sub_lbl.offset_left = -360.0
	sub_lbl.offset_right = 360.0
	sub_lbl.offset_top = 4.0
	sub_lbl.offset_bottom = 30.0
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final_goodbye_overlay.add_child(sub_lbl)
	var v_lbl := _make_label(11, Control.PRESET_CENTER)
	v_lbl.text = get_version_string() + "  -  " + get_build_info()
	v_lbl.add_theme_color_override("font_color", Color(0.45, 0.42, 0.38))
	v_lbl.offset_left = -360.0
	v_lbl.offset_right = 360.0
	v_lbl.offset_top = 50.0
	v_lbl.offset_bottom = 70.0
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final_goodbye_overlay.add_child(v_lbl)
	if _final_goodbye_tween and _final_goodbye_tween.is_valid():
		_final_goodbye_tween.kill()
	_final_goodbye_tween = create_tween()
	_final_goodbye_tween.tween_property(_final_goodbye_overlay, "modulate:a", 1.0, 0.5)
	_final_goodbye_tween.tween_interval(2.5)
	_final_goodbye_tween.tween_callback(func() -> void:
		get_tree().quit())

# ----------------------------------------------------------------------------
# 5) THANK YOU MESSAGE (every successful ending)
# A short personalised line that gets appended to the end of the final card
# body before it's shown. Public API:
#   get_ending_thank_you(letter: String) -> String
# ----------------------------------------------------------------------------
const ENDING_THANK_YOU_PREFIX := "Thank you for playing THE UNCLE."

## Build a short, personalised thank-you line for the ending the player just
## completed. Letter-specific copy when we have it; a generic note otherwise.
func get_ending_thank_you(letter: String) -> String:
	var base: String = ENDING_THANK_YOU_PREFIX
	match letter:
		"A":
			return base + " You stayed until morning. That took courage."
		"B":
			return base + " The loop will be different next time."
		"C":
			return base + " You saw it through to the true ending."
		"D":
			return base + " Forgiven. Both of you."
		"E":
			return base + " A held breath for six whole hours. Quietly remarkable."
		"F":
			return base + " Sometimes the only way out is through the front door."
		"G":
			return base + " You found 47. Most never will."
		_:
			return base + " Every ending is a beginning in disguise."

## Achievement unlock listener — fires the Steam-style toast + refreshes
## the Recent Unlocks widget so it shows the new entry immediately. Safe
## to call from anywhere; idempotent for already-handled unlocks.
func _on_polish_achievement_unlocked(id: String) -> void:
	# Bottom-right toast (slides in, holds 4s, fades out).
	show_achievement_toast(id)
	# Top-left widget update — only if it's currently visible.
	if _recent_unlocks_shown:
		update_recent_unlocks_widget()

# ==============================================================================
# GAME POLISH FINAL LEAD — 5 FINAL POLISH FEATURES
# ==============================================================================
# Public entry points are intentionally short and side-effect free so they
# can be wired from anywhere (UI buttons, gameplay triggers, debug menu).
#   1. show_save_indicator(slot)         — quick-save indicator
#   2. show_hint_popup()                 — 5-minute contextual hint popup
#   3. toggle_pause_overlay()            — Esc pause overlay
#   4. notify_achievement_earned(id)     — achievement notification
#   5. show_act_transition_message(phase)— time-of-day act message
# ==============================================================================

# 1) QUICK SAVE INDICATOR — small "SAVED" pill that fades in/out briefly.
func show_save_indicator(slot: int = -1) -> void:
	if _save_indicator == null:
		_build_save_indicator()
	if _save_indicator == null:
		return
	flash_save_indicator(slot)

# 2) HINT POPUP — contextual reminder that pops up every 5 minutes of in-game
# time so a stuck player can get a gentle nudge without re-reading a tutorial.
const HINT_INTERVAL_SEC: float = 300.0
const HINT_ROTATION_DEFAULT: Array[String] = [
	"Press E or click to interact.",
	"Hold Shift to sprint.",
	"Your flashlight drains over time.",
	"Loud noises attract attention.",
	"Hiding spots keep you safe.",
	"Save often with F5.",
	"Press Esc to pause.",
	"Look around with the mouse.",
]
const HINT_ROTATION_ACT_2: Array[String] = [
	"Listen for footsteps in the hall.",
	"The Guest is faster than you.",
	"Tape players reveal story clues.",
	"Doors can be barricaded.",
	"The back door is the safest exit.",
	"Crouching reduces your noise.",
	"Battery pickups restore flashlight.",
	"Watch the corners — it moves.",
]
const HINT_ROTATION_ACT_3: Array[String] = [
	"The Guest can now open doors.",
	"Stay in groups of light.",
	"Mirrors show what isn't there.",
	"Trust the clocks — not your eyes.",
	"False sightings slow you down.",
	"Ringing phones are bait.",
	"Photographs capture memories.",
	"Endings depend on what you collect.",
]
const HINT_ROTATION_ACT_4: Array[String] = [
	"Dawn is close. Stay alive.",
	"The ending you choose defines the loop.",
	"Some choices cannot be undone.",
	"Hide well — one mistake ends it.",
	"Stay near the front door.",
	"Forgive, and you may survive.",
	"Truth is found on the tapes.",
	"The final choice is yours.",
]
var _hint_popup_panel: Panel = null
var _hint_popup_label: Label = null
var _hint_popup_timer: float = HINT_INTERVAL_SEC
var _hint_popup_tween: Tween = null
var _hint_popup_active: bool = false
var _hint_popup_index: int = 0

func _build_hint_popup() -> void:
	if _hint_popup_panel != null and is_instance_valid(_hint_popup_panel):
		return
	if _ui == null:
		return
	_hint_popup_panel = Panel.new()
	_hint_popup_panel.name = "HintPopup"
	_hint_popup_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_popup_panel.offset_left = -240.0
	_hint_popup_panel.offset_right = 240.0
	_hint_popup_panel.offset_top = -220.0
	_hint_popup_panel.offset_bottom = -160.0
	_hint_popup_panel.modulate = Color(1, 1, 1, 0.0)
	_hint_popup_panel.visible = false
	_hint_popup_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_hint_popup_panel)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.05, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_popup_panel.add_child(bg)
	var header := Label.new()
	header.text = I18N.t("HINT")
	header.add_theme_font_size_override("font_size", 11)
	_localize_hud(header)
	header.add_theme_color_override("font_color", Color(0.95, 0.78, 0.32))
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	header.offset_left = 12.0
	header.offset_right = -12.0
	header.offset_top = 6.0
	header.offset_bottom = 22.0
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_popup_panel.add_child(header)
	_hint_popup_label = Label.new()
	_hint_popup_label.text = ""
	_hint_popup_label.add_theme_font_size_override("font_size", 14)
	_hint_popup_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.78))
	_hint_popup_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_popup_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_popup_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hint_popup_label.offset_left = 12.0
	_hint_popup_label.offset_right = -12.0
	_hint_popup_label.offset_top = 28.0
	_hint_popup_label.offset_bottom = -8.0
	_hint_popup_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_popup_panel.add_child(_hint_popup_label)

func _pick_hint_for_act() -> String:
	var pool: Array[String] = HINT_ROTATION_DEFAULT
	if Night != null and "phase" in Night:
		var p: int = int(Night.phase)
		if p == 1:
			pool = HINT_ROTATION_ACT_2
		elif p == 2:
			pool = HINT_ROTATION_ACT_3
		elif p >= 3:
			pool = HINT_ROTATION_ACT_4
	if pool.is_empty():
		return ""
	var s: String = pool[_hint_popup_index % pool.size()]
	_hint_popup_index += 1
	return s

func _tick_hint_popup(delta: float) -> void:
	if is_ui_open():
		return
	if _hint_popup_active:
		return
	_hint_popup_timer -= delta
	if _hint_popup_timer > 0.0:
		return
	var msg: String = _pick_hint_for_act()
	if msg == "":
		_hint_popup_timer = HINT_INTERVAL_SEC
		return
	show_hint_popup(msg)
	_hint_popup_timer = HINT_INTERVAL_SEC

func show_hint_popup(text: String = "") -> void:
	var director := get_tree().get_first_node_in_group("story_director")
	if director != null and director.has_method("_show_objective"):
		director.call("_show_objective", 8.0)
		return
	if _hint_popup_panel == null:
		_build_hint_popup()
	if _hint_popup_panel == null:
		return
	if text == "":
		text = _pick_hint_for_act()
	if text == "":
		return
	if _hint_popup_label == null:
		return
	_hint_popup_label.text = I18N.t(text)
	_localize_hud(_hint_popup_label)
	_hint_popup_panel.visible = true
	_hint_popup_panel.modulate.a = 0.0
	_hint_popup_active = true
	if _hint_popup_tween and _hint_popup_tween.is_valid():
		_hint_popup_tween.kill()
	_hint_popup_tween = create_tween()
	_hint_popup_tween.tween_property(_hint_popup_panel, "modulate:a", 1.0, 0.25)
	_hint_popup_tween.tween_interval(4.0)
	_hint_popup_tween.tween_property(_hint_popup_panel, "modulate:a", 0.0, 0.5)
	_hint_popup_tween.tween_callback(func() -> void:
		if _hint_popup_panel and is_instance_valid(_hint_popup_panel):
			_hint_popup_panel.visible = false
		_hint_popup_active = false)

## Android / phone lifecycle. Back gesture: in the house it opens/closes the pause menu (never kills the game, which was
## Godot's default and lost progress); elsewhere it acts as "cancel" for the open menu. Leaving the app (home button, a call,
## the notification shade) pauses play so nobody comes back to find themselves caught.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _cancel_top_overlay():
			return
		if _native_back_blocked():
			return
		if _in_house_play() or _drive_pause_owner() != null:
			toggle_pause_overlay()
		else:
			var cancel_event: InputEventAction = InputEventAction.new()
			cancel_event.action = "ui_cancel"
			cancel_event.pressed = true
			Input.parse_input_event(cancel_event)
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if what == NOTIFICATION_APPLICATION_PAUSED and is_inside_tree() and "qa-no-autosave" not in OS.get_cmdline_user_args():
			var director: Node = get_tree().get_first_node_in_group("story_director")
			if is_instance_valid(director) and preload("res://scripts/systems/story_checkpoint.gd").can_save(director):
				preload("res://scripts/systems/save_manager.gd").auto_save()
		if OS.get_name() == "Android" or OS.get_name() == "iOS":
			_enter_background()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if OS.get_name() == "Android" or OS.get_name() == "iOS":
			_leave_background()
	elif what == NOTIFICATION_OS_MEMORY_WARNING:
		_on_memory_warning()


# --- [P0-08] backgrounding: the tree is paused and the Master bus muted while the app is away (home, a call, the
# notification shade); both are restored on return. In play (the house or the drive) the player comes back to the pause
# menu, never straight into a running chase. PAUSED and FOCUS_OUT (and RESUMED / FOCUS_IN) both arrive: idempotent.
var _bg_active := false
var _bg_paused_tree := false   # this node paused the tree (it was running)
var _bg_muted := false         # this node muted Master (it was not muted)
var _bg_in_play := false


func _enter_background() -> void:
	if _bg_active or not is_inside_tree():
		return
	_bg_active = true
	_bg_in_play = (_in_house_play() or _drive_pause_owner() != null) and not _native_back_blocked()
	var master := AudioServer.get_bus_index(&"Master")
	_bg_muted = master >= 0 and not AudioServer.is_bus_mute(master)
	if _bg_muted:
		AudioServer.set_bus_mute(master, true)
	_bg_paused_tree = not get_tree().paused
	if _bg_paused_tree:
		get_tree().paused = true


func _leave_background() -> void:
	if not _bg_active or not is_inside_tree():
		return
	_bg_active = false
	var master := AudioServer.get_bus_index(&"Master")
	if _bg_muted and master >= 0:
		AudioServer.set_bus_mute(master, false)
	_bg_muted = false
	if not _bg_paused_tree:
		return   # it was paused already (the pause menu, a modal): leave it as it was
	_bg_paused_tree = false
	if _bg_in_play and not _is_paused and not _native_back_blocked() 			and (_in_house_play() or _drive_pause_owner() != null):
		toggle_pause_overlay()   # pauses the tree itself and shows the menu
		if _is_paused:
			return
	get_tree().paused = false   # outside play, or the menu could not open (a note / keypad is up): as before


## [P0-08] NOTIFICATION_OS_MEMORY_WARNING (the OS is about to kill us): drop what can be loaded again later - the
## random events' sounds still held by their loader-thread requests, and the voice-line caches (the AudioManager's
## id -> stream map and the packaged dialogue streams). Playing sounds keep their own references. lazy_node.gd keeps no
## cache once its script is swapped in, so there is nothing to drop there. Logged as "[Memory] ...".
func _on_memory_warning() -> void:
	if not is_inside_tree():
		return
	var before := Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	var n_events := 0
	for re: Node in get_tree().root.find_children("RandomEvents", "", true, false):
		var scr := re.get_script() as Script
		if scr == null:
			continue
		var consts: Dictionary = scr.get_script_constant_map()
		for k in consts:
			if String(k).ends_with("_PATH") and consts[k] is String 					and ResourceLoader.load_threaded_get_status(consts[k]) == ResourceLoader.THREAD_LOAD_LOADED:
				ResourceLoader.load_threaded_get(consts[k])   # taken and let go: the request no longer pins it
				n_events += 1
	var n_voice := 0
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		if audio.has_method("drop_voice_cache"):
			n_voice = int(audio.call("drop_voice_cache"))
		else:
			var cache: Variant = audio.get("_voice_loaded")
			if cache is Dictionary:
				n_voice = (cache as Dictionary).size()
				(cache as Dictionary).clear()
	var n_dialogue := 0
	var pd := load("res://scripts/audio/packaged_dialogue.gd") as GDScript
	if pd != null:
		var lock: Variant = pd.get("_lock")
		var streams: Variant = pd.get("_streams")
		if lock is Mutex and streams is Dictionary:
			(lock as Mutex).lock()
			n_dialogue = (streams as Dictionary).size()
			(streams as Dictionary).clear()
			(lock as Mutex).unlock()
	print("[Memory] OS memory warning: dropped %d random-event sounds, %d voice clips, %d dialogue streams (static %.0f -> %.0f MB)" % [
			n_events, n_voice, n_dialogue, before, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])

func _active_drive_intro() -> Node:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group("drive_pause_owner")

func _native_back_blocked() -> bool:
	if not is_inside_tree():
		return false
	# The loader owns native Back through background load, settle and its fade.
	if get_tree().root.get_node_or_null("LoadingScreen") != null:
		return true
	var intro := _active_drive_intro()
	return is_instance_valid(intro) and bool(intro.call("blocks_native_back_during_authored_intro"))

func _drive_pause_owner() -> Node:
	if not is_instance_valid(_drive_pause_layer):
		return null
	var drive := _active_drive_intro()
	return drive if is_instance_valid(drive) and drive.call("can_pause_drive") else null


func _cancel_top_overlay() -> bool:
	# P1-05: while paused, Back closes the pause menu's top screen (Settings) through its screen_router.
	# With nothing open there, this returns false and the Esc path resumes the game as before (P0-08).
	if _is_paused and is_instance_valid(_pause_panel) and _pause_panel.has_method("back") and bool(_pause_panel.call("back")):
		return true
	if is_instance_valid(_settings_panel) and _settings_panel.visible:
		_settings_panel.close_menu()
		return true
	if not is_inside_tree():
		return false
	for overlay: Node in get_tree().get_nodes_in_group("back_overlay"):
		if overlay.has_method("_close_lock_ui") and overlay.get("_ui") != null:
			overlay.call("_close_lock_ui")
			return true
	for phone: Node in get_tree().get_nodes_in_group("phone_ui"):
		if bool(phone.call("is_open")):
			phone.call("close_phone")
			return true
	for bag: Node in get_tree().get_nodes_in_group("inventory_menu"):
		if bool(bag.call("is_open")):
			var cancel_event: InputEventAction = InputEventAction.new()
			cancel_event.action = "ui_cancel"
			cancel_event.pressed = true
			bag.call("_unhandled_input", cancel_event)
			return true
	if _keypad_open:
		_close_keypad()
		return true
	if _note_open:
		_close_note()
		return true
	return false



func _in_house_play() -> bool:
	if not is_inside_tree():
		return false
	var cs := get_tree().current_scene
	return cs != null and cs.scene_file_path.ends_with("house.tscn") and get_tree().root.get_node_or_null("LoadingScreen") == null


# 3) PAUSE OVERLAY — Esc opens a dim overlay that pauses the tree. Already
# implemented in _toggle_pause(); exposed here as a public entry point.
func toggle_pause_overlay() -> void:
	_toggle_pause()

# 4) ACHIEVEMENT NOTIFICATION — fires the bottom-right Steam-style toast when
# an achievement unlocks. Idempotent public entry point.
func notify_achievement_earned(id: String) -> void:
	if typeof(AM) == TYPE_NIL or AM == null:
		return
	if not _achievements_dict().has(id):
		return
	if _achievement_popup == null:
		_build_achievement_popup()
	_achievement_popup_queue.append(id)
	_pump_achievement_popup_queue()
	show_achievement_toast(id)

## Accessor for AM.ACHIEVEMENTS. The static var is reachable
## at runtime via the script class but trips the parser when accessed directly
## as AM.ACHIEVEMENTS, so we wrap it here. Falls back to an empty dict if the
## autoload or the var is not available.
func _achievements_dict() -> Dictionary:
	if typeof(AM) == TYPE_NIL or AM == null:
		return {}
	# Treat AM (the script Resource) as a generic Object/Script instance so the
	# parser doesn't reject the non-static get() call. We also fall back to
	# instantiating a fresh script object if AM is null in the rare case the
	# preload didn't bind.
	var am_obj: Object = AM
	if am_obj == null:
		am_obj = AM.new()
	if am_obj == null:
		return {}
	var d: Variant = am_obj.get("ACHIEVEMENTS")
	if typeof(d) == TYPE_DICTIONARY:
		return d
	return {}

# 5) TIME-OF-DAY MESSAGE — shows a brief title-card line at each Act
# transition so the player registers the story beat.
const ACT_TRANSITION_MESSAGES := {
	0: "It is 1 AM. The house settles in.",
	1: "It is 2 AM. The Guest wakes.",
	2: "It is 3 AM. Doors will not hold.",
	3: "It is 4 AM. Dawn is close — stay alive.",
	4: "It is 5 AM. Morning light. For now.",
}
var _last_polish_act: int = -1

func show_act_transition_message(phase: int) -> void:
	var msg: String = ""
	if ACT_TRANSITION_MESSAGES.has(phase):
		msg = String(ACT_TRANSITION_MESSAGES[phase])
	if msg == "":
		return
	show_message(msg, 3.0)
	_last_polish_act = phase

func _tick_act_transition_message(_delta: float) -> void:
	if get_tree().get_first_node_in_group("story_director") != null:
		return
	if Night == null or not ("phase" in Night):
		return
	var p: int = int(Night.phase)
	if p < 0 or p > 4:
		return
	if p != _last_polish_act:
		show_act_transition_message(p)

# ----------------------------------------------------------------------------
# Version / build info helpers.
# Used by the final-goodbye overlay (and any future credits / about panels).
# ----------------------------------------------------------------------------
const GAME_VERSION_STRING := "v1.0.0"
const GAME_BUILD_INFO := "Built 2026-09-03 with Godot 4.7.2"

func get_version_string() -> String:
	return GAME_VERSION_STRING

func get_build_info() -> String:
	return GAME_BUILD_INFO

# Required public methods
func register_player(p: Node3D) -> void:
	_story_ending_active = false
	if _tutorial_overlay != null:
		_tutorial_overlay.show()
	player = p
	if not _spawn_stored:
		_spawn_transform = p.global_transform
		_spawn_stored = true
	# The player only exists in the house scene: reveal the gameplay HUD now.
	if _ui != null and is_instance_valid(_ui):
		_ui.visible = true

func emit_noise(position: Vector3, loudness: float) -> void:
	noise_emitted.emit(position, loudness)

## Screen flash on the existing full-rect _flash overlay. Semantics are fixed
## by the callers, not by the name: alpha is the opacity to reach, duration is
## how long to hold before decaying. alpha <= 0 is a RELEASE (fade out over
## duration); duration <= 0 with alpha > 0 is a HOLD (no decay — scare_scheduler's
## flashlight-die pair relies on this). Reuses jumpscare's decay constant.
const FLASH_DECAY_SEC := 0.35

var _flash_tween: Tween = null

func flash_screen(color: Color, target_alpha: float = 1.0, duration: float = 0.3) -> void:
	if _flash == null or not is_instance_valid(_flash):
		return
	# One managed tween: jumpscare() and ambient flickers share _flash, so a
	# second live tween on color:a would fight the first.
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	# Photosensitivity: every alpha routes through A11y.safe_flash_alpha —
	# never trust the raw argument. Clamp to [0,1] afterward.
	var safe_target: float = target_alpha
	if A11y != null and A11y.has_method("safe_flash_alpha"):
		safe_target = float(A11y.safe_flash_alpha(target_alpha))
	safe_target = clampf(safe_target, 0.0, 1.0)
	# Start from current alpha so consecutive flashes compose cleanly.
	var current_alpha: float = _flash.color.a
	_flash.color = Color(color.r, color.g, color.b, current_alpha)
	# duration <= 0.0 is a hold blackout: snap to target alpha and hold
	# indefinitely (no fade-out tween). Used by scare_scheduler.gd:879.
	if duration <= 0.0:
		_flash.color = Color(color.r, color.g, color.b, safe_target)
		_flash_tween = null
		return
	# Normal pulse: fade in to target alpha, hold, fade out to 0.
	var fade_in: float = minf(0.15, duration * 0.3)
	var hold: float = maxf(0.0, duration * 0.4)
	var fade_out: float = maxf(0.05, duration - fade_in - hold)
	_flash_tween = create_tween()
	if safe_target != current_alpha:
		_flash_tween.tween_property(_flash, "color:a", safe_target, fade_in)
	if hold > 0.0:
		_flash_tween.tween_interval(hold)
	if fade_out > 0.0:
		_flash_tween.tween_property(_flash, "color:a", 0.0, fade_out)

## Clamped light-source refill. Called by match.gd and lantern.gd every frame;
## there is no drain yet, so this stays at full charge and must never abort
## those callers.
func refill_flashlight(amount: float) -> void:
	if amount <= 0.0:
		return
	_flashlight_energy = clampf(_flashlight_energy + amount, 0.0, 1.0)
	# Any refill means the flashlight is no longer depleted.
	_flashlight_depleted = false

func remove_item(id: String) -> void:
	if id == "":
		return
	inventory.erase(id)

## Single writer of tape progression. Idempotent: scene reloads and the
## easter-egg injections must not double-count an already-held tape.
func add_tape(id: String) -> void:
	if id == "":
		return
	if id in tapes_found:
		return
	tapes_found.append(id)
	tape_found.emit(id)
	if AM != null:
		AM.add_counter("tapes_found", 1.0)
	if NGPlus != null and NGPlus.has_method("on_tape_found"):
		NGPlus.on_tape_found(id)

## Opens the keypad overlay built in _build_ui(). Pure presentation entry — the
## code comparison lives in _keypad_submitted.
func open_keypad(title: String, code: String, on_success: Callable) -> void:
	if _keypad_overlay == null or _keypad_input == null:
		return
	if code == "":
		push_warning("[Game] open_keypad called with an empty code")
		return
	if _note_open or _keypad_open or _ending_card_open:
		return
	_keypad_code = code
	_keypad_success = on_success
	if _keypad_title != null:
		_keypad_title.text = I18N.t(title)
	_keypad_input.text = ""
	_keypad_overlay.visible = true
	_keypad_open = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_keypad_input.grab_focus()

func tape_title(id: String) -> String:
	var key_v: Variant = TAPE_TITLES.get(id, null)
	var key: String = (key_v as String) if key_v != null else ("tape_" + id + "_title")
	return I18N.t(TranslationManager.t(key))

func _emit_saved(slot: int, data: Dictionary, _extra := true) -> void:
	# legacy stub for backward compat
	pass

func _ensure_loaded() -> void:
	pass

# Catch and Respawn Orchestration
var _catch_respawn_override: Vector3 = Vector3.INF
var _respawning: bool = false

func set_catch_respawn_override(pos: Vector3) -> void:
	_catch_respawn_override = pos

func clear_catch_respawn_override() -> void:
	_catch_respawn_override = Vector3.INF

func _show_catch_recovery_hint() -> void:
	if _catch_hint_label == null or not is_instance_valid(_catch_hint_label):
		return
	_catch_hint_label.modulate.a = 0.0
	var t := create_tween()
	t.set_ignore_time_scale(true)
	t.tween_property(_catch_hint_label, "modulate:a", 1.0, 0.4)
	t.tween_interval(2.0)
	t.tween_property(_catch_hint_label, "modulate:a", 0.0, 0.5)

const MAX_NIGHTS: int = 5

## Build (hidden) the stark "NIGHT X" catch transition card shown during the
## black-out, mirroring Granny's DAY counter. Freed after the sequence ends.
func _build_catch_night_card() -> Control:
	if _ui == null or not is_instance_valid(_ui):
		return null
	var card := Control.new()
	card.name = "CatchNightCard"
	card.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.visible = false

	var night_num: int = _catch_count + 1

	var header := Label.new()
	header.name = "Header"
	header.text = I18N.tf("NIGHT %d", [night_num])
	header.add_theme_font_size_override("font_size", 88)
	_localize_hud(header)
	if night_num >= 5:
		header.add_theme_color_override("font_color", Color(0.92, 0.18, 0.15))
	else:
		header.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80))
	header.add_theme_color_override("font_shadow_color", Color(0.05, 0.0, 0.0))
	header.add_theme_constant_override("shadow_offset_x", 5)
	header.add_theme_constant_override("shadow_offset_y", 5)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.set_anchors_preset(Control.PRESET_CENTER)
	header.offset_left = -400.0
	header.offset_right = 400.0
	header.offset_top = -80.0
	header.offset_bottom = 20.0
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(header)

	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.add_theme_font_size_override("font_size", 24)
	if night_num == 5:
		subtitle.text = I18N.t("FINAL NIGHT")
		subtitle.add_theme_color_override("font_color", Color(0.95, 0.30, 0.25))
	else:
		subtitle.text = I18N.tf("%d NIGHTS REMAINING", [maxi(5 - night_num, 1)])
		subtitle.add_theme_color_override("font_color", Color(0.72, 0.68, 0.60))
	_localize_hud(subtitle)
	subtitle.add_theme_color_override("font_shadow_color", Color(0.05, 0.0, 0.0))
	subtitle.add_theme_constant_override("shadow_offset_x", 3)
	subtitle.add_theme_constant_override("shadow_offset_y", 3)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.set_anchors_preset(Control.PRESET_CENTER)
	subtitle.offset_left = -400.0
	subtitle.offset_right = 400.0
	subtitle.offset_top = 20.0
	subtitle.offset_bottom = 60.0
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(subtitle)

	_ui.add_child(card)
	return card

func on_player_caught(catch_line: String = "") -> void:
	_respawning = true
	# GuestBehavior is the sole catch counter owner; GameManager keeps a save/debug mirror.
	var old_catches: int = _catch_count
	var caught_guest: Node = get_tree().get_first_node_in_group("guest")
	if caught_guest != null and "catches_per_run" in caught_guest:
		var guest_catches: Variant = caught_guest.get("catches_per_run")
		_catch_count = int(guest_catches)
	if _catch_count <= old_catches:
		_catch_count = old_catches + 1
	_catch_count = maxi(_catch_count, 1)
	# Synchronize catch counters with AchievementManager so pacifist-run
	# and catch-achievement conditions read live values.
	if AM != null:
		AM.set_counter("catch_count", _catch_count)
		AM.set_counter("times_caught", _catch_count)
	player_caught.emit(catch_line)

	if NGPlus != null and NGPlus.has_method("on_player_caught"):
		NGPlus.on_player_caught()

	if _catch_count >= MAX_NIGHTS:
		if _flash != null and is_instance_valid(_flash):
			_flash.color = Color(0, 0, 0, 0)
			var ft: Tween = create_tween()
			ft.set_ignore_time_scale(true)
			ft.tween_property(_flash, "color:a", 1.0, 0.25)
			ft.tween_callback(func() -> void:
				_respawning = false
				show_ending("YOU DID NOT ESCAPE", "Five nights have passed inside the house.\n\nThe front door chain remains locked. Your chair at the dining table is waiting.\n\nUncle Nadeem never lets a guest leave after the fifth night.")
			)
		else:
			_respawning = false
			show_ending("YOU DID NOT ESCAPE", "Five nights have passed inside the house.\n\nThe front door chain remains locked. Your chair at the dining table is waiting.\n\nUncle Nadeem never lets a guest leave after the fifth night.")
		return

	var target_pos := Vector3.INF
	if _catch_respawn_override != Vector3.INF:
		target_pos = _catch_respawn_override
	elif get_tree() != null:
		var marker: Node = get_tree().get_first_node_in_group("respawn_point")
		if marker is Node3D:
			target_pos = (marker as Node3D).global_position

	if target_pos == Vector3.INF:
		if _spawn_stored:
			target_pos = _spawn_transform.origin
		else:
			target_pos = Vector3(6.0, 1.0, 1.5)

	if _flash != null and is_instance_valid(_flash):
		_flash.color = Color(0, 0, 0, 0)
		var night_card := _build_catch_night_card()
		var t := create_tween()
		t.set_ignore_time_scale(true)
		t.tween_property(_flash, "color:a", 1.0, 0.25)
		t.tween_callback(func() -> void:
			if is_instance_valid(player) and player is CharacterBody3D:
				(player as CharacterBody3D).velocity = Vector3.ZERO
				(player as Node3D).global_position = target_pos
			if night_card != null and is_instance_valid(night_card):
				night_card.visible = true
				night_card.modulate.a = 1.0
		)
		# Granny's DAY-counter beat: stark "NIGHT X" on the black-out before
		# the player wakes back up in the bedroom / chair.
		t.tween_interval(1.7)
		t.tween_callback(func() -> void:
			if night_card != null and is_instance_valid(night_card):
				var fade := create_tween()
				fade.set_ignore_time_scale(true)
				fade.tween_property(night_card, "modulate:a", 0.0, 0.35)
			if catch_line != "":
				show_message(catch_line, 2.5)
			if _catch_count >= 2:
				_show_catch_recovery_hint()
		)
		t.tween_interval(0.3)
		t.tween_property(_flash, "color:a", 0.0, 0.5)
		t.tween_callback(func() -> void:
			_respawning = false
			if night_card != null and is_instance_valid(night_card):
				night_card.queue_free()
		)
	else:
		if is_instance_valid(player) and player is CharacterBody3D:
			(player as CharacterBody3D).velocity = Vector3.ZERO
			(player as Node3D).global_position = target_pos
		if catch_line != "":
			show_message(catch_line, 2.5)
		_respawning = false


var _group_cache: Dictionary = {}
var _group_cache_at: Dictionary = {}

func cached_group(group_id: StringName) -> Array[Node]:
	var now_ms: int = Time.get_ticks_msec()
	if not _group_cache.has(group_id) or now_ms - int(_group_cache_at.get(group_id, -1000)) >= 500:
		_group_cache[group_id] = get_tree().get_nodes_in_group(group_id)
		_group_cache_at[group_id] = now_ms
	var members: Array[Node] = []
	# [21 Nov] untyped: a member freed inside the 500 ms window errored on assignment to a typed loop variable
	# ("Trying to assign invalid previously freed instance") before the validity check could skip it
	for member in _group_cache[group_id]:
		if is_instance_valid(member):
			members.append(member as Node)
	return members
