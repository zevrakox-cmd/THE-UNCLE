extends Resource
class_name ChallengeConfigRes
## THE UNCLE — Challenge Config Resource
##
## A Resource describing one custom challenge mode. Created by
## `challenge_creator.gd` from the editor; loaded by the mod loader from
## <mod>/challenges/<mode_name>.tres and surfaced in the in-game
## CHALLENGES panel.

@export var mode_name: String = ""
## Display-only copy shown in the CHALLENGES panel. Long description.
@export_multiline var description: String = ""
## Real-world minutes for one night in this mode. Clamped 1..120.
@export_range(1.0, 120.0) var night_length_minutes: float = 45.0
## Multiplier on the Guest's patrol / chase speed.
@export var guest_speed_mult: float = 1.0
## Multiplier on the Guest's hearing radius.
@export var hearing_mult: float = 1.0
## Multiplier on flashlight battery drain. 1.0 = vanilla, >1 = harder.
@export var flashlight_drain_mult: float = 1.0
## When true, every hiding spot is disabled for the entire run.
@export var hides_disabled: bool = false

func _to_string() -> String:
	return "ChallengeConfigRes(%s)" % mode_name