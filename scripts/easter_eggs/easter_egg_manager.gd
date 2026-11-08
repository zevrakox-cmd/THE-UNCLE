extends Node

## Easter Egg Manager
## Single coordinator for all 10 hidden easter eggs. Each individual egg
## lives in its own sibling script (konami_code.gd, type_dinner.gd, etc.)
## and this manager wires them up against the Game autoload, the player
## controller, the night clock, and the existing interactable doors.
##
## Public API:
##   Game.get_easter_eggs() -> this node
##   Game.notify_easter_egg(id) -> increments count, fires signal
##
## All scripts live in scripts/easter_eggs/ — no other files are touched.

const KonamiCode := preload("res://scripts/easter_eggs/konami_code.gd")
const TypeDinner := preload("res://scripts/easter_eggs/type_dinner.gd")
const MirrorSmile := preload("res://scripts/easter_eggs/mirror_smile.gd")
const ClockReality := preload("res://scripts/easter_eggs/clock_reality.gd")
const DoorStop := preload("res://scripts/easter_eggs/door_stop.gd")
const GuestBehind := preload("res://scripts/easter_eggs/guest_behind.gd")
const FlashlightDots := preload("res://scripts/easter_eggs/flashlight_dots.gd")
const Number47 := preload("res://scripts/easter_eggs/number_47.gd")
const NinthTape := preload("res://scripts/easter_eggs/ninth_tape.gd")
const PacifistEnding := preload("res://scripts/easter_eggs/pacifist_ending.gd")

signal egg_unlocked(id: String)

# Total eggs the engine ships with (used for the secret end-card message).
const TOTAL_EGGS := 10

# Per-egg unlocked state (true once a player has triggered each one).
var _unlocked: Dictionary = {}
# Aggregate counter (used by the end-card message).
var unlocked_count: int = 0
# 47-counted items; populated by number_47.gd.
var number_47_count: int = 0

# Sub-nodes — one per egg, attached at runtime.
var _konami: Node = null
var _dinner: Node = null
var _mirror: Node = null
var _clock: Node = null
var _door: Node = null
var _guest_behind: Node = null
var _flashlight: Node = null
var _forty_seven: Node = null
var _ninth_tape: Node = null
var _pacifist: Node = null


func _ready() -> void:
	# PROCESS_MODE_ALWAYS so Konami code + typewriter "dinner" detection fire
	# even while a note or pause overlay is up.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_konami = KonamiCode.new()
	_konami.name = "KonamiCode"
	_konami.manager = self
	add_child(_konami)
	_dinner = TypeDinner.new()
	_dinner.name = "TypeDinner"
	_dinner.manager = self
	add_child(_dinner)
	_mirror = MirrorSmile.new()
	_mirror.name = "MirrorSmile"
	_mirror.manager = self
	add_child(_mirror)
	_clock = ClockReality.new()
	_clock.name = "ClockReality"
	_clock.manager = self
	add_child(_clock)
	_door = DoorStop.new()
	_door.name = "DoorStop"
	_door.manager = self
	add_child(_door)
	_guest_behind = GuestBehind.new()
	_guest_behind.name = "GuestBehind"
	_guest_behind.manager = self
	add_child(_guest_behind)
	_flashlight = FlashlightDots.new()
	_flashlight.name = "FlashlightDots"
	_flashlight.manager = self
	add_child(_flashlight)
	_forty_seven = Number47.new()
	_forty_seven.name = "Number47"
	_forty_seven.manager = self
	add_child(_forty_seven)
	_ninth_tape = NinthTape.new()
	_ninth_tape.name = "NinthTape"
	_ninth_tape.manager = self
	add_child(_ninth_tape)
	_pacifist = PacifistEnding.new()
	_pacifist.name = "PacifistEnding"
	_pacifist.manager = self
	add_child(_pacifist)


## Called by every individual egg script when its trigger fires.
## `id` is the canonical egg name (one of the keys in _EGG_INFO below).
func notify_egg(id: String) -> void:
	if _unlocked.get(id, false):
		return
	_unlocked[id] = true
	unlocked_count += 1
	egg_unlocked.emit(id)
	if Game and Game.has_method("show_message"):
		Game.show_message("[Egg %d/%d unlocked: %s]" % [unlocked_count, TOTAL_EGGS, _display_name(id)], 3.0)


func is_unlocked(id: String) -> bool:
	return bool(_unlocked.get(id, false))


## True when all 10 eggs have been triggered at least once.
func all_unlocked() -> bool:
	return unlocked_count >= TOTAL_EGGS


func _display_name(id: String) -> String:
	# Friendly names shown to the player when each egg fires.
	var names := {
		"konami": "1987 VHS",
		"dinner_word": "Hidden End Card",
		"mirror_smile": "Reflection Smiled",
		"clock_real": "Real Time",
		"door_stop": "Door Says Stop",
		"guest_behind": "You Saw Him",
		"flashlight_dots": "...",
		"number_47": "47",
		"ninth_tape": "The 9th Tape",
		"pacifist_ending": "Silent Morning",
	}
	return names.get(id, id)