extends Interactable

## A bowl of soup on the kitchen counter. Cold and unappetizing — but
## when the player is nearby (within ~1.5m), proximity-based warming kicks
## in and the bowl shows a thin curl of "steam" (a small particle burst
## each second), plus the player's held view shows the bowl "warming".
##
## The mechanic: the bowl tracks distance to the player every frame. When
## the player is within range, _warmed_amount accumulates. Above a
## threshold, steam particles emit and a Game.show_message hint plays once.
## When the player walks away, the steam stops and a long cooldown starts.
##
## Each "warming session" makes the bowl a tiny bit warmer (a meta-meter)
## until it cools back to room temperature. The message shown reads
## "The soup warms in your presence." — implying the player themselves
## heat the bowl (story beat: it's *you*, not the stove).

## Distance (metres) at which the player's presence begins warming the bowl.
const WARM_RADIUS: float = 1.6
## Cooldown (seconds) the bowl stays "spent" after the player walks away before another warming session can begin.
const COOLDOWN_SEC: float = 60.0

var _warm_amount: float = 0.0       # 0.0 = cold, 1.0 = hot
var _cooldown_t: float = 0.0
var _hinted: bool = false
var _steam_root: Node3D = null

## Registers the soup group, sets the default prompt, and pre-builds the steam emitter.
func _ready() -> void:
	super._ready()
	add_to_group("bowl_of_soup")
	prompt = "Look at Soup"
	# Pre-build the steam emitter (always invisible until warm enough).
	_build_steam_emitter()

## Lazily creates the GPUParticles3D-based steam emitter and parents it above the bowl.
func _build_steam_emitter() -> void:
	if _steam_root != null:
		return
	_steam_root = Node3D.new()
	_steam_root.name = "SoupSteam"
	_steam_root.visible = false
	_steam_root.position = Vector3(0.0, 0.15, 0.0)
	add_child(_steam_root)
	var ps := GPUParticles3D.new()
	ps.amount = 8
	ps.lifetime = 1.2
	ps.emitting = true
	ps.one_shot = false
	ps.local_coords = false
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	mat.direction = Vector3(0, 1, 0)
	mat.spread = 12.0
	mat.initial_velocity_min = 0.3
	mat.initial_velocity_max = 0.5
	mat.gravity = Vector3(0, 0.05, 0)
	mat.scale_min = 0.02
	mat.scale_max = 0.05
	var ramp := GradientTexture1D.new()
	var g := Gradient.new()
	g.add_point(0.0, Color(0.85, 0.85, 0.85, 0.5))
	g.add_point(1.0, Color(0.85, 0.85, 0.85, 0.0))
	ramp.gradient = g
	mat.color_ramp = ramp
	ps.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.04, 0.04)
	ps.draw_pass_1 = quad
	_steam_root.add_child(ps)

func _process(delta: float) -> void:
	if Game == null or Game.player == null:
		return
	# Cooldown ticks down when player is far away.
	if _cooldown_t > 0.0:
		_cooldown_t -= delta
	var d := global_position.distance_to(Game.player.global_position)
	if d <= WARM_RADIUS:
		# Warm up.
		_warm_amount = minf(1.0, _warm_amount + delta * 0.20)
		_steam_root.visible = _warm_amount > 0.15
		if not _hinted and _warm_amount > 0.20:
			_hinted = true
			Game.show_message("The soup warms in your presence.", 3.0)
			Game.emit_noise(global_position, 0.15)
	else:
		# Cool down.
		_warm_amount = maxf(0.0, _warm_amount - delta * 0.05)
		_steam_root.visible = false

func interact() -> void:
	# Read its current warmth to the player.
	if _warm_amount > 0.6:
		Game.open_note("BOWL OF SOUP", """It's hot. Steaming gently.

You didn't turn on the stove. The kitchen doesn't have one anymore. Grandma never replaced it after the accident.

The soup is just... warm. From you.

You don't eat it. You don't think you should.""")
	elif _warm_amount > 0.2:
		Game.open_note("BOWL OF SOUP", """It's cool, but not cold. A faint curl of steam still rises.

You've been standing here for a while. You haven't noticed.

You wonder how long you've been standing here.""")
	else:
		Game.open_note("BOWL OF SOUP", """Cold. A skin of grease on the surface. A film of dust.

It's been here for years. Like everything else in this kitchen.

You don't eat it.""")