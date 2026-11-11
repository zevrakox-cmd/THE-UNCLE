@tool
extends EditorScript
##
## setup_audio_bus.gd — EditorScript that configures the audio bus layout for
## the running project.
##
## Run from the editor via File → Run, or from CLI:
##   godot --headless --path . --script res://tools/build/setup_audio_bus.gd
##
## Bus design (Chilla's Art / P.T. / PSX horror feel):
##   Master  — small-room reverb (small, dry 0.7), global compression handled by Godot
##   Ambient — low-pass 400Hz so the drone sounds muffled through walls
##   Music   — stereo widener (pan 0.3) for the lullaby spread
##   SFX     — passes through; small room reverb inherits from Master
##   Voice   — limiter at -3dB so whispered voice lines never peak
##

const BUS_ORDER := ["Master", "Ambient", "Music", "SFX", "Voice"]

func _run() -> void:
	var layout := AudioBusLayout.new()
	# We'll build an array of bus dicts to serialise
	var buses: Array = []

	# Master
	var master := {
		"name": "Master",
		"volume_db": 0.0,
		"mute": false,
		"effects": [],
	}
	var master_reverb := AudioEffectReverb.new()
	master_reverb.room_size = 0.4   # small room — not a cathedral
	master_reverb.damping = 0.6
	master_reverb.spread = 0.7
	master_reverb.dry = 0.7
	master_reverb.wet = 0.3
	master_reverb.predelay_msec = 18.0
	master.effects.append(master_reverb)
	buses.append(master)

	# Ambient
	var ambient := {
		"name": "Ambient",
		"volume_db": -4.0,
		"mute": false,
		"effects": [],
	}
	var ambient_lp := AudioEffectLowPassFilter.new()
	ambient_lp.cutoff_hz = 400.0   # muffled room tone
	ambient_lp.resonance = 0.4
	ambient_lp.gain = 1.0
	ambient.effects.append(ambient_lp)
	var ambient_stereo := AudioEffectStereoEnhance.new()
	ambient_stereo.pan_pullout = 0.0
	ambient_stereo.time_pullout = 0.0
	ambient_stereo.amplify = 0.0
	ambient.effects.append(ambient_stereo)
	buses.append(ambient)

	# Music (lullaby + stingers use this for stereo widener)
	var music := {
		"name": "Music",
		"volume_db": 0.0,
		"mute": false,
		"effects": [],
	}
	var music_stereo := AudioEffectStereoEnhance.new()
	music_stereo.pan_pullout = 0.3   # subtle stereo widener
	music_stereo.time_pullout = 0.0
	music_stereo.amplify = 0.5
	music.effects.append(music_stereo)
	buses.append(music)

	# SFX (default, no extra effect — keep transient punch)
	var sfx := {
		"name": "SFX",
		"volume_db": 0.0,
		"mute": false,
		"effects": [],
	}
	buses.append(sfx)

	# Voice
	var voice := {
		"name": "Voice",
		"volume_db": -1.0,
		"mute": false,
		"effects": [],
	}
	var voice_limiter := AudioEffectLimiter.new()
	voice_limiter.ceiling_db = -0.5
	voice_limiter.threshold_db = -3.0
	voice_limiter.soft_clip_db = 2.0
	voice.effects.append(voice_limiter)
	buses.append(voice)

	# Apply: configure AudioServer in editor session, then save .tres
	_setup_server(buses)
	_save_layout(buses)
	print("[setup_audio_bus] bus layout configured with %d buses." % buses.size())


func _setup_server(buses: Array) -> void:
	# Remove current buses except the implicit Master (index 0)
	var idx := AudioServer.bus_count - 1
	while idx > 0:
		AudioServer.remove_bus(idx)
		idx -= 1
	# Re-add in order
	for i in range(1, buses.size()):
		var b: Dictionary = buses[i]
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, b["name"])
		AudioServer.set_bus_volume_db(i, b["volume_db"])
		AudioServer.set_bus_mute(i, b["mute"])
		# Set send to Master
		AudioServer.set_bus_send(i, "Master")
		# Wipe existing fx then re-add
		while AudioServer.get_bus_effect_count(i) > 0:
			AudioServer.remove_bus_effect(i, 0)
		for e in b["effects"]:
			AudioServer.add_bus_effect(i, e)
			# Enable the effect at its slot index (0 = first one added)
			AudioServer.set_bus_effect_enabled(i, AudioServer.get_bus_effect_count(i) - 1, true)


func _save_layout(buses: Array) -> void:
	var layout := AudioBusLayout.new()
	# Build the serialised text representation Godot expects
	var lines: Array[String] = []
	lines.append("[gd_resource type=\"AudioBusLayout\" format=3]")
	lines.append("")
	lines.append("[resource]")
	for i in range(buses.size()):
		var b: Dictionary = buses[i]
		lines.append("bus/%d/name = &\"%s\"" % [i, b["name"]])
		lines.append("bus/%d/solo = false" % i)
		lines.append("bus/%d/mute = %s" % [i, "true" if b["mute"] else "false"])
		lines.append("bus/%d/bypass_fx = false" % i)
		lines.append("bus/%d/volume_db = %f" % [i, b["volume_db"]])
		lines.append("bus/%d/send = &\"%s\"" % [i, "Master" if i > 0 else ""])
		for j in range(b["effects"].size()):
			var fx_path: String = _effect_path(b["effects"][j])
			lines.append("bus/%d/effect/%d/effect = %s" % [i, j, fx_path])
			lines.append("bus/%d/effect/%d/enabled = true" % [i, j])
	var save_path := "res://default_bus_layout.tres"
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		for ln in lines:
			file.store_line(ln)
		file.close()
		print("[setup_audio_bus] wrote %s" % save_path)


func _effect_path(fx: AudioEffect) -> String:
	if fx is AudioEffectReverb:
		return "SubResource(\"fx_reverb\")"
	if fx is AudioEffectLowPassFilter:
		return "SubResource(\"fx_lowpass\")"
	if fx is AudioEffectStereoEnhance:
		return "SubResource(\"fx_stereo\")"
	if fx is AudioEffectLimiter:
		return "SubResource(\"fx_limiter\")"
	return "SubResource(\"fx_unknown\")"