extends Node
## DawnEpilogue (100x plan, item 4): the morning after the gate / side-door / car endings, played before the case file.
## 7:40 AM. Noor's statement is done (06:10 on the forest road, police_report.gd); Sub-Inspector Farhan brings him back
## to Briar Lane in daylight. The rain is over. The house is empty and the table is still set for two. Upstairs, from
## the gable window where the man stood last night, Noor sees him at the end of the lane: limping away - he stops, looks
## up at the window, tilts his head - then runs like a well man. Downstairs Farhan tells him what is under the cold room.
## Then the case file. Uses the house as it is, Farhan's actor and patrol car, the story uncle (with his gait).
signal finished

const I18N := preload("res://scripts/systems/i18n.gd")
const Officer := preload("res://scripts/characters/officer_actor.gd")
const FARHAN := "Sub-Inspector Farhan Ali"
const PLAYER_STREET := Vector3(2.7, 0.45, 9.6)
const FARHAN_STREET := Vector3(1.4, 0.42, 8.8)
const CAR_AT := Vector3(1.0, 0.32, 13.2)
const DOOR_PATH := [Vector3(2.04, 0.40, 6.0), Vector3(2.04, 0.40, 2.3), Vector3(2.04, 0.74, 1.4), Vector3(2.04, 0.62, -2.4)]
const TABLE := Vector3(7.5, 1.25, -6.85)
const GLASS := Vector3(-1.62, 5.71, -1.79)       # the upstairs gable window (intro_launcher WINDOW_WATCH)
const FIGURE_FROM := Vector3(3.6, 0.4, 11.6)    # the clear stretch of the lane past the patrol car (the tree hides the other way)
const STAIR_FOOT := Vector3(4.75, 0.6114, -6.65)

var sqd: Node = null
var player: CharacterBody3D = null
var farhan: Node3D = null
var beat := 0                # 0 street / door, 1 inside, 2 table seen, 3 window seen, 4 the cold room (end)
var _layer: CanvasLayer = null
var _black: ColorRect = null
var _table_ia: Node = null
var _window_ia: Node = null
var _tick := 0.0


## Opaque from the moment it is added: the night's ending text (layer 110) frees its own black over this one.
func _ready() -> void:
	name = "DawnEpilogue"
	_layer = CanvasLayer.new()
	_layer.layer = 105
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)


func run(director: Node) -> void:
	sqd = director
	player = sqd.get("player") as CharacterBody3D
	_set_world()
	_place_people()
	await _card("7:40 AM", "Briar Lane, Gulgasht Colony. The rain has stopped.")
	var fade := create_tween()
	fade.tween_property(_black, "color:a", 0.0, 2.2)
	await get_tree().create_timer(1.6).timeout
	await sqd._say("", FARHAN, "Your statement is done. You wanted to see it in daylight... This is the house.", 4.0)
	await sqd._say("", "Noor", "He was here last night. He opened that door. He cooked for me.", 3.4)
	await sqd._say("", FARHAN, "My men went through it at six. Stay close to me anyway.", 3.2)
	sqd.set_objective("Go inside with Farhan.")
	_farhan_to_door()
	await finished


# ---- setup ------------------------------------------------------------------------------------------------------------
func _set_world() -> void:
	var g = sqd.get("guest_stalker")
	if g != null and is_instance_valid(g):
		(g as Node).set_physics_process(false)
		(g as Node).set_process(false)
		(g as Node3D).visible = false
	var cap = sqd.get("captive")
	if cap != null and is_instance_valid(cap):
		cap.set("active", false)
		(cap as Node).process_mode = Node.PROCESS_MODE_DISABLED   # the other house sleeps (its catch / outside checks)
	for st in get_tree().root.find_children("Storm", "Node3D", true, false):
		if st.has_method("set_raining"):
			st.call("set_raining", false)
		st.set_process(false)   # no dry thunderstorm either: it is over
	Engine.set_meta("storm_in_car", false)
	Engine.set_meta("storm_intensity", 0.0)
	Engine.set_meta("dawn", 1.0)
	var u := sqd.get("uncle_actor") as Node3D
	if u != null:
		u.visible = false   # the house is empty
	# every door of the house opens again (the blackout locks, the chain)
	for d in get_tree().get_nodes_in_group("door"):
		if not d.has_meta("captive_door") and "locked" in d:
			d.set("locked", false)
			if "_blackout_sealed" in d:
				d.set("_blackout_sealed", false)
	var car := sqd.get_parent().get_node_or_null("CarModel") as Node3D
	if car != null:
		car.visible = false   # Noor's car is at the other house (or in the trees)
	var front = sqd.get("front_door")
	if front != null and is_instance_valid(front):
		front.set("locked", false)
		front.set("_blackout_sealed", false)
		front.set("enabled", false)   # Farhan opens it
	# the player: on foot, free, torch off
	if player.has_method("cine_release"):
		player.call("cine_release")
	player.set("cine_lock", false)
	player.set("hidden_in_spot", false)
	if player.has_method("set_seated"):
		player.call("set_seated", false)
	player.visible = true
	player.set_physics_process(true)
	player.set_process_input(true)
	if bool(player.get("flashlight_on")) and player.has_method("_toggle_flashlight"):
		player.call("_toggle_flashlight")
	var cam := player.get_node_or_null("Head/Camera3D") as Camera3D
	if cam != null:
		cam.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for c in ["_obj_container", "_subtitle_container"]:
		var n := sqd.get(c) as Control
		if n != null:
			n.show()
	var hud = Game.get("_ui") if Game != null else null
	if hud != null and hud is CanvasLayer:
		(hud as CanvasLayer).show()


func _place_people() -> void:
	player.global_position = PLAYER_STREET
	player.velocity = Vector3.ZERO
	player.rotation.y = 0.0     # facing -Z: the house
	player.set("_pitch", deg_to_rad(4.0))
	if player.has_method("reset_safe_spot"):
		player.call("reset_safe_spot")
	farhan = sqd.get("officer_actor") as Node3D
	if farhan == null or not is_instance_valid(farhan):
		farhan = sqd.call("_create_officer_mesh") as Node3D
		sqd.add_child(farhan)
		sqd.set("officer_actor", farhan)
		if sqd.has_method("_attach_footsteps"):
			sqd.call("_attach_footsteps", farhan)
	farhan.visible = true
	farhan.global_position = FARHAN_STREET
	farhan.rotation_degrees.y = Officer.yaw_for_dir(Vector3.FORWARD)
	farhan.call("play", "idle", 0.0)
	farhan.call("look_at_world", func() -> Vector3: return player.global_position + Vector3(0, 1.55, 0))
	var pc = sqd.get("_police_car")
	if pc == null or not is_instance_valid(pc):
		pc = (load("res://scripts/world/police_car.gd") as GDScript).new() as Node3D
		sqd.get_parent().add_child(pc)
		sqd.set("_police_car", pc)
	(pc as Node3D).visible = true
	(pc as Node3D).global_position = CAR_AT
	(pc as Node3D).rotation = Vector3.ZERO


func _card(time_line: String, place_line: String) -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_layer.add_child(box)
	for t in [[time_line, 44], [place_line, 22]]:
		var l := Label.new()
		l.text = I18N.t(String(t[0]))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", int(t[1]))
		l.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74))
		box.add_child(l)
	box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.9)
	tw.tween_interval(2.6)
	tw.tween_property(box, "modulate:a", 0.0, 0.9)
	await tw.finished
	box.queue_free()


# ---- Farhan -----------------------------------------------------------------------------------------------------------
func _walk(path: Array, speed := 1.4) -> Tween:
	farhan.call("look_at_world", Callable())
	var tw := create_tween()
	var prev := farhan.global_position
	tw.tween_callback(func() -> void: farhan.call("play", "walk", 0.3))
	for p in path:
		var to: Vector3 = p
		var d := Vector3(to.x - prev.x, 0, to.z - prev.z)
		if d.length() > 0.05:
			var yaw_to := Officer.yaw_for_dir(d.normalized())
			tw.tween_property(farhan, "rotation_degrees:y", farhan.rotation_degrees.y + wrapf(yaw_to - farhan.rotation_degrees.y, -180.0, 180.0), 0.3)   # a turn, not a snap
		tw.tween_property(farhan, "global_position", to, maxf(0.35, d.length() / speed))
		prev = to
	tw.tween_callback(func() -> void: farhan.call("play", "idle", 0.3))
	return tw


func _farhan_to_door() -> void:
	var tw := _walk(DOOR_PATH.slice(0, 3))
	await tw.finished
	var front = sqd.get("front_door")
	if front != null and is_instance_valid(front) and front.has_method("open"):
		front.call("open")
	if sqd.has_method("_play_latch_click_sfx"):
		sqd.call("_play_latch_click_sfx")
	await get_tree().create_timer(0.6).timeout
	await _walk([DOOR_PATH[3]]).finished
	farhan.rotation_degrees.y = Officer.yaw_for_dir(Vector3.FORWARD)


# ---- the beats --------------------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if sqd == null or player == null:
		return
	_tick += delta
	if _tick < 0.25:
		return
	_tick = 0.0
	var p := player.global_position
	if beat == 0 and p.z < -1.2 and p.y < 2.0 and absf(p.x - 2.0) < 3.5:
		beat = 1
		_inside()
	elif beat == 1 and is_instance_valid(_table_ia) and Vector2(p.x - TABLE.x, p.z - TABLE.z).length() < 2.2:
		_look_table()   # the chair backs can hide the table from the interact ray: walking up to it is enough
	elif beat == 2 and is_instance_valid(_window_ia) and p.y > 3.0 and Vector2(p.x - GLASS.x, p.z - GLASS.z).length() < 1.4:
		_look_window()
	elif beat == 3 and p.y < 1.6 and p.distance_to(farhan.global_position) < 3.2:
		beat = 4
		_the_cold_room()


func _inside() -> void:
	farhan.call("look_at_world", func() -> Vector3: return player.global_position + Vector3(0, 1.55, 0))
	await sqd._say("", FARHAN, "Mr. Nadeem? Police!", 2.0, 1.2)
	await sqd._say("", "Noor", "...It's so quiet. The rain was so loud last night.", 3.0)
	sqd.set_objective("Look around.")
	_table_ia = sqd.call("_create_interactable", "DawnTable", TABLE, Vector3(2.4, 0.7, 1.4), I18N.t("Look at the table"), _look_table)
	_table_ia.remove_meta("enabled_at")


func _look_table() -> void:
	if beat != 1:
		return
	beat = 2
	if is_instance_valid(_table_ia):
		_table_ia.queue_free()
	await sqd._say("", "Noor", "The plates are still out. Two of everything. 'I always cook for two.'", 3.8)
	await sqd._say("", FARHAN, "Don't touch anything. I'll be downstairs with my men.", 3.0)
	# he goes down to the cellar (off the stair foot: out of sight)
	farhan.visible = false
	farhan.global_position = STAIR_FOOT + Vector3(0.9, 0, 0.4)
	sqd.set_objective("Go upstairs. The front window.")
	var fy := float(sqd.call("_floor_y_at", GLASS.x, GLASS.z - 0.6, 4.6, 3.37))
	_window_ia = sqd.call("_create_interactable", "DawnWindow", Vector3(GLASS.x, fy + 1.4, GLASS.z - 0.45), Vector3(1.8, 1.4, 0.9), I18N.t("Look out of the window"), _look_window)
	_window_ia.remove_meta("enabled_at")


func _look_window() -> void:
	if beat != 2:
		return
	if is_instance_valid(_window_ia):
		_window_ia.queue_free()
	player.set_physics_process(false)
	player.set_process_input(false)
	player.velocity = Vector3.ZERO
	var fy := float(sqd.call("_floor_y_at", GLASS.x, GLASS.z - 0.6, 4.6, 3.37))
	var stand := Vector3(GLASS.x, fy + 0.02, GLASS.z - 0.7)
	# the man at the end of the lane
	var u := sqd.get("uncle_actor") as Node3D
	var gait: Node = null
	if u != null:
		sqd.set("_uncle_snap_ground", false)
		var sk: Skeleton3D = sqd.get("_uncle_skeleton") as Skeleton3D
		gait = sk.get_node_or_null("UncleGait") if sk != null else null
		u.visible = true
		var at := FIGURE_FROM
		at.y = float(sqd.call("_floor_y_at", at.x, at.z, 3.0, 0.4))
		u.global_transform = Transform3D(Basis.IDENTITY, at)   # the rig faces +X at yaw 0: he walks off along +X
		sqd.call("_play_uncle_anim", "walk", 0.2)
	var look_to := (u.global_position + Vector3(0, 1.2, 0)) if u != null else Vector3(-6.0, 1.0, 13.0)
	var eye_h := 1.6
	var dv := look_to - (stand + Vector3(0, eye_h, 0))
	var yaw := atan2(-dv.x, -dv.z)
	var pitch := atan2(dv.y, Vector2(dv.x, dv.z).length())
	var go := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.tween_property(player, "global_position", stand, 0.7)
	go.tween_property(player, "rotation:y", player.rotation.y + wrapf(yaw - player.rotation.y, -PI, PI), 0.9)
	go.tween_property(player, "_pitch", pitch, 0.9)
	await go.finished
	if u != null:
		# he limps away down the lane
		var walk := create_tween()
		walk.tween_property(u, "global_position", u.global_position + Vector3(3.4, 0, 0), 3.0)
		await get_tree().create_timer(1.4).timeout
		sqd.show_subtitle("Noor", "...Chachu?", 2.0)
		await walk.finished
		# he stops. He turns to the house, looks up at the window, and his head goes over to one side
		sqd.call("_play_uncle_anim", "stand", 0.4)
		var turn := create_tween()
		turn.tween_property(u, "rotation:y", deg_to_rad(90.0), 0.9)   # +90: the rig's +X turned to -Z, the house
		await turn.finished
		if gait != null:
			gait.set("tilt", true)
		await get_tree().create_timer(2.0).timeout
		# and he runs like a man whose knee never hurt
		if gait != null:
			gait.set("tilt", false)
			gait.set("limp", 0.0)
		var back := create_tween()
		back.tween_property(u, "rotation:y", 0.0, 0.35).set_trans(Tween.TRANS_SINE)   # he wheels round to run (no snap)
		await back.finished
		sqd.call("_play_uncle_anim", "walk", 0.1)
		var anim := sqd.get("_uncle_anim") as AnimationPlayer
		if anim != null:
			anim.speed_scale = 2.6
		var run := create_tween()
		run.tween_property(u, "global_position", u.global_position + Vector3(15.0, 0, 0), 2.3)
		await get_tree().create_timer(0.6).timeout
		sqd.show_subtitle("Noor", "No. No, no, no-", 2.4)
		await run.finished
		u.visible = false
		if anim != null:
			anim.speed_scale = 1.0
		if gait != null:
			gait.set("limp", 1.0)
	await get_tree().create_timer(0.8).timeout
	player.set_physics_process(true)
	player.set_process_input(true)
	sqd.show_subtitle(FARHAN, "Noor! Come down here. Now.", 3.0)
	sqd.set_objective("Go down to Farhan.")
	farhan.global_position = STAIR_FOOT + Vector3(1.2, 0, 0.2)
	farhan.rotation_degrees.y = Officer.yaw_for_dir(Vector3.LEFT)
	farhan.visible = true
	farhan.call("play", "idle", 0.0)
	farhan.call("look_at_world", func() -> Vector3: return player.global_position + Vector3(0, 1.55, 0))
	beat = 3


func _the_cold_room() -> void:
	sqd.set_objective("")
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	sqd.call("_talk_cam_on", Callable(sqd, "_officer_head_pos"), 56.0)
	await sqd._say("", "Noor", "He was outside. In the lane. He looked up at me-", 3.0)
	await sqd._say("", FARHAN, "Sit down a moment, son. There is a cold room in the cellar. We lifted the floor under it at six.", 4.6)
	await sqd._say("", FARHAN, "Nadeem Ahmed was under it. The doctor says eleven days. Maybe more.", 4.0)
	await sqd._say("", "Noor", "Eleven days? He opened the door for me last night. He called me beta.", 3.8)
	await sqd._say("", FARHAN, "Then who cooked for you?", 2.6, 1.4)
	sqd.call("_talk_cam_off")
	var fade := create_tween()
	fade.tween_property(_black, "color:a", 1.0, 1.8)
	await fade.finished
	_release_farhan()
	finished.emit()


## His look-at points into this node: cleared before it goes (the end screen frees it).
func _release_farhan() -> void:
	if farhan != null and is_instance_valid(farhan):
		farhan.call("look_at_world", Callable())


func _exit_tree() -> void:
	_release_farhan()
