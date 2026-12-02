extends SceneTree
## W9 headless maths test (P1-12). Pure static functions only: no window, no scene, no saved settings touched.
##   godot --headless --path . --script res://debug_tools/tests/touch_input_maths_test.gd
## Exits 1 on any failure.

const TIM := preload("res://scripts/ui/touch_input_maths.gd")

var _fail := 0
var _pass := 0


func _check(ok: bool, what: String) -> void:
	if ok:
		_pass += 1
	else:
		_fail += 1
		print("FAIL: ", what)


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


func _initialize() -> void:
	# --- radial deadzone on the move stick (0.12)
	_check(TIM.radial_deadzone(Vector2.ZERO).is_zero_approx(), "centre is zero")
	_check(TIM.radial_deadzone(Vector2(0.11, 0.0)).is_zero_approx(), "inside deadzone is zero")
	_check(TIM.radial_deadzone(Vector2(0.0, 0.12)).is_zero_approx(), "exactly on the edge is zero")
	# Radial: a diagonal of length 0.099 is inside the deadzone (each axis is 0.07).
	_check(TIM.radial_deadzone(Vector2(0.07, 0.07)).is_zero_approx(), "diagonal inside the radial deadzone")
	# Diagonal outside keeps its direction (no snap to axes).
	var d := TIM.radial_deadzone(Vector2(0.6, 0.6))
	_check(_near(d.x, d.y), "diagonal keeps equal components")
	_check(_near(d.length(), (0.84853 - 0.12) / 0.88), "rescaled magnitude at length 0.8485")
	# Rescale starts at 0 just past the edge (no step) and reaches 1 at full travel.
	var edge := TIM.radial_deadzone(Vector2(0.1201, 0.0))
	_check(edge.length() < 0.001, "just past the edge ramps from zero")
	var full := TIM.radial_deadzone(Vector2(1.0, 0.0))
	_check(_near(full.length(), 1.0), "full deflection maps to 1")
	var half := TIM.radial_deadzone(Vector2(0.56, 0.0))
	_check(_near(half.length(), 0.5), "midpoint 0.56 maps to 0.5")
	# Monotonic along a ray.
	var prev := -1.0
	var ok_mono := true
	for i in range(0, 101):
		var m := TIM.radial_deadzone(Vector2(float(i) / 100.0, 0.0)).length()
		if m < prev - 0.000001:
			ok_mono = false
		prev = m
	_check(ok_mono, "deadzone output is monotonic")

	# --- DPI-normalised look and vertical ratio
	var l := TIM.look_delta_dp(Vector2(40.0, 40.0), 2.0, 0.8)
	_check(_near(l.x, 20.0), "look x divided by dp")
	_check(_near(l.y, 16.0), "look y divided by dp then scaled by 0.8")
	# Same physical swipe (cm) gives the same look on a 1x and a 2x DPI phone: pixels scale with dp.
	var lo := TIM.look_delta_dp(Vector2(30.0, 0.0), 1.0, 0.8)
	var hi := TIM.look_delta_dp(Vector2(60.0, 0.0), 2.0, 0.8)
	_check(_near(lo.x, hi.x), "same physical swipe equal on 1x and 2x DPI")
	_check(_near(TIM.look_delta_dp(Vector2(10.0, 10.0), 0.0, 1.0).x, 10.0 / 0.001), "dp guard against zero")
	_check(_near(TIM.look_delta_dp(Vector2(0.0, 10.0), 1.0, 1.0).y, 10.0), "y_ratio 1.0 is equal")

	# --- steering deadzone (0.06) with 1.5 curve
	_check(_near(TIM.shape_steer(0.0), 0.0), "steer centre")
	_check(_near(TIM.shape_steer(0.06), 0.0), "steer on deadzone edge is zero")
	_check(_near(TIM.shape_steer(-0.05), 0.0), "steer inside deadzone is zero")
	_check(_near(TIM.shape_steer(1.0), 1.0), "steer full right is 1")
	_check(_near(TIM.shape_steer(-1.0), -1.0), "steer full left is -1")
	var mid := TIM.shape_steer(0.53)   # (0.53-0.06)/0.94 = 0.5
	_check(_near(mid, pow(0.5, 1.5)), "steer midpoint follows the 1.5 curve")
	_check(_near(TIM.shape_steer(-0.53), -pow(0.5, 1.5)), "steer curve keeps sign")
	var sprev := -1.0
	var ok_s := true
	for i in range(0, 101):
		var s := TIM.shape_steer(float(i) / 100.0)
		if s < sprev - 0.000001:
			ok_s = false
		sprev = s
	_check(ok_s, "steer output is monotonic")

	# --- P1-12 regression: look gain re-based by the reference dp scale (TIM.look_gain).
	# Old tuning: raw px * sens. Now: (px / dp) * (sens * REF). On the reference phone (dp == REF) that must equal px * sens.
	var sens := 0.0025
	var ref_dp := 420.0 / 160.0
	_check(_near(TIM.LOOK_REF_DP_SCALE, ref_dp), "reference dp scale is 420/160")
	_check(_near(TIM.look_gain(sens), sens * ref_dp), "look_gain re-bases sensitivity by the reference scale")
	for dp in [ref_dp]:
		var old_px := Vector2(120.0, -40.0) * sens
		var new_px := TIM.look_delta_dp(Vector2(120.0, -40.0), dp, 1.0) * TIM.look_gain(sens)
		_check(_near(new_px.x, old_px.x) and _near(new_px.y, old_px.y), "reference phone look matches the old px tuning")
	# A 1 cm swipe is the same physical distance on every DPI: px = cm * dpi / 2.54 and dp = dpi / 160, so the
	# turn angle depends only on cm. Check two densities (1080p-ish 420 dpi, 720p-ish 320 dpi) against each other.
	var cm := 1.0
	var px_hi := cm * 420.0 / 2.54
	var px_lo := cm * 320.0 / 2.54
	var turn_hi := TIM.look_delta_dp(Vector2(px_hi, 0.0), 420.0 / 160.0, 1.0).x * TIM.look_gain(sens)
	var turn_lo := TIM.look_delta_dp(Vector2(px_lo, 0.0), 320.0 / 160.0, 1.0).x * TIM.look_gain(sens)
	_check(_near(turn_hi, turn_lo), "1 cm swipe turns the same on a 420 dpi and a 320 dpi phone")
	# Doubling sensitivity doubles the turn (the re-base is linear, not clamped).
	var t1 := TIM.look_delta_dp(Vector2(50.0, 0.0), ref_dp, 1.0).x * TIM.look_gain(sens)
	var t2 := TIM.look_delta_dp(Vector2(50.0, 0.0), ref_dp, 1.0).x * TIM.look_gain(2.0 * sens)
	_check(_near(t2, 2.0 * t1), "re-based gain scales linearly with sensitivity")

	print("touch_input_maths_test: pass=%d fail=%d" % [_pass, _fail])
	quit(1 if _fail > 0 else 0)
