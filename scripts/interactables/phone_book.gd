extends Interactable

## A 1987 phone book on the side table in the entry hall. Each interact
## "flips" to a different page. The pages are full of small, evocative
## details: a friend's number, an obituary snippet, an ad for a defunct
## local business, a child's drawing of a stick figure.
##
## Story: the phone book is old enough to have an entry for someone who
## later became relevant to the family. One of the pages lists an address
## that's the same as the family farm.

# Each page is a 2-element Array [header, body]. GDScript doesn't have
# native tuple syntax, so we use Array literals.
const PAGE_AGES: Array = [
	["INDEX",
		"A — Anderson ........... 4\nB — Brooks ............. 12\nC — Carter ............. 18\nH — Hartley ............ 47\nM — Mehta .............. 88\nP — Patel .............. 102\nS — Singh ............... 121\nT — Townsend ........... 144"],
	["HARTLEY, R.",
		"Hartley, R.\n\t214 Kettlebrook Rd.\n\t\t873-4419"],
	["HARTLEY, M.",
		"Hartley, M. (Mrs)\n\t214 Kettlebrook Rd.\n\t\t873-4419"],
	["AN OBITUARY",
		"HARTLEY — Thomas J., age 73, of Kettlebrook.\nLoving husband of Margaret. Devoted father of\nRobert (Margaret), Andrew (deceased), and Susan.\nSix grandchildren. Will be remembered at the\nstone church on Saturday at 10 a.m.\n\tIn lieu of flowers, donations to the\n\tKettlebrook Children's Home."],
	["LOCAL AD — NADEEM'S DINER",
		"NADEEM'S DINER\nOpen 24 hours.\n'Where the truckers come to talk.'\n2 miles south on Route 7."],
	["AN AD — KETTLEBROOK DRIVING SCHOOL",
		"KETTLEBROOK DRIVING SCHOOL\n\t'The package came today. I'll pick it up tomorrow.'\nCall 873-9022.\n\tSide lot, behind the church."],
	["A CHILD'S DRAWING",
		"[A small hand-drawn picture taped into the book:\n a stick figure next to a small house.\n Beneath, in a child's careful printing:\n 'MY HOUSE. THE MAN IS IN THE HOUSE.']"],
	["EMERGENCY",
		"FIRE ........ 873-0001\nPOLICE ...... 873-0002\nAMBULANCE ... 873-0003\nPOISON CTRL . 873-0044\nCLERGY ...... 873-0990"],
]

var _page_index: int = 0

func _ready() -> void:
	super._ready()
	add_to_group("phone_book")
	prompt = "Flip Phone Book"

func interact() -> void:
	var page: Array = PAGE_AGES[_page_index]
	Game.open_note("PHONE BOOK — 1987", str(page[0]) + "\n\n" + str(page[1]))
	_page_index = (_page_index + 1) % PAGE_AGES.size()
