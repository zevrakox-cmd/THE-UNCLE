extends Node3D
var failures := 0

func _ready() -> void:
	var artist: Node = preload("res://scripts/visual/light_artist.gd").new()
	add_child(artist)
	artist.set_process(false)
	var room := make_light(1.0)
	var candle := make_light(.7)
	var chandelier := make_light(.6)
	var emergency := make_light(.3)
	artist.call("enhance_room_lights",[room],"entry")
	artist.call("set_candle_light",candle)
	artist.call("register_chandelier",[chandelier])
	artist.call("start_emergency_strobe",emergency)
	A11y.reduce_flashing = false
	artist.call("_process",.02)
	artist.call("trigger_strobe",2.0)
	artist.call("trigger_lightning")
	artist.call("_process",.02)
	check(float(artist.get("_strobe_dur")) > 0 and float(artist.get("_lightning_t")) >= 0,"normal mode retains authored effects")
	A11y.reduce_flashing = true
	room.visible = false # story blackout owns visibility
	artist.call("_process",.02)
	check(float(artist.get("_strobe_dur")) == 0 and float(artist.get("_lightning_t")) < 0,"live preference cancels active flashes")
	check(not room.visible,"cancelling effects preserves blackout lamp visibility")
	artist.call("trigger_strobe",2.0)
	artist.call("trigger_lightning")
	check(float(artist.get("_strobe_dur")) == 0 and float(artist.get("_lightning_t")) < 0,"new flashes cannot start in reduced mode")
	var stable := true
	for frame in 120:
		artist.call("_process",1.0/60.0)
		stable = stable and is_equal_approx(candle.light_energy,.7) and is_equal_approx(chandelier.light_energy,.6) and is_equal_approx(emergency.light_energy,1.0)
	check(stable,"candles chandelier and emergency beacon stay steady for 120 frames")
	check(room.light_energy > .9 and room.light_energy < 1.1,"room returns to subtle breathing after cancellation")
	artist.queue_free()
	for light in [room,candle,chandelier,emergency]: light.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[FLASHING] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func make_light(energy: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_energy = energy
	add_child(light)
	return light

func check(ok: bool, label: String) -> void:
	print("[FLASHING] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
