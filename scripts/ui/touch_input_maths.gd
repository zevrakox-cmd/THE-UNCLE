extends RefCounted
## W9 pure touch-input maths (P1-12). No autoload, scene or node references, so headless tests can preload it.
## Used by mobile_controls.gd (move stick, look) and touch_drive_hud.gd (steering).

## Radial deadzone on the move stick. Inside it the stick reads zero; outside it rescales to 0..1.
const STICK_DEADZONE := 0.12
## Steering deadzone and curve on the drive wheel.
const STEER_DEADZONE := 0.06
const STEER_CURVE := 1.5


## Radial deadzone: the length is tested, not each axis, so diagonals keep their direction. Inside `dead` the
## result is zero; outside it ramps 0..1 from the deadzone edge, so no step appears.
static func radial_deadzone(v: Vector2, dead: float = STICK_DEADZONE) -> Vector2:
	var mag := v.length()
	if mag <= dead or mag <= 0.0:
		return Vector2.ZERO
	var scaled := minf((mag - dead) / (1.0 - dead), 1.0)
	return v / mag * scaled


## dp scale of the reference phone (420 dpi / 160 base dpi = 2.625). look_sensitivity was tuned in raw px on that device.
const LOOK_REF_DP_SCALE := 420.0 / 160.0


## Drag in pixels to dp-normalised look units. Vertical is scaled by y_ratio. This divides by dp, so a centimetre of
## swipe turns the camera the same on every DPI.
static func look_delta_dp(rel: Vector2, dp: float, y_ratio: float) -> Vector2:
	var d := maxf(dp, 0.001)
	return Vector2(rel.x / d, rel.y / d * y_ratio)


## Gain paired with look_delta_dp. Re-based by the reference dp scale so the reference phone turns exactly as it did
## in raw px. Do not divide by dp here: look_delta_dp already does.
static func look_gain(sensitivity: float) -> float:
	return sensitivity * LOOK_REF_DP_SCALE


## Steering: deadzone 0.06, rescaled to 0..1, then a 1.5 curve. The sign is kept.
static func shape_steer(v: float) -> float:
	var mag := absf(v)
	if mag <= STEER_DEADZONE:
		return 0.0
	var scaled := minf((mag - STEER_DEADZONE) / (1.0 - STEER_DEADZONE), 1.0)
	return signf(v) * pow(scaled, STEER_CURVE)
