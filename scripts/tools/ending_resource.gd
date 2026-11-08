extends Resource
class_name EndingRes
## THE UNCLE — Ending Resource
##
## A Resource describing one ending. Created by `ending_creator.gd` from
## the editor; loaded by the mod loader from
## <mod>/endings/Ending<letter>.tres and surfaced via Game.queue_ending().

## Single uppercase letter — used as the queue key.
@export var ending_letter: String = ""
## Free-form string code that the host game evaluates. Conventions:
##   "completed_act_4_within_X_minutes"
##   "killed_zero_guests"
##   "found_all_tapes"
## The host's story director parses these and decides whether to fire the
## ending at act boundaries.
@export var trigger_condition: String = ""
## Display title for the end card. Use a translation key for shippable
## endings; raw text is fine for prototypes.
@export var title: String = ""
## Long-form body shown on the end card.
@export_multiline var body: String = ""

func _to_string() -> String:
	return "EndingRes(%s)" % ending_letter