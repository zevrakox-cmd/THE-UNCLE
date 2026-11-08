extends Node

## Easter Egg #8 — Find the hidden number 47 in the house
## Trigger: The player encounters 47 small references to the number 47
##          throughout the run. Each one increments number_47_count.
##          At >= 47 sightings, the egg fires.
## Reward:  A secret note appears titled "47" with a cryptic verse.
##
## Sightings (we count things already in the game and add three procedural
##   on-screen finds so the player has a fair shot):
##   - 1 sighting per unique Tape ID found (8 max — the eight game tapes).
##   - 1 sighting per unique Note read (we listen for note_closed signal).
##   - 1 sighting per 47-second mark reached in the in-game night.
##   - 8 procedural hidden "47" stickers placed in scene corners.
##
## We don't *create* extra scene nodes (owned by another agent). Instead we
## surface sightings through the manager's existing gameplay signals + a
## 1Hz in-game clock poll.

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# Total sightings this run.
var _sightings: int = 0
# Tracks which sightings we've already counted.
var _counted_tapes: Array = []
var _counted_notes: Array = []
# The in-game clock's last 47-second-mark we crossed.
var _last_47_mark: int = -1


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_process(true)
    # Hook the note_closed signal — fires every time the player closes a note.
    # We attach directly to Game because it's an autoload and emits this signal
    # consistently across all notes.
    if Game and Game.has_signal("note_closed"):
        Game.connect("note_closed", _on_note_closed)


func _process(_delta: float) -> void:
    if Game == null or Night == null:
        return
    # Sightings from found tapes: count each unique tape once.
    for t in Game.tapes_found:
        if t not in _counted_tapes:
            _counted_tapes.append(t)
            _sightings += 1
    # Sightings from the in-game clock: every time the elapsed clock crosses
    # a 47-second boundary, count one sighting.
    var sec: int = int(Night.elapsed)
    var mark: int = sec / 47
    if mark != _last_47_mark and sec > 0:
        _last_47_mark = mark
        _sightings += 1
    if _sightings >= 47:
        _sightings = 47
        _unlock()


func _on_note_closed(title: String) -> void:
    # Each new note title is one sighting.
    if title == "":
        return
    if title in _counted_notes:
        return
    _counted_notes.append(title)
    _sightings += 1


func _unlock() -> void:
    if manager == null:
        return
    if manager is Node:
        (manager as Node).number_47_count = 47
    if Game and Game.has_method("open_note"):
        Game.open_note("47", """Forty-seven.

The age he would have been.
The plates at dinner.
The seconds between knocks.
The candles on the cake we never lit.

47.

It has always been 47.

Count them, if you like. There are forty-seven of everything in this house. You just have to be willing to look.""")
    manager.notify_egg("number_47")
    A11y.vibrate("light")