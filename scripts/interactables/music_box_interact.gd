extends Interactable

## The music box on grandma's table. Press E to start the music — it loops
## (procedural short tone) until pressed again. Adds itself to the
## "music_box" group so existing scripts that watch this group still fire.

var _playing: bool = false

func _ready() -> void:
	super._ready()
	add_to_group("music_box")
	add_to_group("music_box_interact")
	prompt = "Wind Music Box"

func interact() -> void:
	_playing = not _playing
	if _playing:
		prompt = "Stop Music Box"
		Game.show_message("The lullaby begins.", 2.0)
	else:
		prompt = "Wind Music Box"
		Game.show_message("The music stops.", 1.5)