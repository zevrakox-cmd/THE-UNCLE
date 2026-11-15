extends RefCounted
## ItemSfx: Resident Evil-style interaction sounds, layered from the CC0 Kenney interface + impact packs already in the game.
## Short, dry and tactile: a soft cloth/slot thump for taking things, a metallic tick for keys, a hard clack for menus.
##   ItemSfx.play(get_tree(), "pickup_metal")

const UI := "res://assets/audio/ui/"
const IMP := "res://assets/audio/sfx/impacts/"

## id -> list of [path, volume_db, pitch, delay_s]
const CUES := {
	"pickup": [[IMP + "impactSoft_heavy_001.ogg", -10.0, 1.35, 0.0], [UI + "click_002.wav", -14.0, 0.8, 0.05]],
	"pickup_metal": [[IMP + "impactMetal_medium_002.ogg", -14.0, 1.6, 0.0], [IMP + "impactSoft_heavy_001.ogg", -14.0, 1.5, 0.03], [UI + "click_002.wav", -15.0, 0.75, 0.06]],
	"pickup_heavy": [[IMP + "impactMetal_heavy_001.ogg", -12.0, 1.1, 0.0], [IMP + "impactSoft_heavy_003.ogg", -10.0, 1.0, 0.04]],
	"menu_open": [[UI + "open_001.wav", -10.0, 0.7, 0.0], [IMP + "impactSoft_heavy_000.ogg", -18.0, 1.6, 0.02]],
	"menu_close": [[UI + "close_001.wav", -10.0, 0.7, 0.0]],
	"cursor": [[UI + "tick_002.wav", -16.0, 0.85, 0.0]],
	"confirm": [[UI + "click_003.wav", -12.0, 0.8, 0.0]],
	"cancel": [[UI + "back_001.wav", -12.0, 0.75, 0.0]],
	"combine": [[IMP + "impactMetal_medium_000.ogg", -14.0, 1.8, 0.0], [UI + "confirmation_001.wav", -12.0, 0.8, 0.12]],
	"fail": [[UI + "back_002.wav", -12.0, 0.6, 0.0]],
	"search": [[IMP + "impactWood_light_002.ogg", -10.0, 0.9, 0.0], [IMP + "impactWood_light_000.ogg", -13.0, 1.1, 0.18], [IMP + "impactSoft_heavy_002.ogg", -14.0, 1.2, 0.34]],
	"unlock": [[IMP + "impactMetal_medium_003.ogg", -9.0, 1.2, 0.0], [IMP + "impactMetal_heavy_002.ogg", -10.0, 1.5, 0.22]],
	"locked": [[IMP + "impactMetal_medium_001.ogg", -10.0, 0.9, 0.0], [IMP + "impactMetal_medium_001.ogg", -12.0, 0.95, 0.12], [IMP + "impactMetal_medium_004.ogg", -12.0, 0.85, 0.24]],
	"boards": [[IMP + "impactPlank_medium_000.ogg", -6.0, 0.9, 0.0], [IMP + "impactPlank_medium_002.ogg", -6.0, 0.8, 0.35], [IMP + "impactWood_heavy_001.ogg", -6.0, 0.9, 0.7]],
	"load": [[IMP + "impactMetal_medium_004.ogg", -12.0, 1.9, 0.0], [IMP + "impactMetal_medium_004.ogg", -12.0, 2.0, 0.18], [IMP + "impactMetal_heavy_003.ogg", -12.0, 1.4, 0.4]],
}

static var _players: Array[AudioStreamPlayer] = []


static func play(tree: SceneTree, id: String) -> void:
	if tree == null or not CUES.has(id):
		return
	for cue in CUES[id]:
		var delay := float(cue[3])
		if delay <= 0.0:
			_one(tree, String(cue[0]), float(cue[1]), float(cue[2]))
		else:
			var t := tree.create_timer(delay, true, false, true)
			var p: String = cue[0]
			var v: float = cue[1]
			var s: float = cue[2]
			t.timeout.connect(func() -> void: _one(tree, p, v, s))


static func _one(tree: SceneTree, path: String, db: float, pitch: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var pl: AudioStreamPlayer = null
	for p in _players:
		if is_instance_valid(p) and not p.playing:
			pl = p
			break
	if pl == null:
		if _players.size() >= 8:
			_players = _players.filter(func(p: AudioStreamPlayer) -> bool: return is_instance_valid(p))
		pl = AudioStreamPlayer.new()
		pl.process_mode = Node.PROCESS_MODE_ALWAYS   # menus play while the game is paused
		pl.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		tree.root.add_child(pl)
		_players.append(pl)
	pl.stream = load(path)
	pl.volume_db = db
	pl.pitch_scale = pitch
	pl.play()
