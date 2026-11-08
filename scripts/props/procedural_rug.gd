extends Node3D
class_name ProceduralRug

## ProceduralRug — a flat BoxMesh rug with a procedurally-generated stripe
## texture (alternating bands + decorative border + fringe). The image is
## built in code so no asset import is needed.
##
## Structure (children, added in _ready):
##   Body     — the BoxMesh with the rug texture on top + a dark backing color
##              so the underside doesn't look bright if the player looks under
##              a table.
##
## The rug's top face is +Y. Position it just above the floor (y ~= 0.02) and
## rotate Y to lay it out however you like.

@export var width: float = 2.5
@export var depth: float = 3.5
@export var thickness: float = 0.04
## Primary stripe color (the dominant bands).
@export var stripe_primary: Color = Color(0.45, 0.18, 0.15)
## Secondary stripe color (alternating bands).
@export var stripe_secondary: Color = Color(0.65, 0.42, 0.28)
## Border color.
@export var border_color: Color = Color(0.22, 0.12, 0.08)
## Fringe color (the soft band along the short edges).
@export var fringe_color: Color = Color(0.85, 0.78, 0.55)
## Number of stripes along the long axis. Even number keeps the pattern centered.
@export var stripe_count: int = 6
## Texture resolution (square side length in pixels).
@export var texture_size: int = 256

var _body: MeshInstance3D
var _material: StandardMaterial3D

func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_texture = _build_rug_texture()
	_material.roughness = 0.95
	_material.metallic = 0.0
	_material.uv1_scale = Vector3(1, 1, 1)
	_build_body()

func _build_rug_texture() -> ImageTexture:
	var sz: int = clampi(texture_size, 64, 1024)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	# Stripes run along the X axis; the border is on all 4 edges; fringe sits
	# just inside the short edges (top/bottom of the texture).
	var n: int = maxi(2, stripe_count)
	var border: int = int(float(sz) * 0.08)
	var fringe: int = int(float(sz) * 0.06)
	for y in sz:
		for x in sz:
			var px: Color = stripe_primary
			# Determine stripe band based on X.
			var band: int = (x * n) / sz
			if band % 2 == 0:
				px = stripe_primary
			else:
				px = stripe_secondary
			# Border overrides at the very edge.
			if x < border or x > sz - border or y < border or y > sz - border:
				px = border_color
			# Fringe band — just inside the top/bottom edge.
			if (y >= border and y < border + fringe) or (y > sz - border - fringe and y <= sz - border):
				px = fringe_color
			# Tiny weave noise so the rug doesn't look like flat plastic.
			var k: float = float(((x * 1103515245) ^ (y * 12345)) & 0xFF) / 255.0
			px = (px + Color(k * 0.04, k * 0.03, k * 0.025, 0.0)).clamp()
			img.set_pixel(x, y, px)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_body() -> void:
	_body = MeshInstance3D.new()
	_body.name = "Body"
	var bm := BoxMesh.new()
	bm.size = Vector3(width, thickness, depth)
	_body.mesh = bm
	_body.material_override = _material
	add_child(_body)
	# Slight downward Y offset so the rug sits flush on the floor (y=0).
	_body.position = Vector3(0, thickness * 0.5, 0)