extends Interactable

## THE FRONT DOOR — the escape that was never going to work.
## Chained -> needs Chain Cutters -> keypad code -> the trap.
## If the landline was answered 3 times (Ending D), it simply opens.

## 4-digit keypad code the player must enter after cutting the chain. Set by the photo callback.
@export var door_code: String = "2513"

var _chain_cut: bool = false
var _landline_done: bool = false
var _door_opened_loop: bool = false
var _chain_cinematic: Node = null

## Registers the front_door group and sets the default interact prompt.
func _ready() -> void:
	super._ready()
	add_to_group("front_door")
	prompt = "Front Door"

## Photo callbacks: the player can set the door code from a found photo.
func set_door_code(code: String) -> void:
	door_code = code

## Cut chain / enter code / Ending D — branches based on inventory and landline progress.
func interact() -> void:
	if _landline_done:
		_ending_d()
		return

	if _door_opened_loop:
		if Game.has_item("house_key"):
			enabled = false
			Game.show_ending("YOU ESCAPED — THE FRONT DOOR", "With the chain cut, the alarm disarmed, and the old brass deadbolt turned, the front door finally gives way.\n\nCold monsoon rain hits your face as you sprint down the porch steps into the empty street.\n\nBehind you, Uncle Nadeem stands motionless in the doorway, watching you vanish into the fog.")
			return
		Game.show_message("The keypad is disarmed, but the deadbolt needs the Old Brass Key.", 3.0)
		return

	if Game.has_item("cutters") and not _chain_cut:
		_chain_cut = true
		Game.show_message("You cut the chain. A keypad blinks awake, out of power for years.", 3.5)
		Game.emit_noise(global_position, 1.0)  # cutting a chain is LOUD
		prompt = "Enter Code"
		# Cinematic beat — slow-mo, snap burst, chain drop, camera pan to keypad.
		# Lazily build the helper; re-use across the run.
		if _chain_cinematic == null:
			var ChainBreakCinematic := load("res://scripts/visual/chain_break_cinematic.gd")
			_chain_cinematic = ChainBreakCinematic.new()
			_chain_cinematic.name = "ChainBreakCinematic"
			get_tree().current_scene.add_child(_chain_cinematic)
		_chain_cinematic.call("play", self, self)
		return

	if not _chain_cut:
		Game.show_message("Chained shut. You'd need something to cut it with.", 2.5)
		return

	Game.open_keypad("ALARM KEYPAD — 4 DIGITS", door_code, _on_code_accepted)

## Triggered when the keypad accepts the saved door_code; reveals the "you were never leaving" twist.
func _on_code_accepted() -> void:
	_door_opened_loop = true
	prompt = "Step Through"
	# The trap: the door opens into the house again. You were never leaving.
	Game.open_note("THE FRONT DOOR", """The chain falls. The keypad accepts the code with a soft, patient beep.

The door swings open.

There is no street.

There is the entry hall. Behind you. Dimmer than before.

The same hallway. The same coats on the rack. Your school jacket is gone from its hook.

Somewhere upstairs, the humming starts — and for the first time, it sounds glad.

You were never locked in.

You came home.""")
	Game.emit_noise(global_position, 1.0)

## Plays the Ending D cinematic and queues the "THE FORGIVENESS" ending card.
func _ending_d() -> void:
	# Ending D cinematic — bright warm shift, sky changes, flickers freeze,
	# clock at 11:00 AM, sepia memory overlay, voice line.
	var seq: Node = null
	if is_instance_valid(Game):
		seq = Game.get("_ending_sequences")
	if seq and seq.has_method("play_ending_d"):
		seq.play_ending_d()
	Game.open_note("THE FRONT DOOR", """The handle turns. It was never locked.

Morning light — real light, the only light — spills in from the porch.

Outside, the neighborhood is wrong in the kindest way: it is 1998, and it is sunny. The mailboxes are red. The trees are young.

Ravi stands on the porch, young, wiping his hands on a dish towel. He waves, like you were only ever late for dinner.

"There you are," he says. "Dinner's getting cold."

You can walk to him.

The door doesn't close behind you.""")
	Game.queue_ending("D", "THE FORGIVENESS")
	prompt = "Go Home"

## Called by the landline after 3 answers (Ending D).
func on_landline_completed() -> void:
	_landline_done = true
	_chain_cut = true
	enabled = true

## "Soft unlock" — drop the chain + accept any code, but DON'T mark this as the
## Ending D (forgiveness) pathway. Used by the knocking_door after its Act 4
## handle-turn sequence ends with the player walking away.
## Soft unlock: drops the chain + accepts any code, but does NOT trigger Ending D.
func soft_unlock() -> void:
	_chain_cut = true
	prompt = "Enter Code"
