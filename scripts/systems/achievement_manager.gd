extends RefCounted
# class_name AchievementManager removed to avoid the bare identifier being a class type
# (which errors when call sites do AchievementManager.has_method(...)/.call(...) — those are
# instance methods, not class statics). Consumers either:
#   (a) const AM = preload("res://scripts/systems/achievement_manager.gd") and call AM.foo()
#   (b) rely on the existing AchievementManager autoload if registered in project.godot
# This file is plain RefCounted with a static-style API; the bare AchievementManager is no
# longer a GDScript type, so script call sites must use a preloaded const for has_method/call.
# Existing preloaded consumers continue to work; bare-call consumers must add a preload.

## Static achievement registry + persistence layer (NOT autoload).
##
##   AchievementManager.ACHIEVEMENTS                 -> Dict of all 81 achievements
##   AchievementManager.unlock("first_night")        -> checks + persists
##   AchievementManager.is_unlocked(id)              -> bool
##   AchievementManager.unlocked_count()             -> int
##   AchievementManager.total_count()                -> int
##   AchievementManager.list_unlocked()              -> Array[String]
##
## Persistence: user://achievements.tres (plain JSON via FileAccess, same
## pattern as NGPlus). Hidden achievements remain hidden in the UI until
## unlocked — see AchievementManager.get_display() for the masked form.
##
## Conditions are stored as Callable factory lambdas; they're evaluated against
## the current Game / Night / NGPlus state when unlock(id) is called.

signal achievement_unlocked(id: String)

const SAVE_PATH := "user://achievements.tres"

# ---------------------------------------------------------------------------
# Achievement registry — 104 entries (21 original + 30 expansion + 10 secret + 15 hidden + 5 V2 + 10 hidden pass 2 + 13 misc). Order matters
# for the UI grid. Each entry:
#   id          : unique key
#   name        : short display label (NOT localized; tools can post-process)
#   description : one-line description
#   hidden      : if true, name/desc are masked until unlocked
#   condition   : Callable returning bool (no args)
#   icon_style  : optional procedural ColorRect pattern key
# ---------------------------------------------------------------------------

static var ACHIEVEMENTS := {
	"first_night": {
		"id": "first_night",
		"name": "First Night",
		"description": "Survive until 6 AM.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning(),
	},
	"tape_collector": {
		"id": "tape_collector",
		"name": "Tape Collector",
		"description": "Find all 8 VHS tapes.",
		"hidden": false,
		"condition": func() -> bool: return _tape_count() >= 8,
	},
	"speedrunner": {
		"id": "speedrunner",
		"name": "Speedrunner",
		"description": "Reach 6 AM in under 30 real minutes.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _run_seconds() < 1800.0,
	},
	"pacifist": {
		"id": "pacifist",
		"name": "Pacifist",
		"description": "Survive a night without being caught.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _catch_count() == 0,
	},
	"completionist": {
		"id": "completionist",
		"name": "Completionist",
		"description": "Find all 8 tapes, 4 photos, and 8 notes.",
		"hidden": false,
		"condition": func() -> bool: return _tape_count() >= 8 and _photo_count() >= 4 and _note_count() >= 8,
	},
	"lurker": {
		"id": "lurker",
		"name": "Lurker",
		"description": "Stay in a hiding spot for 3+ minutes.",
		"hidden": false,
		"condition": func() -> bool: return _longest_hide_seconds() >= 180.0,
	},
	"explorer": {
		"id": "explorer",
		"name": "Explorer",
		"description": "Visit every room of the house.",
		"hidden": false,
		"condition": func() -> bool: return _rooms_visited() >= 7,
	},
	"lone_wolf": {
		"id": "lone_wolf",
		"name": "Lone Wolf",
		"description": "Answer the landline all three times.",
		"hidden": false,
		"condition": func() -> bool: return _landline_count() >= 3,
	},
	"true_ending": {
		"id": "true_ending",
		"name": "True Ending",
		"description": "Reach Ending C.",
		"hidden": false,
		"condition": func() -> bool: return _ending_unlocked("C"),
	},
	"forgiven": {
		"id": "forgiven",
		"name": "Forgiven",
		"description": "Reach Ending D.",
		"hidden": false,
		"condition": func() -> bool: return _ending_unlocked("D"),
	},
	"loop": {
		"id": "loop",
		"name": "Loop",
		"description": "Reach Ending B.",
		"hidden": false,
		"condition": func() -> bool: return _ending_unlocked("B"),
	},
	"survivor": {
		"id": "survivor",
		"name": "Survivor",
		"description": "Reach Ending A.",
		"hidden": false,
		"condition": func() -> bool: return _ending_unlocked("A"),
	},
	"ng_plus_2": {
		"id": "ng_plus_2",
		"name": "New Game+ II",
		"description": "Clear the night on NG+1.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _ng_level_at_least(1),
	},
	"ng_plus_3": {
		"id": "ng_plus_3",
		"name": "New Game+ III",
		"description": "Clear the night on NG+2.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _ng_level_at_least(2),
	},
	"ng_plus_4": {
		"id": "ng_plus_4",
		"name": "New Game+ IV",
		"description": "Clear the night on NG+3.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _ng_level_at_least(3),
	},
	"ng_plus_endless": {
		"id": "ng_plus_endless",
		"name": "Endless Night",
		"description": "Clear the night on NG+5+.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _ng_level_at_least(5),
	},
	"perfected": {
		"id": "perfected",
		"name": "Perfected",
		"description": "Finish without losing any item to a peek-scare.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _peek_losses() == 0,
	},
	"patient": {
		"id": "patient",
		"name": "Patient",
		"description": "Wait 60+ seconds for the Guest to leave a hiding spot.",
		"hidden": false,
		"condition": func() -> bool: return _longest_hide_seconds() >= 60.0,
	},
	"flashlight_off": {
		"id": "flashlight_off",
		"name": "In the Dark",
		"description": "Complete a five-minute stretch with the flashlight off.",
		"hidden": false,
		"condition": func() -> bool: return _longest_dark_seconds() >= 300.0,
	},
	"batteries_included": {
		"id": "batteries_included",
		"name": "Batteries Included",
		"description": "Pick up a flashlight battery refill.",
		"hidden": false,
		"condition": func() -> bool: return _battery_pickups() >= 1,
	},
	"no_notes": {
		"id": "no_notes",
		"name": "No Reading",
		"description": "Finish a night without reading a single note.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _note_count() == 0,
	},
	# ---------------------------------------------------------------------------
	# SKILL-BASED achievements (10) — added in the expansion pass.
	# ---------------------------------------------------------------------------
	"first_step": {
		"id": "first_step",
		"name": "First Step",
		"description": "Took your very first step inside the house.",
		"hidden": false,
		"condition": func() -> bool: return _run_seconds() > 0.5,
		"icon_style": "footprint",
	},
	"candle_in_the_dark": {
		"id": "candle_in_the_dark",
		"name": "Candle In The Dark",
		"description": "Hid in a hiding spot for 30 seconds straight.",
		"hidden": false,
		"condition": func() -> bool: return _longest_hide_seconds() >= 30.0,
		"icon_style": "candle",
	},
	"deep_breath": {
		"id": "deep_breath",
		"name": "Deep Breath",
		"description": "Accumulated 5+ minutes of hiding across the night.",
		"hidden": false,
		"condition": func() -> bool: return _total_hide_seconds() >= 300.0,
		"icon_style": "breath",
	},
	"ghost_in_the_walls": {
		"id": "ghost_in_the_walls",
		"name": "Ghost In The Walls",
		"description": "Heard the Guest nearby without ever being seen.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("guest_heard_unseen", 1),
		"icon_style": "ghost",
	},
	"iron_will": {
		"id": "iron_will",
		"name": "Iron Will",
		"description": "Reached Act 4 without ever sprinting.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("reached_act4", 1) and int(_counters.get("sprint_count", 0)) == 0,
		"icon_style": "iron",
	},
	"pacifist_run": {
		"id": "pacifist_run",
		"name": "Pacifist Run",
		"description": "Never attacked the Guest with any weapon.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("attack_count", 0)) == 0,
		"icon_style": "dove",
	},
	"lurker_v2": {
		"id": "lurker_v2",
		"name": "True Lurker",
		"description": "Spent over half the night tucked in hiding spots.",
		"hidden": false,
		"condition": func() -> bool: return _run_seconds() > 60.0 and _total_hide_seconds() >= (_run_seconds() * 0.5),
		"icon_style": "shadow",
	},
	"marathoner": {
		"id": "marathoner",
		"name": "Marathoner",
		"description": "Walked over 500 metres in a single run.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("distance_walked", 500.0),
		"icon_style": "shoe",
	},
	"still_life": {
		"id": "still_life",
		"name": "Still Life",
		"description": "Stayed motionless for 60 seconds without being spotted.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("longest_motionless_seconds", 60.0),
		"icon_style": "statue",
	},
	"close_call": {
		"id": "close_call",
		"name": "Close Call",
		"description": "The Guest came within half a metre and never caught you.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("near_miss_count", 1) and _catch_count() == 0,
		"icon_style": "heart",
	},
	# ---------------------------------------------------------------------------
	# DISCOVERY achievements (10) — added in the expansion pass.
	# ---------------------------------------------------------------------------
	"every_room": {
		"id": "every_room",
		"name": "Every Room",
		"description": "Set foot in every room of the house.",
		"hidden": false,
		"condition": func() -> bool: return _rooms_visited() >= 7,
		"icon_style": "compass",
	},
	"every_note": {
		"id": "every_note",
		"name": "Every Note",
		"description": "Read every note scattered through the house.",
		"hidden": false,
		"condition": func() -> bool: return _note_count() >= 8,
		"icon_style": "paper",
	},
	"every_tape": {
		"id": "every_tape",
		"name": "Every Tape",
		"description": "Played all eight VHS tapes on the TV.",
		"hidden": false,
		"condition": func() -> bool: return _tape_count() >= 8,
		"icon_style": "tape",
	},
	"every_photo": {
		"id": "every_photo",
		"name": "Every Photo",
		"description": "Examined every family photo on the mantle.",
		"hidden": false,
		"condition": func() -> bool: return _photo_count() >= 4,
		"icon_style": "photo",
	},
	"every_mirror": {
		"id": "every_mirror",
		"name": "Every Mirror",
		"description": "Looked into the bathroom mirror at least three times.",
		"hidden": false,
		"condition": func() -> bool: return int(_counters.get("mirror_looks", 0)) >= 3,
		"icon_style": "mirror",
	},
	"basement_first": {
		"id": "basement_first",
		"name": "Down First",
		"description": "Chose the basement as your first stop.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("first_room_basement", 1),
		"icon_style": "stairs_down",
	},
	"upstairs_first": {
		"id": "upstairs_first",
		"name": "Up First",
		"description": "Chose the upstairs as your first stop.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("first_room_upstairs", 1),
		"icon_style": "stairs_up",
	},
	"window_watcher": {
		"id": "window_watcher",
		"name": "Window Watcher",
		"description": "Looked out five different windows.",
		"hidden": false,
		"condition": func() -> bool: return int(_counters.get("windows_looked", 0)) >= 5,
		"icon_style": "window",
	},
	"coal_room_explorer": {
		"id": "coal_room_explorer",
		"name": "Coal Room Explorer",
		"description": "Found the hidden coal room down in the basement.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("found_coal_room", 1),
		"icon_style": "coal",
	},
	"ghost_room_peek": {
		"id": "ghost_room_peek",
		"name": "Ghost Room Peek",
		"description": "Found the locked door to the Guest's room.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("found_guest_room", 1),
		"icon_style": "lock",
	},
	# ---------------------------------------------------------------------------
	# META achievements (10) — added in the expansion pass.
	# ---------------------------------------------------------------------------
	"veteran": {
		"id": "veteran",
		"name": "Veteran",
		"description": "Completed the game five times.",
		"hidden": false,
		"condition": func() -> bool: return _completed_runs() >= 5,
		"icon_style": "medal",
	},
	"completionist_night": {
		"id": "completionist_night",
		"name": "Completionist Night",
		"description": "Unlocked every original achievement in a single run.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _counter_at_least("original_21_unlocked_this_run", 21),
		"icon_style": "trophy",
	},
	"speedrunner_sub30": {
		"id": "speedrunner_sub30",
		"name": "Sub 30",
		"description": "Beat the game in under 30 real-time minutes.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _run_seconds() < 1800.0,
		"icon_style": "stopwatch",
	},
	"speedrunner_sub45": {
		"id": "speedrunner_sub45",
		"name": "Sub 45",
		"description": "Beat the game in under 45 real-time minutes.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _run_seconds() < 2700.0,
		"icon_style": "clock",
	},
	"no_save_run": {
		"id": "no_save_run",
		"name": "Live Or Die",
		"description": "Finished a run without ever using the save system.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("save_count", 0)) == 0,
		"icon_style": "flame",
	},
	"no_settings_change": {
		"id": "no_settings_change",
		"name": "No Tweaking",
		"description": "Finished a run without ever opening the settings menu.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("settings_opens", 0)) == 0,
		"icon_style": "gear",
	},
	"no_pause_run": {
		"id": "no_pause_run",
		"name": "No Pause",
		"description": "Finished a run without ever pausing the game.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("pause_count", 0)) == 0,
		"icon_style": "pause",
	},
	"no_hint_run": {
		"id": "no_hint_run",
		"name": "No Hints",
		"description": "Finished a run without seeing any tutorial hints.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("hints_seen", 0)) == 0,
		"icon_style": "question",
	},
	"perfect_run": {
		"id": "perfect_run",
		"name": "Perfect Run",
		"description": "Found every tape, every item, and reached 6 AM.",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _tape_count() >= 8 and int(_counters.get("items_collected", 0)) >= 3,
		"icon_style": "star",
	},
	"lone_wolf_night5": {
		"id": "lone_wolf_night5",
		"name": "Lone Wolf Night 5",
		"description": "Beat the night on NG+5 (Endless).",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning() and _ng_level_at_least(5),
		"icon_style": "wolf",
	},
	# ---------------------------------------------------------------------------
	# CHALLENGE-COMBO achievements (5) — completed one of the new combo modes.
	# ---------------------------------------------------------------------------
	"hardcore_speedrun_clear": {
		"id": "hardcore_speedrun_clear",
		"name": "Hardcore Speedrun",
		"description": "Beat Hard mode under the speedrun timer.",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_hardcore_speedrun_complete(),
		"icon_style": "stopwatch",
	},
	"permadeath_no_hide_clear": {
		"id": "permadeath_no_hide_clear",
		"name": "Exposed",
		"description": "Beat Permadeath without using a single hiding spot.",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_permadeath_no_hide_complete(),
		"icon_style": "skull",
	},
	"daily_speedrun_clear": {
		"id": "daily_speedrun_clear",
		"name": "Daily Sprint",
		"description": "Beat today's Daily under the speedrun timer.",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_daily_speedrun_complete(),
		"icon_style": "calendar",
	},
	"flashlight_speedrun_clear": {
		"id": "flashlight_speedrun_clear",
		"name": "Blackout Run",
		"description": "Beat Flashlight Only mode under the speedrun timer.",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_flashlight_speedrun_complete(),
		"icon_style": "bulb",
	},
	"endless_daily_clear": {
		"id": "endless_daily_clear",
		"name": "Forever Daily",
		"description": "Beat today's Daily on Endless mode.",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_endless_daily_complete(),
		"icon_style": "infinity",
	},
	# ---------------------------------------------------------------------------
	# EXPANSION CHALLENGE achievements (5) — Sprint / Flashlight Only /
	# Lights Out / No Tapes / Reverse.
	# ---------------------------------------------------------------------------
	"sprint": {
		"id": "sprint",
		"name": "Sprint",
		"description": "Cleared Sprint Mode (15-min night, faster everything).",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning(),
		"icon_style": "sprint",
	},
	"torchbearer": {
		"id": "torchbearer",
		"name": "Torchbearer",
		"description": "Cleared Flashlight Only mode (3x drain, 5 batteries).",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning(),
		"icon_style": "torchbearer",
	},
	"blind": {
		"id": "blind",
		"name": "Blind",
		"description": "Cleared Lights Out (no lights, 1 battery).",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning(),
		"icon_style": "blind",
	},
	"quiet_night": {
		"id": "quiet_night",
		"name": "Quiet Night",
		"description": "Cleared No-Tapes (no tapes, no TV, no Guest).",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning(),
		"icon_style": "quiet_night",
	},
	"rewind": {
		"id": "rewind",
		"name": "Rewind",
		"description": "Cleared Reverse Mode (clock counts backwards).",
		"hidden": false,
		"condition": func() -> bool: return _has_reached_morning(),
		"icon_style": "rewind",
	},
	# ---------------------------------------------------------------------------
	# SECRET achievements (10) — hidden until unlocked. Each rewards unusual or
	# curious player behaviours discovered by exploration, patience or attention
	# to detail. Conditions reference runtime counters set by the gameplay
	# layer (or helpers derived from Game / Night / NGPlus state) so the
	# registry stays forward-compatible even if a key hasn't been wired yet.
	# ---------------------------------------------------------------------------
	"the_visitor": {
		"id": "the_visitor",
		"name": "The Visitor",
		"description": "Looked at yourself in the bathroom mirror without using a scare.",
		"hidden": true,
		"condition": func() -> bool: return _counter_at_least("mirror_looks", 1) and int(_counters.get("scare_uses", 0)) == 0,
		"icon_style": "mirror",
	},
	"the_wait": {
		"id": "the_wait",
		"name": "The Wait",
		"description": "Waited at the dinner table for ten real minutes without doing anything.",
		"hidden": true,
		"condition": func() -> bool: return float(_counters.get("dinner_table_idle_seconds", 0.0)) >= 600.0,
		"icon_style": "candle",
	},
	"the_keeper": {
		"id": "the_keeper",
		"name": "The Keeper",
		"description": "Read every note scattered throughout the house.",
		"hidden": true,
		"condition": func() -> bool: return _note_count() >= 8 and int(_counters.get("every_note_run", 0)) >= 1,
		"icon_style": "paper",
	},
	"the_lurker": {
		"id": "the_lurker",
		"name": "The Lurker",
		"description": "Stayed in a single hiding spot for the entirety of Act 4.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("act4_complete_hide", 0)) >= 1 and _counter_at_least("act4_single_hide_seconds", 60.0),
		"icon_style": "shadow",
	},
	"the_listener": {
		"id": "the_listener",
		"name": "The Listener",
		"description": "Heard every Guest vocalization type at least once.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("guest_vocals_seen", 0)) >= 5,
		"icon_style": "ear",
	},
	"the_collector": {
		"id": "the_collector",
		"name": "The Collector",
		"description": "Picked up every item in the house in a single run.",
		"hidden": true,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("items_picked_run", 0)) >= int(_counters.get("items_total_in_house", 1)),
		"icon_style": "basket",
	},
	"the_letter": {
		"id": "the_letter",
		"name": "The Letter",
		"description": "Found the hidden letter tucked inside the book.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("book_letter_found", 0)) >= 1,
		"icon_style": "envelope",
	},
	"the_phone": {
		"id": "the_phone",
		"name": "The Phone",
		"description": "Picked up the entry hall telephone at least once.",
		"hidden": true,
		"condition": func() -> bool: return _landline_count() >= 1,
		"icon_style": "phone",
	},
	"the_door": {
		"id": "the_door",
		"name": "The Door",
		"description": "Opened the back door in Act 4 without ever getting the car.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("back_door_opened_act4", 0)) >= 1 and int(_counters.get("car_keys_taken", 0)) == 0,
		"icon_style": "door",
	},
	"the_wall": {
		"id": "the_wall",
		"name": "The Wall",
		"description": "Walked the entire perimeter of the house within one metre of every wall.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("perimeter_complete", 0)) >= 1,
		"icon_style": "footprint",
	},
	# --- Endings Expansion: E / F / G ---------------------------------------
	# Ending E — "The Long Night" (pacifist-run patience). Rarest ending:
	# survive to 6 AM without being caught, making noise, or sprinting.
	"patience_ending": {
		"id": "patience_ending",
		"name": "Long Night",
		"description": "Reach Ending E — survive without being heard.",
		"hidden": false,
		"condition": func() -> bool: return _ending_unlocked("E"),
	},
	# Ending F — "The Departure" (coward). Get in the car before 6 AM.
	"departure": {
		"id": "departure",
		"name": "Departure",
		"description": "Reach Ending F — drove away.",
		"hidden": false,
		"condition": func() -> bool: return _ending_unlocked("F"),
	},
	# Ending G — "47" (the secret true ending). 1% of players.
	# Hidden until unlocked so the prerequisites stay a mystery.
	"secret_47": {
		"id": "secret_47",
		"name": "47",
		"description": "Reach Ending G — ???",
		"hidden": true,
		"condition": func() -> bool: return _ending_unlocked("G"),
	},
	# ---------------------------------------------------------------------------
	# HIDDEN achievements (5) — unlock-only behaviours discovered by playing
	# past the obvious objectives. Each references a runtime counter the
	# gameplay layer can populate with set_counter/add_counter. If a key
	# hasn't been wired yet, the helper returns 0/false and the achievement
	# stays locked — forward-compatible with future wiring.
	# ---------------------------------------------------------------------------
	"stayed_up_past_5am": {
		"id": "stayed_up_past_5am",
		"name": "Night Owl",
		"description": "Played past 5 AM.",
		"hidden": true,
		"condition": func() -> bool: return _counter_at_least("in_game_hour_5am", 1.0),
		"icon_style": "clock",
	},
	"didnt_open_any_door": {
		"id": "didnt_open_any_door",
		"name": "Sealed In",
		"description": "Reached 6 AM without opening a single door.",
		"hidden": true,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("doors_opened_count", 0)) == 0,
		"icon_style": "lock",
	},
	"carried_an_item_through_a_door": {
		"id": "carried_an_item_through_a_door",
		"name": "Hands Full",
		"description": "Physically carried an item through a doorway.",
		"hidden": true,
		"condition": func() -> bool: return _counter_at_least("item_carried_through_door", 1.0),
		"icon_style": "basket",
	},
	"made_it_to_the_attic": {
		"id": "made_it_to_the_attic",
		"name": "Up The Ladder",
		"description": "Climbed the attic ladder.",
		"hidden": true,
		"condition": func() -> bool: return _counter_at_least("attic_ladder_climbed", 1.0),
		"icon_style": "stairs_up",
	},
	"sat_still_for_10_min": {
		"id": "sat_still_for_10_min",
		"name": "Statue",
		"description": "Didn't move for ten straight minutes.",
		"hidden": true,
		"condition": func() -> bool: return _counter_at_least("longest_motionless_seconds", 600.0),
		"icon_style": "statue",
	},
	# ---------------------------------------------------------------------------
	# CHALLENGE achievements (10) — one per challenge mode. Unlocked when the
	# matching Challenge helper reports a completed run for that mode. Each
	# is gated on the gameplay layer having wired the relevant counter or
	# Challenge mode flag; if the wiring is missing the helper returns false
	# and the achievement stays locked — forward-compatible.
	# ---------------------------------------------------------------------------
	"iron_will_v2": {
		"id": "iron_will_v2",
		"name": "Iron Will",
		"description": "Cleared Hard mode (one life, no second chances).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_hardcore_complete(),
		"icon_style": "iron",
	},
	"speedrunner_v2": {
		"id": "speedrunner",
		"name": "Speedrunner",
		"description": "Cleared Speedrun mode (clock against you).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_speedrun_hard_complete(),
		"icon_style": "stopwatch",
	},
	"ghost": {
		"id": "ghost",
		"name": "Ghost",
		"description": "Cleared Permadeath mode (one life, final death).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_permadeath_complete(),
		"icon_style": "ghost",
	},
	"lone_wolf_v2": {
		"id": "lone_wolf",
		"name": "Lone Wolf",
		"description": "Cleared No-Hide mode (no hiding spots allowed).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_no_hide_complete(),
		"icon_style": "wolf",
	},
	"daily_hero": {
		"id": "daily_hero",
		"name": "Daily Hero",
		"description": "Beat the daily challenge seven days in a row.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("daily_streak", 7.0),
		"icon_style": "calendar",
	},
	"sprint_champion": {
		"id": "sprint_champion",
		"name": "Sprint Champion",
		"description": "Cleared Sprint mode (15-min night, faster everything).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_sprint_complete(),
		"icon_style": "sprint",
	},
	"torchbearer_v2": {
		"id": "torchbearer",
		"name": "Torchbearer",
		"description": "Cleared Flashlight Only mode (3x drain, 5 batteries).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_flashlight_only_complete(),
		"icon_style": "torchbearer",
	},
	"blind_v2": {
		"id": "blind",
		"name": "Blind",
		"description": "Cleared Lights Out (no lights, 1 battery).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_lights_out_complete(),
		"icon_style": "blind",
	},
	"quiet_night_v2": {
		"id": "quiet_night",
		"name": "Quiet Night",
		"description": "Cleared No-Tapes (no tapes, no TV, no Guest).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_no_tapes_complete(),
		"icon_style": "quiet_night",
	},
	"rewinder": {
		"id": "rewinder",
		"name": "Rewinder",
		"description": "Cleared Reverse mode (clock counts backwards).",
		"hidden": false,
		"condition": func() -> bool: return Challenge != null and Challenge.has_reverse_complete(),
		"icon_style": "rewind",
	},
	# ---------------------------------------------------------------------------
	# HIDDEN ACHIEVEMENT PASS 2 (10) — additional hidden unlock-only behaviours.
	# Each references runtime counters the gameplay layer can populate via
	# set_counter / add_counter. If a key hasn't been wired yet, the helper
	# returns 0 / false and the achievement stays locked — forward-compatible.
	# ---------------------------------------------------------------------------
	"sat_at_table_for_10_min": {
		"id": "sat_at_table_for_10_min",
		"name": "Dinner Guest",
		"description": "Sat at the dinner table for ten straight minutes without ever leaving the chair.",
		"hidden": true,
		"condition": func() -> bool: return float(_counters.get("chair_table_idle_seconds", 0.0)) >= 600.0,
		"icon_style": "candle",
	},
	"walked_every_room": {
		"id": "walked_every_room",
		"name": "Cartographer",
		"description": "Set foot in every room of the house in a single run.",
		"hidden": true,
		"condition": func() -> bool: return _rooms_visited() >= 7,
		"icon_style": "compass",
	},
	"never_sprinted": {
		"id": "never_sprinted",
		"name": "Slow And Steady",
		"description": "Finished a run without ever pressing the sprint key.",
		"hidden": true,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("sprint_count", 0)) == 0,
		"icon_style": "footprint",
	},
	"read_all_notes": {
		"id": "read_all_notes",
		"name": "Bibliophile",
		"description": "Read every one of the eight scattered notes.",
		"hidden": true,
		"condition": func() -> bool: return _note_count() >= 8,
		"icon_style": "paper",
	},
	"found_all_tapes": {
		"id": "found_all_tapes",
		"name": "Archivist",
		"description": "Found every VHS tape hidden around the house.",
		"hidden": true,
		"condition": func() -> bool: return _tape_count() >= 8,
		"icon_style": "tape",
	},
	"examined_all_photos": {
		"id": "examined_all_photos",
		"name": "Family Album",
		"description": "Examined every photo on the mantle.",
		"hidden": true,
		"condition": func() -> bool: return _photo_count() >= 4,
		"icon_style": "photo",
	},
	"never_used_flashlight": {
		"id": "never_used_flashlight",
		"name": "Shadow Walker",
		"description": "Finished a run without ever turning the flashlight on.",
		"hidden": true,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("flashlight_on_count", 0)) == 0,
		"icon_style": "bulb",
	},
	"used_all_doors": {
		"id": "used_all_doors",
		"name": "Doorman",
		"description": "Opened every door in the house at least once.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("unique_doors_opened", 0)) >= int(_counters.get("total_doors_in_house", 1)),
		"icon_style": "door",
	},
	"picked_up_every_item": {
		"id": "picked_up_every_item",
		"name": "Pack Rat",
		"description": "Picked up every interactable item in the house in a single run.",
		"hidden": true,
		"condition": func() -> bool: return _has_reached_morning() and int(_counters.get("items_picked_run", 0)) >= int(_counters.get("items_total_in_house", 1)),
		"icon_style": "basket",
	},
	"sat_in_each_chair": {
		"id": "sat_in_each_chair",
		"name": "Seat Filler",
		"description": "Sat in every chair in the house at least once.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("unique_chairs_sat", 0)) >= int(_counters.get("total_chairs_in_house", 1)),
		"icon_style": "chair",
	},
	# ---------------------------------------------------------------------------
	# ACHIEVEMENT V2 (5) — narrative-driven discoveries from the expanded
	# house scene. Each references a runtime counter the gameplay layer can
	# populate via set_counter / add_counter. Forward-compatible: if a key
	# hasn't been wired yet, the helper returns 0 / false and the achievement
	# stays locked.
	# ---------------------------------------------------------------------------
	"opened_front_door": {
		"id": "opened_front_door",
		"name": "Knock Knock",
		"description": "Opened the front door for the first time.",
		"hidden": false,
		"condition": func() -> bool: return _counter_at_least("front_door_opened_count", 1.0),
		"icon_style": "door",
	},
	"found_ravi_journal": {
		"id": "found_ravi_journal",
		"name": "Nadeem's Confession",
		"description": "Found Nadeem's journal.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("ravi_journal_found", 0)) >= 1,
		"icon_style": "paper",
	},
	"found_hidden_key": {
		"id": "found_hidden_key",
		"name": "Hidden Key",
		"description": "Found the secret key in the rocking chair.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("rocking_chair_key_found", 0)) >= 1,
		"icon_style": "key",
	},
	"sat_in_chair_for_5_min": {
		"id": "sat_in_chair_for_5_min",
		"name": "Dinner For One",
		"description": "Sat at the dinner table for 5+ minutes.",
		"hidden": false,
		"condition": func() -> bool: return float(_counters.get("chair_table_idle_seconds", 0.0)) >= 300.0,
		"icon_style": "chair",
	},
	"found_all_secrets": {
		"id": "found_all_secrets",
		"name": "Secret Hunter",
		"description": "Found all hidden objects.",
		"hidden": true,
		"condition": func() -> bool: return int(_counters.get("secrets_found", 0)) >= int(_counters.get("total_secrets_in_house", 1)),
		"icon_style": "star",
	},
}

# Runtime counters (set by GameManager; reset each run).
static var _unlocked: Dictionary = {}     # id -> true
static var _counters: Dictionary = {       # runtime counters (not persisted)
	"tapes_found": 0,
	"notes_read": 0,
	"photos_examined": 0,
	"longest_hide_seconds": 0.0,
	"current_hide_seconds": 0.0,
	"longest_dark_seconds": 0.0,
	"current_dark_seconds": 0.0,
	"catch_count": 0,
	"landline_answered": 0,
	"peek_losses": 0,
	"battery_pickups": 0,
	"rooms_visited": 0,
	"ended_letter": "",
	"reached_morning": false,
	"run_seconds": 0.0,
	"ng_level": 0,
}
static var _last_loaded: bool = false

## Singleton-style signal bus used by static methods (since static funcs can't
## emit signals directly). One instance is created lazily the first time a
static var _bus = null

## static method is called. Other code can connect to its signals normally.

static func _bus_singleton() -> Variant:
	if _bus == null:
		_bus = (load("res://scripts/systems/achievement_manager.gd") as GDScript).new()
	return _bus  # bus is Variant (RefCounted instance)


# ---------------------------------------------------------------------------
# Lifecycle helpers
# ---------------------------------------------------------------------------

static func _ensure_loaded() -> void:
	if _last_loaded:
		return
	_load()
	_last_loaded = true

static func reset_run_counters() -> void:
	# Called by GameManager.reset_run() — clears transient counters but keeps
	# the persistent unlocked set.
	for k in _counters.keys():
		match k:
			"longest_hide_seconds", "longest_dark_seconds", "run_seconds":
				_counters[k] = 0.0
			_:
				# Numeric types reset to 0, string reset to ""
				var v = _counters[k]
				if typeof(v) == TYPE_STRING:
					_counters[k] = ""
				else:
					_counters[k] = 0
	_counters["current_hide_seconds"] = 0.0
	_counters["current_dark_seconds"] = 0.0

# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

## Returns true if the achievement is unlocked.
static func is_unlocked(id: String) -> bool:
	_ensure_loaded()
	return bool(_unlocked.get(id, false))

## Attempts to unlock an achievement. Checks its condition, persists if it
## fires, and emits achievement_unlocked on the singleton bus.
static func unlock(id: String) -> void:
	_ensure_loaded()
	if not ACHIEVEMENTS.has(id):
		push_warning("AchievementManager: unknown id '%s'" % id)
		return
	if _unlocked.get(id, false):
		return
	var entry: Dictionary = ACHIEVEMENTS[id]
	var cond: Callable = entry.get("condition", Callable())
	if not cond.is_valid():
		return
	if not cond.call():
		return
	_unlocked[id] = true
	_save()
	_bus_singleton().achievement_unlocked.emit(id)

## Forces an unlock, bypassing the condition (for tests / debug).
static func force_unlock(id: String) -> void:
	_ensure_loaded()
	if not ACHIEVEMENTS.has(id):
		return
	if _unlocked.get(id, false):
		return
	_unlocked[id] = true
	_save()
	_bus_singleton().achievement_unlocked.emit(id)

## Counter / progress updates from gameplay code.
static func set_counter(key: String, value: Variant) -> void:
	_ensure_loaded()
	_counters[key] = value

static func add_counter(key: String, delta: float) -> void:
	_ensure_loaded()
	_counters[key] = float(_counters.get(key, 0.0)) + delta

static func get_counter(key: String) -> Variant:
	_ensure_loaded()
	return _counters.get(key, 0)

static func unlocked_count() -> int:
	_ensure_loaded()
	return _unlocked.size()

static func total_count() -> int:
	return ACHIEVEMENTS.size()

static func list_unlocked() -> Array:
	_ensure_loaded()
	return _unlocked.keys()

## Returns an Array of Dicts suitable for a UI grid. Hidden + locked entries
## have their name/description replaced with "???".
static func get_display_entries() -> Array:
	_ensure_loaded()
	var out: Array = []
	for id in ACHIEVEMENTS.keys():
		var e: Dictionary = ACHIEVEMENTS[id].duplicate()
		var unlocked := is_unlocked(id)
		if not unlocked and bool(e.get("hidden", false)):
			e["name"] = "???"
			e["description"] = "???"
		e["unlocked"] = unlocked
		out.append(e)
	return out

## Reset all progress — for debug menus.
static func reset_all() -> void:
	_unlocked.clear()
	reset_run_counters()
	_save()

# ---------------------------------------------------------------------------
# Counter conditions (private)
# ---------------------------------------------------------------------------

static func _has_reached_morning() -> bool:
	if _counters.get("reached_morning", false):
		return true
	# Fall back to Night autoload if our counter hasn't been set
	if Engine.has_singleton("Night") == false and Night != null:
		if Night.phase == Night.Phase.MORNING:
			return true
	return false

static func _tape_count() -> int:
	if _counters.get("tapes_found", 0) > 0:
		return int(_counters["tapes_found"])
	if Game != null:
		return Game.tapes_found.size()
	return 0

static func _photo_count() -> int:
	if _counters.get("photos_examined", 0) > 0:
		return int(_counters["photos_examined"])
	return 0

static func _note_count() -> int:
	if _counters.get("notes_read", 0) > 0:
		return int(_counters["notes_read"])
	return 0

static func _catch_count() -> int:
	if _counters.get("catch_count", 0) > 0:
		return int(_counters["catch_count"])
	if NGPlus != null:
		return NGPlus.total_catches
	return 0

static func _landline_count() -> int:
	return int(_counters.get("landline_answered", 0))

static func _longest_hide_seconds() -> float:
	return float(_counters.get("longest_hide_seconds", 0.0))

static func _longest_dark_seconds() -> float:
	return float(_counters.get("longest_dark_seconds", 0.0))

static func _peek_losses() -> int:
	return int(_counters.get("peek_losses", 0))

static func _battery_pickups() -> int:
	return int(_counters.get("battery_pickups", 0))

static func _rooms_visited() -> int:
	return int(_counters.get("rooms_visited", 0))

static func _ending_unlocked(letter: String) -> bool:
	var stored: String = String(_counters.get("ended_letter", ""))
	if stored == letter:
		return true
	if NGPlus != null and NGPlus.has_ending(letter):
		return true
	return false

static func _ng_level_at_least(n: int) -> bool:
	return int(_counters.get("ng_level", 0)) >= n

static func _run_seconds() -> float:
	return float(_counters.get("run_seconds", 0.0))

# ---------------------------------------------------------------------------
# Helpers added during the achievement-expansion pass. Each accepts a counter
# key that the gameplay layer can populate with set_counter/add_counter. If
# a key is never set, the helper returns 0 / false and the achievement stays
# locked — this keeps the registry forward-compatible with future wiring.
# ---------------------------------------------------------------------------

static func _counter_at_least(key: String, threshold: float) -> bool:
	return float(_counters.get(key, 0.0)) >= threshold

static func _counter_equals(key: String, value: Variant) -> bool:
	return _counters.get(key, 0.0) == value

static func _total_hide_seconds() -> float:
	# Falls back to longest segment when cumulative hide time isn't tracked.
	# Hidden counter key: total_hide_seconds (preferred).
	var total: float = float(_counters.get("total_hide_seconds", 0.0))
	if total > 0.0:
		return total
	return _longest_hide_seconds()

static func _completed_runs() -> int:
	# Prefer the NGPlus persistent run count, fall back to the local counter.
	if NGPlus != null and "run_count" in NGPlus:
		return int(NGPlus.run_count)
	return int(_counters.get("completed_runs", 0))

# ---------------------------------------------------------------------------
# Persistence
# ---------------------------------------------------------------------------

static func _save() -> void:
	var data := {
		"unlocked": _unlocked,
		"version": 1,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("AchievementManager: failed to open %s for write" % SAVE_PATH)
		return
	f.store_string(JSON.stringify(data))
	f.close()

static func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	var u: Variant = data.get("unlocked", {})
	if typeof(u) == TYPE_DICTIONARY:
		_unlocked.clear()
		for k in u.keys():
			_unlocked[str(k)] = bool(u[k])