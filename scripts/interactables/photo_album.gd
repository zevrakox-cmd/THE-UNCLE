extends Interactable

## Photo album on the dining table. Click E to flip to a random photo. Each
## "photo" is just a text caption shown via Game.open_note.

const PHOTOS := [
	["Christmas, 1998", "Grandma at the head of the table. Nadeem is twelve. You are not yet born. A dog sits under the chair."],
	["The lake, 2002", "Three boys in a rowboat. The far bank is empty. The near bank is empty. The water is black."],
	["Wedding, 2009", "Nadeem and someone whose face is missing from the photograph. You are at the edge of the frame, looking at the camera."],
	["Hospital, 2014", "Grandma in a chair by a window. She is not looking at the camera. She is looking at someone behind it."],
	["Last birthday, 2019", "You, Nadeem, the table set for three. The third chair is empty. Grandma's name is on a card in front of it. Nobody is sitting there. Everyone is acting as if someone is."],
]

func _ready() -> void:
	super._ready()
	add_to_group("photo_album")
	prompt = "Open Album"

func interact() -> void:
	var pick: Array = PHOTOS[randi() % PHOTOS.size()]
	Game.open_note("ALBUM — " + str(pick[0]), str(pick[1]))