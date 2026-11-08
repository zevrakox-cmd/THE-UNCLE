extends SceneTree

func _initialize() -> void:
	var f = FileAccess.open("res://debug_tools/bus_out.txt", FileAccess.WRITE)
	f.store_line("Master bus count: " + str(AudioServer.bus_count))
	for i in range(AudioServer.bus_count):
		f.store_line("Bus %d: %s vol_db: %f mute: %s" % [i, AudioServer.get_bus_name(i), AudioServer.get_bus_volume_db(i), str(AudioServer.is_bus_mute(i))])
		for e in range(AudioServer.get_bus_effect_count(i)):
			var fx = AudioServer.get_bus_effect(i, e)
			f.store_line("   FX %d: %s enabled: %s" % [e, fx.get_class(), str(AudioServer.is_bus_effect_enabled(i, e))])
	f.close()
	quit(0)
