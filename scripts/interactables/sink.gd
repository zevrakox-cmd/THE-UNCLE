extends Interactable

## Bathroom sink — "Wash" prompt. Plays a 5-second water-run sound (a
## procedural noise stream) and then stops it. One-shot per interact.

## Duration of the procedural water-run sound played per interaction.
const WASH_SECONDS := 5.0

var _running: bool = false

## Registers the sink group and sets the default interact prompt.
func _ready() -> void:
	super._ready()
	add_to_group("sink")
	prompt = "Wash Hands"

## Starts the wash cycle: plays a water loop for WASH_SECONDS and updates the prompt.
func interact() -> void:
	if _running:
		return
	_running = true
	prompt = "Running…"
	_play_water_loop()
	Game.show_message("You wash your hands. The water never gets warm.", WASH_SECONDS)
	# Small ambient noise.
	Game.emit_noise(global_position, 0.15)
	get_tree().create_timer(WASH_SECONDS).timeout.connect(_stop_water)

## Ends the wash cycle, plays a short drip tail sound, and restores the prompt.
func _stop_water() -> void:
	_running = false
	prompt = "Wash Hands"
	# Send a tiny "drip" tail sound so the off doesn't click.
	var audio := get_node_or_null("/root/Audio")
	if audio and audio.has_method("play_sfx"):
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = 22050.0
		stream.buffer_length = 0.2
		audio.call("play_sfx", stream, -18.0)

## Generates a procedural noise stream and plays it via the Audio autoload as the water loop.
func _play_water_loop() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio == null or not audio.has_method("play_sfx"):
		return
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = WASH_SECONDS - 0.1
	audio.call("play_sfx", stream, -10.0)