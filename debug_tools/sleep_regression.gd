extends Node
const OUT := "res://evidence/codex_2026_11_11/"
var phase := ""
var failures := 0

func _ready() -> void:
	Game.selected_difficulty = "practice"
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(house)
	await get_tree().create_timer(4.0).timeout
	var d := house.get_node("StoryQuestDirector")
	var player := house.get_node("Player") as CharacterBody3D
	player.position = Vector3(4.55,3.97,-2.8)
	var seq: Node = (load("res://scripts/fx/sleep_sequence.gd") as GDScript).new()
	d.add_child(seq)
	var fade := d.get("_fade_rect") as ColorRect
	phase = "enter"
	play_sequence(seq,player,fade)
	var t := 0.0
	var frame := 0
	while phase != "done" and t < 45:
		await get_tree().create_timer(.25).timeout
		t += .25
		if frame % 8 == 0:
			await shot("sleep_%s_%02d" % [phase,int(t)])
		frame += 1
	check(phase == "done", "sleep and wake sequences finish within deadline")
	check(not bool(player.get("cine_lock")) and not bool(player.get("seated")), "control and standing restored")
	check(player.global_position.distance_to(Vector3(4.55,3.97,-2.8)) < .15, "wakes on the actual bedside floor")
	check(house.find_children("SleepFigure","Node3D",true,false).is_empty(), "temporary sleeper removed")
	check(house.find_children("SleepOverheadCam","Camera3D",true,false).is_empty(), "temporary camera removed")
	check((player.get("camera") as Camera3D).current, "first-person camera restored")
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[SLEEP] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func play_sequence(seq: Node, player: Node3D, fade: ColorRect) -> void:
	await seq.call("play",player,fade)
	phase = "wake"
	await seq.call("wake_up",player,fade,func() -> void:
		var d := seq.get_parent()
		d.call("_play_voice_line","res://assets/audio/voice/aarav_blackout_wake.wav","Aarav","The power is out. Totally black. My flashlight... it was on the bedside table.",4.8))
	phase = "done"

func shot(stem: String) -> void:
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OUT+stem+".png")

func check(ok: bool, message: String) -> void:
	print("[SLEEP] ","PASS " if ok else "FAIL ",message)
	if not ok: failures += 1
