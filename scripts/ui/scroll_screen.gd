extends ScrollContainer

## One scrolling page shared by the end credits, the endings gallery and the police report (P2-07).
## Touch drag and the mouse wheel scroll it through ScrollContainer; the right stick scrolls it on a pad (polled, so it
## never steals focus or presses); `auto_speed` rolls it by itself (the credits). Any touch, wheel or stick input pauses
## the auto-roll for `input_pause` seconds. `fast` (5x) is a press during the roll. Reduce Motion (A11y.motion_scale)
## slows the auto-roll and turns it off at full strength; manual scrolling always works.
##   const SCROLL := preload("res://scripts/ui/scroll_screen.gd")  (no class_name: load by path, like end_credits)
##   var s = SCROLL.new(); s.set_body(my_column); parent.add_child(s)
## Scroll bounds are the body's height minus the screen height, clamped to [0, max_scroll()].

signal reached_end        # the auto-roll arrived at the bottom (once per roll)
signal user_scrolled      # touch, wheel or stick input reached the page

const STICK_DEADZONE := 0.2
const STICK_SPEED_1080 := 900.0   # px/s at full right-stick deflection, 1080p
const FAST_MULTIPLIER := 5.0
const REDUCED_HOLD := 7.0         # seconds a full Reduce Motion page holds before the auto-roll reports its end

@export var auto_speed := 0.0     # px/s at 1080p; 0 = no auto-roll
@export var input_pause := 2.0    # seconds the auto-roll rests after input (0 = never pauses)
@export var use_stick := true     # right stick scrolls the page
## Tests set this to 0.0..1.0 to force a Reduce Motion strength; -1 reads the A11y autoload.
var motion_scale_override := -1.0

var fast := false
var _body: Control
var _pos := 0.0                   # float scroll position; scroll_vertical is its integer part
var _pause_left := 0.0
var _auto_done := false
var _px_scale := 1.0
var _hold_left := REDUCED_HOLD    # Reduce Motion (full): time left before reached_end fires without any movement


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	follow_focus = true
	_px_scale = clampf(get_viewport_rect().size.y / 1080.0, 0.6, 2.0)
	gui_input.connect(_on_gui_input)


## Put the page's content in the scroll. Replaces any earlier body.
func set_body(c: Control) -> void:
	if _body != null and is_instance_valid(_body):
		_body.queue_free()
	_body = c
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(c)


func body() -> Control:
	return _body


## The largest scroll_vertical the page can reach (0 when everything fits on screen).
func max_scroll() -> int:
	if _body == null:
		return 0
	var content := maxf(_body.size.y, _body.get_combined_minimum_size().y)
	return maxi(0, int(ceilf(content - size.y)))


## Screen scale for px/s speeds (screen height / 1080, clamped), as used by the auto-roll and the stick.
func px_scale() -> float:
	return _px_scale


## Move to an absolute scroll position, clamped to the bounds.
func scroll_to(px: float) -> void:
	_pos = clampf(px, 0.0, float(max_scroll()))
	scroll_vertical = int(_pos)


func position_px() -> float:
	return _pos


func set_fast(on: bool) -> void:
	fast = on


## Any touch, wheel or stick input: the auto-roll rests for input_pause seconds.
func note_input() -> void:
	if input_pause > 0.0:
		_pause_left = maxf(_pause_left, input_pause)
	user_scrolled.emit()


## 0.0 = full auto speed, 1.0 = motion killed.
func _motion() -> float:
	if motion_scale_override >= 0.0:
		return clampf(motion_scale_override, 0.0, 1.0)
	var a := get_node_or_null("/root/A11y")
	if a != null and a.has_method("motion_scale"):
		return clampf(float(a.call("motion_scale")), 0.0, 1.0)
	return 0.0


func auto_roll_allowed() -> bool:
	return auto_speed > 0.0 and not _auto_done and _motion() < 1.0


func _read_stick() -> float:
	if not use_stick:
		return 0.0
	var best := 0.0
	for dev in Input.get_connected_joypads():
		var v := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
		if absf(v) > absf(best):
			best = v
	if absf(best) <= STICK_DEADZONE:
		return 0.0
	return signf(best) * (absf(best) - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)


func _process(delta: float) -> void:
	step(delta, _read_stick())


## One frame of scrolling: stick (manual), then the auto-roll. Public so a test can drive it without frames.
func step(delta: float, stick: float = 0.0) -> void:
	if _body == null:
		return
	# the wheel and touch drag move scroll_vertical directly; follow them
	if scroll_vertical != int(_pos):
		_pos = float(scroll_vertical)
	if stick != 0.0:
		note_input()
		_pos = clampf(_pos + stick * STICK_SPEED_1080 * _px_scale * delta, 0.0, float(max_scroll()))
		scroll_vertical = int(_pos)
	var dt := delta
	if _pause_left > 0.0:
		var rest := minf(_pause_left, dt)
		_pause_left -= rest
		dt -= rest
		if dt <= 0.0:
			return
	# Full Reduce Motion: nothing moves, but the page still ends after a hold so the player is never stranded.
	if auto_speed > 0.0 and not _auto_done and _motion() >= 1.0:
		_hold_left -= dt
		if _hold_left <= 0.0:
			_auto_done = true
			reached_end.emit()
		return
	if not auto_roll_allowed():
		return
	var speed := auto_speed * _px_scale * (1.0 - _motion()) * (FAST_MULTIPLIER if fast else 1.0)
	_pos = clampf(_pos + speed * dt, 0.0, float(max_scroll()))
	scroll_vertical = int(_pos)
	if _pos >= float(max_scroll()) and not _auto_done:
		_auto_done = true
		reached_end.emit()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		note_input()
	elif event is InputEventScreenDrag:
		note_input()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var b := (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN:
			note_input()
