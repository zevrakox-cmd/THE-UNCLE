extends Node
## LightBudget (20 Nov, phones only): the GL Compatibility renderer pays for every lit light on every object it
## touches, and the house has ~40 lamps / fills in view at once (35 omni lights in the living room = a third of the
## phone's GPU frame; render scale did nothing because the cost is per light, not per pixel). Four times a second this
## keeps only the lights that matter for what the camera sees: the closest relative to their range, the ones in view
## first. The rest get cull mask 0, so they light nothing and cost nothing; visibility, energy and flicker stay the
## game's own (nothing here fights a script that switches a lamp off or flickers it). The torch and anything else on
## the player is never touched. Budget by quality preset: Low 3, Medium 5, High 7, Ultra 9 (+ the torch).
##   Added by GraphicsSettings.apply_all on phones (named "LightBudget" under the root).

const BUDGETS := [3, 5, 7, 9]
const TICK := 0.25
const KEEP_BIAS := 0.8         # a lit light's score is multiplied by this: no flip-flopping between two equal lamps

var budget := 5
var _lights: Array[Light3D] = []
var _on := {}                  # instance id -> true while it lights
var _t := 0.0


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
		if not l.is_visible_in_tree() or l.light_energy < 0.01:
			continue   # off: costs nothing already, takes no slot
		var r: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
		var d := l.global_position.distance_to(cpos)
		var s := d / maxf(r, 0.5)
		if not cam.is_position_in_frustum(l.global_position):
			s *= 1.6   # behind the camera it can still light what is in view, but less of it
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
