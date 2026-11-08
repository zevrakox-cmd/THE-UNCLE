import sys

path = 'G:/Games For Playstore/the-uncle/scripts/enemy/guest_ai.gd'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

target = """void fragment() {
	vec3 skin_col = vec3(0.42, 0.31, 0.25);
	vec3 kurta_col = vec3(0.17, 0.11, 0.12);
	vec3 pants_col = vec3(0.09, 0.09, 0.11);
	vec3 shoe_col = vec3(0.04, 0.035, 0.035);

	vec3 base = kurta_col;
	float rough = 0.88;
	if (v_ny > 0.83) {
		base = skin_col;
		rough = 0.72;
		if (v_ny > 0.885 && v_ny < 0.925 && abs(v_nx) < 0.25) {
			base *= 0.38;
		}
	} else if (abs(v_nx) > 0.68 && v_ny < 0.56) {
		base = skin_col * 0.9;
		rough = 0.75;
	} else if (v_ny < 0.08) {
		base = shoe_col;
		rough = 0.65;
	} else if (v_ny < 0.44) {
		base = pants_col;
		rough = 0.90;
	} else {
		float fold = 0.92 + 0.08 * sin(v_nx * 24.0);
		base = kurta_col * fold;
	}

	ALBEDO = base * tint_color;
	ROUGHNESS = rough;
	SPECULAR = 0.18;
}
\"\"\"

func _apply_tint_to_mesh(mesh_node: MeshInstance3D, tint: Color) -> void:
	if mesh_node == null or mesh_node.mesh == null:
		return
	var aabb: AABB = mesh_node.mesh.get_aabb()
	var sh := Shader.new()
	sh.code = RAVI_LIMB_SHADER_CODE
	for si in mesh_node.mesh.get_surface_count():
		var smat := ShaderMaterial.new()
		smat.shader = sh
		smat.set_shader_parameter("min_up", aabb.position.y)
		smat.set_shader_parameter("char_height", maxf(aabb.size.y, 0.001))
		smat.set_shader_parameter("char_width", maxf(aabb.size.x, 0.001))
		smat.set_shader_parameter("walk_phase", 0.0)
		smat.set_shader_parameter("walk_amount", 0.0)
		smat.set_shader_parameter("tint_color", Vector3(tint.r, tint.g, tint.b))
		mesh_node.set_surface_override_material(si, smat)
		if not _ravi_shader_mats.has(smat):
			_ravi_shader_mats.append(smat)"""

replacement = """uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;

void fragment() {
	vec4 tex = texture(albedo_texture, UV);
	vec3 base = (tex.a > 0.05) ? tex.rgb : vec3(0.35, 0.28, 0.24);
	ALBEDO = base * tint_color;
	ROUGHNESS = 0.82;
	SPECULAR = 0.18;
}
\"\"\"

const RAVI_TEXTURE_PATH := "res://assets/characters/Character_01.png"

func _apply_tint_to_mesh(mesh_node: MeshInstance3D, tint: Color) -> void:
	if mesh_node == null or mesh_node.mesh == null:
		return
	var aabb: AABB = mesh_node.mesh.get_aabb()
	var sh := Shader.new()
	sh.code = RAVI_LIMB_SHADER_CODE
	var ravi_tex: Texture2D = null
	if ResourceLoader.exists(RAVI_TEXTURE_PATH):
		ravi_tex = load(RAVI_TEXTURE_PATH)
	for si in mesh_node.mesh.get_surface_count():
		var smat := ShaderMaterial.new()
		smat.shader = sh
		smat.set_shader_parameter("min_up", aabb.position.y)
		smat.set_shader_parameter("char_height", maxf(aabb.size.y, 0.001))
		smat.set_shader_parameter("char_width", maxf(aabb.size.x, 0.001))
		smat.set_shader_parameter("walk_phase", 0.0)
		smat.set_shader_parameter("walk_amount", 0.0)
		smat.set_shader_parameter("tint_color", Vector3(tint.r, tint.g, tint.b))
		if ravi_tex != null:
			smat.set_shader_parameter("albedo_texture", ravi_tex)
		mesh_node.set_surface_override_material(si, smat)
		if not _ravi_shader_mats.has(smat):
			_ravi_shader_mats.append(smat)"""

# Handle both CRLF and LF
content_lf = content.replace('\r\n', '\n')
target_lf = target.replace('\r\n', '\n')
replacement_lf = replacement.replace('\r\n', '\n')

if target_lf in content_lf:
    content_lf = content_lf.replace(target_lf, replacement_lf, 1)
    if '\r\n' in content:
        with open(path, 'w', encoding='utf-8', newline='\r\n') as f:
            f.write(content_lf.replace('\n', '\r\n'))
    else:
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            f.write(content_lf)
    print("SUCCESS: guest_ai.gd patched with Character_01.png!")
else:
    print("ERROR: Target string not found in guest_ai.gd")
    sys.exit(1)
