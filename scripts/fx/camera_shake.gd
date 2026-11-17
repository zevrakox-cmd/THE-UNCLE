extends Node
class_name CameraShake
## One camera shake for the whole game (polish plan B11, "trauma" model after Squirrel Eiserloh's GDC 2016 talk
## "Math for Game Programmers: Juicing Your Cameras With Math").
## Callers add trauma (0..1); the shake is trauma² × smooth noise, so small hits are subtle and big ones violent, and
## it decays at TRAUMA_DECAY per second. It moves only the camera's lens offsets (h_offset / v_offset) and its own roll,
## so it never fights the head (look, lean, crouch) or a cinematic that owns the camera transform. Before 16 Nov there
## were three shakes (head roll tween, camera position tween, lens offset tween) that could overlap and snap back.
##   CameraShake.add(node, 0.6)            # node: anything in the tree (the current camera is used)
## Off with Accessibility "Screen shake"; halved with "Reduce motion".
const TRAUMA_DECAY := 1.35
const MAX_OFFSET := 0.09      # lens offset at trauma 1 (in camera units; the noise mostly stays within +-0.5)
const MAX_ROLL := 0.09        # radians at trauma 1
const FREQ := 17.0            # noise speed

var cam: Camera3D = null
var trauma := 0.0
var _t := 0.0
var _roll := 0.0
var _noise := FastNoiseLite.new()


static func add(from: Node, amount: float) -> void:
	if from == null or not from.is_inside_tree() or amount <= 0.0:
		return
	# the hands feel what the eyes see: a pad rumbles with every shake (scares, thunder, the catch), even with shake off
	if Gamepad.using_pad:
		Gamepad.rumble("scare_pulse" if amount >= 0.5 else "medium", clampf(amount * 1.4, 0.0, 1.0) * float(A11y.get("haptic_strength")) * (1.0 if bool(A11y.get("haptic_enabled")) else 0.0))
	if not bool(A11y.get("screen_shake_enabled")):
		return
	if bool(A11y.get("reduce_motion")):
		amount *= 0.5
	var c := from.get_viewport().get_camera_3d()
	if c == null:
		return
	var s := c.get_node_or_null("CameraShake") as CameraShake
	if s == null:
		s = (load("res://scripts/fx/camera_shake.gd") as GDScript).new() as CameraShake
		s.name = "CameraShake"
		s.cam = c
		c.add_child(s)
	s.trauma = clampf(s.trauma + amount, 0.0, 1.0)
	s.set_process(true)


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = randi()
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if cam == null or not is_instance_valid(cam):
		queue_free()
		return
	_t += delta * FREQ
	trauma = maxf(0.0, trauma - TRAUMA_DECAY * delta)
	var k := trauma * trauma
	cam.h_offset = MAX_OFFSET * k * _noise.get_noise_2d(_t, 11.0)
	cam.v_offset = MAX_OFFSET * k * _noise.get_noise_2d(_t, 47.0)
	var roll := MAX_ROLL * k * _noise.get_noise_2d(_t, 83.0)
	cam.rotation.z += roll - _roll   # additive: whatever else sets the camera's roll keeps it
	_roll = roll
	if trauma <= 0.0 and absf(_roll) < 0.0001:
		cam.rotation.z -= _roll
		_roll = 0.0
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		set_process(trauma > 0.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and cam != null and is_instance_valid(cam):
		cam.rotation.z -= _roll
		cam.h_offset = 0.0
		cam.v_offset = 0.0
