extends Interactable

## Upstairs bed — "Sleep" prompt. Dims the screen, plays 30 seconds of a dream
## sequence (a series of message whispers), then wakes the player. Implemented
## with screen flashes + ambient messages so we don't depend on the
## cinematic_camera/ending infrastructure.

## Total duration of the dream sequence (real seconds) before the player wakes.
const SLEEP_DURATION := 30.0

# Whispered fragments that scroll during the dream. Each fires once during the
# sleep so the player can read along.
const DREAM_FRAGMENTS := [
	"a long table, two chairs, both empty",
	"someone humming, not yours, not grandmother's",
	"the chandelier is on but the room is dark",
	"a plate, set, untouched, for a thousand years",
	"the door at the end of the hall opens",
	"your brother, younger, asking why you left",
	"you wake with the word 'stay' on your lips",
]

var _sleeping: bool = false
var _dream_index: int = 0
var _next_emit_at: float = 0.0

## Registers the bed group and sets the default interact prompt.
func _ready() -> void:
	# WORLD-SOLIDITY PASS: big furniture blocks the player. Must land BEFORE
	# super._ready(), which applies the collision layering.
	solid = true
	super._ready()
	add_to_group("bed")
	prompt = "Sleep"

## Pulses a dim "REM flicker" overlay while the player is sleeping.
func _process(_delta: float) -> void:
	if not _sleeping:
		return
	# Pulse the screen dimmer a few times — a slow "REM flicker".
	if Time.get_ticks_msec() % 2000 < 80:
		Game.flash_screen(Color(0.05, 0.06, 0.10), 0.85, 0.4)

## Starts the dream sequence: dims the screen and queues the wake timer.
func interact() -> void:
	if _sleeping:
		return
	_sleeping = true
	prompt = ""
	# Arm the wake path BEFORE any presentation call. _wake_up() is the only
	# writer of _sleeping = false, so a failing flash/message here would
	# otherwise strand the player asleep with the prompt cleared.
	_dream_index = 0
	_next_emit_at = 2.0
	get_tree().create_timer(SLEEP_DURATION, false).timeout.connect(_wake_up)   # [20 Nov bug hunt] stops while paused
	# Drive the fragment timer off _process. _sleeping==true signals _process.
	_set_fragments_timer()
	Game.show_message("You lie down. The pillow smells like someone else.", 2.5)
	# Fade the screen down — a deep dim, not a hard blackout.
	Game.flash_screen(Color(0.02, 0.02, 0.05), 1.0, 1.5)

## Reschedules the next dream fragment display via a one-shot SceneTree timer.
func _set_fragments_timer() -> void:
	# Use a one-shot SceneTree timer that reschedules itself. Simpler than
	# threading intervals through _process.
	if _dream_index >= DREAM_FRAGMENTS.size():
		return
	get_tree().create_timer(_next_emit_at, false).timeout.connect(_emit_next_fragment)

## Shows the next dream fragment as an ambient message and reschedules the following one.
func _emit_next_fragment() -> void:
	if not _sleeping or _dream_index >= DREAM_FRAGMENTS.size():
		return
	Game.show_message(DREAM_FRAGMENTS[_dream_index], 3.0)
	_dream_index += 1
	# Subsequent fragments have shorter gaps — they accelerate, like
	# intrusive dreams tightening.
	_next_emit_at = maxf(1.0, 3.5 - float(_dream_index) * 0.35)
	_set_fragments_timer()

## Ends the dream, flashes a warm "wake" tone, and shows the wake-up message.
func _wake_up() -> void:
	_sleeping = false
	prompt = "Sleep"
	# Brief bright flash to signal the wake.
	Game.flash_screen(Color(0.18, 0.16, 0.14), 0.5, 0.6)
	Game.show_message("You wake. The house has been waiting.", 2.0)