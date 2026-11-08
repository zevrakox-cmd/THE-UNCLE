extends Node

## Easter Egg #7 — Hold flashlight for 5 minutes straight
## Trigger: The player keeps the flashlight "flashlight" action held for a
##          total of 300 real seconds (with the beam actually on — not in
##          a UI overlay).
## Reward:  A little ghost battery icon (3 dots, "...") appears next to the
##          flashlight prompt every frame the beam is on, until reset.

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# Seconds flashlight has been continuously held (with the beam on).
var _hold_seconds: float = 0.0
## Seconds of continuous flashlight-on hold required to unlock the easter egg (5 minutes).
const REQUIRED_SECONDS := 300.0
# Once unlocked, the dots appear until the player toggles the flashlight off.
var _unlocked: bool = false
# Small on-screen "..." battery icon.
var _dots_label: Label = null


## Enables processing in pause mode so the hold timer keeps ticking through menus.
func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_process(true)


## Tracks flashlight-on hold time, unlocking the easter egg once REQUIRED_SECONDS elapses.
func _process(delta: float) -> void:
    if Game == null or Game.player == null:
        return
    var p: Node3D = Game.player
    if not p.has_method("is_flashlight_on"):
        return
    var on: bool = bool(p.call("is_flashlight_on"))
    if on:
        _hold_seconds += delta
        if _hold_seconds >= REQUIRED_SECONDS and not _unlocked:
            _unlocked = true
            _unlock()
    else:
        _hold_seconds = 0.0
        _hide_dots()


## Fires the easter-egg unlock callback (notify the manager + play a vibration cue).
func _unlock() -> void:
    if manager == null:
        return
    manager.notify_egg("flashlight_dots")
    A11y.vibrate("medium")


## Creates or shows the persistent "..." battery label once the easter egg is unlocked.
func _process_dots_visibility() -> void:
    if Game == null or Game._ui == null:
        return
    if not _unlocked:
        _hide_dots()
        return
    if _dots_label == null:
        _dots_label = Label.new()
        _dots_label.text = "..."
        _dots_label.add_theme_font_size_override("font_size", 20)
        _dots_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.55))
        _dots_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
        _dots_label.offset_left = -370.0
        _dots_label.offset_top = 14.0
        _dots_label.offset_right = -270.0
        _dots_label.offset_bottom = 38.0
        _dots_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        Game._ui.add_child(_dots_label)
    _dots_label.visible = true


## Hides the "..." battery label when the flashlight is off or the easter egg is locked.
func _hide_dots() -> void:
    if _dots_label and is_instance_valid(_dots_label):
        _dots_label.visible = false