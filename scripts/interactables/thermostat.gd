extends Interactable

## Thermostat in the entry hall. Reads a single fixed value: 55°F (frozen
## low, like a funeral home). The player can interact to read the display —
## but the number never changes; the house is not on a working HVAC.

@export var reading: String = "55°F"

func _ready() -> void:
	super._ready()
	add_to_group("thermostat")
	prompt = "Read Thermostat"

func interact() -> void:
	Game.open_note("THERMOSTAT", """The display reads: %s.

The temperature inside hasn't moved in years. The dial is set to 'cool' but the compressor has been off for a decade — the landlord never came back to fix it.

It feels right for the house.""" % reading)