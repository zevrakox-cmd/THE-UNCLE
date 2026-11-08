extends Node

## Easter Egg #1 — Konami Code
## Trigger: Up Up Down Down Left Right Left Right B A (the classic NES sequence).
## Reward:  Unlocks a secret VHS tape ("TAPE_1987") in the inventory so the
##          TV will play a fake 1987 broadcast the next time it's turned on.
##
## Implementation:
##   We hook Game._unhandled_input through this manager. When a key is pressed,
##   we look it up against the Konami sequence. Each correct key advances the
##   index; a wrong key resets it back to 0.

# Up arrow, Up arrow, Down arrow, Down arrow, Left, Right, Left, Right, B, A.
const SEQUENCE: Array[int] = [
	KEY_UP, KEY_UP, KEY_DOWN, KEY_DOWN,
	KEY_LEFT, KEY_RIGHT, KEY_LEFT, KEY_RIGHT,
	KEY_B, KEY_A,
]

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null
var _progress: int = 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_process_unhandled_input(true)


func _unhandled_input(event: InputEvent) -> void:
    # We're listening on unhandled_input so it fires AFTER player_controller
    # has a chance to consume movement keys. Konami is independent of UI state
    # by design (typing in a text field still counts).
    if not (event is InputEventKey):
        return
    var ke: InputEventKey = event as InputEventKey
    if not ke.pressed or ke.echo:
        return
    var expected: int = SEQUENCE[_progress]
    if ke.physical_keycode == expected:
        _progress += 1
        if _progress >= SEQUENCE.size():
            _progress = 0
            _unlock()
    else:
        # Allow the first key (a retry starting at UP) to advance if it matches.
        _progress = 1 if ke.physical_keycode == SEQUENCE[0] else 0


func _unlock() -> void:
    if manager == null:
        return
    # Add a fake tape id to Game.tapes_found so the TV/secret-tape handler
    # picks it up. The TV script reads from Game.tapes_found and falls through
    # to a placeholder branch when it sees an unknown id — our 1987 marker.
    if Game and Game.has_method("add_tape"):
        # add_tape() is idempotent and skips unknown ids silently if no handler
        # exists, but for clarity we directly mutate the array.
        if not "tape_1987" in Game.tapes_found:
            Game.tapes_found.append("tape_1987")
    # Show a hidden TV overlay briefly as the "unlock" reward.
    if Game and Game.has_method("open_note"):
        Game.open_note("VHS — TAPE 1987", """[A 1987 broadcast — STATIC — local affiliate.]

NEWS ANCHOR: ...and the family is asking anyone with information about the boy last seen near the river to contact police. He was wearing a blue shirt. He was eleven.

STATIC.

A voice, somewhere in the room, behind the TV:

'they never found him either.'

STATIC.

[End of recording.]""")
    manager.notify_egg("konami")
    A11y.vibrate("medium")