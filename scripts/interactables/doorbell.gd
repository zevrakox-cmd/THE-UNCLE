extends Interactable

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

## Doorbell at the front door. Rings when pressed, but no one answers.
## Plays a recorded doorbell through the positional SFX player.

## Legacy note definitions retained for compatibility; playback uses a recording.
const NOTES := [
	{"freq": 880.0, "dur": 0.18},
	{"freq": 660.0, "dur": 0.32},
]

## Registers the doorbell group and sets the default interact prompt.
func _ready() -> void:
	super._ready()
	add_to_group("doorbell")
	prompt = "Ring Bell"

## Rings the doorbell, plays the ding-dong SFX, and queues a delayed "no one comes" message.
func interact() -> void:
	Game.show_message("You press the bell. Ding. Dong.", 1.5)
	Game.emit_noise(global_position, 0.6)
	_play_ding_dong()
	# No answer: a few seconds later, the silence settles in.
	var t := get_tree().create_timer(4.0)
	t.timeout.connect(func() -> void:
		Game.show_message("Nobody comes.", 2.0)
	)

func _play_ding_dong() -> void:
	RecordedSFX.play_at(self, "doorbell", -12.0)


