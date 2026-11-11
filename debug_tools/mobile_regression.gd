extends Node3D
var failures := 0
var mobile: Node
var player: CharacterBody3D

class ItemTarget extends Interactable:
	var hits := 0
	func interact() -> void: hits += 1

func _ready() -> void:
	Input.emulate_mouse_from_touch = false # explicit synthetic events, not device evidence
	var floor_ := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100,.2,100)
	shape.shape = box
	floor_.add_child(shape)
	add_child(floor_)
	floor_.position.y = -.1
	player = (load("res://scenes/player/Player.tscn") as PackedScene).instantiate()
	add_child(player)
	player.psx_wobble_enabled = false
	A11y.invert_y_axis = false
	if "ur" in OS.get_cmdline_user_args(): A11y.ui_language = "ur"
	mobile = preload("res://scripts/ui/mobile_controls.gd").new()
	mobile.set_meta("qa_touch",true)
	add_child(mobile)
	await get_tree().create_timer(.8).timeout
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(20,-10)
	player.call("_unhandled_input",mouse)
	check(player.rotation.y < -.001 and float(player.get("_pitch")) > .001,"desktop mouse still drives shared yaw and pitch")
	player.rotation = Vector3.ZERO
	player.set("_pitch",0.0)
	player.head.rotation = Vector3.ZERO
	var bg := mobile.get("_stick_bg") as Control
	var center := bg.get_global_rect().get_center()
	touch(1,center,true)
	drag(1,center+Vector2(0,-90),Vector2(0,-90))
	await get_tree().physics_frame
	await get_tree().physics_frame
	check((player.get("_mobile_input") as Vector2).y < -.8,"screen-space stick feeds forward movement")
	check(Input.is_action_pressed("sprint"),"outer joystick ring enables sprint")
	var look_point := Vector2(750,180)
	touch(2,look_point,true)
	drag(2,look_point+Vector2(35,35),Vector2(35,35))
	var pitch: float = player.get("_pitch")
	check(absf(pitch) > .03,"second finger updates authoritative pitch")
	await get_tree().process_frame
	await get_tree().process_frame
	check(absf(player.head.rotation.x-pitch) < .03,"touch pitch survives controller process")
	check((player.get("_mobile_input") as Vector2).length() > .8,"look finger does not release movement finger")
	touch(2,look_point,false)
	touch(1,center,false)
	await get_tree().process_frame
	check((player.get("_mobile_input") as Vector2).is_zero_approx() and not Input.is_action_pressed("sprint"),"finger release clears movement and sprint")
	mobile.call("_reset_touch_input")
	player.rotation = Vector3.ZERO
	player.set("_pitch",0)
	player.head.rotation = Vector3.ZERO
	player.position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	var target := ItemTarget.new()
	var target_shape := CollisionShape3D.new()
	var target_box := BoxShape3D.new()
	target_box.size = Vector3(.5,.5,.3)
	target_shape.shape = target_box
	target.add_child(target_shape)
	add_child(target)
	target.position = Vector3(0,player.camera.global_position.y,-1.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(bool(mobile.call("_try_tap_interact",Vector2(640,360))),"near visible interaction uses controller target")
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(target.hits == 1,"tap reaches zero-argument production interaction once")
	target.position.z = -20
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not bool(mobile.call("_try_tap_interact",Vector2(640,360))),"tap cannot reach distant props")
	target.position.z = -1.5
	var wall := StaticBody3D.new()
	wall.collision_layer = 16
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(3,3,.1)
	ws.shape = wb
	wall.add_child(ws)
	add_child(wall)
	wall.position = Vector3(0,1.5,-.7)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not bool(mobile.call("_try_tap_interact",Vector2(640,360))),"closed leaf occludes touch interaction")
	var crouch := mobile.get("_btn_crouch") as Control
	var point := crouch.get_global_rect().get_center()
	touch(3,point,true)
	check(Input.is_action_pressed("crouch"),"independent action finger presses crouch")
	touch(3,point,false)
	check(not Input.is_action_pressed("crouch"),"action release clears crouch")
	mobile.call("_send_action","jump",true)
	mobile.call("_toggle_pause")
	check(get_tree().paused and bool(Game.get("_is_paused")),"touch pause opens real production pause menu")
	check(not Input.is_action_pressed("jump"),"pause releases held touch actions")
	Game.toggle_pause_overlay()
	await get_tree().process_frame
	check(not get_tree().paused,"actual pause menu resumes normally")
	check(not bool(mobile.get("_gyro_enabled")),"gyro is opt-in rather than default camera drift")
	var light_button := mobile.get("_btn_light") as Control
	var light_point := light_button.get_global_rect().get_center()
	var was_on: bool = player.call("is_flashlight_on")
	touch(6,light_point,true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	touch(6,light_point,false)
	check(bool(player.call("is_flashlight_on")) != was_on,"touch flashlight action toggles actual beam and hand rig")
	var gun: Node = preload("res://scripts/player/gun_system.gd").new()
	gun.name = "GunSystem"
	player.add_child(gun)
	gun.call("setup",player)
	await get_tree().create_timer(.2).timeout
	var weapon_buttons: Dictionary = {}
	for button: Control in mobile.get("_touch_buttons"):
		var action := String(button.get_meta("touch_action"))
		if action.begins_with("weapon_"): weapon_buttons[action] = button
	check((weapon_buttons.weapon_toggle as Control).visible and (weapon_buttons.weapon_fire as Control).visible,"shotgun acquisition exposes touch controls")
	var gun_point := (weapon_buttons.weapon_toggle as Control).get_global_rect().get_center()
	touch(7,gun_point,true)
	await get_tree().create_timer(.4).timeout
	touch(7,gun_point,false)
	check(bool(gun.get("raised")),"touch gun action raises actual two-hand weapon")
	var fire_point := (weapon_buttons.weapon_fire as Control).get_global_rect().get_center()
	A11y.reduce_flashing = true
	touch(8,fire_point,true)
	await get_tree().physics_frame
	touch(8,fire_point,false)
	check(int(gun.get("ammo")) == 1,"touch fire consumes exactly one real shell")
	check(is_zero_approx((gun.get("_flash") as Light3D).light_energy),"reduced flashing suppresses weapon muzzle light")
	player.set("cine_lock",true)
	var before: float = player.get("_pitch")
	player.apply_look_delta(Vector2(0,100),.003)
	check(is_equal_approx(float(player.get("_pitch")),before),"shared look honors cinematic lock")
	player.set("cine_lock",false)
	for viewport_size: Vector2i in [Vector2i(1280,720),Vector2i(800,450)]:
		get_tree().root.size = viewport_size
		await get_tree().process_frame
		for large: bool in [false,true]:
			mobile.call("_apply_large_buttons",large)
			await get_tree().process_frame
			var fits := true
			for button: Control in mobile.get("_touch_buttons"):
				var rect := button.get_global_rect()
				fits = fits and rect.position.x >= 0 and rect.position.y >= 0 and rect.end.x <= get_viewport().get_visible_rect().size.x+1 and rect.end.y <= get_viewport().get_visible_rect().size.y+1
			check(fits,"touch layout fits %s large=%s" % [viewport_size,large])
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("res://evidence/codex_2026_11_11/mobile_%s_%d_large%s.png" % [A11y.ui_language,viewport_size.x,str(large)])
	for node in [target,wall,mobile,player,floor_]: node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("[MOBILE] FINISHED failures=",failures)
	get_tree().quit(0 if failures == 0 else 1)

func touch(index: int, position_: Vector2, pressed_: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position_
	event.pressed = pressed_
	mobile.call("_input",event)

func drag(index: int, position_: Vector2, relative_: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position_
	event.relative = relative_
	mobile.call("_input",event)

func check(ok: bool,label: String) -> void:
	print("[MOBILE] ","PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
