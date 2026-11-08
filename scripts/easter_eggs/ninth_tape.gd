extends Node

## Easter Egg #9 — Read all 8 tapes in order
## Trigger: The player finds and reads tapes in the canonical order
##          (birthday → dinner1998 → promise → funeral → dinner2023 →
##           hospital → watch1979 → for_aarav).
## Reward:  A 9th tape ("the_truth") appears in the inventory / as a
##          pickup-eligible entry that plays on the TV.

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# The canonical sequence the eggs expects the player to follow.
const ORDER: Array[String] = [
    "birthday",
    "dinner1998",
    "promise",
    "funeral",
    "dinner2023",
    "hospital",
    "watch1979",
    "for_aarav",
]

# The 9th tape id we'll reveal.
const NINTH_ID := "the_truth"

# How many of the canonical tapes we've seen so far.
var _progress: int = 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    if Game and Game.has_signal("tape_found"):
        Game.connect("tape_found", _on_tape_found)


func _on_tape_found(tape_id: String) -> void:
    # Compare to the next expected tape.
    if _progress >= ORDER.size():
        return
    var expected: String = ORDER[_progress]
    if tape_id == expected:
        _progress += 1
        if _progress >= ORDER.size():
            _progress = ORDER.size()
            _unlock()
    else:
        # Wrong order — reset. Encourages the player to find the canonical
        # path through the lore rather than collect in any order.
        if tape_id in ORDER:
            var idx: int = ORDER.find(tape_id)
            _progress = idx + 1


func _unlock() -> void:
    if manager == null:
        return
    # Inject the 9th tape into Game.tapes_found so the TV / save manager pick
    # it up. We bypass add_tape() (which is idempotent + message-showing) and
    # write directly so we don't pop a "you found a tape" message for a tape
    # that was never physically placed.
    if Game and not (NINTH_ID in Game.tapes_found):
        Game.tapes_found.append(NINTH_ID)
    if Game and Game.has_method("open_note"):
        Game.open_note("TAPE 9 — the_truth", """[Static.]

A child's voice, somewhere in the room.

'i was at the dinner. i was at every dinner. i was at the dinner before i was born and i will be at the dinner after i die.'

[Static.]

'i told you not to come. you came anyway. you always come anyway. you come to dinner. there is no dinner.'

[Static.]

The screen goes dark. The TV shuts itself off.

[End of recording.]""")
    manager.notify_egg("ninth_tape")
    A11y.vibrate("medium")