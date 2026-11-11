extends RefCounted
## Small presentation policy for the authored story. Enemy sensing remains in
## GuestAI; this policy only mixes the existing score stems from observed state.
var _was_chasing := false
var _relief := 0.0
var levels := {"pulse_pad": -80.0, "breath_drone": -80.0, "glass_choir": -80.0}

func update(stage: int, enemy_state: int, distance: float, delta: float) -> Dictionary:
	var chasing := enemy_state == 2
	if _was_chasing and not chasing:
		_relief = 12.0
	_was_chasing = chasing
	_relief = maxf(0.0, _relief - delta)
	for id: String in levels:
		levels[id] = -80.0
	if stage < 15 or stage == 25:
		return levels # dinner / conversations / ending have their own sound
	if _relief > 0.0 and not chasing:
		return levels
	levels.breath_drone = -38.0
	if stage in [21, 22, 23, 24, 26]:
		var near := clampf(1.0 - distance / 25.0, 0.0, 1.0)
		levels.pulse_pad = lerpf(-52.0, -28.0, near)
		if enemy_state == 3:
			levels.pulse_pad = -28.0
		if chasing:
			levels.pulse_pad = -19.0
			levels.glass_choir = -28.0
	return levels
