extends Interactable

## A folded newspaper from 1987, tucked behind the toaster. The headline is
## about a missing child in the same county as the family farm. The article
## is short and clipped — the rest of the page is a faded advert for a tractor
## dealership and a coupon for the IGA. Re-interact doesn't change anything
## (the page is what it is).
##
## Story beat: the missing child is never named; the article makes oblique
## references to "the Hartley family farm". This is the same farm the player
## is standing in, so the implication is heavy.

const NEWSPAPER_TEXT := """THE KETTLEBROOK HERALD
Tuesday, October 13, 1987

VOL. XLII, NO. 287   —   25¢

────────────────────────────────────────

SEARCH CONTINUES FOR MISSING CHILD

A 9-year-old boy has not been seen since Sunday
afternoon, when he left a friend's house on the
south edge of town. The Hartley family home on
Kettlebrook Road is at the center of the search.
The boy's mother says he liked to walk the back
fields, and may have wandered toward the lake.

A K-9 unit from the county sheriff's office was
brought in yesterday. Volunteers are asked to
check any outbuildings on their property.

Anyone with information is asked to call the
sheriff's office at 873-0002.

────────────────────────────────────────

WANTED: Experienced tractor mechanic.
Apply in person, Kettlebrook Tractor Co.
2 miles north on Route 7. Ask for Bill.

────────────────────────────────────────

IGA — THIS WEEK ONLY!
10¢ off any brand of soup, two cans or more.
Limit 4 per customer. Good through 10-19-87.
"""

## Registers the newspaper group and sets the default interact prompt.
func _ready() -> void:
	super._ready()
	add_to_group("old_newspaper")
	prompt = "Read Newspaper"

## Opens the newspaper text in the note overlay.
func interact() -> void:
	Game.open_note("THE KETTLEBROOK HERALD — 1987", NEWSPAPER_TEXT)