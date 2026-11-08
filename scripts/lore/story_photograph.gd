extends Interactable

## Story-content item: a Polaroid that the player "shakes to develop".
## First interact: brief shake animation; the picture is still undeveloped
## (the prompt says "Shake to Develop"). Second interact: the photo is now
## "developed" — the prompt flips to "Examine" and the note opens with the
## full caption.

@export_multiline var note_text: String = ""

var _developed: bool = false

func _ready() -> void:
	super._ready()
	prompt = "Shake to Develop"

func _process(_delta: float) -> void:
	# Cheap "shake" wobble while the player is looking at the undeveloped
	# photo — a small random rotation oscillation on the parent so the
	# polaroid jitters. (Skipped once developed.)
	if _developed:
		return
	rotation.z = randf_range(-0.02, 0.02)

func interact() -> void:
	if not _developed:
		_developed = true
		prompt = "Examine"
		# Snap to a stable orientation now that it's developed.
		rotation.z = 0.0
		Game.open_note("POLAROID", "Shake. The image sharpens.\n\n(developing...)")
		return
	Game.open_note("POLAROID — 1986", note_text)
