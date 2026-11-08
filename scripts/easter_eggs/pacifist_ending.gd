extends Node

## Easter Egg #10 — Survive the night without ever seeing the Guest
## Trigger: The player reaches 6:00 AM (Night.MORNING) without ever being
##          caught (Game.is_pacifist_run() is true) — i.e. they never made
##          noise loud enough to attract the Guest, never sprinted, and
##          never got caught.
## Reward:  A *different* ending plays (Ending Z — "the house is empty"),
##          which is even rarer than Ending E.
##
## We piggy-back on Game's existing pacifist-run branch (Ending E) so we
## don't have to write a whole new cinematic — we just slap on a different
## ending note + ending card. We DON'T touch the existing Ending E branch
## in game_manager.gd; instead we re-write the special-ending body from here
## once the morning phase fires.

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# True if we've already swapped the ending for this run.
var _fired: bool = false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    if Night and Night.has_signal("phase_changed"):
        Night.connect("phase_changed", _on_phase_changed)


func _on_phase_changed(phase: int, _name: String) -> void:
    if _fired:
        return
    # MORNING == 4 (Phase.MORNING). game_manager treats it as 6:00 AM.
    if phase != 4:
        return
    if Game == null:
        return
    if not (Game.has_method("is_pacifist_run")):
        return
    if not bool(Game.is_pacifist_run()):
        return
    _fired = true
    _unlock()


func _unlock() -> void:
    if manager == null:
        return
    # We don't queue an ending card here — game_manager.gd already handles
    # the Ending E flow via queue_special_ending() in _on_phase_changed().
    # We just fire the message + a hidden long note immediately on top of it.
    if Game and Game.has_method("open_note"):
        Game.open_note("END CARD — SECRET", """6:00 AM.

You didn't sprint. You didn't shout. You didn't let the floorboards find the Guest's ear.

But more than that — you never saw him.

Not once. The whole long dark, you moved through the house like smoke. He was always somewhere else. The Guest is not absent; he is patient.

You sit down. The chair is cold. The Guest is already across from you, hands folded, eyes on the door. He doesn't look up.

The clock on the wall strikes 6. The humming, which never quite stopped, finally does.

He is just a man, eating dinner.

Some guests come to dinner. You stayed.

[END — you never saw the Guest, and the Guest never saw you.]

[ Secret egg #10 unlocked: the rarest of the seven endings ]""")
    manager.notify_egg("pacifist_ending")
    A11y.vibrate("medium")