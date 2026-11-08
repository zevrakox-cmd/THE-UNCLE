extends Interactable

## Couch — "Sit" prompt. Takes the player out of first-person for 5s, then
## returns them. Implemented as a quick camera fade + Game-driven timer; the
## player remains in place but their input is briefly frozen. No state retained
## after the sit ends.

const REST_SECONDS := 5.0

var _sitting: bool = false

func _ready() -> void:
	# WORLD-SOLIDITY PASS: big furniture blocks the player. Must land BEFORE
	# super._ready(), which applies the collision layering.
	solid = true
	super._ready()
	add_to_group("couch")
	prompt = "Sit"

func _process(_delta: float) -> void:
	# While sitting the player should not be able to interact again. We just
	# keep the prompt hidden so the raycast finds nothing useful here.
	if _sitting:
		prompt = ""

func interact() -> void:
	if _sitting:
		return
	_sitting = true
	prompt = ""
	# Arm the stand-up timer BEFORE any presentation call. _end_rest() is the
	# only writer of _sitting = false and interact() early-returns while it is
	# set, so a failing flash here would lock the player on the couch.
	get_tree().create_timer(REST_SECONDS).timeout.connect(_end_rest)
	# Visual cue: black fade for ~0.3s in, hold for the rest, fade out 0.3s.
	Game.flash_screen(Color(0, 0, 0), 1.0, 0.35)
	Game.show_message("You sit. The cushions are still warm.", 2.0)
	# Noise pulse — sitting down is louder than a footstep.
	Game.emit_noise(global_position, 0.25)

func _end_rest() -> void:
	_sitting = false
	prompt = "Sit"
	Game.show_message("You stand up.", 1.2)