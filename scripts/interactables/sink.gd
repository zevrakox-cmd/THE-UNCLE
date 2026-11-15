extends Interactable

const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

## Bathroom sink — "Wash" prompt. Plays recorded running water for five
## seconds and then stops it. One wash cycle per interact.

## Duration of the recorded water loop played per interaction.
const WASH_SECONDS := 5.0

var _running: bool = false
var _water_audio: AudioStreamPlayer3D = null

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
	if is_instance_valid(_water_audio):
		_water_audio.stop()
		_water_audio.queue_free()
	_water_audio = null
	RecordedSFX.play_at(self, "drip", -22.0)


## Starts localized running water; _stop_water owns its stop/free lifecycle.
func _play_water_loop() -> void:
	if is_instance_valid(_water_audio):
		_water_audio.queue_free()
	_water_audio = RecordedSFX.play_at(self, "water_loop", -20.0)


