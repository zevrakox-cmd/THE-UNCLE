extends RefCounted
## ItemSfx: Resident Evil-style interaction sounds, layered from the CC0 Kenney interface + impact packs already in the game.
## Short, dry and tactile: a soft cloth/slot thump for taking things, a metallic tick for keys, a hard clack for menus.
##   ItemSfx.play(get_tree(), "pickup_metal")

const UI := "res://assets/audio/ui/"
const IMP := "res://assets/audio/sfx/impacts/"
const HUI := "res://assets/audio/ui_horror/"
const CC0 := "res://assets/audio/real/cc0/"

## id -> list of [path, volume_db, pitch, delay_s]
const CUES := {
	"bookcase": [["res://assets/audio/real/horror/bookcase.ogg", -8.0, 1.0, 0.0]],
	"dial": [["res://assets/audio/real/horror/dial.ogg", -14.0, 1.0, 0.0]],
	"pickup": [[IMP + "impactSoft_heavy_001.ogg", -10.0, 1.35, 0.0], [UI + "click_002.wav", -14.0, 0.8, 0.05]],
	# real recordings, a random take each time (AudioStreamRandomizer, no repeats)
	"pickup_metal": [[CC0 + "pickup_tool.tres", -9.0, 1.0, 0.0]],
	"pickup_keys": [[CC0 + "pickup_keys.tres", -8.0, 1.0, 0.0]],
	"pickup_paper": [[CC0 + "pickup_paper.tres", -10.0, 1.0, 0.0]],
	"pickup_heavy": [["res://assets/audio/real/horror/item_metal_dry_0.ogg", -12.0, 1.1, 0.0], [IMP + "impactSoft_heavy_003.ogg", -10.0, 1.0, 0.04]],
	# horror UI set built from real recordings (tools/build/make_ui_sfx.py): low, soft, tactile, a small room tail
	"menu_open": [[HUI + "ui_menu_open.ogg", 0.0, 1.0, 0.0]],
	"menu_close": [[HUI + "ui_menu_close.ogg", 0.0, 1.0, 0.0]],
	"cursor": [[HUI + "ui_cursor.ogg", 4.0, 1.0, 0.0]],
	"item": [[HUI + "ui_item.ogg", 2.0, 1.0, 0.0]],
	"confirm": [[HUI + "ui_confirm.ogg", 0.0, 1.0, 0.0]],
	"cancel": [[HUI + "ui_back.ogg", 2.0, 1.0, 0.0]],
	"phone_open": [["res://assets/audio/phone/unlock.ogg", -2.0, 1.0, 0.0]],
	"phone_close": [["res://assets/audio/phone/lock.ogg", -3.0, 1.0, 0.0]],
	"prompt": [[HUI + "ui_prompt.ogg", 0.0, 1.0, 0.0]],
	"combine": [[IMP + "impactMetal_medium_000.ogg", -14.0, 1.0, 0.0], ["res://assets/audio/real/ui/hud_mech_click.ogg", -10.0, 1.0, 0.12]],
	"fail": [["res://assets/audio/real/ui/hud_switch_flip.ogg", -10.0, 1.0, 0.0]],
	"search": [[CC0 + "search_rummage.tres", -8.0, 1.0, 0.0]],   # was the door latch impacts
	"unlock": [[IMP + "impactMetal_medium_003.ogg", -9.0, 1.2, 0.0], ["res://assets/audio/real/horror/item_metal_dry_1.ogg", -10.0, 1.5, 0.22]],
	"locked": [[IMP + "impactMetal_medium_001.ogg", -10.0, 0.9, 0.0], [IMP + "impactMetal_medium_001.ogg", -12.0, 0.95, 0.12], [IMP + "impactMetal_medium_004.ogg", -12.0, 0.85, 0.24]],
	"boards": [[IMP + "impactPlank_medium_000.ogg", -6.0, 0.9, 0.0], [IMP + "impactPlank_medium_002.ogg", -6.0, 0.8, 0.35], [IMP + "impactWood_heavy_001.ogg", -6.0, 0.9, 0.7]],
	"load": [[IMP + "impactMetal_heavy_000.ogg", -14.0, 1.9, 0.0], [IMP + "impactMetal_heavy_001.ogg", -14.0, 2.0, 0.18], ["res://assets/audio/real/horror/item_metal_dry_2.ogg", -12.0, 1.4, 0.4]],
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
