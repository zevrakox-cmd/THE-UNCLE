extends Node
## LightBudget (20 Nov, phones only): the GL Compatibility renderer pays for every lit light on every object it
## touches, and the house has ~40 lamps / fills in view at once (35 omni lights in the living room = a third of the
## phone's GPU frame; render scale did nothing because the cost is per light, not per pixel). Four times a second this
## keeps only the lights that matter for what the camera sees: the closest relative to their range, the ones in view
## first. The rest get cull mask 0, so they light nothing and cost nothing; visibility, energy and flicker stay the
## game's own (nothing here fights a script that switches a lamp off or flickers it). The torch and anything else on
## the player is never touched, nor the car's headlights / dash, nor any light within 3 m of the camera, nor a light in
## the group "light_budget_keep". Budget by quality preset (P0-07, research 01/06): Low 2, Medium 3, High 4, Ultra 4 lamps
## (+ those). A lamp that loses or wins a slot fades its energy over FADE_S instead of popping; only once it has faded out
## does its cull mask go to 0. The engine gives each object at most 4 lights on phones (project.godot, W1), so lamps +
## torch fit.
##   Added by GraphicsSettings.apply_all on phones (named "LightBudget" under the root).

const BUDGETS := [2, 3, 4, 4]
const TICK := 0.25
const FADE_S := 0.3            # P0-07: energy fade in / out instead of a cull-mask pop
const KEEP_BIAS := 0.8         # a lit light's score is multiplied by this: no flip-flopping between two equal lamps
## [P1-16] "lightning": the storm's window flashes (storm.gd) are never budgeted; they are dark except for a strike.
const KEEP_WORDS := ["headlight", "head_light", "beam", "torch", "flashlight", "car", "wagon", "vehicle", "dash", "brake", "tail", "police", "siren", "lightning"]

var budget := 3
var _lights: Array[Light3D] = []
var _on := {}                  # instance id -> true while it lights
var _t := 0.0
var _space: PhysicsDirectSpaceState3D = null
var _first_tick := true        # the first pass (under the loading cover) switches at once, no fades
## Lights mid-fade: instance id -> [light, level 0..1, target 0/1, base energy (the game's own), energy we last wrote]
var _fades := {}


func _ready() -> void:
	name = "LightBudget"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100     # after the game's flicker scripts, so a fade scales the energy they set this frame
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


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_inside_tree():
		var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
		gs.call("recheck_memory", get_tree())   # P0-05: low available RAM -> one preset rung lower


## Pure fade step (tested headless): move level toward target at 1 / FADE_S per second.
static func fade_step(level: float, target: float, delta: float) -> float:
	return move_toward(level, target, delta / FADE_S)


func _process(delta: float) -> void:
	_step_fades(delta)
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
		if not l.is_visible_in_tree() or _base_energy(l) < 0.01:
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
		if _first_tick:
			_cancel_fade(l)
			var want: int = int(l.get_meta("lb_mask", 0xFFFFF)) if keep else 0
			if l.light_cull_mask != want:
				l.light_cull_mask = want
		else:
			_fade_to(l, keep)
		if keep:
			now_on[l.get_instance_id()] = true
	_on = now_on
	_first_tick = false


## The energy the game wants for this light (mid-fade, what it set before we scaled it).
func _base_energy(l: Light3D) -> float:
	var f = _fades.get(l.get_instance_id())
	if f == null:
		return l.light_energy
	if not is_equal_approx(l.light_energy, float(f[4])):
		f[3] = l.light_energy   # the game set a new energy since our last write: that is the new base
	return float(f[3])


func _is_lit(l: Light3D) -> bool:
	var f = _fades.get(l.get_instance_id())
	if f != null:
		return float(f[2]) > 0.5
	return l.light_cull_mask != 0


## Start (or turn around) a fade toward lit / dark. A dark light fading in gets its mask back at energy 0.
func _fade_to(l: Light3D, lit: bool) -> void:
	if _is_lit(l) == lit:
		return
	var id := l.get_instance_id()
	var f = _fades.get(id)
	if f == null:
		var base := l.light_energy
		f = [l, 1.0 if not lit else 0.0, 0.0, base, base]
		_fades[id] = f
		if lit:
			l.light_cull_mask = int(l.get_meta("lb_mask", 0xFFFFF))
			l.light_energy = 0.0
			f[4] = 0.0
	f[2] = 1.0 if lit else 0.0


func _cancel_fade(l: Light3D) -> void:
	var id := l.get_instance_id()
	var f = _fades.get(id)
	if f == null:
		return
	l.light_energy = _base_energy(l)
	_fades.erase(id)


func _step_fades(delta: float) -> void:
	if _fades.is_empty():
		return
	for id in _fades.keys():
		var f: Array = _fades[id]
		var l = f[0]
		if not is_instance_valid(l) or not (l as Light3D).is_inside_tree():
			_fades.erase(id)
			continue
		var light := l as Light3D
		var base := _base_energy(light)
		f[1] = fade_step(float(f[1]), float(f[2]), delta)
		var e := base * float(f[1])
		if float(f[1]) <= 0.0 and float(f[2]) <= 0.0:
			light.light_cull_mask = 0   # faded out: now it lights nothing and costs nothing
			light.light_energy = base   # the game's own energy back, invisible under mask 0
			_fades.erase(id)
		elif float(f[1]) >= 1.0 and float(f[2]) >= 1.0:
			light.light_energy = base
			_fades.erase(id)
		else:
			light.light_energy = e
			f[4] = e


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
	_cancel_fade(l)
	var want := int(l.get_meta("lb_mask", 0xFFFFF))
	if l.light_cull_mask != want:
		l.light_cull_mask = want
