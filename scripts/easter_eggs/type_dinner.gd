extends Node

## Easter Egg #2 — Type "dinner" anywhere
## Trigger: The player presses the six keys D-I-N-N-E-R in sequence on the
##          keyboard (works even while in the pause menu / in front of the TV
##          / while reading a note). Doesn't fire if a real text input
##          (keypad / LineEdit) currently has focus — typing in a code field
##          isn't a "secret word" attempt.
## Reward:  A hidden end-card pops up: "YOU CAME TO DINNER. THERE IS NO ONE ELSE."

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# Rolling buffer (last 6 characters typed).
var _buf: String = ""
const NEEDLE := "dinner"


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_process_unhandled_input(true)


func _unhandled_input(event: InputEvent) -> void:
    if not (event is InputEventKey):
        return
    var ke: InputEventKey = event as InputEventKey
    if not ke.pressed or ke.echo:
        return
    # Skip if a LineEdit / TextEdit has focus (real text entry).
    var focused := get_viewport().gui_get_focus_owner()
    if focused is LineEdit or focused is TextEdit:
        return
    var ch: String = char(ke.unicode)
    if ch == "":
        return
    # Only accumulate alphabetic characters — keeps modifier / nav keys out.
    if not ch.is_valid_identifier():
        _buf = ""
        return
    ch = ch.to_lower()
    _buf += ch
    if _buf.length() > NEEDLE.length():
        _buf = _buf.substr(_buf.length() - NEEDLE.length())
    if _buf == NEEDLE:
        _buf = ""
        _unlock()


func _unlock() -> void:
    if manager == null:
        return
    # Build a hidden "end card" via Game.open_note (it works for any long text).
    if Game and Game.has_method("open_note"):
        Game.open_note("END CARD — HIDDEN", "YOU CAME TO DINNER.\n\nThere is no one else.\n\nThe plates were already set.\n\nSit down. The food is cold. It was always cold. Eat it anyway — they will not ask you to leave twice.\n\nA chair is empty across from you. It has been empty for a very long time.\n\nThe clock reads 6:00. It has read 6:00 since before you arrived. It will read 6:00 long after you stop counting.\n\nWelcome home, Noor.\n\n[ END CARD — secret egg #2 ]")
    manager.notify_egg("dinner_word")
    A11y.vibrate("light")