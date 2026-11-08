extends Node

## Easter Egg #4 — Click the clock 7 times rapidly
## Trigger: The player clicks the in-game clock (HUD top-right) seven times
##          within 4 seconds. We detect the click because the clock is a
##          Label inside a Control — we install a thin invisible button over
##          the same screen rect.
## Reward:  The clock swaps to the *real* wall-clock time (system time) for
##          15 seconds, then reverts to the in-game night clock.

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# Click counter + sliding window.
var _clicks: int = 0
var _first_click_time_ms: int = 0
const WINDOW_MS := 4000
const TARGET_CLICKS := 7

# Cached overlay button.
var _button: Button = null
# True between unlock and reset.
var _showing_real: bool = false
var _reset_at_ms: int = 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_process(true)
    # We can't reach Game._clock from here without making a brittle name lookup,
    # so we install a deferred installer that runs once Game._ui is built.
    call_deferred("_install_overlay_button")


func _install_overlay_button() -> void:
    if Game == null or Game._ui == null or Game._clock == null:
        return
    var panel: Control = Game._clock.get_parent() as Control
    if panel == null:
        return
    var rect: Rect2 = panel.get_global_rect()
    _button = Button.new()
    _button.name = "EggClockButton"
    _button.flat = true
    _button.focus_mode = Control.FOCUS_NONE
    _button.text = ""
    _button.set_global_position(rect.position)
    _button.set_size(rect.size)
    _button.modulate = Color(1, 1, 1, 0.0)
    _button.mouse_default_cursor_shape = Control.CURSOR_ARROW
    _button.pressed.connect(_on_clock_click)
    Game._ui.add_child(_button)


func _on_clock_click() -> void:
    var now: int = Time.get_ticks_msec()
    if _clicks == 0 or (now - _first_click_time_ms) > WINDOW_MS:
        _first_click_time_ms = now
        _clicks = 1
    else:
        _clicks += 1
    if _clicks >= TARGET_CLICKS:
        _clicks = 0
        _unlock()


func _unlock() -> void:
    if manager == null:
        return
    if Game == null or Game._clock == null:
        return
    _showing_real = true
    _reset_at_ms = Time.get_ticks_msec() + 15000
    # Swap the clock text to real wall-clock time.
    var t: Dictionary = Time.get_time_dict_from_system()
    var h: int = int(t["hour"])
    var m: int = int(t["minute"])
    Game._clock.text = "%02d:%02d REAL" % [h, m]
    manager.notify_egg("clock_real")
    A11y.vibrate("light")


func _process(_delta: float) -> void:
    if not _showing_real:
        return
    if Time.get_ticks_msec() >= _reset_at_ms:
        _showing_real = false
        if Game and Game._clock:
            # Hand control back to Game._process by restoring the standard text
            # once. After that the Game autoload's per-frame writer will keep it
            # in sync with Night.time_string().
            Game._clock.text = Night.time_string()