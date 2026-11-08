extends Interactable

## The living room TV with interactive 240p SubViewport channels & video playback.
## Features:
##   * Channel 3: Analog White Noise / Static with eerie creeping shadow silhouette
##   * Channel 5: Emergency Alert System (EAS) with flashing warnings & ticker
##   * Channel 8: Night Vision Yard Surveillance Camera (watching the driveway)
##   * Channel 11: Real 240p Retro Horror Video Broadcast (VideoStreamTheora .ogv)
##   * VHS Tapes: Real-time dialogue and title card crawl on both 3D TV screen & 2D CRT overlay
##   * Real 3D screen emission & living room flicker light
##   * Remote interaction with channel cycling and Granny sound-lure mechanics

const TAPE_TEXTS := {
	"birthday": """Warm light. A camcorder, handheld, 2008.
A round cake, eight candles, frosting already on the boy's sleeve. A boy in a too-big shirt — you, age 8 — grinning at the flame.
Ravi claps off-key. Grandma hums the lullaby to nobody over the noise, cutting slices by feel.

Ravi: "Make a wish, champ."

You squeeze your eyes shut. Somebody laughs behind the camera. Downstairs is full of the sound of that: laughter over laughter.

The tape ends. For a moment, the static sounds almost exactly like that laugh.""",

	"dinner1998": """A fixed shot of the dining table, 1998. Every chair taken.

Grandma serves. Ravi butters bread and narrates his whole day to the camera, whether it happened or not. You fight him for the last roll and win. Steam climbs off the pots and the window over the sink is cracked open; the night comes in cold, smelling like oil and dust.

Behind them, through that window, the yard is dark.

There is a tall shape standing in the yard. Perfectly still. For the entire recording, it does not move.

Nobody in the video mentions it. Grandma keeps serving. The camera never zooms.

At the very end, two minutes after everyone leaves the frame, the shape is gone.""",

	"promise": """2011. You, 14, asleep at the dinner table — chin on your palm, pen still in your hand from schoolwork you never meant to leave behind. The camcorder is on a tripod. Its red light doesn't blink.

Ravi carries you out of frame. He comes back. He faces the camera and speaks — calm, like a man reading instructions:

Ravi: "Dinner at the table, every night. Never eat alone. Never answer the phone after 2 AM. And never, ever let it in if it knocks."

He stops. Then he looks directly into the lens.

Not at the camera. At what is standing behind it.

He holds that look for nine seconds. Then he turns the tape off.""",

	"funeral": """2021. Handheld, shaky. Grandma's funeral.

Rain starts somewhere behind the camera eleven seconds in. Ravi stands at the grave a long time. You are in the frame, in your suit, checking your phone.

Ravi: "Your grandmother is not gone. She sits at the table every night. If you leave now, you'll stop seeing them — and then, when you're ready to see again... they'll stop waiting."

You laugh at him. The microphone catches it. Twice.

You walk out of frame. The camera does not follow you. It stays on Ravi's face for two more minutes, rain coming down on his shoulders, and he doesn't wipe them.

He never stops watching you leave.""",

	"dinner2023": """The same dining room. Last year. The same fixed shot as the 1998 tape — the camera never moved either.

The table is set for two.

Ravi eats alone and talks to the empty chair across from him.

Ravi: "He's coming home soon. He's just busy. He's very busy. I found his number again, you know. I'll call. He'll pick up. He always picks up eventually."

Under his voice there is the hum of the fridge. And under that, nothing at all.

The other chair is empty.

The tape runs eleven minutes. Around minute nine, you notice it:

The empty chair is slowly turning. Toward the camera.

The tape cuts off the moment it is facing it.""",

	"hospital": """Phone video, vertical. A hospital corridor. The timecode in the corner says 2:14 in the morning.

Ravi holds the camera at arm's length, filming a doctor across the desk. The audio is muffled, but the papers on the desk say what the doctor's mouth says: three months.

Ravi laughs. Genuinely. The same careless laugh the tapes have been catching, off and on, for years.

Ravi: "That's enough time."

Then he turns the camera to his own face — tired, calm, already at peace with something no one else agreed to:

Ravi: "I'm sorry I lied to you about which one of us was sick.""",

	"watch1979": """Super-8 film. Grainy. Silent except for the projector.

1979. A young woman — grandma — carries a sleeping infant up the stairs.

The baby is Ravi.

She passes the door at the end of the hall. She does not look at it. She walks faster past it. She does not look at it.

Handwritten title card, last frame:

"never upstairs after 2. — the watch is inherited. it was never defeated. only handed down.""",

	"for_aarav": """Ravi, old, alone in the dining room at night. He speaks slowly, like he rehearsed this for years.

Ravi: "If you're watching this, then the dinner got cold, and I'm sorry.

You won't understand any of this until you're the one who has to stay. I didn't either, at your age.

There is no way to kill it. There is only dinner, and the promise, and somebody who stays.

Stay alive until 6 AM. Then it's day, and even it obeys the morning.

You have his humming, you know. Did you know that? You hum it exactly like him. """,
}

@export var locked_message: String = "The power is out. The TV needs a fuse."
var _played: Array[String] = []
var _fuse_mounted: bool = true
var _power: bool = true
var _channel: int = 0
const CHANNELS: Array[String] = ["3", "5", "8", "11"]
const CHANNEL_NAMES: Dictionary = {
	"3": "Static (No Signal)",
	"5": "Civil Emergency Alert (EAS)",
	"8": "Night Vision Cam 04 (Driveway)",
	"11": "Station W-RAV (1989 Broadcast)"
}

# --- 3D Materials & Light ---
var _screen_material_active: StandardMaterial3D = null
var _screen_material_off: StandardMaterial3D = null
var _tv_light: OmniLight3D = null
var _tv_audio_player: AudioStreamPlayer3D = null

# --- 240p SubViewport Video Screen ---
var _subviewport: SubViewport = null
var _vp_root: Control = null
var _vp_ch3_static: Control = null
var _vp_ch3_noise_rect: ColorRect = null
var _vp_ch3_silhouette: ColorRect = null
var _vp_ch5_eas: Control = null
var _vp_ch5_ticker: Label = null
var _vp_ch8_cam: Control = null
var _vp_ch8_silhouette: ColorRect = null
var _vp_ch11_video: Control = null
var _vp_video_player: VideoStreamPlayer = null
var _vp_tape_layer: Control = null
var _vp_tape_title: Label = null
var _vp_tape_body: Label = null
var _vp_glitch_flash: ColorRect = null

var _time_elapsed: float = 0.0
var _static_noise_timer: float = 0.0
var _flicker_timer: float = 0.0

# --- 2D Close-up Overlay ---
var _tv_overlay: Control = null
var _tv_static: ColorRect = null
var _tv_title: Label = null
var _tv_shake: Control = null
var _tv_shake_base: Vector2 = Vector2.ZERO
var _tv_lines: VBoxContainer = null
var _tv_jitter_t: float = 0.0
var _tracking_glitch_timer: float = 0.0
var _tv_scanline: ColorRect = null
var _tv_vignette: ColorRect = null
var _tv_frame: ColorRect = null
var _tv_eject_flash: ColorRect = null
var _tape_cinematic: Node = null
var _current_tape_runtime: float = 0.0


func _ready() -> void:
	super._ready()
	add_to_group("tv")
	_build_materials()
	_build_subviewport_screen()
	_setup_3d_light_and_audio()
	call_deferred("_apply_screen_to_all_tvs")
	prompt = _build_prompt()


func _build_materials() -> void:
	_screen_material_off = StandardMaterial3D.new()
	_screen_material_off.resource_name = "TVScreenOff"
	_screen_material_off.albedo_color = Color(0.02, 0.02, 0.03, 1.0)
	_screen_material_off.roughness = 0.2
	_screen_material_off.metallic = 0.1
	_screen_material_off.emission_enabled = false

	_screen_material_active = StandardMaterial3D.new()
	_screen_material_active.resource_name = "TVScreenActive"
	_screen_material_active.roughness = 0.2
	_screen_material_active.metallic = 0.0
	_screen_material_active.emission_enabled = true
	_screen_material_active.emission_energy_multiplier = 1.25


func _setup_3d_light_and_audio() -> void:
	_tv_light = OmniLight3D.new()
	_tv_light.name = "TVScreenLight"
	_tv_light.position = Vector3(0.0, 0.2, 0.6)
	_tv_light.light_color = Color(0.72, 0.85, 0.98)
	_tv_light.light_energy = 0.85
	_tv_light.omni_range = 3.8
	_tv_light.omni_attenuation = 1.4
	_tv_light.visible = _power
	add_child(_tv_light)

	_tv_audio_player = AudioStreamPlayer3D.new()
	_tv_audio_player.name = "TVAudioPlayer3D"
	_tv_audio_player.unit_size = 6.0
	_tv_audio_player.max_distance = 18.0
	_tv_audio_player.bus = "SFX"
	var static_res = load("res://assets/audio/tv_static.tres")
	if static_res is AudioStream:
		_tv_audio_player.stream = static_res
	add_child(_tv_audio_player)


func _build_subviewport_screen() -> void:
	if _subviewport != null:
		return

	# 240p authentic CRT resolution (426 x 240, aspect 16:9)
	_subviewport = SubViewport.new()
	_subviewport.name = "TVSubViewport"
	_subviewport.size = Vector2i(426, 240)
	_subviewport.disable_3d = true
	_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_subviewport)

	# Assign ViewportTexture to the active material
	var vp_tex: ViewportTexture = _subviewport.get_texture()
	_screen_material_active.albedo_texture = vp_tex
	_screen_material_active.emission_texture = vp_tex

	_vp_root = Control.new()
	_vp_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_subviewport.add_child(_vp_root)

	# Solid pitch-dark base background to completely prevent green chroma/uninitialized viewport buffer
	var base_bg := ColorRect.new()
	base_bg.name = "BaseBlackBackground"
	base_bg.color = Color(0.01, 0.01, 0.02, 1.0)
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_root.add_child(base_bg)

	# 1. CHANNEL 3 (STATIC / NOISE)
	_vp_ch3_static = Control.new()
	_vp_ch3_static.name = "Channel3_Static"
	_vp_ch3_static.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_root.add_child(_vp_ch3_static)

	_vp_ch3_noise_rect = ColorRect.new()
	_vp_ch3_noise_rect.color = Color(0.12, 0.12, 0.14)
	_vp_ch3_noise_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_ch3_static.add_child(_vp_ch3_noise_rect)

	# Ghostly head silhouette in the static
	_vp_ch3_silhouette = ColorRect.new()
	_vp_ch3_silhouette.color = Color(0.01, 0.01, 0.02, 0.5)
	_vp_ch3_silhouette.size = Vector2(90, 130)
	_vp_ch3_silhouette.position = Vector2(168, 70)
	_vp_ch3_static.add_child(_vp_ch3_silhouette)

	var ch3_osd := Label.new()
	ch3_osd.text = "CH 03  NO SIGNAL"
	ch3_osd.add_theme_font_size_override("font_size", 16)
	ch3_osd.add_theme_color_override("font_color", Color(0.3, 0.9, 0.35))
	ch3_osd.position = Vector2(16, 12)
	_vp_ch3_static.add_child(ch3_osd)

	# 2. CHANNEL 5 (EMERGENCY BROADCAST SYSTEM - EAS)
	_vp_ch5_eas = Control.new()
	_vp_ch5_eas.name = "Channel5_EAS"
	_vp_ch5_eas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_ch5_eas.visible = false
	_vp_root.add_child(_vp_ch5_eas)

	var eas_bg := ColorRect.new()
	eas_bg.color = Color(0.48, 0.05, 0.04)
	eas_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_ch5_eas.add_child(eas_bg)

	var eas_header := Label.new()
	eas_header.text = "[!] EMERGENCY ALERT SYSTEM [!]\nCIVIL DANGER WARNING // COUNTY SHERIFF"
	eas_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eas_header.add_theme_font_size_override("font_size", 14)
	eas_header.add_theme_color_override("font_color", Color(1.0, 0.9, 0.2))
	eas_header.position = Vector2(10, 18)
	eas_header.size = Vector2(406, 40)
	_vp_ch5_eas.add_child(eas_header)

	var eas_body := Label.new()
	eas_body.text = "MANDATORY CURFEW IN EFFECT.\n\nLOCK ALL EXTERIOR DOORS AND WINDOWS.\nDO NOT LEAVE YOUR RESIDENCE.\nDO NOT COMMUNICATE WITH UNCLE NADEEM.\n\nHE IS LISTENING AT THE FRONT DOOR."
	eas_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eas_body.add_theme_font_size_override("font_size", 13)
	eas_body.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
	eas_body.position = Vector2(16, 70)
	eas_body.size = Vector2(394, 120)
	_vp_ch5_eas.add_child(eas_body)

	_vp_ch5_ticker = Label.new()
	_vp_ch5_ticker.text = ">>> BROADCAST ID: RAV-9901  //  STATUS: RED ALERT  //  CURFEW TIME: 02:00 AM - 06:00 AM <<<"
	_vp_ch5_ticker.add_theme_font_size_override("font_size", 11)
	_vp_ch5_ticker.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	_vp_ch5_ticker.position = Vector2(0, 214)
	_vp_ch5_ticker.size = Vector2(426, 20)
	_vp_ch5_eas.add_child(_vp_ch5_ticker)

	# 3. CHANNEL 8 (NIGHT VISION SECURITY CAMERA)
	_vp_ch8_cam = Control.new()
	_vp_ch8_cam.name = "Channel8_SecurityCam"
	_vp_ch8_cam.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_ch8_cam.visible = false
	_vp_root.add_child(_vp_ch8_cam)

	var cam_bg := ColorRect.new()
	cam_bg.color = Color(0.04, 0.08, 0.05)
	cam_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_ch8_cam.add_child(cam_bg)

	# Driveway / yard fence visual lines
	var fence_line := ColorRect.new()
	fence_line.color = Color(0.09, 0.16, 0.11)
	fence_line.position = Vector2(0, 160)
	fence_line.size = Vector2(426, 80)
	_vp_ch8_cam.add_child(fence_line)

	# Dark figure standing motionless in the driveway
	_vp_ch8_silhouette = ColorRect.new()
	_vp_ch8_silhouette.color = Color(0.01, 0.03, 0.01, 0.92)
	_vp_ch8_silhouette.size = Vector2(28, 92)
	_vp_ch8_silhouette.position = Vector2(210, 100)
	_vp_ch8_cam.add_child(_vp_ch8_silhouette)

	# Pale eyes on the figure
	var eye_l := ColorRect.new()
	eye_l.color = Color(0.65, 0.95, 0.7, 0.85)
	eye_l.position = Vector2(6, 12)
	eye_l.size = Vector2(4, 3)
	_vp_ch8_silhouette.add_child(eye_l)
	var eye_r := ColorRect.new()
	eye_r.color = Color(0.65, 0.95, 0.7, 0.85)
	eye_r.position = Vector2(18, 12)
	eye_r.size = Vector2(4, 3)
	_vp_ch8_silhouette.add_child(eye_r)

	var cam_top := Label.new()
	cam_top.text = "CAM 04 - BACKYARD DRIVEWAY     LIVE [● REC]"
	cam_top.add_theme_font_size_override("font_size", 12)
	cam_top.add_theme_color_override("font_color", Color(0.35, 0.88, 0.45))
	cam_top.position = Vector2(12, 10)
	_vp_ch8_cam.add_child(cam_top)

	var cam_bottom := Label.new()
	cam_bottom.text = "02:13:42 AM  NIGHT VISION  AUTO-TRACK"
	cam_bottom.add_theme_font_size_override("font_size", 11)
	cam_bottom.add_theme_color_override("font_color", Color(0.3, 0.75, 0.4))
	cam_bottom.position = Vector2(12, 216)
	_vp_ch8_cam.add_child(cam_bottom)

	# 4. CHANNEL 11 (WATCHABLE 240P THEORA VIDEO BROADCAST)
	_vp_ch11_video = Control.new()
	_vp_ch11_video.name = "Channel11_Video"
	_vp_ch11_video.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_ch11_video.visible = false
	_vp_root.add_child(_vp_ch11_video)

	# Video background - prevents green chroma when video stream loads or loops
	var ch11_bg := ColorRect.new()
	ch11_bg.name = "VideoBackdrop"
	ch11_bg.color = Color(0.02, 0.02, 0.03, 1.0)
	ch11_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_ch11_video.add_child(ch11_bg)

	_vp_video_player = VideoStreamPlayer.new()
	_vp_video_player.name = "VideoStreamPlayer"
	_vp_video_player.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_video_player.expand = true
	_vp_video_player.loop = true
	var vid_stream = load("res://assets/video/tv_ch11.ogv")
	if vid_stream != null:
		_vp_video_player.stream = vid_stream
	_vp_ch11_video.add_child(_vp_video_player)

	var ch11_osd := Label.new()
	ch11_osd.text = "CH 11  W-RAV ARCHIVE"
	ch11_osd.add_theme_font_size_override("font_size", 12)
	ch11_osd.add_theme_color_override("font_color", Color(0.9, 0.85, 0.5))
	ch11_osd.position = Vector2(12, 10)
	_vp_ch11_video.add_child(ch11_osd)

	# 5. VHS TAPE PLAYBACK LAYER
	_vp_tape_layer = Control.new()
	_vp_tape_layer.name = "TapePlaybackLayer"
	_vp_tape_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_tape_layer.visible = false
	_vp_root.add_child(_vp_tape_layer)

	var tape_bg := ColorRect.new()
	tape_bg.color = Color(0.015, 0.015, 0.02, 0.95)
	tape_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_tape_layer.add_child(tape_bg)

	_vp_tape_title = Label.new()
	_vp_tape_title.text = "PLAY ▶ TAPE"
	_vp_tape_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vp_tape_title.add_theme_font_size_override("font_size", 15)
	_vp_tape_title.add_theme_color_override("font_color", Color(0.95, 0.9, 0.4))
	_vp_tape_title.position = Vector2(10, 12)
	_vp_tape_title.size = Vector2(406, 24)
	_vp_tape_layer.add_child(_vp_tape_title)

	_vp_tape_body = Label.new()
	_vp_tape_body.text = ""
	_vp_tape_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vp_tape_body.add_theme_font_size_override("font_size", 12)
	_vp_tape_body.add_theme_color_override("font_color", Color(0.92, 0.90, 0.82))
	_vp_tape_body.position = Vector2(20, 42)
	_vp_tape_body.size = Vector2(386, 185)
	_vp_tape_layer.add_child(_vp_tape_body)

	# Global scanlines pattern over the 240p viewport
	for i in range(0, 24):
		var sl := ColorRect.new()
		sl.color = Color(0, 0, 0, 0.16)
		sl.position = Vector2(0, i * 10)
		sl.size = Vector2(426, 1)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vp_root.add_child(sl)

	# Channel swap glitch flash
	_vp_glitch_flash = ColorRect.new()
	_vp_glitch_flash.color = Color(1, 1, 1, 0.0)
	_vp_glitch_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_glitch_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp_root.add_child(_vp_glitch_flash)

	_switch_channel_visuals(_channel)


func _apply_screen_to_all_tvs() -> void:
	var mat_to_use: Material = _screen_material_active if _power else _screen_material_off

	# 1. Check all nodes in "tv_screens" group
	for node in get_tree().get_nodes_in_group("tv_screens"):
		if node is MeshInstance3D:
			(node as MeshInstance3D).set_surface_override_material(1, mat_to_use)

	# 2. Also search HouseModel in owner, current scene, or root
	var search_roots: Array = []
	if owner != null:
		search_roots.append(owner)
	if get_tree().current_scene != null and not search_roots.has(get_tree().current_scene):
		search_roots.append(get_tree().current_scene)
	if not search_roots.has(get_tree().root):
		search_roots.append(get_tree().root)

	for r in search_roots:
		var hm = r.find_child("HouseModel", true, false)
		if hm != null:
			for tv_name in ["TV_04", "TV_03", "TV_03_001"]:
				var mi = hm.find_child(tv_name, true, false) as MeshInstance3D
				if mi != null:
					mi.set_surface_override_material(1, mat_to_use)
			break

	# 3. Search children of self or sibling RetroTVProp
	var retro = get_parent().find_child("RetroTVProp", true, false) if get_parent() else null
	if retro is MeshInstance3D:
		(retro as MeshInstance3D).set_surface_override_material(0, mat_to_use)

	if _tv_light != null:
		_tv_light.visible = _power


func _switch_channel_visuals(ch_idx: int) -> void:
	if _vp_root == null:
		return

	var ch_id: String = CHANNELS[ch_idx]
	_vp_ch3_static.visible = (ch_id == "3") and not _vp_tape_layer.visible
	_vp_ch5_eas.visible = (ch_id == "5") and not _vp_tape_layer.visible
	_vp_ch8_cam.visible = (ch_id == "8") and not _vp_tape_layer.visible
	_vp_ch11_video.visible = (ch_id == "11") and not _vp_tape_layer.visible

	if ch_id == "11" and _power and not _vp_tape_layer.visible:
		if _vp_video_player != null and not _vp_video_player.is_playing():
			_vp_video_player.play()
	else:
		if _vp_video_player != null and _vp_video_player.is_playing():
			_vp_video_player.stop()

	if _tv_audio_player != null:
		if _power and ch_id == "3" and not _vp_tape_layer.visible:
			if not _tv_audio_player.playing:
				_tv_audio_player.play()
		else:
			if _tv_audio_player.playing:
				_tv_audio_player.stop()

	# Flash glitch on screen swap
	if _vp_glitch_flash != null:
		_vp_glitch_flash.color.a = 0.65
		var t := create_tween()
		t.tween_property(_vp_glitch_flash, "color:a", 0.0, 0.15)


func on_fuse_mounted() -> void:
	_fuse_mounted = true
	prompt = _build_prompt()


func _build_prompt() -> String:
	if not _fuse_mounted:
		return "Watch TV (no power)"
	if not _power:
		return "Turn TV On"
	var unplayed := _next_unplayed()
	if unplayed != "":
		return "Play Tape: %s" % Game.tape_title(unplayed)
	return "Watch TV (Ch. %s) / Turn Off" % CHANNELS[_channel]


func get_next_channel_name() -> String:
	var next_idx := (_channel + 1) % CHANNELS.size()
	var id := CHANNELS[next_idx]
	return "Ch. %s: %s" % [id, CHANNEL_NAMES.get(id, "Channel")]


## Called by the TV Remote (or direct interaction) to cycle channels.
func remote_cycle_channel() -> void:
	if not _power:
		_power = true
		_apply_screen_to_all_tvs()
		_switch_channel_visuals(_channel)
		Game.show_message("TV powered on (Ch. %s: %s)" % [CHANNELS[_channel], CHANNEL_NAMES.get(CHANNELS[_channel], "")], 1.6)
		Game.emit_noise(global_position, 0.45)
		prompt = _build_prompt()
		return

	_channel = (_channel + 1) % CHANNELS.size()
	_switch_channel_visuals(_channel)
	_apply_screen_to_all_tvs()

	var ch_num: String = CHANNELS[_channel]
	var ch_desc: String = str(CHANNEL_NAMES.get(ch_num, ""))
	Game.show_message("TV -> Ch. %s: %s" % [ch_num, ch_desc], 1.6)
	Game.emit_noise(global_position, 0.45)
	prompt = _build_prompt()


func change_channel(direction: int = 1) -> String:
	if not _power:
		return ""
	_channel = (_channel + direction) % CHANNELS.size()
	if _channel < 0:
		_channel += CHANNELS.size()
	_switch_channel_visuals(_channel)
	_apply_screen_to_all_tvs()
	prompt = _build_prompt()
	Game.emit_noise(global_position, 0.35)
	return CHANNELS[_channel]


func interact() -> void:
	prompt = _build_prompt()
	if not _fuse_mounted:
		Game.show_message(locked_message, 3.0)
		return

	# Power toggle if off
	if not _power:
		_power = true
		_apply_screen_to_all_tvs()
		_switch_channel_visuals(_channel)
		Game.show_message("The TV hums to life on Channel " + CHANNELS[_channel] + ".", 1.5)
		Game.emit_noise(global_position, 0.40)
		prompt = _build_prompt()
		return

	# If tape is currently playing, E stops playback
	if _tv_overlay != null and _tv_overlay.visible:
		_eject_tape(true)
		return

	# If an unplayed tape is in inventory, play it!
	var tape := _next_unplayed()
	if tape != "":
		_played.append(tape)
		_play_tape_on_tv(tape)
		return

	# Otherwise, toggle between close-up view and turning TV off
	if _tv_overlay != null and _tv_overlay.visible:
		_tv_overlay.visible = false
	else:
		_power = false
		_apply_screen_to_all_tvs()
		_switch_channel_visuals(_channel)
		Game.show_message("You turned the TV off.", 1.2)
		prompt = _build_prompt()


func _next_unplayed() -> String:
	for id in Game.tapes_found:
		if not _played.has(id):
			return id
	return ""


func get_current_prompt() -> String:
	return _build_prompt()


func is_playing() -> bool:
	return _power and (_tv_overlay != null and _tv_overlay.visible)


func is_powered() -> bool:
	return _power


# ------------------------------------------------------------------------------
# TV-frame UI: 2D CRT Overlay for close-up viewing
# ------------------------------------------------------------------------------
func _build_tv_overlay() -> void:
	if _tv_overlay != null:
		return
	_tv_overlay = Control.new()
	_tv_overlay.name = "TVFrameOverlay"
	_tv_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tv_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_tv_overlay.visible = false
	Game._ui.add_child(_tv_overlay)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.92)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tv_overlay.add_child(backdrop)

	var screen_w := 880.0
	var screen_h := 540.0
	var bezel := 28.0

	_tv_frame = ColorRect.new()
	_tv_frame.color = Color(0.05, 0.05, 0.06, 1.0)
	_tv_frame.set_anchors_preset(Control.PRESET_CENTER)
	_tv_frame.offset_left = -screen_w / 2.0 - bezel
	_tv_frame.offset_right = screen_w / 2.0 + bezel
	_tv_frame.offset_top = -screen_h / 2.0 - bezel
	_tv_frame.offset_bottom = screen_h / 2.0 + bezel
	_tv_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tv_overlay.add_child(_tv_frame)

	var screen := ColorRect.new()
	screen.color = Color(0.02, 0.02, 0.03, 1.0)
	screen.set_anchors_preset(Control.PRESET_CENTER)
	screen.offset_left = -screen_w / 2.0
	screen.offset_right = screen_w / 2.0
	screen.offset_top = -screen_h / 2.0
	screen.offset_bottom = screen_h / 2.0
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tv_frame.add_child(screen)

	_tv_static = ColorRect.new()
	_tv_static.color = Color(0.32, 0.30, 0.28, 0.18)
	_tv_static.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tv_static.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_tv_static)

	_tv_scanline = ColorRect.new()
	_tv_scanline.color = Color(0.0, 0.0, 0.0, 0.0)
	_tv_scanline.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tv_scanline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_tv_scanline)
	for i in range(0, 12):
		var line := ColorRect.new()
		line.color = Color(0.0, 0.0, 0.0, 0.18)
		line.set_anchors_preset(Control.PRESET_TOP_WIDE)
		line.offset_top = (screen_h / 12.0) * float(i)
		line.offset_bottom = line.offset_top + 1.0
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_tv_scanline.add_child(line)

	_tv_vignette = ColorRect.new()
	_tv_vignette.color = Color(0.0, 0.0, 0.0, 0.55)
	_tv_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tv_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_tv_vignette)

	_tv_eject_flash = ColorRect.new()
	_tv_eject_flash.color = Color(1, 1, 1, 0.0)
	_tv_eject_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tv_eject_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_tv_eject_flash)

	_tv_shake = Control.new()
	_tv_shake.name = "ScreenInset"
	_tv_shake.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tv_shake_base = Vector2.ZERO
	screen.add_child(_tv_shake)

	_tv_title = Label.new()
	_tv_title.text = ""
	_tv_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tv_title.position = Vector2(0, 22)
	_tv_title.size = Vector2(screen_w, 44)
	_tv_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tv_title.add_theme_font_size_override("font_size", 26)
	_tv_title.add_theme_color_override("font_color", Color(0.92, 0.88, 0.72))
	_tv_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_tv_title.add_theme_constant_override("shadow_offset_x", 2)
	_tv_title.add_theme_constant_override("shadow_offset_y", 2)
	_tv_title.modulate.a = 0.0
	_tv_shake.add_child(_tv_title)

	var box := Panel.new()
	box.name = "SubtitleBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(30, 92)
	box.size = Vector2(screen_w - 60.0, screen_h - 148.0)
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = Color(0.02, 0.02, 0.015, 0.68)
	box_style.border_color = Color(0.78, 0.63, 0.17, 0.85)
	box_style.set_border_width_all(1)
	box_style.set_corner_radius_all(0)
	box.add_theme_stylebox_override("panel", box_style)
	_tv_shake.add_child(box)

	_tv_lines = VBoxContainer.new()
	_tv_lines.name = "TapeLines"
	_tv_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tv_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tv_lines.offset_left = 14.0
	_tv_lines.offset_top = 12.0
	_tv_lines.offset_right = -14.0
	_tv_lines.offset_bottom = -12.0
	_tv_lines.add_theme_constant_override("separation", 7)
	box.add_child(_tv_lines)


func _play_tape_on_tv(tape_id: String) -> void:
	_build_tv_overlay()
	_tv_overlay.visible = true
	_clear_tv_lines()
	_tv_title.text = ""
	_tv_title.modulate.a = 0.0
	if _tv_lines != null:
		_tv_lines.modulate.a = 1.0

	var title_text: String = Game.tape_title(tape_id)
	var body_text: String = str(TAPE_TEXTS.get(tape_id, "(the tape is blank.)"))

	# Show on SubViewport 3D screen too!
	if _vp_tape_layer != null:
		_vp_tape_layer.visible = true
		_vp_tape_title.text = "PLAY ▶ " + title_text.to_upper()
		_vp_tape_body.text = body_text.substr(0, 180) + "..."
		_switch_channel_visuals(_channel)

	if Audio != null and Audio.has_method("play_sfx_by_id"):
		Audio.play_sfx_by_id("metal_clank", -14.0, 1.05)
	if Audio != null and Audio.has_method("play_tv_static"):
		Audio.play_tv_static(true)

	Game.emit_noise(global_position, 0.5)

	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		_tv_title.text = title_text
		var tween := create_tween()
		tween.tween_property(_tv_title, "modulate:a", 1.0, 0.25)
	)

	get_tree().create_timer(0.85).timeout.connect(_start_tape_body.bind(tape_id, body_text))


func _start_tape_body(tape_id: String, body_text: String) -> void:
	if _tv_overlay == null or not _tv_overlay.visible:
		return
	if Audio != null and Audio.has_method("play_tv_static"):
		Audio.play_tv_static(false)

	var audio_len: float = 0.0
	if Audio != null and Audio.has_method("play_tape_audio"):
		audio_len = Audio.play_tape_audio("tape_" + tape_id)

	var lines := body_text.split("\n")
	var starts: Array[float] = []
	var acc: int = 0
	for l in lines:
		starts.append(float(acc))
		acc += l.length() + 1
	var read_time: float = audio_len
	if read_time <= 4.0:
		read_time = float(acc) / 24.0

	for i in range(lines.size()):
		var delay: float = starts[i] / float(maxi(acc, 1)) * read_time
		get_tree().create_timer(delay).timeout.connect(_append_tv_line.bind(lines[i], i))

	var total: float = float(read_time) + 3.5
	_current_tape_runtime = 0.85 + total
	get_tree().create_timer(total).timeout.connect(_eject_tape)

	if _tape_cinematic == null:
		var TapePlaybackCinematic = load("res://scripts/visual/tape_playback_cinematic.gd")
		if TapePlaybackCinematic != null:
			_tape_cinematic = TapePlaybackCinematic.new()
			_tape_cinematic.name = "TapePlaybackCinematic"
			get_tree().current_scene.add_child(_tape_cinematic)
	if _tape_cinematic != null:
		_tape_cinematic.call("start_tape", [], 0.85 + total)


func _append_tv_line(line: String, idx: int) -> void:
	if _tv_overlay == null or not _tv_overlay.visible or _tv_lines == null:
		return
	if idx == 0:
		_clear_tv_lines()
	var label := Label.new()
	label.text = line if line != "" else " "
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 17)
	var col := Color(0.95, 0.92, 0.84)
	if _is_dialogue_line(line):
		col = Color(0.95, 0.80, 0.28)
	label.add_theme_color_override("font_color", col)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	_tv_lines.add_child(label)


func _is_dialogue_line(line: String) -> bool:
	var colon := line.find(":")
	if colon > 0 and colon <= 12 and line.substr(0, colon).find(" ") == -1:
		return true
	return line.contains("\"") or line.contains("“") or line.contains("”")


func _clear_tv_lines() -> void:
	if _tv_lines == null:
		return
	for c in _tv_lines.get_children():
		c.queue_free()


func _eject_tape(instant: bool = false) -> void:
	if _tv_overlay == null:
		return
	if Audio != null and Audio.has_method("stop_tape_audio"):
		Audio.stop_tape_audio()
	if Audio != null and Audio.has_method("play_stinger_by_id"):
		Audio.play_stinger_by_id("tape_rewind", -9.0)
	if _tape_cinematic != null:
		_tape_cinematic.call("stop_tape")

	if _vp_tape_layer != null:
		_vp_tape_layer.visible = false
		_switch_channel_visuals(_channel)

	if instant:
		_clear_tv_lines()
		_tv_title.text = ""
		_tv_title.modulate.a = 0.0
		_tv_overlay.visible = false
		prompt = _build_prompt()
		return

	if _tv_eject_flash:
		_tv_eject_flash.color = Color(1, 1, 1, 0.8)
		create_tween().tween_property(_tv_eject_flash, "color:a", 0.0, 0.35)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_tv_title, "modulate:a", 0.0, 0.25)
	tween.tween_property(_tv_lines, "modulate:a", 0.0, 0.25)
	tween.tween_interval(0.4)
	tween.tween_callback(func() -> void:
		_clear_tv_lines()
		if _tv_overlay:
			_tv_overlay.visible = false
		prompt = _build_prompt()
	)


func _process(delta: float) -> void:
	_time_elapsed += delta

	# 1. Animate SubViewport 3D screen elements
	if _power:
		_static_noise_timer += delta
		if _static_noise_timer > 0.08:
			_static_noise_timer = 0.0
			# Flicker the static noise screen
			if _vp_ch3_noise_rect != null:
				var v: float = randf_range(0.08, 0.22)
				_vp_ch3_noise_rect.color = Color(v, v, v * 1.1)
			# Slowly move the shadowy silhouette in the static
			if _vp_ch3_silhouette != null:
				var x_offset := sin(_time_elapsed * 0.4) * 35.0
				_vp_ch3_silhouette.position.x = 168.0 + x_offset

		# Scroll EAS ticker
		if _vp_ch5_ticker != null and _vp_ch5_eas.visible:
			_vp_ch5_ticker.position.x -= delta * 60.0
			if _vp_ch5_ticker.position.x < -600.0:
				_vp_ch5_ticker.position.x = 426.0

		# Animate security camera noise
		if _vp_ch8_silhouette != null and _vp_ch8_cam.visible:
			_vp_ch8_silhouette.position.x = 210.0 + sin(_time_elapsed * 0.2) * 8.0

		# Subtle light flicker in 3D room
		_flicker_timer += delta
		if _tv_light != null and _flicker_timer > 0.1:
			_flicker_timer = 0.0
			var flick := randf_range(0.75, 0.95)
			_tv_light.light_energy = flick

	# 2. CRT Jitter for 2D close-up overlay
	if _tv_overlay == null or not _tv_overlay.visible or _tv_shake == null:
		return
	_tv_jitter_t += delta
	_tracking_glitch_timer -= delta
	if _tracking_glitch_timer <= -2.0 and randf() < 0.5:
		_tracking_glitch_timer = randf_range(1.8, 5.5)

	var wobble := Vector2(
		sin(_tv_jitter_t * 19.3) * 0.6 + sin(_tv_jitter_t * 47.7) * 0.25,
		sin(_tv_jitter_t * 27.9) * 0.45 + sin(_tv_jitter_t * 61.3) * 0.20
	)
	if _tracking_glitch_timer < 0.0 and _tracking_glitch_timer > -0.14:
		wobble.x += randf_range(-2.6, 2.6)
		wobble.y += randf_range(-0.8, 0.8)
	_tv_shake.position = _tv_shake_base + wobble
