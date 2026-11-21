extends Node
## LightBudget (20 Nov, phones only): the GL Compatibility renderer pays for every lit light on every object it
## touches, and the house has ~40 lamps / fills in view at once (35 omni lights in the living room = a third of the
## phone's GPU frame; render scale did nothing because the cost is per light, not per pixel). Four times a second this
## keeps only the lights that matter for what the camera sees: the closest relative to their range, the ones in view
## first. The rest get cull mask 0, so they light nothing and cost nothing; visibility, energy and flicker stay the
## game's own (nothing here fights a script that switches a lamp off or flickers it). The torch and anything else on
## the player is never touched, nor the car's headlights / dash, nor any light within 3 m of the camera, nor a light in
## the group "light_budget_keep". Budget by quality preset: Low 4, Medium 5, High 6, Ultra 6 lamps (+ those). The engine
## gives each object at most 8 lights on phones (project.godot), so lamps + torch + spill / headlights always fit.
##   Added by GraphicsSettings.apply_all on phones (named "LightBudget" under the root).

const BUDGETS := [4, 5, 6, 6]
const TICK := 0.25
const KEEP_BIAS := 0.8         # a lit light's score is multiplied by this: no flip-flopping between two equal lamps
const KEEP_WORDS := ["headlight", "head_light", "beam", "torch", "flashlight", "car", "wagon", "vehicle", "dash", "brake", "tail", "police", "siren"]

var budget := 5
var _lights: Array[Light3D] = []
var _on := {}                  # instance id -> true while it lights
var _t := 0.0
var _space: PhysicsDirectSpaceState3D = null


func _ready() -> void:
	name = "LightBudget"
	process_mode = Node.PROCESS_MODE_ALWAYS
	refresh_budget()
	for n in get_tree().root.find_children("*", "Light3D", true, false):
		_track(n)
	get_tree().node_added.connect(_track)


func refresh_budget() -> void:
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	var preset := clampi(int(gs.call("current_tier")), 0, BUDGETS.size() - 1)
	budget = int(BUDGETS[preset])


func _track(n: Node) -> void:
	if n is OmniLight3D or n is SpotLight3D:
		var l := n as Light3D
		if not l.has_meta("lb_mask"):
			l.set_meta("lb_mask", l.light_cull_mask)
		_lights.append(l)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var player: Node = Game.player if Game != null else null
	var cpos := cam.global_position
	_space = cam.get_world_3d().direct_space_state if cam.get_world_3d() != null else null   # per tick: new scene, new world
	var scored: Array = []
	var i := _lights.size() - 1
	while i >= 0:
		var l := _lights[i]
		if not is_instance_valid(l) or not l.is_inside_tree():
			_lights.remove_at(i)
			i -= 1
			continue
		i -= 1
		if player != null and is_instance_valid(player) and player.is_ancestor_of(l):
			continue   # the torch and its spill: always the player's
		if _always(l):
			_restore(l)
			continue
		if not l.is_visible_in_tree() or l.light_energy < 0.01:
			continue   # off: costs nothing already, takes no slot
		var r: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		var d := l.global_position.distance_to(cpos)
		var s := d / maxf(r, 0.5)
		if d < 3.0:
			# right by the camera: first in line, but inside the budget (as an exemption the living room's fill lamps
			# let 11 lights through a budget of 5)
			scored.append([s * 0.01, l])
			continue
		if not cam.is_position_in_frustum(l.global_position):
			s *= 1.6   # behind the camera it can still light what is in view, but less of it
		# [21 Nov] a lamp in the next room (a wall between it and the camera) lit nothing you could see but took a slot
		# from one you could: unless you stand inside half its reach, it ranks lower. One ray per candidate, 4 Hz.
		if s < 2.5 and d > r * 0.5 and _space != null:
			var q := PhysicsRayQueryParameters3D.create(cpos, l.global_position, 1)
			if player is CollisionObject3D:
				q.exclude = [(player as CollisionObject3D).get_rid()]
			var hit := _space.intersect_ray(q)
			if not hit.is_empty() and cpos.distance_to(hit.position) < d - 0.4:
				s *= 2.2
		if _on.has(l.get_instance_id()):
			s *= KEEP_BIAS
		scored.append([s, l])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var now_on := {}
	for k in scored.size():
		var l: Light3D = scored[k][1]
		var keep: bool = k < budget and float(scored[k][0]) < 2.5   # past 2.5 ranges away it lights nothing near
		var want: int = int(l.get_meta("lb_mask", 0xFFFFF)) if keep else 0
		if l.light_cull_mask != want:
			l.light_cull_mask = want
		if keep:
			now_on[l.get_instance_id()] = true
	_on = now_on


## Vehicles (the intro car's headlights and dash, the police car), cinematic keys put in "light_budget_keep": never
## budgeted. Checked on the light and its three parents (the headlights sit under Car/Headlights). Cached per light.
func _always(l: Light3D) -> bool:
	if l.has_meta("lb_always"):
		return bool(l.get_meta("lb_always"))
	var keep := l.is_in_group("light_budget_keep")
	var n: Node = l
	for _k in 4:
		if n == null or keep:
			break
		var nm := String(n.name).to_lower()
		for w in KEEP_WORDS:
			if w in nm:
				keep = true
				break
		n = n.get_parent()
	l.set_meta("lb_always", keep)
	return keep


func _restore(l: Light3D) -> void:
	var want := int(l.get_meta("lb_mask", 0xFFFFF))
	if l.light_cull_mask != want:
		l.light_cull_mask = want
