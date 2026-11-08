extends Node
class_name StoryQuestDirector

## StoryQuestDirector — manages on-screen narrative objectives and character
## inner monologue subtitles (Fears to Fathom / Chilla's Art style).
## Gives 'The Uncle' a clear, gripping storyline from the moment the player arrives.

enum QuestStage {
	ARRIVAL,
	INSIDE_HOUSE,
	DINING_INSPECTED,
	EVENING_ROUTINE,
	TV_DISCOVERED,
	BEDTIME,
	BLACKOUT,
	SURVIVAL_MODE
}

var current_stage: QuestStage = QuestStage.ARRIVAL
var player: CharacterBody3D = null
var guest: CharacterBody3D = null

# UI Nodes
var _ui: CanvasLayer = null
var _obj_panel: PanelContainer = null
var _obj_label: Label = null
var _subtitle_panel: PanelContainer = null
var _subtitle_speaker: Label = null
var _subtitle_text: Label = null
var _title_card: Label = null

var _subtitle_timer: float = 0.0
var _game_time: float = 0.0

# Trigger one-shots
var _triggered_entry: bool = false
var _triggered_dining: bool = false
var _triggered_tv: bool = false
var _triggered_stairs: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_narrative_hud()
	
	# Start with Arrival prologue after a short delay
	get_tree().create_timer(1.0).timeout.connect(_start_prologue)

func _start_prologue() -> void:
	_show_title_card("BRIAR LANE • 8:45 PM\nUncle Ravi's House")
	show_subtitle("Aarav", "Visiting Uncle Ravi after all these years. His letter sounded so eager for company... I should head inside.", 5.0)
	set_objective("Walk up to the house and enter through the front door.")

func _build_narrative_hud() -> void:
	_ui = CanvasLayer.new()
	_ui.name = "StoryHUD"
	_ui.layer = 105
	add_child(_ui)
	
	# 1. Top-Left Objective Toast — sleek minimalist design, no heavy opaque card
	_obj_panel = PanelContainer.new()
	_obj_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_obj_panel.offset_left = 28.0
	_obj_panel.offset_top = 24.0
	_obj_panel.offset_right = 420.0
	_obj_panel.offset_bottom = 86.0
	_obj_panel.modulate.a = 0.0  # Hidden until an objective is announced
	
	var obj_style := StyleBoxFlat.new()
	obj_style.bg_color = Color(0.02, 0.02, 0.03, 0.45)
	obj_style.border_color = Color(0.85, 0.70, 0.25, 0.65)  # Subtle gold accent
	obj_style.set_border_width_all(0)
	obj_style.border_width_left = 2
	obj_style.set_corner_radius_all(2)
	obj_style.content_margin_left = 12.0
	obj_style.content_margin_right = 12.0
	obj_style.content_margin_top = 4.0
	obj_style.content_margin_bottom = 4.0
	_obj_panel.add_theme_stylebox_override("panel", obj_style)
	
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_obj_panel.add_child(vbox)
	
	var header := Label.new()
	header.text = "OBJECTIVE"
	header.add_theme_font_size_override("font_size", 11)
	header.add_theme_color_override("font_color", Color(0.88, 0.72, 0.30))
	vbox.add_child(header)
	
	_obj_label = Label.new()
	_obj_label.text = ""
	_obj_label.add_theme_font_size_override("font_size", 13)
	_obj_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.94))
	_obj_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_obj_label.add_theme_constant_override("shadow_offset_x", 1)
	_obj_label.add_theme_constant_override("shadow_offset_y", 1)
	_obj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_obj_label)
	
	_ui.add_child(_obj_panel)
	
	# 2. Bottom-Center Subtitle Monologue Card — clean cinematic subtitle styling
	_subtitle_panel = PanelContainer.new()
	_subtitle_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_subtitle_panel.offset_left = 160.0
	_subtitle_panel.offset_right = -160.0
	_subtitle_panel.offset_top = -110.0
	_subtitle_panel.offset_bottom = -30.0
	_subtitle_panel.modulate.a = 0.0  # Initially invisible
	
	var sub_style := StyleBoxFlat.new()
	sub_style.bg_color = Color(0.01, 0.01, 0.02, 0.40)
	sub_style.set_border_width_all(0)
	sub_style.set_corner_radius_all(4)
	sub_style.content_margin_left = 20.0
	sub_style.content_margin_right = 20.0
	sub_style.content_margin_top = 6.0
	sub_style.content_margin_bottom = 6.0
	_subtitle_panel.add_theme_stylebox_override("panel", sub_style)
	
	var svbox := VBoxContainer.new()
	svbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_subtitle_panel.add_child(svbox)
	
	_subtitle_speaker = Label.new()
	_subtitle_speaker.text = "Aarav"
	_subtitle_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_speaker.add_theme_font_size_override("font_size", 12)
	_subtitle_speaker.add_theme_color_override("font_color", Color(0.95, 0.82, 0.35))
	_subtitle_speaker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_subtitle_speaker.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_speaker.add_theme_constant_override("shadow_offset_y", 1)
	svbox.add_child(_subtitle_speaker)
	
	_subtitle_text = Label.new()
	_subtitle_text.text = ""
	_subtitle_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_text.add_theme_font_size_override("font_size", 15)
	_subtitle_text.add_theme_color_override("font_color", Color(0.98, 0.98, 0.95))
	_subtitle_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_subtitle_text.add_theme_constant_override("shadow_offset_x", 1)
	_subtitle_text.add_theme_constant_override("shadow_offset_y", 1)
	_subtitle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svbox.add_child(_subtitle_text)
	
	_ui.add_child(_subtitle_panel)
	
	# 3. Cinematic Chapter Title Card (centered)
	_title_card = Label.new()
	_title_card.set_anchors_preset(Control.PRESET_CENTER)
	_title_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_card.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_card.add_theme_font_size_override("font_size", 28)
	_title_card.add_theme_color_override("font_color", Color(0.92, 0.90, 0.85))
	_title_card.modulate.a = 0.0
	# _ui.add_child(_title_card)

var _obj_tween: Tween = null

func set_objective(text: String) -> void:
	if _obj_label and _obj_panel:
		_obj_label.text = text
		if _obj_tween and _obj_tween.is_valid():
			_obj_tween.kill()
		_obj_tween = create_tween()
		_obj_panel.modulate.a = 0.0
		_obj_panel.scale = Vector2(1.03, 1.03)
		_obj_tween.tween_property(_obj_panel, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_obj_tween.parallel().tween_property(_obj_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_obj_tween.tween_interval(4.5)
		_obj_tween.tween_property(_obj_panel, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func show_subtitle(speaker: String, text: String, duration: float = 4.5) -> void:
	if _subtitle_panel == null:
		return
	_subtitle_speaker.text = speaker
	_subtitle_text.text = text
	_subtitle_timer = duration
	
	var tw := create_tween()
	tw.tween_property(_subtitle_panel, "modulate:a", 1.0, 0.25)

func _show_title_card(text: String, duration: float = 3.5) -> void:
	if _title_card == null:
		return
	_title_card.text = text
	var tw := create_tween()
	tw.tween_property(_title_card, "modulate:a", 1.0, 0.8)
	tw.tween_interval(duration)
	tw.tween_property(_title_card, "modulate:a", 0.0, 1.0)

func _process(delta: float) -> void:
	_game_time += delta
	
	# Subtitle timer decay
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			var tw := create_tween()
			tw.tween_property(_subtitle_panel, "modulate:a", 0.0, 0.35)
	
	# Locate player & guest
	if player == null:
		player = get_node_or_null("../Player") as CharacterBody3D
	if guest == null:
		guest = get_node_or_null("../Guest") as CharacterBody3D
		
	if player == null:
		return
		
	var pos: Vector3 = player.global_position
	
	# --- STORY PROFILES & DISTANCE TRIGGERS ---
	
	# Trigger 1: Step into the house (Welcome to Uncle Ravi's house)
	if not _triggered_entry and pos.z < -2.2 and pos.z > -5.0 and pos.x > 1.0 and pos.x < 4.0:
		_triggered_entry = true
		current_stage = QuestStage.INSIDE_HOUSE
		show_subtitle("Aarav", "The house is quiet, but warm... Uncle Ravi must be finishing dinner in the dining room.", 5.0)
		set_objective("Head to the dining room to greet Uncle Ravi.")
		
	# Trigger 2: Dining Room (Inspect steaming food)
	# Real Dining table in House.fbx is at X=7.5, Z=-6.8
	if not _triggered_dining and _triggered_entry:
		var dist_dining: float = pos.distance_to(Vector3(7.5, 1.0, -6.8))
		if dist_dining < 3.5:
			_triggered_dining = true
			current_stage = QuestStage.DINING_INSPECTED
			show_subtitle("Aarav", "Two plates of dinner... hot tea still steaming. He set the table for both of us.", 5.0)
			set_objective("Check the kitchen counter or living room TV.")
			
	# Trigger 3: Living Room TV (Near X=7.7, Z=-2.3)
	if not _triggered_tv and _triggered_dining:
		var dist_tv: float = pos.distance_to(Vector3(7.7, 1.0, -2.3))
		if dist_tv < 3.0:
			_triggered_tv = true
			current_stage = QuestStage.TV_DISCOVERED
			show_subtitle("Aarav", "Ravi's old CRT TV... Tape #1 is sitting on top: 'The 1998 Dinner'.", 5.0)
			set_objective("Inspect Tape 1 on the TV or explore the house.")
			
	# Trigger 4: Upstairs noise & blackout — only triggered after evening exploration & bedtime
	if current_stage == QuestStage.BEDTIME and not _triggered_stairs:
		var dist_stairs: float = pos.distance_to(Vector3(3.0, 1.0, -6.0))
		if dist_stairs < 3.5:
			_triggered_stairs = true
			current_stage = QuestStage.BLACKOUT
			var audio_mgr = get_node_or_null("/root/Audio")
			if audio_mgr != null and audio_mgr.has_method("play_creak"):
				audio_mgr.play_creak(Vector3(3.0, 3.5, -6.0))
			show_subtitle("Aarav", "A sudden crash from upstairs... The lights just cut out!", 5.0)
			set_objective("Power failed. Find the fuse box or check on Uncle Ravi.")
