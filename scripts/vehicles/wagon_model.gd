extends Node3D
## The family wagon (PSX Style Cars by GGBot, CC0 - see assets/models/vehicles/ggbot_wagon/LICENSE.txt). One mesh with its own
## painted texture (nearest-filtered for the PSX look); the model faces +Z, bottom at y ~ 0, ~6.2 x 2.6 x 2.2 units (scaled 0.72 by the owners).
const MESH := "res://assets/models/vehicles/ggbot_wagon/wagon.obj"
const TEX := "res://assets/models/vehicles/ggbot_wagon/car_red.png"

func _ready() -> void:
	if get_node_or_null("Body") != null:
		return
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = load(MESH)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.85
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	body.material_override = m
	add_child(body)
