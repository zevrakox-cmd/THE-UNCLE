extends Interactable

## Doorbell at the front door. Rings when pressed, but no one answers.
## Procedural "ding-dong" via AudioStreamGenerator tones (cheap).

## Two-tone "ding-dong" note definitions: frequency (Hz) and duration (seconds).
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
	var audio := get_node_or_null("/root/Audio")
	if audio == null or not audio.has_method("play_sfx"):
		return
	var i := 0
	for note in NOTES:
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = 22050.0
		stream.buffer_length = float(note["dur"]) + 0.02
		# Defer each note so they play in order.
		var idx := i
		var t := get_tree().create_timer(0.18 * float(idx))
		t.timeout.connect(func() -> void:
			audio.call("play_sfx", stream, -6.0)
		)
		i += 1