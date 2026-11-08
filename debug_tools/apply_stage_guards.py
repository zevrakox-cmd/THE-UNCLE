path = r"G:\Games For Playstore\the-uncle\scripts\systems\story_quest_director.gd"
with open(path, "r", encoding="utf-8") as f:
    text = f.read()

# Guard _advance_to_bedtime
old_bed = """func _advance_to_bedtime() -> void:
	current_stage = StoryStage.UNCLE_BEDTIME"""

new_bed = """func _advance_to_bedtime() -> void:
	if current_stage >= StoryStage.UNCLE_BEDTIME:
		return
	current_stage = StoryStage.UNCLE_BEDTIME"""

assert old_bed in text, "old_bed not found"
text = text.replace(old_bed, new_bed)

# Guard _trigger_kitchen_hunger
old_hunger = """func _trigger_kitchen_hunger() -> void:
	current_stage = StoryStage.KITCHEN_HUNGER"""

new_hunger = """func _trigger_kitchen_hunger() -> void:
	if current_stage >= StoryStage.KITCHEN_HUNGER:
		return
	current_stage = StoryStage.KITCHEN_HUNGER"""

assert old_hunger in text, "old_hunger not found"
text = text.replace(old_hunger, new_hunger)

# Guard _trigger_police_encounter
old_pol = """func _trigger_police_encounter() -> void:
	current_stage = StoryStage.POLICE_ENCOUNTER"""

new_pol = """func _trigger_police_encounter() -> void:
	if current_stage >= StoryStage.POLICE_ENCOUNTER:
		return
	current_stage = StoryStage.POLICE_ENCOUNTER"""

assert old_pol in text, "old_pol not found"
text = text.replace(old_pol, new_pol)

# Guard _start_blackout_sequence
old_blk = """func _start_blackout_sequence() -> void:
	current_stage = StoryStage.BLACKOUT_WAKE"""

new_blk = """func _start_blackout_sequence() -> void:
	if current_stage >= StoryStage.BLACKOUT_WAKE:
		return
	current_stage = StoryStage.BLACKOUT_WAKE"""

assert old_blk in text, "old_blk not found"
text = text.replace(old_blk, new_blk)

# Guard _start_stealth_horror_survival
old_stl = """func _start_stealth_horror_survival() -> void:
	current_stage = StoryStage.STEALTH_SURVIVAL"""

new_stl = """func _start_stealth_horror_survival() -> void:
	if current_stage >= StoryStage.STEALTH_SURVIVAL:
		return
	current_stage = StoryStage.STEALTH_SURVIVAL"""

assert old_stl in text, "old_stl not found"
text = text.replace(old_stl, new_stl)

with open(path, "w", encoding="utf-8") as f:
    f.write(text)

print("Applied monotonic guards to story transitions successfully!")
