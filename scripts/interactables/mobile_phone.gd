extends Interactable

## Your mobile phone (7% battery). Call police → fake escape trap.
## Later rings from the landline upstairs. The screen shows "NO SIGNAL"
## then immediately rings from the house landline.
##
## Upgrade — "Chilla's Art" delivery:
##   * Phone is shown in a small held-up overlay (a "phone screen" floating
##     in the player's view, dark with thin bezel) rather than a plain note.
##   * First use: full 911 transcript, then "MISSED CALL — HOME" appears
##     below it after a beat.
##   * Subsequent uses: NO SIGNAL with faint static noise; brief.
##   * After landline rings 3×: phone screen shows "MISSED CALL — HOME"
##     and the screen shakes (small player-camera offset tween).
##   * "Held up" framing: a tiny phone-screen overlay (top-right corner) +
##     a screen-shake handler that fakes the phone vibrating in the player's
##     hand. We don't move the player camera (player_controller is owned by
##     another agent), but we *do* shake the phone overlay itself and emit
##     a Game.emit_noise so the Guest notices the player holding a phone.

var _used: bool = false
var _phone_overlay: Control = null
var _shake_tween: Tween = null

func _ready() -> void:
	super._ready()
	prompt = "Check Phone"
	_ensure_visual()


func _ensure_visual() -> void:
	if find_child("PhoneVisual", false, false) != null:
		return
	var phone_path := "res://assets/items/phone/PSX_MOBILE_000.glb"
	if ResourceLoader.exists(phone_path):
		var packed := load(phone_path) as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			inst.name = "PhoneVisual"
			inst.scale = Vector3(0.12, 0.12, 0.12)
			inst.position = Vector3(0.0, -0.02, 0.0)
			add_child(inst)

func interact() -> void:
	# Build the phone-screen overlay (the phone the player is "holding up").
	_build_phone_overlay()
	if _used:
		_show_no_signal()
		return
	_used = true
	_show_first_call()

# ------------------------------------------------------------------------------
# Held-up phone UI. Top-right corner, like a translucent phone screen the
# player is holding up in front of their face.
# ------------------------------------------------------------------------------
func _build_phone_overlay() -> void:
	if _phone_overlay != null and is_instance_valid(_phone_overlay):
		return
	_phone_overlay = Control.new()
	_phone_overlay.name = "PhoneHeldUp"
	_phone_overlay.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_phone_overlay.offset_left = -380.0
	_phone_overlay.offset_right = -40.0
	_phone_overlay.offset_top = 80.0
	_phone_overlay.offset_bottom = 480.0
	_phone_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game._ui.add_child(_phone_overlay)

	# Phone bezel
	var bezel := ColorRect.new()
	bezel.color = Color(0.04, 0.04, 0.04, 1.0)
	bezel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phone_overlay.add_child(bezel)

	# Phone screen (slightly inset)
	var screen := ColorRect.new()
	screen.color = Color(0.02, 0.05, 0.10, 1.0)
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.offset_left = 16.0
	screen.offset_right = -16.0
	screen.offset_top = 24.0
	screen.offset_bottom = -24.0
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bezel.add_child(screen)

	# Title label
	var title := Label.new()
	title.name = "Title"
	title.text = "YOUR PHONE"
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 30.0
	title.offset_bottom = 56.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.65, 0.85, 0.95))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(title)

	# Body label
	var body := Label.new()
	body.name = "Body"
	body.text = ""
	body.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 18.0
	body.offset_right = -18.0
	body.offset_top = 70.0
	body.offset_bottom = -36.0
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.add_theme_font_size_override("font_size", 14)
	body.add_theme_color_override("font_color", Color(0.85, 0.92, 0.95))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(body)

	# Battery + signal strip at the bottom
	var status := Label.new()
	status.name = "Status"
	status.text = "7% ▮ NO SIGNAL"
	status.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	status.offset_top = -34.0
	status.offset_bottom = -10.0
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 12)
	status.add_theme_color_override("font_color", Color(0.55, 0.75, 0.55))
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(status)

func _set_phone_text(title: String, body: String, status: String = "7% ▮ NO SIGNAL") -> void:
	if _phone_overlay == null or not is_instance_valid(_phone_overlay):
		return
	(_phone_overlay.get_node("Bezel/Screen/Title") as Label).text = title
	(_phone_overlay.get_node("Bezel/Screen/Body") as Label).text = body
	(_phone_overlay.get_node("Bezel/Screen/Status") as Label).text = status

func _shake_phone(duration: float = 0.7, magnitude: float = 8.0) -> void:
	if _phone_overlay == null or not is_instance_valid(_phone_overlay):
		return
	if _shake_tween and _shake_tween.is_valid():
		_shake_tween.kill()
	_phone_overlay.pivot_offset = _phone_overlay.size / 2.0
	_shake_tween = create_tween()
	_shake_tween.set_loops(int(duration / 0.05) + 1)
	for i in range(int(duration / 0.05) + 1):
		var dx := randf_range(-magnitude, magnitude)
		var dy := randf_range(-magnitude, magnitude)
		_shake_tween.tween_property(_phone_overlay, "position", _phone_overlay.position + Vector2(dx, dy), 0.05)
	# Reset to anchor position at the end
	_shake_tween.tween_property(_phone_overlay, "position", Vector2(0, 0), 0.05)

# ------------------------------------------------------------------------------
# States: first call, no-signal, missed call.
# ------------------------------------------------------------------------------
func _show_first_call() -> void:
	_set_phone_text("911 ACTIVE", """7% battery.
Dialing emergency...

"This is 911, what is your emergency?"

"My uncle — he's — the house —"

The line doesn't cut. It *changes*.

Static. Then a voice, warm and familiar, right in your ear:

"There you are. I've been waiting."

The screen shows the call duration:
47 missed calls.""", "7% ▮ CALL ENDED")
	# After 1.5s, drop to NO SIGNAL — and the phone itself "rings"
	# (an in-game ring overlay + missed call).
	var t := get_tree().create_timer(1.5)
	t.timeout.connect(func() -> void:
		_set_phone_text("MISSED CALL", "HOME PHONE\n(the landline upstairs, cord cut)\n\nNO SIGNAL.", "NO CARRIER ▮ NO SIGNAL")
		# Schedule the landline to ring once after this moment (already does
		# this — kept for narrative clarity).
		var landline := get_tree().get_first_node_in_group("landline")
		if landline and landline.has_method("force_ring"):
			landline.force_ring.call_deferred()
		# Brief shake — the phone is "ringing" in the player's hand.
		_shake_phone(0.8, 6.0)
		# A discreet tap on the noise system — the player is holding up a phone.
		Game.emit_noise(global_position, 0.6)
	)

func _show_no_signal() -> void:
	_set_phone_text("NO SIGNAL", """7% battery. No signal.

You've tried calling. No answer.

The screen flickers.

For a split second, the caller ID shows:

HOME

Then: NO SIGNAL.""", "7% ▮ NO SIGNAL")
	# Brief screen-flicker to sell the static-y feel.
	var flicker := get_tree().create_timer(0.6)
	flicker.timeout.connect(func() -> void:
		if _phone_overlay:
			(_phone_overlay.get_node("Bezel/Screen/Body") as Label).text = ""
	)

func _on_landline_missed_call() -> void:
	# Called by the landline after 3 rings answered, or as a quick flash
	# for the "missed call" beat from the original scene. The phone vibrates
	# in the player's hand and shows the home-number caller ID.
	if _phone_overlay == null or not is_instance_valid(_phone_overlay):
		_build_phone_overlay()
	_set_phone_text("MISSED CALL", "HOME\n\n(downstairs)", "NO CARRIER ▮")
	_shake_phone(1.0, 10.0)
	Game.emit_noise(global_position, 0.8)
	Game.show_message("Your phone vibrates. Caller ID: HOME.", 2.5)
	# Auto-clear after a few seconds.
	var t := get_tree().create_timer(3.5)
	t.timeout.connect(func() -> void: _show_no_signal())
