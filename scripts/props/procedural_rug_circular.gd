extends Node3D
class_name ProceduralRugCircular

## ProceduralRugCircular — a circular rug built from a CylinderMesh (very thin)
## with a procedurally-generated concentric ring texture. The image is built in
## code so no asset import is needed.
##
## Structure (children, added in _ready):
##   Body     — the very thin CylinderMesh with the generated rug texture
##              on top and a dark backing color so the underside isn't bright
##              if the player looks under a table.
##
## The rug lies on the XZ plane; +Y is up. Position it just above the floor
## (y ~= 0.02) and rotate Y to orient it however you like.

@export var radius: float = 1.4
@export var thickness: float = 0.04
## Primary ring color (the dominant concentric bands).
@export var ring_primary: Color = Color(0.55, 0.22, 0.18)
## Secondary ring color (alternating bands).
@export var ring_secondary: Color = Color(0.75, 0.55, 0.32)
## Border (outermost ring) color.
@export var border_color: Color = Color(0.22, 0.12, 0.08)
## Center medallion color.
@export var center_color: Color = Color(0.85, 0.72, 0.45)
## Number of concentric rings. Even number keeps the pattern centered.
@export var ring_count: int = 6
## Texture resolution (square side length in pixels).
@export var texture_size: int = 256

var _body: MeshInstance3D
var _material: StandardMaterial3D

func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_texture = _build_rug_texture()
	_material.roughness = 0.95
	_material.metallic = 0.0
	_build_body()

func _build_rug_texture() -> ImageTexture:
	var sz: int = clampi(texture_size, 64, 1024)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var cx: float = float(sz - 1) * 0.5
	var max_r: float = cx
	var n: int = maxi(2, ring_count)
	var border_w: float = max_r * 0.10
	for y in sz:
		for x in sz:
			var dx: float = float(x) - cx
			var dy: float = float(y) - cx
			var d: float = sqrt(dx * dx + dy * dy)
			# Outside the rug -> fully transparent.
			if d > max_r:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var px: Color
			if d < max_r * 0.18:
				# Central medallion.
				px = center_color
			else:
				var band: int = int(floor((d - max_r * 0.18) / ((max_r - max_r * 0.18) / float(n))))
				if band % 2 == 0:
					px = ring_primary
				else:
					px = ring_secondary
			# Outer border ring overrides everything at the edge.
			if d > max_r - border_w:
				px = border_color
			# Tiny weave noise so the rug doesn't look like flat plastic.
			var k: float = float(((x * 1103515245) ^ (y * 12345)) & 0xFF) / 255.0
			px = (px + Color(k * 0.04, k * 0.03, k * 0.025, 0.0)).clamp()
			img.set_pixel(x, y, px)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_body() -> void:
	_body = MeshInstance3D.new()
	_body.name = "Body"
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = thickness
	_body.mesh = cm
	_body.material_override = _material
	add_child(_body)
	# Slight upward Y offset so the rug sits flush on the floor (y=0).
	_body.position = Vector3(0, thickness * 0.5, 0)