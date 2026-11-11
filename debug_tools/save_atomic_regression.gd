extends Node
const Saves := preload("res://scripts/systems/save_manager.gd")
var failed := 0
func _ready() -> void:
	var path := "user://qa_atomic_save_2026_11_11.json"
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	check(Saves.write_atomic_json(path, {"version": 1, "stage": 8}), "first complete write")
	check(Saves.write_atomic_json(path, {"version": 1, "stage": 26}), "replace complete write")
	check(int(Saves.read_json_with_backup(path).stage) == 26, "new primary loads")
	FileAccess.open(path, FileAccess.WRITE).store_string("{truncated")
	check(int(Saves.read_json_with_backup(path).stage) == 8, "truncated primary recovers last valid checkpoint")
	check(Saves.write_atomic_json(path, {"version": 1, "stage": 22}), "replace corrupt primary")
	FileAccess.open(path, FileAccess.WRITE).store_string("{truncated")
	check(int(Saves.read_json_with_backup(path).stage) == 8, "corrupt primary does not overwrite valid backup")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("[SAVE-ATOMIC] FINISHED failures=", failed)
	get_tree().quit(1 if failed > 0 else 0)
func check(ok: bool, message: String) -> void:
	print("[SAVE-ATOMIC] ", "PASS " if ok else "FAIL ", message)
	if not ok:
		failed += 1
