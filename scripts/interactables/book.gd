extends Interactable

## A book on the bedroom bookshelf. Open it — picks a random "page" from a
## small set of excerpts (diary fragments, a recipe, a map sketch, a torn
## letter). Re-interact opens to a different page.

const PAGES := [
	"""PAGE 14

'I went down to the lake today. Mother said don't, but the ice was thin enough to skip stones on, and I wanted to see if the house on the far bank had a light on.

It did not.'""",
	"""PAGE 47 — recipe

'For the cake: three eggs. A cup of sugar. The vanilla from the jar in the back of the cupboard — not the front jar.

Do not use the front jar. The front jar is from the year Nadeem was born. We are not ready for it yet.'""",
	"""PAGE 102

A hand-drawn map of the property. The lake is shaded dark. The house has a red X over the kitchen. The basement hatch is circled three times. In the margin, in a different hand:

'i told you not to go down there.'""",
	"""PAGE 211

'I forgive you for what you did at dinner. I do not forgive you for what you did after.

If you are reading this, the door at the end of the hall is still locked. Do not open it.

— your sister'""",
	"""A loose page, not numbered.

'When the lights go out, count to ten. If the count is wrong — if there are more beats than you counted — do not look up. Walk to the table. Sit down. Wait.

If the count is less than ten: it has already noticed you.'""",
]

func _ready() -> void:
	super._ready()
	add_to_group("book")
	prompt = "Open Book"

func interact() -> void:
	var page: String = PAGES[randi() % PAGES.size()]
	Game.open_note("BOOK", page)