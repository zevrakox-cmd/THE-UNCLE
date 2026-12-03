extends Node3D
## CaptiveTraps: the captive house tells him where you are (Granny-style noise traps), placed anew every game.
##   - broken glass on the floor: glints in the torch; walking on it crunches loudly, crouching is almost silent
##   - metal buckets in walkways: kick one (walk or run into it) and it clangs and falls over, once
##   - loose floorboards: invisible; a creak when walked or run over, nothing when crouching
## Every trap emits Game.emit_noise(): the hunter comes to check (scripts/enemy/guest_ai.gd on_noise).

const GLASS_N := 6
const BUCKET_N := 4
const BOARD_N := 10
const BUCKET := "res://assets/interior/props/bucket.glb"
const S_GLASS := "res://assets/audio/sfx/glass_break.tres"
const S_CLINK := "res://assets/audio/sfx/glass_clink.tres"
const S_METAL := "res://assets/audio/sfx/impacts/impactMetal_heavy_002.ogg"
const S_METAL2 := "res://assets/audio/sfx/impacts/impactMetal_medium_001.ogg"
const S_CREAK := "res://assets/audio/creak.tres"

var player: CharacterBody3D = null
var traps: Array = []        # {type, pos, r, cool, node, done}
var rng := RandomNumberGenerator.new()


## cells: walkable floor cells (roomy); avoid: points that must stay clear (spawn, items, exits)
## [P3-05] critical: the item stands and the roof ladder's foot. No trap sits within CRITICAL_CLEAR of one of them.
## ladder: the roof ladder's foot (Vector3.INF when there is no roof route). One creak board is placed 1-1.5 m from it,
## never on it: a noise trap on the way to the roof, with no collision, so it cannot block anything.
const CRITICAL_CLEAR := 0.8
const LADDER_BOARD_MIN := 1.0
const LADDER_BOARD_MAX := 1.5

func setup(p: CharacterBody3D, cells: Array, avoid: Array, seed_value: int, critical: Array = [], ladder: Vector3 = Vector3.INF) -> void:
	name = "CaptiveTraps"
	player = p
	rng.seed = seed_value + 7919
	var pool := cells.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var placed: Array = []
	var want := {"glass": GLASS_N, "bucket": BUCKET_N, "board": BOARD_N}
	if ladder != Vector3.INF:
		for c in pool:
			var cell: Vector3 = c
			var d := cell.distance_to(ladder)
			if d < LADDER_BOARD_MIN or d > LADDER_BOARD_MAX or _near_critical(cell, critical):
				continue
			placed.append(cell)
			_make("board", cell)
			want["board"] = int(want["board"]) - 1
			break
	for c in pool:
		var cell: Vector3 = c
		var ok := not _near_critical(cell, critical)
		for a in avoid + placed:
			if (a as Vector3).distance_to(cell) < 3.0:
				ok = false
				break
		if not ok:
			continue
		var kind := ""
		for k in ["glass", "bucket", "board"]:
			if int(want[k]) > 0:
				kind = k
				break
		if kind == "":
			break
		want[kind] = int(want[kind]) - 1
		placed.append(cell)
		_make(kind, cell)
	print("[Traps] %d placed" % traps.size())


## [P3-05] True when `cell` is within CRITICAL_CLEAR of a point the player must reach (an item stand, the ladder foot).
func _near_critical(cell: Vector3, critical: Array) -> bool:
	for k in critical:
		if (k as Vector3).distance_to(cell) < CRITICAL_CLEAR:
			return true
	return false


func _make(kind: String, at: Vector3) -> void:
	var t := {"type": kind, "pos": at, "r": 0.55, "cool": 0.0, "node": null, "done": false}
	match kind:
		"glass":
			var root := Node3D.new()
			add_child(root)
			root.global_position = at + Vector3(0, 0.012, 0)
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.85, 0.92, 0.95, 0.6)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.05
			mat.metallic_specular = 1.0
			# [20 Nov perf] the 14 shards are one merged mesh (one draw instead of 14 transparent ones); same rng order
			var st := SurfaceTool.new()
			for i in 14:
				var q := PrismMesh.new()
				q.size = Vector3(rng.randf_range(0.03, 0.09), 0.006, rng.randf_range(0.03, 0.08))
				var pos := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				var rot := Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-PI, PI), rng.randf_range(-0.2, 0.2))
				st.append_from(q, 0, Transform3D(Basis.from_euler(rot), pos))
			var shards := MeshInstance3D.new()
			shards.name = "Shards"
			shards.mesh = st.commit()
			shards.material_override = mat
			shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			shards.visibility_range_end = 15.0
			root.add_child(shards)
			t.node = root
			t.r = 0.5
		"bucket":
			var ps := load(BUCKET) as PackedScene
			var b := ps.instantiate() as Node3D if ps != null else Node3D.new()
			add_child(b)
			b.global_position = at
			b.rotation.y = rng.randf_range(-PI, PI)
			t.node = b
			t.r = 0.45
		"board":
			t.r = 0.45
	traps.append(t)


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var pp := player.global_position
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.4
	var crouch := bool(player.get("is_crouching"))
	var run := bool(player.get("is_sprinting"))
	for t in traps:
		t.cool = maxf(float(t.cool) - delta, 0.0)
		if t.done or float(t.cool) > 0.0 or not moving:
			continue
		var tp: Vector3 = t.pos
		if absf(pp.y - tp.y) > 1.4 or Vector2(pp.x - tp.x, pp.z - tp.z).length() > float(t.r):
			continue
		match String(t.type):
			"glass":
				var loud := 0.12 if crouch else (0.85 if run else 0.6)
				_sfx(S_CLINK if crouch else S_GLASS, tp, -14.0 if crouch else -3.0, rng.randf_range(0.9, 1.2))
				_noise(tp, loud)
				t.cool = 1.2
			"board":
				if crouch:
					continue
				_sfx(S_CREAK, tp, 0.0 if run else -5.0, rng.randf_range(0.8, 1.0))
				_noise(tp, 0.6 if run else 0.42)
				t.cool = 2.5
			"bucket":
				t.done = true
				get_tree().call_group("story_director", "request_story_checkpoint")
				_sfx(S_METAL, tp, 0.0, 1.0)
				get_tree().create_timer(0.35).timeout.connect(func() -> void: _sfx(S_METAL2, tp, -4.0, 1.1))
				_noise(tp, 0.9)
				var b := t.node as Node3D
				if b != null:
					var away := Vector3(tp.x - pp.x, 0, tp.z - pp.z).normalized()
					var tw := create_tween().set_parallel(true)
					tw.tween_property(b, "global_position", b.global_position + away * 0.6, 0.35)
					tw.tween_property(b, "rotation", Vector3(PI * 0.5, b.rotation.y, 0), 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _sfx(path: String, at: Vector3, db: float, pitch: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 6.0
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(p)
	p.global_position = at + Vector3(0, 0.2, 0)
	p.play()
	p.finished.connect(p.queue_free)


func _noise(at: Vector3, loud: float) -> void:
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("emit_noise"):
		g.call("emit_noise", at, loud)


func _trap_key(trap: Dictionary) -> String:
	var at: Vector3 = trap.pos
	return "%s:%d:%d:%d" % [String(trap.type), roundi(at.x * 100.0), roundi(at.y * 100.0), roundi(at.z * 100.0)]

func capture() -> Array:
	var result: Array = []
	for trap: Dictionary in traps:
		if bool(trap.done):
			result.append(_trap_key(trap))
	return result

func restore(triggered: Array) -> void:
	for trap: Dictionary in traps:
		if _trap_key(trap) not in triggered:
			continue
		trap.done = true
		var prop: Node3D = trap.node as Node3D
		if is_instance_valid(prop):
			prop.rotation.x = PI * 0.5
