extends Interactable

## Bookshelf — "Search" prompt. Opens one random lore book from the dialogue
## database (only the ones the game owns — no notes are duplicated). Uses the
## Game.open_note UI to show the picked fragment so the player reads it just
## like any other piece of paper in the house.

const LORE_KEYS: Array[String] = [
	"lore_ravi_journal",
	"lore_grandma_letter",
	"lore_police_report",
	"lore_photo_negative",
	"lore_call_log_48",
]

var _searches: int = 0

func _ready() -> void:
	# WORLD-SOLIDITY PASS: big furniture blocks the player. Must land BEFORE
	# super._ready(), which applies the collision layering. NOTE: when the
	# "push the bookshelf" passage pass lands (SecretPassageTrigger exists,
	# house_builder:_build_secret_bookshelf_passage), the push/pivot code must
	# call set_block_solid(false) — same contract as door.gd opening.
	solid = true
	super._ready()
	add_to_group("bookshelf")
	prompt = "Search Books"

func interact() -> void:
	_searches += 1
	if _searches >= 5:
		Game.show_message("You've pulled every book off. The shelf is empty now.", 2.5)
		prompt = "Empty Shelf"
		return
	# Random pick — non-uniform by seeding off the search counter so the same
	# book doesn't repeat back-to-back too often.
	var idx := (_searches * 7 + randi() % LORE_KEYS.size()) % LORE_KEYS.size()
	var key := LORE_KEYS[idx]
	var entry: Dictionary = {}
	if DialogueDatabase.DIALOGUE.has(key):
		entry = DialogueDatabase.DIALOGUE[key]
	var title := String(entry.get("id", "Book")).replace("_", " ").to_upper()
	var text := String(entry.get("text", "The pages are blank."))
	Game.open_note(title, text)
	Game.show_message("A book falls open.", 1.5)
	Game.emit_noise(global_position, 0.1)