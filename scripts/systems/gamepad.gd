class_name Gamepad
extends Node
## Controller support (P1 K8, 17 Nov): every action on a pad, right-stick look, the prompt glyph that matches the pad in
## the player's hands, and rumble on the scares. A11y (autoload) adds one of these at start-up, so it works in every
## scene, menu and cinematic without touching their scripts.
##
## Layout (Xbox names; PlayStation shows its own symbols):
##   left stick move · right stick look · L3 sprint · R3 crouch
##   A interact · X jump · Y inventory · B back / pause · Start pause · View phone
##   LB throw · RB drop · LT hold breath · RT torch

## action → [button index or -1, trigger axis or -1]
const BINDINGS := {
	"interact": [JOY_BUTTON_A, -1],
	"jump": [JOY_BUTTON_X, -1],
	"inventory": [JOY_BUTTON_Y, -1],
	"sprint": [JOY_BUTTON_LEFT_STICK, -1],
	"crouch": [JOY_BUTTON_RIGHT_STICK, -1],
	"throw": [JOY_BUTTON_LEFT_SHOULDER, -1],
	"drop": [JOY_BUTTON_RIGHT_SHOULDER, -1],
	"hold_breath": [-1, JOY_AXIS_TRIGGER_LEFT],
	"flashlight": [-1, JOY_AXIS_TRIGGER_RIGHT],
	"phone": [JOY_BUTTON_BACK, -1],
	"ui_cancel": [JOY_BUTTON_START, -1],
}
const XBOX := {"interact": "A", "jump": "X", "inventory": "Y", "sprint": "L3", "crouch": "R3", "throw": "LB", "drop": "RB",
		"hold_breath": "LT", "flashlight": "RT", "phone": "VIEW", "ui_cancel": "B",
	"ui_accept": "A", "menu_reset": "Y", "menu_tab_prev": "LB", "menu_tab_next": "RB", "menu_change": "D-pad"}
const SONY := {"ui_accept": "✕", "menu_reset": "△", "menu_tab_prev": "L1", "menu_tab_next": "R1", "menu_change": "D-pad",
		"interact": "✕", "jump": "□", "inventory": "△", "sprint": "L3", "crouch": "R3", "throw": "L1", "drop": "R1",
		"hold_breath": "L2", "flashlight": "R2", "phone": "SHARE", "ui_cancel": "○"}

const DEADZONE := 0.16
const LOOK_PX_PER_SEC := 1050.0   # full deflection ≈ 120°/s at the default sensitivity (player: 0.002 rad per px)

signal device_changed(using_pad: bool)

static var using_pad := false
static var _sony := false


static func install() -> void:
	for action: String in BINDINGS:
		if action == "throw":
			continue   # LB is handled as a chord in _process so a lean never starts a throw.
		if not InputMap.has_action(action):
			continue   # its owner registers it with its keys first (phone, inventory); the pad joins on the next pass
		var b: Array = BINDINGS[action]
		var has := false
		for ev in InputMap.action_get_events(action):
			if (int(b[0]) >= 0 and ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == int(b[0])) \
					or (int(b[1]) >= 0 and ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis == int(b[1])):
				has = true
		if has:
			continue
		if int(b[0]) >= 0:
			var jb := InputEventJoypadButton.new()
			jb.device = -1
			jb.button_index = int(b[0]) as JoyButton
			InputMap.action_add_event(action, jb)
		else:
			var jm := InputEventJoypadMotion.new()
			jm.device = -1
			jm.axis = int(b[1]) as JoyAxis
			jm.axis_value = 1.0
			InputMap.action_add_event(action, jm)


## The label for an action's button on the current device ("E", "A", "✕"...). `key_fallback` is the keyboard key text.
static func glyph(action: String, key_fallback: String) -> String:
	if not using_pad:
		return key_fallback
	var d: Dictionary = SONY if _sony else XBOX
	return String(d.get(action, key_fallback))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	install()
	Input.joy_connection_changed.connect(func(_d: int, _c: bool) -> void: _read_brand())
	_read_brand()


func _read_brand() -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		_set_pad(false)
		return
	var n := Input.get_joy_name(pads[0]).to_lower()
	_sony = n.contains("ps") or n.contains("sony") or n.contains("dualsense") or n.contains("dualshock") or n.contains("wireless controller")


func _set_pad(on: bool) -> void:
	if on == using_pad:
		return
	using_pad = on
	device_changed.emit(on)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		_set_pad(true)
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.device != INJECTED and (event as InputEventMouseMotion).relative.length() > 2.0):
		_set_pad(false)


const INJECTED := 7   # device id of the look events made from the right stick
var _install_clock := 0.0
var _lb_was_down: bool = false
var _lb_lean_used: bool = false
var _throw_release_pending: bool = false
var _pad_lean_action: String = ""

## Right stick → the same look path the mouse uses (player, hiding peek, car seat), so every look in the game works on a pad.
func _process(delta: float) -> void:
	_install_clock += delta
	if _install_clock > 2.0:   # actions registered later by their scenes (phone, inventory) get their pad buttons too
		_install_clock = 0.0
		install()
	if _throw_release_pending:
		Input.action_release("throw")
		_throw_release_pending = false
	var pads: Array[int] = Input.get_connected_joypads()
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED or pads.is_empty():
		_set_pad_lean("")
		_lb_was_down = false
		_lb_lean_used = false
		return
	var pad_id: int = pads[0]
	var stick_x: float = Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X)
	var lb_down: bool = Input.is_joy_button_pressed(pad_id, JOY_BUTTON_LEFT_SHOULDER)
	if lb_down and absf(stick_x) > 0.6:
		_lb_lean_used = true
		_set_pad_lean("lean_left" if stick_x < -0.6 else "lean_right")
	else:
		_set_pad_lean("")
	if _lb_was_down and not lb_down:
		if not _lb_lean_used:
			Input.action_press("throw")
			_throw_release_pending = true
		_lb_lean_used = false
	_lb_was_down = lb_down
	var v := Vector2(stick_x, Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y))
	if lb_down and absf(stick_x) > 0.6:
		v.x = 0.0   # the shoulder+horizontal-stick chord leans instead of turning or throwing
	var m := v.length()
	if m < DEADZONE:
		return
	# rescaled past the deadzone, then a soft curve: fine aim near the centre, a fast turn at the edge
	var k := (m - DEADZONE) / (1.0 - DEADZONE)
	v = v / m * (k * k * 0.65 + k * 0.35)
	var ev := InputEventMouseMotion.new()
	ev.relative = v * LOOK_PX_PER_SEC * delta
	ev.device = INJECTED
	Input.parse_input_event(ev)
	_set_pad(true)


func _set_pad_lean(action: String) -> void:
	if action == _pad_lean_action:
		return
	if _pad_lean_action != "" and InputMap.has_action(_pad_lean_action):
		Input.action_release(_pad_lean_action)
	_pad_lean_action = action
	if action != "" and InputMap.has_action(_pad_lean_action):
		Input.action_press(_pad_lean_action)


## Rumble for a haptic preset (A11y.vibrate calls this for pads; phones keep their own vibration).
static func rumble(id: String, strength: float) -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty() or strength <= 0.0:
		return
	var p: Array = {"strong": [0.7, 1.0, 0.45], "medium": [0.5, 0.6, 0.25], "light": [0.25, 0.0, 0.08], "very_light": [0.15, 0.0, 0.05],
			"scare_pulse": [0.8, 1.0, 0.55], "breath": [0.25, 0.1, 1.6], "heartbeat": [0.35, 0.5, 0.5]}.get(id, [0.3, 0.2, 0.12])
	Input.start_joy_vibration(pads[0], clampf(float(p[0]) * strength, 0.0, 1.0), clampf(float(p[1]) * strength, 0.0, 1.0), float(p[2]))
