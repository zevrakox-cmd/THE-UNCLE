path = 'g:/Games For Playstore/the-uncle/scripts/systems/audio_manager.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

target = '''	# Footstep pool (3 players to avoid cutting off rapid steps)
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.max_distance = 8.0
		add_child(p)
		_footstep_pool.append(p)

	# Creak pool (2 players — doors occasionally overlap)
	for i in 2:
		var c := AudioStreamPlayer3D.new()
		c.bus = "SFX"
		c.max_distance = 12.0
		add_child(c)
		_creak_pool.append(c)'''

replacement = '''	# Footstep pool (3 players to avoid cutting off rapid steps)
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.max_distance = 24.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_footstep_pool.append(p)

	# Creak pool (2 players — doors occasionally overlap)
	for i in 2:
		var c := AudioStreamPlayer3D.new()
		c.bus = "SFX"
		c.max_distance = 32.0
		c.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(c)
		_creak_pool.append(c)'''

if target in text:
    text = text.replace(target, replacement, 1)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)
    print("Replaced audio pools in audio_manager.gd!")
else:
    print("Target not found in audio_manager.gd")
