extends Node
## ChainBreakCinematic — a 3-second slow-mo beat when the player cuts the
## chain on the front door. Five beats stacked in time:
##   1. Time scale drops to 0.3x (Engine.time_scale)
##   2. A "SNAP" particle burst at the chain link position
##   3. A procedural brass-thud SFX on the SFX bus
##   4. The chain (MeshInstance3D child) drops with gravity onto the floor
##   5. Slow-pan the player camera toward the keypad, then restore time +
##      continue the normal keypad prompt flow.
##
## All visuals are primitives (GPUParticles3D, MeshInstance3D cubes) and all
## audio uses existing audio_manager streams (the procedurally-generated
## creak/stinger or, when no chain stream exists, the closest existing one).
## The script lives under scripts/visual/ and is hooked from front_door.gd's
## `interact()` once `_chain_cut` flips to true.

const CHAIN_DROP_TIME := 0.6        # seconds in slow-mo for the chain to fall
const SLOW_MO_SCALE := 0.3         # Engine.time_scale during the beat
const SLOW_MO_HOLD := 1.0          # total slow-mo duration (seconds of real time)
const PAN_DURATION := 1.4          # camera pan toward keypad (slow-mo seconds)

# Cache for the in-flight tween, so we never have two running at once.
var _tween: Tween = null

# Particle burst + chain-drop meshes we built during the beat. Tracked so we
# can free them on completion without leaking nodes.
var _burst: GPUParticles3D = null
var _chain_drop: MeshInstance3D = null

func _ready() -> void:
	# Run regardless of pause so the cinematic keeps working mid-event.
	process_mode = Node.PROCESS_MODE_ALWAYS

## Public entry — call when the player first cuts the chain. `door_node` is
## the front_door Interactable so we can locate the chain visually; the
## `keypad_target` is where the player camera should pan to (typically a
## child of the same door).
func play(door_node: Node3D, keypad_target: Node3D = null) -> void:
	if _tween and _tween.is_valid():
		# Already playing — don't stack.
		return
	if not is_instance_valid(door_node):
		return

	# 1. Time scale to 0.3x. Restored at the end of the cinematic.
	Engine.time_scale = SLOW_MO_SCALE

	# 2. SNAP particle burst at the chain link position. We use the door's
	#    global_position + a small offset so it sits roughly at door-handle
	#    height. Gold-orange sparks because brass.
	var link_pos: Vector3 = door_node.global_position + Vector3(0.0, 1.1, -0.05)
	_burst = _build_snap_burst(link_pos)
	get_tree().current_scene.add_child(_burst)

	# 3. Brass-thud SFX. Procedurally, we generate a one-shot through the
	#    audio_manager so we don't depend on a missing chain WAV. Use stinger_c
	#    (the 35Hz sub-drop) which reads as a heavy, weighted impact.
	Audio.play_stinger(null, 2.0)

	# 4. Chain drop: small MeshInstance3D cube that falls with gravity from
	#    the link point onto the floor (y = link_pos.y - 1.0 by default).
	_chain_drop = _build_chain_drop(link_pos)
	get_tree().current_scene.add_child(_chain_drop)
	_animate_chain_drop(link_pos)

	# 5. Camera pan toward the keypad. We tilt the player head slowly to
	#    look at the keypad target. After the pan + a hold we restore time
	#    scale and free the helpers.
	_pan_camera_to_keypad(keypad_target, door_node)

	# Master timeline: total real-time hold is SLOW_MO_HOLD (1.0s); the chain
	# drop finishes around 0.6s real-time and the camera pan finishes ~1.0s.
	_tween = create_tween()
	_tween.tween_interval(SLOW_MO_HOLD)
	_tween.tween_callback(_restore_and_cleanup)


# --- Helpers ----------------------------------------------------------------

func _build_snap_burst(at: Vector3) -> GPUParticles3D:
	# A short one-shot gold-orange spark burst — pure primitives, no assets.
	var p := GPUParticles3D.new()
	p.position = at
	p.amount = 24
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = true
	p.local_coords = false

	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 180.0
	mat.initial_velocity_min = 0.8
	mat.initial_velocity_max = 2.5
	mat.gravity = Vector3(0, -8.0, 0)
	mat.scale_min = 0.015
	mat.scale_max = 0.04
	var ramp := GradientTexture1D.new()
	var g := Gradient.new()
	g.add_point(0.0, Color(1.0, 0.85, 0.4, 1.0))
	g.add_point(0.5, Color(1.0, 0.65, 0.2, 0.9))
	g.add_point(1.0, Color(0.4, 0.18, 0.05, 0.0))
	ramp.gradient = g
	mat.color_ramp = ramp
	mat.color = Color(1.0, 0.85, 0.4, 1.0)
	p.process_material = mat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.04, 0.04)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(1, 1, 1, 0.95)
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	p.draw_pass_1 = quad
	p.material_override = dm
	return p


func _build_chain_drop(at: Vector3) -> MeshInstance3D:
	# A short brass cylinder that the player will see tumble to the floor.
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.02
	cm.height = 0.18
	m.mesh = cm
	m.position = at + Vector3(0.0, 0.05, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.65, 0.55, 0.3, 1.0)
	mat.metallic = 0.85
	mat.roughness = 0.35
	m.material_override = mat
	return m


func _animate_chain_drop(start: Vector3) -> void:
	# Drop ~1.0m to floor. During slow-mo, the tween's process_mode runs in
	# scaled time, so we use the regular tween and it will appear slow.
	if _chain_drop == null:
		return
	var end := Vector3(start.x, start.y - 1.0, start.z + 0.15)
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(_chain_drop, "position", end, CHAIN_DROP_TIME)
	t.tween_property(_chain_drop, "rotation:y", PI * 0.5, CHAIN_DROP_TIME)
	t.tween_property(_chain_drop, "rotation:x", PI * 0.4, CHAIN_DROP_TIME)


func _pan_camera_to_keypad(keypad_target: Node3D, door_node: Node3D) -> void:
	# Slow-pan the player's head to the keypad. We don't override camera
	# position (cinematic_camera owns that); we just nudge the player's yaw
	# so the slow pan reads. If keypad_target is null we still aim at the
	# door itself so the player sees the chain react.
	var player := Game.player
	if player == null:
		return
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	if head == null:
		return
	var aim := keypad_target if is_instance_valid(keypad_target) else door_node
	var to := aim.global_position - head.global_position
	if to.length() < 0.01:
		return
	var yaw := atan2(-to.x, -to.z)
	var pitch := clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.4)
	# Snapshot current rotation so we can leave the camera where the player
	# was looking (we don't yank the camera — just nudge the aim).
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(head, "rotation:y", yaw, PAN_DURATION)
	t.tween_property(head, "rotation:x", pitch, PAN_DURATION)


func _restore_and_cleanup() -> void:
	# Restore time scale. The keypad interaction prompt is already set by
	# front_door.gd's `interact()` after this cinematic returns.
	Engine.time_scale = 1.0
	_tween = null
	# Free helpers if still alive (they are short-lived — 0.5s particle
	# lifetime, 0.6s chain drop — but be safe).
	if _burst and is_instance_valid(_burst):
		_burst.queue_free()
	_burst = null
	if _chain_drop and is_instance_valid(_chain_drop):
		_chain_drop.queue_free()
	_chain_drop = null