extends SceneTree
func _initialize() -> void:
	var id := ResourceUID.text_to_id("uid://bhfkshffh5qdv")
	print("[AUDIO-UID] has_before=",ResourceUID.has_id(id)," loader_id=",ResourceLoader.get_resource_uid("res://default_bus_layout.tres")," requested=",id)
	var layout := load("res://default_bus_layout.tres") as AudioBusLayout
	print("[AUDIO-UID] path=",layout.resource_path," has_after_load=",ResourceUID.has_id(id))
	if ResourceUID.has_id(id): print("[AUDIO-UID] resolves=",ResourceUID.get_id_path(id))
	print("[AUDIO-UID] has_update_cache=",ResourceUID.has_method("update_cache"))
	quit()
