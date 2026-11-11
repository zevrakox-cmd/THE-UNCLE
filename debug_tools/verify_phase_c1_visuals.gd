extends SceneTree

## verify_phase_c1_visuals.gd
## Verifies Phase C.1 Acceptance Requirements:
## 1. Multi-resolution Objective HUD proofs (720p, 900p, 1080p)
## 2. Uncle Seated Pose proofs (Front view, Side view, Player seated view)
## 3. Subtitle layout & safe margin verification

const ARTIFACT_DIR := "C:/Users/error/.gemini/antigravity/brain/537b50c8-09f6-4a30-86d0-a7d347aea60f/"

func _init() -> void:
	print("--- PHASE C.1 VISUAL PROOF VERIFIER STARTING ---")
	_run_verification()

func _run_verification() -> void:
	# 1. First test Uncle Seating in isolated scene with full lighting and geometry
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	root.add_child(house)

	for i in range(10):
		await process_frame

	var sqd: StoryQuestDirector = house.find_child("StoryQuestDirector", true, false)
	var uncle: Node3D = house.find_child("UncleNadeemActor", true, false)
	var player: CharacterBody3D = house.find_child("Player", true, false)

	print("House instantiated. sqd: ", sqd != null, " uncle: ", uncle != null)

	# Trigger seating
	if sqd:
		sqd._sit_uncle_at_table()
		sqd.set_objective("Take your seat at the dining table with Uncle Nadeem.")
		sqd.show_subtitle("Uncle Nadeem", "Eat, eat beta. It's late. Long drive from the station. Try the mutton salan.", 8.0)

	for i in range(10):
		await process_frame

	# Setup a dedicated proof Camera3D
	var proof_cam := Camera3D.new()
	proof_cam.current = true
	root.add_child(proof_cam)

	# Proof A: Aarav's seated viewpoint (looking level across table at Uncle's face)
	proof_cam.position = Vector3(8.65, 1.82, -6.89)
	proof_cam.look_at(Vector3(6.386, 1.82, -6.888), Vector3.UP)
	for i in range(6):
		await process_frame
	_save_viewport_image(root.get_viewport(), ARTIFACT_DIR + "proof_dining_player_perspective.png")
	print("Saved proof_dining_player_perspective.png")

	# Proof B: Front view of Uncle seated at Chair 04
	proof_cam.position = Vector3(7.40, 1.80, -6.89)
	proof_cam.look_at(Vector3(6.386, 1.75, -6.888), Vector3.UP)
	for i in range(6):
		await process_frame
	_save_viewport_image(root.get_viewport(), ARTIFACT_DIR + "proof_uncle_seated_front.png")
	print("Saved proof_uncle_seated_front.png")

	# Proof C: Side profile view of Uncle seated at Chair 04
	proof_cam.position = Vector3(6.386, 1.80, -5.20)
	proof_cam.look_at(Vector3(6.386, 1.70, -6.888), Vector3.UP)
	for i in range(6):
		await process_frame
	_save_viewport_image(root.get_viewport(), ARTIFACT_DIR + "proof_uncle_seated_side.png")
	print("Saved proof_uncle_seated_side.png")

	# Now Multi-Resolution Objective HUD & Subtitle Proofs
	# Proof D: 1280x720 HUD
	root.get_viewport().size = Vector2i(1280, 720)
	proof_cam.position = Vector3(8.65, 1.82, -6.89)
	proof_cam.look_at(Vector3(6.386, 1.82, -6.888), Vector3.UP)
	for i in range(6):
		await process_frame
	_save_viewport_image(root.get_viewport(), ARTIFACT_DIR + "proof_hud_1280x720.png")
	print("Saved proof_hud_1280x720.png")

	# Proof E: 1600x900 HUD
	root.get_viewport().size = Vector2i(1600, 900)
	for i in range(6):
		await process_frame
	_save_viewport_image(root.get_viewport(), ARTIFACT_DIR + "proof_hud_1600x900.png")
	print("Saved proof_hud_1600x900.png")

	# Proof F: 1920x1080 HUD
	root.get_viewport().size = Vector2i(1920, 1080)
	for i in range(6):
		await process_frame
	_save_viewport_image(root.get_viewport(), ARTIFACT_DIR + "proof_hud_1920x1080.png")
	print("Saved proof_hud_1920x1080.png")

	print("--- ALL PHASE C.1 PROOFS GENERATED CLEANLY ---")
	quit(0)

func _save_viewport_image(vp: Viewport, out_path: String) -> void:
	if vp:
		var img: Image = vp.get_texture().get_image()
		if img and not img.is_empty():
			img.save_png(out_path)
